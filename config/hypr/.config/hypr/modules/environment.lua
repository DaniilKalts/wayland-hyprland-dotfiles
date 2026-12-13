local variables = {
    XCURSOR_SIZE = "24",
    XCURSOR_THEME = "Dracula-cursors",
    GTK_THEME = "Dracula",
    QT_QPA_PLATFORMTHEME = "qt6ct",
    QT_QPA_PLATFORM = "wayland;xcb",
    GDK_BACKEND = "wayland,x11",
    SDL_VIDEODRIVER = "wayland",
    CLUTTER_BACKEND = "wayland",
    XDG_CURRENT_DESKTOP = "Hyprland",
    XDG_SESSION_TYPE = "wayland",
    XDG_SESSION_DESKTOP = "Hyprland",
    ELECTRON_OZONE_PLATFORM_HINT = "auto",
    -- LibreOffice ships Qt and GTK 4 backends too: GTK 3 is the one that runs
    -- natively on Wayland and follows the Dracula GTK theme.
    SAL_USE_VCLPLUGIN = "gtk3",
    -- No screen reader here: GTK 3 and 4 apps skip connecting to the accessibility bus,
    -- so they start faster (wofi menus included).
    NO_AT_BRIDGE = "1",
    GTK_A11Y = "none",
}

for name, value in pairs(variables) do
    hl.env(name, value)
end
