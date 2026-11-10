#!/usr/bin/env nu

let target = "x86_64-unknown-linux-musl"
let pkg_name = if ("package" in (open Cargo.toml)) {
  let toml = (open Cargo.toml)
  if ("bin" in $toml) and (($toml.bin | length) > 0) {
    ($toml.bin | first | get name)
  } else {
    ($toml.package.name)
  }
} else {
  "app"
}

let bin = $"target/($target)/release/($pkg_name)"
let pgo_dir = "/tmp/pgo_telemetry"
let handler_c = "/tmp/pgo_handler.c"
let handler_o = "/tmp/pgo_handler.o"

$env.CC_x86_64_unknown_linux_musl = "clang"
$env.CFLAGS_x86_64_unknown_linux_musl = "-target x86_64-unknown-linux-musl"
$env.CC = "clang"
$env.CFLAGS = "-target x86_64-unknown-linux-musl"
$env.CARGO_PROFILE_RELEASE_STRIP = "true"

"#include <signal.h>
#include <stdlib.h>
#include <unistd.h>
__attribute__((weak)) int __llvm_profile_write_file(void);
static void sig_handler(int sig) {
    if (__llvm_profile_write_file) {
        __llvm_profile_write_file();
    }
    _exit(0);
}
__attribute__((constructor))
static void init_handler(void) {
    signal(SIGTERM, sig_handler);
    signal(SIGINT, sig_handler);
}
" | save -f $handler_c
clang -target $target -c $handler_c -o $handler_o

let has_mold = ((which mold | length) > 0)
let linker_flag = if $has_mold { "-Clink-arg=-fuse-ld=mold" } else { "-Clink-arg=-fuse-ld=lld" }

let opt_flags = [
  "-Ctarget-cpu=native"
  "-Ctarget-feature=+avx2,+fma,+bmi1,+bmi2,+lzcnt,+popcnt"
  "-Cforce-frame-pointers=no"
  "-Cforce-unwind-tables=no"
  $linker_flag
  "-Clink-arg=-Wl,-O3,--gc-sections"
  "-Cllvm-args=-enable-dfa-jump-thread"
  # "-Cllvm-args=-align-all-functions=32"
  # "-Cllvm-args=-align-all-nofallthru-blocks=32"
  "-Zinline-mir=yes"
  "-Zmir-opt-level=4"
  $"-Clink-arg=($handler_o)"
]

$env.RUSTFLAGS = ($opt_flags | str join " ")

print $"(ansi yellow)✨ Formatting code with rustfmt...(ansi reset)"
cargo fmt

print $"(ansi yellow)🔧 Auto-fixing Clippy suggestions...(ansi reset)"
cargo +nightly clippy ...[
  --fix
  --allow-no-vcs
  --target $target
  --release
  --all-targets
  --no-deps
  --
  -W clippy::perf
  -W clippy::pedantic
  -W clippy::nursery
  -A clippy::std_instead_of_core
  -A clippy::str_to_string
  -A clippy::match_same_arms
]

print $"\n(ansi yellow)🔍 Running Clippy size & performance audit...(ansi reset)\n"
cargo +nightly clippy ...[
  --target $target
  --release
  --all-targets
  --no-deps
  --
  -W clippy::perf
  -W clippy::pedantic
  -W clippy::nursery
  -W clippy::large_enum_variant
  -W clippy::large_stack_arrays
  -W clippy::format_push_string
  -W clippy::alloc_instead_of_core
  -W clippy::clone_on_ref_ptr
  -A renamed-and-removed-lints
  -A clippy::std_instead_of_core
  -A clippy::str_to_string
  -A clippy::match_same_arms
]

rm -rf $pgo_dir
mkdir $pgo_dir

print $"\n(ansi yellow)⚡ Step 1: Building binary with PGO instrumentation...(ansi reset)\n"
let pgo_gen_flags = ([
  $"-Cprofile-generate=($pgo_dir)"
  ...$opt_flags
] | str join " ")

with-env { RUSTFLAGS: $pgo_gen_flags, CARGO_PROFILE_RELEASE_STRIP: "none" } {
  cargo +nightly build --target $target --release
}

print $"(ansi yellow)⚡ Step 2: Generating execution telemetry...(ansi reset)"
for _ in 1..5 {
  with-env { LLVM_PROFILE_FILE: $"($pgo_dir)/run_%m_%p.profraw" } {
    bash -c $"
      ($bin) &
      PID=$!
      sleep 0.2
      if kill -0 $PID 2>/dev/null; then
        curl -s --connect-timeout 0.1 'http://127.0.0.1:3000/' >/dev/null 2>&1 || true
        curl -s --connect-timeout 0.1 'http://127.0.0.1:3000/weather?lat=40.71&lon=-74.01' >/dev/null 2>&1 || true
        kill -TERM $PID 2>/dev/null || true
        wait $PID 2>/dev/null || true
      else
        wait $PID 2>/dev/null || true
      fi
    "
  }
}

