#!/usr/bin/env bash
# ==============================================================================
# Setup System-Wide Default Font: JetBrains Mono Nerd Font with Ligatures
# Designed for fresh Arch Linux installations
# ==============================================================================

set -euo pipefail

echo "==> [1/4] Installing JetBrains Mono Nerd Font packages..."
if command -v pacman &>/dev/null; then
    sudo pacman -S --needed --noconfirm ttf-jetbrains-mono-nerd fontconfig
fi

echo "==> [2/4] Deploying global Fontconfig rule (overriding all font aliases)..."
mkdir -p "$HOME/.config/fontconfig"

cat << 'EOF' > "$HOME/.config/fontconfig/fonts.conf"
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <!-- Rendering settings: Crisp, subpixel antialiasing, slight hinting -->
  <match target="font">
    <edit mode="assign" name="antialias">
      <bool>true</bool>
    </edit>
    <edit mode="assign" name="hinting">
      <bool>true</bool>
    </edit>
    <edit mode="assign" name="hintstyle">
      <const>hintslight</const>
    </edit>
    <edit mode="assign" name="rgba">
      <const>rgb</const>
    </edit>
    <edit mode="assign" name="lcdfilter">
      <const>lcddefault</const>
    </edit>
  </match>

  <!-- Enable OpenType Ligatures (calt, liga, clig) system-wide for JetBrainsMono -->
  <match target="font">
    <test name="family" compare="contains">
      <string>JetBrainsMono</string>
    </test>
    <edit name="fontfeatures" mode="append">
      <string>calt on</string>
      <string>liga on</string>
      <string>clig on</string>
    </edit>
  </match>

  <!-- Default monospace fonts override -->
  <match target="pattern">
    <test qual="any" name="family"><string>monospace</string></test>
    <edit name="family" mode="assign" binding="strong">
      <string>JetBrainsMono Nerd Font</string>
    </edit>
  </match>

  <!-- Default sans-serif fonts override -->
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <edit name="family" mode="assign" binding="strong">
      <string>JetBrainsMono Nerd Font</string>
    </edit>
  </match>

  <!-- Default sans fonts override -->
  <match target="pattern">
    <test qual="any" name="family"><string>sans</string></test>
    <edit name="family" mode="assign" binding="strong">
      <string>JetBrainsMono Nerd Font</string>
    </edit>
  </match>

  <!-- Default serif fonts override -->
  <match target="pattern">
    <test qual="any" name="family"><string>serif</string></test>
    <edit name="family" mode="assign" binding="strong">
      <string>JetBrainsMono Nerd Font</string>
    </edit>
  </match>
</fontconfig>
EOF

echo "==> [3/4] Configuring GTK 3.0 & GTK 4.0 and GSettings font..."
for gtk_ver in gtk-3.0 gtk-4.0; do
    mkdir -p "$HOME/.config/$gtk_ver"
    if [ ! -f "$HOME/.config/$gtk_ver/settings.ini" ]; then
        cat << 'EOF' > "$HOME/.config/$gtk_ver/settings.ini"
[Settings]
gtk-font-name=JetBrainsMono Nerd Font Bold 10
gtk-xft-antialias=1
gtk-xft-hinting=1
gtk-xft-hintstyle=hintslight
gtk-xft-rgba=rgb
EOF
    else
        # Update gtk-font-name if settings.ini already exists
        if grep -q "gtk-font-name" "$HOME/.config/$gtk_ver/settings.ini"; then
            sed -i 's/^gtk-font-name=.*/gtk-font-name=JetBrainsMono Nerd Font Bold 10/' "$HOME/.config/$gtk_ver/settings.ini"
        else
            echo "gtk-font-name=JetBrainsMono Nerd Font Bold 10" >> "$HOME/.config/$gtk_ver/settings.ini"
        fi
    fi
done

if command -v gsettings &>/dev/null; then
    gsettings set org.gnome.desktop.interface font-name 'JetBrainsMono Nerd Font Bold 10' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font Bold 10' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface document-font-name 'JetBrainsMono Nerd Font Bold 10' 2>/dev/null || true
fi

echo "==> [4/4] Regenerating Fontconfig cache..."
fc-cache -f -v >/dev/null

echo "==> Successfully configured JetBrains Mono Nerd Font with ligatures across all applications!"
