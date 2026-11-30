-- Adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/lvm_rows.css.lua, commit
-- fad37645c118ca1289fc86528469d81781d929df.
-- Copyright (c) 2026 maxblan. MIT License: see LICENSE_THIRD_PARTY.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The row columns: fixed widths so the figures line up across rows. Every rule selects this mod's
-- own recipe (R::LmsRowInfo); none touches the game's own elements. Stylesheets run in a state
-- without api.engine (observed in game, build 40444), so nothing here can depend on the settings.
local ssu = require("::/gui/main/stylesheetutil.lua")

function data()
	local result = {}
	local add = ssu.makeAdder(result)
	local ok, colors = pcall(function()
		return api.gui.genericRep.get(api.gui.genericRep.find("::/gui/main/default_colors.gres")).data
	end)
	local row = "R::LmsRowInfo "
	add(row .. "BoxLayout!lms-info", { innerSpacing = { 10, 0 }, margin = { 0, 8, 0, 0 } })
	add(row .. "BoxLayout!lms-cargo-icons", { innerSpacing = { 2, 0 }, gravity = { 0, 0.5 } })
	add(row .. "ImageView!lms-cargo-icon", { size = { 16, 16 }, margin = { 0, 0, 0, 0 },
		padding = { 0, 0, 0, 0 }, gravity = { 0, 0.5 } })
	add(row .. "TextView!lms-cargo-more", { minSize = { 16, -1 }, textAlignment = { 0, 0.5 } })
	add(row .. "TextView!lms-count", { size = { 28, -1 }, textAlignment = { 1, 0.5 } })
	add(row .. "TextView!lms-money", { size = { 64, -1 }, textAlignment = { 1, 0.5 } })
	add(row .. "TextView!lms-load", { size = { 40, -1 }, textAlignment = { 1, 0.5 } })
	add(row .. "ImageView!lms-condition", { size = { 16, 16 }, gravity = { 0, 0.5 } })
	add(row .. "Component!lms-condition", { size = { 16, 16 } })
	if ok and type(colors) == "table" and colors.NeutralMedium then
		add(row .. "TextView!lms-young", { color = colors.NeutralMedium })
	end
	-- wider figures at medium and large text, where "$-199 K" lost its last letter (observed by
	-- UI Overhaul in game)
	for font, widths in pairs({ medium = { 30, 72, 44 }, large = { 34, 84, 50 } }) do
		add("!font-" .. font .. " " .. row .. "TextView!lms-count", { size = { widths[1], -1 } })
		add("!font-" .. font .. " " .. row .. "TextView!lms-money", { size = { widths[2], -1 } })
		add("!font-" .. font .. " " .. row .. "TextView!lms-load", { size = { widths[3], -1 } })
	end
	return result
end