print $"(ansi yellow)⚡ Step 3: Merging profile telemetry with llvm-profdata...(ansi reset)"
llvm-profdata merge -output=($"($pgo_dir)/merged.profdata") $pgo_dir

print $"(ansi yellow)⚡ Step 4: Compiling final ultra-optimized release binary...(ansi reset)\n"
let pgo_use_flags = ([
  $"-Cprofile-use=($pgo_dir)/merged.profdata"
  ...$opt_flags
] | str join " ")

with-env { RUSTFLAGS: $pgo_use_flags } {
  cargo +nightly build --target $target --release
}

strip --strip-all $bin

rm -rf $pgo_dir

let size_bytes = (ls $bin | get size | first | into int)
let size_kb = (($size_bytes / 1024.0) | math round --precision 2)

let elf_sections = (do { llvm-size -A $bin } | complete).stdout
def get_sec [name: string] {
  let t1 = $".($name)"
  let t2 = $name
  let m = ($elf_sections | lines | where { |l|
    let s = ($l | split row -r '\s+' | get 0? | default "")
    ($s == $t1) or ($s == $t2)
  })
  if ($m | is-empty) { 0 } else { $m | get 0? | split row -r '\s+' | get 1? | default "0" | into int }
}
let text_bytes = (get_sec "text")
let rodata_bytes = (get_sec "rodata")
let data_bytes = (get_sec "data")
let bss_bytes = (get_sec "bss")

let ldd_out = (do { ldd $bin } | complete).stdout
let dylib_count = ($ldd_out | lines | where { |it| ($it | str contains "=>") or ($it | str contains "ld-linux") } | length)

let file_info = (do { file $bin } | complete).stdout
let is_stripped = if ($file_info | str contains "stripped") and (not ($file_info | str contains "not stripped")) {
  "stripped"
} else {
  "not stripped"
}

let run_capture = (do {
  /usr/bin/time -f "%P|%M|%F|%R|%c|%w|%I|%O|%X|%D" timeout -s TERM 0.2s $bin
} | complete)

let stdout_bytes = ($run_capture.stdout | str length)
let t_metrics = ($run_capture.stderr | lines | last | str trim | split row "|")
let single_cpu_pct = $t_metrics.0
let single_max_ram = $"($t_metrics.1) KB"
let maj_faults = $t_metrics.2
let min_faults = $t_metrics.3
let ctx_invol = $t_metrics.4
let ctx_vol = $t_metrics.5
let fs_inputs = $t_metrics.6
let fs_outputs = $t_metrics.7
let shared_text = $"($t_metrics.8) KB"
let unshared_data = $"($t_metrics.9) KB"

hyperfine -N --metrics all --warmup 2 --runs 10 --style none -i $"timeout -s TERM 0.05s ($bin)" --export-json /tmp/hf.json
let hf_raw = (open /tmp/hf.json)
rm /tmp/hf.json

let res = ($hf_raw.results | first)
let s = $res.summary

def fmt_dur [v: float] {
  (($v * 1_000_000_000.0) | into int | into duration)
}

let wall_mean = (fmt_dur $s.time_wall_clock.mean)
let wall_stddev = (fmt_dur $s.time_wall_clock.stddev)
let wall_median = (fmt_dur $s.time_wall_clock.median)
let wall_min = (fmt_dur $s.time_wall_clock.min)
let wall_max = (fmt_dur $s.time_wall_clock.max)

let sorted_times = ($res.measurements.time_wall_clock.value | sort)
let total_samples = ($sorted_times | length)
let p95_idx = ((($total_samples * 0.95) | into int) - 1)
let p99_idx = ((($total_samples * 0.99) | into int) - 1)
let p95_val = (fmt_dur ($sorted_times | get $p95_idx))
let p99_val = (fmt_dur ($sorted_times | get $p99_idx))

let cpu_mean = (fmt_dur $s.time_cpu.mean)
let user_mean = (fmt_dur $s.time_user.mean)
let sys_mean = (fmt_dur $s.time_system.mean)
let rss_mean_kb = (($s.memory_peak_resident.mean / 1024.0) | math round --precision 2)
let rss_max_kb = (($s.memory_peak_resident.max / 1024.0) | math round --precision 2)

let cycles_mean = ($s.cpu_cycles.mean | math round --precision 0)
let instrs_mean = ($s.instructions.mean | math round --precision 0)
let ipc = if $s.cpu_cycles.mean > 0 {
  ($s.instructions.mean / $s.cpu_cycles.mean | math round --precision 2)
} else {
  0.0
}

