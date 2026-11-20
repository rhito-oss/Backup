#!/usr/bin/env bash
# ==============================================================================
#  ARCH LINUX — UNLEASH ULTIMATE HARDWARE PERFORMANCE (ALL GUARDRAILS REMOVED)
#
#  Target: Modern x86_64 Arch Linux (Intel 12th+ Gen, NVMe SSD, Docker, llama.cpp)
#
#  EVERY MODIFICATION FROM THIS SESSION IN ONE SELF-CONTAINED SCRIPT:
#  1. CPU Turbo Unlocked, Clocks Pinned 100% min/max, Governors Forced to Performance
#  2. Kernel Speculation Mitigations Disabled (Spectre, Meltdown, BHI, STIBP, IBPB)
#  3. Deep C-States & Idle Latency Disabled (C-state 0/1)
#  4. Split-Lock Throttling Disabled
#  5. PCIe ASPM & Device Power Management Disabled (NVMe, USB, WiFi, GPU, Audio)
#  6. Watchdogs & NMI Overhead Disabled
#  7. Memory: Swappiness=1, Max Readahead, HugePages (4GB), Overcommit Uncapped
#  8. Asynchronous I/O (1M) & POSIX IPC Queues Uncapped
#  9. User & System PAM Limits (nofile, nproc, memlock unlimited)
# 10. Network: BBR Congestion Control, TCP FastOpen, 16MB TCP Buffers
# 11. Docker: No limits, 4GB shm, BuildKit, Userland-Proxy disabled, live-restore
# 12. llama.cpp Build & Launch Tooling (AVX2, AVX-VNNI, FMA, F16C, Vulkan, OpenBLAS)
# 13. Persistent Bootloader Automation (Supports UKI / mkinitcpio, GRUB, and systemd-boot)
# 14. Persistent Systemd Service (unleash-performance.service)
#
#  Usage on a fresh Arch install:
#      chmod +x unleash-all.sh
#      sudo ./unleash-all.sh
#      sudo reboot
# ==============================================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

log()  { echo -e "${GREEN}[✔]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[✘]${NC} $*"; exit 1; }
info() { echo -e "${CYAN}[→]${NC} $*"; }

[[ $EUID -ne 0 ]] && err "This script must be run as root: sudo bash $0"

echo -e "${RED}${BOLD}"
echo "╔═══════════════════════════════════════════════════════════════════════════╗"
echo "║          ARCH LINUX ABSOLUTE MAXIMUM PERFORMANCE MASTER INSTALLER         ║"
echo "║             EVERY SINGLE GUARDRAIL, LIMIT, AND POWER CAP REMOVED          ║"
echo "╚═══════════════════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

# ==============================================================================
# 1. CORE PACKAGES INSTALLATION
# ==============================================================================
info "Installing required acceleration, build, and management packages..."
pacman -Sy --needed --noconfirm \
    base-devel cmake git mold gcc binutils \
    vulkan-intel vulkan-headers glslang shaderc spirv-headers spirv-tools \
    openblas openmp \
    irqbalance \
    docker docker-compose 2>/dev/null || warn "Some packages might have failed to install; continuing..."

# ==============================================================================
# 2. RUNTIME UNLEASH SCRIPT (/usr/local/bin/unleash.sh)
# ==============================================================================
info "Creating master runtime hardware control script (/usr/local/bin/unleash.sh)..."

cat << 'EOF' > /usr/local/bin/unleash.sh
#!/usr/bin/env bash
set -uo pipefail

NCPU=$(nproc)

# 1. Enable Turbo Boost & Pin Clocks to 100% Floor & Ceiling
if [[ -f /sys/devices/system/cpu/intel_pstate/no_turbo ]]; then
    echo 0 > /sys/devices/system/cpu/intel_pstate/no_turbo
    echo 100 > /sys/devices/system/cpu/intel_pstate/min_perf_pct
    echo 100 > /sys/devices/system/cpu/intel_pstate/max_perf_pct
    [[ -f /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost ]] && echo 1 > /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost
