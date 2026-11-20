#!/usr/bin/env bash
# River Smart Borders Daemon
# Automatically disables borders when only 1 window is visible on the focused tag.
# Reverts to 2px borders when multiple windows are open.

DEFAULT_BORDER=2
STATE_FILE="/tmp/river-smart-borders.state"

apply_borders() {
    local target_width="$1"
    local current_width
    current_width=$(cat "$STATE_FILE" 2>/dev/null || echo "-1")

    if [ "$target_width" != "$current_width" ]; then
        riverctl border-width "$target_width" 2>/dev/null
        echo "$target_width" > "$STATE_FILE"
    fi
}

# If lswt is available, monitor Wayland toplevel surfaces
if command -v lswt >/dev/null 2>&1; then
    while true; do
        count=$(lswt -t 2>/dev/null | wc -l)
        if [ "$count" -le 1 ]; then
            apply_borders 0
        else
            apply_borders "$DEFAULT_BORDER"
        fi
        sleep 0.5
    done
else
    # Fallback default: maintain clean 2px Catppuccin Mauve border
    apply_borders "$DEFAULT_BORDER"
fi
