local LAPTOP = "eDP-1"
local SETTLE_MS = 200

local layouts = {
    [1] = { laptop = { 6, 7 }, externals = { { 1, 5 } } },
    [2] = { laptop = { 9, 9 }, externals = { { 1, 4 }, { 5, 8 } } },
}

local rules = {}
local reserved = {}
local connected = ""

local function reserve(monitor, range)
    reserved[monitor] = range
    for id = range[1], range[2] do
        rules[#rules + 1] = hl.workspace_rule({
            workspace = tostring(id),
            monitor = monitor,
            default = id == range[1],
        })
    end
end

local function apply()
    local externals, laptop = {}, false
    for _, monitor in ipairs(hl.get_monitors()) do
        if monitor.name == LAPTOP then
            laptop = true
        else
            externals[#externals + 1] = { name = monitor.name, x = monitor.x }
        end
    end
    table.sort(externals, function(a, b) return a.x < b.x end)

    local key = tostring(laptop)
    for _, monitor in ipairs(externals) do
        key = key .. " " .. monitor.name
    end
    if key == connected then
        return false
    end
    connected = key

    for _, rule in ipairs(rules) do
        rule:set_enabled(false)
    end
    rules, reserved = {}, {}

    local layout = layouts[math.min(#externals, #layouts)]
    if layout == nil then
        return true
    end
    for i, range in ipairs(layout.externals) do
        reserve(externals[i].name, range)
    end
    if laptop then
        reserve(LAPTOP, layout.laptop)
    end
    return true
end

local function move_to_reserved()
    for _, workspace in ipairs(hl.get_workspaces()) do
        for name, range in pairs(reserved) do
            local id = workspace.id
            if not workspace.special and id and id >= range[1] and id <= range[2]
                and workspace.monitor ~= nil and workspace.monitor.name ~= name then
                hl.dispatch(hl.dsp.workspace.move({ workspace = id, monitor = name }))
            end
        end
    end
end

local function settle()
    move_to_reserved()
    for _, monitor in ipairs(hl.get_monitors()) do
        local range = reserved[monitor.name]
        local first = range and range[1] or (monitor.name == LAPTOP and 1)
        local active = monitor.active_workspace
        if first and active ~= nil and active.id ~= first and #hl.get_workspace_windows(active.id) == 0 then
            monitor:set_workspace(first)
        end
    end
end

hl.on("monitor.layout_changed", function()
    if apply() then
        hl.timer(settle, { timeout = SETTLE_MS, type = "oneshot" })
    end
end)

apply()
