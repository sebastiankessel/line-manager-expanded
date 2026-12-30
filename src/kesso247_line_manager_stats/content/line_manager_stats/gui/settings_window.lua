--- The settings window, opened with the button at the top of the screen (button.script.lua): the
-- columns in two groups, a row for each with Off and On buttons, as in Platform Picker. A click
-- applies at once; settings.lua keeps it in the save. Beside them the settings of the panels (panels_settings.lua),
-- which every save shares. What a column shows is under its name, with more
-- in the row's tooltip.
--
-- What the game does with sizes and alignment (learned in Line Names): a layout ignores a size
-- and a padding, a Component keeps them; an inline style has no gravity, so layouts carry classes
-- (settings.css.lua).
local MOD = "kesso247_line_manager_stats"
local GUI = MOD .. "::/line_manager_stats/gui/"
local req = ug_require or require

local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local styleutil = req("::/gui/main/styleutil.tl")
local game_globals = req("::/gui/main/game_react_globals.tl")
local settings = require(GUI .. "settings.lua")
local sj_line_view = require(GUI .. "sj_line_view.lua")
local panels_settings = require(GUI .. "panels_settings.lua")
local panels_store = require(GUI .. "panels_store.lua")
local log = require(GUI .. "log.lua")

local text_width = require(GUI .. "text_width.lua")
local width_of = text_width.of

local window = {}

window.ID = "kesso247-lms-settings" -- also in settings.css.lua

local WHITE = { 1, 1, 1, 1 }
local MUTED = { 0.655, 0.690, 0.722, 1 }
local AMBER = { 0.941, 0.722, 0.251, 1 }
local RED = { 1, 0.541, 0.478, 1 }
local STRIP = { 0.157, 0.188, 0.216, 1 } -- a row's background
local BUTTON_EXTRA = 16 -- a button is this much wider than the width it is given (measured in the game)
local BUTTON_GAP = 4
local MIN_BUTTON = 116 -- a button's whole width
local LABEL_GAP = 24
local MIN_LABEL = 320 -- room for the help under the name
local GROUP_GAP = 24 -- between the columns and the panels

local function text(value, color, tooltip, width)
	local style = { color = color }
	if width then style.size, style.maxSize = { width, -1 }, { width, -1 } end
	return builtin.TextView{
		text = value,
		meta = { class = "font-scale-body", styleSheet = styleutil.makeStyle(style), tooltip = tooltip },
	}
end

local function gap(w, h)
	return builtin.TextView{ text = "", meta = { styleSheet = styleutil.makeStyle{ size = { w, h }, maxSize = { w, h } } } }
end

-- marks that never start a line
local CLOSING = { ["。"] = true, ["、"] = true, ["，"] = true, ["」"] = true, ["”"] = true, [")"] = true, ["）"] = true }

