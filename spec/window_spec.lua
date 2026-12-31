-- The Line Manager's width follows the line columns shown (window.lua, column_widths.lua).
local fake_react = require("fake_react")

local SMALL, MEDIUM, LARGE = 0, 1, 2
local SIZES = { [SMALL] = "small", [MEDIUM] = "medium", [LARGE] = "large" }
local ID = 7

local fake, window, widths, settings, content, replacement, calls, scale, clock, real_clock

local function load_window()
	unload_mod()
	settings, widths, window = load_mod("settings"), load_mod("column_widths"), load_mod("window")
end

--- Off in the mod list: every line column but `on`; the vehicle columns stay on.
local function only(on, others)
	local own = {}
	for _i, column in ipairs(settings.LINE_COLUMNS) do own["lms_" .. column] = 2 end
	for _i, column in ipairs(on) do own["lms_" .. column] = 1 end
	local params = others or {}
	params[MOD_ID] = own
	mock.mod_params(params)
	settings.reset()
	clock = clock + 3 -- SJ's options are read again after two seconds
end

local function mounted()
	window.install({ ReplaceRecipe = function(recipe, fn) assert(recipe == content); replacement = fn end })
	return fake.mount(replacement)
end

local function class_of(instance) return (instance.internals.setStyleClasses[1]:match("^[^,]+")) end
local function picture_of(instance) return instance.internals.setStyleClasses[1]:match("lms%-picture%-(%w+)") end

