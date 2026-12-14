#!/usr/bin/env bash
# shellcheck source=lib.sh
source "${BASH_SOURCE[0]%/*}/lib.sh"

problems=0

section() { printf '\n%s%s%s\n' "$C_BOLD" "$1" "$C_RESET"; }

problem() {
    err "$1"
    shift
    if (( $# )); then printf '      %s\n' "$@"; fi
    problems=$((problems + 1))
}

needs() { has "$1" || { warn "$1 is not installed: skipped $2"; return 1; }; }

# Prints an ok line for a section that found no problems.
passed() { if (( problems == before )); then ok "$1"; fi; before=$problems; }
before=0

# Parses files as toml or python, printing "file: error" for each that fails.
py_parse() {
    python3 -I - "$@" << 'EOF'
import ast, sys, tomllib
kind, failed = sys.argv[1], False
for name in sys.argv[2:]:
    try:
        with open(name, "rb") as file:
            data = file.read()
        tomllib.loads(data.decode()) if kind == "toml" else ast.parse(data, name)
    except (OSError, ValueError, SyntaxError) as error:
        print(f"{name}: {error}")
        failed = True
sys.exit(failed)
EOF
}

# Tracked files, and new ones git doesn't ignore.
files() { git -C "$DOTFILES" ls-files --cached --others --exclude-standard -- "$@" | sort -u; }

cd "$DOTFILES"

section "Scripts"
mapfile -t scripts < <(files '*.sh')
if needs shellcheck "shell scripts"; then
    output="$(shellcheck -x "${scripts[@]}" 2>&1)" || problem "shellcheck:" "$output"
fi
for file in home/zsh/.zshrc home/zsh/.p10k.zsh; do
    output="$(zsh -n "$file" 2>&1)" || problem "zsh can't parse $file:" "$output"
done
mapfile -t python < <(files 'install/*.py')
output="$(py_parse python "${python[@]}" 2>&1)" || problem "Python can't parse:" "$output"
passed "${#scripts[@]} shell scripts pass shellcheck; zsh and Python files parse"

section "Configs"
if needs Hyprland "the Hyprland config"; then
    # Hyprland won't start, even to verify, without a runtime dir (an SSH login has none).
    output="$(cd / && XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$RUN_DIR}" Hyprland --verify-config \
        -c "$DOTFILES/config/hypr/.config/hypr/hyprland.lua" 2>&1)" || true
    result="$(sed -n '/Config parsing result/,$p' <<< "$output" | sed '1d; /^$/d')"
    [[ "$result" == "config ok" ]] || problem "Hyprland:" "${result:-$(tail -5 <<< "$output")}"
fi

mapfile -t lua < <(files '*.lua')
if needs luac "Lua syntax"; then
    output="$(luac -p "${lua[@]}" 2>&1)" || problem "Lua can't parse:" "$output"
fi
mapfile -t styles < <(files '*.stylua.toml')
if needs stylua "Lua formatting"; then
    for config in "${styles[@]}"; do
        dir="${config%/*}"
        output="$(stylua --check "$dir" 2>&1)" || problem "$dir is not formatted (run: stylua $dir):" "$(head -20 <<< "$output")"
    done
fi

mapfile -t json < <(files '*.json' ':!config/cursor/')
if needs jq "JSON"; then
    for file in "${json[@]}"; do
        output="$(jq empty "$file" 2>&1)" || problem "$file is not valid JSON:" "$output"
    done
fi
mapfile -t toml < <(files '*.toml')
output="$(py_parse toml "${toml[@]}" 2>&1)" || problem "TOML can't parse:" "$output"
passed "Hyprland loads its config; ${#lua[@]} Lua, ${#json[@]} JSON and ${#toml[@]} TOML files parse"

section "Package lists"
mapfile -t dupes < <(list_words packages/*.txt | sort | uniq -d)
(( ${#dupes[@]} == 0 )) || problem "Listed more than once:" "${dupes[*]}"
official="$(pacman -Slq; pacman -Sg | cut -d' ' -f1)"
mapfile -t unknown < <(comm -23 <(list_words packages/pacman.txt | sort -u) <(sort -u <<< "$official"))
(( ${#unknown[@]} == 0 )) || problem "In pacman.txt but not in the official repositories (moved to the AUR?):" "${unknown[*]}"
mapfile -t moved < <(comm -12 <(list_words packages/aur.txt | sort -u) <(sort -u <<< "$official"))
(( ${#moved[@]} == 0 )) || problem "In aur.txt but now in the official repositories (move them to pacman.txt):" "${moved[*]}"
passed "Package lists are consistent"

echo
if (( problems )); then
    err "Problems found: $problems"
    exit 1
fi
ok "The repository checks out"
