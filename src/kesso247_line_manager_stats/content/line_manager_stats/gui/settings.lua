--- The player's settings: one On/Off switch per column, at two levels.
--  * The mod's Settings (the gear next to the mod in the game's mod list): the params in mod.json,
--    keys "lms_" .. column in COLUMNS order. The game hands each param over as the 1-based index of
--    the chosen value: 1 = On, 2 = Off. Read once, on the first question; a column is on unless its
--    param says Off, also when the params cannot be read. Fixed while a game runs.
--  * In-game switches: the mod's own window (settings_window.lua), opened with its button at the top
--    of the screen (button.script.lua), switches each column on and off while the game runs. A
--    switched value that differs from the Settings is kept in this mod's GUI save data, so it holds
--    for that save.
-- The same save data has the values of the panels' params that this save has seen (panels_store.lua).
local log = require("kesso247_line_manager_stats::/line_manager_stats/gui/log.lua")

local settings = {}

settings.MOD_ID = "kesso247_line_manager_stats"

-- Columns, in the order of mod.json's params.
settings.COLUMNS = { "health", "cargo", "vehicles", "aging", "balance", "trend", "line_load", "waiting", "load", "condition", "age" }
settings.LINE_COLUMNS = { "health", "cargo", "vehicles", "aging", "balance", "trend", "line_load", "waiting" }
settings.VEHICLE_COLUMNS = { "load", "condition", "age" }

-- The names of the columns, as the params in mod.json (strings.json translates them).
local NAMES = {
	health = function() return _("Line Health") end,
	cargo = function() return _("Cargo Icons") end,
	vehicles = function() return _("Vehicle Count") end,
	aging = function() return _("Aging Vehicles") end,
	balance = function() return _("12-Month Balance") end,
	trend = function() return _("Balance Trend") end,
	line_load = function() return _("Line Load") end,
	waiting = function() return _("Passengers Waiting") end,
	load = function() return _("Vehicle Load") end,
	condition = function() return _("Vehicle Condition") end,
	age = function() return _("Vehicle Age") end,
}

-- What each column does: the params' tooltips in mod.json.
local DESCRIPTIONS = {
	health = function() return _("Line rows: a warning triangle on a line that needs attention; hover over it for the reasons. Red: the line has no vehicles, or it lost money over the last 12 months. Orange: half of its vehicles are past their lifespan, or it is full and more passengers wait than its vehicles can hold. A reason counts only while its column is on. With Vehicle Count off, one vehicle past its lifespan is enough.") end,
	cargo = function() return _('Line rows: icons of what the line carries, passengers first. With more than three cargo types, two icons and "+N"; hover over an icon or "+N" for the cargo names.') end,
	vehicles = function() return _("Line rows: the number of vehicles on the line. A line without vehicles shows a red 0.") end,
	aging = function() return _("Line rows: turns the vehicle count orange when vehicles are past their lifespan. Hover to see how many. Needs Vehicle Count or Line Health.") end,
	balance = function() return _("Line rows: the line's profit or loss over the last 12 months, red when negative. Grey for a line younger than a year, whose figure covers only part of the period; hover for the exact amount and the line's age.") end,
	trend = function() return _("Line rows: an arrow that compares the last 12 months with the 12 months before. A dash means a change of less than 10%. Blank until the line has run for two years.") end,
	line_load = function() return _("Line rows: how full all the vehicles of the line are right now, in percent of their capacity. Blank for a line without capacity.") end,
	waiting = function() return _("Line rows: how many passengers wait for this line now, at all of its stops together. Blank for a line without passengers.") end,
	load = function() return _("Vehicle rows: how full the vehicle is right now, in percent of its capacity. Blank for a vehicle without capacity.") end,
	condition = function() return _("Vehicle rows: the condition icon from the vehicle window. For a train, the average over its parts.") end,
	age = function() return _("Vehicle rows: the vehicle's age, red once its lifespan is reached. Hover to see how much of the lifespan is used.") end,
}

-- The short help under each name in the settings window.
local HELP = {
	health = function() return _("A triangle on a line that needs attention. Hover over it for the reasons.") end,
	cargo = function() return _("Icons of the cargo the line carries. Passengers come first.") end,
	vehicles = function() return _("The number of vehicles on the line. A line without vehicles shows a red 0.") end,
	aging = function() return _("Turns the vehicle count orange when vehicles are past their lifespan. Needs Vehicle Count or Line Health.") end,
	balance = function() return _("The profit or loss of the line in the last 12 months. Red when negative.") end,
	trend = function() return _("An arrow that compares the last 12 months with the 12 months before.") end,
	line_load = function() return _("The load of all vehicles on the line now, in percent of their capacity.") end,
	waiting = function() return _("The number of passengers who wait for the line now, at all stops.") end,
	load = function() return _("The load of the vehicle now, in percent of its capacity.") end,
	condition = function() return _("The condition icon from the vehicle window.") end,
	age = function() return _("The age of the vehicle. Red when the lifespan is reached.") end,
}

local ON, OFF = 1, 2
local SAVE_VERSION = "1"

local params -- this mod's params once read; false when they could not be read

local function read_all()
	local ok, all = pcall(function() return api.engine.config.getModParams() end)
	return ok and type(all) == "table" and all or nil
end

