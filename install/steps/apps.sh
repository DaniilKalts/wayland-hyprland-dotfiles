#!/usr/bin/env bash
# Apps from Flatpak, Snap and npm (packages/*.txt), Whisper for yt-transcript.sh, and Claude Code.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

# ── Flatpak ───────────────────────────────────────────────────────────────────
if has flatpak; then
    sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    mapfile -t wanted < <(list_words "$DOTFILES/packages/flatpak.txt")
    for app in "${wanted[@]}"; do
        flatpak info "$app" > /dev/null 2>&1 && continue
        info "Installing $app (Flatpak)"
        sudo flatpak install --noninteractive flathub "$app" || fail "Could not install the Flatpak $app"
    done
    if (( UPGRADE )) && [[ -n "$(flatpak list --app --columns=application)" ]]; then
        sudo flatpak update --noninteractive > /dev/null || fail "Flatpak update failed. Run 'flatpak update' to see why"
    fi
    ok "Flatpak is ready (${#wanted[@]} apps listed)"
else
    fail "flatpak is missing (it comes from packages/pacman.txt)"
fi

# ── Snap ──────────────────────────────────────────────────────────────────────
mapfile -t wanted < <(list_words "$DOTFILES/packages/snap.txt")
missing=()
if (( ${#wanted[@]} )); then
    if ! has snap; then
        fail "snap is missing (snapd comes from packages/aur.txt)"
    elif ! systemd_running; then
        warn "Skipping snaps: systemd is not running here (chroot or container)"
    else
        enable_unit snapd.socket
        # Classic snaps expect /snap.
        [[ -e /snap ]] || sudo ln -s /var/lib/snapd/snap /snap
        for app in "${wanted[@]}"; do
            snap list "$app" > /dev/null 2>&1 || missing+=("$app")
        done
        if (( ${#missing[@]} )); then
            sudo timeout 300 snap wait system seed.loaded || warn "snapd is still starting up; installs may fail"
            for app in "${missing[@]}"; do
                info "Installing $app (Snap)"
                sudo snap install "$app" --classic 2> /dev/null || sudo snap install "$app" \
                    || fail "Could not install the snap $app"
            done
        fi
        ok "All ${#wanted[@]} snaps are installed (Snap updates them by itself)"
    fi
fi

# ── npm ───────────────────────────────────────────────────────────────────────
# Global packages live in ~/.npm-global (on PATH in .zshrc), so they need no sudo.
NPM_PREFIX="$HOME/.npm-global"
if has npm; then
    [[ "$(npm config get prefix)" == "$NPM_PREFIX" ]] || npm config set prefix "$NPM_PREFIX"
    mapfile -t wanted < <(list_words "$DOTFILES/packages/npm.txt")
    missing=()
    for pkg in "${wanted[@]}"; do
        [[ -d "$NPM_PREFIX/lib/node_modules/$pkg" ]] || missing+=("$pkg")
    done
    if (( ${#missing[@]} )); then
        info "Installing ${missing[*]} (npm)"
        npm install --global --no-fund --no-audit "${missing[@]}" || fail "npm could not install ${missing[*]}"
    fi
    if (( UPGRADE )); then
        npm update --global --no-fund --no-audit > /dev/null || fail "npm update failed. Run 'npm update -g' to see why"
    fi
    ok "All ${#wanted[@]} npm packages are installed"
else
    fail "npm is missing (it comes from packages/pacman.txt)"
fi

# ── Whisper ───────────────────────────────────────────────────────────────────
# whisper-ctranslate2 transcribes speech for bin/yt-transcript.sh. With an NVIDIA
# GPU it also gets the CUDA libraries (about 2 GB) and runs on the GPU, many
# times faster; without one it runs on the CPU.
if has uv; then
    whisper=(whisper-ctranslate2)
    gpu=0
    if has_nvidia_gpu; then
        gpu=1
        whisper+=(--with nvidia-cublas-cu12 --with 'nvidia-cudnn-cu12>=9,<10')
    fi
    receipt="$(uv tool dir 2> /dev/null)/whisper-ctranslate2/uv-receipt.toml"

    # Installed, and with the CUDA libraries if there is a GPU to use them.
    if [[ -f "$receipt" ]] && { (( ! gpu )) || grep -q nvidia-cublas "$receipt"; }; then
        if (( UPGRADE )); then
            uv tool upgrade whisper-ctranslate2 > /dev/null 2>&1 \
                || fail "Could not upgrade whisper-ctranslate2. Run 'uv tool upgrade whisper-ctranslate2' to see why"
        fi
        ok "whisper-ctranslate2 is installed"
    else
        info "Installing whisper-ctranslate2 for yt-transcript.sh (uv)"
        if uv tool install --force "${whisper[@]}"; then
            ok "Installed whisper-ctranslate2"
        else
            fail "Could not install whisper-ctranslate2. Run: uv tool install ${whisper[*]}"
        fi
    fi
else
    fail "uv is missing (it comes from packages/pacman.txt)"
fi

# ── Claude Code ───────────────────────────────────────────────────────────────
# The native build keeps itself up to date.
if has claude || [[ -x "$HOME/.local/bin/claude" ]]; then
    ok "Claude Code is installed"
else
    info "Installing Claude Code"
    curl -fsSL https://claude.ai/install.sh | bash || fail "Claude Code install failed. Run: curl -fsSL https://claude.ai/install.sh | bash"
fi
