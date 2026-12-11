local settings

describe("settings", function()
	before_each(function()
		mock.reset()
		unload_mod()
		settings = load_mod("settings")
		settings.reset()
	end)
	it("defaults every column to on without params", function()
		mock.mod_params(nil)
		for _i, c in ipairs(settings.COLUMNS) do assert.is_true(settings.enabled(c)) end
	end)
	it("defaults every column to on when params cannot be read", function()
		mock.mod_params(false)
		for _i, c in ipairs(settings.COLUMNS) do assert.is_true(settings.enabled(c)) end
	end)
	it("reads Off as 2", function()
		mock.mod_params({ kesso247_line_manager_stats = { lms_balance = 2, lms_cargo = 1 } })
		assert.is_false(settings.enabled("balance"))
		assert.is_true(settings.enabled("cargo"))
	end)
	it("treats unknown keys as on", function()
		mock.mod_params({ kesso247_line_manager_stats = { lms_balance = 2 } })
		assert.is_true(settings.enabled("nonsense"))
	end)
	it("reads the params once", function()
		mock.mod_params({ kesso247_line_manager_stats = { lms_balance = 2 } })
		assert.is_false(settings.enabled("balance"))
		mock.mod_params({ kesso247_line_manager_stats = { lms_balance = 1 } })
		assert.is_false(settings.enabled("balance"))
		settings.reset()
		assert.is_true(settings.enabled("balance"))
	end)
	it("any() is false only when all listed columns are off", function()
		mock.mod_params({ kesso247_line_manager_stats = { lms_load = 2, lms_condition = 2, lms_age = 2 } })
		assert.is_false(settings.any({ "load", "condition", "age" }))
		assert.is_true(settings.any({ "cargo", "load" }))
	end)
	it("mod.json params match COLUMNS in order", function()
		local json = read_file("src/kesso247_line_manager_stats/mod.json")
		local last = 0
		for _i, c in ipairs(settings.COLUMNS) do
			local at = json:find('"key"%s*:%s*"lms_' .. c .. '"')
			assert.is_truthy(at, "param lms_" .. c)
			assert.is_true(at > last)
			last = at
		end
	end)
end)

