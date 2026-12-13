#!/usr/bin/env bash
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

PACMAN_CONF=/etc/pacman.conf
BOOTSTRAP=(base-devel git stow pciutils)

if grep -q '^\[multilib\]' "$PACMAN_CONF"; then
    ok "multilib repository is enabled"
else
    info "Enabling the multilib repository"
    if grep -q '^#\[multilib\]' "$PACMAN_CONF"; then
        sudo sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$PACMAN_CONF"
    else
        printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' | sudo tee -a "$PACMAN_CONF" > /dev/null
    fi
    grep -q '^\[multilib\]' "$PACMAN_CONF" || die "Could not enable [multilib] in $PACMAN_CONF; enable it by hand"
fi

for option in Color ParallelDownloads; do
    if grep -q "^#$option" "$PACMAN_CONF" && ! grep -q "^$option" "$PACMAN_CONF"; then
        sudo sed -i "0,/^#$option/ s/^#$option/$option/" "$PACMAN_CONF"
        info "Enabled $option in pacman.conf"
    fi
done

info "Refreshing the package databases and keyring"
sudo pacman -Sy --needed --noconfirm archlinux-keyring
info "Upgrading the system"
sudo pacman -Su --needed --noconfirm "${BOOTSTRAP[@]}"
ok "System is up to date"

if compgen -G '/usr/lib/modules/*/vmlinuz' > /dev/null && [[ ! -d "/usr/lib/modules/$(uname -r)" ]]; then
    note "The kernel was upgraded: reboot to run it"
fi

if has pacdiff; then
    pacnew="$(pacdiff --output 2> /dev/null | wc -l || true)"
    if (( pacnew > 0 )); then
        note "$pacnew config files in /etc have a .pacnew version to merge: sudo DIFFPROG='nvim -d' pacdiff"
    fi
fi
