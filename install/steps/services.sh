#!/usr/bin/env bash
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

if ! systemd_running; then
    warn "systemd is not running here (chroot or container): units are enabled, not started"
fi

in_use() { systemctl is-enabled -q "$1" 2> /dev/null || systemctl is-active -q "$1" 2> /dev/null; }

# Starting NetworkManager while another network service runs would drop the
# connection this install still needs: then it only takes over from the next boot.
if systemctl is-enabled -q NetworkManager.service 2> /dev/null; then
    enable_unit NetworkManager.service
else
    others=()
    for unit in systemd-networkd.service iwd.service dhcpcd.service; do
        if in_use "$unit"; then others+=("$unit"); fi
    done
    if (( ${#others[@]} )); then
        sudo systemctl enable --quiet NetworkManager.service
        for unit in "${others[@]}"; do disable_unit "$unit"; done
        note "NetworkManager replaces ${others[*]} from the next boot: reboot, then connect with nmtui or wifitui"
    else
        enable_unit NetworkManager.service
    fi
fi

enable_unit bluetooth.service

for daemon in docker libvirtd; do
    if systemctl is-enabled -q "$daemon.service" 2> /dev/null; then
        disable_unit "$daemon.service"
        note "$daemon now starts on first use instead of at boot ($daemon.socket)"
    fi
    enable_unit "$daemon.socket"
done

if [[ -e /usr/lib/systemd/system/postgresql.service ]]; then
    if ! sudo test -e /var/lib/postgres/data/PG_VERSION; then
        info "Creating the PostgreSQL database cluster"
        sudo -iu postgres initdb -D /var/lib/postgres/data > /dev/null
    fi
    enable_unit postgresql.service
else
    fail "PostgreSQL is not installed (it comes from packages/pacman.txt)"
fi

for timer in reflector.timer paccache.timer fstrim.timer; do
    enable_unit "$timer"
done

ok "Services are enabled"

add_to_group docker "run containers without sudo"
add_to_group libvirt "manage virtual machines without sudo"
