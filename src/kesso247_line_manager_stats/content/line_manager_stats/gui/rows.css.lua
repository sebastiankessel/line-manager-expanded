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
-- (observed in game, build 40444), so nothing here can read the settings. The window's width follows the
-- columns shown through a style class that window.lua sets while the game runs.
local ssu = require("::/gui/main/stylesheetutil.lua")
local widths = require("kesso247_line_manager_stats::/line_manager_stats/gui/column_widths.lua")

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
	add(own .. "BoxLayout!lms-problems", { gravity = { 0, 0.5 }, innerSpacing = { 0, 0 } })
	add(own .. "ImageView!lms-problem-room", { size = { widths.PROBLEM, 1 }, minSize = { widths.PROBLEM, 1 }, margin = { 0, 0, 0, 0 },
		padding = { 0, 0, 0, 0 }, color = { 1, 1, 1, 0 } })
	add(row .. "BoxLayout!lms-info", { innerSpacing = { widths.SPACING, 0 }, margin = { 0, widths.END, 0, 0 }, gravity = { 0, 0.5 } })
	-- three 16-wide icons and their spacing: a fixed width (on the cell and its layout), so the
	-- columns after it line up
	add(row .. "Component!lms-cargo", { size = { widths.CARGO, -1 }, gravity = { 0, 0.5 } })
	add(row .. "BoxLayout!lms-cargo-icons", { innerSpacing = { widths.CARGO_GAP, 0 }, gravity = { 0, 0.5 }, size = { widths.CARGO, -1 } })
	add(row .. "ImageView!lms-cargo-icon", { size = { widths.ICON, widths.ICON }, margin = { 0, 0, 0, 0 },
		padding = { 0, 0, 0, 0 }, gravity = { 0, 0.5 } })
	add(row .. "TextView!lms-cargo-more", { minSize = { 16, -1 }, textAlignment = { 0, 0.5 } })
	add(row .. "TextView!lms-count", { size = { widths.COUNT.small, -1 }, textAlignment = { 1, 0.5 } })
	add(row .. "TextView!lms-money", { size = { widths.MONEY.small, -1 }, textAlignment = { 1, 0.5 } })
	add(row .. "TextView!lms-load", { size = { widths.LOAD.small, -1 }, textAlignment = { 1, 0.5 } })
	-- the number starts right after its icon; without the margin of the game's table texts (4 on each side)
	add(row .. "BoxLayout!lms-queued", { innerSpacing = { widths.WAITING_GAP, 0 }, gravity = { 0, 0.5 } })
	add(row .. "TextView!lms-waiting", { size = { widths.WAITING.small, -1 }, textAlignment = { 0, 0.5 },
		margin = { 4, widths.TEXT_MARGIN, 4, 0 } })
	-- the health marker, the trend arrow and the icon before the waiting passengers: white shapes, coloured here
	for name, width in pairs({ health = widths.ICON, trend = widths.TREND, queue = widths.ICON }) do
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
	add(row .. "TextView!lms-age", { minSize = { widths.AGE_FULL.small, -1 }, textAlignment = { 0, 0.5 } })
	add(row .. "TextView!lms-age-short", { minSize = { widths.AGE.small, -1 }, textAlignment = { 0, 0.5 } })
	if ok and type(colors) == "table" and colors.NeutralMedium then
		add(row .. "TextView!lms-young", { color = colors.NeutralMedium })
	end
	-- an orange between the normal colour and the game's red ("negative"). Only a colour: it needs no room.
	add(row .. "TextView!lms-aging", { color = ORANGE })
	for _i, font in ipairs({ "medium", "large" }) do
		local text = "!font-" .. font .. " " .. row .. "TextView!lms-"
		add(text .. "count", { size = { widths.COUNT[font], -1 } })
		add(text .. "money", { size = { widths.MONEY[font], -1 } })
		add(text .. "load", { size = { widths.LOAD[font], -1 } })
		add(text .. "waiting", { size = { widths.WAITING[font], -1 } })
		add(text .. "age", { minSize = { widths.AGE_FULL[font], -1 } })
		add(text .. "age-short", { minSize = { widths.AGE[font], -1 } })
	end
	-- The game's own elements, in the Line Manager window only.
	local lm = "#menu.management "
	-- The room at the right end of a row is the game's: its four hover buttons (rename, colour, locate,
	-- delete; 88 together) are invisible until the mouse is on the row, but keep their place. The waiting
	-- column before them is blank for a line without passengers. These are least widths:
	-- SJ Line Manager UI lets the window grow up to 1016 for long names and its own buttons, and a fixed
	-- width here cut both off (observed in game; its rules are the same with 500 and 490). The list of
	-- lines itself never widens the window. The height is the game's own: maxSize sets both.
	-- First the room for every column (column_widths.lua) ...
	add(lm .. "R::ManagerWindowContent", { minSize = { widths.WINDOW + widths.WIDER, -1 }, maxSize = widths.MAX })
	add(lm .. "R::LineAndDepotListEntry Button!row", { size = { -1, -1 }, minSize = { widths.ROW + widths.WIDER, -1 },
		gravity = { -1, 0.5 } })
	-- SJ's node for the room beside the longest name; without SJ there is no such node
	add(lm .. "!alv-wide-pad", { size = { widths.SJ_FULL, 1 } })
	-- ... then less of it while some are hidden: window.lua puts the class on the recipe around the content.
	-- Each selector has more parts than the one it narrows, and than SJ's, so it wins in any loading order.
	for step = 0, widths.STEPS - 1 do
		local room = lm .. "R::LmsManagerWindow!" .. widths.class(step) .. " "
		local wider = widths.wider(step)
		add(room .. "R::ManagerWindowContent", { minSize = { widths.WINDOW + wider, -1 } })
		add(room .. "R::LineAndDepotListEntry Button!row", { minSize = { widths.ROW + wider, -1 } })
		for _i, size in ipairs(widths.SIZES) do
			local font = size == "small" and "" or "!font-" .. size .. " "
			add(font .. room .. "!alv-wide-pad", { size = { widths.sj_pad(step, size), 1 } })
		end
	end
	-- The name takes its natural width, so our columns started wherever the name ended, and long names
	-- pushed them under the row's hover buttons (observed in game). A least name width puts the columns at
	-- the same place in every row; a longer name is cut short, as the game already does when a row is full.
	add(lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 130, -1 } })
	add("!font-medium " .. lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 116, -1 } })
	add("!font-large " .. lm .. "R::LineAndDepotListEntry Button!name", { minSize = { 96, -1 } })
	-- Vehicle rows: the list's table gives every column its natural width, so a long train's picture
	-- pushed the figures past the edge (observed in game). As UI Overhaul does: caps on the check
	-- box, line and name columns, and a fixed strip for the picture, in which a long train scrolls. It is
	-- wider when the window is (window.lua sets the class): at 80 it cut trains with a long engine and the count
	-- of their wagons although there was room (a player's report, 2026-12-29).
	local vm = lm .. "R::VehicleManager "
	add(vm .. "R::ToggleSelectVehicle", { maxSize = { 32, -1 } })
	add(vm .. "R::VehicleLineSmall", { maxSize = { 32, -1 } })
	-- As wide as its content, up to 206 (the width ScramJet's SJ Line Manager UI uses, read from its
	-- alv_row.css.lua). The cell also holds the row's hover buttons (locate pin, statistics); a cap at
	-- 100 let them spill over the length column (observed in game).
	add(vm .. "R::VehicleName", { size = { -1, -1 }, maxSize = { 206, -1 } })
	local function cell(prefix, width)
		-- maxSize too: SJ Line Manager UI caps the cell at the game's 240
		add(prefix .. "R::VehicleManager R::VehicleIcon", { size = { width, -1 }, maxSize = { width, -1 } })
	end
	local function picture(prefix, width)
		local icon = prefix .. "R::VehicleManager R::VehicleIcon "
		-- The button has the fixed room; the picture in it is as wide as the train, at the left. A fixed width on the
		-- picture itself stretched the last wagon, and its count stood far from the train (observed in game).
		local button = width and width + widths.PICTURE_FRAME
		add(icon .. "Button!icon", { size = { button or -1, -1 }, maxSize = { button or widths.PICTURE_GAME, -1 } })
		add(icon .. "Button!icon R::VehicleWidget", { gravity = { 0, 0.5 } }) -- the game centres what is in a button
		add(icon .. "R::VehicleWidget ScrollArea!vehicle-list", { size = { -1, -1 }, maxSize = { width or -1, -1 }, gravity = { 0, -1 } })
	end
	local function under(class) return lm .. "R::LmsManagerWindow!" .. class .. " " end
	-- without a class: as with every line column and every vehicle column
	cell(lm, widths.picture_cell(widths.STEPS))
	picture(lm, widths.PICTURE_MOST)
	for width = widths.PICTURE_CELL, widths.picture_cell(widths.STEPS), widths.PICTURE_UNIT do
		cell(under(widths.cell_class(width)), width)
	end
	for width = widths.PICTURE_LEAST, widths.PICTURE_MOST, widths.PICTURE_UNIT do
		picture(under(widths.picture_class(width)), width)
	end
	picture(under(widths.picture_class(widths.PICTURE_OTHER)), widths.PICTURE_OTHER)
	-- no figures of ours: the game's own picture, as wide as the train up to the button's width
	picture(under(widths.picture_class()))
	-- Beside SJ Line Manager UI (widths.FIT): these widths are only the most. The cell fills its column, and the game's
	-- own gap after the picture takes what a shorter picture leaves. Two classes, to win over the rules above.
	local function fit(class) return under(widths.FIT .. "!" .. class) .. "R::VehicleManager R::VehicleIcon" end
	for width = widths.PICTURE_CELL, widths.picture_cell(widths.STEPS), widths.PICTURE_UNIT do
		add(fit(widths.cell_class(width)), { size = { -1, -1 }, gravity = { -1, -1 } })
	end
	add(fit(widths.picture_class(widths.PICTURE_SJ)) .. " Button!icon", { size = { -1, -1 } })
	-- the ages end at the same place, so they must be as wide as each other too
	for _i, size in ipairs(widths.SIZES) do
		add((size == "small" and "" or "!font-" .. size .. " ") .. under(widths.FIT) .. row .. "TextView!lms-age-short",
			{ minSize = { widths.AGE_FULL[size], -1 } })
	end
	return result
end
