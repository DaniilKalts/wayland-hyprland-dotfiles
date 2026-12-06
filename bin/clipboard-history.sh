#!/usr/bin/env bash
# Pick an entry from the clipboard history; cancelling leaves the clipboard as it is.
set -euo pipefail

choice="$(cliphist list | wofi --dmenu --prompt Clipboard)" || exit 0
[[ -n "$choice" ]] || exit 0
cliphist decode <<< "$choice" | wl-copy
