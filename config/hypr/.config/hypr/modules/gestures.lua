local visibility = require("modules.visibility")

local function focusMonitor(monitor)
    return function()
        hl.dispatch(hl.dsp.focus({ monitor = monitor }))
    end
end

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "down", action = visibility.hide })
hl.gesture({ fingers = 3, direction = "up", action = visibility.show })
hl.gesture({ fingers = 4, direction = "left", action = focusMonitor("l") })
hl.gesture({ fingers = 4, direction = "right", action = focusMonitor("r") })
