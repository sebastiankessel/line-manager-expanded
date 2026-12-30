--- The layout of the Line Manager's panels as plain values: what the player chose, the least sizes, and the sizes to
-- draw. No game calls. All sizes are in UI units. Lines always stay in the window; Vehicles and Stops can stand in a
-- column at its right, the side panel, which is as tall as the window.
local panels_state = {}

panels_state.ORDER = { "lines", "vehicles", "stops" }
panels_state.MOVABLE = { "vehicles", "stops" }
-- the game's own heights (line_vehicle_mgmt.css.lua, build 40464)
panels_state.GAME = { lines = 240, vehicles = 240, stops = 360 }
panels_state.LEAST = { lines = 100, vehicles = 100, stops = 160 }

-- The window is as large as the game's until the player moves something. The bars and the strip with the grip need more
-- than the gaps the game has there: the sections give up the rest, each the same.
panels_state.GAP = 6 -- the game's gap between two sections
panels_state.BOTTOM = 8 -- the game's empty edge under the sections
panels_state.BAR = 16 -- the bar between two sections, with the button that moves the lower one
panels_state.FOOT = 16 -- the strip under everything, with the grip
panels_state.SPLIT = 12 -- the bar between the two columns
panels_state.TAB = 16 -- the strip at the right that shows and hides the side panel
panels_state.HEAD = 34 -- the game's top bar, until it is measured
panels_state.PAD = 8 -- the game's empty edge left and right of the sections
panels_state.MARGIN = 75 -- the game's room left of and above the window
panels_state.EDGE = 8 -- what stays free at the right and at the bottom of the screen
panels_state.WINDOW = 500 -- the game's window
-- How wide the names in the vehicle rows can be: as in the game's window, and with room to spare. The room goes to them
-- first, but only what the figures after them don't need. In tens: a stylesheet can't have a rule for every width.
panels_state.NAMES = 206
panels_state.NAMES_MOST = 340

local function size_or_nil(value)
	return type(value) == "number" and value > 0 and value < 100000 and value or nil
end

--- The layout before the player chose anything: panels on, with the sizes and the places of the game.
function panels_state.new()
	return { on = true, vehicles = false, stops = false, open = true, mine = false,
		width = nil, side = nil, height = nil, parts = { lines = 240, vehicles = 240, stops = 360 } }
end

--- A layout from a file, with the default for everything missing or senseless.
function panels_state.clean(value)
	local state = panels_state.new()
	if type(value) ~= "table" then return state end
	for _i, key in ipairs({ "on", "vehicles", "stops", "open", "mine" }) do
		if type(value[key]) == "boolean" then state[key] = value[key] end
	end
	for _i, key in ipairs({ "width", "side", "height", "rest_main", "rest_side" }) do state[key] = size_or_nil(value[key]) end
	if type(value.parts) == "table" then
		for _i, name in ipairs(panels_state.ORDER) do
			state.parts[name] = size_or_nil(value.parts[name]) or state.parts[name]
		end
	end
	if type(value.rest_for) == "string" then state.rest_for = value.rest_for end
	return state
end

--- Forgets the player's sizes.
function panels_state.forget_sizes(state)
	state.width, state.side, state.height, state.rest_main, state.rest_side = nil, nil, nil, nil, nil
	state.rest_for = nil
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

-- The heights of the sections before anything is dragged, and those of a whole column.
local function first_heights(room)
	local game, result = room.game or panels_state.GAME, {}
	local more = 2 * (panels_state.BAR - panels_state.GAP) + panels_state.FOOT - panels_state.BOTTOM
	local sum = 2 * panels_state.BAR
	for _i, name in ipairs(panels_state.ORDER) do
		result[name] = game[name] - more / #panels_state.ORDER
		sum = sum + result[name]
	end
	return result, sum
end

