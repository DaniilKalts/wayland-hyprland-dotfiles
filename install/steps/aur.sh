#!/usr/bin/env bash
# The yay AUR helper, the packages in packages/aur.txt, and AUR upgrades.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

if has yay; then
    ok "yay is installed"
else
    info "Building yay from the AUR"
    build="$RUN_DIR/yay-bin" # removed with the rest of the run's files
    rm -rf "$build"
    git clone --depth 1 --quiet https://aur.archlinux.org/yay-bin.git "$build"
    (cd "$build" && makepkg -si --needed --noconfirm)
    ok "Installed yay"
fi

mapfile -t wanted < <(wanted_aur_packages)
install_missing yay "${wanted[@]}"

# Official packages were upgraded by the system step; this upgrades the AUR ones.
if (( UPGRADE )); then
    info "Upgrading AUR packages"
    if yay -Sua --noconfirm --answerclean None --answerdiff None; then
        ok "AUR packages are up to date"
    else
        fail "Some AUR packages failed to upgrade. Run 'yay -Sua' to see why"
    fi
fi
