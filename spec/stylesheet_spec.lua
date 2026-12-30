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
	["#menu.management R::VehicleManager R::VehicleIcon Button!icon R::VehicleWidget"] = true,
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
			stripped = stripped:gsub("^(#menu%.management )R::LmsManagerWindow!lms%-%a+%-%w+ ", "%1")
			stripped = stripped:gsub("^(#menu%.management )R::LmsManagerWindow!lms%-fit!lms%-%a+%-%w+ ", "%1")
			stripped = stripped:gsub("^#menu%.management R::LmsManagerWindow!lms%-fit (R::LmsRowInfo )", "%1")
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
	it("have a rule for every width of the train picture and its cell", function()
		local set = {}
		for _i, rule in ipairs(load_rules()) do set[rule[1]] = rule[2] end
		local widths = load_mod("column_widths")
		local function under(class) return "#menu.management R::LmsManagerWindow!" .. class .. " R::VehicleManager R::VehicleIcon" end
		local function picture(width)
			local icon = under(widths.picture_class(width))
			local area, button = set[icon .. " R::VehicleWidget ScrollArea!vehicle-list"], set[icon .. " Button!icon"]
			assert.same({ -1, -1 }, area.size) -- as wide as the train, at the left: the wagon count stays on the wagon
			assert.same({ 0, -1 }, area.gravity)
			assert.same({ 0, 0.5 }, set[icon .. " Button!icon R::VehicleWidget"].gravity)
			return { area.maxSize[1], button.size[1], button.maxSize[1] }
		end
		assert.same({ 80, 86, 86 }, picture(80)) -- another mod's rows
		assert.same({ 90, 96, 96 }, picture(90))
		assert.same({ 240, 246, 246 }, picture(240))
		assert.same({ -1, -1, 180 }, picture()) -- every vehicle column off: the game's
		for _i, size in ipairs(widths.SIZES) do
			for _j, hidden in ipairs({ {}, { "load" }, { "condition" }, { "age" }, { "load", "condition" }, { "load", "age" },
				{ "condition", "age" } }) do
				local beside_sj = widths.picture_cell_sj(hidden, size)
				assert.is_truthy(set[under(widths.cell_class(beside_sj))])
				assert.is_true(beside_sj >= 240 and beside_sj <= 330)
				for step = 0, 20 do
					local width, cell = widths.picture(step, hidden, size), widths.picture_cell(step)
					assert.equals(width, picture(width)[1])
					local rule = set[under(widths.cell_class(cell))]
					assert.same({ cell, -1 }, rule.size)
					assert.same({ cell, -1 }, rule.maxSize) -- SJ Line Manager UI caps the cell
					assert.is_true(cell - 240 <= widths.wider(step)) -- no more than the window gained
				end
			end
		end
	end)
	it("let the picture's column follow its content beside SJ, with the same widths as the most", function()
		local set = {}
		for _i, rule in ipairs(load_rules()) do set[rule[1]] = rule[2] end
		local widths = load_mod("column_widths")
		local fit = "#menu.management R::LmsManagerWindow!lms-fit"
		local icon = " R::VehicleManager R::VehicleIcon"
		for _i, size in ipairs(widths.SIZES) do
			for _j, hidden in ipairs({ {}, { "load" }, { "condition" }, { "age" }, { "load", "condition", "age" } }) do
				local rule = set[fit .. "!" .. widths.cell_class(widths.picture_cell_sj(hidden, size)) .. icon]
				assert.same({ -1, -1 }, rule.size)
				assert.same({ -1, -1 }, rule.gravity) -- fills its column, so the game's gap takes the rest
				assert.is_nil(rule.maxSize)
			end
			-- every age as wide as the longest, or the figures before it would not line up
			local font = size == "small" and "" or "!font-" .. size .. " "
			assert.same(set[font .. "R::LmsRowInfo TextView!lms-age"].minSize, set[font .. fit .. " R::LmsRowInfo TextView!lms-age-short"].minSize)
		end
		local button = set[fit .. "!" .. widths.picture_class(widths.PICTURE_SJ) .. icon .. " Button!icon"]
		assert.same({ -1, -1 }, button.size)
		assert.is_nil(button.maxSize)
	end)
	it("give the picture the room of the hidden vehicle columns", function()
		local widths = load_mod("column_widths")
		assert.equals(90, widths.picture(0, {}, "small"))
		assert.equals(140, widths.picture(0, { "age" }, "small"))
		assert.equals(190, widths.picture(0, { "load", "age" }, "small"))
		assert.equals(240, widths.picture(20, {}, "small"))
		assert.equals(240, widths.picture(20, { "load", "age" }, "large")) -- never more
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
	it("the panels' rules apply only while the panels are drawn", function()
		local rules = load_rules("panels.css.lua")
		assert.is_true(#rules >= 10)
		for _i, rule in ipairs(rules) do
			for part in (rule[1] .. ","):gmatch("%s*(.-),") do
				assert.is_truthy(part:find("^#menu%.management R::LmsManagerWindow!lms%-panels[ !]") or part:find("^R::LmsPanels"), part)
			end
		end
	end)
	it("the settings button and window style only themselves", function()
		local rules = load_rules("settings.css.lua")
		assert.is_true(#rules >= 5)
		for _i, rule in ipairs(rules) do
			assert.is_truthy(rule[1]:find("^%a*!lms%-") or rule[1] == "Window#kesso247-lms-settings", rule[1])
		end
	end)
end)
