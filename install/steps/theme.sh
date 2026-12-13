#!/usr/bin/env bash
# Dracula everywhere: GTK, icons, cursor, and the apps that keep their theme outside ~/.config.
# shellcheck source=../lib.sh
source "${BASH_SOURCE[0]%/*}/../lib.sh"

# ── Icons ─────────────────────────────────────────────────────────────────────
ICONS="$HOME/.icons"
if [[ -d "$ICONS/Dracula" ]]; then
    ok "Dracula icons are installed"
else
    info "Downloading the Dracula icon theme"
    curl -fsSL -o "$RUN_DIR/dracula-icons.zip" https://github.com/dracula/gtk/files/5214870/Dracula.zip
    mkdir -p "$ICONS"
    unzip -q "$RUN_DIR/dracula-icons.zip" -d "$ICONS"
    gtk-update-icon-cache -f -t "$ICONS/Dracula" > /dev/null 2>&1 || true
    ok "Installed the Dracula icons"
fi

# ── GTK ───────────────────────────────────────────────────────────────────────
# Stored once in dconf, so Hyprland doesn't set them on every login. Without a
# desktop session (a fresh install, on the console) a temporary D-Bus session
# does the writing.
GTK_SETTINGS=(
    "gtk-theme Dracula"
    "icon-theme Dracula"
    "cursor-theme Dracula-cursors"
    "cursor-size 24"
    "color-scheme prefer-dark"
)
session=()
[[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || session=(dbus-run-session --)
if ! grep -qx org.gnome.desktop.interface <<< "$(gsettings list-schemas 2> /dev/null)"; then
    fail "GTK settings can't be stored: gsettings-desktop-schemas is missing (it comes from packages/pacman.txt)"
else
    applied=1
    for setting in "${GTK_SETTINGS[@]}"; do
        read -r key value <<< "$setting"
        if ! GIO_USE_VFS=local "${session[@]}" gsettings set org.gnome.desktop.interface "$key" "$value" 2> /dev/null; then
            fail "Could not set the GTK $key to $value"
            applied=0
        fi
    done
    if (( applied )); then ok "GTK uses Dracula"; fi
fi

# ── VS Code ───────────────────────────────────────────────────────────────────
if has code; then
    if ! grep -qix dracula-theme.theme-dracula <<< "$(code --list-extensions 2> /dev/null)"; then
        code --install-extension dracula-theme.theme-dracula > /dev/null 2>&1 || fail "Could not install Dracula for VS Code"
    fi
    settings="$HOME/.config/Code/User/settings.json"
    mkdir -p "${settings%/*}"
    if [[ ! -s "$settings" ]]; then
        printf '{\n  "workbench.colorTheme": "Dracula Theme"\n}\n' > "$settings"
    elif ! grep -q '"workbench.colorTheme"' "$settings"; then
        # settings.json may hold comments, which jq can't read: then it's left to you.
        if jq '. + {"workbench.colorTheme": "Dracula Theme"}' "$settings" > "$RUN_DIR/vscode.json" 2> /dev/null; then
            cat "$RUN_DIR/vscode.json" > "$settings"
        else
            note "Pick Dracula in VS Code: Ctrl+K Ctrl+T"
        fi
    fi
    ok "VS Code uses Dracula"
fi

# ── Telegram ──────────────────────────────────────────────────────────────────
TELEGRAM_THEME="$HOME/.local/share/dracula-telegram"
[[ -d "$TELEGRAM_THEME" ]] || note "Telegram: Settings > Chat Settings > ... > Import theme > $(tilde "$TELEGRAM_THEME")/colors.tdesktop-theme"
git_sync https://github.com/dracula/telegram.git "$TELEGRAM_THEME" "Dracula for Telegram"

# ── LibreOffice ───────────────────────────────────────────────────────────────
# Its profile exists only after the first start.
if [[ -d "$HOME/.config/libreoffice" ]]; then
    LIBREOFFICE_THEME="$HOME/.local/share/dracula-libreoffice"
    git_sync https://github.com/dracula/libreoffice.git "$LIBREOFFICE_THEME" "Dracula for LibreOffice"
    for profile in "$HOME"/.config/libreoffice/*/user/config; do
        cp -u "$LIBREOFFICE_THEME/dracula.soc" "$profile/"
    done
else
    info "LibreOffice gets its Dracula palette after its first start: run './install.sh theme' then"
fi
