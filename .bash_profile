#
# ~/.bash_profile
#

[[ -f ~/.bashrc ]] && . ~/.bashrc


# Added by Antigravity CLI installer
export PATH="/home/rhito/.local/bin:$PATH"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"
. "$HOME/.cargo/env"

# Added by LM Studio CLI (lms)
export PATH="$PATH:/home/rhito/.lmstudio/bin"
# End of LM Studio CLI section


# Vite+ bin (https://viteplus.dev)
. "/home/rhito/.config/vite-plus/env"

# Autostart Hyprland on TTY1 with clean keyring initialization
if [ -z "$HYPRLAND_INSTANCE_SIGNATURE" ] && [ "$XDG_VTNR" -eq 1 ] && [ "$(tty)" = "/dev/tty1" ]; then
    eval $(gnome-keyring-daemon --start --components=pkcs11,secrets,ssh)
    export SSH_AUTH_SOCK
    echo -n "" | gnome-keyring-daemon --unlock 2>/dev/null || echo -n "rhito" | gnome-keyring-daemon --unlock 2>/dev/null
    python3 -c "import gi; gi.require_version('Secret', '1'); from gi.repository import Secret; s = Secret.Service.get_sync(Secret.ServiceFlags.LOAD_COLLECTIONS, None); s.unlock_sync(s.get_collections(), None)" 2>/dev/null
    exec /usr/bin/start-hyprland
fi