local function read()
	if params ~= nil then return params end
	local all = read_all()
	local own = all and all[settings.MOD_ID] or nil
	params = type(own) == "table" and own or false
	return params
end

-- In-game state: the switched values that differ from the Settings (column -> ON / OFF), a change
-- not yet saved, the save read, the reason the switches can't be used (nil: they can), and a
-- counter bumped on every change.
local switched = {}
local seen_params -- the values of the panels' params this save has seen (name -> number), or nil
local dirty = false
local loaded = false
local save_failed = false
local unavailable = nil
local revision = 0

local function known(column)
	return NAMES[column] ~= nil
end

--- The Settings value of `column`: true for On.
function settings.configured(column)
	local p = read()
	if not p then return true end
	return p["lms_" .. column] ~= OFF
end

--- Whether `column` is switched on now (the in-game switch, else the Settings).
function settings.enabled(column)
	local v = switched[column]
	if v ~= nil and unavailable == nil then return v == ON end
	return settings.configured(column)
end

--- Whether at least one of `columns` is switched on now.
function settings.any(columns)
	for _i, column in ipairs(columns) do
		if settings.enabled(column) then return true end
	end
	return false
end

--- Bumped on every change of a switch, so a row that shows the columns draws them anew.
function settings.revision()
	return revision
end

--- The column's name, what it shows (in full, and in short), in the game's language.
function settings.name(column) return NAMES[column]() end
function settings.description(column) return DESCRIPTIONS[column]() end
function settings.help(column) return HELP[column]() end

--- Whether the columns can be switched in this game (they are in the Line Manager).
function settings.available() return unavailable == nil end

--- Why the columns can't be switched, or nil.
function settings.reason() return unavailable and unavailable() or nil end

--- The columns can't be switched in this game (they aren't in the Line Manager): every column
-- follows the Settings, and the window shows `reason` (a function) in place of the switches.
function settings.disable(reason)
	if unavailable ~= nil then return end
	unavailable = reason
	revision = revision + 1
end

local function store(column, value)
	local new = value
	if (value == ON) == settings.configured(column) then new = nil end
	if switched[column] == new then return false end
	switched[column] = new
	return true
end

--- Switches `column` on (true) or off (false) from the settings window.
function settings.set(column, on)
	if not known(column) or unavailable ~= nil or type(on) ~= "boolean" then return end
	if settings.enabled(column) == on then return end
	if store(column, on and ON or OFF) then
		dirty = true
		revision = revision + 1
	end
end

--- Reads the switches kept in the save, once (the button calls it on the game step).
function settings.load()
	if loaded or save_failed then return end
	local ok, data = pcall(function() return api.gui.game.getGuiSaveData(settings.MOD_ID) end)
	if not ok then
		save_failed = true
		log.once("could not read the switches kept in the save, nothing is saved this session (" .. tostring(data) .. ")")
		return
	end
	loaded = true
	if type(data) == "table" and type(data.panels) == "string" then
		for name, n in string.gmatch(data.panels, "([%w_]+)=(%d+)") do
			seen_params = seen_params or {}
			seen_params[name] = tonumber(n)
		end
	end
	if type(data) ~= "table" or data.switchesVersion ~= SAVE_VERSION or type(data.switches) ~= "string" then return end
	local any = false
	for column, n in string.gmatch(data.switches, "([%w_]+)=(%d+)") do
		local v = tonumber(n)
		if known(column) and (v == ON or v == OFF) and store(column, v) then
			any = true
		else
			-- dropped (unknown, or now the same as the Settings): the next step writes the save without it
			dirty = true
		end
	end
	if any then revision = revision + 1 end
end

--- The values of the panels' params this save has seen: nil while the save is not read, false when it can't be, and
-- true with the values (nil: none yet).
function settings.seen_params()
	if save_failed then return false end
	if not loaded then return nil end
	return true, seen_params
end

--- Keeps the values this save has seen now (name -> number); the next step writes them.
function settings.keep_params(values)
	seen_params, dirty = values, true
end

-- "a=1;b=2", by name, or nil.
local function packed(values)
	if values == nil then return nil end
	local parts = {}
	for name, value in pairs(values) do parts[#parts + 1] = name .. "=" .. string.format("%d", value) end
	table.sort(parts)
	return table.concat(parts, ";")
end

--- Writes a change into the save (the button calls it on every game step).
function settings.step()
	if not dirty or not loaded or save_failed then return end
	dirty = false
	local parts = {}
	for _i, column in ipairs(settings.COLUMNS) do
		if switched[column] ~= nil then parts[#parts + 1] = column .. "=" .. tostring(switched[column]) end
	end
	-- the table is written whole: what is not in it is gone
	local ok, err = pcall(function()
		api.gui.game.setGuiSaveData(settings.MOD_ID, { switchesVersion = SAVE_VERSION, switches = table.concat(parts, ";"),
			panels = packed(seen_params) })
	end)
	if not ok then
		save_failed = true
		log.once("could not keep the switches in the save, nothing is saved this session (" .. tostring(err) .. ")")
	end
end

--- Forgets everything read and switched, so the next question starts anew (specs).
function settings.reset()
	params, seen_params = nil, nil
	switched, dirty, loaded, save_failed, unavailable, revision = {}, false, false, false, nil, 0
end

return settings
