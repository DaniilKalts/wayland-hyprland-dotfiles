#!/usr/bin/env bash
# Pacman setup and a full system upgrade, plus the tools the later steps need.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

PACMAN_CONF=/etc/pacman.conf
# Needed before anything else: building AUR packages, cloning, linking, detecting hardware.
BOOTSTRAP=(base-devel git stow pciutils)

refresh=0

# multilib holds the 32-bit libraries for Wine and the GPU drivers.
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
    refresh=1
fi

# Colored output, and several downloads at once.
for option in Color ParallelDownloads; do
    if grep -q "^#$option" "$PACMAN_CONF" && ! grep -q "^$option" "$PACMAN_CONF"; then
        sudo sed -i "0,/^#$option/ s/^#$option/$option/" "$PACMAN_CONF"
        info "Enabled $option in pacman.conf"
    fi
done

# Arch only supports full upgrades: databases are never refreshed without one.
if (( UPGRADE || refresh )); then
    # A new keyring first, so packages signed by new keys verify on an old install.
    info "Refreshing the package databases and keyring"
    sudo pacman -Sy --needed --noconfirm archlinux-keyring
    info "Upgrading the system"
    sudo pacman -Su --needed --noconfirm "${BOOTSTRAP[@]}"
    ok "System is up to date"
else
    warn "Skipping the system upgrade (--no-upgrade)"
    install_missing pacman "${BOOTSTRAP[@]}"
fi

# The running kernel's modules disappear when the kernel is upgraded.
if compgen -G '/usr/lib/modules/*/vmlinuz' > /dev/null && [[ ! -d "/usr/lib/modules/$(uname -r)" ]]; then
    note "The kernel was upgraded: reboot to run it"
fi

if has pacdiff; then
    pacnew="$(pacdiff --output 2> /dev/null | wc -l || true)"
    if (( pacnew > 0 )); then
        note "$pacnew config files in /etc have a .pacnew version to merge: sudo DIFFPROG='nvim -d' pacdiff"
    fi
fi
