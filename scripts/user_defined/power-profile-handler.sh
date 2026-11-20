#!/usr/bin/env bash
# ============================================================================
#  Dynamic Dual-Engine: Extreme Performance vs. Extreme Power Saving
#  Handles automatic transitions via udev or manual invocation
# ============================================================================

set -uo pipefail

MODE="${1:-}"

safe_write() {
    local val="$1"
    local file="$2"
    [[ -f "$file" ]] && echo "$val" > "$file" 2>/dev/null || true
}

case "$MODE" in
    performance)
        # 1. Bring ALL 8 CPU threads back online
        for cpu in /sys/devices/system/cpu/cpu[1-7]/online; do
            safe_write 1 "$cpu"
        done

        # 2. Power Profiles Daemon
        command -v powerprofilesctl &>/dev/null && powerprofilesctl set performance 2>/dev/null || true

        # 3. CPU Turbo & Clocks: Max boost (up to 4.4GHz)
        safe_write 0 /sys/devices/system/cpu/intel_pstate/no_turbo
        safe_write 1 /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost
        safe_write 100 /sys/devices/system/cpu/intel_pstate/min_perf_pct
        safe_write 100 /sys/devices/system/cpu/intel_pstate/max_perf_pct

        for gov in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
            safe_write "performance" "$gov"
        done
        for epp in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
            safe_write "performance" "$epp"
        done

        if [[ -f /sys/devices/system/cpu/cpufreq/boost ]]; then
            safe_write 1 /sys/devices/system/cpu/cpufreq/boost
        fi

        # 4. Intel Iris Xe GPU: Pinned to max frequency (1100MHz)
        for card in /sys/class/drm/card*/; do
            MAX_GPU=$(cat "${card}gt_RP0_freq_mhz" 2>/dev/null || cat "${card}gt_max_freq_mhz" 2>/dev/null || echo 1100)
            safe_write "$MAX_GPU" "${card}gt_min_freq_mhz"
            safe_write "$MAX_GPU" "${card}gt_max_freq_mhz"
            safe_write "$MAX_GPU" "${card}gt_boost_freq_mhz"
        done

        # 5. Disable Device Power Saving (Max Bus Throughput)
        for pci in /sys/bus/pci/devices/*/power/control; do safe_write "on" "$pci"; done
        for usb in /sys/bus/usb/devices/*/power/control; do safe_write "on" "$usb"; done
        safe_write "performance" /sys/module/pcie_aspm/parameters/policy
        safe_write 0 /sys/module/snd_hda_intel/parameters/power_save
        safe_write "N" /sys/module/snd_hda_intel/parameters/power_save_controller

        # 6. NVMe & Storage: Zero latency, max readahead
        for dev in /sys/block/nvme*/queue/scheduler; do safe_write "none" "$dev"; done
        for dev in /sys/block/nvme*/queue/read_ahead_kb; do safe_write 2048 "$dev"; done
        for dev in /sys/class/scsi_host/host*/link_power_management_policy; do safe_write "max_performance" "$dev"; done

        # 7. WiFi Power Saving: OFF
        if command -v iw &>/dev/null; then
            for iface in $(iw dev 2>/dev/null | awk '/Interface/{print $2}'); do
                iw dev "$iface" set power_save off 2>/dev/null || true
            done
        fi

        # 8. Kernel VM & Scheduler: High Throughput
        sysctl -w vm.laptop_mode=0 >/dev/null 2>&1 || true
        sysctl -w vm.dirty_writeback_centisecs=500 >/dev/null 2>&1 || true
        sysctl -w vm.dirty_ratio=50 >/dev/null 2>&1 || true
        sysctl -w vm.dirty_background_ratio=20 >/dev/null 2>&1 || true
        sysctl -w vm.swappiness=1 >/dev/null 2>&1 || true
        sysctl -w kernel.sched_autogroup_enabled=1 >/dev/null 2>&1 || true

        # 9. Platform Profile
        safe_write "performance" /sys/firmware/acpi/platform_profile
        ;;

    powersave)
        # 1. Kill all container processes & services immediately
        if command -v docker &>/dev/null; then
            docker kill $(docker ps -q) >/dev/null 2>&1 || true
            systemctl stop docker.socket docker.service containerd.service >/dev/null 2>&1 || true
        fi
        if command -v podman &>/dev/null; then
            podman stop -a -t 0 >/dev/null 2>&1 || true
        fi

        # 2. Power Profiles Daemon
        command -v powerprofilesctl &>/dev/null && powerprofilesctl set power-saver 2>/dev/null || true

        # 3. CPU Core Offlining: Offline Hyperthread Sibling threads (CPUs 1, 3)
        # Keeps Core 0 (P-core) + Cores 4, 5, 6, 7 (E-cores) active to cut core leakage power
        safe_write 0 /sys/devices/system/cpu/cpu1/online
        safe_write 0 /sys/devices/system/cpu/cpu3/online

        # 4. CPU Clocks & Power: Hard clamp to lowest floor
        safe_write 1 /sys/devices/system/cpu/intel_pstate/no_turbo
        safe_write 0 /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost
        safe_write 10 /sys/devices/system/cpu/intel_pstate/min_perf_pct
        safe_write 40 /sys/devices/system/cpu/intel_pstate/max_perf_pct

        for gov in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
            safe_write "powersave" "$gov"
        done
        for epp in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
            safe_write "power" "$epp"
        done

        if [[ -f /sys/devices/system/cpu/cpufreq/boost ]]; then
            safe_write 0 /sys/devices/system/cpu/cpufreq/boost
        fi

        # 5. Intel Iris Xe GPU: Drop to absolute hardware minimum (100MHz)
        for card in /sys/class/drm/card*/; do
            MIN_GPU=$(cat "${card}gt_RPn_freq_mhz" 2>/dev/null || cat "${card}gt_min_freq_mhz" 2>/dev/null || echo 100)
            safe_write "$MIN_GPU" "${card}gt_min_freq_mhz"
            safe_write "$MIN_GPU" "${card}gt_max_freq_mhz"
            safe_write "$MIN_GPU" "${card}gt_boost_freq_mhz"
        done

        # 6. Peripheral & Bus Power Saving: Aggressive autosuspend
        for pci in /sys/bus/pci/devices/*/power/control; do safe_write "auto" "$pci"; done
        for usb in /sys/bus/usb/devices/*/power/control; do safe_write "auto" "$usb"; done
        safe_write "powersave" /sys/module/pcie_aspm/parameters/policy
        safe_write 1 /sys/module/snd_hda_intel/parameters/power_save
        safe_write "Y" /sys/module/snd_hda_intel/parameters/power_save_controller

        # 7. WiFi Power Saving: ON
        if command -v iw &>/dev/null; then
            for iface in $(iw dev 2>/dev/null | awk '/Interface/{print $2}'); do
                iw dev "$iface" set power_save on 2>/dev/null || true
            done
        fi

        # 8. Storage, NVMe & Kernel VM (Extend writeback interval so disk sleeps)
        for dev in /sys/block/nvme*/queue/read_ahead_kb; do safe_write 128 "$dev"; done
        for dev in /sys/class/scsi_host/host*/link_power_management_policy; do
            safe_write "med_power_with_dipm" "$dev"
        done

        sysctl -w vm.laptop_mode=5 >/dev/null 2>&1 || true
        sysctl -w vm.dirty_writeback_centisecs=6000 >/dev/null 2>&1 || true
        sysctl -w vm.dirty_ratio=20 >/dev/null 2>&1 || true
        sysctl -w vm.dirty_background_ratio=5 >/dev/null 2>&1 || true
        sysctl -w vm.swappiness=10 >/dev/null 2>&1 || true

        # 9. Platform Profile: Low-power
        safe_write "low-power" /sys/firmware/acpi/platform_profile
        ;;

    *)
        echo "Usage: $0 {performance|powersave}"
        exit 1
        ;;
esac
