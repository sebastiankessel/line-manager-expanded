--- The layout of the Line Manager's panels as plain values: what the player chose, the least sizes, and the sizes to
-- draw. No game calls. All sizes are in UI units. Lines always stay in the window; Vehicles and Stops can stand in a
-- column at its right, the side panel, which is as tall as the window.
local panels_state = {}

panels_state.ORDER = { "lines", "vehicles", "stops" }
panels_state.MOVABLE = { "vehicles", "stops" }
-- the game's own heights (line_vehicle_mgmt.css.lua, build 40464)
panels_state.GAME = { lines = 240, vehicles = 240, stops = 360 }
panels_state.LEAST = { lines = 100, vehicles = 100, stops = 160 }

panels_state.BAR = 16 -- the bar between two sections
panels_state.SPLIT = 12 -- the bar between the two columns
panels_state.TAB = 16 -- the strip at the right that shows and hides the side panel
panels_state.FOOT = 16 -- the strip under everything, with the grip
panels_state.HEAD = 34 -- the game's top bar, until it is measured
panels_state.PAD = 8 -- the game's room around the content
panels_state.MARGIN = 75 -- the game's room left of and above the window
panels_state.EDGE = 8 -- what stays free at the right and at the bottom of the screen
panels_state.WINDOW = 500 -- the game's window

local function size_or_nil(value)
	return type(value) == "number" and value > 0 and value < 100000 and value or nil
end

--- The layout before the player chose anything: panels off.
function panels_state.new()
	return { on = false, vehicles = false, stops = false, open = true, mine = false,
		width = nil, side = nil, height = nil, parts = { lines = 240, vehicles = 240, stops = 360 } }
end

--- A layout from a file, with the default for everything missing or senseless.
function panels_state.clean(value)
	local state = panels_state.new()
	if type(value) ~= "table" then return state end
	for _i, key in ipairs({ "on", "vehicles", "stops", "open", "mine" }) do
		if type(value[key]) == "boolean" then state[key] = value[key] end
	end
	for _i, key in ipairs({ "width", "side", "height" }) do state[key] = size_or_nil(value[key]) end
	if type(value.parts) == "table" then
		for _i, name in ipairs(panels_state.ORDER) do
			state.parts[name] = size_or_nil(value.parts[name]) or state.parts[name]
		end
	end
	return state
end

--- Forgets the player's sizes.
function panels_state.forget_sizes(state)
	state.width, state.side, state.height = nil, nil, nil
	state.parts = panels_state.new().parts
end

