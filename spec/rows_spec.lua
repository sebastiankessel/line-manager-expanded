local fake_react = require("fake_react")

local fake, rows, widget, replacement, line_reads, vehicle_reads, kinds

local DATA = MOD_ID .. "::/line_manager_stats/gui/"

local function element(kind)
	return function(p) p.kind = kind; return p end
end

local function classes(node) return (node.meta and node.meta.class) or "" end

--- Renders the replacement for `params`; returns its node, the row info's columns (or nil) and the
-- original's node.
local function render(params)
	local node = fake.mount(replacement).render(params)
	-- as in the game: a recipe must return a layout ("Recipe child must be a layout", observed in game)
	assert(node.kind == "BoxLayout", "the replacement must return a layout, got " .. tostring(node.kind or node.name))
	local info, original
	for _i, child in ipairs(node.children) do
		if child.name == "LmsRowInfo" then
			local _instance, rendered = fake.render_node(child)
			info = rendered.children
		elseif child.kind == "BoxLayout" then
			original = child.children[1]
		end
	end
	return node, info, original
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
				type = { Orientation = { Horizontal = "H" }, ImageViewScaling = { AutoFit = "fit" } },
			},
			["::/gui/main/engine_react_util.tl"] = {
				useStepStateTimer = function(fn, interval)
					assert(interval == 2.0)
					local s = fake.react.useStateLazy(function() return fn() end)
					fake.react.onStepTimer(function() s:set(fn()) end)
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
			read = function(e, now)
				local r = line_reads[e]
				if type(r) == "function" then return r(now) end
				return r
			end,
		}
		package.loaded[DATA .. "vehicle_data.lua"] = {
			is_vehicle = function(e) return kinds[e] == "vehicle" end,
			read = function(e) return vehicle_reads[e] end,
		}
		rows = load_mod("rows")
		rows.install({ ReplaceRecipe = function(original, fn) assert(original == widget); replacement = fn end })
	end)

	local function line(e, d) kinds[e] = "line"; line_reads[e] = d end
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
		assert.equals("2 years", info[3].text)
		assert.is_truthy(info[3].meta.tooltip:find("of Lifetime", 1, true))
	end)

	it("shows a vehicle's load and a reached lifespan in red", function()
		vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 0, lifespan = 0 })
		local _node, info = render({ entity = 40 })
		assert.equals("50%", info[1].text)
		assert.is_nil(info[1].meta.tooltip)
		assert.is_nil(info[2].meta.tooltip)
		assert.is_truthy(classes(info[3]):find("negative", 1, true))
		assert.equals("Lifetime Reached", info[3].meta.tooltip)
	end)

	it("leaves out the vehicle columns that are off", function()
		mock.mod_params({ [MOD_ID] = { lms_load = 2, lms_condition = 2, lms_age = 2 } })
		vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 0, lifespan = 0 })
		local node = render({ entity = 40 })
		assert.equals(1, #node.children)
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

	describe("with Mod Settings", function()
		local settings

		before_each(function()
			settings = load_mod("settings")
		end)

		it("shows a column switched on in the window at the next read", function()
			mock.mod_params({ [MOD_ID] = { lms_balance = 2 }, tuatara_mod_settings = {} })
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
			mock.mod_params({ [MOD_ID] = { lms_load = 2, lms_condition = 2, lms_age = 2 }, tuatara_mod_settings = {} })
			assert.is_true(settings.register())
			vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 0, lifespan = 0 })
			local node, info = render({ entity = 40 })
			assert.equals(2, #node.children)
			assert.same({}, info)
			local _i, rendered = fake.render_node(node.children[1])
			assert.equals("lms-off", rendered.meta.class)
		end)

		it("gives no slot to a row whose columns are all off when the page could not be handed over", function()
			mock.mod_params({ [MOD_ID] = { lms_load = 2, lms_condition = 2, lms_age = 2 }, tuatara_mod_settings = {} })
			vehicle(40, { load = 30, capacity = 60, condition = 0.9, purchase = 0, lifespan = 0 })
			local node = render({ entity = 40 })
			assert.equals(1, #node.children)
		end)
	end)
end)