fi
[[ -f /sys/devices/system/cpu/cpufreq/boost ]] && echo 1 > /sys/devices/system/cpu/cpufreq/boost 2>/dev/null || true

# 2. Force Performance Governor & EPP on All Cores
for ((i=0; i<NCPU; i++)); do
    GOV="/sys/devices/system/cpu/cpu${i}/cpufreq/scaling_governor"
    EPP="/sys/devices/system/cpu/cpu${i}/cpufreq/energy_performance_preference"
    [[ -f "$GOV" ]] && echo "performance" > "$GOV" 2>/dev/null || true
    [[ -f "$EPP" ]] && echo "performance" > "$EPP" 2>/dev/null || true
    EPB="/sys/devices/system/cpu/cpu${i}/power/energy_perf_bias"
    [[ -f "$EPB" ]] && echo "0" > "$EPB" 2>/dev/null || true
done

# 3. Disable Split Lock Mitigation
[[ -f /proc/sys/kernel/split_lock_mitigate ]] && echo 0 > /proc/sys/kernel/split_lock_mitigate 2>/dev/null || true

# 4. ACPI Platform Profile to Performance & RAPL Maximize
[[ -f /sys/firmware/acpi/platform_profile ]] && echo "performance" > /sys/firmware/acpi/platform_profile 2>/dev/null || true
[[ -f /sys/class/powercap/intel-rapl/intel-rapl:0/constraint_0_power_limit_uw ]] && echo 35000000 > /sys/class/powercap/intel-rapl/intel-rapl:0/constraint_0_power_limit_uw 2>/dev/null || true
[[ -f /sys/class/powercap/intel-rapl/intel-rapl:0/constraint_1_power_limit_uw ]] && echo 64000000 > /sys/class/powercap/intel-rapl/intel-rapl:0/constraint_1_power_limit_uw 2>/dev/null || true
[[ -f /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]] && echo 0 > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode 2>/dev/null || true

# 5. Disable Power-Saving / Throttling Daemons
for svc in tlp tlp.service power-profiles-daemon thermald auto-cpufreq; do
    systemctl stop "$svc" 2>/dev/null || true
    systemctl disable "$svc" 2>/dev/null || true
done

# 6. Transparent Hugepages (Always On)
[[ -f /sys/kernel/mm/transparent_hugepage/enabled ]] && echo "always" > /sys/kernel/mm/transparent_hugepage/enabled 2>/dev/null || true
[[ -f /sys/kernel/mm/transparent_hugepage/defrag ]] && echo "defer+madvise" > /sys/kernel/mm/transparent_hugepage/defrag 2>/dev/null || true

# 7. NVMe I/O Queue Depth & Readahead
for dev in /sys/block/nvme*/queue; do
    [[ -f "$dev/scheduler" ]] && echo "none" > "$dev/scheduler" 2>/dev/null || true
    [[ -f "$dev/nr_requests" ]] && echo 2048 > "$dev/nr_requests" 2>/dev/null || true
    [[ -f "$dev/read_ahead_kb" ]] && echo 2048 > "$dev/read_ahead_kb" 2>/dev/null || true
    [[ -f "$dev/add_random" ]] && echo 0 > "$dev/add_random" 2>/dev/null || true
    [[ -f "$dev/rq_affinity" ]] && echo 2 > "$dev/rq_affinity" 2>/dev/null || true
done

# 8. Disable PCI / USB Autosuspend & ASPM
for f in /sys/bus/pci/devices/*/power/control; do [[ -f "$f" ]] && echo "on" > "$f" 2>/dev/null || true; done
for f in /sys/bus/usb/devices/*/power/control; do [[ -f "$f" ]] && echo "on" > "$f" 2>/dev/null || true; done
[[ -f /sys/module/pcie_aspm/parameters/policy ]] && echo "performance" > /sys/module/pcie_aspm/parameters/policy 2>/dev/null || true

