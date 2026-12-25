--- The settings window: one check box per column, opened with the button at the top of the screen
-- (button.script.lua). A change applies at once; settings.lua keeps it in the save.
local MOD = "kesso247_line_manager_stats"
local GUI = MOD .. "::/line_manager_stats/gui/"
local req = ug_require or require

local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local styleutil = req("::/gui/main/styleutil.tl")
local game_globals = req("::/gui/main/game_react_globals.tl")
local settings = require(GUI .. "settings.lua")
local log = require(GUI .. "log.lua")

local window = {}

window.ID = "kesso247-lms-settings"

local WHITE = { 1, 1, 1, 1 }
local AMBER = { 0.941, 0.722, 0.251, 1 }
local MUTED = { 0.655, 0.690, 0.722, 1 }
local LINE_LENGTH = 60 -- characters
local RED = { 1, 0.541, 0.478, 1 }

local function text(value, color, class)
	return builtin.TextView{
		text = value,
		meta = { class = class or "font-scale-body", styleSheet = styleutil.makeStyle{ color = color or WHITE } },
	}
end

local function gap(height)
	return builtin.TextView{ text = "", meta = { styleSheet = styleutil.makeStyle{ size = { 1, height }, maxSize = { 1, height } } } }
end

--- `children` stacked in a block with a padding { top, right, bottom, left }. A layout has no padding
-- or margin of its own (seen in the game: the text touched the window's edge); a Component has.
local function padded(children, padding)
	local style = styleutil.makeStyle{}
	style.padding = api.type.Vec4f.new(padding[1], padding[2], padding[3], padding[4])
	return builtin.Component{
		meta = { styleSheet = style },
		layout = builtin.BoxLayout{
			orientation = builtin.type.Orientation.Vertical,
			meta = { class = "lms-settings" },
			children = children,
		},
	}
end

local function column_box(column, changed)
	return builtin.CheckBox{
		meta = { tooltip = settings.description(column), enabled = settings.available() },
		value = settings.enabled(column) and 1 or 0,
		label = settings.name(column),
		onValueChange = function(value)
			local ok, err = pcall(settings.set, column, value == 1)
			if not ok then log.once("could not switch " .. column .. ": " .. tostring(err)) end
			changed()
		end,
	}
end

--- The number of characters in a UTF-8 text (the game's Lua may lack the utf8 library).
local function length(value)
	local _rest, n = value:gsub("[^\128-\191]", "")
	return n
end

--- Splits a text into lines of at most `width` characters (TextViews don't wrap). Breaks at spaces,
-- so a language without them stays on one line.
local function wrap(value, width)
	local lines, line = {}, ""
	for word in value:gmatch("%S+") do
		local longer = line == "" and word or line .. " " .. word
		if line ~= "" and length(longer) > width then
			lines[#lines + 1] = line
			line = word
		else
			line = longer
		end
	end
	lines[#lines + 1] = line
	return table.concat(lines, "\n")
end

local Content = react.RegisterRecipe("LmsSettingsContent", function()
	local drawn = react.useState(0) -- bumped on a change, so the boxes are drawn anew
	local ok, node = pcall(function()
		local children = {}
		local function add(child) children[#children + 1] = child end
		local function changed() drawn:set(drawn:old() + 1) end
		local function group(title, columns)
			add(text(title, AMBER))
			add(gap(4))
			for _i, column in ipairs(columns) do
				add(column_box(column, changed))
				-- under the label, past the box
				add(padded({ text(wrap(settings.help(column), LINE_LENGTH), MUTED, "font-scale-small") }, { 0, 0, 8, 32 }))
			end
			add(gap(10))
		end
		group(_("Line rows"), settings.LINE_COLUMNS)
		group(_("Vehicle rows"), settings.VEHICLE_COLUMNS)
		if settings.available() then
			add(text(wrap(_("Changes show after a moment and stay in this savegame."), LINE_LENGTH), MUTED, "font-scale-small"))
		else
			add(text(wrap(settings.reason(), LINE_LENGTH), RED, "font-scale-small"))
		end
		return builtin.BoxLayout{
			orientation = builtin.type.Orientation.Vertical,
			meta = { class = "lms-settings" },
			children = { padded(children, { 10, 20, 16, 16 }) },
		}
	end)
	if ok then return node end
	log.once("the settings window failed: " .. tostring(node))
	return builtin.BoxLayout{
		orientation = builtin.type.Orientation.Vertical,
		children = { builtin.TextView{ text = "[" .. MOD .. "] error: see stdout.txt" } },
	}
end)

local open = false
local opened = 0
local Window

local function close()
	if not open then return end -- removing the window calls onClose again
	open = false
	local windows = game_globals.getDefaultWindowApi()
	if windows then pcall(windows.removeAllWindows, Window) end
end

Window = react.RegisterWrapperRecipe("LmsSettingsWindow", builtin.Window, function()
	return builtin.Window{
		id = window.ID,
		title = "Line Manager Stats",
		closable = true,
		movable = true,
		pinnable = true,
		initialX = 0.5,
		initialY = 0.5,
		onClose = close,
		content = builtin.BoxLayout{
			orientation = builtin.type.Orientation.Vertical,
			meta = { localKey = "kesso247-lms-" .. tostring(opened) },
			children = { Content({}) },
		},
	}
end)

--- Opens the window (again, fresh, when it is open).
function window.open()
	local windows = game_globals.getDefaultWindowApi()
	if not windows then
		log.once("no window api: can't open the settings window")
		return
	end
	close()
	settings.load()
	opened = opened + 1
	windows.addSingletonWindow(Window, {})
	open = true
end

return window