describe("settings with Mod Settings", function()
	local HOST = { tuatara_mod_settings = { settingsButton = 2 } }
	local react

	local function params(own)
		local p = { tuatara_mod_settings = HOST.tuatara_mod_settings }
		p[MOD_ID] = own
		mock.mod_params(p)
	end

	local function page()
		return react.tuataraModSettings.pages[MOD_ID]
	end

	local function setting(key)
		for _i, s in ipairs(page().settings) do if s.key == key then return s end end
	end

	before_each(function()
		mock.reset()
		react = {}
		GAME_MODULES = { ["::/gui/main/react.lua"] = react }
		unload_mod()
		settings = load_mod("settings")
	end)

	it("sees Mod Settings only when it is in the game with its button on", function()
		mock.mod_params({ [MOD_ID] = {} })
		assert.is_false(settings.host_present())
		settings.reset()
		mock.mod_params({ tuatara_mod_settings = { settingsButton = 1 } })
		assert.is_false(settings.host_present())
		settings.reset()
		mock.mod_params({ tuatara_mod_settings = {} })
		assert.is_true(settings.host_present())
	end)

	it("hands no page over without Mod Settings", function()
		mock.mod_params({ [MOD_ID] = {} })
		assert.is_false(settings.register())
		assert.is_nil(react.tuataraModSettings)
	end)

	it("hands Mod Settings a page with one toggle per column, in mod.json order", function()
		params({})
		assert.is_true(settings.register())
		local hub = react.tuataraModSettings
		assert.equals(1, hub.apiVersion)
		assert.equals(1, hub.revision)
		assert.equals(MOD_ID, page().modId)
		assert.equals(6, #page().settings)
		for i, c in ipairs(settings.COLUMNS) do
			local s = page().settings[i]
			assert.equals("lms_" .. c, s.key)
			assert.equals("toggle", s.kind)
			assert.is_truthy(s.name():find("%a"))
			assert.is_truthy(s.description():find("rows:", 1, true))
		end
	end)

	it("joins a hub another mod made", function()
		params({})
		react.tuataraModSettings = { apiVersion = 1, pages = { other = {} }, revision = 4 }
		settings.register()
		assert.is_truthy(react.tuataraModSettings.pages.other)
		assert.is_truthy(page())
		assert.equals(5, react.tuataraModSettings.revision)
	end)

	it("switches a column while the game runs, and bumps the revision", function()
		params({ lms_balance = 2 })
		settings.register()
		assert.is_false(setting("lms_balance").get())
		setting("lms_balance").set(true)
		assert.is_true(settings.enabled("balance"))
		assert.is_true(settings.configured("balance") == false)
		assert.equals(1, settings.revision())
		setting("lms_cargo").set(false)
		assert.is_false(settings.enabled("cargo"))
		assert.equals(2, settings.revision())
		setting("lms_cargo").set(false)
		assert.equals(2, settings.revision())
	end)

	it("keeps the switches that differ from the Settings in the save, and reads them at the next load", function()
		params({ lms_balance = 2 })
		settings.register()
		page().load()
		setting("lms_balance").set(true)
		setting("lms_age").set(false)
		setting("lms_vehicles").set(false)
		setting("lms_vehicles").set(true) -- back to the Settings value: not kept
		page().step()
		assert.same({ switchesVersion = "1", switches = "balance=1;age=2" }, mock.state.gui_save[MOD_ID])

		unload_mod()
		settings = load_mod("settings")
		settings.register()
		assert.is_false(settings.enabled("balance"))
		page().load()
		assert.is_true(settings.enabled("balance"))
		assert.is_false(settings.enabled("age"))
		assert.is_true(settings.enabled("vehicles"))
		assert.equals(1, settings.revision())
	end)

	it("writes nothing before the save was read, and nothing when it can't be read", function()
		params({})
		settings.register()
		setting("lms_age").set(false)
		page().step()
		assert.is_nil(mock.state.gui_save[MOD_ID])
		mock.state.gui_save_error = true
		page().load()
		page().step()
		mock.state.gui_save_error = false
		page().load()
		page().step()
		assert.is_nil(mock.state.gui_save[MOD_ID])
	end)

	it("ignores a save of another format and unknown keys", function()
		params({})
		mock.state.gui_save[MOD_ID] = { switchesVersion = "1", switches = "nonsense=2;age=7;load=2" }
		settings.register()
		page().load()
		assert.is_false(settings.enabled("load"))
		assert.is_true(settings.enabled("age"))
	end)

	it("greys every switch out with the reason once disabled, and follows the Settings", function()
		params({ lms_age = 2 })
		settings.register()
		setting("lms_cargo").set(false)
		settings.disable(function() return "why" end)
		assert.is_true(settings.enabled("cargo"))
		assert.is_false(settings.enabled("age"))
		assert.is_false(setting("lms_cargo").available())
		assert.equals("why", setting("lms_cargo").unavailableReason())
		setting("lms_age").set(true)
		assert.is_false(settings.enabled("age"))
	end)

	it("rewrites the save without a switch that now matches the Settings", function()
		params({ lms_balance = 1 })
		mock.state.gui_save[MOD_ID] = { switchesVersion = "1", switches = "balance=1;age=2" }
		settings.register()
		page().load()
		page().step()
		assert.same({ switchesVersion = "1", switches = "age=2" }, mock.state.gui_save[MOD_ID])
	end)

	it("logs once when the save can't be read", function()
		params({})
		mock.state.gui_save_error = true
		settings.register()
		page().load()
		assert.equals(1, #LOG)
		assert.is_truthy(LOG[1]:find("could not read the switches", 1, true))
	end)

	it("hands no page to a hub of another API version", function()
		params({})
		react.tuataraModSettings = { apiVersion = 2, pages = {}, revision = 3 }
		assert.is_false(settings.register())
		assert.is_nil(react.tuataraModSettings.pages[MOD_ID])
		assert.equals(3, react.tuataraModSettings.revision)
		assert.is_false(settings.switchable())
		assert.is_truthy(LOG[1]:find("API version 2", 1, true))
	end)

	it("is switchable once handed over, until disabled", function()
		params({})
		assert.is_false(settings.switchable())
		settings.register()
		assert.is_true(settings.switchable())
		settings.disable(function() return "why" end)
		assert.is_false(settings.switchable())
	end)
end)
