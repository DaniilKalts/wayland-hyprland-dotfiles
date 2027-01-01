local theme = require("modules.theme")
local visibility = require("modules.visibility")

local mod = "SUPER"
local bin = "~/.local/bin/"
local terminal = "kitty --single-instance --directory ~"

local locked = { locked = true }
local repeating = { locked = true, repeating = true }

local function exec(keys, command, options)
    hl.bind(keys, hl.dsp.exec_cmd(command), options)
end

local function onActiveWindow(action)
    return function()
        local window = hl.get_active_window()
        if window ~= nil then
            action(window)
        end
    end
end

local function leaveFullscreen(window)
    if window.fullscreen ~= 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ action = "unset" }))
    end
end

-- Windows

hl.bind(mod .. " + W", hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + W", hl.dsp.window.kill())
hl.bind(mod .. " + SHIFT + T", hl.dsp.window.pseudo())
hl.bind(mod .. " + R", hl.dsp.layout("togglesplit"))
hl.bind(mod .. " + grave", hl.dsp.focus({ last = true }))
hl.bind(mod .. " + Tab", hl.dsp.window.cycle_next({ next = true }))
hl.bind(mod .. " + SHIFT + Tab", hl.dsp.window.cycle_next({ prev = true }))
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mod .. " + V", visibility.toggle)

hl.bind(mod .. " + N", onActiveWindow(function(window)
    leaveFullscreen(window)
    if window.floating then
        hl.dispatch(hl.dsp.window.float({ action = "unset" }))
    end
end))

hl.bind(mod .. " + S", onActiveWindow(function(window)
    leaveFullscreen(window)
    if not window.floating then
        hl.dispatch(hl.dsp.window.float({ action = "set" }))
        hl.dispatch(hl.dsp.window.resize({ x = 1200, y = 800 }))
        hl.dispatch(hl.dsp.window.center())
    end
end))

hl.bind(mod .. " + F", onActiveWindow(function(window)
    local action = window.fullscreen == 0 and "set" or "unset"
    hl.dispatch(hl.dsp.window.fullscreen({ action = action }))
end))

local borderHighlighted = true
hl.bind(mod .. " + CTRL + H", function()
    borderHighlighted = not borderHighlighted
    local color = borderHighlighted and theme.border.active or theme.border.inactive
    hl.config({ general = { col = { active_border = color } } })
end)

-- Focus, move and resize: SUPER + h/j/k/l focuses, + SHIFT moves the window,
-- + ALT resizes it; SUPER + arrows nudge it.

local directions = {
    { key = "H", arrow = "Left", name = "left", x = -1, y = 0 },
    { key = "J", arrow = "Down", name = "down", x = 0, y = 1 },
    { key = "K", arrow = "Up", name = "up", x = 0, y = -1 },
    { key = "L", arrow = "Right", name = "right", x = 1, y = 0 },
}

for _, d in ipairs(directions) do
    hl.bind(mod .. " + " .. d.key, hl.dsp.focus({ direction = d.name }))
    hl.bind(mod .. " + SHIFT + " .. d.key, hl.dsp.window.move({ direction = d.name }))
    hl.bind(mod .. " + ALT + " .. d.key, hl.dsp.window.resize({ x = 40 * d.x, y = 40 * d.y, relative = true }))
    hl.bind(mod .. " + " .. d.arrow, hl.dsp.window.move({ x = 20 * d.x, y = 20 * d.y, relative = true }))
end

-- Workspaces

for workspace = 1, 9 do
    hl.bind(mod .. " + " .. workspace, hl.dsp.focus({ workspace = workspace }))
    hl.bind(mod .. " + SHIFT + " .. workspace, hl.dsp.window.move({ workspace = workspace }))
    hl.bind(mod .. " + CTRL + " .. workspace, hl.dsp.window.move({ workspace = workspace, silent = true }))
end

hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Session

-- Lock through hypridle (loginctl), so a second hyprlock is never started.
exec(mod .. " + Escape", "loginctl lock-session")
exec(mod .. " + Q", bin .. "powermenu.sh")
hl.bind(mod .. " + ALT + Q", hl.dsp.exit())

-- Apps and menus

exec(mod .. " + Return", terminal)
exec(mod .. " + O", terminal)
exec(mod .. " + T", "herdr-app")
exec(mod .. " + M", terminal .. " btop")
exec(mod .. " + E", "thunar ~")
exec(mod .. " + D", "wofi --show drun")
exec(mod .. " + A", bin .. "aimenu.sh")
exec(mod .. " + I", bin .. "idemenu.sh")
exec(mod .. " + period", "pkill -x rofi || rofimoji")
exec(mod .. " + C", "pkill -xf clipse || " .. terminal .. " --class clipse clipse")
exec(mod .. " + SHIFT + S", "waypaper")
exec(mod .. " + B", "killall -SIGUSR1 waybar")
exec(mod .. " + SHIFT + B", "killall -SIGUSR2 waybar")

exec("ALT + F", "firefox-developer-edition")
exec("ALT + T", "Telegram")
exec("ALT + O", "obsidian")
exec("ALT + C", terminal .. " claude")
exec("ALT + P", bin .. "color-picker.sh")

-- Web apps, opened in the browser on this workspace

local webApps = {
    G = "https://mail.google.com/mail/u/0/#inbox",
    W = "https://web.whatsapp.com/",
    Y = "https://youtube.com/",
    H = "https://github.com/",
    I = "https://ticktick.com/signin",
    E = "https://chat.openai.com/",
    X = "https://excalidraw.com/",
    L = "https://leetcode.com/",
    Q = "https://monkeytype.com/",
}

for key, url in pairs(webApps) do
    exec("ALT + " .. key, bin .. "open-url.sh " .. url)
end

-- Screenshots and magnifier

exec(mod .. " + P", bin .. "screenshot.sh fullscreen-save")
exec(mod .. " + SHIFT + P", bin .. "screenshot.sh region")
exec(mod .. " + CTRL + P", bin .. "screenshot.sh fullscreen-copy")
exec(mod .. " + CTRL + SHIFT + P", bin .. "screenshot.sh region-copy")

-- Frozen: a live capture loops under Hyprland.
exec(mod .. " + equal", "wayloupe zoom in 2>/dev/null || wayloupe start --frozen --zoom 2")
exec(mod .. " + minus", "wayloupe zoom out")
exec(mod .. " + 0", "wayloupe stop")

-- Audio, media and brightness

exec("ALT + M", bin .. "volume.sh toggle")
exec("ALT + K", bin .. "volume.sh up", repeating)
exec("ALT + J", bin .. "volume.sh down", repeating)
exec("XF86AudioRaiseVolume", bin .. "volume.sh up", repeating)
exec("XF86AudioLowerVolume", bin .. "volume.sh down", repeating)
exec("XF86AudioMute", bin .. "volume.sh toggle", locked)
exec("XF86AudioPlay", "playerctl play-pause", locked)
exec("XF86AudioPrev", "playerctl previous", locked)
exec("XF86AudioNext", "playerctl next", locked)

exec("XF86MonBrightnessUp", "brightnessctl set 5%+", repeating)
exec("XF86MonBrightnessDown", "brightnessctl set 5%-", repeating)
exec(mod .. " + F8", "brightnessctl set 5%+", repeating)
exec(mod .. " + F7", "brightnessctl set 5%-", repeating)
