# Arch Linux System Backup & Dotfiles

Personal configurations, system scripts, and automated provisioning for fresh Arch Linux installations.

## 📦 What is Backed Up

| Component | Configuration Path | Details |
| :--- | :--- | :--- |
| **Foot Terminal** | `.config/foot/foot.ini` | JetBrains Mono Medium font, Catppuccin Mocha colors, Nu shell default |
| **Nushell** | `.config/nushell/` | `config.nu`, `env.nu`, `catppuccin_mocha.nu`, `login.nu`, `history.txt` |
| **Cargo** | `.cargo/env.nu` | Environment path integration for Nushell |
| **Yazi** | `.config/yazi/` | `yazi.toml`, Catppuccin Mocha theme & TMTheme |
| **Btop** | `.config/btop/` | `btop.conf`, `catppuccin_mocha.theme` |
| **Rofi** | `.config/rofi/` | `config.rasi` (launcher) & `clipboard.rasi` (clipboard menu) |
| **Quickshell** | `.config/quickshell/shell.qml` | Desktop bar & widgets |
| **Zed Editor** | `.config/zed/` | `settings.json` (fonts, ligatures, terminal, lsp) & `keymap.json` |
| **Helium Browser** | `.config/helium-browser-flags.conf` | `--password-store=basic` flag for clean keyring management |
| **Default MIME Apps** | `.config/mimeapps.list` | System file associations (Foot terminal, Helium, Antigravity) |
| **Hyprland & Wallpaper**| `.config/hypr/` | `hyprland.lua`, `hyprpaper.conf`, `wallpapers/minimalist-black-hole.png` |
| **Fontconfig** | `.config/fontconfig/fonts.conf` | System-wide JetBrains Mono override with OpenType ligatures |
| **Scripts** | `scripts/` | `setup.sh` (complete provisioning), `setup-loud-audio.sh`, `setup-lid-awake.sh`, `set-default-font.sh`, `cliphist-rofi.sh`, `run.nu` |

---

## 🚀 Fresh Arch Linux One-Line Setup

On a clean Arch Linux installation:

```bash
git clone https://github.com/rhito-oss/Backup.git
cd Backup
./scripts/setup.sh
```

### What `setup.sh` Does:
1. **Installs Pacman packages**: `base-devel`, `git`, `curl`, `wget`, `docker`, `btop`, `yazi`, `nushell`, `foot`, `hyprpaper`, `fontconfig`, `xdg-utils`.
2. **Configures Docker**: Enables `docker.service` and adds user to the `docker` group.
3. **Installs Rust & Cargo**: Sets up `rustup` default toolchain with `x86_64-unknown-linux-musl` target.
4. **Installs `yay`**: Automatically clones and builds `yay` if not present.
5. **Installs AUR Packages**: `zed-bin`, `helium-browser-beta-bin`, `quickshell`, `antigravity`, `antigravity-cli`, `antigravity-ide`, `ttf-jetbrains-mono-nerd`.
6. **Enforces System-Wide Font**: Sets JetBrains Mono Nerd Font with ligatures (`calt`, `liga`, `clig`) overriding `monospace`, `sans-serif`, `sans`, and `serif`.
7. **Sets Defaults**:
   - Sets **Nushell** (`/usr/bin/nu`) as the user's default login shell in `/etc/shells` and `chsh`.
   - Sets **Foot** as the default system terminal (`xdg-mime`).
   - Sets **Helium** as default browser.
8. **Preserves & Overrides Configurations**: Copies all dotfiles cleanly from the repository to `~/.config/` so only your exact configurations are active.
9. **Wallpaper at Startup**: Configures `hyprpaper.conf` and `hyprland.lua` to load `minimalist-black-hole.png` on launch.


## Antigravity Backup
See [antigravity_backup/](antigravity_backup/) for full Antigravity CLI and IDE restore instructions.
