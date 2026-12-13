#!/usr/bin/env bash
# Home folders, config links (GNU Stow) and wallpapers.
#
# Every file of config/<app>/ and home/<app>/ is linked into ~, and bin/ into
# ~/.local/bin, one link per file (--no-folding). Directories stay real, so
# whatever apps write next to their config (clipboard history, caches, logs)
# never lands in the repository. Two exceptions, both set in lib.sh (link_plan):
#   - Folders in WHOLE_FOLDERS (Herdr mods) are linked whole: Herdr refuses a
#     mod whose files resolve outside its folder, and watches the folder.
#   - Files git ignores are left out: apps generated them in the repository,
#     and the app that made them would replace the link again on every run.
# Whatever is in the way of a link is moved to ~/.local/state/dotfiles/backups/
# first, so stow never stops on a conflict.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

MANIFEST="$STATE_DIR/links"
linked=()  # every link target, for the manifest
changed=() # packages whose links changed

# Real directories, so stow never turns one of them into a link into the repository.
mkdir -p "$HOME"/{.config,.local/bin,.local/share,.local/state}
# Folders named in user-dirs.dirs, and the ones scripts save into.
mkdir -p "$HOME"/{documents,downloads,programs,projects,recordings} "$HOME"/pictures/{screenshots,wallpapers}

