#!/usr/bin/env bash
# System services, maintenance timers, the PostgreSQL cluster and user groups.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

if ! systemd_running; then
    warn "systemd is not running here (chroot or container): units are enabled, not started"
fi

# ── Network ───────────────────────────────────────────────────────────────────
# archinstall may have set up systemd-networkd and iwd instead. Two network
# managers fight over the interfaces, so NetworkManager takes over at the next
# boot rather than now, in the middle of the downloads.
if systemctl is-enabled -q NetworkManager.service 2> /dev/null; then
    enable_unit NetworkManager.service
else
    others=()
    for unit in systemd-networkd.service iwd.service; do
        if systemctl is-enabled -q "$unit" 2> /dev/null; then others+=("$unit"); fi
    done
    if (( ${#others[@]} )); then
        sudo systemctl enable --quiet NetworkManager.service
        for unit in "${others[@]}"; do disable_unit "$unit"; done
        note "NetworkManager replaces ${others[*]} from the next boot: reboot, then connect with nmtui or wifitui"
    else
        enable_unit NetworkManager.service
    fi
fi

# ── Daemons ───────────────────────────────────────────────────────────────────
enable_unit bluetooth.service

# Docker and libvirt start on first use, through their sockets, not at boot:
# docker.service waits for the network to come online, which held up boot by
# about 6 seconds. Containers with a restart policy start with the daemon.
# The service goes first: disabling libvirtd.service also disables the sockets
# it names under Also=, so the other order would leave libvirt off entirely.
for daemon in docker libvirtd; do
    if systemctl is-enabled -q "$daemon.service" 2> /dev/null; then
        disable_unit "$daemon.service"
        note "$daemon now starts on first use instead of at boot ($daemon.socket)"
    fi
    enable_unit "$daemon.socket"
done

# PostgreSQL needs its database cluster created once.
if [[ -e /usr/lib/systemd/system/postgresql.service ]]; then
    if ! sudo test -e /var/lib/postgres/data/PG_VERSION; then
        info "Creating the PostgreSQL database cluster"
        sudo -iu postgres initdb -D /var/lib/postgres/data > /dev/null
    fi
    enable_unit postgresql.service
else
    fail "PostgreSQL is not installed (it comes from packages/pacman.txt)"
fi

# ── Timers ────────────────────────────────────────────────────────────────────
# Weekly: pick the fastest mirrors, trim the package cache and the SSD.
for timer in reflector.timer paccache.timer fstrim.timer; do
    enable_unit "$timer"
done

ok "Services are enabled"

# ── Groups ────────────────────────────────────────────────────────────────────
add_to_group docker "run containers without sudo"
add_to_group libvirt "manage virtual machines without sudo"
