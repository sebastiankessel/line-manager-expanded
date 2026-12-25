-- The stylesheet selects this mod's own recipe and classes, plus a fixed list of the game's own
-- elements in the Line Manager window (agreed exception, 2026-11-29).
local GAME_RULES = {
	["#menu.management R::ManagerWindowContent"] = true,
	["#menu.management R::LineAndDepotListEntry Button!row"] = true,
	["#menu.management R::LineAndDepotListEntry Button!name"] = true,
	["#menu.management R::VehicleManager R::ToggleSelectVehicle"] = true,
	["#menu.management R::VehicleManager R::VehicleLineSmall"] = true,
	["#menu.management R::VehicleManager R::VehicleName"] = true,
	["#menu.management R::VehicleManager R::VehicleIcon R::VehicleWidget ScrollArea!vehicle-list"] = true,
}

local function load_rules(file, find)
	mock.reset()
	api.gui = { genericRep = {
		find = find or function(name) return name:find("^::") and 1 or -1 end,
		get = function() return { data = { NeutralMedium = { 0.5, 0.5, 0.5, 1 } } } end,
	} }
	local rules = {}
	GAME_MODULES = { ["::/gui/main/stylesheetutil.lua"] = {
		makeAdder = function() return function(selector, props) rules[#rules + 1] = { selector, props } end end,
	} }
	unload_mod()
	local env = setmetatable({}, { __index = _G })
	load(read_file("src/" .. MOD_ID .. "/content/line_manager_stats/gui/" .. (file or "rows.css.lua")), "@" .. (file or "rows.css.lua"), "t", env)()
	env.data()
	return rules
end

describe("stylesheets", function()
	it("select only R::Lms recipes and lms- classes, or the agreed game elements", function()
		local rules = load_rules()
		assert.is_true(#rules > 10)
		for _i, rule in ipairs(rules) do
			local stripped = rule[1]:gsub("^!font%-%a+ ", "")
			if not GAME_RULES[stripped] then
				assert.is_truthy(stripped:find("^R::Lms%a+ "), rule[1])
				assert.is_truthy(stripped:find("!lms%-"), rule[1])
			end
		end
	end)
	it("leave the window and row widths to SJ Line Manager UI when it is there", function()
		local function selectors(find)
			local set = {}
			for _i, rule in ipairs(load_rules(nil, find)) do set[rule[1]] = rule[2] end
			return set
		end
		local alone, beside = selectors(), selectors(function() return 1 end)
		for _i, name in ipairs({ "R::ManagerWindowContent", "R::LineAndDepotListEntry Button!row", "R::LineAndDepotListEntry Button!name" }) do
			assert.is_truthy(alone["#menu.management " .. name])
			assert.is_nil(beside["#menu.management " .. name])
		end
		assert.is_nil(alone["#menu.management !alv-wide-pad"])
		assert.same({ 590, 1 }, beside["#menu.management !alv-wide-pad"].size)
		assert.is_truthy(selectors(function(name) if not name:find("^::") then error("no such resource") end return 1 end)
			["#menu.management R::ManagerWindowContent"])
	end)
	it("gives the cargo column a fixed width", function()
		for _i, rule in ipairs(load_rules()) do
			if rule[1] == "R::LmsRowInfo BoxLayout!lms-cargo-icons" then
				assert.same({ 52, -1 }, rule[2].size)
				return
			end
		end
		error("no cargo column rule")
	end)
	it("the settings button and window style only themselves", function()
		local rules = load_rules("settings.css.lua")
		assert.is_true(#rules >= 5)
		for _i, rule in ipairs(rules) do
			assert.is_truthy(rule[1]:find("^%a*!lms%-") or rule[1] == "Window#kesso247-lms-settings", rule[1])
		end
	end)
end)
