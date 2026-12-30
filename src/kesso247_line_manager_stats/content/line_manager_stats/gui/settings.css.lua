--- The look of the settings button and window. Only this mod's own classes and window.
local ssu = require("::/gui/main/stylesheetutil.lua")

function data()
	local result = {}
	local add = ssu.makeAdder(result)
	add("Window#kesso247-lms-settings", { anchorPoint = { 0.5, 0.5 }, gravity = { 0.5, 0.5 } })
	add("BoxLayout!lms-set-groups, BoxLayout!lms-set-groups > *", { gravity = { 0, 0 } })
	add("BoxLayout!lms-set-col, BoxLayout!lms-set-row", { gravity = { 0, 0 } })
	add("!lms-set-col > *", { gravity = { 0, 0 } }) -- stacked: from the top, at the left
	add("!lms-set-row > *", { gravity = { 0, 0.5 } }) -- side by side: middles in line
	-- the value not chosen is quiet, so the chosen one stands out (as in Platform Picker)
	add("Button!lms-set", { backgroundColor1 = { 0.114, 0.129, 0.153, 1 }, borderColor = { 0.263, 0.306, 0.349, 1 } })
	add("Button!lms-set:hover", { backgroundColor1 = { 0.322, 0.376, 0.431, 1 }, borderColor = { 0.616, 0.765, 0.918, 1 } })
	add("Button!lms-set-on", { backgroundColor1 = { 0.227, 0.388, 0.565, 1 }, borderColor = { 0.498, 0.698, 0.902, 1 } })
	add("Button!lms-set-on:hover", { backgroundColor1 = { 0.267, 0.455, 0.659, 1 }, borderColor = { 1, 1, 1, 1 } })
	add("Button!lms-set:disabled, Button!lms-set-on:disabled", { backgroundColor1 = { 0.169, 0.192, 0.216, 1 }, borderColor = { 0.239, 0.271, 0.302, 1 } })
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
