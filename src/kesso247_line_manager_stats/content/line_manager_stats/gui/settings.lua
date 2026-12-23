--- The player's settings: one On/Off switch per column, at two levels.
--  * The mod's Settings (the gear next to the mod in the game's mod list): the params in mod.json,
--    keys "lms_" .. column in COLUMNS order. The game hands each param over as the 1-based index of
--    the chosen value: 1 = On, 2 = Off. Read once, on the first question; a column is on unless its
--    param says Off, also when the params cannot be read. Fixed while a game runs.
--  * In-game switches: with the Mod Settings mod (tuatara_mod_settings, mod.io 6584593) in the game,
--    its window (gear button at the top left) switches each column on and off while the game runs.
--    A switched value that differs from the Settings is kept in this mod's GUI save data, so it
--    holds for that save. Without Mod Settings nothing is switched: every column follows the Settings.
--
-- Mod Settings is reached only through its documented hub (its hub.script.tl, API version 1): a
-- table on the game's react module, field "tuataraModSettings", that the first mod to need it makes.
-- This mod requires no file of Mod Settings and hands it a page only when Mod Settings is in the game.
local log = require("kesso247_line_manager_stats::/line_manager_stats/gui/log.lua")

local settings = {}

settings.MOD_ID = "kesso247_line_manager_stats"

-- Columns, in the order of mod.json's params.
settings.COLUMNS = { "cargo", "vehicles", "aging", "balance", "line_load", "load", "condition", "age" }

-- The names of the columns, as the params in mod.json (strings.json translates them).
local NAMES = {
	cargo = function() return _("Cargo Icons") end,
	vehicles = function() return _("Vehicle Count") end,
	aging = function() return _("Aging Vehicles") end,
	balance = function() return _("12-Month Balance") end,
	line_load = function() return _("Line Load") end,
	load = function() return _("Vehicle Load") end,
	condition = function() return _("Vehicle Condition") end,
	age = function() return _("Vehicle Age") end,
}

-- What each column does: the params' tooltips in mod.json.
local DESCRIPTIONS = {
	cargo = function() return _('Line rows: icons of what the line carries, passengers first. With more than three cargo types, two icons and "+N"; hover over an icon or "+N" for the cargo names.') end,
	vehicles = function() return _("Line rows: the number of vehicles on the line. A line without vehicles shows a red 0.") end,
	aging = function() return _("Line rows: turns the vehicle count orange when vehicles are past their lifespan. Hover to see how many. Needs Vehicle Count.") end,
	balance = function() return _("Line rows: the line's profit or loss over the last 12 months, red when negative. Grey for a line younger than a year, whose figure covers only part of the period; hover for the exact amount and the line's age.") end,
	line_load = function() return _("Line rows: how full all the vehicles of the line are right now, in percent of their capacity. Blank for a line without capacity.") end,
	load = function() return _("Vehicle rows: how full the vehicle is right now, in percent of its capacity. Blank for a vehicle without capacity.") end,
	condition = function() return _("Vehicle rows: the condition icon from the vehicle window. For a train, the average over its parts.") end,
	age = function() return _("Vehicle rows: the vehicle's age, red once its lifespan is reached. Hover to see how much of the lifespan is used.") end,
}

local ON, OFF = 1, 2
local HOST = "tuatara_mod_settings"
local HUB_FIELD = "tuataraModSettings"
local SAVE_VERSION = "1"
local API_VERSION = 1

local params -- this mod's params once read; false when they could not be read
local host -- whether Mod Settings is in the game, once read
local registered = false -- the page was handed to Mod Settings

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

--- Whether at least one of `columns` is on in the Settings.
function settings.any_configured(columns)
	for _i, column in ipairs(columns) do
		if settings.configured(column) then return true end
	end
	return false
end

--- Bumped on every change of a switch, so a row that shows the columns draws them anew.
function settings.revision()
	return revision
end

