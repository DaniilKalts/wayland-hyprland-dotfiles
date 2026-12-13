#!/usr/bin/env bash
# The pinned Neovim release, and its plugins at the commits in lazy-lock.json.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

bash "$DOTFILES/bin/install-neovim.sh"

# Restore, not update: plugins stay frozen until lazy-lock.json changes.
# Mason installs the language servers on the first start.
info "Restoring plugins to lazy-lock.json"
if "$HOME/.local/bin/nvim" --headless "+Lazy! restore" +qa > /dev/null 2>&1; then
    ok "Neovim plugins match lazy-lock.json"
else
    fail "Restoring Neovim plugins failed. Open nvim and run :Lazy restore to see why"
fi
