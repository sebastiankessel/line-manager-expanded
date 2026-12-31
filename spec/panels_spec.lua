-- The panels in the Line Manager's window: the seam that finds the sections (panels_seam.lua) and the recipes
-- (panels.lua). The window here is a stand-in with the same shape as the game's: a section stands beside a cover with
-- its class, in layouts that a BoxLayout holds.
local fake_react = require("fake_react")

local KINDS = { "Component", "FloatingLayoutChild", "FloatingLayout", "BoxLayout", "Button", "ImageView" }
local COVER = { lines = "line-manager, greyed-out", vehicles = "vehicle-manager, greyed-out", stops = "line-panel, greyed-out" }
--- Where the game has them, in UI units: x, y, width, height (2 px in a unit here).
local places
local function node_at(name)
	local place = function() return places[name] end
	return { getIdentity = function() return name end, getPosition = function(_self, h, v)
		local p = place()
		return { x = (p[1] + h * p[3]) * 2 / 3840, y = (p[2] + v * p[4]) * 2 / 2160 }
	end }
end
local function game_places()
	return { window = { 75, 75, 500, 894 }, lines = { 83, 109, 484, 246 }, vehicles = { 83, 355, 484, 246 }, stops = { 83, 601, 484, 360 } }
end
local Type = { Pressed = 1, Released = 2, Moved = 3, PressedOutside = 4 }

local fake, builtin, panels, store, seam, content, outer, content_instance, gamepad, window_children

--- A builtin as the game makes them: a replacement comes first, and a node is { kind, param }.
local function make_builtins()
	builtin = { type = { Orientation = { Horizontal = "h", Vertical = "v" }, ImageViewScaling = {} } }
	for _i, kind in ipairs(KINDS) do
		_react.originalRecipeFn[kind] = function(...)
			local first, second = ...
			for section, class in pairs(COVER) do
				if second and second.meta and second.meta.class == class then first.data:set(node_at(section)) end
			end
			return { kind = kind, param = second or first, ref = second and first.data or nil }
		end
		builtin[kind] = function(...) return (_react.recipeReplace[kind] or _react.originalRecipeFn[kind])(...) end
	end
end

local function cover(section) return builtin.Component{ meta = { class = COVER[section] } } end
local function floating(section)
	return builtin.FloatingLayout{ children = { builtin.FloatingLayoutChild{ item = { section = section } },
		builtin.FloatingLayoutChild{ h = -1, v = 0, item = cover(section) } } }
end

--- The nodes under `node`, also those of our own recipes, which it renders.
local instances
local function walk(node, visit, path)
	if type(node) ~= "table" then return end
	visit(node, path)
	if node.recipe then
		local key = node.name .. tostring((node.args[1].meta or {}).localKey)
		instances[key] = instances[key] or fake.mount(node.recipe)
		walk(instances[key].render(node.args[1]), visit, path .. "/" .. key)
		return
	end
	local param = node.param
	if param == nil then return end
	local here = path .. "/" .. tostring((param.meta or {}).localKey or node.kind)
	walk(param.layout, visit, here)
	walk(param.item, visit, here)
	walk(param.content, visit, here)
	for _i, child in ipairs(param.children or {}) do walk(child, visit, here) end
end

--- Draws the window: a set of what is in it, by key, class or section, with the path to it.
local function drawn()
	local game = {}
	outer.render(game)
	for _i, slot in ipairs(outer.slots) do
		if slot.kind == "useRef" then slot.value = slot.value or node_at("window") end -- the last one is its own
	end
	local root = content_instance.render()
	for _i = 1, 200 do
		if panels.structure() ~= "measure" then break end
		outer.step()
	end
	outer.render(game)
	root = content_instance.render()
	local result = { root = root, count = {}, key = {}, class = {}, path = {} }
	walk(root, function(node, path)
		local meta = (node.recipe and node.args[1] or node.param or {}).meta or {}
		if meta.localKey then result.key[meta.localKey] = node end
		if meta.class then result.class[meta.class] = node end
		if node.section then
			result.count[node.section] = (result.count[node.section] or 0) + 1
			result.path[node.section] = path
		end
	end, "")
	return result
