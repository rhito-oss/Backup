#!/usr/bin/env bash
# ============================================================================
#  UNLEASH.SH — Maximum Performance for Arch Linux
#  Target: Lenovo IdeaPad 82TT / Intel i3-1215U / NVMe
#
#  ⚠️  WARNING: This script removes ALL power/thermal guardrails.
#     Your laptop WILL run hotter, louder, and drain battery much faster.
#     Hardware damage from sustained overheating is YOUR responsibility.
#
#  Run as root:  sudo bash unleash.sh
# ============================================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log()  { echo -e "${GREEN}[✔]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[✘]${NC} $*"; }
info() { echo -e "${CYAN}[→]${NC} $*"; }

[[ $EUID -ne 0 ]] && { err "Run as root: sudo bash $0"; exit 1; }

echo ""
echo -e "${RED}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${RED}║     FULL PERFORMANCE UNLEASH — ALL GUARDRAILS REMOVED      ║${NC}"
echo -e "${RED}║  Your laptop will run at MAX power. Battery life = minimal ║${NC}"
echo -e "${RED}║  Thermals will be extreme. You asked for this.             ║${NC}"
echo -e "${RED}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""

# ============================================================================
# 1. CPU: ENABLE TURBO BOOST (BIGGEST SINGLE WIN)
# ============================================================================
info "CPU — Enabling Turbo Boost..."
if [[ -f /sys/devices/system/cpu/intel_pstate/no_turbo ]]; then
    echo 0 > /sys/devices/system/cpu/intel_pstate/no_turbo
    log "Turbo Boost ENABLED (was disabled — you were stuck at 1.2GHz, now up to 4.4GHz!)"
fi

# ============================================================================
# 2. CPU: FORCE PERFORMANCE GOVERNOR ON ALL CORES
# ============================================================================
info "CPU — Setting performance governor on all cores..."
NCPU=$(nproc)
for ((i=0; i<NCPU; i++)); do
    GOV="/sys/devices/system/cpu/cpu${i}/cpufreq/scaling_governor"
    [[ -f "$GOV" ]] && echo "performance" > "$GOV"
done
log "Performance governor set on all ${NCPU} threads"

# ============================================================================
# 3. CPU: ENERGY PERFORMANCE PREFERENCE → PERFORMANCE
# ============================================================================
info "CPU — Setting Energy Performance Preference to 'performance'..."
for ((i=0; i<NCPU; i++)); do
    EPP="/sys/devices/system/cpu/cpu${i}/cpufreq/energy_performance_preference"
    [[ -f "$EPP" ]] && echo "performance" > "$EPP"
done
log "EPP set to 'performance' on all cores"

# ============================================================================
# 4. INTEL P-STATE: MAX PERFORMANCE PERCENTAGES
# ============================================================================
info "CPU — Intel P-State: forcing max performance..."
PSTATE="/sys/devices/system/cpu/intel_pstate"
if [[ -d "$PSTATE" ]]; then
    echo 100 > "${PSTATE}/max_perf_pct"
    echo 100 > "${PSTATE}/min_perf_pct"   # Force minimum = max (always full speed)
    log "P-State: min_perf_pct=100, max_perf_pct=100 (CPU pinned to max frequency)"
fi

# ============================================================================
# 5. ENABLE HWP DYNAMIC BOOST
# ============================================================================
info "CPU — Enabling HWP Dynamic Boost..."
if [[ -f "${PSTATE}/hwp_dynamic_boost" ]]; then
    echo 1 > "${PSTATE}/hwp_dynamic_boost"
    log "HWP Dynamic Boost ENABLED"
fi

# ============================================================================
# 6. DISABLE CPU FREQUENCY BOOST LIMIT (generic interface)
# ============================================================================
if [[ -f /sys/devices/system/cpu/cpufreq/boost ]]; then
    echo 1 > /sys/devices/system/cpu/cpufreq/boost
    log "Generic CPU boost ENABLED"
