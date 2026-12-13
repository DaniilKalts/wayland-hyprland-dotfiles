#!/usr/bin/env bash
set -euo pipefail

url="${1:?Usage: open-url.sh <url>}"
browser="firefox-developer-edition"
workspace="$(hyprctl activeworkspace -j | jq '.id')"

if hyprctl clients -j | jq -e --argjson ws "$workspace" \
    'any(.[]; .workspace.id == $ws and (.class | test("firefox"; "i")))' >/dev/null; then
    "$browser" "$url" &
else
    "$browser" --new-window "$url" &
fi
