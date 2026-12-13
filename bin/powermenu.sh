#!/usr/bin/env bash
set -euo pipefail
MENU_HEIGHT=252
source "${0%/*}/menu-lib.sh"

ICON_LOCK=""
ICON_LOGOUT="󰗽"
ICON_SUSPEND="⏾"
ICON_REBOOT=""
ICON_SHUTDOWN=""
ICON_YES=""
ICON_NO=""

confirm() {
    [[ "$(menu "Confirm: $1" "$ICON_YES  Yes" "$ICON_NO  No")" == *Yes ]]
}

choice="$(menu "Power Menu" \
    "$ICON_LOCK  Lock" \
    "$ICON_LOGOUT  Logout" \
    "$ICON_SUSPEND  Suspend" \
    "$ICON_REBOOT  Reboot" \
    "$ICON_SHUTDOWN  Shutdown")" || exit 0

case "$choice" in
    *Lock) loginctl lock-session ;;
    *Logout) if confirm Logout; then hyprctl dispatch 'hl.dsp.exit()'; fi ;;
    # hypridle locks the screen before sleep (before_sleep_cmd).
    *Suspend) if confirm Suspend; then systemctl suspend; fi ;;
    *Reboot) if confirm Reboot; then systemctl reboot; fi ;;
    *Shutdown) if confirm Shutdown; then systemctl poweroff; fi ;;
esac