end

local function steps(n)
	for _i = 1, n or 1 do
		outer.step()
		if instances["LmsPanelsnil"] then instances["LmsPanelsnil"].step() end
	end
end

local function start(mods)
	mock.reset()
	local params = mods or {}
	params[MOD_ID] = params[MOD_ID] or {}
	mock.mod_params(params)
	gamepad, instances, places = false, {}, game_places()
	app = { getAllUserdata = function() return {} end, saveUserdata = function() end } -- luacheck: ignore 111
	fake = fake_react.new()
	_react = { recipeReplace = {}, originalRecipeFn = {} } -- luacheck: ignore 111
	make_builtins()
	api.gui.camera = { getSize = function() return { x = 3840, y = 2160 } end }
	api.gui.mouse = { Event = { Type = Type } }
	api.type.enum = { InputMode = { Gamepad = "pad" }, FontScaleClass = { Small = 0, Medium = 1, Large = 2 } }
	api.type.Vec2i = { new = function(x, y) return { x = x, y = y } end }
	api.util.getInputMode = function() return gamepad and "pad" or "mouse" end
	api.util.getFontScaleClass = function() return 0 end
	content = fake.react.RegisterRecipe("ManagerWindowContent", function()
		return builtin.BoxLayout{ children = { builtin.Component{ layout = builtin.BoxLayout{ children = window_children() } } } }
	end)
	fake.react.GetRecipeId = function(recipe)
		if recipe == content then return "content" end
		for _i, kind in ipairs(KINDS) do if builtin[kind] == recipe then return kind end end
		return nil
	end
	_react.originalRecipeFn.content = function() return { kind = "content" } end
	window_children = function()
		return { builtin.Component{ layout = builtin.FloatingLayout{ children = {} }, meta = { class = "top" } },
			builtin.Component{ layout = floating("lines") }, builtin.Component{ layout = floating("vehicles") }, floating("stops") }
	end
	GAME_MODULES = {
		["::/gui/main/react.lua"] = fake.react,
		["::/gui/main/builtin.lua"] = builtin,
		["::/gui/main/styleutil.tl"] = { makeStyle = function(style) return style end },
		["::/gui/line_vehicle_mgmt/manager_window.tl"] = { ManagerWindowContent = content },
	}
	unload_mod()
	seam, panels, store = load_mod("panels_seam"), load_mod("panels"), load_mod("panels_store")
	load_mod("log").DEBUG = false
	local window_recipe
	local ids = { [content] = "content" }
	for _i, kind in ipairs(KINDS) do ids[builtin[kind]] = kind end
	local rapi = { ReplaceRecipe = function(recipe, fn)
		if recipe == content then window_recipe = fn else _react.recipeReplace[ids[recipe]] = fn end
	end }
	seam.early()
	load_mod("window").install(rapi)
	panels.install(rapi)
	outer = fake.mount(window_recipe)
	content_instance = fake.mount(content)
end

local function set(field, value) store.live(function(state) state[field] = value end) end

local function near(expected, value) assert.is_true(math.abs(expected - value) < 0.001, expected .. " ~ " .. tostring(value)) end

