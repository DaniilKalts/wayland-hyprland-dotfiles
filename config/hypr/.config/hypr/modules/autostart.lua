-- GTK theme, icons and cursor are stored in dconf by install.sh (theme step), not set here.
local commands = {
    "~/.local/bin/waybar-restart.sh",
    "dunst",
    "~/.local/bin/screenshot-watcher.sh",
    "hypridle",
    "~/.local/bin/wallpaper.sh",
    "/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1",
    "wl-clip-persist --clipboard regular",
    "clipse -listen",
}

hl.on("hyprland.start", function()
    for _, command in ipairs(commands) do
        hl.exec_cmd(command)
    end
end)
