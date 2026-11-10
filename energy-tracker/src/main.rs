use std::env;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread::sleep;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

const SHM_PATH: &str = "/dev/shm/energy-tracker.state";
const STATE_FILE_PATH: &str = "/home/rhito/.local/share/energy-tracker.bin";
const STATE_TEMP_PATH: &str = "/home/rhito/.local/share/energy-tracker.bin.tmp";
const BAT_POWER_PATH: &str = "/sys/class/power_supply/BAT0/power_now";
const BAT_STATUS_PATH: &str = "/sys/class/power_supply/BAT0/status";
const RAPL_ENERGY_PATH: &str = "/sys/class/powercap/intel-rapl/intel-rapl:0/energy_uj";
const RAPL_MAX_ENERGY_PATH: &str =
    "/sys/class/powercap/intel-rapl/intel-rapl:0/max_energy_range_uj";

// CESC Kolkata Tariff
const MVCA_PER_UNIT: f64 = 0.45;
const GOVT_DUTY_RATE: f64 = 0.06;
const FIXED_MONTHLY_CHARGE: f64 = 50.0;
const MONTH_SECONDS: f64 = 30.0 * 24.0 * 3600.0;

// Base platform overhead (Display, Motherboard, Wi-Fi, NVMe, RAM, fans)
// when measuring purely via RAPL on AC power.
const BASE_SYSTEM_OVERHEAD_WATTS: f64 = 2.5;

// ANSI Colors
const RESET: &str = "\x1b[0m";
const BOLD: &str = "\x1b[1m";
const CYAN: &str = "\x1b[36m";
const YELLOW: &str = "\x1b[33m";
const MAGENTA: &str = "\x1b[35m";
const GREEN: &str = "\x1b[32m";
const GRAY: &str = "\x1b[90m";

static RUNNING: AtomicBool = AtomicBool::new(true);

extern "C" fn handle_signal(_: i32) {
    RUNNING.store(false, Ordering::SeqCst);
}

/// 32-byte binary layout for IPC & state persistence:
/// `[0..8]`   : `total_consumed_uwh` as f64
/// `[8..16]`  : `total_elapsed_secs` as f64
/// `[16..24]` : `current_watts` as f64
/// `[24..32]` : `unix_timestamp_secs` as u64
#[repr(C)]
#[derive(Clone, Copy, Default)]
struct SharedState {
    total_uwh: f64,
    total_secs: f64,
    current_watts: f64,
    last_updated: u64,
}

impl SharedState {
    #[must_use]
    fn to_bytes(self) -> [u8; 32] {
        let mut buf = [0u8; 32];
        buf[0..8].copy_from_slice(&self.total_uwh.to_le_bytes());
        buf[8..16].copy_from_slice(&self.total_secs.to_le_bytes());
        buf[16..24].copy_from_slice(&self.current_watts.to_le_bytes());
        buf[24..32].copy_from_slice(&self.last_updated.to_le_bytes());
        buf
    }

    #[must_use]
    fn from_bytes(buf: &[u8; 32]) -> Option<Self> {
        let total_uwh = f64::from_le_bytes(buf[0..8].try_into().ok()?);
        let total_secs = f64::from_le_bytes(buf[8..16].try_into().ok()?);
        let current_watts = f64::from_le_bytes(buf[16..24].try_into().ok()?);
        let last_updated = u64::from_le_bytes(buf[24..32].try_into().ok()?);

        if total_uwh.is_finite() && total_secs.is_finite() && current_watts.is_finite() {
            Some(Self {
                total_uwh,
                total_secs,
                current_watts,
                last_updated,
            })
        } else {
            None
        }
    }
}

fn load_persisted_state() -> (f64, f64) {
    let mut buf = [0u8; 16];
    if let Ok(mut f) = File::open(STATE_FILE_PATH) {
        if f.read_exact(&mut buf).is_ok() {
            if let (Ok(uwh_bytes), Ok(secs_bytes)) = (buf[0..8].try_into(), buf[8..16].try_into()) {
                let uwh = f64::from_le_bytes(uwh_bytes);
                let secs = f64::from_le_bytes(secs_bytes);
                if uwh.is_finite() && secs.is_finite() {
                    return (uwh, secs);
                }
            }
        }
    }
    (0.0, 0.0)
}

fn save_persisted_state(total_uwh: f64, total_secs: f64) {
    let mut buf = [0u8; 16];
    buf[0..8].copy_from_slice(&total_uwh.to_le_bytes());
    buf[8..16].copy_from_slice(&total_secs.to_le_bytes());

    if let Ok(mut f) = OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .open(STATE_TEMP_PATH)
    {
        if f.write_all(&buf).is_ok() && f.sync_all().is_ok() {
            let _ = fs::rename(STATE_TEMP_PATH, STATE_FILE_PATH);
        }
    }
}

fn read_shared_memory() -> Option<SharedState> {
    let mut buf = [0u8; 32];
    let mut file = File::open(SHM_PATH).ok()?;
    file.read_exact(&mut buf).ok()?;
    let state = SharedState::from_bytes(&buf)?;

    let current_time = SystemTime::now().duration_since(UNIX_EPOCH).ok()?.as_secs();

    if current_time.saturating_sub(state.last_updated) <= 3 {
        Some(state)
    } else {
        None
    }
}

