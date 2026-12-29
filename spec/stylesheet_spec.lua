-- The stylesheet selects this mod's own recipe and classes, plus a fixed list of the game's own
-- elements in the Line Manager window (agreed exception, 2026-11-29).
local GAME_RULES = {
	["#menu.management R::ManagerWindowContent"] = true,
	["#menu.management R::LineAndDepotListEntry Button!row"] = true,
	["#menu.management !alv-wide-pad"] = true, -- SJ Line Manager UI's
	["#menu.management R::LineAndDepotListEntry Button!name"] = true,
	["#menu.management R::VehicleManager R::ToggleSelectVehicle"] = true,
	["#menu.management R::VehicleManager R::VehicleLineSmall"] = true,
	["#menu.management R::VehicleManager R::VehicleName"] = true,
	["#menu.management R::VehicleManager R::VehicleIcon"] = true,
	["#menu.management R::VehicleManager R::VehicleIcon Button!icon"] = true,
	["#menu.management R::VehicleManager R::VehicleIcon R::VehicleWidget ScrollArea!vehicle-list"] = true,
}

local function load_rules(file)
	mock.reset()
	api.gui = { genericRep = {
		find = function() return 1 end,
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
			-- the same elements under the class for the columns shown (window.lua)
			stripped = stripped:gsub("^(#menu%.management )R::LmsManagerWindow!lms%-room%-%d+ ", "%1")
			stripped = stripped:gsub("^(#menu%.management )R::LmsManagerWindow!lms%-picture%-%w+ ", "%1")
			if not GAME_RULES[stripped] then
				assert.is_truthy(stripped:find("^R::Lms%a+ "), rule[1])
				assert.is_truthy(stripped:find("!lms%-"), rule[1])
			end
		end
	end)
	it("let the window and the rows grow, as SJ Line Manager UI needs", function()
		local set = {}
		for _i, rule in ipairs(load_rules()) do set[rule[1]] = rule[2] end
		local content = set["#menu.management R::ManagerWindowContent"]
		assert.same({ 802, -1 }, content.minSize)
		assert.same({ 1016, 894 }, content.maxSize)
		local row = set["#menu.management R::LineAndDepotListEntry Button!row"]
		assert.same({ -1, -1 }, row.size)
		assert.same({ 792, -1 }, row.minSize)
		assert.same({ 612, 1 }, set["#menu.management !alv-wide-pad"].size)
	end)
	it("narrow them while columns are hidden, down to the game's and SJ's own widths", function()
		local set = {}
		for _i, rule in ipairs(load_rules()) do set[rule[1]] = rule[2] end
		local room = "#menu.management R::LmsManagerWindow!lms-room-"
		assert.same({ 500, -1 }, set[room .. "0 R::ManagerWindowContent"].minSize)
		assert.same({ 490, -1 }, set[room .. "0 R::LineAndDepotListEntry Button!row"].minSize)
		assert.same({ 410, 1 }, set[room .. "0 !alv-wide-pad"].size)
		assert.same({ 427, 1 }, set["!font-medium " .. room .. "0 !alv-wide-pad"].size)
		assert.same({ 448, 1 }, set["!font-large " .. room .. "0 !alv-wide-pad"].size)
		-- each step a little wider, and never as wide as with every column
		for step = 1, 19 do
			for _i, rule in ipairs({ { "R::ManagerWindowContent", "minSize", 802 },
				{ "R::LineAndDepotListEntry Button!row", "minSize", 792 }, { "!alv-wide-pad", "size", 612 } }) do
				for _j, font in ipairs(rule[3] == 612 and { "", "!font-medium ", "!font-large " } or { "" }) do
					local before = set[font .. room .. (step - 1) .. " " .. rule[1]][rule[2]][1]
					local width = set[font .. room .. step .. " " .. rule[1]][rule[2]][1]
					assert.is_true(before < width and width < rule[3], font .. rule[1] .. " " .. step)
				end
			end
		end
		assert.is_nil(set[room .. "20 R::ManagerWindowContent"]) -- the rules without a class
	end)
	it("give the train picture the room the window has", function()
		local set = {}
		for _i, rule in ipairs(load_rules()) do set[rule[1]] = rule[2] end
		local function picture(class)
			local icon = "#menu.management R::LmsManagerWindow!lms-picture-" .. class .. " R::VehicleManager R::VehicleIcon"
			assert.same(set[icon].size, set[icon].maxSize) -- SJ Line Manager UI caps the cell
			return set[icon .. " R::VehicleWidget ScrollArea!vehicle-list"].size[1], set[icon].size[1],
				set[icon .. " Button!icon"].maxSize[1]
		end
		assert.same({ 90, 240, 180 }, { picture("90") }) -- the game's window
		assert.same({ 240, 390, 260 }, { picture("240") }) -- every line column
		assert.same({ 80, 240, 180 }, { picture("80") }) -- another mod's rows
		assert.same({ -1, 240, 180 }, { picture("game") }) -- every vehicle column off
		local widths = load_mod("column_widths")
		for step = 0, 20 do
			local strip, cell = picture(tostring(widths.picture(step)))
			assert.equals(150, cell - strip) -- the same room for the figures
			assert.is_true(cell - 240 <= widths.wider(step)) -- no more than the window gained
		end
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
