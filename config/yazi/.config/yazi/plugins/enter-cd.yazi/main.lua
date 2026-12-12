local hovered_dir = ya.sync(function()
	local h = cx.active.current.hovered
	return h ~= nil and h.cha.is_dir
end)

return {
	entry = function()
		if hovered_dir() then
			ya.emit("enter", {})
			ya.emit("quit", {})
		else
			ya.emit("open", {})
		end
	end,
}
