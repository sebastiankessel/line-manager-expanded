-- The button at the top of the screen and the window it opens.
local fake_react = require("fake_react")

local fake, settings, shown, builtin

--- Every node of a tree of plain builtin tables whose `kind` is `kind`.
local function find(node, kind, out)
	out = out or {}
	if type(node) ~= "table" then return out end
	if node.kind == kind then out[#out + 1] = node end
	find(node.layout, kind, out)
	for _i, child in ipairs(node.children or {}) do find(child, kind, out) end
	return out
end

describe("settings button and window", function()
	before_each(function()
		mock.reset()
		fake = fake_react.new()
		fake.react.RegisterPluginRecipe = function(_point, name, body) return fake.react.RegisterRecipe(name, body) end
		fake.react.RegisterWrapperRecipe = function(name, _base, body) return fake.react.RegisterRecipe(name, body) end
		builtin = { type = { Orientation = { Horizontal = 0, Vertical = 1 }, ImageViewScaling = { AutoFit = 0 } } }
		for _i, kind in ipairs({ "BoxLayout", "Button", "Component", "ImageView", "TextView", "Window" }) do
			builtin[kind] = function(props) props.kind = kind return props end
		end
		api.type.Vec4f = { new = function(...) return { ... } end }
		shown = {}
		GAME_MODULES = {
			["::/gui/main/react.lua"] = fake.react,
			["::/gui/main/builtin.lua"] = builtin,
			["::/gui/main/styleutil.tl"] = { makeStyle = function(s) return s end },
			["::/gui/main/main_mod_button_area.tl"] = { MainModButtonAreaExtension = {} },
			["::/gui/main/game_react_globals.tl"] = { getDefaultWindowApi = function()
				return {
					addSingletonWindow = function(w) shown[#shown + 1] = w end,
					removeAllWindows = function() shown = {} end,
				}
			end },
		}
		unload_mod()
		settings = load_mod("settings")
	end)

	local function content()
		load_mod("settings_window")
		return fake.mount(fake.recipe("LmsSettingsContent"))
	end

	it("the button has the icon, opens the window and closes it again", function()
		load_mod("button.script")
		local node = fake.mount(fake.recipe("LmsSettingsButton")).render()
		local button = find(node, "Button")[1]
		assert.equals("lms-toolbar", button.meta.class)
		assert.equals(MOD_ID .. "::/line_manager_stats/gui/toolbar_icon.tga", button.content.path)
		button.onClick()
		assert.equals(1, #shown)
		button.onClick()
		assert.equals(0, #shown)
		assert.equals(0, #LOG)
	end)

	it("the button reads the save, and writes a change back on the next step", function()
		mock.state.gui_save[MOD_ID] = { switchesVersion = "1", switches = "age=2" }
		load_mod("button.script")
		local instance = fake.mount(fake.recipe("LmsSettingsButton"))
		instance.render()
		instance.step()
		assert.is_false(settings.enabled("age"))
		settings.set("cargo", false)
		instance.step()
		assert.equals("cargo=2;age=2", mock.state.gui_save[MOD_ID].switches)
	end)

	--- The rows' buttons: Off and On of each column, in order.
	local function buttons(node) return find(node, "Button") end

	it("shows Off and On per column, the value now chosen, with the column's help as tooltip", function()
		mock.mod_params({ [MOD_ID] = { lms_vehicles = 2 } })
		local node = content().render()
		local list = buttons(node)
		local shown_text = {}
		for _i, t in ipairs(find(node, "TextView")) do shown_text[(t.text:gsub("\n", " "))] = true end
		assert.equals(2 * (#settings.COLUMNS + 5), #list) -- and the settings of the panels
		for i, column in ipairs(settings.COLUMNS) do
			assert.is_true(shown_text[settings.name(column)])
			assert.is_true(shown_text[settings.help(column)])
			local off, on = list[2 * i - 1], list[2 * i]
			assert.equals("Off", off.content.text)
			assert.equals("On", on.content.text)
			assert.equals(column == "vehicles" and "lms-set-on" or "lms-set", off.meta.class)
			assert.equals(column == "vehicles" and "lms-set" or "lms-set-on", on.meta.class)
			assert.equals(settings.description(column), off.meta.tooltip)
			assert.equals(settings.description(column), on.meta.tooltip)
		end
	end)

	it("breaks a help text without spaces into lines, and loses no character", function()
		local long = ("車両数がオレンジ色になります。"):rep(4)
		local help = settings.help
		settings.help = function() return long end
		local node = content().render()
		settings.help = help
		local found = false
		for _i, t in ipairs(find(node, "TextView")) do
			if t.text:gsub("\n", "") == long then
				found = t.text:find("\n", 1, true) ~= nil and not t.text:find("\n。", 1, true)
			end
		end
		assert.is_true(found)
	end)

	it("a click switches the column and draws the rows anew", function()
		local instance = content()
		buttons(instance.render())[1].onClick()
		assert.is_false(settings.enabled(settings.COLUMNS[1]))
		assert.is_true(instance.dirty)
		assert.equals("lms-set-on", buttons(instance.render())[1].meta.class)
	end)

	it("greys the buttons out and gives the reason when the columns can't be switched", function()
		settings.disable(function() return "why" end)
		local node = content().render()
		for i, button in ipairs(buttons(node)) do assert.equals(i > 2 * #settings.COLUMNS, button.meta.enabled) end
		assert.equals("why", find(node, "TextView")[2].text)
	end)

	it("shows the panels beside the columns, and a click changes them", function()
		local instance = content()
		local list = buttons(instance.render())
		local on = list[2 * #settings.COLUMNS + 2]
		assert.equals("lms-set-on", on.meta.class) -- on at first
		list[2 * #settings.COLUMNS + 1].onClick()
		assert.is_false(load_mod("panels_store").state().on)
		assert.equals("lms-set-on", buttons(instance.render())[2 * #settings.COLUMNS + 1].meta.class)
	end)

	it("shows a change made in the Line Manager, a drag only at its end", function()
		local instance, store = content(), load_mod("panels_store")
		instance.render()
		instance.step()
		assert.is_falsy(instance.dirty)
		store.live(function(state) state.mine = true end)
		instance.step()
		assert.is_falsy(instance.dirty)
		store.keep()
		instance.step()
		assert.is_true(instance.dirty)
		instance.render()
		instance.step()
		assert.is_falsy(instance.dirty)
	end)

	it("greys the panels out beside Resizable Line Manager, and says why", function()
		mock.mod_params({ [MOD_ID] = {}, hary_resizable_line_manager = {} })
		local node, said = content().render(), false
		for i, button in ipairs(buttons(node)) do assert.equals(i <= 2 * #settings.COLUMNS, button.meta.enabled) end
		for _i, t in ipairs(find(node, "TextView")) do said = said or t.text:find("Resizable Line Manager", 1, true) ~= nil end
		assert.is_true(said)
	end)
end)

describe("with K247 Control Panel", function()
	local instance
	local function start(params)
		mock.reset()
		mock.mod_params(params)
		fake = fake_react.new()
		fake.react.RegisterPluginRecipe = function(_point, name, body) return fake.react.RegisterRecipe(name, body) end
		builtin = { type = { Orientation = {}, ImageViewScaling = {} } }
		for _i, kind in ipairs({ "BoxLayout", "Button", "ImageView", "TextView" }) do
			builtin[kind] = function(props) props.kind = kind return props end
		end
		GAME_MODULES = {
			["::/gui/main/react.lua"] = fake.react,
			["::/gui/main/builtin.lua"] = builtin,
			["::/gui/main/styleutil.tl"] = { makeStyle = function(s) return s end },
			["::/gui/main/main_mod_button_area.tl"] = { MainModButtonAreaExtension = {} },
		}
		unload_mod()
		settings = load_mod("settings")
		load_mod("button.script")
		instance = fake.mount(fake.recipe("LmsSettingsButton"))
		return instance.render()
	end

	it("hands over every column, and a change there is the mod's own", function()
		start({ [MOD_ID] = {} })
		local page, count = fake.react.k247ControlPanel.pages[MOD_ID], 0
		assert.is_nil(page.problem())
		local groups = page.groups()
		assert.equals(3, #groups)
		assert.equals(5, #groups[3].settings) -- the panels: panels_store_spec.lua
		for i = 1, 2 do
			for _j, setting in ipairs(groups[i].settings) do
				count = count + 1
				assert.is_true(setting.get())
				setting.set(false)
				assert.is_false(settings.enabled(setting.key))
			end
		end
		assert.equals(#settings.COLUMNS, count)
	end)

	it("without our columns the page still has the panels, and says why; without both it is locked", function()
		start({ [MOD_ID] = {} })
		local page = fake.react.k247ControlPanel.pages[MOD_ID]
		settings.disable(function() return "why" end)
		assert.is_nil(page.problem())
		assert.is_truthy(page.intro():find("why", 1, true))
		assert.equals(1, #page.groups())
		assert.equals(5, #page.groups()[1].settings)
		start({ [MOD_ID] = {}, hary_resizable_line_manager = {} })
		page = fake.react.k247ControlPanel.pages[MOD_ID]
		assert.is_nil(page.problem())
		assert.equals(3, #page.groups())
		settings.disable(function() return "why" end)
		assert.equals("why", page.problem())
	end)

	it("hides the button while the panel runs, and still keeps the switches", function()
		local node = start({ [MOD_ID] = {}, kesso247_control_panel = {} })
		assert.equals(0, #find(node, "Button"))
		local hub = fake.react.k247ControlPanel
		hub.panel = { api = 1, ready = true, hide_icons = function() return true end }
		instance.step()
		settings.set("cargo", false)
		instance.step()
		assert.equals("cargo=2", mock.state.gui_save[MOD_ID].switches)
		assert.equals(0, #find(instance.render(), "Button"))
		hub.panel.ready, hub.panel.failed = false, true
		instance.step()
		assert.equals(1, #find(instance.render(), "Button"))
	end)

	it("the button opens the panel's page when the panel shows the icons", function()
		start({ [MOD_ID] = {}, kesso247_control_panel = {} })
		local asked
		fake.react.k247ControlPanel.panel = { api = 1, ready = true, hide_icons = function() return false end,
			open = function(id) asked = id return true end }
		instance.step()
		find(instance.render(), "Button")[1].onClick()
		assert.equals(MOD_ID, asked)
	end)
end)