#[inline(always)]
fn read_u64_from_file(file: &mut File, buf: &mut [u8; 32]) -> Option<u64> {
    file.seek(SeekFrom::Start(0)).ok()?;
    let n = file.read(buf).ok()?;
    let s = std::str::from_utf8(&buf[..n]).ok()?;
    s.trim().parse::<u64>().ok()
}

#[inline(always)]
fn read_string_from_file(file: &mut File, buf: &mut [u8; 32]) -> Option<String> {
    file.seek(SeekFrom::Start(0)).ok()?;
    let n = file.read(buf).ok()?;
    let s = std::str::from_utf8(&buf[..n]).ok()?;
    Some(s.trim().to_string())
}

#[inline(always)]
fn calculate_slab_energy_charge(units: f64) -> f64 {
    const SLABS: &[(f64, f64)] = &[
        (25.0, 5.20),
        (35.0, 5.90),
        (40.0, 6.75),
        (50.0, 7.40),
        (150.0, 7.50),
    ];
    const ABOVE_300_RATE: f64 = 9.15;

    let mut remaining = units;
    let mut energy_cost = 0.0;

    for &(limit, rate) in SLABS {
        if remaining <= 0.0 {
            break;
        }
        let chunk = remaining.min(limit);
        energy_cost = f64::mul_add(chunk, rate, energy_cost);
        remaining -= chunk;
    }

    if remaining > 0.0 {
        energy_cost = remaining.mul_add(ABOVE_300_RATE, energy_cost);
    }

    energy_cost
}

#[inline(always)]
fn calculate_total_bill(units: f64, elapsed_secs: f64) -> f64 {
    if units <= 0.0 {
        return 0.0;
    }
    let energy_charge = calculate_slab_energy_charge(units);
    let mvca_charge = units * MVCA_PER_UNIT;
    let fixed_charge = FIXED_MONTHLY_CHARGE * (elapsed_secs / MONTH_SECONDS);
    let subtotal = energy_charge + mvca_charge + fixed_charge;
    subtotal * (1.0 + GOVT_DUTY_RATE)
}

#[inline(always)]
const fn write_elapsed_time(total_secs: u64, buf: &mut [u8; 8]) {
    let hours = total_secs / 3600;
    let mins = (total_secs % 3600) / 60;
    let secs = total_secs % 60;

    buf[0] = b'0' + ((hours / 10) % 10) as u8;
    buf[1] = b'0' + (hours % 10) as u8;
    buf[2] = b':';
    buf[3] = b'0' + ((mins / 10) % 10) as u8;
    buf[4] = b'0' + (mins % 10) as u8;
    buf[5] = b':';
    buf[6] = b'0' + ((secs / 10) % 10) as u8;
    buf[7] = b'0' + (secs % 10) as u8;
}

fn register_signals() {
    unsafe {
        libc::signal(libc::SIGINT, handle_signal as *const () as usize);
        libc::signal(libc::SIGTERM, handle_signal as *const () as usize);
        libc::signal(libc::SIGHUP, handle_signal as *const () as usize);
        libc::signal(libc::SIGQUIT, handle_signal as *const () as usize);
    }
}