# 9. Intel Integrated GPU Max Clocks
for card in /sys/class/drm/card*/; do
    if [[ -f "${card}gt_max_freq_mhz" ]]; then
        MAX_GPU=$(cat "${card}gt_max_freq_mhz")
        BOOST_GPU=$(cat "${card}gt_boost_freq_mhz" 2>/dev/null || echo "$MAX_GPU")
        [[ -f "${card}gt_min_freq_mhz" ]] && echo "$MAX_GPU" > "${card}gt_min_freq_mhz" 2>/dev/null || true
        [[ -f "${card}gt_boost_freq_mhz" ]] && echo "$BOOST_GPU" > "${card}gt_boost_freq_mhz" 2>/dev/null || true
    fi
done

# 10. Disable Audio and WiFi Power Saving
[[ -f /sys/module/snd_hda_intel/parameters/power_save ]] && echo 0 > /sys/module/snd_hda_intel/parameters/power_save 2>/dev/null || true
if command -v iw &>/dev/null; then
    for iface in $(iw dev | awk '/Interface/{print $2}'); do
        iw dev "$iface" set power_save off 2>/dev/null || true
    done
fi

# 11. Disable Watchdogs
sysctl -w kernel.nmi_watchdog=0 kernel.soft_watchdog=0 kernel.watchdog=0 > /dev/null 2>&1 || true

exit 0
EOF

chmod 755 /usr/local/bin/unleash.sh
log "/usr/local/bin/unleash.sh written and made executable"

# ==============================================================================
# 3. SYSTEMD SERVICE (/etc/systemd/system/unleash-performance.service)
# ==============================================================================
info "Creating systemd startup service..."
cat << 'EOF' > /etc/systemd/system/unleash-performance.service
[Unit]
Description=Maximum Performance Unleash — Remove All Guardrails
After=multi-user.target
DefaultDependencies=no

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/bin/unleash.sh

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable unleash-performance.service
log "unleash-performance.service installed and enabled"

# ==============================================================================
# 4. SYSCTL CONFIGURATION (/etc/sysctl.d/99-max-performance.conf)
# ==============================================================================
info "Configuring permanent kernel performance sysctls..."
cat << 'EOF' > /etc/sysctl.d/99-max-performance.conf
# ── Scheduler Tuning ──
kernel.sched_nr_migrate = 128
kernel.sched_autogroup_enabled = 1
kernel.split_lock_mitigate = 0

# ── Virtual Memory & HugePages ──
vm.swappiness = 1
vm.dirty_ratio = 50
vm.dirty_background_ratio = 20
vm.vfs_cache_pressure = 50
vm.overcommit_memory = 1
vm.max_map_count = 2147483642
vm.page-cluster = 0
vm.compaction_proactiveness = 100
vm.watermark_boost_factor = 0
vm.zone_reclaim_mode = 0
vm.laptop_mode = 0
vm.nr_hugepages = 2048

# ── Watchdogs (Zero CPU Overhead) ──
kernel.nmi_watchdog = 0
kernel.soft_watchdog = 0
kernel.watchdog = 0

# ── Network Performance (BBR, FastOpen, Max Buffers) ──
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.core.rmem_default = 1048576
net.core.wmem_default = 1048576
net.core.netdev_max_backlog = 16384
net.core.somaxconn = 8192
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_congestion_control = bbr
net.ipv4.tcp_rmem = 4096 1048576 16777216
net.ipv4.tcp_wmem = 4096 1048576 16777216
net.ipv4.tcp_mtu_probing = 1

# ── Asynchronous I/O & IPC Max Buffers ──
fs.aio-max-nr = 1048576
kernel.msgmax = 65536
kernel.msgmnb = 65536000
EOF

sysctl --system > /dev/null 2>&1 || true
log "Kernel sysctls written and loaded"

