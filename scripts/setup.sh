#!/usr/bin/env bash
# ==============================================================================
# Master Setup & Provisioning Script for Fresh Arch Linux
# Repository: https://github.com/rhito-oss/Backup
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "======================================================================"
echo "          🚀 Starting Complete System Provisioning                    "
echo "======================================================================"

# ------------------------------------------------------------------------------
# 1. Base Development Tools, Desktop Utilities, Audio, Hardware & Drivers
# ------------------------------------------------------------------------------
echo ""
echo "==> [1/9] Installing base packages, audio stack, hardware drivers & tools..."
sudo pacman -S --needed --noconfirm \
    base-devel \
    git \
    curl \
    wget \
    cmake \
    uv \
    hyperfine \
    fontconfig \
    docker \
    docker-compose \
    docker-buildx \
    btop \
    yazi \
    nushell \
    foot \
    rofi \
    grim \
    slurp \
    wl-clipboard \
    cliphist \
    wtype \
    ydotool \
    brightnessctl \
    playerctl \
    hyprpaper \
    xdg-utils \
    pipewire \
    pipewire-pulse \
    pipewire-alsa \
    pipewire-jack \
    wireplumber \
    intel-media-driver \
    libva-intel-driver \
    vulkan-intel \
    sof-firmware \
    linux-firmware \
    intel-ucode \
    power-profiles-daemon \
    powertop \
    cpupower \
    zram-generator

# ------------------------------------------------------------------------------
# 2. System Services: Docker, Audio, Power, Networking & Performance Tuning
# ------------------------------------------------------------------------------
echo ""
echo "==> [2/9] Configuring and enabling system services..."

# Essential System Services
sudo systemctl enable --now docker.service || true
sudo usermod -aG docker "$USER" || true
sudo systemctl enable --now NetworkManager.service || true
sudo systemctl enable --now bluetooth.service || true
sudo systemctl enable --now systemd-timesyncd.service || true
sudo systemctl enable --now power-profiles-daemon.service || true
sudo systemctl enable --now fail2ban.service 2>/dev/null || true
sudo systemctl enable --now irqbalance.service 2>/dev/null || true
sudo systemctl enable --now sshd.service 2>/dev/null || true

# User audio and standard dirs
systemctl --user enable --now wireplumber.service 2>/dev/null || true
systemctl --user enable --now xdg-user-dirs.service 2>/dev/null || true

# Unleash Performance Tuning Script & Service
if [ -f "$REPO_DIR/system/scripts/unleash.sh" ]; then
    echo "    Deploying /usr/local/bin/unleash.sh..."
    sudo cp "$REPO_DIR/system/scripts/unleash.sh" /usr/local/bin/unleash.sh
    sudo chmod +x /usr/local/bin/unleash.sh
fi

if [ -f "$REPO_DIR/system/systemd-system/unleash-performance.service" ]; then
    echo "    Installing and enabling unleash-performance.service..."
    sudo cp "$REPO_DIR/system/systemd-system/unleash-performance.service" /etc/systemd/system/
    sudo systemctl daemon-reload
    sudo systemctl enable --now unleash-performance.service || true
fi

# Build and deploy Energy Tracker binary & user service
if [ -d "$REPO_DIR/energy-tracker" ]; then
    echo "    Building Energy Tracker from source..."
    mkdir -p "$HOME/energy-tracker"
    cp -r "$REPO_DIR/energy-tracker/"* "$HOME/energy-tracker/"
    (cd "$HOME/energy-tracker" && cargo build --release)
fi

if [ -f "$REPO_DIR/system/systemd-user/energy-tracker.service" ]; then
    echo "    Deploying energy-tracker user service..."
    mkdir -p "$HOME/.config/systemd/user"
    cp "$REPO_DIR/system/systemd-user/energy-tracker.service" "$HOME/.config/systemd/user/"
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable --now energy-tracker.service 2>/dev/null || true
fi

# ZRAM Compressed Swap configuration
if [ -f "$REPO_DIR/system/zram-generator.conf" ]; then
    echo "    Deploying /etc/systemd/zram-generator.conf (zstd compression)..."
    sudo cp "$REPO_DIR/system/zram-generator.conf" /etc/systemd/zram-generator.conf
    sudo systemctl restart systemd-zram-setup@zram0.service 2>/dev/null || true
