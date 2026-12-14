# shellcheck shell=bash

set -Eeuo pipefail
shopt -s nullglob

DOTFILES="${DOTFILES:-$(cd "${BASH_SOURCE[0]%/*}/.." && pwd -P)}"
STATE_DIR="${STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles}"
USER="${USER:-$(id -un)}"
export DOTFILES STATE_DIR USER

# shellcheck disable=SC2034
if [[ -t 1 ]]; then
    C_RED=$'\e[31m' C_GREEN=$'\e[32m' C_YELLOW=$'\e[33m' C_BLUE=$'\e[34m'
    C_PURPLE=$'\e[35m' C_CYAN=$'\e[36m' C_BOLD=$'\e[1m' C_DIM=$'\e[2m' C_RESET=$'\e[0m'
else
    C_RED='' C_GREEN='' C_YELLOW='' C_BLUE='' C_PURPLE='' C_CYAN='' C_BOLD='' C_DIM='' C_RESET=''
fi

info() { printf '%s[*]%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok()   { printf '%s[+]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%s[!]%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
err()  { printf '%s[x]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
die()  { err "$*"; exit 1; }

tilde() { printf '%s' "${1/#"$HOME"/\~}"; }

trap 'err "Failed (exit $?) at ${BASH_SOURCE[0]#"$DOTFILES"/}:$LINENO: $BASH_COMMAND"' ERR

if [[ -z "${RUN_DIR:-}" ]]; then
    RUN_DIR="$(mktemp -d)"
    trap 'rm -rf "$RUN_DIR"' EXIT
fi
BACKUP_DIR="${BACKUP_DIR:-$STATE_DIR/backups/$(date +%Y%m%d-%H%M%S)}"
export RUN_DIR BACKUP_DIR

fail() {
    err "$*"
    printf '%s\n' "$*" >> "$RUN_DIR/failures"
}

note() { printf '%s\n' "$*" >> "$RUN_DIR/notes"; }

has() { command -v "$1" > /dev/null 2>&1; }

systemd_running() { [[ -d /run/systemd/system ]]; }

in_group() { [[ " $(id -nG "$USER") " == *" $1 "* ]]; }

list_words() { sed 's/#.*//' "$@" | tr -s '[:space:]' '\n' | sed '/^$/d'; }

gpu_vendors() { lspci -mm 2> /dev/null | awk -F'"' '$2 ~ /^(VGA compatible|3D|Display) controller$/ { print $4 }'; }

has_nvidia_gpu() { [[ "$(gpu_vendors)" == *NVIDIA* ]]; }

hardware_packages() {
    local gpus cpu kernel
    gpus="$(gpu_vendors)"
    cpu="$(grep -m1 '^vendor_id' /proc/cpuinfo 2> /dev/null || true)"

    echo mesa
    if [[ "$gpus" == *AMD* || "$gpus" == *ATI* ]]; then echo vulkan-radeon lib32-vulkan-radeon; fi
    if [[ "$gpus" == *Intel* ]]; then echo vulkan-intel lib32-vulkan-intel intel-media-driver; fi
    if [[ "$gpus" == *NVIDIA* ]]; then
        echo nvidia-open-dkms nvidia-utils lib32-nvidia-utils
        for kernel in linux linux-lts linux-zen linux-hardened; do
            if pacman -Qq "$kernel" > /dev/null 2>&1; then echo "$kernel-headers"; fi
        done
    fi

    case "$cpu" in
        *AuthenticAMD*) echo amd-ucode ;;
        *GenuineIntel*) echo intel-ucode ;;
    esac
}

wanted_pacman_packages() { list_words "$DOTFILES/packages/pacman.txt"; hardware_packages | tr ' ' '\n'; }
wanted_aur_packages() { list_words "$DOTFILES/packages/aur.txt"; }

not_installed() { comm -23 <(sort -u) <(pacman -Qq | sort -u); }

# AUR packages still built for an older Python. When Arch moves to a new Python,
# the repositories are rebuilt for it but AUR packages are not, and fail to import.
stale_python_packages() {
    local current dir
    current="$(python3 -c 'import sys; print("python%d.%d" % sys.version_info[:2])' 2> /dev/null)" || return 0
    for dir in /usr/lib/python3.*/; do
        dir="${dir%/}"
        [[ "${dir##*/}" == "$current" ]] || pacman -Qoq "$dir" 2> /dev/null || true
    done | sort -u | comm -12 - <(pacman -Qqm | sort -u)
}

YAY_FLAGS=(--noconfirm --answerclean None --answerdiff None --removemake)

