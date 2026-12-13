#!/usr/bin/env bash
# Set up this Hyprland desktop on a fresh Arch Linux, or bring an existing
# install back in line with the repository. Every step checks before it changes
# anything, so it is safe to run again at any time. See ./install.sh --help.
set -Eeuo pipefail

DOTFILES="$(cd "${BASH_SOURCE[0]%/*}" && pwd -P)"
# Shared by the steps, which run as separate processes: failures and notes for the summary.
RUN_DIR="$(mktemp -d)"
export DOTFILES RUN_DIR
trap 'rm -rf "$RUN_DIR"' EXIT
# shellcheck source=install/lib.sh
source "$DOTFILES/install/lib.sh"

# The steps, in the order they run. Each is install/steps/<name>.sh.
STEPS=(
    "system:Pacman setup and full system upgrade"
    "dotfiles:Home folders, config links and wallpapers"
    "packages:Packages from the official repositories"
    "aur:AUR helper and AUR packages"
    "apps:Flatpak, Snap and npm apps, Whisper, Claude Code"
    "shell:Zsh, Oh My Zsh and plugins"
    "services:System services, timers and user groups"
    "neovim:Pinned Neovim and its plugins"
    "tools:Yazi, Tmux and Espanso"
    "theme:Dracula for GTK, icons and apps"
)
# Run only when asked for by name.
EXTRA_STEPS=(
    "doctor:Report where the system differs from the repository (changes nothing)"
)

usage() {
    cat << EOF
Usage: ./install.sh [options] [step...]

Installs and configures this Hyprland desktop on Arch Linux, or syncs an
existing install with the repository. Safe to run any number of times.
With no steps given, runs them all, in this order:

$(list_steps)

Options:
  -y, --yes          Don't ask before starting
  -n, --no-upgrade   Skip upgrading the system, AUR, Flatpak, npm and plugins;
                     only install what is missing and relink configs
  -l, --list         List the steps
  -h, --help         Show this help

Examples:
  ./install.sh                  Full install, or a full sync with upgrades
  ./install.sh -n dotfiles      Relink configs after editing the repository
  ./install.sh packages aur     Install what was added to packages/*.txt
  ./install.sh doctor           See what differs from the repository
EOF
}

list_steps() {
    local entry
    for entry in "${STEPS[@]}" "${EXTRA_STEPS[@]}"; do
        printf '  %-10s %s\n' "${entry%%:*}" "${entry#*:}"
    done
}

step_description() {
    local entry
    for entry in "${STEPS[@]}" "${EXTRA_STEPS[@]}"; do
        [[ "${entry%%:*}" == "$1" ]] && { printf '%s' "${entry#*:}"; return 0; }
    done
    return 1
}

banner() {
    printf '%s' "$C_PURPLE"
    cat << 'EOF'
  ╔═══════════════════════════════════════════════════════════════════════╗
  ║  ██╗  ██╗██╗   ██╗██████╗ ██████╗ ██╗      █████╗ ███╗   ██╗██████╗   ║
  ║  ██║  ██║╚██╗ ██╔╝██╔══██╗██╔══██╗██║     ██╔══██╗████╗  ██║██╔══██╗  ║
  ║  ███████║ ╚████╔╝ ██████╔╝██████╔╝██║     ███████║██╔██╗ ██║██║  ██║  ║
  ║  ██╔══██║  ╚██╔╝  ██╔═══╝ ██╔══██╗██║     ██╔══██║██║╚██╗██║██║  ██║  ║
  ║  ██║  ██║   ██║   ██║     ██║  ██║███████╗██║  ██║██║ ╚████║██████╔╝  ║
  ║  ╚═╝  ╚═╝   ╚═╝   ╚═╝     ╚═╝  ╚═╝╚══════╝╚═╝  ╚═╝╚═╝  ╚═══╝╚═════╝   ║
  ╚═══════════════════════════════════════════════════════════════════════╝
EOF
    printf '%s\n' "$C_RESET"
}

header() {
    local rule="══════════════════════════════════════════════════════════════════════════════"
    printf '\n%s%s%s\n' "$C_PURPLE" "$rule" "$C_RESET"
    printf '%s  %s%s\n' "$C_CYAN" "$1" "$C_RESET"
    printf '%s%s%s\n\n' "$C_PURPLE" "$rule" "$C_RESET"
}

# Print the file's lines once each, in order, as a list.
print_list() { awk '!seen[$0]++ { print "    - " $0 }' "$1"; }

summary() {
    local elapsed=$((SECONDS - START))
    header "Summary"
    if [[ -s "$RUN_DIR/failures" ]]; then
        err "Problems ($(sort -u "$RUN_DIR/failures" | wc -l)):"
        print_list "$RUN_DIR/failures"
        echo
    fi
    if [[ -s "$RUN_DIR/notes" ]]; then
        info "To do:"
        print_list "$RUN_DIR/notes"
        echo
    fi
    if [[ -s "$RUN_DIR/failures" ]]; then
        warn "Fix these, then run ./install.sh again: steps that are done go by quickly."
    elif (( ${#selected[@]} == ${#STEPS[@]} )); then
        ok "${C_GREEN}${C_BOLD}All done!${C_RESET} The system matches the repository."
    else
        ok "${C_GREEN}${C_BOLD}Done:${C_RESET} ${selected[*]}."
    fi
    printf '%sFinished in %dm %02ds.%s\n' "$C_DIM" $((elapsed / 60)) $((elapsed % 60)) "$C_RESET"
}

# ── Arguments ─────────────────────────────────────────────────────────────────
ASSUME_YES=0
requested=()
while (( $# )); do
    case "$1" in
        -y | --yes) ASSUME_YES=1 ;;
        -n | --no-upgrade) UPGRADE=0 ;;
        -l | --list) list_steps; exit 0 ;;
        -h | --help) usage; exit 0 ;;
        -*) die "Unknown option: $1 (see ./install.sh --help)" ;;
        *) step_description "$1" > /dev/null || die "Unknown step: $1 (see ./install.sh --list)"
           requested+=("$1") ;;
    esac
    shift
done
export UPGRADE

# The steps to run, always in the order of STEPS.
selected=()
if (( ${#requested[@]} == 0 )); then
    for entry in "${STEPS[@]}"; do selected+=("${entry%%:*}"); done
else
    for entry in "${STEPS[@]}" "${EXTRA_STEPS[@]}"; do
        if [[ " ${requested[*]} " == *" ${entry%%:*} "* ]]; then selected+=("${entry%%:*}"); fi
    done
fi

# ── Checks ────────────────────────────────────────────────────────────────────
(( EUID != 0 )) || die "Run this as your own user, not root: it uses sudo where needed."
[[ -f /etc/arch-release ]] || die "This installer is for Arch Linux."

# The report alone needs no sudo, network or confirmation.
if [[ "${selected[*]}" == doctor ]]; then
    bash "$DOTFILES/install/steps/doctor.sh" && exit 0 || exit 1
fi

has sudo || die "sudo is required: install it and add your user to the wheel group."
curl -fsS --max-time 15 -o /dev/null https://archlinux.org \
    || die "No internet connection: connect first (for example with nmtui or iwctl)."

# Links point into the repository, so it has to stay where it is.
case "$DOTFILES" in
    /tmp/* | */Downloads/* | */downloads/*)
        warn "The links will point into $DOTFILES: keep the repository there, or move it first." ;;
esac

# ── Start ─────────────────────────────────────────────────────────────────────
banner
printf '%sThis Hyprland desktop, installed or brought in sync with the repository.%s\n' "$C_CYAN" "$C_RESET"
printf '  Repository: %s\n' "$(tilde "$DOTFILES")"
printf '  Steps:      %s\n' "${selected[*]}"
if (( UPGRADE )); then
    printf '  Upgrades:   yes: system, AUR, Flatpak, npm and plugins (-n to skip)\n\n'
else
    printf '  Upgrades:   no (--no-upgrade)\n\n'
fi

if (( ! ASSUME_YES )) && [[ -t 0 ]]; then
    read -rp "Press Enter to start, or Ctrl+C to cancel... " || exit 1
fi

# Ask for the password once and keep sudo's ticket fresh until the run ends.
sudo -v || die "sudo did not accept the password."
keep_sudo_alive() {
    trap - ERR
    while kill -0 "$1" 2> /dev/null; do
        sudo -n -v 2> /dev/null || true
        sleep 50 || break
    done
}
keep_sudo_alive "$$" &
keepalive=$!
trap 'pkill -P "$keepalive" 2> /dev/null; kill "$keepalive" 2> /dev/null; rm -rf "$RUN_DIR"' EXIT

# One run at a time: two package managers or two stows at once would collide.
# Only this process holds the lock: steps run with it closed, so a daemon one of
# them starts (gpg-agent, a tmux server) can't keep it after the run.
mkdir -p "$STATE_DIR"
exec {lock}> "$STATE_DIR/install.lock"
flock -n "$lock" || die "install.sh is already running."
trap 'echo; err "Interrupted. Run ./install.sh again to finish: steps that are done go by quickly."; exit 130' INT TERM

START=$SECONDS
index=0
for name in "${selected[@]}"; do
    index=$((index + 1))
    header "${index}/${#selected[@]}  $(step_description "$name")"
    # Its own process, so errexit stops just this step, whatever happens.
    if ! bash "$DOTFILES/install/steps/$name.sh" {lock}>&-; then
        if [[ "$name" == system ]]; then
            # Installing packages on a half-upgraded system is a partial upgrade,
            # which Arch does not support: stop here.
            fail "The system upgrade failed, so nothing else was run. Fix the error above and run again"
            break
        fi
        fail "The $name step stopped early; see the error above. The other steps still ran"
    fi
done

summary
if [[ -s "$RUN_DIR/failures" ]]; then exit 1; fi