fi

# Laptop Lid Awake & Backlight Behavior
if [ -f "$REPO_DIR/scripts/setup-lid-awake.sh" ]; then
    echo "    Configuring laptop lid awake & backlight..."
    bash "$REPO_DIR/scripts/setup-lid-awake.sh"
fi

# Laptop Audio Clarity & Volume Boost DSP Setup
if [ -f "$REPO_DIR/scripts/setup-loud-audio.sh" ]; then
    echo "    Configuring laptop audio clarity & volume boost DSP..."
    bash "$REPO_DIR/scripts/setup-loud-audio.sh"
fi

# ------------------------------------------------------------------------------
# 3. Rust / Cargo Toolchain via rustup
# ------------------------------------------------------------------------------
echo ""
echo "==> [3/9] Setting up Rust and Cargo toolchain..."
if ! command -v rustup &>/dev/null; then
    sudo pacman -S --needed --noconfirm rustup
fi
rustup default stable
rustup target add x86_64-unknown-linux-musl || true

# ------------------------------------------------------------------------------
# 4. AUR Helper (yay) Check & Installation
# ------------------------------------------------------------------------------
echo ""
echo "==> [4/9] Ensuring AUR helper (yay) is installed..."
if ! command -v yay &>/dev/null; then
    echo "    Installing yay..."
    TEMP_YAY="$(mktemp -d)"
    git clone https://aur.archlinux.org/yay-bin.git "$TEMP_YAY"
    (cd "$TEMP_YAY" && makepkg -si --noconfirm)
    rm -rf "$TEMP_YAY"
fi

# ------------------------------------------------------------------------------
# 5. Install AUR Packages: Zed, Helium, Quickshell, Antigravity Suite
# ------------------------------------------------------------------------------
echo ""
echo "==> [5/9] Installing AUR applications..."
yay -S --needed --noconfirm \
    ttf-jetbrains-mono-nerd \
    zed-bin \
    helium-browser-beta-bin \
    quickshell \
    antigravity \
    antigravity-cli \
    antigravity-ide

# ------------------------------------------------------------------------------
# 6. JetBrains Mono Nerd Font with Ligatures Override
# ------------------------------------------------------------------------------
echo ""
echo "==> [6/9] Setting JetBrains Mono with ligatures as system-wide default font..."
if [ -f "$REPO_DIR/scripts/set-default-font.sh" ]; then
    bash "$REPO_DIR/scripts/set-default-font.sh"
fi

# ------------------------------------------------------------------------------
# 7. Set Foot as Default Terminal & Nushell as Default Shell
# ------------------------------------------------------------------------------
echo ""
echo "==> [7/9] Setting Nushell and Foot Terminal as system defaults..."

# Ensure /usr/bin/nu is listed in /etc/shells
if ! grep -q "^/usr/bin/nu$" /etc/shells; then
    echo "/usr/bin/nu" | sudo tee -a /etc/shells
fi

# Set default login shell to Nushell
if [ "$(getent passwd "$USER" | cut -d: -f7)" != "/usr/bin/nu" ]; then
    echo "    Changing login shell to /usr/bin/nu..."
    chsh -s /usr/bin/nu "$USER" || sudo chsh -s /usr/bin/nu "$USER" || true
fi

# Set Foot as default terminal via XDG MIME & xdg-settings
xdg-mime default foot.desktop x-scheme-handler/terminal 2>/dev/null || true
xdg-settings set default-web-browser helium.desktop 2>/dev/null || true

# Deploy .bash_profile (TTY1 auto-login into Hyprland and keyring unlock)
if [ -f "$REPO_DIR/.bash_profile" ]; then
    echo "    Deploying ~/.bash_profile for TTY1 Hyprland auto-start..."
    cp "$REPO_DIR/.bash_profile" "$HOME/.bash_profile"
fi

# ------------------------------------------------------------------------------
# 8. Apply & Override Application Configs from Repo
# ------------------------------------------------------------------------------
echo ""
echo "==> [8/9] Applying all application configurations from Backup repo..."