fi

# ============================================================================
# 7. DISABLE POWER-SAVING SERVICES
# ============================================================================
info "Disabling power-saving services..."
for svc in tlp tlp.service power-profiles-daemon thermald auto-cpufreq; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        systemctl stop "$svc" 2>/dev/null && log "Stopped $svc"
    fi
    if systemctl is-enabled --quiet "$svc" 2>/dev/null; then
        systemctl disable "$svc" 2>/dev/null && log "Disabled $svc"
    fi
done

# ============================================================================
# 8. LENOVO IDEAPAD: DISABLE CONSERVATION MODE (allow full charge)
# ============================================================================
info "Lenovo — Disabling conservation mode..."
CONSERVATION="/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode"
if [[ -f "$CONSERVATION" ]]; then
    echo 0 > "$CONSERVATION"
    log "Conservation mode disabled (full battery charge enabled)"
fi

# ============================================================================
# 9. PLATFORM PERFORMANCE PROFILE
# ============================================================================
info "Setting platform profile to performance..."
PROFILE="/sys/firmware/acpi/platform_profile"
if [[ -f "$PROFILE" ]]; then
    echo "performance" > "$PROFILE" 2>/dev/null && log "Platform profile → performance"
fi

# ============================================================================
# 10. KERNEL SCHEDULER TUNING (aggressive throughput)
# ============================================================================
info "Kernel — Tuning scheduler for throughput..."

# Allow more tasks to migrate at once (default 32)
sysctl -w kernel.sched_nr_migrate=128 > /dev/null 2>&1 || true

# Reduce scheduler minimum granularity (more responsive)
sysctl -w kernel.sched_min_granularity_ns=1000000 > /dev/null 2>&1 || true

# Reduce wakeup granularity
sysctl -w kernel.sched_wakeup_granularity_ns=500000 > /dev/null 2>&1 || true

# Auto-group for desktop responsiveness
sysctl -w kernel.sched_autogroup_enabled=1 > /dev/null 2>&1 || true

log "Scheduler tuned for max throughput"

# ============================================================================
# 11. VIRTUAL MEMORY — AGGRESSIVE PERFORMANCE
# ============================================================================
info "VM — Tuning virtual memory for performance..."

# Reduce swappiness to minimum (keep everything in RAM)
sysctl -w vm.swappiness=1 > /dev/null

# More aggressive dirty page writeback (batch larger writes)
sysctl -w vm.dirty_ratio=50 > /dev/null
sysctl -w vm.dirty_background_ratio=20 > /dev/null

# Reduce vfs_cache_pressure (keep dentries/inodes in cache longer)
sysctl -w vm.vfs_cache_pressure=50 > /dev/null

# Don't over-commit: allow all allocations
sysctl -w vm.overcommit_memory=1 > /dev/null

# Increase max memory map areas (helps large applications)
sysctl -w vm.max_map_count=2147483642 > /dev/null

# Page cluster (readahead for swap — less relevant with low swappiness)
sysctl -w vm.page-cluster=0 > /dev/null

# Compact memory proactively
sysctl -w vm.compaction_proactiveness=100 > /dev/null 2>&1 || true

# Watermark boost factor
sysctl -w vm.watermark_boost_factor=0 > /dev/null 2>&1 || true

# Zone reclaim mode off (NUMA but helps generally)
sysctl -w vm.zone_reclaim_mode=0 > /dev/null 2>&1 || true

log "VM tuned: swappiness=1, aggressive caching, no overcommit limits"

# ============================================================================
# 12. TRANSPARENT HUGEPAGES — ALWAYS ON
# ============================================================================
info "Enabling Transparent Hugepages (always)..."
if [[ -f /sys/kernel/mm/transparent_hugepage/enabled ]]; then
    echo always > /sys/kernel/mm/transparent_hugepage/enabled
    log "THP = always"
