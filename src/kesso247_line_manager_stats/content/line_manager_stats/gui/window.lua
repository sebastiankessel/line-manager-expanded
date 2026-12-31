--- Makes the Line Manager only as wide as the line columns shown now need. A stylesheet can't read the
-- settings, so a recipe around the window's content carries a style class for the room (lms-room-0 to
-- lms-room-20, column_widths.lua) and rows.css.lua has the widths for each. The game does the same with
-- its own window (manager3DMode on ManagerWindowContent, line_vehicle_mgmt.css.lua).
-- Without this recipe, or when it fails, the window keeps the width for every column.
-- The same recipe carries the class for the panels (panels.lua) and has the window drawn again when a section moves.
local react = require("::/gui/main/react.lua")
local builtin = require("::/gui/main/builtin.lua")
local widths = require("kesso247_line_manager_stats::/line_manager_stats/gui/column_widths.lua")
local text_width = require("kesso247_line_manager_stats::/line_manager_stats/gui/text_width.lua")
local settings = require("kesso247_line_manager_stats::/line_manager_stats/gui/settings.lua")
local sj_line_view = require("kesso247_line_manager_stats::/line_manager_stats/gui/sj_line_view.lua")
local panels = require("kesso247_line_manager_stats::/line_manager_stats/gui/panels.lua")
local log = require("kesso247_line_manager_stats::/line_manager_stats/gui/log.lua")

local window = {}

local SIZE_OF = { [14] = "small", [17] = "medium", [19] = "large" }

--- The step for the columns in the rows now: those switched on, without the ones SJ Line Manager UI shows
-- (rows.lua leaves them out). Our cargo icons count as long as a row still shows them beside SJ's switch.
-- Main thread only, as sj_line_view.
function window.step()
	if not settings.available() then return 0 end -- another mod's rows: none of our columns
	local elsewhere = sj_line_view.columns()
	local shown, possible = {}, {}
	for _i, column in ipairs(settings.LINE_COLUMNS) do
		if not elsewhere[column] or (column == "cargo" and sj_line_view.kept()) then
			possible[#possible + 1] = column
			if settings.enabled(column) then shown[#shown + 1] = column end
		end
	end
	return widths.step(shown, possible, SIZE_OF[text_width.font_size()])
end

--- The style classes for the columns shown now: the window's room, and the picture in the vehicle rows with its cell.
function window.classes()
	local step = window.step()
	local picture, cell
	local sj = sj_line_view.active()
	if not settings.available() then
		picture, cell = widths.PICTURE_OTHER, widths.PICTURE_CELL
	elseif not settings.any(settings.VEHICLE_COLUMNS) then
		picture, cell = nil, widths.PICTURE_CELL
	else
		local hidden = {}
		for _i, column in ipairs(settings.VEHICLE_COLUMNS) do
			if not settings.enabled(column) then hidden[#hidden + 1] = column end
		end
		local size = SIZE_OF[text_width.font_size()]
		if sj then
			-- SJ Line Manager UI grows the window to what its vehicle rows need, whatever line columns we show: the
			-- picture stayed at its least there, in a window of 900 (observed in game, 2026-12-29).
			picture, cell = widths.PICTURE_SJ, widths.picture_cell_sj(hidden, size)
		else
			picture, cell = widths.picture(step, hidden, size), widths.picture_cell(step)
		end
	end
	panels.set_least(step, cell, sj and SIZE_OF[text_width.font_size()] or nil)
	local names = { widths.class(step), widths.picture_class(picture), widths.cell_class(cell) }
	if sj then names[#names + 1] = widths.FIT end -- the column is as wide as its pictures; the width is the most
	return table.concat(names, ", ")
end

local function classes()
	local ok, value = pcall(window.classes)
	if ok then return value end
	log.once("could not size the Line Manager: " .. tostring(value))
	return widths.class(widths.STEPS)
end

-- The classes, with those of the panels, and where the panels have the sections ("" while they are off, and no class).
local function look()
	local ok, structure = pcall(panels.structure)
	if not ok then
		log.once("no panels: " .. tostring(structure))
		structure = ""
	end
	return classes() .. (structure ~= "" and panels.window_class() or ""), structure
end

-- The same params in a new table, so that the game can't take the drawing for the one it has.
local function anew(params)
	if type(params) ~= "table" then return params end
	local copy = {}
	for key, value in pairs(params) do copy[key] = value end
	return copy
end

--- Called by install.lua before the UI starts. Draws an earlier mod's version of the window inside ours
-- (Easy Platform Choices wraps it too, and does the same with ours when it comes later).
function window.install(replacement_api)
	local content = require("::/gui/line_vehicle_mgmt/manager_window.tl").ManagerWindowContent
	local id = react.GetRecipeId(content)
	local internals = _react
	if id == nil or type(internals) ~= "table" or type(internals.recipeReplace) ~= "table"
		or type(internals.originalRecipeFn) ~= "table" or type(internals.originalRecipeFn[id]) ~= "function" then
		log.once("the Line Manager window was not found; it keeps the width for every column")
		return
	end
	local before, original = internals.recipeReplace[id], internals.originalRecipeFn[id]

	local function draw(params)
		if before ~= nil then
			local ok, node = pcall(before, params)
			if ok then return node end
			log.once("the other mod's Line Manager window failed, drawing the game's: " .. tostring(node))
		end
		return original(params)
	end

	local moved = false -- whether a section moved in this game
	local source, place_drawn, given -- the params the game gave, where the sections were, and the params passed on
	replacement_api.ReplaceRecipe(content, react.RegisterRecipe("LmsManagerWindow", function(params)
		local classes_now, structure_now = look()
		local shown = react.useState(classes_now)
		local structure = react.useState(structure_now)
		local covers = panels.use()
		react.onStep(function() -- on the main thread, unlike a step timer
			local ok, err = pcall(panels.step, covers)
			if not ok then log.once("the panels' step failed: " .. tostring(err)) end
			local now, place = look()
			if now ~= shown:old() then shown:set(now) end
			if place ~= structure:old() then
				moved = true
				structure:set(place)
			end
		end)
		pcall(panels.before_drawing, covers)
		react.setStyleClasses(shown:old())
		if params ~= source or structure:old() ~= place_drawn then
			source, place_drawn, given = params, structure:old(), moved and anew(params) or params
		end
		return builtin.BoxLayout{ children = { draw(given) } }
	end))
end

return window
