local install
local ids, widget, other_recipe, installs, rapi

local function call_as(mod, recipe, replacement)
	local caller = load("local rapi, recipe, replacement = ...; rapi.ReplaceRecipe(recipe, replacement)",
		"@" .. mod .. "::/gui/x.script.lua")
	caller(rapi, recipe, replacement)
end

local function count(pattern)
	local n = 0
	for _i, line in ipairs(LOG) do if line:find(pattern, 1, true) then n = n + 1 end end
	return n
end

describe("install", function()
	before_each(function()
		mock.reset()
		widget, other_recipe = function() end, function() end
		ids = { [widget] = 106, [other_recipe] = 110 }
		_react = { recipeReplace = {} } -- luacheck: ignore 111
		GAME_MODULES = {
			["::/gui/main/react.lua"] = { GetRecipeId = function(r) return ids[r] end },
			["::/gui/line_vehicle_mgmt/line_react_util.tl"] = { ManagerNotificationWidget = widget },
		}
		mock.generic(5, "ui_overhaul_1::/a.res")
		mock.generic(9, MOD_ID .. "::/line_manager_stats/gui/install_early.res")
		mock.generic(12, "other_mod::/c.res")
		unload_mod()
		installs = 0
		package.loaded[MOD_ID .. "::/line_manager_stats/gui/rows.lua"] = {
			install = function(api_table) installs = installs + 1; assert(api_table == rapi) end,
		}
		install = load_mod("install")
		rapi = { ReplaceRecipe = function(recipe, replacement) _react.recipeReplace[ids[recipe]] = replacement end }
	end)

	it("(a) installs when no other mod replaced the widget", function()
		install.early(rapi)
		install.late(rapi)
		assert.equals(1, installs)
		assert.equals(0, #LOG)
	end)

	it("(b) steps back for a mod that comes first", function()
		install.early(rapi)
		call_as("ui_overhaul_1", widget, function() end)
		install.late(rapi)
		assert.equals(0, installs)
		assert.equals(1, count("ui_overhaul_1 comes first in the mod list and changes the same rows; its version is used"))
		assert.equals("[kesso247_line_manager_stats] ", LOG[1]:sub(1, 30))
	end)

	it("(c) installs over a mod that comes later", function()
		install.early(rapi)
		call_as("other_mod", widget, function() end)
		install.late(rapi)
		assert.equals(1, installs)
		assert.equals(0, #LOG)
	end)

	it("(d) installs and logs when the widget was replaced by an unknown mod", function()
		install.early(rapi)
		_react.recipeReplace[106] = function() end
		install.late(rapi)
		assert.equals(1, installs)
		assert.equals(1, count("the rows were changed by an unknown mod; this mod's columns are used"))
	end)

	it("(e) installs nothing when all columns are off", function()
		local p = {}
		for _i, c in ipairs({ "cargo", "vehicles", "aging", "balance", "line_load", "load", "condition", "age" }) do p["lms_" .. c] = 2 end
		mock.mod_params({ [MOD_ID] = p })
		install.early(rapi)
		install.late(rapi)
		assert.equals(0, installs)
		assert.equals(1, count("all columns off"))
	end)

	it("(f) installs and logs once when the mod list cannot be read", function()
		mock.state.generic_error = true
		install.early(rapi)
		call_as("ui_overhaul_1", widget, function() end)
		install.late(rapi)
		assert.equals(1, installs)
		assert.equals(1, #LOG)
		assert.equals(1, count("could not check the mod list order"))
	end)

	it("(g) forwards every call to the game's ReplaceRecipe", function()
		local a, b = function() end, function() end
		install.early(rapi)
		call_as("other_mod", widget, a)
		call_as("other_mod", other_recipe, b)
		assert.equals(a, _react.recipeReplace[106])
		assert.equals(b, _react.recipeReplace[110])
	end)

	it("records only the widget's replacers, not other recipes", function()
		install.early(rapi)
		call_as("ui_overhaul_1", other_recipe, function() end)
		install.late(rapi)
		assert.equals(1, installs)
		assert.same({}, install.replacers)
	end)

	it("installs and logs when a replacer's position is unknown", function()
		install.early(rapi)
		call_as("mystery_mod", widget, function() end)
		install.late(rapi)
		assert.equals(1, installs)
		assert.equals(1, count("mystery_mod"))
	end)

	it("does not record its own replacement", function()
		package.loaded[MOD_ID .. "::/line_manager_stats/gui/rows.lua"].install = function(api_table)
			installs = installs + 1
			api_table.ReplaceRecipe(widget, function() end)
		end
		install.early(rapi)
		install.late(rapi)
		assert.equals(1, installs)
		assert.same({}, install.replacers)
	end)

	it("stays off the stack, so a mod wrapping ReplaceRecipe before us sees the real caller", function()
		-- UI Overhaul wraps ReplaceRecipe before us (order -1e9) and names the caller from the first
		-- frame of another mod on the stack (observed in game: it blamed this mod for other mods' calls)
		local seen = {}
		local outer = load([[
			local seen, base = ...
			return function(recipe, replacement)
				for level = 2, 40 do
					local info = debug.getinfo(level, "S")
					if not info then break end
					local mod = info.source:gsub("^@", ""):match("^([%w_]*)::/")
					if mod and mod ~= "" and mod ~= "ui_overhaul_1" then seen[#seen + 1] = mod break end
				end
				base(recipe, replacement)
			end
		]], "@ui_overhaul_1::/ui_overhaul/gui/priority.lua")(seen, rapi.ReplaceRecipe)
		rapi.ReplaceRecipe = outer
		install.early(rapi)
		call_as("other_mod", other_recipe, function() end)
		install.late(rapi)
		assert.same({ "other_mod" }, seen)
	end)

	it("puts back the first-listed mod's version when a later mod replaced the widget too", function()
		local first_fn, later_fn = function() end, function() end
		install.early(rapi)
		call_as("ui_overhaul_1", widget, first_fn) -- position 5, before us (9)
		call_as("other_mod", widget, later_fn) -- position 12, after us
		install.late(rapi)
		assert.equals(0, installs)
		assert.equals(first_fn, _react.recipeReplace[106])
		assert.equals(1, count("ui_overhaul_1 comes first in the mod list and changes the same rows; its version is used"))
	end)

	it("treats a replacer it could not identify as unknown", function()
		install.early(rapi)
		rapi.ReplaceRecipe(widget, function() end) -- no mod frame on the stack
		install.late(rapi)
		assert.equals(1, installs)
		assert.equals(1, count("the rows were changed by an unknown mod; this mod's columns are used"))
		assert.equals(0, count("could not place ?"))
	end)

	it("installs when rows.install is reached even if the wrapper failed", function()
		install.early({}) -- no ReplaceRecipe to wrap
		install.late(rapi)
		assert.equals(1, installs)
	end)

	describe("with Mod Settings", function()
		local function all_off()
			local p = {}
			for _i, c in ipairs({ "cargo", "vehicles", "aging", "balance", "line_load", "load", "condition", "age" }) do p["lms_" .. c] = 2 end
			return p
		end

		local function hub()
			return GAME_MODULES["::/gui/main/react.lua"].tuataraModSettings
		end

		it("hands it the switches and installs", function()
			mock.mod_params({ tuatara_mod_settings = { settingsButton = 2 } })
			install.early(rapi)
			install.late(rapi)
			assert.equals(1, installs)
			assert.is_truthy(hub().pages[MOD_ID])
			assert.is_true(hub().pages[MOD_ID].settings[1].available())
		end)

		it("installs even with every column off in the Settings, so they can be switched on", function()
			mock.mod_params({ [MOD_ID] = all_off(), tuatara_mod_settings = {} })
			install.early(rapi)
			install.late(rapi)
			assert.equals(1, installs)
			assert.equals(0, count("all columns off"))
		end)

		it("greys the switches out when a mod that comes first keeps the rows", function()
			mock.mod_params({ tuatara_mod_settings = { settingsButton = 2 } })
			install.early(rapi)
			call_as("ui_overhaul_1", widget, function() end)
			install.late(rapi)
			assert.equals(0, installs)
			local s = hub().pages[MOD_ID].settings[1]
			assert.is_false(s.available())
			assert.is_truthy(s.unavailableReason():find("higher in the mod list", 1, true))
		end)

		it("greys the switches out when the install fails", function()
			mock.mod_params({ tuatara_mod_settings = { settingsButton = 2 } })
			package.loaded[MOD_ID .. "::/line_manager_stats/gui/rows.lua"] = { install = function() error("nope") end }
			install.early(rapi)
			install.late(rapi)
			local s = hub().pages[MOD_ID].settings[1]
			assert.is_false(s.available())
			assert.is_truthy(s.unavailableReason():find("game log", 1, true))
		end)

		it("installs nothing with every column off when the page could not be handed over", function()
			mock.mod_params({ [MOD_ID] = all_off(), tuatara_mod_settings = {} })
			GAME_MODULES["::/gui/main/react.lua"].tuataraModSettings = { apiVersion = 2, pages = {} }
			install.early(rapi)
			install.late(rapi)
			assert.equals(0, installs)
			assert.equals(1, count("all columns off"))
		end)

		it("hands nothing over without Mod Settings", function()
			install.early(rapi)
			install.late(rapi)
			assert.is_nil(hub())
		end)
	end)
end)
