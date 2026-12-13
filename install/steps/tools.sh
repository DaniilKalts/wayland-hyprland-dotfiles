#!/usr/bin/env bash
# Yazi's flavor, Tmux plugins and the Espanso text expander.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

# ── Yazi ──────────────────────────────────────────────────────────────────────
# The Dracula flavor at the revision pinned in config/yazi/.../package.toml.
if has ya; then
    if ya pkg install > /dev/null; then
        ok "Yazi flavor is installed"
    else
        fail "Yazi flavor install failed. Run 'ya pkg install' to see why"
    fi
else
    fail "yazi is missing (it comes from packages/pacman.txt)"
fi

# ── Tmux ──────────────────────────────────────────────────────────────────────
TPM="$HOME/.tmux/plugins/tpm"
git_sync https://github.com/tmux-plugins/tpm.git "$TPM" "Tmux Plugin Manager"
if [[ -x "$TPM/bin/install_plugins" ]]; then
    "$TPM/bin/install_plugins" > /dev/null 2>&1 || fail "Tmux plugin install failed: press Ctrl+a then I in tmux"
    if (( UPGRADE )); then
        "$TPM/bin/update_plugins" all > /dev/null 2>&1 || fail "Tmux plugin update failed: press Ctrl+a then U in tmux"
    fi
    ok "Tmux plugins are installed"
fi

# ── Espanso ───────────────────────────────────────────────────────────────────
if has espanso; then
    # On Wayland espanso reads the keyboard from /dev/input.
    add_to_group input "espanso reads the keyboard"

    # A package upgrade replaces the binary and drops the capability, so check every run.
    espanso_bin="$(readlink -f "$(command -v espanso)")"
    if [[ "$(getcap "$espanso_bin")" != *cap_dac_override* ]]; then
        sudo setcap cap_dac_override+p "$espanso_bin" || fail "Could not set the input capability on espanso"
    fi

    if systemctl --user is-enabled -q espanso.service 2> /dev/null; then
        ok "Espanso service is registered"
    elif espanso service register > /dev/null 2>&1; then
        ok "Registered the espanso service; it starts with your next session"
    else
        fail "Could not register the espanso service. Run 'espanso service register' in your session"
    fi
else
    fail "espanso is missing (espanso-wayland comes from packages/aur.txt)"
fi
