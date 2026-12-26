local theme = require("modules.theme")

hl.config({
    general = {
        gaps_in = 7,
        gaps_out = 14,
        border_size = 3,
        col = {
            active_border = theme.border.active,
            inactive_border = theme.border.inactive,
        },
        layout = "dwindle",
        resize_on_border = true,
    },
    decoration = {
        rounding = 10,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled = false,
        },
        blur = {
            enabled = false,
        },
    },
    animations = {
        enabled = true,
    },
    input = {
        kb_layout = "us,ru",
        kb_options = "grp:win_space_toggle,grp:alt_shift_toggle,grp:lctrl_lwin_toggle",
        follow_mouse = 1,
        sensitivity = 0,
        touchpad = {
            natural_scroll = true,
            disable_while_typing = true,
            tap_to_click = true,
        },
    },
    dwindle = {
        preserve_split = true,
        force_split = 2,
    },
    master = {
        new_status = "master",
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        vrr = 0,
    },
    render = {
        -- Stop fullscreen Electron apps from flipping the monitors into HDR.
        cm_auto_hdr = 0,
    },
    debug = {
        vfr = true,
    },
})