install_missing() {
    local manager="$1" pkg
    shift
    local -a missing cmd
    (( $# )) || return 0
    mapfile -t missing < <(printf '%s\n' "$@" | not_installed)

    if (( ${#missing[@]} == 0 )); then
        ok "All $# $manager packages are installed"
        return 0
    fi

    case "$manager" in
        pacman) cmd=(sudo pacman -S --needed --noconfirm) ;;
        yay) cmd=(yay -S --needed "${YAY_FLAGS[@]}") ;;
        *) die "install_missing: unknown manager $manager" ;;
    esac

    info "Installing ${#missing[@]} of $# packages: ${missing[*]}"
    if "${cmd[@]}" "${missing[@]}"; then
        ok "Installed ${#missing[@]} $manager packages"
        return 0
    fi

    warn "Installing them together failed; trying one at a time to find the culprit"
    for pkg in "${missing[@]}"; do
        pacman -Qq "$pkg" > /dev/null 2>&1 && continue
        if ! "${cmd[@]}" "$pkg"; then
            if [[ "$manager" == pacman ]]; then
                fail "pacman could not install $pkg. Run 'sudo pacman -S $pkg' to see why (it may conflict with an installed package)"
            else
                fail "yay could not install $pkg. Run 'yay -S $pkg' to see why (it may conflict, or fail to build)"
            fi
        fi
    done
}

git_sync() {
    local url="$1" dir="$2" name="${3:-${2##*/}}"
    if [[ -d "$dir/.git" ]]; then
        if git -C "$dir" pull --ff-only --quiet 2> /dev/null; then
            ok "$name is up to date"
        else
            fail "Could not update $name in $(tilde "$dir") (local changes?). Try: git -C $(tilde "$dir") pull"
        fi
    elif [[ -e "$dir" ]]; then
        fail "$(tilde "$dir") exists but is not a git checkout, so $name was left alone"
    elif git clone --depth 1 --quiet "$url" "$dir"; then
        ok "Installed $name"
    else
        fail "Could not clone $name from $url"
    fi
}

add_to_group() {
    local group="$1" reason="$2"
    if ! getent group "$group" > /dev/null; then
        fail "Group $group does not exist yet (is the package that creates it installed?)"
    elif in_group "$group"; then
        ok "You are in the $group group"
    else
        sudo usermod -aG "$group" "$USER"
        ok "Added you to the $group group: $reason"
        note "Log out and back in for your new groups to apply"
    fi
}

enable_unit() {
    local unit="$1"
    if [[ ! -e "/usr/lib/systemd/system/$unit" && ! -e "/etc/systemd/system/$unit" ]]; then
        fail "$unit does not exist (is its package installed?)"
        return 0
    fi
    if ! systemctl is-enabled -q "$unit" 2> /dev/null; then
        sudo systemctl enable --quiet "$unit"
        info "Enabled $unit"
    fi
    if systemd_running && ! systemctl is-active -q "$unit"; then
        sudo systemctl start "$unit" || fail "Could not start $unit. See: systemctl status $unit"
    fi
}

disable_unit() {
    if systemctl is-enabled -q "$1" 2> /dev/null; then
        sudo systemctl disable --quiet "$1"
        info "Disabled $1 at boot"
    fi
}

links_into_repo() { [[ -L "$1" && "$(realpath -m -- "$1")" == "$DOTFILES"/* ]]; }

folder_linked() { [[ -L "$1" && "$(realpath -m -- "$1")" == "$(realpath -- "$2")" ]]; }

# How a config package reaches ~ (see "How configs are linked" in README.md):
# every file is linked on its own, except these folders, linked whole,
WHOLE_FOLDERS=(".config/herdr-app/mods/*/")
# and these files, which their app rewrites as it runs: copied once, then the app's.
SEEDED_FILES=(".config/waypaper/config.ini")

# Prints one NUL-terminated record per path of a package: F<file> to link,
# D<folder> to link whole, C<file> to copy once, S<file> to skip (git ignores it).
link_plan() {
    local pkg="${1%/}" glob dir rel folder
    local -a folders=() files=()
    local -A ignored=() seeded=()
    for rel in "${SEEDED_FILES[@]}"; do seeded[$rel]=1; done

    for glob in "${WHOLE_FOLDERS[@]}"; do
        for dir in "$pkg"/$glob; do
            dir="${dir%/}"
            folders+=("${dir#"$pkg"/}")
            printf 'D%s\0' "${dir#"$pkg"/}"
        done
    done

    while IFS= read -r -d '' rel; do
        case "/$rel" in */.git/* | */.gitignore | */.gitmodules | */.stow-local-ignore) continue ;; esac
        for folder in "${folders[@]}"; do
            [[ "$rel" == "$folder"/* ]] && continue 2
        done
        files+=("$rel")
    done < <(cd "$pkg" && find . -mindepth 1 ! -type d -printf '%P\0')
    (( ${#files[@]} )) || return 0

    if git -C "$pkg" rev-parse --is-inside-work-tree > /dev/null 2>&1; then
        while IFS= read -r -d '' rel; do
            ignored[$rel]=1
        done < <(cd "$pkg" && printf '%s\0' "${files[@]}" | git check-ignore -z --stdin || true)
    fi
    for rel in "${files[@]}"; do
        if [[ -n "${ignored[$rel]:-}" ]]; then
            printf 'S%s\0' "$rel"
        elif [[ -n "${seeded[$rel]:-}" ]]; then
            printf 'C%s\0' "$rel"
        else
            printf 'F%s\0' "$rel"
        fi
    done
}

backup() {
    local path="$1" dest
    dest="$BACKUP_DIR/${path#"$HOME"/}"
    mkdir -p -- "${dest%/*}"
    mv -- "$path" "$dest"
    warn "Moved $(tilde "$path") to $(tilde "$dest")"
    note "Files that were in the way of links were moved to $(tilde "$BACKUP_DIR")"
}
