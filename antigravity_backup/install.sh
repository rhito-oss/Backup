#!/usr/bin/env bash
set -euo pipefail

echo "=========================================================="
echo "  ANTIGRAVITY & AGY CLI COMPLETE RESTORATION SCRIPT"
echo "=========================================================="

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${HOME:-/home/$(whoami)}"

echo "[1/5] Ensuring target directories exist..."
mkdir -p "$TARGET_HOME/.gemini"
mkdir -p "$TARGET_HOME/.gemini/antigravity"
mkdir -p "$TARGET_HOME/.gemini/antigravity-cli"
mkdir -p "$TARGET_HOME/.agents"
mkdir -p "$TARGET_HOME/.config"
mkdir -p "$TARGET_HOME/.config/Antigravity"

echo "[2/5] Restoring .gemini configurations, custom skills, and plugins..."
if [ -f "$SCRIPT_DIR/dot_gemini_config.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/dot_gemini_config.tar.gz" -C "$TARGET_HOME/.gemini"
    echo "  -> Restored ~/.gemini/ (settings, config, skills)"
fi

echo "[3/5] Restoring user agent skills..."
if [ -f "$SCRIPT_DIR/dot_agents_skills.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/dot_agents_skills.tar.gz" -C "$TARGET_HOME/.agents"
    echo "  -> Restored ~/.agents/skills"
fi

echo "[4/5] Restoring Antigravity CLI and Core Chat conversations & databases..."
if [ -f "$SCRIPT_DIR/agy_cli_data.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/agy_cli_data.tar.gz" -C "$TARGET_HOME/.gemini/antigravity-cli"
    echo "  -> Restored ~/.gemini/antigravity-cli/ (conversations, history, summaries.db, MCPs)"
fi

if [ -f "$SCRIPT_DIR/antigravity_core_data.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/antigravity_core_data.tar.gz" -C "$TARGET_HOME/.gemini/antigravity"
    echo "  -> Restored ~/.gemini/antigravity/ (core conversations, chapter titles, summaries.db)"
fi

echo "[5/5] Restoring Antigravity IDE preferences and app state..."
if [ -f "$SCRIPT_DIR/antigravity_ide_config.tar.gz" ]; then
    tar -xzf "$SCRIPT_DIR/antigravity_ide_config.tar.gz" -C "$TARGET_HOME/.config"
    echo "  -> Restored ~/.config/Antigravity and ~/.config/antigravity"
fi

echo "=========================================================="
echo "  RESTORATION COMPLETE!"
echo "  All chats, skills, settings, MCP servers, and IDE state"
echo "  have been successfully restored to: $TARGET_HOME"
echo "=========================================================="
