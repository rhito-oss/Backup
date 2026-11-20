#!/usr/bin/env bash
# Cliphist with pinning support
# Enter  = copy selected item
# Alt+P  = pin/unpin selected item (menu reopens after)

CACHE_DIR="/tmp/cliphist-preview-cache"
PINS_FILE="$HOME/.local/share/cliphist-pins"
mkdir -p "$CACHE_DIR" "$(dirname "$PINS_FILE")"
touch "$PINS_FILE"

show_menu() {
    # Use a temp file to build entries — avoids $() stripping newlines
    local tmp
    tmp=$(mktemp)

    # --- Pinned entries first ---
    while IFS= read -r pin_id; do
        [[ -z "$pin_id" ]] && continue
        local row id content
        row=$(cliphist list | awk -F'\t' -v id="$pin_id" '$1==id{print;exit}')
        [[ -z "$row" ]] && continue
        id=$(cut -f1 <<< "$row")
        content=$(cut -f2- <<< "$row")
        if [[ "$content" == *"binary data"* ]]; then
            local thumb="$CACHE_DIR/$id.png"
            [[ ! -f "$thumb" ]] && printf '%s\t%s' "$id" "$content" | cliphist decode > "$thumb" 2>/dev/null
            printf 'PIN:%s\t[PIN] %s\0icon\x1f%s\n' "$id" "$content" "$thumb"
        else
            printf 'PIN:%s\t[PIN] %s\n' "$id" "$content"
        fi
    done < "$PINS_FILE" >> "$tmp"

    # --- Regular (unpinned) entries ---
    while IFS=$'\t' read -r id content; do
        grep -qxF "$id" "$PINS_FILE" && continue
        if [[ "$content" == *"binary data"* ]]; then
            local thumb="$CACHE_DIR/$id.png"
            [[ ! -f "$thumb" ]] && printf '%s\t%s' "$id" "$content" | cliphist decode > "$thumb" 2>/dev/null
            printf '%s\t[ · ] %s\0icon\x1f%s\n' "$id" "$content" "$thumb"
        else
            printf '%s\t[ · ] %s\n' "$id" "$content"
        fi
    done < <(cliphist list) >> "$tmp"

    if [[ ! -s "$tmp" ]]; then
        rm -f "$tmp"
        return
    fi

    local SELECTED ROFI_EXIT
    SELECTED=$(rofi \
        -dmenu \
        -show-icons \
        -theme "$HOME/.config/rofi/clipboard.rasi" \
        -p "Clipboard" \
        -display-columns 2 \
        -kb-custom-1 "alt+p" \
        -mesg "Enter: copy  ·  Alt+P: pin/unpin" \
        < "$tmp")
    ROFI_EXIT=$?
    rm -f "$tmp"

    [[ -z "$SELECTED" ]] && return

    local raw_id real_id is_pinned=false
    raw_id=$(cut -f1 <<< "$SELECTED")
    real_id="$raw_id"
    if [[ "$raw_id" == PIN:* ]]; then
        is_pinned=true
        real_id="${raw_id#PIN:}"
    fi

    if [[ "$ROFI_EXIT" -eq 10 ]]; then
        # Alt+P — toggle pin
        if $is_pinned; then
            grep -vxF "$real_id" "$PINS_FILE" > "${PINS_FILE}.tmp" && mv "${PINS_FILE}.tmp" "$PINS_FILE"
            notify-send -t 1200 "Clipboard" "Unpinned" 2>/dev/null || true
        else
            echo "$real_id" >> "$PINS_FILE"
            notify-send -t 1200 "Clipboard" "[PIN] Pinned" 2>/dev/null || true
        fi
        show_menu   # reopen
    else
        # Enter — copy
        cliphist list | awk -F'\t' -v id="$real_id" '$1==id{print;exit}' | cliphist decode | wl-copy
    fi
}

show_menu
