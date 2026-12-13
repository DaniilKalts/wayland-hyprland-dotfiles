#!/usr/bin/env bash
# Packages from the official repositories: packages/pacman.txt plus the drivers
# and microcode for this machine.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

mapfile -t wanted < <(wanted_pacman_packages | sort -u)

# A name the repositories don't know would fail the whole transaction: report it instead.
mapfile -t unknown < <(comm -23 <(printf '%s\n' "${wanted[@]}") \
    <({ pacman -Slq; pacman -Sg | cut -d' ' -f1; } | sort -u))
for name in "${unknown[@]}"; do
    fail "$name is not in the official repositories (renamed, or moved to the AUR? Then list it in packages/aur.txt)"
done
mapfile -t wanted < <(comm -23 <(printf '%s\n' "${wanted[@]}") <(printf '%s\n' "${unknown[@]}"))

install_missing pacman "${wanted[@]}"

# rustup installs no toolchain by itself; cargo is needed by zsh's PATH and Mason.
if has rustup && ! grep -q '^stable' <<< "$(rustup toolchain list 2> /dev/null)"; then
    info "Installing the stable Rust toolchain"
    rustup default stable
fi
