#!/usr/bin/env bash
set -euo pipefail

dir="$HOME/pictures/screenshots"
mkdir -p "$dir"

exec 9> "${XDG_RUNTIME_DIR:-/tmp}/screenshot-watcher.lock"
flock -n 9 || exit 0

notify_screenshot() {
    local file="$1" action uri
    action="$(notify-send -a screenshot -i "$file" --action='default=Show in Thunar' \
        "Screenshot saved in" "~/pictures/screenshots/")" || return 0
    [[ "$action" == default && -f "$file" ]] || return 0
    uri="$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).as_uri())' "$file")" || return
    gdbus call --session --dest org.xfce.Thunar \
        --object-path /org/freedesktop/FileManager1 \
        --method org.freedesktop.FileManager1.ShowItems "['$uri']" '' > /dev/null
}

# "changes done" fires once per file, after it is fully written.
gio monitor -d "$dir" 9>&- | while IFS= read -r event; do
    [[ "$event" == *".png: changes done" ]] || continue
    file="${event#*: }"
    file="${file%: changes done}"
    notify_screenshot "$file" 9>&- &
done
