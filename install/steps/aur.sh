#!/usr/bin/env bash
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

if has yay; then
    ok "yay is installed"
else
    info "Building yay from the AUR"
    build="$RUN_DIR/yay-bin"
    rm -rf "$build"
    git clone --depth 1 --quiet https://aur.archlinux.org/yay-bin.git "$build"
    (cd "$build" && makepkg -si --needed --noconfirm)
    ok "Installed yay"
fi

mapfile -t wanted < <(wanted_aur_packages)
install_missing yay "${wanted[@]}"

info "Upgrading AUR packages"
if yay -Sua "${YAY_FLAGS[@]}"; then
    ok "AUR packages are up to date"
else
    fail "Some AUR packages failed to upgrade. Run 'yay -Sua' to see why"
fi
