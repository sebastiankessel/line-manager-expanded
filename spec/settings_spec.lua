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
	it("every line column that stands in the row has a width, and only those", function()
		local widths = load_mod("column_widths")
		for _i, size in ipairs(widths.SIZES) do
			for _j, column in ipairs(settings.LINE_COLUMNS) do
				assert.equals(column ~= "aging", widths.of({ column }, size) > 0)
			end
			assert.equals(0, widths.of(settings.VEHICLE_COLUMNS, size))
		end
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

describe("settings switched in the game", function()
	local function params(own) mock.mod_params({ [MOD_ID] = own }) end

	before_each(function()
		mock.reset()
		unload_mod()
		settings = load_mod("settings")
	end)

	it("lists every column once in the window's two groups, with a name and a description", function()
		local grouped = {}
		for _i, list in ipairs({ settings.LINE_COLUMNS, settings.VEHICLE_COLUMNS }) do
			for _j, c in ipairs(list) do grouped[#grouped + 1] = c end
		end
		assert.same(settings.COLUMNS, grouped)
		for _i, c in ipairs(grouped) do
			assert.is_truthy(settings.name(c):find("%a"))
			assert.is_truthy(settings.description(c):find("rows:", 1, true))
		end
	end)

	it("switches a column while the game runs, and bumps the revision", function()
		params({ lms_balance = 2 })
		assert.is_false(settings.enabled("balance"))
		settings.set("balance", true)
		assert.is_true(settings.enabled("balance"))
		assert.is_false(settings.configured("balance"))
		assert.equals(1, settings.revision())
		settings.set("cargo", false)
		assert.is_false(settings.enabled("cargo"))
		assert.equals(2, settings.revision())
		settings.set("cargo", false)
		assert.equals(2, settings.revision())
	end)

	it("keeps the switches that differ from the Settings in the save, and reads them at the next load", function()
		params({ lms_balance = 2 })
		settings.load()
		settings.set("balance", true)
		settings.set("age", false)
		settings.set("vehicles", false)
		settings.set("vehicles", true) -- back to the Settings value: not kept
		settings.step()
		assert.same({ switchesVersion = "1", switches = "balance=1;age=2" }, mock.state.gui_save[MOD_ID])

		unload_mod()
		settings = load_mod("settings")
		assert.is_false(settings.enabled("balance"))
		settings.load()
		assert.is_true(settings.enabled("balance"))
		assert.is_false(settings.enabled("age"))
		assert.is_true(settings.enabled("vehicles"))
		assert.equals(1, settings.revision())
	end)

	it("writes nothing before the save was read, and nothing when it can't be read", function()
		params({})
		settings.set("age", false)
		settings.step()
		assert.is_nil(mock.state.gui_save[MOD_ID])
		mock.state.gui_save_error = true
		settings.load()
		settings.step()
		mock.state.gui_save_error = false
		settings.load()
		settings.step()
		assert.is_nil(mock.state.gui_save[MOD_ID])
		assert.equals(1, #LOG)
		assert.is_truthy(LOG[1]:find("could not read the switches", 1, true))
	end)

	it("ignores unknown keys and values in the save", function()
		params({})
		mock.state.gui_save[MOD_ID] = { switchesVersion = "1", switches = "nonsense=2;age=7;load=2" }
		settings.load()
		assert.is_false(settings.enabled("load"))
		assert.is_true(settings.enabled("age"))
	end)

	it("rewrites the save without a switch that now matches the Settings", function()
		params({ lms_balance = 1 })
		mock.state.gui_save[MOD_ID] = { switchesVersion = "1", switches = "balance=1;age=2" }
		settings.load()
		settings.step()
		assert.same({ switchesVersion = "1", switches = "age=2" }, mock.state.gui_save[MOD_ID])
	end)

	it("follows the Settings once disabled, and gives the reason", function()
		params({ lms_age = 2 })
		assert.is_nil(settings.reason())
		settings.set("cargo", false)
		settings.disable(function() return "why" end)
		assert.is_true(settings.enabled("cargo"))
		assert.is_false(settings.enabled("age"))
		assert.is_false(settings.available())
		assert.equals("why", settings.reason())
		settings.set("age", true)
		assert.is_false(settings.enabled("age"))
	end)
end)
