local fake_react = require("fake_react")

local fake, rows, widget, replacement, line_reads, vehicle_reads, kinds, wanted
local in_timer -- a step timer's callback is running: not on the main thread

local DATA = MOD_ID .. "::/line_manager_stats/gui/"

local function element(kind)
	return function(p) p.kind = kind; return p end
end

local function classes(node) return (node.meta and node.meta.class) or "" end

-- the columns of version 2.0, which `render` returns by name, apart from the others
local NAMED = { ["lms-health"] = "health", ["lms-trend"] = "trend", ["font-scale-body, lms-waiting"] = "waiting" }

--- Renders the replacement for `params`; returns its node, the row info's columns (or nil), the
-- original's node and the health, trend and waiting columns by name.
local function render(params)
	local node = fake.mount(replacement).render(params)
	-- as in the game: a recipe must return a layout ("Recipe child must be a layout", observed in game)
	assert(node.kind == "BoxLayout", "the replacement must return a layout, got " .. tostring(node.kind or node.name))
	local info, original
	local named = {}
	for _i, child in ipairs(node.children) do
		if child.name == "LmsRowInfo" then
			local _instance, rendered = fake.render_node(child)
			info = {}
			for _j, column in ipairs(rendered.children) do
				local name = NAMED[classes(column)]
				if classes(column) == "lms-queued" then
					named.queue, named.waiting = column.children[1], column.children[2]
				elseif name then named[name] = column else info[#info + 1] = column end
			end
		elseif child.kind == "BoxLayout" then
			original = child.children[1]
		end
	end
	return node, info, original, named
end

local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

describe("rows", function()
	before_each(function()
		mock.reset()
		mock.now(120000) -- two test years
		fake = fake_react.new()
		widget = fake.react.RegisterRecipe("ManagerNotificationWidget", function() end)
		GAME_MODULES = {
			["::/gui/main/react.lua"] = fake.react,
			["::/gui/main/builtin.lua"] = {
				BoxLayout = element("BoxLayout"), TextView = element("TextView"),
				ImageView = element("ImageView"), Component = element("Component"),
				type = { Orientation = { Horizontal = "H", Vertical = "V" }, ImageViewScaling = { AutoFit = "fit" } },
			},
			["::/gui/main/engine_react_util.tl"] = {
				useStepStateTimer = function(fn, interval)
					assert(interval == 2.0)
					local s = fake.react.useStateLazy(function() return fn() end)
					fake.react.onStepTimer(function()
						in_timer = true
						local new = fn()
						in_timer = false
						if not same(s:old(), new) then s:set(new) end -- as in the game: an equal state draws nothing
					end)
					return s
				end,
			},
			["::/gui/line_vehicle_mgmt/line_react_util.tl"] = { ManagerNotificationWidget = widget },
			["::/gui/line_vehicle_mgmt/vehicle_util.tl"] = { getConditionIcon = function(c) return "icon_" .. tostring(c) end },
			["::/scripts/lang_util.tl"] = {
				format = function(s, t) return (s:gsub("{(%w+)}", function(k) return tostring(t[k]) end)) end,
			},
			["::/gui/main/cargo_react_util.tl"] = {
				makeCargoIcon = function(id, class) return { kind = "CargoIcon", id = id, class = class } end,
			},
		}
		unload_mod()
		line_reads, vehicle_reads, kinds = {}, {}, {}
		package.loaded[DATA .. "line_data.lua"] = {
			is_line = function(e) return kinds[e] == "line" end,
			read = function(e, now, want)
				wanted = want
				local r = line_reads[e]
				if type(r) == "function" then return r(now) end
				if type(r) ~= "table" then return r end
				local copy = {}
				for k, v in pairs(r) do copy[k] = v end
				return copy
			end,
		}
		package.loaded[DATA .. "vehicle_data.lua"] = {
			is_vehicle = function(e) return kinds[e] == "vehicle" end,
			read = function(e) return vehicle_reads[e] end,
		}
		rows = load_mod("rows")
		rows.install({ ReplaceRecipe = function(original, fn) assert(original == widget); replacement = fn end })
	end)

	local function line(e, d)
		if type(d) == "table" then d.aging = d.aging or 0 end
		kinds[e] = "line"; line_reads[e] = d
	end
	local function vehicle(e, d) kinds[e] = "vehicle"; vehicle_reads[e] = d end

	it("(a) passes the exact params to the original widget", function()
		local params = { entity = 10, persistingEntity2NotificationRef = {} }
		line(10, { vehicles = 1, balance = 5, cargo = {}, oldest = 0 })
		local _node, _info, original = render(params)
		assert.equals("original", original.name)
		assert.equals(params, original.args[1])
		assert.equals(1, original.args.n)
	end)

	it("marks its own layout and the original's wrapper, for the stylesheet", function()
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		local node = render({ entity = 10 })
		assert.equals("lms-row", node.meta.class)
		assert.equals("lms-icons", node.children[2].meta.class)
	end)

	it("keeps the room of a problem icon in vehicle rows beside SJ, where the figures line up from the right", function()
		mock.mod_params({ [MOD_ID] = {}, scramjet_line_view = {} })
		vehicle(20, { load = 1, capacity = 2, condition = 1, purchase = 0, lifespan = 120000 })
		local problems = render({ entity = 20 }).children[2]
		assert.equals("lms-problems", problems.meta.class)
		assert.equals("lms-problem-room", problems.children[1].meta.class)
		assert.equals("original", problems.children[2].children[1].name)
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		assert.equals("lms-icons", render({ entity = 10 }).children[2].meta.class)
	end)

	it("adds no such room to vehicle rows without SJ", function()
		vehicle(20, { load = 1, capacity = 2, condition = 1, purchase = 0, lifespan = 120000 })
		assert.equals("lms-icons", render({ entity = 20 }).children[2].meta.class)
	end)

	it("(b) renders cargo, vehicles and balance before the original", function()
		line(10, { vehicles = 2, balance = 5, cargo = { 0, 1 }, oldest = 0 })
		local node, info = render({ entity = 10 })
		assert.equals("LmsRowInfo", node.children[1].name)
		assert.equals(4, #info)
		assert.equals("lms-cargo", info[1].meta.class)
		assert.equals("2", info[2].text)
		assert.equals("$5", info[3].text)
		assert.equals("Vehicles", info[2].meta.tooltip)
		assert.equals("Profit or loss in the last 12 months: $5", info[3].meta.tooltip)
	end)

	it("(c) shows a negative balance in red", function()
		line(10, { vehicles = 2, balance = -358000, cargo = {}, oldest = 0 })
		local _node, info = render({ entity = 10 })
		assert.is_truthy(classes(info[3]):find("negative", 1, true))
	end)

	it("(d) greys a young line's balance and says its age", function()
		line(10, { vehicles = 2, balance = -5, cargo = {}, oldest = 120000 - 10000 }) -- 2 months
		local _node, info = render({ entity = 10 })
		assert.is_truthy(classes(info[3]):find("lms-young", 1, true))
		assert.is_falsy(classes(info[3]):find("negative", 1, true))
		assert.is_truthy(info[3].meta.tooltip:find("Line is 2 months old", 1, true))
	end)

	it("says 1 month and less than a month", function()
		line(10, { vehicles = 1, balance = 0, cargo = {}, oldest = 120000 - 5000 })
		local _n, info = render({ entity = 10 })
		assert.is_truthy(info[3].meta.tooltip:find("Line is 1 month old", 1, true))
		line(11, { vehicles = 1, balance = 0, cargo = {}, oldest = 120000 - 10 })
		_n, info = render({ entity = 11 })
		assert.is_truthy(info[3].meta.tooltip:find("Line is less than a month old", 1, true))
	end)

	it("(e) shows 0 vehicles in red", function()
		line(10, { vehicles = 0, balance = 0, cargo = {}, oldest = nil })
		local _node, info = render({ entity = 10 })
		assert.is_truthy(classes(info[2]):find("negative", 1, true))
		assert.is_falsy(classes(info[3]):find("lms-young", 1, true))
	end)

	it("(f) leaves out a column that is switched off", function()
		mock.mod_params({ [MOD_ID] = { lms_balance = 2 } })
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		local _node, info = render({ entity = 10 })
		assert.equals(3, #info)
		assert.equals("2", info[2].text)
	end)

	it("shows the line's load, with the numbers in the tooltip", function()
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0, load = 45, capacity = 60 })
		local _node, info = render({ entity = 10 })
		assert.equals("75%", info[4].text)
		assert.equals("On board now: 45 of 60", info[4].meta.tooltip)
	end)

	it("leaves the line's load blank without capacity", function()
		line(10, { vehicles = 0, balance = 5, cargo = {}, load = 0, capacity = 0 })
		local _node, info = render({ entity = 10 })
		assert.equals("", info[4].text)
		assert.is_nil(info[4].meta.tooltip)
	end)

	it("turns the count orange for vehicles past their lifespan, unless switched off", function()
		line(10, { vehicles = 12, balance = 5, cargo = {}, oldest = 0, aging = 3 })
		local _node, info = render({ entity = 10 })
		assert.is_truthy(classes(info[2]):find("lms-aging", 1, true))
		assert.equals("Vehicles\nPast their lifespan: 3 of 12", info[2].meta.tooltip)
		load_mod("settings").reset()
		mock.mod_params({ [MOD_ID] = { lms_aging = 2 } })
		_node, info = render({ entity = 10 })
		assert.is_falsy(classes(info[2]):find("lms-aging", 1, true))
		assert.equals("Vehicles", info[2].meta.tooltip)
	end)

	it("(g) renders only the original for a depot", function()
		kinds[30] = "depot"
		local node, info, original = render({ entity = 30 })
		assert.is_nil(info)
		assert.equals("original", original.name)
		assert.equals(1, #node.children)
	end)

	it("(h) leaves the load blank for a vehicle without capacity", function()
		vehicle(40, { load = 0, capacity = 0, condition = 0.5, purchase = 0, lifespan = 60000 * 20 })
		local _node, info = render({ entity = 40 })
		assert.equals("", info[1].text)
		assert.equals("icon_0.5", info[2].path)
		assert.equals("2 y (number ends in 1 to 4)", info[3].text) -- the key: the specs have no translations
		assert.is_truthy(info[3].meta.tooltip:find("^2 years\n"))
		assert.is_truthy(info[3].meta.tooltip:find("of Lifetime", 1, true))
	end)

	it("shows a vehicle's load and a reached lifespan in red", function()
		vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 0, lifespan = 0 })
		local _node, info = render({ entity = 40 })
		assert.equals("50%", info[1].text)
		assert.is_nil(info[1].meta.tooltip)
		assert.is_nil(info[2].meta.tooltip)
		assert.is_truthy(classes(info[3]):find("negative", 1, true))
		assert.equals("2 years\nLifetime Reached", info[3].meta.tooltip)
	end)

	it("keeps the game's own text for a vehicle younger than a year", function()
		vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 100000, lifespan = 600000 })
		local _node, info = render({ entity = 40 })
		assert.equals("0 years", info[3].text)
		assert.is_nil(classes(info[3]):find("lms-age-short", 1, true))
		assert.is_nil(info[3].meta.tooltip:find("\n", 1, true))
	end)

	it("leaves out the vehicle columns that are off", function()
		mock.mod_params({ [MOD_ID] = { lms_load = 2, lms_condition = 2 } })
		vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 0, lifespan = 0 })
		local _node, info = render({ entity = 40 })
		assert.equals(1, #info)
		assert.is_truthy(classes(info[1]):find("lms-age", 1, true))
	end)

	it("(i) renders the original and logs once when a read fails", function()
		line(10, function() error("boom") end)
		local _node, info, original = render({ entity = 10 })
		assert.same({}, info)
		assert.equals("original", original.name)
		render({ entity = 10 })
		assert.equals(1, #LOG)
		assert.is_truthy(LOG[1]:find("boom", 1, true))
	end)

	it("(j) renders only the original for an entity that is gone", function()
		local node, info, original = render({ entity = 99 })
		assert.is_nil(info)
		assert.equals("original", original.name)
		assert.equals(1, #node.children)
	end)

	it("declares the same hooks on every render, also when the data goes away", function()
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		local _n, _r = render({ entity = 10 })
		local made = fake.mount(replacement).render({ entity = 10 }).children[1]
		local instance = fake.mount(made.recipe)
		instance.render(10)
		local first = table.concat(instance.hooks, ",")
		line_reads[10] = nil
		instance.step()
		instance.render(10)
		assert.equals(first, table.concat(instance.hooks, ","))
	end)

	it("shows nothing for a reused row until its own data is read", function()
		mock.mod_params({ [MOD_ID] = { lms_health = 2 } })
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		line(11, { vehicles = 7, balance = 9, cargo = {}, oldest = 0 })
		local made = fake.mount(replacement).render({ entity = 10 }).children[1]
		local instance = fake.mount(made.recipe)
		local first = instance.render(10)
		assert.equals("2", first.children[2].text)
		-- the list reuses the instance for line 11; the timer has not run yet
		local reused = instance.render(11)
		assert.same({}, reused.children)
		instance.step()
		assert.equals("7", instance.render(11).children[2].text)
	end)

	it("shows +N with the hidden cargo names", function()
		mock.state.cargo_names = { [3] = "Coal", [4] = "Grain" }
		line(10, { vehicles = 1, balance = 0, cargo = { 0, 1, 3, 4 }, oldest = 0 })
		local _n, info = render({ entity = 10 })
		local icons = info[1].layout.children
		assert.equals(3, #icons)
		assert.equals("+2", icons[3].text)
		assert.equals("Coal, Grain", icons[3].meta.tooltip)
	end)

	it("marks a line that needs attention, with the reasons in the tooltip", function()
		line(10, { vehicles = 8, balance = -240000, cargo = {}, oldest = 0, aging = 3, load = 11, capacity = 100, waiting = 5 })
		local _n, _i, _o, named = render({ entity = 10 })
		local icon = named.health.layout.children[1]
		assert.is_truthy(classes(icon):find("lms-problem", 1, true))
		assert.is_truthy(icon.path:find("/health.tga", 1, true))
		assert.equals("Losing money: $-240000 in the last 12 months\nVehicles past their lifespan: 3 of 8\nOnly 11% full now",
			icon.meta.tooltip)
	end)

	it("keeps what is switched off out of the marker's tooltip", function()
		mock.mod_params({ [MOD_ID] = { lms_cargo = 2, lms_vehicles = 2, lms_balance = 2, lms_trend = 2, lms_line_load = 2, lms_waiting = 2 } })
		line(10, { vehicles = 2, balance = -37178, cargo = {}, oldest = 0, aging = 2, load = 4, capacity = 100, waiting = 5 })
		local _n, _i, _o, named = render({ entity = 10 })
		local icon = named.health.layout.children[1]
		assert.is_truthy(classes(icon):find("lms-warning", 1, true))
		assert.equals("Vehicles past their lifespan: 2 of 2", icon.meta.tooltip)
	end)

	it("marks a crowded line in orange, and one without vehicles in red", function()
		line(10, { vehicles = 4, balance = 5, cargo = {}, oldest = 0, load = 97, capacity = 100, waiting = 420 })
		local _n, _i, _o, named = render({ entity = 10 })
		local icon = named.health.layout.children[1]
		assert.is_truthy(classes(icon):find("lms-warning", 1, true))
		assert.equals("Too full: 420 passengers waiting, room for 100 in all vehicles", icon.meta.tooltip)
		line(11, { vehicles = 0, balance = 0, cargo = {}, load = 0, capacity = 0 })
		_n, _i, _o, named = render({ entity = 11 })
		assert.equals("No vehicles on this line", named.health.layout.children[1].meta.tooltip)
	end)

	it("keeps the empty cells of a healthy line without history, so the columns line up", function()
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		local _n, _i, _o, named = render({ entity = 10 })
		for _j, name in ipairs({ "health", "trend", "queue" }) do
			local icon = named[name].layout.children[1]
			assert.is_truthy(classes(icon):find("lms-none", 1, true))
			assert.is_nil(icon.meta.tooltip)
		end
		assert.equals("", named.waiting.text)
		assert.is_nil(named.waiting.meta.tooltip)
	end)

	it("shows the trend arrow and the passengers waiting", function()
		line(10, { vehicles = 2, balance = 50, cargo = { 0 }, oldest = 0, previous = 100, waiting = 38 })
		local _n, _i, _o, named = render({ entity = 10 })
		local arrow = named.trend.layout.children[1]
		assert.is_truthy(arrow.path:find("/trend_down.tga", 1, true))
		assert.is_truthy(classes(arrow):find("lms-down", 1, true))
		assert.equals("Profit or loss in the last 12 months: $50\nProfit or loss in the 12 months before: $100", arrow.meta.tooltip)
		assert.equals("38", named.waiting.text)
		local icon = named.queue.layout.children[1]
		assert.is_truthy(icon.path:find("/waiting.tga", 1, true))
		assert.equals(named.waiting.meta.tooltip, icon.meta.tooltip)
	end)

	describe("beside SJ Line Manager UI", function()
		local function columns(params)
			params[MOD_ID] = {}
			mock.mod_params(params)
			line(10, { vehicles = 2, balance = 5, cargo = { 0 }, oldest = 0, load = 5, capacity = 10, waiting = 3 })
			local _n, info, _o, named = render({ entity = 10 })
			assert.is_truthy(named.health and named.trend and named.waiting)
			return info
		end

		it("leaves out the columns SJ shows", function()
			local info = columns({ scramjet_line_view = {} })
			assert.equals(1, #info)
			assert.equals("50%", info[1].text)
		end)
		it("shows a column SJ has switched off", function()
			assert.equals("$5", columns({ scramjet_line_view = { short_balance = 1 } })[1].text)
		end)
		describe("with SJ Options", function()
			local options
			before_each(function()
				options = { enabled = true, line_icons = false, short_balance = true }
				package.loaded["scramjet_mod_menu::/gui/sjm_store.lua"] = {
					resolve = function(_mod, key, _fallback) return options[key] end,
				}
			end)
			it("shows the cargo that is off there", function()
				local info = columns({ scramjet_line_view = {}, scramjet_mod_menu = {} })
				assert.equals(2, #info)
				assert.equals("lms-cargo", classes(info[1]))
			end)
			it("shows every column when SJ is off there", function()
				options.enabled = false
				assert.equals(4, #columns({ scramjet_line_view = {}, scramjet_mod_menu = {} }))
			end)
		end)
	end)

	-- SJ (revision 31) puts its icons into a row only while the game draws it, with a switch it reads once a
	-- second. Icons already in a row look at that switch about every five seconds. The game is paused here (a line's figures never change) unless `running` is set.
	describe("when SJ's cargo icons are switched while the game runs", function()
		local clock, real_clock, real_time, options, off_thread, sj_read, sj_at, running

		before_each(function()
			clock, real_clock, real_time = 100, os.clock, api.util.getApplicationTime
			api.util.getApplicationTime = function() return clock end
			os.clock = function() return clock * 4 end -- luacheck: ignore 122 -- processor time: runs faster
			options, off_thread, sj_read, sj_at = { enabled = true, line_icons = true, short_balance = true }, 0, nil, nil
			running = false
			package.loaded["scramjet_mod_menu::/gui/sjm_store.lua"] = {
				resolve = function(_mod, key)
					if in_timer then off_thread = off_thread + 1 end
					return options[key]
				end,
			}
			mock.mod_params({ [MOD_ID] = {}, scramjet_line_view = {}, scramjet_mod_menu = {} })
			line(10, { vehicles = 2, balance = 5, cargo = { 0 }, oldest = 0, load = 5, capacity = 10, waiting = 3 })
		end)
		after_each(function()
			os.clock = real_clock -- luacheck: ignore 122
			api.util.getApplicationTime = real_time
		end)

		-- SJ's switch as its own code sees it
		local function sj_switch()
			if sj_at == nil or clock - sj_at >= 1 then sj_read, sj_at = options.line_icons, clock end
			return sj_read
		end

		--- A row on the screen, with SJ's part of it, and the Line Manager's window around it.
		local function new_row()
			local row = { outer = fake.mount(replacement) }
			local window = load_mod("window")
			local shown
			local ticks = 0 -- tenths of a second
			function row.draw() -- the game draws the whole row: SJ's part and ours
				row.sj_drawn = sj_switch()
				row.sj_shown, row.sj_looked = row.sj_drawn, clock
				local made = row.outer.render({ entity = 10 }).children[1]
				row.args = made.args
				row.info = row.info or fake.mount(made.recipe)
				shown = row.info.render(table.unpack(made.args, 1, made.args.n))
			end
			function row.wait(seconds) -- the window's step runs all the time, the row's timer every two seconds
				for _i = 1, math.floor(seconds * 10 + 0.5) do
					ticks = ticks + 1
					clock = clock + 0.1
					window.step()
					if ticks % 10 == 0 and clock - row.sj_looked >= 4.5 then
						row.sj_shown, row.sj_looked = row.sj_drawn and sj_switch(), clock
					end
					if running then line_reads[10].balance = line_reads[10].balance + 1 end
					if ticks % 20 == 0 then
						row.info.step()
						if row.info.dirty then shown = row.info.render(table.unpack(row.args, 1, row.args.n)) end
					end
				end
			end
			function row.ours()
				for _i, column in ipairs(shown.children) do
					if classes(column) == "lms-cargo" then return true end
				end
				return false
			end
			function row.sj() return row.sj_shown end
			row.draw()
			return row
		end

		it("keeps ours in a row drawn while SJ's were off, until the row is drawn again", function()
			running = true
			options.line_icons = false
			local row = new_row()
			assert.is_true(row.ours())
			options.line_icons = true
			row.wait(10)
			assert.is_true(row.ours())
			row.draw()
			assert.is_true(row.sj())
			assert.is_false(row.ours())
		end)

		it("shows ours when SJ's go off, also while the game is paused", function()
			local row = new_row()
			assert.is_false(row.ours())
			options.line_icons = false
			row.wait(4)
			assert.is_true(row.ours())
		end)

		it("hides ours again when SJ's come back in a row that still has them", function()
			local row = new_row()
			options.line_icons = false
			row.wait(4)
			row.wait(6)
			options.line_icons = true
			for _i = 1, 10 do
				row.wait(1)
				assert.is_true(row.ours() or row.sj())
			end
			assert.is_true(row.sj())
			assert.is_false(row.ours())
		end)

		it("never leaves a row without icons when it is drawn just after the switch", function()
			for tenths = 0, 30 do
				options.line_icons = false
				local row = new_row()
				row.wait(3)
				sj_switch() -- another row reads SJ's switch just before it changes
				options.line_icons = true
				clock = clock + tenths / 10
				row.draw()
				for _i = 1, 10 do
					assert.is_true(row.ours() or row.sj(), "drawn " .. tenths .. " tenths after the switch")
					row.wait(1)
				end
			end
		end)

		it("sees SJ's icons go off when a row is drawn right after it", function()
			local row = new_row()
			row.wait(2.3)
			clock = clock + 1.5
			options.line_icons = false
			row.draw()
			assert.is_true(row.ours())
		end)

		it("shows only SJ's when they were switched on while the Line Manager was closed", function()
			options.line_icons = false
			new_row().wait(3)
			clock = clock + 60 -- closed: nothing is drawn and no step runs
			options.line_icons = true
			load_mod("window").step() -- opened again
			local row = new_row()
			assert.is_true(row.sj())
			row.wait(4)
			assert.is_false(row.ours())
		end)

		it("reads SJ's options only on the main thread", function()
			local row = new_row()
			options.line_icons = false
			row.wait(6)
			row.info.step()
			assert.equals(0, off_thread)
		end)

		it("keeps the window's room for our cargo column while a row still shows it", function()
			local own = {}
			for _i, column in ipairs(load_mod("settings").LINE_COLUMNS) do own["lms_" .. column] = column == "cargo" and 1 or 2 end
			mock.mod_params({ [MOD_ID] = own, scramjet_line_view = {}, scramjet_mod_menu = {} })
			options.line_icons = false
			local window = load_mod("window")
			local row = new_row()
			local room = window.step()
			assert.is_true(room > 0)
			options.line_icons = true
			row.wait(6)
			assert.is_true(row.ours())
			assert.equals(room, window.step())
			row.wait(4)
			row.draw()
			assert.equals(0, window.step())
		end)
	end)

	it("puts the health marker first", function()
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		local _i, rendered = fake.render_node(render({ entity = 10 }).children[1])
		assert.equals("lms-health", classes(rendered.children[1]))
		assert.equals(7, #rendered.children)
	end)

	it("shows exactly the columns the window has room for", function()
		local settings, widths = load_mod("settings"), load_mod("column_widths")
		for _j, column in ipairs(settings.LINE_COLUMNS) do
			local own = {}
			for _k, other in ipairs(settings.LINE_COLUMNS) do own["lms_" .. other] = other == column and 1 or 2 end
			settings.reset()
			mock.mod_params({ [MOD_ID] = own })
			line(10, { vehicles = 2, balance = 5, cargo = { 0 }, oldest = 0, load = 1, capacity = 2, waiting = 3 })
			local _i, rendered = fake.render_node(render({ entity = 10 }).children[1])
			assert.equals(widths.of({ column }, "small") > 0 and 1 or 0, #rendered.children)
		end
	end)

	it("reads the costly figures only for the columns that need them", function()
		mock.mod_params({ [MOD_ID] = { lms_health = 2, lms_waiting = 2, lms_trend = 2, lms_line_load = 2 } })
		line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
		local _n, _i, _o, named = render({ entity = 10 })
		assert.same({ load = false, waiting = false, previous = false }, wanted)
		assert.same({}, named)
		load_mod("settings").reset()
		mock.mod_params({ [MOD_ID] = { lms_waiting = 2, lms_trend = 2, lms_line_load = 2 } })
		render({ entity = 10 })
		assert.same({ load = false, waiting = false, previous = false }, wanted)
		load_mod("settings").reset()
		mock.mod_params({ [MOD_ID] = { lms_trend = 2, lms_line_load = 2 } })
		render({ entity = 10 })
		assert.same({ load = true, waiting = true, previous = false }, wanted) -- a full line needs both
	end)

	describe("with the settings window", function()
		local settings

		before_each(function()
			settings = load_mod("settings")
		end)

		it("shows a column switched on in the window at the next read", function()
			mock.mod_params({ [MOD_ID] = { lms_balance = 2, lms_health = 2, lms_trend = 2, lms_waiting = 2 } })
			line(10, { vehicles = 2, balance = 5, cargo = {}, oldest = 0 })
			local node = render({ entity = 10 })
			local instance = fake.mount(node.children[1].recipe)
			assert.equals(3, #instance.render(10).children)
			settings.set("balance", true)
			instance.step()
			assert.equals(4, #instance.render(10).children)
			settings.set("cargo", false)
			settings.set("vehicles", false)
			settings.set("balance", false)
			settings.set("line_load", false)
			instance.step()
			assert.equals(0, #instance.render(10).children)
		end)

		it("keeps the row's slot with every column of the row off, so they can come back", function()
			mock.mod_params({ [MOD_ID] = { lms_load = 2, lms_condition = 2, lms_age = 2 } })
			vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 0, lifespan = 0 })
			local node, info = render({ entity = 40 })
			assert.equals(2, #node.children)
			assert.same({}, info)
			local _i, rendered = fake.render_node(node.children[1])
			assert.equals("lms-off", rendered.meta.class)
		end)
	end)
end)
