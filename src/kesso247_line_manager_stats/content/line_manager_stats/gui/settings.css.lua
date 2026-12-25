--- The look of the settings button and window. Only this mod's own classes and window.
local ssu = require("::/gui/main/stylesheetutil.lua")

function data()
	local result = {}
	local add = ssu.makeAdder(result)
	add("Window#kesso247-lms-settings", { anchorPoint = { 0.5, 0.5 }, gravity = { 0.5, 0.5 } })
	-- stacked from the top, at the left: without a gravity the game centres the items
	add("BoxLayout!lms-settings", { gravity = { 0, 0 }, margin = { 10, 16, 12, 12 } })
	add("!lms-settings > *", { gravity = { 0, 0 } })
	local ok, colors = pcall(function()
		return api.gui.genericRep.get(api.gui.genericRep.find("::/gui/main/default_colors.gres")).data
	end)
	if ok and type(colors) == "table" then
		-- filled like the other buttons up there (a plain Button has no fill)
		add("Button!lms-toolbar", { backgroundColor1 = colors.BaseDark })
		add("Button!lms-toolbar:hover", { backgroundColor1 = colors.BaseDarkMedium })
	end
	return result
end
