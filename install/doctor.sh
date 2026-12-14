#!/usr/bin/env bash
# shellcheck source=lib.sh
source "${BASH_SOURCE[0]%/*}/lib.sh"

problems=0

section() { printf '\n%s%s%s\n' "$C_BOLD" "$1" "$C_RESET"; }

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

section "Packages"
mapfile -t repo_wanted < <(wanted_pacman_packages | sort -u)
mapfile -t aur_wanted < <(wanted_aur_packages | sort -u)
mapfile -t missing < <(printf '%s\n' "${repo_wanted[@]}" "${aur_wanted[@]}" | not_installed)
show "Listed but not installed" "${missing[@]}"
problems=$((problems + ${#missing[@]}))

mapfile -t unlisted < <(comm -23 <(pacman -Qqe | sort -u) \
    <(printf '%s\n' "${repo_wanted[@]}" "${aur_wanted[@]}" | sort -u) \
    | grep -vxE 'base|linux(-lts|-zen|-hardened)?(-headers)?|linux-firmware(-.*)?|sudo|grub|efibootmgr|os-prober|(amd|intel)-ucode|yay(-bin|-git)?|.*-debug' || true)
show "Installed but not listed (add them to packages/*.txt, or remove them)" "${unlisted[@]}"

mapfile -t stale < <(stale_python_packages)
show "Built for an older Python, so they fail to start (./install.sh rebuilds them)" "${stale[@]}"
problems=$((problems + ${#stale[@]}))

snap_missing=()
if has snap && [[ ! -S /run/snapd.socket ]]; then
    info "snapd is not running, so the snaps were not checked"
elif has snap; then
    mapfile -t snaps < <(list_words "$DOTFILES/packages/snap.txt" | sort -u)
    mapfile -t snap_missing < <(for app in "${snaps[@]}"; do timeout 20 snap list "$app" > /dev/null 2>&1 || echo "$app"; done)
    show "Snaps listed but not installed" "${snap_missing[@]}"
    problems=$((problems + ${#snap_missing[@]}))
fi

(( ${#missing[@]} + ${#unlisted[@]} + ${#stale[@]} )) || ok "Installed packages match the lists"

section "Links"
unlinked=()
blocked=()
check_package() {
    local pkg="${1%/}" target="$2" record rel dst
    while IFS= read -r -d '' record; do
        rel="${record:1}" dst="$target/$rel"
        case "${record:0:1}" in
            F) [[ "$(realpath -m -- "$dst")" == "$(realpath -- "$pkg/$rel")" ]] && continue ;;
            D) folder_linked "$dst" "$pkg/$rel" && continue
               if [[ -d "$dst" && ! -L "$dst" ]]; then unlinked+=("$(tilde "$dst")/"); continue; fi ;;
            C) [[ -f "$dst" && ! -L "$dst" ]] && continue
               if links_into_repo "$dst"; then unlinked+=("$(tilde "$dst")"); continue; fi ;;
            *) continue ;;
        esac
        if [[ -e "$dst" || -L "$dst" ]]; then blocked+=("$(tilde "$dst")"); else unlinked+=("$(tilde "$dst")"); fi
    done < <(link_plan "$pkg")
}
for dir in "$DOTFILES"/config/*/ "$DOTFILES"/home/*/; do check_package "$dir" "$HOME"; done
check_package "$DOTFILES/bin" "$HOME/.local/bin"
show "Not linked or copied yet" "${unlinked[@]}"
show "Blocked by another file (./install.sh moves it to a backup)" "${blocked[@]}"
problems=$((problems + ${#unlinked[@]} + ${#blocked[@]}))
(( ${#unlinked[@]} + ${#blocked[@]} )) || ok "Every config file is linked"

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

section "Shell"
if [[ "$(getent passwd "$USER" | cut -d: -f7)" == */zsh ]]; then
    ok "zsh is your login shell"
else
    warn "Your login shell is not zsh"
    problems=$((problems + 1))
fi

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