--- Whether Mod Settings is in the game with its button on (its "settingsButton" param: 1 = Off;
-- a missing value counts as On, as Mod Settings itself reads it).
function settings.host_present()
	if host ~= nil then return host end
	local all = read_all()
	local values = all and all[HOST] or nil
	if type(values) ~= "table" then
		host = false
	else
		local button = tonumber(values.settingsButton)
		host = button == nil or button ~= 1
	end
	return host
end

--- Whether the columns can be switched in this game: the page is in Mod Settings' hub and the
-- columns are in the Line Manager.
function settings.switchable()
	return registered and unavailable == nil
end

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

--- Switches `column` on (true) or off (false) from the Mod Settings window.
function settings.set(column, on)
	if not known(column) or unavailable ~= nil or type(on) ~= "boolean" then return end
	if settings.enabled(column) == on then return end
	if store(column, on and ON or OFF) then
		dirty = true
		revision = revision + 1
	end
end

--- Reads the switches kept in the save, once (Mod Settings calls it on the main thread).
function settings.load()
	if loaded or save_failed then return end
	local ok, data = pcall(function() return api.gui.game.getGuiSaveData(settings.MOD_ID) end)
	if not ok then
		save_failed = true
		log.once("could not read the switches kept in the save, nothing is saved this session (" .. tostring(data) .. ")")
		return
	end
	loaded = true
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

--- Writes a change into the save (Mod Settings calls it every frame, on the main thread).
function settings.step()
	if not dirty or not loaded or save_failed then return end
	dirty = false
	local parts = {}
	for _i, column in ipairs(settings.COLUMNS) do
		if switched[column] ~= nil then parts[#parts + 1] = column .. "=" .. tostring(switched[column]) end
	end
	-- this mod keeps nothing else in its GUI save data, so the table is written whole
	local ok, err = pcall(function()
		api.gui.game.setGuiSaveData(settings.MOD_ID, { switchesVersion = SAVE_VERSION, switches = table.concat(parts, ";") })
	end)
	if not ok then
		save_failed = true
		log.once("could not keep the switches in the save, nothing is saved this session (" .. tostring(err) .. ")")
	end
end


local function page()
	local list = {}
	for _i, column in ipairs(settings.COLUMNS) do
		list[#list + 1] = {
			key = "lms_" .. column,
			name = NAMES[column],
			description = DESCRIPTIONS[column],
			kind = "toggle",
			get = function() return settings.enabled(column) end,
			set = function(value) settings.set(column, value) end,
			available = function() return unavailable == nil end,
			unavailableReason = function() return unavailable and unavailable() or "" end,
		}
	end
	return {
		modId = settings.MOD_ID,
		name = function() return "Line Manager Stats" end,
		tags = { "Enhancement" },
		settings = list,
		load = settings.load,
		step = settings.step,
		revision = settings.revision,
	}
end

--- Hands Mod Settings this mod's page when Mod Settings is in the game; true when handed.
function settings.register()
	if not settings.host_present() then return false end
	-- the game's react module, the one this mod's recipes register with (require caches the module,
	-- so this is the instance the game uses)
	local react = require("::/gui/main/react.lua")
	if type(react) ~= "table" then error("the game's react module was not found") end
	local hub = react[HUB_FIELD]
	if hub == nil then
		hub = { apiVersion = API_VERSION, pages = {}, revision = 0 }
		react[HUB_FIELD] = hub
	end
	if hub.apiVersion ~= nil and tonumber(hub.apiVersion) ~= API_VERSION then
		log.once("Mod Settings speaks API version " .. tostring(hub.apiVersion) .. ", not " .. API_VERSION
			.. "; the columns follow the mod's settings")
		return false
	end
	if type(hub.pages) ~= "table" then hub.pages = {} end
	hub.pages[settings.MOD_ID] = page()
	hub.revision = (tonumber(hub.revision) or 0) + 1
	registered = true
	return true
end

--- Forgets everything read and switched, so the next question starts anew (specs).
function settings.reset()
	params, host, registered = nil, nil, false
	switched, dirty, loaded, save_failed, unavailable, revision = {}, false, false, false, nil, 0
end

return settings
