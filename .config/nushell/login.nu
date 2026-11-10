# ~/.config/nushell/login.nu
# Autostart Hyprland on TTY1 (replaces the shell cleanly)

if ($env.XDG_VTNR? == "1") and (($env | get -i WAYLAND_DISPLAY) == null) and (($env | get -i DISPLAY) == null) {
    exec /usr/bin/start-hyprland
}
