#!/usr/bin/env bash
set -euo pipefail

NVIM_VERSION="v0.13.0"
NVIM_SHA256="c5729f72f4e1928b5a986237f6b9e0751471724734389c3d6110dab857a805a0"

dir="$HOME/.local/opt/nvim-$NVIM_VERSION"
link="$HOME/.local/bin/nvim"

if [[ ! -x "$dir/bin/nvim" ]]; then
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT

    echo "Downloading Neovim $NVIM_VERSION..."
    curl -fL --progress-bar -o "$tmp/nvim.tar.gz" \
        "https://github.com/neovim/neovim/releases/download/$NVIM_VERSION/nvim-linux-x86_64.tar.gz"
    echo "$NVIM_SHA256  $tmp/nvim.tar.gz" | sha256sum --check --quiet

    mkdir -p "$dir"
    tar -xzf "$tmp/nvim.tar.gz" -C "$dir" --strip-components=1
fi

mkdir -p "$(dirname "$link")"
ln -sfn "$dir/bin/nvim" "$link"
echo "$link -> $("$link" --version | head -1)"
