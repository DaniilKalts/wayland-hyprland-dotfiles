# shellcheck shell=bash
menu() {
    local prompt="$1"
    shift
    local size=(--lines "${MENU_LINES:-5}")
    [[ -n "${MENU_HEIGHT:-}" ]] && size=(--height "$MENU_HEIGHT")
    printf '%s\n' "$@" | wofi --dmenu \
        --prompt "$prompt" \
        --style "$HOME/.config/wofi/style.css" \
        --width 320 \
        "${size[@]}" \
        --columns 1 \
        --cache-file /dev/null \
        --normal-window \
        --gtk-dark
}