# clear_parents TARGET REL: the folders above TARGET/REL have to be real ones.
# A symlink or a file where one of them belongs is removed (a link of ours,
# from older installs) or moved to the backup; everything below it goes too.
clear_parents() {
    local path="$1" part
    local -a parts=()
    if [[ "$2" == */* ]]; then IFS=/ read -ra parts <<< "${2%/*}"; fi
    for part in "${parts[@]}"; do
        path+="/$part"
        if links_into_repo "$path"; then
            rm -f -- "$path"
            return 0
        elif [[ -L "$path" || (-e "$path" && ! -d "$path") ]]; then
            backup "$path"
            return 0
        fi
    done
}

# clear_way TARGET REL SRC: make room for the link TARGET/REL -> SRC.
clear_way() {
    local target="$1" rel="$2" src="$3"
    local dst="$target/$rel"

    # Already ours, as a file link or (from older installs) a folded directory link.
    [[ "$(realpath -m -- "$dst")" == "$(realpath -- "$src")" ]] && return 0

    clear_parents "$target" "$rel"
    if links_into_repo "$dst"; then
        rm -f -- "$dst"                     # a stale link of ours
    elif [[ -f "$dst" && ! -L "$dst" ]] && cmp -s -- "$dst" "$src"; then
        rm -f -- "$dst"                     # an identical copy: nothing to keep
    elif [[ -e "$dst" || -L "$dst" ]]; then
        backup "$dst"
    fi
}

# link_folder TARGET REL SRC: link the folder TARGET/REL to SRC as a whole.
link_folder() {
    local target="$1" rel="$2" src="$3" path
    local dst="$target/$rel"

    clear_parents "$target" "$rel"
    if [[ -d "$dst" && ! -L "$dst" ]]; then
        # A real folder, as per-file linking leaves it: our links and identical
        # copies go, and if anything else is left the folder goes to the backup.
        while IFS= read -r -d '' path; do
            if links_into_repo "$path" || cmp -s -- "$path" "$src/${path#"$dst"/}"; then
                rm -f -- "$path"
            fi
        done < <(find "$dst" ! -type d -print0)
        find "$dst" -mindepth 1 -depth -type d -empty -delete
        rmdir -- "$dst" 2> /dev/null || backup "$dst"
    elif links_into_repo "$dst"; then
        rm -f -- "$dst"
    elif [[ -e "$dst" || -L "$dst" ]]; then
        backup "$dst"
    fi
    mkdir -p -- "${dst%/*}"
    ln -sr -- "$src" "$dst"
}

# A stow --ignore pattern for exactly PATH: stow matches the Perl regex
# against paths relative to the target and appends \z itself.
ignore_pattern() { perl -e 'print "^", quotemeta $ARGV[0]' -- "$1"; }

# link_package DIR TARGET
link_package() {
    local pkg="${1%/}" target="$2" name record rel output count relinked=0
    local -a ignore=()
    name="${pkg##*/}"

    while IFS= read -r -d '' record; do
        rel="${record:1}"
        case "${record:0:1}" in
            F)  clear_way "$target" "$rel" "$pkg/$rel"
                linked+=("$target/$rel") ;;
            D)  if ! folder_linked "$target/$rel" "$pkg/$rel"; then
                    link_folder "$target" "$rel" "$pkg/$rel"
                    relinked=1
                fi
                linked+=("$target/$rel")
                ignore+=("--ignore=$(ignore_pattern "$rel")") ;;
            S)  ignore+=("--ignore=$(ignore_pattern "$rel")") ;;
        esac
    done < <(link_plan "$pkg")

    if ! output="$(stow --verbose=1 --restow --no-folding "${ignore[@]}" \
        --dir "${pkg%/*}" --target "$target" "$name" 2>&1)"; then
        fail "Could not link $name:"$'\n'"$output"
        return 0
    fi

    # Restow unlinks and relinks everything; only links that differ from before count.
    count="$(awk '/^UNLINK: / { gone[$2] = 1 }
                  /^LINK: / { if (/\(reverts previous action\)$/) delete gone[$2]; else n++ }
                  END { for (path in gone) n++; print n + 0 }' <<< "$output")"
    if (( count > 0 || relinked )); then changed+=("$name"); fi
    if (( relinked )) && [[ "$name" == herdr-app ]]; then
        note "Restart Herdr so it loads the mods from their linked folders"
    fi
}

# Hyprland writes a default hyprland.conf when it starts without a config;
# this setup is hyprland.lua only.
hypr_default="$HOME/.config/hypr/hyprland.conf"
if [[ -e "$hypr_default" ]] && ! links_into_repo "$hypr_default"; then
    backup "$hypr_default"
fi

packages=0
for dir in "$DOTFILES"/config/*/ "$DOTFILES"/home/*/; do
    link_package "$dir" "$HOME"
    packages=$((packages + 1))
done
link_package "$DOTFILES/bin" "$HOME/.local/bin"
packages=$((packages + 1))

if (( ${#changed[@]} )); then
    ok "Linked $packages packages; updated: ${changed[*]}"
else
    ok "All $packages packages are linked"
fi

# Links of files and packages removed from the repository since the last run.
if [[ -f "$MANIFEST" ]]; then
    removed=0
    while IFS= read -r old; do
        if links_into_repo "$old" && [[ ! -e "$old" ]]; then
            rm -f -- "$old"
            rmdir --ignore-fail-on-non-empty -- "${old%/*}" 2> /dev/null || true
            removed=$((removed + 1))
        fi
    done < <(comm -23 <(sort -u "$MANIFEST") <(printf '%s\n' "${linked[@]}" | sort -u))
    if (( removed )); then ok "Removed $removed links to files no longer in the repository"; fi
fi
mkdir -p "$STATE_DIR"
printf '%s\n' "${linked[@]}" | sort -u > "$MANIFEST"

# The repository holds no identity: home/git/.gitconfig includes ~/.gitconfig.local for it.
if ! git config --file "$HOME/.gitconfig.local" user.email > /dev/null 2>&1; then
    note "Set your git identity: git config --file ~/.gitconfig.local user.name \"Your Name\" (and user.email)"
fi

# Copied, not linked: waypaper's folder also holds wallpapers added by hand.
copied="$(cp -Ruv -- "$DOTFILES/wallpapers/." "$HOME/pictures/wallpapers/" | grep -c ' -> ' || true)"
if (( copied )); then ok "Copied $copied wallpapers to ~/pictures/wallpapers"; else ok "Wallpapers are in place"; fi

# Apply a changed Hyprland config in the running session.
if [[ " ${changed[*]} " == *" hypr "* && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && has hyprctl; then
    hyprctl reload > /dev/null && ok "Reloaded Hyprland"
fi
