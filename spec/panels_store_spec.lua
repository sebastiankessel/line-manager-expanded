-- Where the layout of the panels is kept (panels_store.lua), and its settings (panels_settings.lua).
local store, files, writes, loads

--- A new game or a loaded one: `save` is its GUI save data, a table that lives on between two starts.
local function start(own, others, save)
	local params = others or {}
	params[MOD_ID] = own or {}
	mock.mod_params(params)
	mock.state.gui_save = save or {}
	unload_mod()
	store = load_mod("panels_store")
	local settings = load_mod("settings") -- as the button does on the game step
	settings.load()
	store.take_params()
	settings.step()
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

	it("a missing folder means that there is no file yet, and one can be written", function()
		for _i, list in ipairs({ function() return nil end, function() error("no folder") end }) do
			files, writes, LOG = {}, 0, {}
			app.getAllUserdata = list
			start()
			assert.same(load_mod("panels_state").new(), store.state())
			store.change(function(state) state.stops = true end)
			assert.equals(1, writes)
			assert.equals(0, #LOG)
		end
	end)

	it("still reads the file when the folder can't be listed", function()
		files[MOD_ID] = { on = true, stops = true, mine = true, height = 900 }
		app.getAllUserdata = function() error("no") end
		start()
		assert.is_true(store.state().stops)
		store.change(function(state) state.vehicles = true end)
		assert.equals(900, files[MOD_ID].height)
	end)

	it("a value of the mod list counts once in a savegame, and again when it was changed for it", function()
		local first, second = {}, {}
		start({ lms_panels = 1, lms_panel_vehicles = 3, lms_panel_stops = 1 }, nil, first)
		assert.is_true(store.state().vehicles)
		assert.equals(1, writes)
		store.change(function(state) state.vehicles = false end)
		start({ lms_panels = 1, lms_panel_vehicles = 1, lms_panel_stops = 1 }, nil, second) -- another save
		assert.is_false(store.state().vehicles)
		start({ lms_panels = 1, lms_panel_vehicles = 3, lms_panel_stops = 1 }, nil, first) -- and back
		assert.is_false(store.state().vehicles)
		assert.equals(2, writes)
		start({ lms_panels = 2, lms_panel_vehicles = 3, lms_panel_stops = 1 }, nil, first) -- edited
		assert.is_false(store.state().on)
		assert.is_false(store.state().vehicles)
	end)

	it("a save without values of its own keeps nothing, and the switches of the columns stay", function()
		local save = {}
		start({ lms_panels = 1 }, nil, save)
		assert.same({}, save)
		save[MOD_ID] = { switchesVersion = "1", switches = "age=2" }
		start({ lms_panels = 3 }, nil, save)
		assert.equals("age=2", save[MOD_ID].switches)
		local settings = load_mod("settings")
		settings.set("cargo", false)
		settings.step()
		assert.equals("cargo=2;age=2", save[MOD_ID].switches)
		writes = 0
		start({ lms_panels = 3 }, nil, save)
		assert.equals(0, writes) -- seen before
	end)

	it("the values wait for the save, and count for nothing when it can't be read", function()
		mock.mod_params({ [MOD_ID] = { lms_panels = 2 } })
		unload_mod()
		store = load_mod("panels_store")
		store.take_params()
		assert.is_true(store.state().on)
		load_mod("settings").load()
		store.take_params()
		assert.is_false(store.state().on)
		files, mock.state.gui_save_error = {}, true
		start({ lms_panels = 2 })
		assert.is_true(store.state().on)
	end)

	it("a section that goes to the side opens the side panel, from the settings and from the mod list", function()
		start()
		store.change(function(state) state.open = false end)
		for _i, setting in ipairs(load_mod("panels_settings").list()) do
			if setting.key == "panel_vehicles" then setting.set(true) end
		end
		assert.is_true(store.state().vehicles and store.state().open)
		store.change(function(state) state.open = false end)
		start({ lms_panel_stops = 3 })
		assert.is_true(store.state().stops and store.state().open)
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
