#!/usr/bin/env bash
# Read-only report of where this system and the repository disagree: packages
# listed but missing, packages installed but not listed, links that are missing
# or blocked, and errors Herdr reports for its mods. Changes nothing;
# `./install.sh doctor`.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

problems=0

section() { printf '\n%s%s%s\n' "$C_BOLD" "$1" "$C_RESET"; }

# show TITLE ITEM...: a titled list, when there is anything in it; names are
# wrapped into lines, paths and other text get a line each.
show() {
    local title="$1" item
    shift
    (( $# )) || return 0
    warn "$title ($#):"
    for item in "$@"; do
        if [[ "$item" == */* || "$item" == *' '* ]]; then
            printf '      %s\n' "$@"
            return 0
        fi
    done
    printf '%s\n' "$@" | fmt -w 90 | sed 's/^/      /'
}

# ── Packages ──────────────────────────────────────────────────────────────────
section "Packages"
mapfile -t repo_wanted < <(wanted_pacman_packages | sort -u)
mapfile -t aur_wanted < <(wanted_aur_packages | sort -u)
mapfile -t missing < <(printf '%s\n' "${repo_wanted[@]}" "${aur_wanted[@]}" | not_installed)
show "Listed but not installed" "${missing[@]}"
problems=$((problems + ${#missing[@]}))

# Explicitly installed and in no list. The base system archinstall sets up is left out.
mapfile -t unlisted < <(comm -23 <(pacman -Qqe | sort -u) \
    <(printf '%s\n' "${repo_wanted[@]}" "${aur_wanted[@]}" | sort -u) \
    | grep -vxE 'base|linux(-lts|-zen|-hardened)?(-headers)?|linux-firmware(-.*)?|sudo|grub|efibootmgr|os-prober|(amd|intel)-ucode|yay(-bin|-git)?|.*-debug' || true)
show "Installed but not listed (add them to packages/*.txt, or remove them)" "${unlisted[@]}"

if has snap; then
    mapfile -t snaps < <(list_words "$DOTFILES/packages/snap.txt" | sort -u)
    mapfile -t snap_missing < <(for app in "${snaps[@]}"; do snap list "$app" > /dev/null 2>&1 || echo "$app"; done)
    show "Snaps listed but not installed" "${snap_missing[@]}"
    problems=$((problems + ${#snap_missing[@]}))
fi

(( ${#missing[@]} + ${#unlisted[@]} )) || ok "Installed packages match the lists"

# ── Links ─────────────────────────────────────────────────────────────────────
section "Links"
unlinked=()
blocked=()
# The same plan the dotfiles step links by (link_plan in lib.sh).
check_package() {
    local pkg="${1%/}" target="$2" record rel dst
    while IFS= read -r -d '' record; do
        rel="${record:1}" dst="$target/$rel"
        case "${record:0:1}" in
            F) [[ "$(realpath -m -- "$dst")" == "$(realpath -- "$pkg/$rel")" ]] && continue ;;
            D) folder_linked "$dst" "$pkg/$rel" && continue
               # A real folder, as per-file linking left it: relinked whole, nothing to back up.
               if [[ -d "$dst" && ! -L "$dst" ]]; then unlinked+=("$(tilde "$dst")/"); continue; fi ;;
            *) continue ;;
        esac
        if [[ -e "$dst" || -L "$dst" ]]; then blocked+=("$(tilde "$dst")"); else unlinked+=("$(tilde "$dst")"); fi
    done < <(link_plan "$pkg")
}
for dir in "$DOTFILES"/config/*/ "$DOTFILES"/home/*/; do check_package "$dir" "$HOME"; done
check_package "$DOTFILES/bin" "$HOME/.local/bin"
show "Not linked yet" "${unlinked[@]}"
show "Blocked by another file (./install.sh moves it to a backup)" "${blocked[@]}"
problems=$((problems + ${#unlinked[@]} + ${#blocked[@]}))
(( ${#unlinked[@]} + ${#blocked[@]} )) || ok "Every config file is linked"

# ── Herdr ─────────────────────────────────────────────────────────────────────
# Mod errors as the open window reports them. Not `herdr-app check`: that runs
# the mod for real (toast-desktop would pop up a notification). Errors in a mod
# are not drift, so they are shown but not counted.
if has herdr-app && has jq; then
    section "Herdr"
    if ! pgrep -u "$USER" -x herdr-app > /dev/null; then
        info "Herdr is not open, so its mods were not checked"
    elif ! herdr_status="$(timeout 10 herdr-app status 2> /dev/null)" \
        || ! jq -e 'has("errors")' <<< "$herdr_status" > /dev/null 2>&1; then
        warn "Could not read Herdr's status (herdr-app status)"
    else
        mapfile -t herdr_errors < <(jq -r '.errors[] | if type == "string" then . else tojson end' <<< "$herdr_status")
        if (( ${#herdr_errors[@]} )); then
            show "Herdr reports errors (herdr-app status; to test one mod: herdr-app check <folder>)" "${herdr_errors[@]}"
        else
            ok "Herdr loads every mod without errors"
        fi
    fi
fi

# ── Shell ─────────────────────────────────────────────────────────────────────
section "Shell"
if [[ "$(getent passwd "$USER" | cut -d: -f7)" == */zsh ]]; then
    ok "zsh is your login shell"
else
    warn "Your login shell is not zsh"
    problems=$((problems + 1))
fi

# ── Repository ────────────────────────────────────────────────────────────────
# Apps that save their own settings write through the links into the repository.
section "Repository"
if ! git -C "$DOTFILES" rev-parse --git-dir > /dev/null 2>&1; then
    warn "$(tilde "$DOTFILES") is not a git clone, so changes can't be tracked or pulled"
else
    mapfile -t changes < <(git -C "$DOTFILES" status --short)
    if (( ${#changes[@]} )); then
        show "Uncommitted changes (your edits, or apps saving settings through the links)" "${changes[@]}"
    else
        ok "No uncommitted changes"
    fi
fi

echo
if (( problems )); then
    warn "$problems things differ from the repository; './install.sh' brings them in line"
else
    ok "The system matches the repository"
fi
