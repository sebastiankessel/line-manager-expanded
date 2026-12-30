-- The layout of the panels as plain values (panels_state.lua).
local panels, state
local ROOM

local function sum(heights, list)
	local total = (#list - 1) * panels.BAR
	for _i, name in ipairs(list) do total = total + heights[name] end
	return total
end
local function near(expected, value) assert.is_true(math.abs(expected - value) < 0.001, expected .. " ~ " .. tostring(value)) end

describe("the layout of the panels", function()
	before_each(function()
		mock.reset()
		unload_mod()
		panels = load_mod("panels_state")
		state = panels.new()
		ROOM = { screen_width = 2400, screen_height = 1350, least_main = 484, least_side = 484 }
	end)

	it("is on at first, as high as the game's window: the sections only give the bars their room", function()
		assert.is_true(state.on)
		assert.is_true(panels.clean(nil).on)
		assert.is_false(panels.clean({ on = false }).on)
		local sizes = panels.sizes(state, ROOM)
		for section, height in pairs({ lines = 240, vehicles = 240, stops = 360 }) do near(height - 28 / 3, sizes.heights[section]) end
		near(240 + 6 + 240 + 6 + 360 + 8, sizes.height + panels.FOOT)
		assert.is_nil(sizes.width)
		assert.is_false(sizes.has_side)
	end)

	it("makes both columns equally tall, whatever stands at the side", function()
		for _i, at in ipairs({ { true, false }, { false, true }, { true, true } }) do
			state.vehicles, state.stops = at[1], at[2]
			local main, side = panels.columns(state)
			local sizes = panels.sizes(state, ROOM)
			assert.equals(3, #main + #side)
			assert.equals("lines", main[1])
			near(844, sum(sizes.heights, main))
			near(844, sum(sizes.heights, side))
		end
	end)

	it("a bar makes one section shorter and the other taller, and nothing else", function()
		local press = panels.press(state, ROOM, "bar", "lines", "vehicles")
		panels.drag(state, press, 500, 30)
		panels.drag(state, press, 0, 60) -- from the press, not from the last move
		local sizes = panels.sizes(state, ROOM)
		near(300 - 28 / 3, sizes.heights.lines)
		near(180 - 28 / 3, sizes.heights.vehicles)
		near(360 - 28 / 3, sizes.heights.stops)
		assert.is_nil(sizes.width)
		panels.drag(state, press, 0, 5000)
		near(panels.LEAST.vehicles, panels.sizes(state, ROOM).heights.vehicles)
		panels.drag(state, press, 0, -5000)
		near(panels.LEAST.lines, panels.sizes(state, ROOM).heights.lines)
	end)

	it("a bar in the side panel works the same", function()
		state.vehicles, state.stops = true, true
		local before = panels.sizes(state, ROOM).heights
		panels.drag(state, panels.press(state, ROOM, "bar", "vehicles", "stops"), 0, 100)
		local after = panels.sizes(state, ROOM).heights
		near(before.vehicles + 100, after.vehicles)
		near(before.stops - 100, after.stops)
		near(before.lines, after.lines)
	end)

	it("the grip sets height and width, down to the least and up to the screen", function()
		ROOM.main = 700 -- measured
		local press = panels.press(state, ROOM, "grip")
		panels.drag(state, press, 100, 50)
		local sizes = panels.sizes(state, ROOM)
		assert.equals(800, sizes.width)
		near(894, sizes.height)
		panels.drag(state, press, -9000, -9000)
		sizes = panels.sizes(state, ROOM)
		assert.equals(484, sizes.width)
		assert.same(panels.LEAST, sizes.heights)
		panels.drag(state, press, 9000, 9000)
		sizes = panels.sizes(state, ROOM)
		assert.equals(2400 - 75 - 16 - 8, sizes.width)
		assert.equals(1350, 75 + 34 + sizes.height + 16 + 8)
	end)

	it("with the side panel shown the grip makes that wider, with it hidden the window", function()
		state.vehicles = true
		ROOM.main = 600
		panels.drag(state, panels.press(state, ROOM, "grip"), 40, 0)
		assert.equals(524, state.side)
		assert.is_nil(state.width)
		state.open = false
		panels.drag(state, panels.press(state, ROOM, "grip"), 40, 0)
		assert.equals(640, state.width)
		assert.equals(524, state.side)
	end)

	it("the bar between the columns moves room from one to the other", function()
		state.stops = true
		ROOM.main = 800
		local press = panels.press(state, ROOM, "split")
		panels.drag(state, press, -100, 0)
		assert.equals(700, state.width)
		assert.equals(584, state.side)
		panels.drag(state, press, 5000, 0)
		assert.equals(484, state.side)
		panels.drag(state, press, -5000, 0)
		assert.equals(484, state.width)
	end)

	it("cuts the drawn sizes to a small screen and keeps the player's", function()
		state.vehicles, state.mine = true, true
		state.width, state.side, state.height = 1000, 900, 1200
		local kept = panels.clean(state)
		ROOM.screen_width, ROOM.screen_height = 1920, 1080
		local sizes = panels.sizes(state, ROOM)
		assert.is_true(75 + 8 + sizes.width + 12 + sizes.side + 16 + 8 <= 1920)
		assert.is_true(75 + 34 + sizes.height + 16 + 8 <= 1080)
		assert.same(kept, panels.clean(state))
		ROOM.screen_width = 1200
		sizes = panels.sizes(state, ROOM)
		assert.equals(484, sizes.side)
		assert.equals(1200 - 75 - 16 - 8 - 16 - 12 - 484, sizes.width)
	end)

	it("never draws the window's column narrower than its rows", function()
		state.mine, state.width = true, 500
		ROOM.least_main = 786
		assert.equals(786, panels.sizes(state, ROOM).width)
		assert.equals(500, state.width)
	end)

	it("the game's sizes leave the player's in place, until the next drag", function()
		state.mine, state.width, state.height = true, 900, 1000
		state.mine = false
		assert.is_nil(panels.sizes(state, ROOM).width)
		near(844, panels.sizes(state, ROOM).height)
		assert.equals(900, state.width)
		panels.drag(state, panels.press(state, ROOM, "bar", "lines", "vehicles"), 0, 10)
		assert.is_true(state.mine)
		assert.is_nil(state.width) -- or the window would jump
	end)

	it("the first drag starts from what is on the screen, and changes only what is dragged", function()
		ROOM.game = { lines = 236, vehicles = 235, stops = 355 } -- as measured
		ROOM.main = 859
		for _i, docked in ipairs({ "none", "vehicles", "stops" }) do
			for _j, kind in ipairs({ "bar", "grip", "split" }) do
				state = panels.new()
				if docked ~= "none" then state[docked] = true end
				local main = panels.columns(state)
				local before = panels.sizes(state, ROOM)
				if #main > 1 and (kind ~= "split" or docked ~= "none") then
					panels.drag(state, panels.press(state, ROOM, kind, main[1], main[2]), 0, 0)
					local after = panels.sizes(state, ROOM)
					near(before.height, after.height)
					for name, height in pairs(before.heights) do near(height, after.heights[name]) end
					near(859, after.width or ROOM.main)
					near(before.side_shown, after.side_shown)
					if kind == "bar" then assert.is_nil(after.width) assert.is_nil(state.height) end
				end
			end
		end
	end)

	it("a bar in one column leaves the shares for the other place of a section", function()
		state.stops = true
		panels.drag(state, panels.press(state, ROOM, "bar", "lines", "vehicles"), 0, 0)
		state.stops = false
		local heights = panels.sizes(state, ROOM).heights
		near(240 - 28 / 3, heights.lines) near(240 - 28 / 3, heights.vehicles) near(360 - 28 / 3, heights.stops)
	end)

	it("the game's sizes are the start again, whatever was dragged", function()
		local start = panels.sizes(state, ROOM)
		panels.drag(state, panels.press(state, ROOM, "grip"), 90, 90)
		panels.drag(state, panels.press(state, ROOM, "bar", "lines", "vehicles"), 0, 30)
		state.mine = false
		assert.same(start, panels.sizes(state, ROOM))
	end)

	it("gives the vehicles' names the room the figures don't need", function()
		assert.equals(206, panels.names(state, ROOM, false)) -- the game's window
		assert.equals(206, panels.names(state, ROOM, true))
		state.mine, state.width = true, 484 + 57
		assert.equals(260, panels.names(state, ROOM, false))
		assert.equals(206, panels.names(state, ROOM, true)) -- what SJ's columns need is not known
		state.width = 5000
		assert.equals(340, panels.names(state, ROOM, false))
		state = panels.new()
		state.vehicles, ROOM.side = true, 484 + 134
		assert.equals(340, panels.names(state, ROOM, false))
		-- as wide as its rows: 900 with names of 340. Dragged narrower, the names give way first.
		ROOM.side, ROOM.side_natural, ROOM.names = 900, true, 340
		assert.is_nil(panels.sizes(state, ROOM).side)
		assert.equals(340, panels.names(state, ROOM, true))
		local press = panels.press(state, ROOM, "grip")
		panels.drag(state, press, -50, 0)
		assert.equals(850, panels.sizes(state, ROOM).side)
		assert.equals(290, panels.names(state, ROOM, true))
		panels.drag(state, press, 100, 0)
		assert.equals(340, panels.names(panels.clean(state), ROOM, true))
	end)

	it("forgets what the figures needed when other columns are shown", function()
		ROOM.main, ROOM.rows = 780, "4 sj"
		panels.drag(state, panels.press(state, ROOM, "grip"), 0, 0)
		state.width = 900
		state = panels.clean(state)
		assert.equals(320, panels.names(state, ROOM, true)) -- 206 and the 120 more, in tens
		for _i, rows in ipairs({ "4", "3 sj" }) do
			ROOM.rows = rows
			assert.equals(206, panels.names(state, ROOM, true))
		end
	end)

	it("reads a senseless file as the defaults", function()
		for _i, value in ipairs({ 7, "x", { on = "yes", width = -4, side = 0 / 0, height = 1 / 0, parts = { lines = "a" } } }) do
			assert.same(panels.new(), panels.clean(value))
		end
	end)

	it("takes the mod list's values only when they changed since they were last seen", function()
		local now = { panels = 3, vehicles = 3, stops = 1 }
		assert.is_true(panels.take_params(state, now, nil))
		assert.is_true(state.on and state.vehicles)
		assert.is_false(state.stops)
		state.vehicles = false -- in the game
		assert.is_false(panels.take_params(state, now, now))
		assert.is_false(state.vehicles)
		assert.is_false(panels.are_new(now, now))
		local neutral = { panels = 1, vehicles = 3, stops = 1 } -- "don't change anything"
		assert.is_true(panels.are_new(neutral, now)) -- seen, so that a later 3 counts again
		assert.is_false(panels.take_params(state, neutral, now))
		assert.is_true(state.on)
		assert.is_true(panels.take_params(state, { panels = 2, vehicles = 3, stops = 1 }, now))
		assert.is_false(state.on)
		assert.is_false(panels.are_new({ panels = 1, vehicles = 1, stops = 1 }, nil))
	end)
end)