# Target dirs to cleanly overwrite
CONFIG_APPS=("foot" "nushell" "yazi" "btop" "quickshell" "zed" "hypr" "fontconfig" "rofi" "pipewire")

for app in "${CONFIG_APPS[@]}"; do
    if [ -d "$REPO_DIR/.config/$app" ]; then
        echo "    Overriding ~/.config/$app with repository configuration..."
        rm -rf "$HOME/.config/$app"
        mkdir -p "$HOME/.config/$app"
        cp -r "$REPO_DIR/.config/$app/"* "$HOME/.config/$app/"
    fi
done

# Individual configuration files in ~/.config
if [ -f "$REPO_DIR/.config/helium-browser-flags.conf" ]; then
    echo "    Deploying ~/.config/helium-browser-flags.conf..."
    cp "$REPO_DIR/.config/helium-browser-flags.conf" "$HOME/.config/"
fi

if [ -f "$REPO_DIR/.config/mimeapps.list" ]; then
    echo "    Deploying ~/.config/mimeapps.list..."
    cp "$REPO_DIR/.config/mimeapps.list" "$HOME/.config/"
fi

# Cargo env.nu
if [ -d "$REPO_DIR/.cargo" ]; then
    echo "    Deploying ~/.cargo/env.nu..."
    mkdir -p "$HOME/.cargo"
    cp -r "$REPO_DIR/.cargo/"* "$HOME/.cargo/"
fi

# Helper scripts
if [ -d "$REPO_DIR/scripts" ]; then
    mkdir -p "$HOME/.local/bin"
    if [ -f "$REPO_DIR/scripts/run.nu" ]; then
        cp "$REPO_DIR/scripts/run.nu" "$HOME/.local/bin/zuppy-run.nu"
        chmod +x "$HOME/.local/bin/zuppy-run.nu"
    fi
    if [ -f "$REPO_DIR/scripts/cliphist-rofi.sh" ]; then
        cp "$REPO_DIR/scripts/cliphist-rofi.sh" "$HOME/.local/bin/cliphist-rofi.sh"
        chmod +x "$HOME/.local/bin/cliphist-rofi.sh"
    fi
fi

# ------------------------------------------------------------------------------
# 9. Wallpaper & Startup Setup
# ------------------------------------------------------------------------------
echo ""
echo "==> [9/9] Verifying wallpaper and Hyprland autostart configuration..."
WALLPAPER_FILE="$HOME/.config/hypr/wallpapers/minimalist-black-hole.png"
if [ -f "$WALLPAPER_FILE" ]; then
    echo "    Wallpaper found: $WALLPAPER_FILE"
    echo "    Configured in hyprpaper.conf & loaded automatically by hyprland.lua at login!"
fi

echo ""
echo "======================================================================"
echo "          🎉 Setup Complete!                                           "
echo "======================================================================"
echo "Installed and configured:"
echo "  • System-wide font: JetBrains Mono Nerd Font with ligatures"
echo "  • Docker: daemon, compose, buildx enabled; user added to 'docker' group"
echo "  • Audio: PipeWire, PipeWire-Pulse, PipeWire-ALSA, PipeWire-JACK, WirePlumber"
echo "  • Graphics & Hardware: Intel Media Driver, VA-API, Vulkan Intel, Intel Microcode, SOF/Linux Firmware"
echo "  • Power & Memory: power-profiles-daemon (enabled), powertop, cpupower, zram-generator (zstd)"
echo "  • Wayland Utilities: grim, slurp, wl-clipboard, cliphist, wtype, ydotool, brightnessctl, playerctl"
echo "  • Tools: cmake, uv, hyperfine, yay, rustup/cargo (stable + musl)"
echo "  • Applications: Zed, Helium, Antigravity Suite, btop, yazi, quickshell, rofi"
echo "  • Terminals & Shell: Foot default terminal, Nushell default shell"
echo "  • Wallpaper: minimalist-black-hole.png managed by hyprpaper & hyprland.lua"
echo "  • All configs preserved and cleanly deployed to ~/.config"
echo "======================================================================"
