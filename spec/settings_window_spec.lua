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
		for _i, kind in ipairs({ "BoxLayout", "Button", "CheckBox", "Component", "ImageView", "TextView", "Window" }) do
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

	it("the button has the icon and opens one window", function()
		load_mod("button.script")
		local node = fake.mount(fake.recipe("LmsSettingsButton")).render()
		local button = find(node, "Button")[1]
		assert.equals("lms-toolbar", button.meta.class)
		assert.equals(MOD_ID .. "::/line_manager_stats/gui/toolbar_icon.tga", button.content.path)
		button.onClick()
		button.onClick()
		assert.equals(1, #shown)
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

	it("shows a box per column, checked as the column is now", function()
		mock.mod_params({ [MOD_ID] = { lms_vehicles = 2 } })
		local node = content().render()
		local boxes = find(node, "CheckBox")
		local shown_text = {}
		for _i, t in ipairs(find(node, "TextView")) do shown_text[(t.text:gsub("\n", " "))] = true end
		assert.equals(#settings.COLUMNS, #boxes)
		for i, column in ipairs(settings.COLUMNS) do
			assert.equals(settings.name(column), boxes[i].label)
			assert.is_true(shown_text[settings.help(column)])
			assert.equals(column == "vehicles" and 0 or 1, boxes[i].value)
		end
	end)

	it("a box switches its column and is drawn anew", function()
		local instance = content()
		find(instance.render(), "CheckBox")[1].onValueChange(0)
		assert.is_false(settings.enabled("cargo"))
		assert.is_true(instance.dirty)
		assert.equals(0, find(instance.render(), "CheckBox")[1].value)
	end)

	it("greys the boxes out and gives the reason when the columns can't be switched", function()
		settings.disable(function() return "why" end)
		local node = content().render()
		for _i, box in ipairs(find(node, "CheckBox")) do assert.is_false(box.meta.enabled) end
		local texts = find(node, "TextView")
		assert.equals("why", texts[#texts].text)
	end)
end)