describe("the window's width", function()
	before_each(function()
		mock.reset()
		fake = fake_react.new()
		content = fake.react.RegisterRecipe("ManagerWindowContent", function() end)
		fake.react.GetRecipeId = function(recipe) return recipe == content and ID or nil end
		calls = {}
		_react = { recipeReplace = {}, originalRecipeFn = { -- luacheck: ignore 111
			[ID] = function(params) calls[#calls + 1] = params; return { kind = "game" } end,
		} }
		GAME_MODULES = {
			["::/gui/main/react.lua"] = fake.react,
			["::/gui/main/builtin.lua"] = { BoxLayout = function(p) p.kind = "BoxLayout"; return p end },
			["::/gui/line_vehicle_mgmt/manager_window.tl"] = { ManagerWindowContent = content },
		}
		scale = LARGE
		api.type = api.type or {}
		api.type.enum = api.type.enum or {}
		api.type.enum.FontScaleClass = { Small = SMALL, Medium = MEDIUM, Large = LARGE }
		api.util.getFontScaleClass = function() return scale end
		clock, real_clock = 100, os.clock
		os.clock = function() return clock end -- luacheck: ignore 122
		load_window()
	end)
	after_each(function() os.clock = real_clock end) -- luacheck: ignore 122

	for _i, size in ipairs({ SMALL, MEDIUM, LARGE }) do
		describe("at " .. SIZES[size] .. " text", function()
			before_each(function() scale = size end)

			it("is today's with every column, the game's with none", function()
				only(settings.LINE_COLUMNS)
				assert.equals(20, window.step())
				assert.equals(302, widths.wider(20))
				only({})
				assert.equals(0, window.step())
				assert.equals(0, widths.wider(0))
			end)
			it("beside SJ, is today's with every column of ours, SJ's own with none", function()
				only(settings.LINE_COLUMNS, { scramjet_line_view = {} })
				assert.equals(20, window.step())
				assert.equals(612, widths.sj_pad(20, SIZES[size]))
				-- cargo, count and balance are on, but SJ shows them
				only({ "cargo", "vehicles", "aging", "balance" }, { scramjet_line_view = {} })
				assert.equals(0, window.step())
				assert.equals(({ [SMALL] = 410, [MEDIUM] = 427, [LARGE] = 448 })[size], widths.sj_pad(0, SIZES[size]))
			end)
			it("has room for each column on its own", function()
				for _j, column in ipairs(settings.LINE_COLUMNS) do
					only({ column })
					if column == "aging" then
						assert.equals(0, window.step())
					else
						assert.is_true(window.step() > 0 and window.step() < 20, column)
					end
					-- beside SJ the room is at least what the column takes
					if column == "health" or column == "trend" or column == "line_load" or column == "waiting" then
						only({ column }, { scramjet_line_view = {} })
						local name = SIZES[size]
						local extra = widths.sj_pad(window.step(), name) - widths.SJ_PAD[name]
						assert.is_true(extra >= widths.of({ column }, name) - 4, column .. " " .. extra)
					end
				end
			end)
		end)
	end

	it("gives wide columns more than narrow ones, and more columns more", function()
		only({ "trend" })
		local narrow = window.step()
		only({ "balance" })
		local wide = window.step()
		only({ "trend", "balance" })
		assert.is_true(narrow < wide and wide < window.step())
	end)

	it("does not depend on the vehicle columns", function()
		only({ "waiting" })
		local step = window.step()
		for _i, column in ipairs(settings.VEHICLE_COLUMNS) do settings.set(column, false) end
		assert.equals(step, window.step())
	end)

	it("is the game's when another mod's rows are used", function()
		only(settings.LINE_COLUMNS)
		settings.disable(function() return "" end)
		assert.equals(0, window.step())
	end)

	it("counts a column that SJ has switched off", function()
		only({ "balance" }, { scramjet_line_view = { short_balance = 1 } })
		assert.is_true(window.step() > 0)
	end)

	it("follows a switch and SJ's options while the window is open", function()
		only(settings.LINE_COLUMNS, { scramjet_line_view = {} })
		local instance = mounted()
		local params = { toolParam = {} }
		local node = instance.render(params)
		assert.equals("BoxLayout", node.kind)
		assert.equals("game", node.children[1].kind)
		assert.equals(params, calls[1])
		assert.equals("lms-room-20", class_of(instance))
		instance.step()
		assert.is_false(instance.dirty) -- nothing changed: not drawn again

		for _i, column in ipairs({ "health", "trend", "line_load", "waiting" }) do settings.set(column, false) end
		instance.step()
		assert.is_true(instance.dirty)
		instance.render(params)
		assert.equals("lms-room-0", class_of(instance))

		-- SJ's balance goes off: ours shows, once SJ's options are read again
		mock.state.params.scramjet_line_view.short_balance = 1
		clock = clock + 3
		instance.step()
		assert.is_true(instance.dirty)
		instance.render(params)
		assert.is_true(class_of(instance) ~= "lms-room-0")
	end)

	it("with the panels on carries their class, and is drawn anew when a section moves", function()
		local panels = load_mod("panels")
		local structure = ""
		panels.structure = function() return structure end
		panels.window_class = function() return structure ~= "" and ", lms-panels" or "" end
		local instance = mounted()
		local params = { toolParam = {} }
		instance.render(params)
		instance.render(params)
		assert.equals(params, calls[2])
		calls = { calls[1] }
		local plain = instance.internals.setStyleClasses[1]
		assert.is_nil(plain:find("lms-panels", 1, true))
		structure = "on vehicles"
		instance.step()
		assert.is_true(instance.dirty)
		instance.render(params)
		assert.equals(plain .. ", lms-panels", instance.internals.setStyleClasses[1])
		assert.is_true(calls[2] ~= params) -- or the game could keep the old drawing
		assert.same(params, calls[2])
		structure = ""
		instance.step()
		instance.render(params)
		assert.equals(plain, instance.internals.setStyleClasses[1])
	end)

	it("sizes the picture in the vehicle rows with it", function()
		only(settings.LINE_COLUMNS)
		local instance = mounted()
		instance.render({})
		assert.equals("240", picture_of(instance))
		only({})
		instance.step()
		instance.render({})
		assert.equals("90", picture_of(instance))
		settings.set("load", false)
		instance.step()
		instance.render({})
		assert.is_true(tonumber(picture_of(instance)) > 90) -- the room of the hidden column
		for _i, column in ipairs(settings.VEHICLE_COLUMNS) do settings.set(column, false) end
		instance.step()
		instance.render({})
		assert.equals("game", picture_of(instance))
		settings.disable(function() return "" end)
		instance.step()
		instance.render({})
		assert.equals("80", picture_of(instance))
	end)

	it("gives the picture's column the width of its content beside SJ, which sizes the window itself", function()
		only({}, { scramjet_line_view = {} })
		local instance = mounted()
		instance.render({})
		assert.equals("lms-room-0", class_of(instance)) -- no room for line columns
		assert.equals("170", picture_of(instance))
		assert.is_truthy(instance.internals.setStyleClasses[1]:find("lms-cell-330", 1, true))
		assert.is_truthy(instance.internals.setStyleClasses[1]:find("lms-fit", 1, true))
		settings.set("age", false)
		instance.step()
		instance.render({})
		assert.equals("170", picture_of(instance)) -- the room of the hidden column goes back to SJ's columns
		assert.is_nil(instance.internals.setStyleClasses[1]:find("lms-cell-330", 1, true))
		for _i, column in ipairs(settings.VEHICLE_COLUMNS) do settings.set(column, false) end
		instance.step()
		instance.render({})
		assert.equals("game", picture_of(instance))
	end)

	it("follows the text size", function()
		only({ "health" })
		local instance = mounted()
		instance.render({})
		local large = class_of(instance)
		scale = SMALL
		instance.step()
		instance.render({})
		assert.is_true(large ~= nil and class_of(instance) == "lms-room-" .. window.step())
	end)

	it("draws an earlier mod's window inside, and the game's when that one fails", function()
		local fails = false
		_react.recipeReplace[ID] = function() if fails then error("boom") end return { kind = "other" } end
		local instance = mounted()
		assert.equals("other", instance.render({}).children[1].kind)
		fails = true
		assert.equals("game", instance.render({}).children[1].kind)
		assert.equals(1, #LOG)
	end)

	it("leaves the window alone when the game's recipe is not found", function()
		_react.originalRecipeFn = {}
		replacement = nil
		window.install({ ReplaceRecipe = function(_recipe, fn) replacement = fn end })
		assert.is_nil(replacement)
		assert.equals(1, #LOG)
	end)

	it("keeps the width for every column when the figures can't be read", function()
		local instance = mounted()
		settings.available = function() error("boom") end
		instance.render({})
		assert.equals("lms-room-20", class_of(instance))
	end)
end)
