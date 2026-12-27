--- SJ Line Manager UI by ScramJet (mod id scramjet_line_view, read at its revision 31) puts its own
-- cargo icons, vehicle count and balance into the line rows, beside this mod's columns. The two replace
-- different things, so neither mod notices the other. This module says which of this mod's columns SJ
-- already shows; rows.lua leaves those out. (rows.css.lua lets the window grow as wide as SJ asks;
-- window.lua counts only the columns SJ doesn't show.)
-- SJ puts its cargo icons into a row only while the game draws that row, so for them the switch alone does
-- not tell what a row shows: see sj.icons_drawn and sj.keep.
-- Main thread only (SJ's option store asks for that): called while a row or a window renders, or from
-- react.onStep. Only sj.revision may be called from a step timer.
local sj = {}

local MOD = "scramjet_line_view"
local MENU = "scramjet_mod_menu" -- SJ Options, whose values win over the mod list's

-- this mod's column -> SJ's switch for its own version; true when it has none
local SHOWN_BY = { cargo = "line_icons", vehicles = true, aging = true, balance = "short_balance" }

local function switched_on(all, key)
	local own = all[MOD]
	local on = not (type(own) == "table" and own[key] == 1) -- SJ's params: 1 = Off, 2 = On
	if all[MENU] ~= nil then
		local ok, value = pcall(function() return require(MENU .. "::/gui/sjm_store.lua").resolve(MOD, key, on) end)
		if ok and type(value) == "boolean" then return value end
	end
	return on
end

local function read()
	local ok, all = pcall(function() return api.engine.config.getModParams() end)
	local result = {}
	if not ok or type(all) ~= "table" or all[MOD] == nil or not switched_on(all, "enabled") then return result end
	for column, key in pairs(SHOWN_BY) do
		result[column] = key == true or switched_on(all, key)
	end
	return result
end

local MAX_AGE = 0.5 -- seconds; SJ's options can change while the game runs, and every line row asks
-- How SJ follows its cargo switch (alv_icons.script.lua, revision 31), in seconds. Check when SJ updates.
local SJ_CACHE = 1 -- it goes on with the switch it read, also in a row drawn meanwhile
local SJ_REFILL = 6 -- icons already in a row look at the switch only every 5.5 seconds or so

local cached, at
local icons_since -- when SJ's cargo icons were first seen on after being off; nil while they are off
local icons_settled = false -- for longer than SJ_REFILL
local revision = 0

local function same(a, b)
	for column in pairs(SHOWN_BY) do
		if (a[column] or false) ~= (b[column] or false) then return false end
	end
	return true
end

-- Seconds. Not os.clock alone: that is the processor's time, which can run faster than the player's.
local function seconds()
	local ok, value = pcall(function() return api.util.getApplicationTime() end)
	if ok and type(value) == "number" then return value end
	return os.clock()
end

local function on_for(time)
	return icons_since ~= nil and seconds() - icons_since > time
end

local function update(max_age)
	local now = seconds()
	if cached == nil or now < at or now - at > max_age then
		local before, last = cached, at
		cached, at = read(), now
		if not cached.cargo then
			icons_since = nil
		elseif before == nil then
			icons_since = -math.huge -- never seen off
		elseif icons_since == nil or icons_since > now then
			-- After a longer pause the Line Manager was closed: no row was drawn, so SJ holds no older "off" either
			icons_since = now - last > SJ_CACHE and last or now
		end
		if before == nil or not same(before, cached) then revision = revision + 1 end
	end
	local settled = on_for(SJ_REFILL)
	if settled ~= icons_settled then icons_settled, revision = settled, revision + 1 end
end

--- The columns SJ shows now, as a set (empty without SJ).
function sj.columns()
	update(MAX_AGE)
	return cached
end

--- A number that goes up when sj.columns or sj.icons_on changes its answer. It reads nothing, so a step
-- timer can call it; window.lua keeps the answers fresh while the Line Manager is open.
function sj.revision() return revision end

--- Whether SJ's cargo icons are on, and have been for long enough to be back in the rows that hold them.
function sj.icons_on()
	update(MAX_AGE)
	return icons_settled
end

--- For a row while the game draws it: whether SJ surely puts its cargo icons into it. Reads SJ's options
-- anew, so that this mod never misses an "off" that SJ sees in the same row.
function sj.icons_drawn()
	update(0)
	return on_for(SJ_CACHE)
end

local keepers = setmetatable({}, { __mode = "k" }) -- rows that are gone drop out

--- Notes whether a row (`key`, a table of its own) shows this mod's cargo icons although SJ's are on.
function sj.keep(key, keeps) keepers[key] = keeps and true or nil end

--- Whether any row does: the window then needs room for them.
function sj.kept() return next(keepers) ~= nil end

--- Whether SJ shows any of this mod's columns.
function sj.active() return next(sj.columns()) ~= nil end

return sj
