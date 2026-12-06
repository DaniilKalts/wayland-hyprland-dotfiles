-- Hide every window on the active workspace in a special workspace of its own,
-- and bring them back, fading them out and in. Used by Super+V and the 3-finger swipes.
local M = {}

-- rules.lua gives windows with this tag opacity 0: tagging fades a window out and
-- untagging fades it back to its own opacity. The fade is the "fadeSwitch"
-- animation (it inherits "fade" in animations.lua, about 300 ms).
local FADE_TAG = "fading"
local FADE_MS = 300

-- The window that had focus when a workspace was hidden, by workspace id.
local focused_before_hide = {}
-- Workspaces whose windows are still fading out: id -> { timer, windows }.
local pending_hide = {}

local function hidden_name(id)
    return "hidden_" .. id
end

local function alive(window)
    return hl.get_window("address:" .. window.address) ~= nil
end

local function tag_all(windows, sign)
    for _, window in ipairs(windows) do
        if alive(window) then
            hl.dispatch(hl.dsp.window.tag({ window = "address:" .. window.address, tag = sign .. FADE_TAG }))
        end
    end
end

local function move_all(windows, target)
    for _, window in ipairs(windows) do
        if alive(window) then
            hl.dispatch(hl.dsp.window.move({
                workspace = target,
                silent = true,
                window = "address:" .. window.address,
            }))
        end
    end
end

-- Moving the focused window into a special workspace makes Hyprland open that
-- workspace on the monitor; close it again.
local function close_special(name)
    for _, monitor in ipairs(hl.get_monitors()) do
        local special = monitor.active_special_workspace
        if special ~= nil and special.name == "special:" .. name then
            hl.dispatch(hl.dsp.workspace.toggle_special(name))
        end
    end
end

local function active_workspace()
    local workspace = hl.get_active_workspace()
    if workspace == nil or workspace.special then
        return nil
    end
    return workspace
end

-- Stop a hide that is still fading out and fade the windows back in.
local function cancel_hide(id)
    local pending = pending_hide[id]
    pending_hide[id] = nil
    pending.timer:set_enabled(false)
    tag_all(pending.windows, "-")
end

function M.hide()
    local workspace = active_workspace()
    if workspace == nil or pending_hide[workspace.id] ~= nil then
        return
    end
    local windows = hl.get_workspace_windows(workspace.id)
    if #windows == 0 then
        return
    end

    local id = workspace.id
    local focused = hl.get_active_window()
    if focused ~= nil and focused.workspace ~= nil and focused.workspace.id == id then
        focused_before_hide[id] = focused.address
    end

    -- Fade out where they are, then move them away. They stay tagged while hidden,
    -- so they come back invisible and can fade in.
    tag_all(windows, "+")
    local timer = hl.timer(function()
        pending_hide[id] = nil
        move_all(windows, "special:" .. hidden_name(id))
        close_special(hidden_name(id))
    end, { timeout = FADE_MS, type = "oneshot" })
    pending_hide[id] = { timer = timer, windows = windows }
end

function M.show()
    local workspace = active_workspace()
    if workspace == nil then
        return
    end
    local id = workspace.id
    if pending_hide[id] ~= nil then
        cancel_hide(id)
        return
    end

    local name = hidden_name(id)
    -- Special workspaces have no id in the Lua API, so look them up by name.
    move_all(hl.get_workspace_windows("special:" .. name), id)
    close_special(name)
    -- Untag everything here, which also recovers windows left invisible by a
    -- config reload in the middle of a fade.
    tag_all(hl.get_workspace_windows(id), "-")

    local address = focused_before_hide[id]
    focused_before_hide[id] = nil
    if address ~= nil and hl.get_window("address:" .. address) ~= nil then
        hl.dispatch(hl.dsp.focus({ window = "address:" .. address }))
    end
end

-- Show the hidden windows if there are any, otherwise hide the visible ones.
-- Pressing it again while they are still fading out brings them back.
function M.toggle()
    local workspace = active_workspace()
    if workspace == nil then
        return
    end
    local id = workspace.id
    if pending_hide[id] ~= nil then
        cancel_hide(id)
    elseif #hl.get_workspace_windows("special:" .. hidden_name(id)) > 0 then
        M.show()
    else
        M.hide()
    end
end

return M
