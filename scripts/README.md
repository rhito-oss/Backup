# Scripts & Startup Automation Backup

Comprehensive repository of all user-defined desktop utilities, system startup units, and AI agent runtime wrappers.

## Directory Structure

### 1. `user_defined/` (Desktop, Audio, Hardware, & Window Manager Utilities)
- `unleash-all.sh`: System-wide CPU and cache performance unlock script.
- `strap.sh`: Base bootstrap environment installer.
- `setup-loud-audio.sh`: Custom Pipewire hardware volume and gain booster.
- `setup-lid-awake.sh`: Laptop lid close inhibition script.
- `optimize-boot.sh`: Boot time and systemd analyzer & optimizer.
- `power-profile-handler.sh`: Dynamic governor and battery saving daemon script.
- `qs-battery-time.sh`: Quickshell battery telemetry provider.
- `river-*`: River Wayland WM automation (smart borders, tags, scratchpad, bar).
- `set-session`: Session launcher.
- `screenshot.sh` & `cliphist-rofi.sh`: Wayland screenshot & clipboard manager.
- `sys_stats.sh` & `weather.sh`: Status bar metrics generators.

### 2. `system_startup/` (Systemd Services)
- `unleash-performance.service`: Multi-user target service for kernel/CPU performance tuning.
- `sparkbox-boot.service`: Container infrastructure initialization on startup.
- `powertop.service`: Automated runtime power parameter tuning.
- `energy-tracker.service`: User-level systemd unit for continuous energy tracking.

### 3. `ai_agent_defined/` (AI Agent Wrapper & Runtime Bridges)
- `computer-use-linux-wrapper`: Sandbox container and display wrapper for AI agent computer use.
- `hermes`, `hermes-acp`, `hermes-agent`: AI agent protocol dispatchers and runners.

## Quick Installation on a New Machine
To restore all user scripts to `~/.local/bin/`:
```bash
cp user_defined/* ai_agent_defined/* ~/.local/bin/
chmod +x ~/.local/bin/*
```
To restore system services:
```bash
sudo cp system_startup/unleash-performance.service /etc/systemd/system/
sudo systemctl daemon-reload
```