fn run_daemon() {
    register_signals();

    let (mut total_consumed_uwh, base_elapsed_secs) = load_persisted_state();

    let mut bat_power_file = File::open(BAT_POWER_PATH).ok();
    let mut bat_status_file = File::open(BAT_STATUS_PATH).ok();
    let mut rapl_file = File::open(RAPL_ENERGY_PATH).ok();
    let mut rapl_max_file = File::open(RAPL_MAX_ENERGY_PATH).ok();

    let mut rapl_max_uj = 0u64;
    let mut buf = [0u8; 32];
    if let Some(ref mut f) = rapl_max_file {
        if let Some(val) = read_u64_from_file(f, &mut buf) {
            rapl_max_uj = val;
        }
    }

    let mut shm_file = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .open(SHM_PATH)
        .expect("Failed to create shared memory buffer");

    let session_start = Instant::now();
    let mut last_sample_time = Instant::now();
    let mut prev_watts: f64 = 0.0;
    let mut prev_rapl_uj: Option<u64> = None;
    let mut tick_count: u64 = 0;

    // Initialize RAPL reading if present
    if let Some(ref mut f) = rapl_file {
        if let Some(val) = read_u64_from_file(f, &mut buf) {
            prev_rapl_uj = Some(val);
        }
    }

    while RUNNING.load(Ordering::Relaxed) {
        let now = Instant::now();
        let dt_secs = now.duration_since(last_sample_time).as_secs_f64();
        last_sample_time = now;

        // Check whether battery is discharging or charging
        let status = bat_status_file
            .as_mut()
            .and_then(|f| read_string_from_file(f, &mut buf))
            .unwrap_or_else(|| "Unknown".to_string());

        let mut outflow_watts = 0.0;

        if status == "Discharging" {
            // When discharging on battery, BAT0/power_now is exact true system outflow
            if let Some(ref mut f) = bat_power_file {
                let uw = read_u64_from_file(f, &mut buf).unwrap_or(0);
                outflow_watts = (uw as f64) * 1e-6;
            }
        } else {
            // Plugged in: BAT0/power_now represents battery INFLOW (charging).
            // To report real system OUTFLOW (what the laptop is actually consuming),
            // we read Intel RAPL Package power + baseline motherboard/display overhead.
            if let Some(ref mut f) = rapl_file {
                if let Some(current_rapl) = read_u64_from_file(f, &mut buf) {
                    if let Some(prev) = prev_rapl_uj {
                        let delta_uj = if current_rapl >= prev {
                            current_rapl - prev
                        } else if rapl_max_uj > 0 {
                            (rapl_max_uj - prev) + current_rapl
                        } else {
                            0
                        };

                        if dt_secs > 0.0 {
                            let rapl_watts = (delta_uj as f64 * 1e-6) / dt_secs;
                            outflow_watts = rapl_watts + BASE_SYSTEM_OVERHEAD_WATTS;
                        }
                    }
                    prev_rapl_uj = Some(current_rapl);
                }
            }
        }

        if outflow_watts < 0.0 || !outflow_watts.is_finite() {
            outflow_watts = prev_watts;
        }

        let avg_watts = if prev_watts > 0.0 {
            f64::midpoint(prev_watts, outflow_watts)
        } else {
            outflow_watts
        };
        prev_watts = outflow_watts;

        let delta_uwh = avg_watts * 1e6 * (dt_secs / 3600.0);
        total_consumed_uwh += delta_uwh;

        let current_total_secs = base_elapsed_secs + session_start.elapsed().as_secs_f64();
        let now_unix = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs();

        let state = SharedState {
            total_uwh: total_consumed_uwh,
            total_secs: current_total_secs,
            current_watts: outflow_watts,
            last_updated: now_unix,
        };

        let _ = shm_file.seek(SeekFrom::Start(0));
        let _ = shm_file.write_all(&state.to_bytes());

        tick_count += 1;
        // Autosave every 10 seconds
        if tick_count % 10 == 0 {
            save_persisted_state(total_consumed_uwh, current_total_secs);
        }

        sleep(Duration::from_secs(1));
    }

    // Immediate flush on shutdown
    let final_secs = base_elapsed_secs + session_start.elapsed().as_secs_f64();
    save_persisted_state(total_consumed_uwh, final_secs);
    let _ = fs::remove_file(SHM_PATH);
}

fn run_client_viewer() {
    register_signals();

    let mut time_buf = [0u8; 8];
    let mut stdout = io::stdout().lock();

    while RUNNING.load(Ordering::Relaxed) {
        if let Some(state) = read_shared_memory() {
            let units = state.total_uwh * 1e-9;
            let total_cost = calculate_total_bill(units, state.total_secs);

            write_elapsed_time(state.total_secs as u64, &mut time_buf);
            let time_str = unsafe { std::str::from_utf8_unchecked(&time_buf) };

            let _ = write!(
                stdout,
                "\r{GRAY}[{RESET}{BOLD}{CYAN}{time_str}{RESET}{GRAY}]{RESET} {GRAY}|{RESET} {YELLOW}Outflow:{RESET} {BOLD}{:5.2}W{RESET} {GRAY}|{RESET} {MAGENTA}Units:{RESET} {BOLD}{units:.6} kWh{RESET} {GRAY}|{RESET} {GREEN}Money:{RESET} {BOLD}₹{total_cost:.4}{RESET}   ",
                state.current_watts
            );
            let _ = stdout.flush();
        } else {
            let _ = write!(
                stdout,
                "\r{YELLOW}[Waiting for energy-tracker daemon...]{RESET}   "
            );
            let _ = stdout.flush();
        }

        sleep(Duration::from_secs(1));
    }
    let _ = writeln!(stdout);
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() > 1 {
        match args[1].as_str() {
            "--daemon" => {
                run_daemon();
                return;
            }
            "--reset" => {
                let _ = fs::remove_file(STATE_FILE_PATH);
                let _ = fs::remove_file(SHM_PATH);
                println!("Energy tracker state successfully reset to 0.");
                return;
            }
            "--help" | "-h" => {
                println!("Usage:");
                println!("  energy-tracker          Attach live viewer to daemon");
                println!("  energy-tracker --daemon Run headless background recorder service");
                println!("  energy-tracker --reset  Reset energy and cost counters to 0");
                return;
            }
            _ => {}
        }
    }

    if read_shared_memory().is_some() {
        run_client_viewer();
    } else {
        run_daemon();
    }
}

mod libc {
    pub const SIGINT: i32 = 2;
    pub const SIGTERM: i32 = 15;
    pub const SIGHUP: i32 = 1;
    pub const SIGQUIT: i32 = 3;

    unsafe extern "C" {
        pub fn signal(sig: i32, handler: usize) -> usize;
    }
}
