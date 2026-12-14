#!/usr/bin/env bash
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

MANIFEST="$STATE_DIR/links"
linked=()
changed=()

mkdir -p "$HOME"/{.config,.local/bin,.local/share,.local/state}
mkdir -p "$HOME"/{documents,downloads,programs,projects,recordings} "$HOME"/pictures/{screenshots,wallpapers}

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

clear_way() {
    local target="$1" rel="$2" src="$3"
    local dst="$target/$rel"

    [[ "$(realpath -m -- "$dst")" == "$(realpath -- "$src")" ]] && return 0

    clear_parents "$target" "$rel"
    if links_into_repo "$dst"; then
        rm -f -- "$dst"
    elif [[ -f "$dst" && ! -L "$dst" ]] && cmp -s -- "$dst" "$src"; then
        rm -f -- "$dst"
    elif [[ -e "$dst" || -L "$dst" ]]; then
        backup "$dst"
    fi
}

link_folder() {
    local target="$1" rel="$2" src="$3" path
    local dst="$target/$rel"

    clear_parents "$target" "$rel"
    if [[ -d "$dst" && ! -L "$dst" ]]; then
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

seed_file() {
    local target="$1" rel="$2" src="$3"
    local dst="$target/$rel"

    clear_parents "$target" "$rel"
    if links_into_repo "$dst"; then
        rm -f -- "$dst"
    elif [[ -e "$dst" ]]; then
        return 1
    elif [[ -L "$dst" ]]; then
        backup "$dst"
    fi
    mkdir -p -- "${dst%/*}"
    cp -- "$src" "$dst"
    info "Copied $(tilde "$dst"); from now on the app keeps it up to date"
}

ignore_pattern() { perl -e 'print "^", quotemeta $ARGV[0]' -- "$1"; }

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
            C)  if seed_file "$target" "$rel" "$pkg/$rel"; then relinked=1; fi
                ignore+=("--ignore=$(ignore_pattern "$rel")") ;;
            S)  ignore+=("--ignore=$(ignore_pattern "$rel")") ;;
        esac
    done < <(link_plan "$pkg")

    if ! output="$(stow --verbose=1 --restow --no-folding "${ignore[@]}" \
        --dir "${pkg%/*}" --target "$target" "$name" 2>&1)"; then
        fail "Could not link $name:"$'\n'"$output"
        return 0
    fi

    count="$(awk '/^UNLINK: / { gone[$2] = 1 }
                  /^LINK: / { if (/\(reverts previous action\)$/) delete gone[$2]; else n++ }
                  END { for (path in gone) n++; print n + 0 }' <<< "$output")"
    if (( count > 0 || relinked )); then changed+=("$name"); fi
    if (( relinked )) && [[ "$name" == herdr-app ]] && pgrep -u "$USER" -x herdr-app > /dev/null; then
        note "Restart Herdr so it loads the mods from their linked folders"
    fi
}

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

if ! git config --file "$HOME/.gitconfig.local" user.email > /dev/null 2>&1; then
    note "Set your git identity: git config --file ~/.gitconfig.local user.name \"Your Name\" (and user.email)"
fi

copied="$(cp -Ruv -- "$DOTFILES/wallpapers/." "$HOME/pictures/wallpapers/" | grep -c ' -> ' || true)"
if (( copied )); then ok "Copied $copied wallpapers to ~/pictures/wallpapers"; else ok "Wallpapers are in place"; fi

if [[ " ${changed[*]} " == *" hypr "* && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && has hyprctl; then
    hyprctl reload > /dev/null && ok "Reloaded Hyprland"
fi
