-- Every rule of the mod's stylesheets selects this mod's own recipe or classes.
describe("stylesheets", function()
	it("select only R::Lme recipes and lme- classes", function()
		mock.reset()
		api.gui = { genericRep = {
			find = function() return 1 end,
			get = function() return { data = { NeutralMedium = { 0.5, 0.5, 0.5, 1 } } } end,
		} }
		local rules = {}
		GAME_MODULES = { ["::/gui/main/stylesheetutil.lua"] = {
			makeAdder = function(result) return function(selector, props) result[#result + 1] = selector; rules[#rules + 1] = selector end end,
		} }
		unload_mod()
		local env = setmetatable({}, { __index = _G })
		local chunk = load(read_file("src/" .. MOD_ID .. "/content/line_manager_expanded/gui/rows.css.lua"),
			"@rows.css.lua", "t", env)
		chunk()
		env.data()
		assert.is_true(#rules > 10)
		for _i, selector in ipairs(rules) do
			local stripped = selector:gsub("!font%-%a+ ", "")
			assert.is_truthy(stripped:find("^R::Lme%a+ "), selector)
			assert.is_truthy(stripped:find("!lme%-"), selector)
		end
	end)
end)
