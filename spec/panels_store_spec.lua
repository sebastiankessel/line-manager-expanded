-- Where the layout of the panels is kept (panels_store.lua), and its settings (panels_settings.lua).
local store, files, writes, loads

local function start(own, others)
	local params = others or {}
	params[MOD_ID] = own or {}
	mock.mod_params(params)
	unload_mod()
	store = load_mod("panels_store")
end

describe("the kept layout of the panels", function()
	before_each(function()
		mock.reset()
		files, writes, loads = { another_mod = {} }, 0, 0
		app = { -- luacheck: ignore 111
			getAllUserdata = function(dir)
				assert.equals("mod_presets", dir)
				local names = {}
				for name in pairs(files) do names[#names + 1] = name .. ".lua" end
				return names
			end,
			loadUserdata = function(_dir, name) loads = loads + 1; return assert(files[name], "no file " .. name) end,
			saveUserdata = function(dir, name, value)
				assert.equals("mod_presets", dir)
				assert.equals(MOD_ID, name)
				files[name], writes = load_mod("panels_state").clean(value), writes + 1
				files[name].params = value.params
			end,
		}
	end)
	after_each(function() app = nil end) -- luacheck: ignore 111

	it("reads no missing file and writes nothing unasked", function()
		start()
		assert.is_true(store.state().on)
		assert.equals(0, loads)
		assert.equals(0, writes)
		assert.equals(0, #LOG)
	end)

	it("comes back in the next game, also in another save", function()
		start()
		store.change(function(state) state.on, state.stops = true, true end)
		assert.equals(1, writes)
		start()
		assert.is_true(store.state().on and store.state().stops)
		assert.equals(1, writes)
	end)

	it("writes a drag once, at its end", function()
		start()
		for i = 1, 50 do store.live(function(state) state.mine, state.height = true, 800 + i end) end
		assert.equals(0, writes)
		assert.equals(50, store.revision())
		store.keep()
		assert.equals(1, writes)
		assert.equals(850, files[MOD_ID].height)
	end)

	it("an off in the file or in the mod list stays", function()
		start()
		store.change(function(state) state.on = false end)
		start()
		assert.is_false(store.state().on)
		files = {}
		start({ lms_panels = 2 })
		assert.is_false(store.state().on)
	end)

	it("a broken file means the defaults", function()
		files[MOD_ID] = "broken"
		start()
		assert.same(load_mod("panels_state").new(), store.state())
		assert.equals(1, #LOG)
	end)

	it("keeps an existing file when the folder can't be listed", function()
		app.getAllUserdata = function() error("no") end
		start()
		store.change(function(state) state.on = true end)
		assert.equals(0, writes)
		assert.is_true(store.state().on)
	end)

	it("the file wins, unless the mod list's value changed since", function()
		start({ lms_panels = 3, lms_panel_vehicles = 1, lms_panel_stops = 1 })
		assert.is_true(store.state().on)
		assert.equals(1, writes)
		store.change(function(state) state.on = false end)
		start({ lms_panels = 3, lms_panel_vehicles = 1, lms_panel_stops = 1 })
		assert.is_false(store.state().on)
		start({ lms_panels = 3, lms_panel_vehicles = 3, lms_panel_stops = 1 })
		assert.is_true(store.state().vehicles)
		assert.is_false(store.state().on)
	end)

	it("without readable params the file is used as it is", function()
		start({ lms_panels = 3 })
		store.state()
		mock.mod_params(false)
		unload_mod()
		store = load_mod("panels_store")
		assert.is_true(store.state().on)
		assert.equals(1, writes)
	end)

	it("sees Resizable Line Manager, and says so once", function()
		start()
		assert.is_false(store.blocked())
		assert.is_nil(load_mod("panels_settings").note())
		start({}, { hary_resizable_line_manager = {} })
		assert.is_true(store.blocked())
		assert.is_truthy(load_mod("panels_settings").note():find("Resizable Line Manager", 1, true))
		assert.equals(1, #LOG)
	end)

	it("every setting has its texts, and a set is kept", function()
		start()
		local list = load_mod("panels_settings").list()
		assert.equals(5, #list)
		for i, setting in ipairs(list) do
			assert.is_true(#setting.name > 0 and #setting.help > 0 and #setting.description > 0)
			assert.equals(2, #setting.options)
			local value = setting.get()
			setting.set(value) -- no change: nothing to write
			assert.equals(i - 1, writes)
			setting.set(not value)
			assert.equals(not value, setting.get())
			assert.equals(i, writes)
		end
	end)

	it("mod.json has the three params, whose first value changes nothing", function()
		local json = read_file("src/kesso247_line_manager_stats/mod.json")
		local last = json:find('"lms_age"', 1, true)
		for _i, key in ipairs({ "lms_panels", "lms_panel_vehicles", "lms_panel_stops" }) do
			local at = json:find('"' .. key .. '"', 1, true)
			assert.is_true(at ~= nil and at > last, key)
			assert.equals("Don't change", json:sub(at):match('"values"%s*:%s*%[%s*"([^"]+)"'))
			assert.equals("0", json:sub(at):match('"defaultIndex"%s*:%s*(%d)'))
			last = at
		end
	end)
end)
