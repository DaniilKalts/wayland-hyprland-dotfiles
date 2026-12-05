#!/usr/bin/env bash
set -euo pipefail
MENU_HEIGHT=125
source "${0%/*}/menu-lib.sh"

icon="󰙴"
open() { exec "${0%/*}/open-url.sh" "$1"; }

choice="$(menu "AI Tools" "$icon  ChatGPT" "$icon  Claude")" || exit 0

case "$choice" in
    *ChatGPT) open "https://chatgpt.com/" ;;
    *Claude) open "https://claude.ai/" ;;
esac