describe("the panels", function()
	before_each(function() start() end)
	after_each(function() app = nil end) -- luacheck: ignore 111

	it("are on without a choice, and an explicit off is the game's window", function()
		assert.is_true(panels.active())
		assert.is_truthy(drawn().key["lms-grip"])
		set("on", false)
		assert.is_nil(drawn().key["lms-grip"])
	end)

	it("off: the window is exactly the game's", function()
		set("on", false)
		local with = drawn().root
		_react.recipeReplace = {}
		assert.same(content_instance.render(), with)
		assert.is_nil(outer.internals.setStyleClasses[1]:find("lms-panels", 1, true))
	end)

	it("on: every section once, in the game's order and sizes, with bars and a grip", function()
		set("on", true)
		local now = drawn()
		assert.same({ lines = 1, vehicles = 1, stops = 1 }, now.count)
		for section, height in pairs({ lines = 240, vehicles = 240, stops = 360 }) do
			assert.is_truthy(now.path[section]:find("lms-main", 1, true))
			near(height - 28 / 3, now.key["lms-box-" .. section].param.meta.styleSheet.size[2])
		end
		assert.is_truthy(now.key["lms-barlinesvehicles"] and now.key["lms-barvehiclesstops"] and now.key["lms-grip"])
		assert.is_truthy(now.key["lms-dock-vehicles"] and now.key["lms-dock-stops"])
		assert.is_truthy(now.path.stops and now.key["lms-bar-stops"] and now.key["lms-bar-vehicles"])
		assert.is_nil(now.key["lms-side"])
		assert.is_nil(now.key["lms-tab-button"])
		assert.is_truthy(now.class["top"])
		assert.equals(0, #LOG)
	end)

	it("first draws the game's window and measures it, once in a game", function()
		outer.render({})
		local root = content_instance.render()
		walk(root, function(node) assert.is_nil(node.recipe) end, "")
		assert.is_nil(outer.internals.setStyleClasses[1]:find("lms-panels", 1, true))
		assert.equals("measure", panels.structure())
		drawn()
		assert.equals("on", panels.structure())
		instances["LmsPanelsnil"].unmount()
		assert.equals("on", panels.structure())
	end)

	it("nothing dragged: exactly as high as the game's window, also under a high top bar", function()
		places = { window = { 75, 75, 867, 894 }, lines = { 83, 123, 851, 242 }, vehicles = { 83, 365, 851, 241 }, stops = { 83, 606, 851, 355 } }
		local now = drawn()
		local function height(key) return now.key[key].param.meta.styleSheet.size[2] end
		near(236 - 28 / 3, height("lms-box-lines"))
		near(235 - 28 / 3, height("lms-box-vehicles"))
		near(355 - 28 / 3, height("lms-box-stops"))
		near(894, 48 + height("lms-box-lines") + height("lms-bar-vehicles") + height("lms-box-vehicles")
			+ height("lms-bar-stops") + height("lms-box-stops") + height("lms-foot"))
		-- and as wide: the game's rules for its window stay
		assert.equals(-1, now.key["lms-main"].param.meta.styleSheet.size[1])
		assert.equals(1, now.key["lms-strut"].param.meta.styleSheet.size[1])
		assert.is_nil(outer.internals.setStyleClasses[1]:find("any", 1, true))
	end)

	it("a section at the side leaves the window's width and height", function()
		places.window[3] = 867
		for _i, section in ipairs({ "vehicles", "stops" }) do
			start()
			places.window[3] = 867
			set(section, true)
			local now = drawn()
			assert.equals(851, now.key["lms-strut"].param.meta.styleSheet.size[1]) -- and 8 on both sides
			local main = 0
			for _j, key in ipairs({ "lms-box-lines", "lms-bar-vehicles", "lms-box-vehicles", "lms-bar-stops", "lms-box-stops" }) do
				local under_main = section ~= key:match("%a+$")
				if under_main and now.key[key] then main = main + now.key[key].param.meta.styleSheet.size[2] end
			end
			near(844, main)
		end
	end)

	it("after a restart the window's column is as wide as before, also with only a height of the player's", function()
		places.window[3] = 867
		set("mine", true) set("height", 900) set("vehicles", true)
		assert.equals(851, drawn().key["lms-strut"].param.meta.styleSheet.size[1])
		-- measured once, also when it gave nothing
		start()
		places.lines = { 0, 0, 0, 0 }
		set("mine", true) set("height", 900) set("vehicles", true)
		drawn()
		steps(400)
		assert.equals("on vehicles", panels.structure())
	end)

	it("a hole among the window's children hides no section", function()
		local whole = window_children
		window_children = function()
			local children = whole()
			return { [1] = children[1], [3] = children[2], [4] = children[3], [6] = children[4], [7] = { kind = "after" } }
		end
		local now = drawn()
		assert.same({ lines = 1, vehicles = 1, stops = 1 }, now.count)
		assert.is_truthy(now.key["lms-grip"])
	end)

	it("without a measure the sizes of the game's stylesheet are used", function()
		places.lines, places.stops = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
		local now = drawn()
		near(240 - 28 / 3, now.key["lms-box-lines"].param.meta.styleSheet.size[2])
	end)

	it("a section and its cover fill the room they get", function()
		set("on", true)
		walk(drawn().root, function(node)
			if node.kind == "FloatingLayoutChild" then
				assert.equals(-1, node.param.h)
				assert.equals(-1, node.param.v)
			end
		end, "")
	end)

	it("the button docks a section, and undocks it again", function()
		set("on", true)
		drawn().key["lms-dock-stops"].param.onClick()
		steps()
		assert.is_true(outer.dirty) -- the whole window is drawn again
		local now = drawn()
		assert.is_truthy(now.path.stops:find("lms-side", 1, true))
		assert.is_truthy(now.path.vehicles:find("lms-main", 1, true))
		assert.same({ lines = 1, vehicles = 1, stops = 1 }, now.count)
		assert.is_truthy(now.key["lms-split"])
		now.key["lms-dock-stops"].param.onClick()
		assert.is_truthy(drawn().path.stops:find("lms-main", 1, true))
	end)

	it("two docked sections share one side panel with one bar", function()
		set("on", true) set("vehicles", true) set("stops", true)
		local now = drawn()
		assert.is_truthy(now.path.vehicles:find("lms-side", 1, true) and now.path.stops:find("lms-side", 1, true))
		assert.is_truthy(now.key["lms-barvehiclesstops"])
		assert.is_nil(now.key["lms-barlinesvehicles"])
	end)

	it("hidden, the side panel is folded with its sections in it, and the grip and the tab stay", function()
		set("on", true) set("vehicles", true)
		drawn().key["lms-tab-button"].param.onClick()
		local now = drawn()
		assert.is_false(store.state().open)
		assert.is_truthy(now.key["lms-side"].param.meta.class:find("lms-panels-folded", 1, true))
		assert.equals(1, now.count.vehicles)
		assert.is_truthy(now.key["lms-grip"] and now.key["lms-tab-button"])
		-- folded too, but in its place: without it the side panel would start anew
		assert.is_truthy(now.key["lms-split"].args[1].meta.class:find("lms-panels-folded", 1, true))
		now.key["lms-tab-button"].param.onClick()
		assert.is_true(store.state().open)
	end)

	it("a gamepad gets the game's window", function()
		set("on", true)
		gamepad = true
		assert.is_nil(drawn().key["lms-grip"])
		assert.equals("", panels.structure())
	end)

	it("beside Resizable Line Manager the panels stay off, with one line in the log", function()
		start({ hary_resizable_line_manager = {} })
		local now = drawn()
		steps(5)
		assert.is_nil(now.key["lms-grip"])
		assert.equals(1, #LOG)
	end)

	it("a window without all three sections is the game's, with one line in the log", function()
		for _i, case in ipairs({ "missing", "twice", "none" }) do
			start()
			local whole = window_children
			window_children = function()
				if case == "none" then return { { kind = "other" } } end
				local children = whole()
				if case == "missing" then children[3] = nil else children[5] = floating("lines") end
				return children
			end
			set("on", true)
			local now = drawn()
			assert.is_nil(now.key["lms-grip"], case)
			steps(200)
			assert.is_false(panels.active(), case)
			drawn()
			steps(5)
			assert.equals(1, #LOG, case)
		end
	end)

	it("an error while drawing gives the sections in the game's order, and then the game's window", function()
		set("on", true)
		load_mod("panels_state").sizes = function() error("boom") end
		local now = drawn()
		assert.same({ lines = 1, vehicles = 1, stops = 1 }, now.count)
		assert.is_nil(now.key["lms-grip"])
		assert.is_false(panels.active())
		assert.equals(1, #LOG)
	end)

	it("moves a section by itself when the game does not draw the window again", function()
		set("on", true)
		drawn()
		set("vehicles", true)
		local own = instances["LmsPanelsnil"]
		for _i = 1, 11 do own.step() end
		assert.is_true(own.dirty)
	end)

	it("dragged narrow, the sections still fill the least width that the stylesheet gives the window", function()
		local widths = load_mod("column_widths")
		for _i, sj_size in ipairs({ "none", "small", "medium", "large" }) do
			for step = 0, widths.STEPS do
				start()
				set("mine", true) set("width", 100) set("height", 900)
				drawn()
				panels.set_least(step, widths.PICTURE_CELL, sj_size ~= "none" and sj_size or nil)
				walk(content_instance.render(), function() end, "")
				-- minSize of ManagerWindowContent (rows.css.lua): its padding is not in it
				assert.is_true(panels.asked.width >= widths.WINDOW + widths.wider(step), sj_size .. " at step " .. step)
			end
		end
	end)

	it("beside SJ Line Manager UI the names give way only as far as the rows need", function()
		for _i, case in ipairs({ { 560, 340 }, { 1450, 300 }, { 5000, 206 } }) do
			start()
			load_mod("sj_line_view").active = function() return true end
			set("vehicles", true)
			drawn()
			local own, shown = instances["LmsPanelsnil"], {}
			local most = panels.asked.side_most
			local function names() return tonumber((outer.internals.setStyleClasses[1]:match("lms%-names%-(%d+)"))) or 206 end
			-- what the rows want: `case[1]` beside the names, but not more than there is. Laid out 3 steps late.
			local others = case[2] == 300 and most - 310 or case[1]
			local side = { hasExpired = function() return false end, get = function(self) return self end,
				getPosition = function(_self, h, v)
					return { x = h * math.min(most, others + (shown[#shown - 3] or 340)) * 2 / 3840, y = v }
				end }
			local refs = 0
			for index, slot in ipairs(own.slots) do
				if slot.kind == "useRef" then refs = refs + 1 if refs == 2 then own.slots[index].value = side end end
			end
			for _j = 1, 400 do
				steps()
				if outer.dirty then outer.render({}) end
				shown[#shown + 1] = names()
			end
			assert.equals(case[2], names())
		end
	end)

	describe("a Lines section without lines", function()
		local message, sj
		--- What the game's LineManager draws: its toolbar, the message or nothing, and its list.
		local function lines_box(orientation)
			local given = { orientation = orientation or "v", children = { "toolbar", message, "list" } }
			local recipe = fake.react.RegisterRecipe("LineManager", function() return builtin.BoxLayout(given) end)
			return fake.mount(recipe).render().param, given
		end
		local function class()
			steps()
			outer.render({})
			return outer.internals.setStyleClasses[1]
		end
		before_each(function()
			message, sj = "message", true
			load_mod("sj_line_view").active = function() return sj end
			drawn()
		end)

		it("has the message after the list, where SJ Line Manager UI's row stands at the top", function()
			local box = lines_box()
			assert.equals("toolbar", box.children[1])
			assert.is_nil(box.children[2])
			assert.equals("list", box.children[3]) -- its place with lines: it does not start anew
			assert.equals("message", box.children[4])
			assert.equals("v", box.orientation)
			assert.is_truthy(class():find(", lms-panels-no-lines", 1, true))
			message = nil -- the first line
			local with_lines, given = lines_box()
			assert.equals(given, with_lines)
			assert.is_nil(class():find("lms-panels-no-lines", 1, true))
			message = "message" -- the last one is gone
			assert.equals("message", lines_box().children[4])
			assert.is_truthy(class():find("lms-panels-no-lines", 1, true))
		end)

		it("is the game's without SJ Line Manager UI, with the panels off, and when it looks different", function()
			local function untouched(orientation)
				local box, given = lines_box(orientation)
				assert.equals(given, box)
				assert.is_nil(class():find("lms-panels-no-lines", 1, true))
			end
			untouched("h")
			sj = false
			untouched()
			sj = function() error("no") end
			load_mod("sj_line_view").active = sj
			untouched()
			load_mod("sj_line_view").active = function() return true end
			set("on", false)
			drawn()
			untouched()
			set("on", true)
			drawn()
			local given = { orientation = "v", children = { "toolbar", "message", "list" } }
			local other = fake.react.RegisterRecipe("Other", function() return builtin.BoxLayout(given) end)
			assert.equals(given, fake.mount(other).render().param)
		end)
	end)

	it("the hooks are the same in every state", function()
		local own
		local function check()
			drawn()
			local hooks = table.concat(outer.hooks, ",")
			assert.equals(own or hooks, hooks)
			own = hooks
		end
		check()
		set("on", true) check()
		set("vehicles", true) check()
		set("open", false) check()
		set("on", false) check()
	end)
end)

describe("dragging the panels", function()
	local writes, on_handle
	local function handle(key)
		drawn()
		local instance = instances["LmsPanelsHandle" .. key]
		-- the handle's own ref, as the game fills it
		for _i, slot in ipairs(instance.slots) do
			if slot.kind == "useRef" then slot.value = { containsPosition = function() return on_handle end } end
		end
		return function(kind, x, y) return instance.mouse({ type = Type[kind], button = 0, x = x, y = y }) end
	end

	before_each(function()
		start()
		writes, on_handle = 0, true
		app = { getAllUserdata = function() return {} end, saveUserdata = function() writes = writes + 1 end } -- luacheck: ignore 111
		set("on", true)
	end)
	after_each(function() app = nil end) -- luacheck: ignore 111

	it("follows the mouse from the press, also outside the handle, and is kept once", function()
		local grip = handle("lms-grip")
		assert.is_true(grip("Pressed", 1000, 1000)) -- 2 px in a unit
		on_handle = false
		for i = 1, 40 do assert.is_true(grip("Moved", 1000 + i, 1000 + i)) end
		assert.equals(0, writes)
		assert.is_true(grip("Released", 1040, 1040))
		assert.equals(1, writes)
		near(844 + 20, store.state().height)
		assert.is_false(grip("Moved", 2000, 2000)) -- the drag is over
		near(844 + 20, store.state().height)
	end)

	it("does not draw the whole window again on the way, only for its limits and for the names at the end", function()
		set("vehicles", true)
		local grip = handle("lms-grip")
		grip("Pressed", 1000, 1000)
		grip("Moved", 1001, 1001)
		outer.step()
		outer.render({})
		for i = 1, 40 do
			grip("Moved", 1000 - 5 * i, 1000)
			outer.step()
			assert.is_falsy(outer.dirty)
		end
		grip("Released", 800, 1000)
		outer.step()
		assert.is_true(outer.dirty)
	end)

	it("needs a press on the handle", function()
		on_handle = false
		local grip = handle("lms-grip")
		assert.is_false(grip("Pressed", 10, 10))
		assert.is_false(grip("Moved", 500, 500))
		assert.is_false(store.state().mine)
	end)

	it("takes the events that reach the panels around the handle", function()
		handle("lms-barlinesvehicles")("Pressed", 100, 100)
		local around = instances["LmsPanelsnil"].mouse
		assert.is_true(around({ type = Type.Moved, button = 0, x = 100, y = 160 }))
		assert.is_true(around({ type = Type.Released, button = 0, x = 100, y = 160 }))
		near(270 - 28 / 3, store.state().parts.lines)
		assert.is_false(around({ type = Type.Moved, button = 0, x = 0, y = 0 }))
	end)

	it("ends with the next press anywhere when the release never came", function()
		for _i, how in ipairs({ "outside", "around" }) do
			start()
			local grip = handle("lms-grip")
			grip("Pressed", 1000, 1000)
			grip("PressedOutside", 1000, 1000) -- the same press, as another handle can get it
			grip("Moved", 1020, 1020)
			assert.is_true(store.state().mine)
			local height = store.state().height
			if how == "outside" then
				assert.is_false(grip("PressedOutside", 400, 400))
			else
				assert.is_false(instances["LmsPanelsnil"].mouse({ type = Type.Pressed, button = 0, x = 400, y = 400 }))
			end
			assert.is_false(grip("Moved", 1200, 1200))
			assert.equals(height, store.state().height)
		end
	end)

	it("ends when the window closes, and when a new press comes", function()
		local bar = handle("lms-barlinesvehicles")
		bar("Pressed", 0, 0)
		bar("Moved", 0, 20)
		bar("Pressed", 0, 20)
		assert.equals(1, writes)
		instances["LmsPanelsnil"].unmount()
		assert.equals(2, writes)
		assert.is_false(bar("Moved", 0, 400))
		near(250 - 28 / 3, store.state().parts.lines)
	end)
end)