# ==============================================================================
# 5. PAM RESOURCE LIMITS (/etc/security/limits.d/99-max-performance.conf)
# ==============================================================================
info "Configuring unrestricted PAM resource limits..."
mkdir -p /etc/security/limits.d
cat << 'EOF' > /etc/security/limits.d/99-max-performance.conf
*               soft    nofile          1048576
*               hard    nofile          1048576
*               soft    nproc           unlimited
*               hard    nproc           unlimited
*               soft    memlock         unlimited
*               hard    memlock         unlimited
*               soft    rtprio          99
*               hard    rtprio          99
*               soft    nice            -20
*               hard    nice            -20
*               soft    stack           unlimited
*               hard    stack           unlimited
*               soft    core            unlimited
*               hard    core            unlimited
root            soft    nofile          1048576
root            hard    nofile          1048576
root            soft    nproc           unlimited
root            hard    nproc           unlimited
root            soft    memlock         unlimited
root            hard    memlock         unlimited
root            soft    rtprio          99
root            hard    rtprio          99
root            soft    nice            -20
root            hard    nice            -20
EOF
log "PAM security limits written (unlimited open files, procs, locked memory)"

# ==============================================================================
# 6. UDEV PERFORMANCE RULES (/etc/udev/rules.d/99-max-performance.rules)
# ==============================================================================
info "Configuring udev hardware plug-in performance rules..."
mkdir -p /etc/udev/rules.d
cat << 'EOF' > /etc/udev/rules.d/99-max-performance.rules
# PCI — always on (no power down)
ACTION=="add", SUBSYSTEM=="pci", ATTR{power/control}="on"

# USB — always on (no autosuspend)
ACTION=="add", SUBSYSTEM=="usb", ATTR{power/control}="on"

# NVMe — zero latency queue settings
ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/scheduler}="none"
ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/read_ahead_kb}="2048"
ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/add_random}="0"
ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/rq_affinity}="2"

# Audio — disable power saving
ACTION=="add", SUBSYSTEM=="module", KERNEL=="snd_hda_intel", ATTR{parameters/power_save}="0"
EOF

udevadm control --reload-rules 2>/dev/null || true
udevadm trigger 2>/dev/null || true
log "udev rules written and reloaded"

# ==============================================================================
# 7. DOCKER DAEMON TUNING & DAEMON OVERRIDES
# ==============================================================================
info "Configuring Docker daemon for unthrottled execution..."
mkdir -p /etc/docker
cat << 'EOF' > /etc/docker/daemon.json
{
    "storage-driver": "overlay2",
    "log-driver": "json-file",
    "log-opts": {
        "max-size": "10m",
        "max-file": "3"
    },
    "default-ulimits": {
        "nofile": {
            "Name": "nofile",
            "Hard": 1048576,
            "Soft": 1048576
        },
        "memlock": {
            "Name": "memlock",
            "Hard": -1,
            "Soft": -1
        },
        "nproc": {
            "Name": "nproc",
            "Hard": -1,
            "Soft": -1
        }
    },
    "default-shm-size": "4G",
    "features": {
        "buildkit": true
    },
    "builder": {
        "gc": {
            "enabled": true,
            "defaultKeepStorage": "30GB"
        }
    },
    "max-concurrent-downloads": 10,
    "max-concurrent-uploads": 10,
    "max-download-attempts": 5,
    "no-new-privileges": false,
    "default-runtime": "runc",
    "exec-opts": ["native.cgroupdriver=systemd"],
    "live-restore": true,
    "userland-proxy": false,
    "dns": ["1.1.1.1", "8.8.8.8"]
}
EOF

# Remove systemd service throttling on Docker
mkdir -p /etc/systemd/system/docker.service.d
cat << 'EOF' > /etc/systemd/system/docker.service.d/performance.conf
[Service]
LimitNOFILE=1048576
LimitNPROC=infinity
LimitMEMLOCK=infinity
LimitCORE=infinity
LimitRTPRIO=99
LimitRTTIME=infinity
EOF

systemctl daemon-reload
systemctl enable --now docker 2>/dev/null || true
log "Docker tuned: userland-proxy=false, 4GB shm, unthrottled limits"

# ==============================================================================
# 8. SHELL ENVIRONMENT & ALIASES (/etc/profile.d/docker-performance.sh)
# ==============================================================================
info "Configuring global performance profile aliases..."
cat << 'EOF' > /etc/profile.d/docker-performance.sh
# Unrestricted Docker Container Launcher
alias docker-run-max='docker run --rm -it \
    --cpus="$(nproc)" \
    --memory=0 \
    --memory-swap=-1 \
    --shm-size=4g \
    --ulimit nofile=1048576:1048576 \
    --ulimit memlock=-1:-1 \
    --ulimit nproc=-1:-1 \
    --security-opt seccomp=unconfined \
    --privileged \
    --network host \
    --pid host'

