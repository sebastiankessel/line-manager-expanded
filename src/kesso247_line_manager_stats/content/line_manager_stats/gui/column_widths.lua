--- How wide this mod's line columns are, and how much wider they make the Line Manager. The one place for
-- these numbers: rows.css.lua sizes the columns and the window with them, window.lua picks the window's
-- width while the game runs. Plain numbers only: stylesheets run without api.engine.
local widths = {}

-- the player's "Text Scaling", as in the game's style classes !font-medium and !font-large
widths.SIZES = { "small", "medium", "large" }

-- the texts of the columns, per text size: wider figures at medium and large text, where "$-199 K" lost its
-- last letter (observed by UI Overhaul in game)
widths.COUNT = { small = 28, medium = 30, large = 34 }
widths.MONEY = { small = 64, medium = 72, large = 84 }
widths.LOAD = { small = 36, medium = 40, large = 46 }
widths.AGE = { small = 44, medium = 52, large = 58 } -- "79 y", in the vehicle rows
widths.WAITING = { small = 36, medium = 40, large = 46 }
-- the icons, the same at every text size; the cargo column holds three with 2 between them
widths.ICON = 16
widths.TREND = 12
widths.CARGO_GAP = 2
widths.CARGO = 3 * widths.ICON + 2 * widths.CARGO_GAP
widths.WAITING_GAP = 3 -- between the waiting icon and its number
widths.TEXT_MARGIN = 4 -- the game's, on each side of a text in a table
widths.SPACING = 6 -- between two columns
widths.END = 4 -- after the last column

local function text(by_size)
	return function(size) return by_size[size] + 2 * widths.TEXT_MARGIN end
end
local function fixed(width)
	return function() return width end
end

-- What each line column takes in a row. "aging" is not here: it only colours the vehicle count.
local TAKES = {
	health = fixed(widths.ICON),
	cargo = fixed(widths.CARGO),
	vehicles = text(widths.COUNT),
	balance = text(widths.MONEY),
	trend = fixed(widths.TREND),
	line_load = text(widths.LOAD),
	waiting = function(size)
		return widths.ICON + widths.WAITING_GAP + widths.WAITING[size] + widths.TEXT_MARGIN -- no margin before the number
	end,
}

--- How wide `columns` (a list) are together in a row, with the room between and after them.
function widths.of(columns, size)
	local sum = 0
	for _i, column in ipairs(columns) do
		if TAKES[column] then sum = sum + TAKES[column](size) + widths.SPACING end
	end
	return sum > 0 and sum - widths.SPACING + widths.END or 0
end

-- THE WINDOW. The game's content is 500 wide and a line row 490 (line_vehicle_mgmt.css.lua, build 40444).
widths.WINDOW = 500
widths.ROW = 490
widths.MAX = { 1016, 894 } -- SJ Line Manager UI's widest window, and the game's own height
-- With every column shown the window is this much wider. The first four columns fill the game's row; the
-- others need 100 more, 180 more show names of about 50 letters ("DL-T-001 | Jujuy | Veget" was all that
-- fitted without them, observed in game, medium text), and 22 are for the icon of the waiting column.
widths.WIDER = 302
-- SJ Line Manager UI grows the window by the longest name plus a fixed room for what stands beside it: these
-- by text size (its alv_wide.css.lua, revision 37), and SJ_FULL with every column of ours beside SJ's.
widths.SJ_PAD = { small = 410, medium = 427, large = 448 }
widths.SJ_FULL = 448 + 164

-- With some columns hidden, the window gets the part of that room which the shown ones take. A style class
-- picks it, and classes are fixed when the game starts, so the part is counted in steps, rounded up.
widths.STEPS = 20

--- The step for the columns `shown` out of `possible` (lists): 0 for none, STEPS for all of them.
function widths.step(shown, possible, size)
	local all = widths.of(possible, size)
	if all == 0 then return 0 end
	return math.min(widths.STEPS, math.ceil(widths.STEPS * widths.of(shown, size) / all))
end

