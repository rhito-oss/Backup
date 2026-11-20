#!/usr/bin/env bash
mkdir -p "$HOME/Pictures/Screenshots"
FILE="$HOME/Pictures/Screenshots/$(date +'%Y-%m-%d_%H-%M-%S').png"

if [ "$1" = "area" ]; then
    GEOM=$(slurp)
    [ -z "$GEOM" ] && exit 0
    grim -g "$GEOM" - | tee "$FILE" | wl-copy --type image/png
else
    grim - | tee "$FILE" | wl-copy --type image/png
fi