--- Splits a text into lines about `width` wide (TextViews don't wrap). Breaks at spaces, and inside
-- a word that is wider than a line (Chinese and Japanese have no spaces).
local function wrap(value, width)
	local pieces = {}
	for word in value:gmatch("%S+") do
		if width_of(word) <= width then
			pieces[#pieces + 1] = { word, " " }
		else
			local joint = " "
			for char in word:gmatch("[^\128-\191][\128-\191]*") do
				if CLOSING[char] and joint == "" then
					pieces[#pieces][1] = pieces[#pieces][1] .. char
				else
					pieces[#pieces + 1] = { char, joint }
				end
				joint = ""
			end
		end
	end
	local lines, line = {}, ""
	for _i, piece in ipairs(pieces) do
		local word = piece[1]
		local longer = line == "" and word or line .. piece[2] .. word
		if line ~= "" and width_of(longer) > width then
			lines[#lines + 1] = line
			line = word
		else
			line = longer
		end
	end
	lines[#lines + 1] = line
	return table.concat(lines, "\n")
end

-- The columns as settings with the same fields as those of the panels.
local function column_settings(columns)
	local list = {}
	for i, column in ipairs(columns) do
		list[i] = {
			key = column, name = settings.name(column), help = settings.help(column), description = settings.description(column),
			options = { { value = false, label = _("Off") }, { value = true, label = _("On") } },
			get = function() return settings.enabled(column) end,
			set = function(on) settings.set(column, on) end,
		}
	end
	return list
end

--- The widths the rows of these settings use in the game's language.
local function measure(list)
	local label, button = MIN_LABEL, MIN_BUTTON
	for _i, setting in ipairs(list) do
		label = math.max(label, width_of(setting.name))
		for _j, option in ipairs(setting.options) do button = math.max(button, width_of(option.label) + 20) end
	end
	return { label = label, button = button, row = label + LABEL_GAP + 2 * button + BUTTON_GAP }
end

--- A block with a padding { top, right, bottom, left }.
local function block(padding, layout, color)
	local style = styleutil.makeStyle{ backgroundColor = color }
	style.padding = api.type.Vec4f.new(padding[1], padding[2], padding[3], padding[4])
	return builtin.Component{ meta = { styleSheet = style }, layout = layout }
end

local function vertical(children)
	return builtin.BoxLayout{ orientation = builtin.type.Orientation.Vertical, children = children,
		meta = { class = "lms-set-col" } }
end

local function value_button(setting, option, enabled, width, changed)
	local chosen = setting.get() == option.value
	return builtin.Button{
		meta = {
			class = chosen and "lms-set-on" or "lms-set",
			tooltip = setting.description,
			enabled = enabled,
			styleSheet = styleutil.makeStyle{ size = { width, -1 }, maxSize = { width, -1 } },
		},
		content = text(option.label, chosen and WHITE or MUTED),
		onClick = function()
			local ok, err = pcall(setting.set, option.value)
			if not ok then log.once("could not switch " .. setting.key .. ": " .. tostring(err)) end
			changed()
		end,
	}
end

local function row(setting, enabled, widths, changed)
	local tooltip = setting.description
	local width = widths.button - BUTTON_EXTRA
	return block({ 4, 8, 4, 12 }, builtin.BoxLayout{
		orientation = builtin.type.Orientation.Horizontal,
		meta = { class = "lms-set-row" },
		children = {
			vertical({
				text(setting.name, WHITE, tooltip, widths.label),
				text(wrap(setting.help, widths.label), MUTED, tooltip, widths.label),
			}),
			gap(LABEL_GAP, 1),
			value_button(setting, setting.options[1], enabled, width, changed),
			gap(BUTTON_GAP, 1),
			value_button(setting, setting.options[2], enabled, width, changed),
		},
	}, STRIP)
end

local Content = react.RegisterRecipe("LmsSettingsContent", function()
	local drawn = react.useState(0) -- bumped on a click, so the rows show the new value
	-- and when the layout changes in the Line Manager itself; a drag counts at its end
	local layout_seen = react.useState(panels_store.kept())
	react.onStep(function()
		local now = panels_store.kept()
		if now ~= layout_seen:old() then layout_seen:set(now) end
	end)
	local ok, node = pcall(function()
		local function changed() drawn:set(drawn:old() + 1) end
		local function add_group(rows, title, list, enabled, widths)
			rows[#rows + 1] = gap(1, 14)
			rows[#rows + 1] = text(title, AMBER)
			rows[#rows + 1] = gap(1, 4)
			for i, setting in ipairs(list) do
				if i > 1 then rows[#rows + 1] = gap(1, 2) end
				rows[#rows + 1] = row(setting, enabled, widths, changed)
			end
		end

		local widths = measure(column_settings(settings.COLUMNS))
		local rows = { text(wrap(_("Hover over a column for more details."), widths.row), MUTED) }
		if settings.available() then
			rows[#rows + 1] = text(wrap(_("Changes are kept in this savegame."), widths.row), MUTED)
			if sj_line_view.active() then
				rows[#rows + 1] = text(wrap(_("SJ Line Manager UI already shows the cargo, the vehicle count and the balance, so those columns are left out here."), widths.row), AMBER)
			end
		else
			rows[#rows + 1] = text(wrap(settings.reason(), widths.row), RED)
		end
		add_group(rows, _("Line rows"), column_settings(settings.LINE_COLUMNS), settings.available(), widths)
		add_group(rows, _("Vehicle rows"), column_settings(settings.VEHICLE_COLUMNS), settings.available(), widths)

		-- the panels stand beside the columns: under them the window would be taller than the screen
		local list, note = panels_settings.list(), panels_settings.note()
		local panel_widths, panel_rows = measure(list), {}
		if note then panel_rows[1] = text(wrap(note, panel_widths.row), AMBER) end
		add_group(panel_rows, _("Panels (the same in every savegame)"), list, note == nil, panel_widths)
		return vertical({ block({ 4, 16, 16, 16 }, builtin.BoxLayout{
			orientation = builtin.type.Orientation.Horizontal,
			meta = { class = "lms-set-groups" },
			children = { vertical(rows), gap(GROUP_GAP, 1), vertical(panel_rows) },
		}) })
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
		title = "Line Insights",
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

--- Opens the window; closes it when it is open.
function window.open()
	if open then return close() end
	local windows = game_globals.getDefaultWindowApi()
	if not windows then
		log.once("no window api: can't open the settings window")
		return
	end
	settings.load()
	opened = opened + 1
	windows.addSingletonWindow(Window, {})
	open = true
end

return window