let cache_refs = ($s.cache_references.mean | math round --precision 0)
let cache_miss = ($s.cache_misses.mean | math round --precision 0)
let cache_miss_pct = if $s.cache_references.mean > 0 {
  (($s.cache_misses.mean / $s.cache_references.mean) * 100.0 | math round --precision 2)
} else {
  0.0
}
let branch_miss = ($s.branch_misses.mean | math round --precision 0)

clear 

print $"\n(ansi blue)📁 Binary Anatomy & Size:[($bin)](ansi reset)"
print $"   • Total File Size:     (ansi green)($size_kb) KB(ansi reset) [($size_bytes) bytes]"
print $"   • ELF Sections:        (ansi white).text(ansi reset) = (ansi green)($text_bytes)(ansi reset) B, (ansi white).rodata(ansi reset) = (ansi green)($rodata_bytes)(ansi reset) B, (ansi white).data(ansi reset) = (ansi green)($data_bytes)(ansi reset) B, (ansi white).bss(ansi reset) = (ansi green)($bss_bytes)(ansi reset) B"
print $"   • Dynamic Linkage:     (ansi green)($dylib_count)(ansi reset) shared objects [($is_stripped)]"
print $"(ansi dark_gray)────────────────────────────────────────────────────────(ansi reset)"
print $"(ansi yellow)⏱  Multi-Run Statistical Latency [10 runs]:(ansi reset)"
print $"   • Mean ± Stddev:       (ansi green)($wall_mean)(ansi reset) ± (ansi cyan)($wall_stddev)(ansi reset)"
print $"   • Median:              (ansi green)($wall_median)(ansi reset)"
print $"   • Min / Max:           (ansi green)($wall_min)(ansi reset) / (ansi green)($wall_max)(ansi reset)"
print $"   • P95 Tail Latency:    (ansi green)($p95_val)(ansi reset)"
print $"   • P99 Tail Latency:    (ansi green)($p99_val)(ansi reset)"
print $"(ansi dark_gray)────────────────────────────────────────────────────────(ansi reset)"
print $"(ansi yellow)⚡ CPU Time & Resource Breakdown:(ansi reset)"
print $"   • Total CPU [Mean]:    (ansi green)($cpu_mean)(ansi reset)"
print $"   • User Space [Mean]:   (ansi green)($user_mean)(ansi reset)"
print $"   • Kernel Space [Mean]: (ansi green)($sys_mean)(ansi reset)"
print $"   • Single-Run Util:     (ansi green)($single_cpu_pct)(ansi reset)"
print $"(ansi dark_gray)────────────────────────────────────────────────────────(ansi reset)"
print $"(ansi yellow)🧠 Memory & Storage Footprint:(ansi reset)"
print $"   • Peak RSS [Mean]:     (ansi green)($rss_mean_kb) KB(ansi reset)"
print $"   • Peak RSS [Max]:      (ansi green)($rss_max_kb) KB(ansi reset)"
print $"   • Shared / Unshared:   (ansi green)($shared_text)(ansi reset) text / (ansi green)($unshared_data)(ansi reset) data"
print $"   • Stdout Emitted:      (ansi green)($stdout_bytes)(ansi reset) bytes"
print $"   • Block Disk I/O:      (ansi green)($fs_inputs)(ansi reset) reads, (ansi green)($fs_outputs)(ansi reset) writes"
print $"(ansi dark_gray)────────────────────────────────────────────────────────(ansi reset)"
print $"(ansi yellow)🔬 Hardware Performance Counters:(ansi reset)"
print $"   • CPU Cycles [Mean]:   (ansi green)($cycles_mean)(ansi reset)"
print $"   • Instructions [Mean]: (ansi green)($instrs_mean)(ansi reset)"
print $"   • IPC [Instr/Cycle]:   (ansi green)($ipc)(ansi reset)"
print $"   • Cache Misses [Mean]: (ansi green)($cache_miss)(ansi reset) / (ansi white)($cache_refs)(ansi reset) [($cache_miss_pct)%]"
print $"   • Branch Misses [Mean]:(ansi green)($branch_miss)(ansi reset)"
print $"(ansi dark_gray)────────────────────────────────────────────────────────(ansi reset)"
print $"(ansi yellow)⚙  Kernel Events [Single Run]:(ansi reset)"
print $"   • Page Faults:         (ansi green)($min_faults) minor(ansi reset), (ansi green)($maj_faults) major(ansi reset)"
print $"   • Context Switches:    (ansi green)($ctx_invol) involuntary(ansi reset), (ansi green)($ctx_vol) voluntary(ansi reset)"
print $"(ansi dark_gray)────────────────────────────────────────────────────────(ansi reset)"
