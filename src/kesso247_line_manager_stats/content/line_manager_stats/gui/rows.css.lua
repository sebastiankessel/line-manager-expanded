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

--- Whether SJ Line Manager UI is in the game. A stylesheet can't read the mod list, but a mod's
-- resources are only there when it is active.
local function sj_line_view_active()
	local ok, id = pcall(function() return api.gui.genericRep.find("scramjet_line_view::/gui/alv_facts_replace.res") end)
	return ok and type(id) == "number" and id >= 0
end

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
	add(row .. "TextView!lms-waiting", { size = { 36, -1 }, textAlignment = { 1, 0.5 } })
	-- the health marker and the trend arrow: white shapes, coloured here
	for name, width in pairs({ health = 16, trend = 12 }) do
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
	local beside_sj = sj_line_view_active()
	pcall(function()
		debugPrint("[kesso247_line_manager_stats] Line Manager sizes: " .. (beside_sj and "SJ Line Manager UI's" or "own"))
	end)
	if beside_sj then
		-- SJ Line Manager UI sizes the window and the rows itself: as wide as the longest name needs, plus
		-- a fixed room for its own columns (alv-wide-pad: 410 to 448 by text size). Fixed widths here
		-- squeezed the names away (observed in game). That room only grows by this mod's four other
		-- columns, 142 wide at large text.
		add(lm .. "!alv-wide-pad", { size = { 448 + 142, 1 } })
	else
		-- The game's window content is 500 wide and a line row 490 (line_vehicle_mgmt.css.lua, build
		-- 40444), which the first four columns fill. The other three need 100 more. The height is the
		-- game's own: maxSize sets both.
		local WIDER = 100
		add(lm .. "R::ManagerWindowContent", { minSize = { 500 + WIDER, -1 }, maxSize = { 500 + WIDER, 894 } })
		add(lm .. "R::LineAndDepotListEntry Button!row", { size = { 490 + WIDER, -1 } })
		-- The name takes its natural width, so our columns started wherever the name ended, and long names pushed them under the row's hover
		-- buttons (observed in game). A fixed name width puts the columns at the same place in every row;
		-- a longer name is cut short, as the game already does when a row is full.
		add(lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 130, -1 } })
		add("!font-medium " .. lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 116, -1 } })
		add("!font-large " .. lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 96, -1 } })
	end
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