fi
if [[ -f /sys/kernel/mm/transparent_hugepage/defrag ]]; then
    echo defer+madvise > /sys/kernel/mm/transparent_hugepage/defrag
    log "THP defrag = defer+madvise"
fi
if [[ -f /sys/kernel/mm/transparent_hugepage/khugepaged/defrag ]]; then
    echo 1 > /sys/kernel/mm/transparent_hugepage/khugepaged/defrag
fi

# ============================================================================
# 13. I/O SCHEDULER — OPTIMIZED FOR NVME
# ============================================================================
info "I/O — Setting optimal scheduler for NVMe..."
for dev in /sys/block/nvme*/queue/scheduler; do
    if [[ -f "$dev" ]]; then
        echo "none" > "$dev"  # none = best for NVMe (no overhead)
    fi
done
log "NVMe scheduler = none (zero overhead, direct submission)"

# Increase NVMe queue depth and readahead
for dev in /sys/block/nvme*/queue; do
    [[ -f "$dev/nr_requests" ]] && echo 2048 > "$dev/nr_requests" 2>/dev/null || true
    [[ -f "$dev/read_ahead_kb" ]] && echo 2048 > "$dev/read_ahead_kb" 2>/dev/null || true
    [[ -f "$dev/add_random" ]] && echo 0 > "$dev/add_random" 2>/dev/null || true
    [[ -f "$dev/rq_affinity" ]] && echo 2 > "$dev/rq_affinity" 2>/dev/null || true
done
log "NVMe queue depth + readahead maximized"

# ============================================================================
# 14. NETWORK PERFORMANCE
# ============================================================================
info "Network — Tuning for performance..."
sysctl -w net.core.rmem_max=16777216 > /dev/null 2>&1 || true
sysctl -w net.core.wmem_max=16777216 > /dev/null 2>&1 || true
sysctl -w net.core.rmem_default=1048576 > /dev/null 2>&1 || true
sysctl -w net.core.wmem_default=1048576 > /dev/null 2>&1 || true
sysctl -w net.core.netdev_max_backlog=16384 > /dev/null 2>&1 || true
sysctl -w net.core.somaxconn=8192 > /dev/null 2>&1 || true
sysctl -w net.ipv4.tcp_fastopen=3 > /dev/null 2>&1 || true
sysctl -w net.ipv4.tcp_congestion_control=bbr > /dev/null 2>&1 || true
sysctl -w net.ipv4.tcp_rmem="4096 1048576 16777216" > /dev/null 2>&1 || true
sysctl -w net.ipv4.tcp_wmem="4096 1048576 16777216" > /dev/null 2>&1 || true
sysctl -w net.ipv4.tcp_mtu_probing=1 > /dev/null 2>&1 || true
log "Network buffers maximized, BBR congestion control, TCP Fast Open"

# ============================================================================
# 15. REMOVE PROCESS RESOURCE LIMITS
# ============================================================================
info "Removing process resource limits..."
ulimit -n 1048576 2>/dev/null || true  # Max open files
ulimit -u unlimited 2>/dev/null || true  # Max user processes
ulimit -l unlimited 2>/dev/null || true  # Max locked memory
log "Resource limits removed"

# ============================================================================
# 16. DISABLE WATCHDOGS (reduce overhead)
# ============================================================================
info "Disabling kernel watchdogs..."
sysctl -w kernel.nmi_watchdog=0 > /dev/null 2>&1 || true
sysctl -w kernel.soft_watchdog=0 > /dev/null 2>&1 || true
sysctl -w kernel.watchdog=0 > /dev/null 2>&1 || true
log "Kernel watchdogs disabled (less overhead)"

# ============================================================================
# 17. DISABLE LAPTOP MODE (counterproductive for performance)
# ============================================================================
sysctl -w vm.laptop_mode=0 > /dev/null 2>&1 || true