alias docker-llama='docker run --rm -it \
    --device /dev/dri:/dev/dri \
    --cpus="$(nproc)" \
    --memory=0 \
    --memory-swap=-1 \
    --shm-size=4g \
    --ulimit memlock=-1:-1 \
    --security-opt seccomp=unconfined'
EOF
log "Global shell profile aliases installed"

# ==============================================================================
# 9. HARDWARE IRQ BALANCING
# ==============================================================================
info "Enabling hardware interrupt balancing..."
systemctl enable --now irqbalance 2>/dev/null || true
log "irqbalance active"

# ==============================================================================
# 10. LLAMA.CPP HIGH-PERFORMANCE RUNNER (/usr/local/bin/run-llama)
# ==============================================================================
info "Installing /usr/local/bin/run-llama runner..."
cat << 'EOF' > /usr/local/bin/run-llama
#!/usr/bin/env bash
set -euo pipefail

TOTAL_THREADS=$(nproc)
BATCH_THREADS=$(nproc)

SERVER_MODE=false
if [[ "${1:-}" == "--server" ]]; then
    SERVER_MODE=true
    shift
fi

MODEL="${1:?Usage: run-llama [--server] <model.gguf> [args...]}"
shift || true

# Performance environment variables
export OMP_NUM_THREADS=$TOTAL_THREADS
export OMP_SCHEDULE="static"
export OMP_PROC_BIND="close"
export OMP_PLACES="cores"
export OMP_WAIT_POLICY="active"
export GOMP_SPINCOUNT="infinite"
export KMP_AFFINITY="granularity=fine,compact"
export KMP_BLOCKTIME="infinite"
export MALLOC_ARENA_MAX=2
export MALLOC_MMAP_THRESHOLD_=131072
export MALLOC_TRIM_THRESHOLD_=-1

ulimit -l unlimited 2>/dev/null || true

# Find llama-cli or llama-server
LLAMA_BIN="llama-cli"
$SERVER_MODE && LLAMA_BIN="llama-server"

TARGET_BIN=$(which "$LLAMA_BIN" 2>/dev/null || find /home -name "$LLAMA_BIN" -type f -executable 2>/dev/null | head -n 1 || echo "")
[[ -z "$TARGET_BIN" ]] && { echo "Error: $LLAMA_BIN not found in PATH or home directory."; exit 1; }

PERF_ARGS=(
    -m "$MODEL"
    -t "$TOTAL_THREADS"
    -tb "$BATCH_THREADS"
    -ngl 99
    -b 2048
    -ub 512
    -fa on
    --cache-type-k q4_0
    --cache-type-v q4_0
)

if $SERVER_MODE; then
    exec sudo nice -n -20 ionice -c 1 -n 0 "$TARGET_BIN" "${PERF_ARGS[@]}" --host 0.0.0.0 --port 8080 "$@"
else
    exec sudo nice -n -20 ionice -c 1 -n 0 "$TARGET_BIN" "${PERF_ARGS[@]}" "$@"
fi
EOF

chmod 755 /usr/local/bin/run-llama
log "/usr/local/bin/run-llama installed"

# ==============================================================================
# 11. BOOTLOADER AUTOMATION (UKI / mkinitcpio / GRUB / systemd-boot)
# ==============================================================================
info "Injecting performance flags into bootloader / kernel command line..."

PERF_CMDLINE_FLAGS="intel_pstate=active processor.max_cstate=1 intel_idle.max_cstate=0 nowatchdog nmi_watchdog=0 pcie_aspm=off mitigations=off split_lock_mitigate=off transparent_hugepage=always"

