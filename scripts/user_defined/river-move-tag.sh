#!/usr/bin/env bash
# Move focused view to tag and update Quickshell
TAG="$1"
[ -z "$TAG" ] && exit 0
BIT_SHIFT=$((TAG - 1))
MASK=$((1 << BIT_SHIFT))

riverctl set-view-tags "$MASK" 2>/dev/null
quickshell ipc call river setOccupied "$TAG" 2>/dev/null || true
