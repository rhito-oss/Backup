#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${HOME:-/home/$(whoami)}"

echo "=========================================================="
echo "  PROJECTS RESTORATION SCRIPT"
echo "=========================================================="
echo "Target Home: $TARGET_HOME"

# 1. Antigravity projects
if [ -f "$SCRIPT_DIR/antigravity.tar.gz.part00" ]; then
    echo "Reassembling and extracting antigravity workspace..."
    cat "$SCRIPT_DIR"/antigravity.tar.gz.part* | tar -xz -C "$TARGET_HOME"
    echo "  -> Restored $TARGET_HOME/antigravity"
fi

# 2. Apex
if [ -f "$SCRIPT_DIR/Apex.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/Apex.tar.gz" -C "$TARGET_HOME"
    echo "  -> Restored $TARGET_HOME/Apex"
fi

# 3. Course
if [ -f "$SCRIPT_DIR/course.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/course.tar.gz" -C "$TARGET_HOME"
    echo "  -> Restored $TARGET_HOME/course"
fi

# 4. Energy-tracker
if [ -f "$SCRIPT_DIR/energy-tracker.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/energy-tracker.tar.gz" -C "$TARGET_HOME"
    echo "  -> Restored $TARGET_HOME/energy-tracker"
fi

# 5. Topcoat-Shadcn
if [ -f "$SCRIPT_DIR/Topcoat-Shadcn.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/Topcoat-Shadcn.tar.gz" -C "$TARGET_HOME"
    echo "  -> Restored $TARGET_HOME/Topcoat-Shadcn"
fi

# 6. Zuppy
if [ -f "$SCRIPT_DIR/zuppy.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/zuppy.tar.gz" -C "$TARGET_HOME"
    echo "  -> Restored $TARGET_HOME/zuppy"
fi

# 7. lvkit
if [ -f "$SCRIPT_DIR/lvkit.tar.gz" ]; then
    mkdir -p "$TARGET_HOME/Downloads"
    tar -xzf "$SCRIPT_DIR/lvkit.tar.gz" -C "$TARGET_HOME/Downloads"
    echo "  -> Restored $TARGET_HOME/Downloads/lvkit"
fi

echo "=========================================================="
echo "  ALL PROJECTS RESTORED SUCCESSFULLY!"
echo "=========================================================="
