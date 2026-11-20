#!/usr/bin/env bash
# ==============================================================================
# Setup Maximum Volume & Audio Clarity for Laptop Speakers (PipeWire + Hyprland)
# ==============================================================================
set -euo pipefail

echo "==> Setting up PipeWire Laptop Clarity & Volume Boost DSP..."

PIPEWIRE_CONF_DIR="${HOME}/.config/pipewire/pipewire.conf.d"
mkdir -p "${PIPEWIRE_CONF_DIR}"

# 1. Create PipeWire Filter-Chain DSP Sink
# - 135Hz High-Pass: eliminates sub-bass that small speakers can't reproduce,
#   removing rattle/muffle and saving amplifier power for louder output.
# - Warmth (260Hz +2dB): maintains body in voices and instruments.
# - Clarity (1800Hz +3.5dB): boosts dialogue & vocal articulation.
# - Presence (3600Hz +4dB): counters speaker enclosure and grille dampening.
# - Air (7500Hz shelf +3dB): crisp highs without harshness.
cat <<'EOF' > "${PIPEWIRE_CONF_DIR}/10-laptop-clarity.conf"
# High Clarity and Volume Optimization for Laptop Speakers
context.modules = [
    { name = libpipewire-module-filter-chain
        flags = [ ifexists nofail ]
        args = {
            node.description = "Laptop Clarity & Volume Boost"
            media.name       = "Laptop Clarity & Volume Boost"
            filter.graph = {
                nodes = [
                    {
                        type  = builtin
                        name  = eq_highpass
                        label = bq_highpass
                        control = { "Freq" = 135.0 "Q" = 0.707 }
                    }
                    {
                        type  = builtin
                        name  = eq_warmth
                        label = bq_peaking
                        control = { "Freq" = 260.0 "Q" = 1.2 "Gain" = 2.0 }
                    }
                    {
                        type  = builtin
                        name  = eq_clarity
                        label = bq_peaking
                        control = { "Freq" = 1800.0 "Q" = 1.0 "Gain" = 3.5 }
                    }
                    {
                        type  = builtin
                        name  = eq_presence
                        label = bq_peaking
                        control = { "Freq" = 3600.0 "Q" = 1.2 "Gain" = 4.0 }
                    }
                    {
                        type  = builtin
                        name  = eq_high
                        label = bq_highshelf
                        control = { "Freq" = 7500.0 "Q" = 0.707 "Gain" = 3.0 }
                    }
                ]
                links = [
                    { output = "eq_highpass:Out" input = "eq_warmth:In" }
                    { output = "eq_warmth:Out" input = "eq_clarity:In" }
                    { output = "eq_clarity:Out" input = "eq_presence:In" }
                    { output = "eq_presence:Out" input = "eq_high:In" }
                ]
            }
            audio.channels = 2
            audio.position = [ FL FR ]
            capture.props = {
                node.name        = "effect_input.laptop_clarity"
                media.class      = "Audio/Sink"
                priority.driver  = 1010
                priority.session = 1010
            }
            playback.props = {
                node.name        = "effect_output.laptop_clarity"
                node.passive     = true
            }
        }
    }
]
EOF

echo "==> Restarting PipeWire user services..."
systemctl --user restart pipewire pipewire-pulse wireplumber || true

# 2. Update Hyprland keybinding to allow up to 200% (2.0) volume limit
HYPR_CONF="${HOME}/.config/hypr/hyprland.lua"
if [ -f "${HYPR_CONF}" ]; then
    echo "==> Updating Hyprland Lua config keybindings..."
    sed -i -E 's/(wpctl set-volume -l )[0-9]+(\.[0-9]+)?/\12.0/g' "${HYPR_CONF}"
    if command -v hyprctl &>/dev/null; then
        hyprctl reload || true
    fi
fi

# Standard Hyprland hyprland.conf support if present
HYPR_RAW="${HOME}/.config/hypr/hyprland.conf"
if [ -f "${HYPR_RAW}" ]; then
    echo "==> Updating Hyprland .conf keybindings..."
    sed -i -E 's/(wpctl set-volume -l )[0-9]+(\.[0-9]+)?/\12.0/g' "${HYPR_RAW}"
    if command -v hyprctl &>/dev/null; then
        hyprctl reload || true
    fi
fi

# 3. Unmute and set volume to 200% immediately
if command -v wpctl &>/dev/null; then
    sleep 1
    wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 || true
    wpctl set-volume -l 2.0 @DEFAULT_AUDIO_SINK@ 2.0 || true
    echo "==> Current Volume:"
    wpctl get-volume @DEFAULT_AUDIO_SINK@ || true
fi

echo "==> Setup complete! Enjoy max volume and high clarity audio."
