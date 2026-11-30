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
		mock.generic(9, MOD_ID .. "::/line_manager_expanded/gui/install_early.res")
		mock.generic(12, "other_mod::/c.res")
		unload_mod()
		installs = 0
		package.loaded[MOD_ID .. "::/line_manager_expanded/gui/rows.lua"] = {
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
		assert.equals("[line_manager_expanded] ", LOG[1]:sub(1, 24))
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
		for _i, c in ipairs({ "cargo", "vehicles", "balance", "load", "condition", "age" }) do p["lme_" .. c] = 2 end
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
		package.loaded[MOD_ID .. "::/line_manager_expanded/gui/rows.lua"].install = function(api_table)
			installs = installs + 1
			api_table.ReplaceRecipe(widget, function() end)
		end
		install.early(rapi)
		install.late(rapi)
		assert.equals(1, installs)
		assert.same({}, install.replacers)
	end)

	it("installs when rows.install is reached even if the wrapper failed", function()
		install.early({}) -- no ReplaceRecipe to wrap
		install.late(rapi)
		assert.equals(1, installs)
	end)
end)