local function height_limits(state, room)
	local main, side = panels_state.columns(state)
	local least = math.max(least_height(main), least_height(side))
	local most = room.screen_height - panels_state.MARGIN - (room.head or panels_state.HEAD) - panels_state.FOOT
		- panels_state.EDGE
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
-- (the least widths of the columns), side (the width of the side panel until it is dragged, or nil),
-- side_natural (whether it is then as wide as its content, and side only what that was measured to be), names (how wide
-- the vehicles' names can be now), rows (which columns the vehicle rows have, as a text), and, once measured, main
-- (the width of the window's column), head (the height of the game's top bar) and game (the heights the game gives the
-- sections here: with a high top bar less than in its stylesheet). A size cut to the screen is only
-- drawn: `state` keeps what the player chose.
-- Returns { width (nil: as wide as its content), side (the same), side_shown, side_most, height, heights = { [section] }, has_side, open }.
function panels_state.sizes(state, room)
	local _main, docked = panels_state.columns(state)
	local result = { heights = {}, has_side = #docked > 0 }
	result.open = result.has_side and state.open
	local mine = state.mine
	local least, most = height_limits(state, room)
	local first, first_height = first_heights(room)
	-- the game does not cut its height to the screen either
	result.height = mine and state.height and math.max(least, math.min(most, state.height)) or first_height
	local parts = mine and state.parts or first
	for _i, list in ipairs({ panels_state.columns(state) }) do
		if #list > 0 then share(list, result.height, parts, result.heights) end
	end

	local all = width_for_columns(state, room)
	local width = mine and state.width and math.max(room.least_main, state.width) or nil
	local natural = room.side_natural and not (mine and state.side)
	local side = math.max(room.least_side, mine and state.side or room.side or 0)
	local main = width or room.main or room.least_main
	if result.open and main + side > all then side = math.max(room.least_side, all - main) end
	local rest = result.open and all - side or all
	if main > rest and (width or result.has_side) then width = math.max(room.least_main, rest) end
	result.width, result.side, result.side_shown = width, not natural and side or nil, side
	result.side_most = math.max(room.least_side, all - math.max(room.least_main, math.min(main, rest)))
	return result
end

--- A drag that begins now: what the sizes are at the press. The sizes of a drag always come from here plus the whole
-- way of the mouse, never from small steps. Only what is dragged gets a size of the player's: the rest stays as the
-- game has it. kind: "grip", "split" or "bar" (with the sections above and below it).
function panels_state.press(state, room, kind, above, below)
	local shown = panels_state.sizes(state, room)
	shown.free_width, shown.free_side = shown.width == nil, shown.side == nil
	shown.width, shown.side = shown.width or room.main or room.least_main, shown.side_shown
	return { kind = kind, above = above, below = below, shown = shown, room = room }
end

-- Keeps what everything but the names took in a column as wide as its content. It holds for these columns only.
local function keep_rest(state, room, key, value)
	if state.rest_for ~= room.rows then state.rest_main, state.rest_side, state.rest_for = nil, nil, room.rows end
	state[key] = value
end

local function between(least, value, most) return math.max(least, math.min(math.max(least, most), value)) end

--- The layout while the mouse is dx, dy (UI units) from where drag `press` began.
function panels_state.drag(state, press, dx, dy)
	local shown, room = press.shown, press.room
	if not state.mine then -- from the game's sizes: sizes of an earlier time must not come back
		panels_state.forget_sizes(state)
		state.parts = first_heights(room)
		state.mine = true
	end
	if press.kind == "bar" then
		local a, b = press.above, press.below
		local both = shown.heights[a] + shown.heights[b]
		local height = between(panels_state.LEAST[a], shown.heights[a] + dy, both - panels_state.LEAST[b])
		if press.scale == nil then
			-- the column's parts as they are on the screen, also where a section stood at its least height
			local parts, seen = 0, 0
			for _i, list in ipairs({ panels_state.columns(state) }) do
				if list[1] == a or list[2] == a then
					for _j, name in ipairs(list) do parts, seen = parts + state.parts[name], seen + shown.heights[name] end
					press.scale = parts / seen
					for _j, name in ipairs(list) do state.parts[name] = shown.heights[name] * press.scale end
				end
			end
		end
		state.parts[a] = height * press.scale
		state.parts[b] = (both - height) * press.scale
		return
	end
	local all = width_for_columns(state, room)
	-- a column that was as wide as its content: what everything but the names took (panels_state.names)
	if shown.free_width and not state.vehicles then keep_rest(state, room, "rest_main", shown.width - panels_state.NAMES) end
	if shown.free_side and shown.open then keep_rest(state, room, "rest_side", shown.side - (room.names or panels_state.NAMES)) end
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

--- How wide the vehicles' names can be: NAMES, or more where the player's layout leaves room. `sj`: SJ Line Manager UI
-- adds columns of its own to the rows, so what they need is only known from a measure.
function panels_state.names(state, room, sj)
	local sizes = panels_state.sizes(state, room)
	local width, rest, least
	if state.vehicles then
		if sizes.side == nil then return room.names or panels_state.NAMES end
		width, rest, least = sizes.side, state.mine and state.side and state.rest_side, room.least_side
	else
		if sizes.width == nil then return panels_state.NAMES end
		width, rest, least = sizes.width, state.rest_main, room.least_main
	end
	if state.rest_for ~= room.rows then rest = nil end -- SJ Line Manager UI came or went, or other columns are on
	if not rest then
		if sj then return panels_state.NAMES end
		rest = least - panels_state.NAMES
	end
	return between(panels_state.NAMES, math.floor((width - rest) / 10) * 10, panels_state.NAMES_MOST)
end

-- The mod-list params: 1 = don't change anything.
local PARAMS = { panels = "on", vehicles = "vehicles", stops = "stops" }
panels_state.PARAMS = { "panels", "vehicles", "stops" }

--- Whether the mod-list values `now` (name -> 1, 2 or 3) differ from those the save has seen (`before`, nil: none).
function panels_state.are_new(now, before)
	for _i, name in ipairs(panels_state.PARAMS) do
		if now[name] ~= (before and before[name] or 1) then return true end
	end
	return false
end

--- Sets a switch of the layout. A section that goes to the side opens the side panel, or it would vanish.
function panels_state.set(state, field, value)
	state[field] = value
	if value and (field == "vehicles" or field == "stops") then state.open = true end
end

--- Takes over the values that differ from those the save has seen. Returns whether the layout has to be kept.
function panels_state.take_params(state, now, before)
	local keep = false
	for _i, name in ipairs(panels_state.PARAMS) do
		local value = now[name]
		if value ~= (before and before[name] or 1) and (value == 2 or value == 3) then
			panels_state.set(state, PARAMS[name], value == 3)
			keep = true
		end
	end
	return keep
end

return panels_state