local function part(room, step)
	return math.ceil(room * step / widths.STEPS)
end

--- How much wider than the game's the window is at `step`.
function widths.wider(step) return part(widths.WIDER, step) end

--- SJ's room beside a name, with ours in it, at `step`.
function widths.sj_pad(step, size)
	return widths.SJ_PAD[size] + part(widths.SJ_FULL - widths.SJ_PAD[size], step)
end

-- THE PICTURE in a vehicle row has a fixed room, so the figures after it line up. In it the picture is as wide as
-- the train; a longer train scrolls: the game does not shrink a picture, it pushes what follows past the edge.
-- The game's cell is 240 wide, with a picture of up to 180 and nothing after it (line_vehicle_mgmt.css.lua). Ours
-- is wider when the window is.
widths.PICTURE_CELL = 240
widths.PICTURE_GAME = 180
widths.PICTURE_OTHER = 80 -- beside the figures of another mod's rows (UI Overhaul uses the same)
widths.PICTURE_LEAST = 90 -- what our three figures leave of the game's cell
widths.PICTURE_MOST = 240
widths.PICTURE_UNIT = 10 -- classes are fixed when the game starts, so both widths go in tens, rounded down
widths.PICTURE_FRAME = 6 -- the edges of the button around it, together
-- Beside SJ Line Manager UI, which sizes the window to its rows up to MAX: nearly the game's own picture (10 less:
-- the ages take that, see FIT). With 240 a train with two cargoes cut the names and SJ's columns there (observed in game, 2026-12-29).
widths.PICTURE_SJ = widths.PICTURE_GAME - widths.PICTURE_UNIT
-- That is the most: there the column is only as wide as the longest picture in the list needs. With a fixed room a list
-- of trams kept 150 empty while the names and SJ's columns were cut, in a side panel as wide as the screen allows
-- (observed in game, 2026-12-30). The figures then line up from the right: what follows them is as wide in every row.
widths.FIT = "lms-fit"
widths.AGE_FULL = { small = 56, medium = 64, large = 74 } -- "5 months", the game's own text under a year
widths.PROBLEM = 22 -- the game's problem icon after our figures: 20, and 1 on each side

-- What each vehicle column takes in a row.
local VEHICLE_TAKES = {
	load = text(widths.LOAD),
	condition = fixed(widths.ICON),
	age = text(widths.AGE),
}

local function in_units(width)
	return math.floor(width / widths.PICTURE_UNIT) * widths.PICTURE_UNIT
end

--- How wide the cell with the picture and our figures is when the window is at `step`.
function widths.picture_cell(step)
	local most = widths.PICTURE_MOST - widths.PICTURE_LEAST
	return widths.PICTURE_CELL + in_units(math.min(most, widths.wider(step)))
end

-- The room of the vehicle columns `hidden` (a list).
local function freed(hidden, size)
	local room = 0
	for _i, column in ipairs(hidden) do room = room + VEHICLE_TAKES[column](size) + widths.SPACING end
	return room
end

--- How wide the picture can be in that cell: it also gets the room of the hidden vehicle columns.
function widths.picture(step, hidden, size)
	local room = widths.PICTURE_LEAST + widths.picture_cell(step) - widths.PICTURE_CELL
	return math.min(widths.PICTURE_MOST, in_units(room + freed(hidden, size)))
end

--- The most for the cell beside SJ, around a picture of PICTURE_SJ: hidden vehicle columns make it narrower.
function widths.picture_cell_sj(hidden, size)
	local full = widths.PICTURE_CELL + widths.PICTURE_GAME - widths.PICTURE_LEAST
	return math.max(widths.PICTURE_CELL, full - in_units(freed(hidden, size)))
end

--- The style classes for a picture and its cell; without a picture's width, the game's own (no figures after it).
function widths.picture_class(picture) return "lms-picture-" .. (picture and tostring(picture) or "game") end
function widths.cell_class(cell) return "lms-cell-" .. tostring(cell) end

--- The style class of the window at `step`.
function widths.class(step) return "lms-room-" .. tostring(step) end

return widths
