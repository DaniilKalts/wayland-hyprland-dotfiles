#!/usr/bin/env bash
set -euo pipefail

CLIPSE_VERSION="v1.2.1"
CLIPSE_SHA256="ec906744103a611cc1045a9d65f20b13b454ee046fd979abf1341a1b78fe553e"

dir="$HOME/.local/opt/clipse-$CLIPSE_VERSION"
link="$HOME/.local/bin/clipse"

if [[ ! -x "$dir/bin/clipse" ]]; then
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT

    echo "Building Clipse $CLIPSE_VERSION..."
    curl -fsSL -o "$tmp/clipse.tar.gz" \
        "https://github.com/savedra1/clipse/archive/refs/tags/$CLIPSE_VERSION.tar.gz"
    echo "$CLIPSE_SHA256  $tmp/clipse.tar.gz" | sha256sum --check --quiet

    mkdir -p "$tmp/src" "$dir/bin"
    tar -xzf "$tmp/clipse.tar.gz" -C "$tmp/src" --strip-components=1
    sed -i \
        -e 's/"Date copied: " + entry\.Recorded/fmt.Sprintf("Date copied: %.19s", entry.Recorded)/' \
        -e 's/"Date copied: %s %s"/"Date copied: %.19s %s"/' \
        "$tmp/src/app/model.go"
    GOPATH="$tmp/go" CGO_ENABLED=0 go build -C "$tmp/src" -modcacherw -trimpath -tags wayland -o "$dir/bin/clipse" .
fi

mkdir -p "$(dirname "$link")"
ln -sfn "$dir/bin/clipse" "$link"
"$link" -v
