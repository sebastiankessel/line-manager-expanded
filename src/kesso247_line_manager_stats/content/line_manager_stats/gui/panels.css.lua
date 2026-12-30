--- The look of the panels (panels.lua). Nothing here applies while they are off: every rule needs a class or a recipe
-- that is only there while they are on. Few rules: exact sizes are inline, in panels.lua.
local ssu = require("::/gui/main/stylesheetutil.lua")
local state = require("kesso247_line_manager_stats::/line_manager_stats/gui/panels_state.lua")

function data()
	local result = {}
	local add = ssu.makeAdder(result)
	local on = "#menu.management R::LmsManagerWindow!lms-panels "
	-- The game's window grows with the panels: its limits are for one column.
	add(on .. "R::ManagerWindowContent", { maxSize = { -1, -1 } })
	-- The sections take the height of the boxes they stand in, and the bars are the room between them.
	add(on .. "R::LineManager, " .. on .. "R::VehicleManager, " .. on .. "R::LinePanel",
		{ size = { -1, -1 }, gravity = { -1, -1 }, margin = { 0, 0, 0, 0 } })
	add(on .. "!lms-panels-box > BoxLayout, " .. on .. "!lms-panels-box > BoxLayout > *, "
		.. on .. "!lms-panels-box > BoxLayout > Component > FloatingLayout", { gravity = { -1, -1 } })
	-- The window's column: as wide as its content up to SJ Line Manager UI's widest, or as the player dragged it. Then
	-- SJ's node for the room beside the longest name must not hold it open.
	add(on .. "!lms-panels-main", { maxSize = { 1000, -1 } })
	add(on .. "!lms-panels-main!lms-panels-wide", { maxSize = { -1, -1 } })
	add(on .. "!lms-panels-main!lms-panels-wide !alv-wide-pad", { size = { 1, 1 } })

	local own = "R::LmsPanels "
	add(own .. "BoxLayout!lms-panels-lay", { innerSpacing = { 0, 0 }, gravity = { -1, -1 } })
	add(own .. "!lms-panels-main, " .. own .. "!lms-panels-side", { gravity = { 0, 0 } })
	add(own .. "!lms-panels-columns, " .. own .. "!lms-panels-head, " .. own .. "!lms-panels-row, " .. own .. "!lms-panels-foot",
		{ gravity = { -1, 0 } })
	add(own .. "!lms-panels-folded", { visibility = "folded" })
	add(own .. "!lms-panels-strip", { gravity = { 0, -1 } })
	add(own .. "!lms-panels-room", { gravity = { -1, 0 } })
	-- the handles, brighter under the mouse
	add("R::LmsPanelsHandle!lms-panels-bar", { size = { -1, state.BAR }, gravity = { -1, 0 } })
	add("R::LmsPanelsHandle!lms-panels-split", { size = { state.SPLIT, -1 }, gravity = { 0, -1 } })
	add("R::LmsPanelsHandle!lms-panels-grip", { size = { 24, state.FOOT }, gravity = { 1, 0 } })
	add("R::LmsPanelsHandle:hover", { backgroundColor = { 1, 1, 1, 0.12 } })
	add("R::LmsPanelsHandle !lms-panels-line-bar", { size = { 48, 3 }, gravity = { 0.5, 0.5 }, backgroundColor = { 0.616, 0.765, 0.918, 0.6 } })
	add("R::LmsPanelsHandle !lms-panels-line-split", { size = { 3, 48 }, gravity = { 0.5, 0.5 }, backgroundColor = { 0.616, 0.765, 0.918, 0.6 } })
	add("R::LmsPanelsHandle !lms-panels-icon", { size = { 16, 16 }, gravity = { 1, 1 } })
	-- the buttons
	add(own .. "Button!lms-panels-button", { size = { 28, state.BAR }, padding = { 0, 0, 0, 0 }, gravity = { 0, 0.5 },
		backgroundColor1 = { 0.227, 0.388, 0.565, 1 } })
	add(own .. "Button!lms-panels-tab", { size = { state.TAB, 72 }, padding = { 0, 0, 0, 0 }, gravity = { 0, 0.5 },
		backgroundColor1 = { 0.227, 0.388, 0.565, 1 } })
	add(own .. "Button!lms-panels-button:hover, " .. own .. "Button!lms-panels-tab:hover", { backgroundColor1 = { 0.267, 0.455, 0.659, 1 } })
	add(own .. "Button ImageView!lms-panels-icon", { size = { 12, 12 }, gravity = { 0.5, 0.5 } })
	return result
end
