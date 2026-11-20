#!/usr/bin/env bash
# Helper to switch River tags and immediately update Quickshell status
TAG="$1"
[ -z "$TAG" ] && exit 0

BIT_SHIFT=$((TAG - 1))
MASK=$((1 << BIT_SHIFT))

riverctl set-focused-tags "$MASK" 2>/dev/null
echo "$MASK $MASK" > /tmp/river-tags.state

# Fast IPC notification to Quickshell
quickshell ipc call river setFocused "$TAG" 2>/dev/null || qs ipc call river setFocused "$TAG" 2>/dev/null || true
