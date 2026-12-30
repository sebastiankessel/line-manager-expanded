--- Keeps the layout of the panels: one for every save, in the game's userdata folder
-- (mod_presets/kesso247_line_manager_stats). Read once; written when a drag or a setting ends, never while one goes on.
-- A missing or broken file means the defaults. A value of the mod list belongs to a savegame, so it counts once there,
-- and again when the player changes it for that save: the save keeps the values it has seen (settings.lua).
local GUI = "kesso247_line_manager_stats::/line_manager_stats/gui/"
local panels_state = require(GUI .. "panels_state.lua")
local settings = require(GUI .. "settings.lua")
local log = require(GUI .. "log.lua")

local panels_store = {}

panels_store.DIR = "mod_presets"
panels_store.FILE = "kesso247_line_manager_stats"
panels_store.RESIZER = "hary_resizable_line_manager"
local VERSION = 1
local KEYS = { panels = "lms_panels", vehicles = "lms_panel_vehicles", stops = "lms_panel_stops" }

local state -- nil until read
local taken = false -- whether the mod list's values were looked at in this game
local can_write = true
local revision, kept = 0, 0
local blocked -- whether Resizable Line Manager is active; nil until the game can say

local function mod_params()
	local ok, all = pcall(function() return api.engine.config.getModParams() end)
	return ok and type(all) == "table" and all or nil
end

--- Whether Resizable Line Manager is active: it changes the same window, so the panels stay off.
function panels_store.blocked()
	if blocked == nil then
		local all = mod_params()
		if all == nil then return false end
		blocked = all[panels_store.RESIZER] ~= nil
		if blocked then log.once("Resizable Line Manager is active: the panels stay off, the columns work as always") end
	end
	return blocked
end

local function write()
	if not can_write then return end
	local ok, err = pcall(function()
		app.saveUserdata(panels_store.DIR, panels_store.FILE, { v = VERSION, on = state.on,
			vehicles = state.vehicles, stops = state.stops, open = state.open, mine = state.mine, width = state.width,
			side = state.side, height = state.height,
			rest_main = state.rest_main, rest_side = state.rest_side, rest_for = state.rest_for, parts = state.parts })
	end)
	if not ok then
		can_write = false
		log.once("could not keep the layout of the panels: " .. tostring(err))
	end
end

-- The file's table, or nil. Reading a missing file writes an error to the game's log, so the folder is listed first.
-- No list means that there is no folder yet. When listing fails, only trying to read tells whether there is a file.
local function read()
	local listed, names = pcall(function() return app.getAllUserdata(panels_store.DIR) end)
	local found = not listed
	if listed and type(names) == "table" then
		for _i, name in ipairs(names) do
			if (tostring(name):gsub("%.lua$", "")) == panels_store.FILE then found = true end
		end
	end
	if not found then return nil end
	local ok, value = pcall(function() return app.loadUserdata(panels_store.DIR, panels_store.FILE) end)
	if ok and type(value) == "table" then return value end
	if listed then log.once("the layout of the panels could not be read; the game's is used") end
	return nil
end

--- The layout now (panels_state.lua). Change it only with panels_store.change or, during a drag, with panels_store.live.
function panels_store.state()
	if state then return state end
	state = panels_state.clean(read())
	return state
end

--- Goes up with every change, so a recipe knows when to draw again.
function panels_store.revision() return revision end

--- Goes up with every change that is kept: not on the way of a drag, only at its end.
function panels_store.kept() return kept end

--- A change that is not kept yet: `change` gets the layout.
function panels_store.live(change)
	change(panels_store.state())
	revision = revision + 1
end

--- Keeps the layout as it is now.
function panels_store.keep()
	panels_store.state()
	kept = kept + 1
	write()
end

--- A change that is kept at once.
function panels_store.change(change)
	panels_store.live(change)
	panels_store.keep()
end

--- Takes over the mod list's values this savegame has not seen yet, once in a game (the button calls it on the game
-- step, after settings.load). When the save can't be read, nobody knows whether they are new: they count for nothing.
function panels_store.take_params()
	if taken then return end
	local readable, seen = settings.seen_params()
	if readable == nil then return end -- not read yet
	local all = readable and mod_params() or nil
	taken = true
	if all == nil then return end
	local own, now = type(all[panels_store.FILE]) == "table" and all[panels_store.FILE] or {}, {}
	for name, key in pairs(KEYS) do now[name] = tonumber(own[key]) or 1 end
	if not panels_state.are_new(now, seen) then return end
	if panels_state.take_params(panels_store.state(), now, seen) then panels_store.change(function() end) end
	settings.keep_params(now)
end

return panels_store