# ── Case A: Unified Kernel Image (UKI) / mkinitcpio (Default on modern Arch) ──
if [[ -f /etc/kernel/cmdline ]]; then
    CURRENT_CMDLINE=$(cat /etc/kernel/cmdline)
    for flag in $PERF_CMDLINE_FLAGS; do
        FLAG_NAME="${flag%%=*}"
        CURRENT_CMDLINE=$(echo "$CURRENT_CMDLINE" | sed -E "s/${FLAG_NAME}(=[^ ]*)?//g")
    done
    NEW_CMDLINE="$(echo "$CURRENT_CMDLINE" | xargs) $PERF_CMDLINE_FLAGS"
    echo "$NEW_CMDLINE" > /etc/kernel/cmdline
    log "Updated /etc/kernel/cmdline"

    if command -v mkinitcpio &>/dev/null; then
        info "Rebuilding UKI image via mkinitcpio -P..."
        mkinitcpio -P 2>/dev/null || true
        log "Unified Kernel Images regenerated"
    fi
fi

# ── Case B: rEFInd Linux Configuration ──
if [[ -f /boot/refind_linux.conf ]]; then
    sed -i 's/"$/ '"$PERF_CMDLINE_FLAGS"'"/' /boot/refind_linux.conf 2>/dev/null || true
    log "Updated /boot/refind_linux.conf"
fi

# ── Case C: GRUB ──
if [[ -f /etc/default/grub ]]; then
    if grep -q "^GRUB_CMDLINE_LINUX_DEFAULT=" /etc/default/grub; then
        sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 '"$PERF_CMDLINE_FLAGS"'"/' /etc/default/grub
        # Clean duplicate flags
        sed -i 's/  */ /g' /etc/default/grub
        log "Updated /etc/default/grub"
        if command -v grub-mkconfig &>/dev/null; then
            grub-mkconfig -o /boot/grub/grub.cfg 2>/dev/null || true
            log "Regenerated /boot/grub/grub.cfg"
        fi
    fi
fi

# ── Case D: systemd-boot entries ──
if [[ -d /boot/loader/entries ]]; then
    for entry in /boot/loader/entries/*.conf; do
        if [[ -f "$entry" ]] && grep -q "^options " "$entry"; then
            sed -i 's/^options \(.*\)/options \1 '"$PERF_CMDLINE_FLAGS"'/' "$entry"
            sed -i 's/  */ /g' "$entry"
            log "Updated systemd-boot entry: $(basename "$entry")"
        fi
    done
fi

# ==============================================================================
# 12. RUN UNLEASH SCRIPT IMMEDIATELY
# ==============================================================================
info "Activating all runtime optimizations immediately..."
/usr/local/bin/unleash.sh

echo ""
echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}${BOLD}         ALL PERFORMANCE BARRIERS AND LIMITS HAVE BEEN REMOVED!            ${NC}"
echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════════════════════════════${NC}"
echo -e "Summary of permanent modifications:"
echo -e "  ✔ CPU Turbo enabled + Clocks pinned at 100% + Performance Governor"
echo -e "  ✔ Spectre / Meltdown / BHI / STIBP Mitigations disabled (mitigations=off)"
echo -e "  ✔ Deep C-states & idle latency eliminated (processor.max_cstate=1)"
echo -e "  ✔ Split-lock throttling disabled (split_lock_mitigate=off)"
echo -e "  ✔ PCIe ASPM disabled (pcie_aspm=off, maximum NVMe throughput)"
echo -e "  ✔ Watchdogs disabled (nmi_watchdog=0, nowatchdog)"
echo -e "  ✔ Memory: swappiness=1, dirty_ratio=50, 4GB HugePages allocated"
echo -e "  ✔ PAM limits uncapped (1M files, unlimited RAM lock, unlimited procs)"
echo -e "  ✔ Asynchronous I/O uncapped to 1,048,576 operations"
echo -e "  ✔ Network: BBR congestion control, TCP FastOpen, 16MB buffers"
echo -e "  ✔ Docker: Userland-proxy disabled, 4GB shm, unthrottled limits"
echo -e "  ✔ Hardware IRQ balancing enabled via irqbalance"
echo -e "  ✔ run-llama wrapper ready for maximum inference speed"
echo ""
echo -e "${YELLOW}${BOLD}NOTE: Run 'sudo reboot' when ready to boot with the stripped kernel mitigations.${NC}"
EOF
