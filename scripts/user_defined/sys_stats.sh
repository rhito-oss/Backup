#!/usr/bin/env bash
# System stats fetcher for Quickshell
# Outputs: CPU%|RAM%|DISK%

STAT_FILE="/tmp/.sys_stats_cpu"
read -r _ u n s i w x y z _ < /proc/stat
total=$((u + n + s + i + w + x + y + z))
idle=$((i + w))

cpu_pct=0
if [[ -f "$STAT_FILE" ]]; then
    read -r prev_total prev_idle < "$STAT_FILE"
    diff_total=$((total - prev_total))
    diff_idle=$((idle - prev_idle))
    if [[ $diff_total -gt 0 ]]; then
        diff_used=$((diff_total - diff_idle))
        cpu_pct=$((diff_used * 100 / diff_total))
        if [[ $cpu_pct -lt 0 ]]; then cpu_pct=0; fi
        if [[ $cpu_pct -gt 100 ]]; then cpu_pct=100; fi
    fi
fi
echo "$total $idle" > "$STAT_FILE"

# RAM calculation (used = total - available)
ram_pct=$(awk '/MemTotal/ {total=$2} /MemAvailable/ {avail=$2} END {if (total>0) printf "%d", ((total-avail)*100)/total; else print 0}' /proc/meminfo)

# Root disk space % used and GB free
disk_pct=$(df --output=pcent / 2>/dev/null | tail -n 1 | tr -dc '0-9')
[[ -z "$disk_pct" ]] && disk_pct=0

disk_free_gb=$(df -k / 2>/dev/null | awk 'NR==2 {printf "%.1f", $4 / 1048576}')
[[ -z "$disk_free_gb" ]] && disk_free_gb="0"

echo "${cpu_pct}|${ram_pct}|${disk_pct}|${disk_free_gb}"