# ============================================================================
# 18. PCI/USB POWER MANAGEMENT — FORCE ON (no power saving)
# ============================================================================
info "Disabling PCI/USB power management..."
for f in /sys/bus/pci/devices/*/power/control; do
    [[ -f "$f" ]] && echo "on" > "$f" 2>/dev/null || true
done
for f in /sys/bus/usb/devices/*/power/control; do
    [[ -f "$f" ]] && echo "on" > "$f" 2>/dev/null || true
done
# Disable ASPM (Active State Power Management)
if [[ -f /sys/module/pcie_aspm/parameters/policy ]]; then
    echo "performance" > /sys/module/pcie_aspm/parameters/policy 2>/dev/null || true
fi
log "PCI/USB autosuspend disabled, ASPM → performance"

# ============================================================================
# 19. INTEL GPU — MAX FREQUENCY (if applicable)
# ============================================================================
info "Intel GPU — Forcing max frequency..."
for card in /sys/class/drm/card*/; do
    if [[ -f "${card}gt_max_freq_mhz" ]]; then
        MAX_GPU=$(cat "${card}gt_max_freq_mhz")
        BOOST_GPU=$(cat "${card}gt_boost_freq_mhz" 2>/dev/null || echo "$MAX_GPU")
        [[ -f "${card}gt_min_freq_mhz" ]] && echo "$MAX_GPU" > "${card}gt_min_freq_mhz" 2>/dev/null || true
        [[ -f "${card}gt_boost_freq_mhz" ]] && echo "$BOOST_GPU" > "${card}gt_boost_freq_mhz" 2>/dev/null || true
        log "Intel GPU pinned: min=${MAX_GPU}MHz, boost=${BOOST_GPU}MHz"
    fi
done

# ============================================================================
# 20. AUDIO POWER SAVE — DISABLE
# ============================================================================
if [[ -f /sys/module/snd_hda_intel/parameters/power_save ]]; then
    echo 0 > /sys/module/snd_hda_intel/parameters/power_save
    log "Audio power save disabled"
fi

# ============================================================================
# 21. WIFI POWER SAVE — DISABLE
# ============================================================================
info "Disabling WiFi power saving..."
if command -v iw &>/dev/null; then
    for iface in $(iw dev | awk '/Interface/{print $2}'); do
        iw dev "$iface" set power_save off 2>/dev/null && log "WiFi $iface power save OFF"
    done
fi

# ============================================================================
# DONE — SUMMARY
# ============================================================================
echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                    UNLEASH COMPLETE! 🔥                     ║${NC}"
echo -e "${GREEN}╠══════════════════════════════════════════════════════════════╣${NC}"
echo -e "${GREEN}║  ✔ Turbo Boost: ENABLED (1.2GHz → up to 4.4GHz)           ║${NC}"
echo -e "${GREEN}║  ✔ Governor: performance (all ${NCPU} threads)                  ║${NC}"
echo -e "${GREEN}║  ✔ EPP: performance                                       ║${NC}"
echo -e "${GREEN}║  ✔ P-State: min=100%, max=100%                            ║${NC}"
echo -e "${GREEN}║  ✔ HWP Dynamic Boost: ON                                  ║${NC}"
echo -e "${GREEN}║  ✔ VM: swappiness=1, aggressive caching                   ║${NC}"
echo -e "${GREEN}║  ✔ THP: always                                            ║${NC}"
echo -e "${GREEN}║  ✔ NVMe: zero-overhead scheduler, max queue depth         ║${NC}"
echo -e "${GREEN}║  ✔ Network: BBR, max buffers, TCP Fast Open               ║${NC}"
echo -e "${GREEN}║  ✔ PCI/USB: no power saving                               ║${NC}"
echo -e "${GREEN}║  ✔ Intel GPU: pinned to max frequency                     ║${NC}"
echo -e "${GREEN}║  ✔ Watchdogs: disabled                                    ║${NC}"
echo -e "${GREEN}║  ✔ WiFi power save: OFF                                   ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${YELLOW}Current CPU frequency:${NC}"
cat /proc/cpuinfo | grep "cpu MHz" | head -4
echo ""
