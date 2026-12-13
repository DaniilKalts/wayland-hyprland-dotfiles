#!/usr/bin/env bash
# Zsh as the login shell, with Oh My Zsh, Powerlevel10k and the plugins .zshrc loads.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

OMZ="$HOME/.oh-my-zsh"
OMZ_CUSTOM="$OMZ/custom"

# A plain clone is what the Oh My Zsh installer makes too; .zshrc comes from home/zsh.
git_sync https://github.com/ohmyzsh/ohmyzsh.git "$OMZ" "Oh My Zsh"
[[ -d "$OMZ/.git" ]] || die "Oh My Zsh is missing, so its theme and plugins can't be installed"

# Repository and where .zshrc expects it, under $ZSH_CUSTOM.
ADDONS=(
    "romkatv/powerlevel10k                 themes/powerlevel10k"
    "zsh-users/zsh-syntax-highlighting     plugins/zsh-syntax-highlighting"
    "zsh-users/zsh-autosuggestions         plugins/zsh-autosuggestions"
    "zsh-users/zsh-completions             plugins/zsh-completions"
    "zsh-users/zsh-history-substring-search plugins/zsh-history-substring-search"
    "MichaelAquilina/zsh-you-should-use    plugins/you-should-use"
)

# Cloned or updated side by side: each is a separate small download.
pids=()
for addon in "${ADDONS[@]}"; do
    read -r repo dir <<< "$addon"
    git_sync "https://github.com/$repo.git" "$OMZ_CUSTOM/$dir" "${repo##*/}" &
    pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done

zsh_path="$(command -v zsh)"
if [[ "$(getent passwd "$USER" | cut -d: -f7)" == "$zsh_path" ]]; then
    ok "zsh is your login shell"
else
    sudo chsh -s "$zsh_path" "$USER"
    ok "zsh is now your login shell"
    note "Log out and back in to start using zsh"
fi
