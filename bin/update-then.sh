#!/usr/bin/env bash
# Update the system, then reboot or power off; a failed or declined update stops here.
set -euo pipefail

case "${1:-}" in
    reboot | poweroff) ;;
    *) echo "Usage: update-then.sh {reboot|poweroff}" >&2; exit 1 ;;
esac

if ! sudo pacman -Syu; then
    echo "Update failed or was cancelled; not running $1." >&2
    exit 1
fi
sudo systemctl "$1"
