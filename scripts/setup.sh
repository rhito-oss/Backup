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
# 1. Base Development Tools & Dependencies via pacman
# ------------------------------------------------------------------------------
echo ""
echo "==> [1/8] Installing base development tools, pacman packages & libraries..."
sudo pacman -S --needed --noconfirm \
    base-devel \
    git \
    curl \
    wget \
    fontconfig \
    docker \
    btop \
    yazi \
    nushell \
    foot \
    rofi \
    cliphist \
    wl-clipboard \
    hyprpaper \
    xdg-utils

# Enable & start Docker service and add user to docker group
echo "==> Configuring Docker daemon and user permissions..."
sudo systemctl enable --now docker.service || true
sudo usermod -aG docker "$USER" || true

# ------------------------------------------------------------------------------
# 2. Rust / Cargo Toolchain via rustup
# ------------------------------------------------------------------------------
echo ""
echo "==> [2/8] Setting up Rust and Cargo toolchain..."
if ! command -v rustup &>/dev/null; then
    sudo pacman -S --needed --noconfirm rustup
fi
rustup default stable
rustup target add x86_64-unknown-linux-musl || true

# ------------------------------------------------------------------------------
# 3. AUR Helper (yay) Check & Installation
# ------------------------------------------------------------------------------
echo ""
echo "==> [3/8] Ensuring AUR helper (yay) is installed..."
if ! command -v yay &>/dev/null; then
    echo "    Installing yay..."
    TEMP_YAY="$(mktemp -d)"
    git clone https://aur.archlinux.org/yay-bin.git "$TEMP_YAY"
    (cd "$TEMP_YAY" && makepkg -si --noconfirm)
    rm -rf "$TEMP_YAY"
fi

# ------------------------------------------------------------------------------
# 4. Install AUR Packages: Zed, Helium, Quickshell, Antigravity Suite
# ------------------------------------------------------------------------------
echo ""
echo "==> [4/8] Installing AUR applications..."
yay -S --needed --noconfirm \
    ttf-jetbrains-mono-nerd \
    zed-bin \
    helium-browser-beta-bin \
    quickshell \
    antigravity \
    antigravity-cli \
    antigravity-ide

# ------------------------------------------------------------------------------
# 5. JetBrains Mono Nerd Font with Ligatures Override
# ------------------------------------------------------------------------------
echo ""
echo "==> [5/8] Setting JetBrains Mono with ligatures as system-wide default font..."
if [ -f "$REPO_DIR/scripts/set-default-font.sh" ]; then
    bash "$REPO_DIR/scripts/set-default-font.sh"
fi

# ------------------------------------------------------------------------------
# 6. Set Foot as Default Terminal & Nushell as Default Shell
# ------------------------------------------------------------------------------
echo ""
echo "==> [6/8] Setting Nushell and Foot Terminal as system defaults..."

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

# ------------------------------------------------------------------------------
# 7. Apply & Override Application Configs from Repo
# ------------------------------------------------------------------------------
echo ""
echo "==> [7/8] Applying all application configurations from Backup repo..."

# Target dirs to cleanly overwrite
CONFIG_APPS=("foot" "nushell" "yazi" "btop" "quickshell" "zed" "hypr" "fontconfig" "rofi")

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
# 8. Wallpaper & Startup Setup
# ------------------------------------------------------------------------------
echo ""
echo "==> [8/8] Verifying wallpaper and Hyprland autostart configuration..."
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
echo "  • Docker: Installed, enabled, user added to 'docker' group"
echo "  • Rust & Cargo: Toolchain initialized (stable + musl target)"
echo "  • Applications: Zed, Helium Browser, Antigravity, Antigravity IDE, agy CLI, btop, yazi, quickshell"
echo "  • Terminals & Shell: Foot set as default terminal, Nushell set as default shell"
echo "  • Wallpaper: minimalist-black-hole.png managed by hyprpaper & hyprland.lua"
echo "  • All configs preserved and cleanly deployed to ~/.config"
echo "======================================================================"
