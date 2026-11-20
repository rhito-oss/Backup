#!/usr/bin/env bash
# River scratchpad toggle script using Tag 32 (bit 31 = 2147483648)
SCRATCH_TAG=$((1 << 31))

case "$1" in
    send)
        # Send active window to scratchpad
        riverctl set-view-tags "$SCRATCH_TAG"
        ;;
    toggle|*)
        # Toggle scratchpad visibility on current output
        riverctl toggle-focused-tags "$SCRATCH_TAG"
        ;;
esac