--- The sections of the window and of the side panel, from the top.
function panels_state.columns(state)
	local main, side = {}, {}
	for _i, name in ipairs(panels_state.ORDER) do
		local list = name ~= "lines" and state[name] and side or main
		list[#list + 1] = name
	end
	return main, side
end

local function least_height(list)
	local sum = math.max(0, #list - 1) * panels_state.BAR
	for _i, name in ipairs(list) do sum = sum + panels_state.LEAST[name] end
	return sum
end

-- Shares `height` among the sections of a column by `parts`; none gets less than its least height.
local function share(list, height, parts, result)
	local left = height - math.max(0, #list - 1) * panels_state.BAR
	local open, least = {}, false
	for _i, name in ipairs(list) do open[name] = true end
	repeat
		least = false
		local sum = 0
		for _i, name in ipairs(list) do if open[name] then sum = sum + parts[name] end end
		for _i, name in ipairs(list) do
			if open[name] and left * parts[name] / sum < panels_state.LEAST[name] then
				result[name], open[name], least = panels_state.LEAST[name], nil, true
				left = left - result[name]
				break
			end
		end
		if not least then
			for _i, name in ipairs(list) do if open[name] then result[name] = left * parts[name] / sum end end
		end
	until not least
end

local function game_height()
	local game = panels_state.GAME
	return game.lines + game.vehicles + game.stops + 2 * panels_state.BAR
end

local function height_limits(state, room)
	local main, side = panels_state.columns(state)
	local least = math.max(least_height(main), least_height(side))
	local most = room.screen_height - panels_state.MARGIN - (room.head or panels_state.HEAD) - panels_state.FOOT
		- panels_state.PAD - panels_state.EDGE
	return least, math.max(least, most)
end

-- What both columns can have together.
local function width_for_columns(state, room)
	local width = room.screen_width - panels_state.MARGIN - 2 * panels_state.PAD - panels_state.EDGE
	if state.vehicles or state.stops then
		width = width - panels_state.TAB
		if state.open then width = width - panels_state.SPLIT end
	end
	return width
end

--- The sizes to draw. `room` has what the layout must fit: screen_width, screen_height, least_main and least_side
-- (the least widths of the columns), side (a better first width for the side panel, or nil), and, once measured, main
-- (the width of the window's column) and head (the height of the game's top bar). A size cut to the screen is only
-- drawn: `state` keeps what the player chose.
-- Returns { width (nil: as wide as its content), side, height, heights = { [section] }, has_side, open }.
function panels_state.sizes(state, room)
	local _main, docked = panels_state.columns(state)
	local result = { heights = {}, has_side = #docked > 0 }
	result.open = result.has_side and state.open
	local mine = state.mine
	local least, most = height_limits(state, room)
	result.height = math.max(least, math.min(most, mine and state.height or game_height()))
	local parts = mine and state.parts or panels_state.GAME
	for _i, list in ipairs({ panels_state.columns(state) }) do
		if #list > 0 then share(list, result.height, parts, result.heights) end
	end

	local all = width_for_columns(state, room)
	local width = mine and state.width and math.max(room.least_main, state.width) or nil
	local side = math.max(room.least_side, mine and state.side or room.side or 0)
	local main = width or room.main or room.least_main
	if result.open and main + side > all then side = math.max(room.least_side, all - main) end
	local rest = result.open and all - side or all
	if main > rest then width = math.max(room.least_main, rest) end
	result.width, result.side = width, side
	return result
end

--- A drag that begins now: what the sizes are at the press. The sizes of a drag always come from here plus the whole
-- way of the mouse, never from small steps. kind: "grip", "split" or "bar" (with the sections above and below it).
function panels_state.press(state, room, kind, above, below)
	local shown = panels_state.sizes(state, room)
	shown.width = shown.width or room.main or room.least_main
	return { kind = kind, above = above, below = below, shown = shown, room = room }
end

local function between(least, value, most) return math.max(least, math.min(math.max(least, most), value)) end

--- The layout while the mouse is dx, dy (UI units) from where drag `press` began.
function panels_state.drag(state, press, dx, dy)
	local shown, room = press.shown, press.room
	if not state.mine then -- from the game's sizes: sizes of an earlier time must not come back
		panels_state.forget_sizes(state)
		state.mine = true
	end
	if press.kind == "bar" then
		local a, b = press.above, press.below
		local both = shown.heights[a] + shown.heights[b]
		local height = between(panels_state.LEAST[a], shown.heights[a] + dy, both - panels_state.LEAST[b])
		if press.parts == nil then press.parts = state.parts[a] + state.parts[b] end
		state.parts[a] = press.parts * height / both
		state.parts[b] = press.parts - state.parts[a]
		return
	end
	local all = width_for_columns(state, room)
	if press.kind == "split" then
		local both = shown.width + shown.side
		state.width = between(room.least_main, shown.width + dx, both - room.least_side)
		state.side = both - state.width
		return
	end
	local least, most = height_limits(state, room)
	state.height = between(least, shown.height + dy, most)
	if shown.open then
		state.side = between(room.least_side, shown.side + dx, all - shown.width)
	else
		state.width = between(room.least_main, shown.width + dx, all)
	end
end

-- The mod-list params: 1 = don't change anything.
local PARAMS = { panels = "on", vehicles = "vehicles", stops = "stops" }
panels_state.PARAMS = { "panels", "vehicles", "stops" }

--- Takes over the mod-list values (`now`, name -> 1, 2 or 3) that changed since the file was written (`before`, nil:
-- no file). Returns whether the file needs to be written.
function panels_state.take_params(state, now, before)
	local write = false
	for _i, name in ipairs(panels_state.PARAMS) do
		local value = now[name]
		if value ~= (before and before[name] or 1) then
			write = true
			if value == 2 or value == 3 then state[PARAMS[name]] = value == 3 end
		end
	end
	return write
end

return panels_state
