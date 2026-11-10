#!/usr/bin/env bash
# ==============================================================================
# Setup: Prevent Laptop Sleep on Lid Close & Blank Backlight to 0%
# Target OS: Arch Linux (Hyprland / systemd)
# ==============================================================================

set -euo pipefail

echo "==> [1/4] Ensuring required package 'brightnessctl' is installed..."
if ! command -v brightnessctl &>/dev/null; then
    sudo pacman -S --needed --noconfirm brightnessctl
else
    echo "    brightnessctl is already installed."
fi

echo "==> [2/4] Configuring systemd logind to ignore lid switch events..."
# Prevent systemd from suspending/sleeping when the lid is closed
sudo mkdir -p /etc/systemd/logind.conf.d/
sudo tee /etc/systemd/logind.conf.d/lid.conf > /dev/null << 'EOF'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF

echo "==> [3/4] Restarting systemd-logind to apply configuration..."
sudo systemctl restart systemd-logind

echo "==> [4/4] Configuring Hyprland to drop brightness to 0 on lid close..."
HYPR_LUA="$HOME/.config/hypr/hyprland.lua"
HYPR_CONF="$HOME/.config/hypr/hyprland.conf"

if [ -f "$HYPR_LUA" ]; then
    # Lua-based Hyprland config
    if ! grep -Fq "switch:on:Lid Switch" "$HYPR_LUA"; then
        echo "    Adding lid switch bindings to $HYPR_LUA"
        cat << 'EOF' >> "$HYPR_LUA"

-- Lid switch: save & set brightness to 0 on close, restore on open
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("brightnessctl -s set 0"))
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("brightnessctl -r"))
EOF
    else
        echo "    Lid switch bindings already present in $HYPR_LUA"
    fi
elif [ -f "$HYPR_CONF" ]; then
    # Standard hyprland.conf syntax
    if ! grep -Fq "switch:on:Lid Switch" "$HYPR_CONF"; then
        echo "    Adding lid switch bindings to $HYPR_CONF"
        cat << 'EOF' >> "$HYPR_CONF"

# Lid switch: save & set brightness to 0 on close, restore on open
bindl = , switch:on:Lid Switch, exec, brightnessctl -s set 0
bindl = , switch:off:Lid Switch, exec, brightnessctl -r
EOF
    else
        echo "    Lid switch bindings already present in $HYPR_CONF"
    fi
else
    echo "    Notice: No hyprland config file found in ~/.config/hypr/. If configuring standard hyprland.conf, add:"
    echo "    bindl = , switch:on:Lid Switch, exec, brightnessctl -s set 0"
    echo "    bindl = , switch:off:Lid Switch, exec, brightnessctl -r"
fi

if command -v hyprctl &>/dev/null; then
    hyprctl reload 2>/dev/null || true
fi

echo "==> Done! Your laptop will now stay awake and drop brightness to 0 when closed."
