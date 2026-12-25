--- The settings window, opened with the button at the top of the screen (button.script.lua): the
-- columns in two groups, a row for each with Off and On buttons, as in Easy Platform Choices. A click
-- applies at once; settings.lua keeps it in the save. What a column shows is under its name, with more
-- in the row's tooltip.
--
-- What the game does with sizes and alignment (learned in Line Name Studio): a layout ignores a size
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
local log = require(GUI .. "log.lua")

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

local function text(value, color, tooltip, width, class)
	local style = { color = color }
	if width then style.size, style.maxSize = { width, -1 }, { width, -1 } end
	return builtin.TextView{
		text = value,
		meta = { class = class or "font-scale-body", styleSheet = styleutil.makeStyle(style), tooltip = tooltip },
	}
end

local function gap(w, h)
	return builtin.TextView{ text = "", meta = { styleSheet = styleutil.makeStyle{ size = { w, h }, maxSize = { w, h } } } }
end

--- About how wide a text is, on the safe side (the game can't be asked, and its Lua has no utf8
-- library): by letters, wider ones for Cyrillic and accents (2 bytes) and for CJK (3 bytes).
local function width_of(value)
	local width = 0
	for i = 1, #value do
		local b = value:byte(i)
		if b < 128 then width = width + 6.8 elseif b >= 224 then width = width + 14 elseif b >= 192 then width = width + 7.9 end
	end
	return math.ceil(width)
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

--- The widths every row uses in the game's language.
local function measure()
	local label, button = MIN_LABEL, MIN_BUTTON
	for _i, column in ipairs(settings.COLUMNS) do label = math.max(label, width_of(settings.name(column))) end
	for _i, value in ipairs({ _("Off"), _("On") }) do button = math.max(button, width_of(value) + 20) end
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

local function value_button(column, on, label, tooltip, width, changed)
	local chosen = settings.enabled(column) == on
	return builtin.Button{
		meta = {
			class = chosen and "lms-set-on" or "lms-set",
			tooltip = tooltip,
			enabled = settings.available(),
			styleSheet = styleutil.makeStyle{ size = { width, -1 }, maxSize = { width, -1 } },
		},
		content = text(label, chosen and WHITE or MUTED),
		onClick = function()
			local ok, err = pcall(settings.set, column, on)
			if not ok then log.once("could not switch " .. column .. ": " .. tostring(err)) end
			changed()
		end,
	}
end

local function row(column, widths, changed)
	local tooltip = settings.description(column)
	local width = widths.button - BUTTON_EXTRA
	return block({ 4, 8, 4, 12 }, builtin.BoxLayout{
		orientation = builtin.type.Orientation.Horizontal,
		meta = { class = "lms-set-row" },
		children = {
			vertical({
				text(settings.name(column), WHITE, tooltip, widths.label),
				text(wrap(settings.help(column), widths.label), MUTED, tooltip, widths.label, "font-scale-small"),
			}),
			gap(LABEL_GAP, 1),
			value_button(column, false, _("Off"), tooltip, width, changed),
			gap(BUTTON_GAP, 1),
			value_button(column, true, _("On"), tooltip, width, changed),
		},
	}, STRIP)
end

local Content = react.RegisterRecipe("LmsSettingsContent", function()
	local drawn = react.useState(0) -- the only hook: bumped on a click, so the rows show the new value
	local ok, node = pcall(function()
		local widths = measure()
		local function changed() drawn:set(drawn:old() + 1) end
		local rows = { text(wrap(_("Hover over a column for more details."), widths.row), MUTED) }
		if settings.available() then
			rows[#rows + 1] = text(wrap(_("Changes are kept in this savegame."), widths.row), MUTED)
		else
			rows[#rows + 1] = text(wrap(settings.reason(), widths.row), RED)
		end
		local function group(title, columns)
			rows[#rows + 1] = gap(1, 14)
			rows[#rows + 1] = text(title, AMBER)
			rows[#rows + 1] = gap(1, 4)
			for i, column in ipairs(columns) do
				if i > 1 then rows[#rows + 1] = gap(1, 2) end
				rows[#rows + 1] = row(column, widths, changed)
			end
		end
		group(_("Line rows"), settings.LINE_COLUMNS)
		group(_("Vehicle rows"), settings.VEHICLE_COLUMNS)
		return vertical({ block({ 4, 16, 16, 16 }, vertical(rows)) })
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
