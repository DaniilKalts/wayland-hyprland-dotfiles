#!/usr/bin/env bash
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

if has flatpak; then
    sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    mapfile -t wanted < <(list_words "$DOTFILES/packages/flatpak.txt")
    for app in "${wanted[@]}"; do
        flatpak info "$app" > /dev/null 2>&1 && continue
        info "Installing $app (Flatpak)"
        sudo flatpak install --noninteractive flathub "$app" || fail "Could not install the Flatpak $app"
    done
    if [[ -n "$(flatpak list --app --columns=application)" ]]; then
        sudo flatpak update --noninteractive > /dev/null || fail "Flatpak update failed. Run 'flatpak update' to see why"
    fi
    ok "Flatpak is ready (${#wanted[@]} apps listed)"
else
    fail "flatpak is missing (it comes from packages/pacman.txt)"
fi

mapfile -t wanted < <(list_words "$DOTFILES/packages/snap.txt")
missing=()
if (( ${#wanted[@]} )); then
    if ! has snap; then
        fail "snap is missing (snapd comes from packages/aur.txt)"
    elif ! systemd_running; then
        warn "Skipping snaps: systemd is not running here (chroot or container)"
    else
        enable_unit snapd.socket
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
    npm update --global --no-fund --no-audit > /dev/null || fail "npm update failed. Run 'npm update -g' to see why"
    ok "All ${#wanted[@]} npm packages are installed"
else
    fail "npm is missing (it comes from packages/pacman.txt)"
fi

if has uv; then
    whisper=(whisper-ctranslate2)
    gpu=0
    if has_nvidia_gpu; then
        gpu=1
        whisper+=(--with nvidia-cublas-cu12 --with 'nvidia-cudnn-cu12>=9,<10')
    fi
    receipt="$(uv tool dir 2> /dev/null)/whisper-ctranslate2/uv-receipt.toml"

    if [[ -f "$receipt" ]] && { (( ! gpu )) || grep -q nvidia-cublas "$receipt"; }; then
        uv tool upgrade whisper-ctranslate2 > /dev/null 2>&1 \
            || fail "Could not upgrade whisper-ctranslate2. Run 'uv tool upgrade whisper-ctranslate2' to see why"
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

if has claude || [[ -x "$HOME/.local/bin/claude" ]]; then
    ok "Claude Code is installed"
else
    info "Installing Claude Code"
    if curl -fsSL https://claude.ai/install.sh | bash; then
        ok "Installed Claude Code"
    else
        fail "Claude Code install failed. Run: curl -fsSL https://claude.ai/install.sh | bash"
    fi
fi

DEFAULT_APPS=(
    "thunar inode/directory"
    "viewnior image/png image/jpeg image/gif image/webp image/bmp image/tiff image/avif image/heif image/heic image/jxl image/vnd.microsoft.icon"
    "org.pwmt.zathura application/pdf"
    "mpv video/mp4 video/matroska video/x-matroska video/webm video/vnd.avi video/x-msvideo video/quicktime video/mpeg video/mp2t video/ogg video/x-flv video/x-m4v video/3gpp video/x-ms-wmv video/x-ms-asf"
    "mpv audio/mpeg audio/flac audio/vnd.wave audio/x-wav audio/ogg audio/x-vorbis+ogg audio/x-opus+ogg audio/opus audio/mp4 audio/x-m4a audio/aac audio/x-hx-aac-adts audio/x-ms-wma"
    "nvim text/plain text/x-shellscript text/x-python text/x-script.python text/javascript application/json text/xml application/xml text/x-c text/x-c++ text/x-java text/x-makefile text/x-diff"
)
if has xdg-mime; then
    for entry in "${DEFAULT_APPS[@]}"; do
        read -ra words <<< "$entry"
        xdg-mime default "${words[0]}.desktop" "${words[@]:1}"
    done
    if [[ "$(xdg-mime query default inode/directory)" == thunar.desktop ]]; then
        ok "Files open in Thunar, Viewnior, Zathura, mpv and Neovim"
    else
        fail "Could not set the default apps in ~/.config/mimeapps.list"
    fi
else
    fail "xdg-mime is missing (xdg-utils comes from packages/pacman.txt)"
fi
