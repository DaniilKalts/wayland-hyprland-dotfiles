#!/usr/bin/env bash
# Set up this Hyprland desktop on a fresh Arch Linux, or bring an existing
# install back in line with the repository. Every step checks before it changes
# anything, so it is safe to run again at any time.
#
#   ./install.sh           install, or sync with the repository (with upgrades)
#   ./install.sh doctor    show where the system differs (changes nothing)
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
usage() {
    cat << EOF
Usage: ./install.sh           install this desktop, or sync it with the repository
       ./install.sh doctor    show where the system differs from the repository

Safe to run any number of times. Each run is saved to
~/.local/state/dotfiles/logs/latest.log (read it with less -R).
EOF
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
    else
        ok "${C_GREEN}${C_BOLD}All done!${C_RESET} The system matches the repository."
    fi
    printf '%sFinished in %dm %02ds.%s\n' "$C_DIM" $((elapsed / 60)) $((elapsed % 60)) "$C_RESET"
    if [[ -n "${DOTFILES_LOG:-}" ]]; then
        printf '%sLog: %s (less -R %s)%s\n' "$C_DIM" "$(tilde "$DOTFILES_LOG")" \
            "$(tilde "$LOG_DIR/latest.log")" "$C_RESET"
    fi
}

# ── Arguments ─────────────────────────────────────────────────────────────────
doctor=0
case "$*" in
    "") ;;
    doctor) doctor=1 ;;
    -h | --help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

# ── Checks ────────────────────────────────────────────────────────────────────
(( EUID != 0 )) || die "Run this as your own user, not root: it uses sudo where needed."
[[ -f /etc/arch-release ]] || die "This installer is for Arch Linux."

# The report needs no sudo or network, and changes nothing.
if (( doctor )); then
    bash "$DOTFILES/install/steps/doctor.sh" && exit 0 || exit 1
fi

# ── Log ───────────────────────────────────────────────────────────────────────
# Run again inside script(1), which saves everything shown to a log and still
# gives the run a real terminal: colors, progress bars and the password prompt
# work as usual (typed input, the password included, is not saved).
LOG_DIR="$STATE_DIR/logs"
KEEP_LOGS=10
if [[ -z "${DOTFILES_LOG:-}" && -t 0 && -t 1 ]] && has script; then
    mkdir -p "$LOG_DIR"
    logs=("$LOG_DIR"/install-*.log) # oldest first: the names are dates
    if (( ${#logs[@]} >= KEEP_LOGS )); then
        rm -f -- "${logs[@]:0:${#logs[@]}-KEEP_LOGS+1}"
    fi
    DOTFILES_LOG="$LOG_DIR/install-$(date +%Y-%m-%d_%H-%M-%S).log"
    export DOTFILES_LOG
    ln -sfn "${DOTFILES_LOG##*/}" "$LOG_DIR/latest.log"
    rm -rf "$RUN_DIR" # exec skips the EXIT trap; the run inside makes its own
    exec script --quiet --return --flush --command "$(printf '%q' "$DOTFILES/install.sh")" "$DOTFILES_LOG"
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
printf '  Repository: %s\n\n' "$(tilde "$DOTFILES")"

# Ask for the password once (Ctrl+C there cancels the run) and keep sudo's
# ticket fresh until the run ends.
sudo -v || die "sudo did not accept the password."
keep_sudo_alive() {
    trap - ERR
    while kill -0 "$1" 2> /dev/null; do
        sudo -n -v 2> /dev/null || true
        sleep 50 || break
    done
}
# Quiet: bash would report the sleep it is killed in as "Terminated".
keep_sudo_alive "$$" 2> /dev/null &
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
for entry in "${STEPS[@]}"; do
    name="${entry%%:*}"
    index=$((index + 1))
    header "${index}/${#STEPS[@]}  ${entry#*:}"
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
