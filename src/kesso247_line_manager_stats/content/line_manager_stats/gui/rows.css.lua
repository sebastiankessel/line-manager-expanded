-- Adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/lvm_rows.css.lua, commit
-- fad37645c118ca1289fc86528469d81781d929df.
-- Copyright (c) 2026 maxblan. MIT License: see license_third_party.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The row columns: fixed widths so the figures line up across rows.
-- Most rules select this mod's own recipe (R::LmsRowInfo). A few size the game's own elements in the
-- Line Manager window (#menu.management), so the columns line up and fit (GAME_RULES below). Those
-- apply even with every column switched off: stylesheets run in a state without api.engine
-- (observed in game, build 40444), so nothing here can read the settings.
local ssu = require("::/gui/main/stylesheetutil.lua")

function data()
	local result = {}
	local add = ssu.makeAdder(result)
	local ok, colors = pcall(function()
		return api.gui.genericRep.get(api.gui.genericRep.find("::/gui/main/default_colors.gres")).data
	end)
	local row = "R::LmsRowInfo "
	-- The replacement's own layout: packed to the left at its natural width. Left to the game, it
	-- filled the rest of the row and centred its content, so a wider cargo column or a problem icon
	-- moved every column of that row (observed in game).
	local own = "R::LmsManagerNotificationWidget "
	add(own .. "BoxLayout!lms-row", { gravity = { 0, 0.5 }, innerSpacing = { 0, 0 } })
	add(own .. "BoxLayout!lms-icons", { gravity = { 0, 0.5 } })
	add(row .. "BoxLayout!lms-info", { innerSpacing = { 6, 0 }, margin = { 0, 4, 0, 0 }, gravity = { 0, 0.5 } })
	-- three 16-wide icons and their spacing: a fixed width (on the cell and its layout), so the
	-- columns after it line up
	add(row .. "Component!lms-cargo", { size = { 52, -1 }, gravity = { 0, 0.5 } })
	add(row .. "BoxLayout!lms-cargo-icons", { innerSpacing = { 2, 0 }, gravity = { 0, 0.5 }, size = { 52, -1 } })
	add(row .. "ImageView!lms-cargo-icon", { size = { 16, 16 }, margin = { 0, 0, 0, 0 },
		padding = { 0, 0, 0, 0 }, gravity = { 0, 0.5 } })
	add(row .. "TextView!lms-cargo-more", { minSize = { 16, -1 }, textAlignment = { 0, 0.5 } })
	add(row .. "TextView!lms-count", { size = { 28, -1 }, textAlignment = { 1, 0.5 } })
	add(row .. "TextView!lms-money", { size = { 64, -1 }, textAlignment = { 1, 0.5 } })
	add(row .. "TextView!lms-load", { size = { 36, -1 }, textAlignment = { 1, 0.5 } })
	-- the number starts right after its icon; without the margin of the game's table texts (4 on each side)
	add(row .. "BoxLayout!lms-queued", { innerSpacing = { 3, 0 }, gravity = { 0, 0.5 } })
	add(row .. "TextView!lms-waiting", { size = { 36, -1 }, textAlignment = { 0, 0.5 }, margin = { 4, 4, 4, 0 } })
	-- the health marker, the trend arrow and the icon before the waiting passengers: white shapes, coloured here
	for name, width in pairs({ health = 16, trend = 12, queue = 16 }) do
		add(row .. "Component!lms-" .. name, { size = { width, 16 }, minSize = { width, 16 }, gravity = { 0, 0.5 } })
		add(row .. "BoxLayout!lms-" .. name, { innerSpacing = { 0, 0 }, gravity = { 0, 0.5 }, size = { width, 16 } })
		add(row .. "ImageView!lms-" .. name .. "-icon", { size = { width, 16 }, minSize = { width, 16 }, margin = { 0, 0, 0, 0 },
			padding = { 0, 0, 0, 0 }, gravity = { 0, 0.5 } })
	end
	local RED, ORANGE = { 0.91, 0.42, 0.42, 1 }, { 1, 0.62, 0.2, 1 }
	add(row .. "ImageView!lms-problem", { color = RED })
	add(row .. "ImageView!lms-warning", { color = ORANGE })
	add(row .. "ImageView!lms-up", { color = { 0.49, 0.77, 0.5, 1 } })
	add(row .. "ImageView!lms-down", { color = RED })
	add(row .. "ImageView!lms-grey", { color = { 0.6, 0.63, 0.67, 1 } })
	add(row .. "ImageView!lms-none", { color = { 1, 1, 1, 0 } })
	add(row .. "ImageView!lms-steady", { color = { 0.6, 0.63, 0.67, 1 } })
	add(row .. "ImageView!lms-condition", { size = { 16, 16 }, gravity = { 0, 0.5 } })
	add(row .. "Component!lms-condition", { size = { 16, 16 } })
	-- the age ("55 years") needs its room: the vehicle row cut it to its first letters (observed in game)
	add(row .. "TextView!lms-age", { minSize = { 56, -1 }, textAlignment = { 0, 0.5 } })
	if ok and type(colors) == "table" and colors.NeutralMedium then
		add(row .. "TextView!lms-young", { color = colors.NeutralMedium })
	end
	-- an orange between the normal colour and the game's red ("negative"). Only a colour: it needs no room.
	add(row .. "TextView!lms-aging", { color = ORANGE })
	-- wider figures at medium and large text, where "$-199 K" lost its last letter (observed by
	-- UI Overhaul in game)
	for font, widths in pairs({ medium = { 30, 72, 40, 64, 40 }, large = { 34, 84, 46, 74, 46 } }) do
		add("!font-" .. font .. " " .. row .. "TextView!lms-count", { size = { widths[1], -1 } })
		add("!font-" .. font .. " " .. row .. "TextView!lms-money", { size = { widths[2], -1 } })
		add("!font-" .. font .. " " .. row .. "TextView!lms-load", { size = { widths[3], -1 } })
		add("!font-" .. font .. " " .. row .. "TextView!lms-age", { minSize = { widths[4], -1 } })
		add("!font-" .. font .. " " .. row .. "TextView!lms-waiting", { size = { widths[5], -1 } })
	end
	-- The game's own elements, in the Line Manager window only.
	local lm = "#menu.management "
	-- The game's window content is 500 wide and a line row 490 (line_vehicle_mgmt.css.lua, build
	-- 40444), which the first four columns fill. The other three need 100 more, and at 600 a name still had
	-- only 155: "DL-T-001 | Jujuy | Veget" (observed in game, medium text). 180 more shows about 50 letters,
	-- and 22 are for the icon of the waiting column.
	-- The room at the right end of a row is the game's: its four hover buttons (rename, colour, locate,
	-- delete; 88 together) are invisible until the mouse is on the row, but keep their place. The waiting
	-- column before them is blank for a line without passengers. These are least widths:
	-- SJ Line Manager UI lets the window grow up to 1016 for long names and its own buttons, and a fixed
	-- width here cut both off (observed in game; its rules are the same with 500 and 490). The list of
	-- lines itself never widens the window. The height is the game's own: maxSize sets both.
	local WIDER = 302
	add(lm .. "R::ManagerWindowContent", { minSize = { 500 + WIDER, -1 }, maxSize = { 1016, 894 } })
	add(lm .. "R::LineAndDepotListEntry Button!row", { size = { -1, -1 }, minSize = { 490 + WIDER, -1 },
		gravity = { -1, 0.5 } })
	-- SJ grows the window by the longest name plus a fixed room for what stands beside it (this node of
	-- its own: 410 to 448 wide by text size). This mod's four columns beside SJ's need 164 more at large
	-- text. Without SJ there is no such node.
	add(lm .. "!alv-wide-pad", { size = { 448 + 164, 1 } })
	-- The name takes its natural width, so our columns started wherever the name ended, and long names
	-- pushed them under the row's hover buttons (observed in game). A least name width puts the columns at
	-- the same place in every row; a longer name is cut short, as the game already does when a row is full.
	add(lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 130, -1 } })
	add("!font-medium " .. lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 116, -1 } })
	add("!font-large " .. lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 96, -1 } })
	-- Vehicle rows: the list's table gives every column its natural width, so a long train's picture
	-- pushed the figures past the edge (observed in game). As UI Overhaul does: caps on the check
	-- box, line and name columns, and a fixed strip for the picture, in which a long train scrolls.
	local vm = lm .. "R::VehicleManager "
	add(vm .. "R::ToggleSelectVehicle", { maxSize = { 32, -1 } })
	add(vm .. "R::VehicleLineSmall", { maxSize = { 32, -1 } })
	-- As wide as its content, up to 206 (the width ScramJet's SJ Line Manager UI uses, read from its
	-- alv_row.css.lua). The cell also holds the row's hover buttons (locate pin, statistics); a cap at
	-- 100 let them spill over the length column (observed in game).
	add(vm .. "R::VehicleName", { size = { -1, -1 }, maxSize = { 206, -1 } })
	add(vm .. "R::VehicleIcon R::VehicleWidget ScrollArea!vehicle-list", { size = { 80, -1 } })
	return result
end
