--- SJ Line Manager UI by ScramJet (mod id scramjet_line_view, read at its revision 25) puts its own
-- cargo icons, vehicle count and balance into the line rows, beside this mod's columns. The two replace
-- different things, so neither mod notices the other. This module says which of this mod's columns SJ
-- already shows; rows.lua leaves those out. (rows.css.lua lets the window grow as wide as SJ asks;
-- window.lua counts only the columns SJ doesn't show.)
-- Main thread only (SJ's option store asks for that): called while a row or a window renders.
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

local cached, at

--- The columns SJ shows now, as a set (empty without SJ). Read again after two seconds, because its
-- options can change while the game runs and every line row asks.
function sj.columns()
	local now = os.clock()
	if cached == nil or now < at or now - at > 2 then cached, at = read(), now end
	return cached
end

--- Whether SJ shows any of this mod's columns.
function sj.active() return next(sj.columns()) ~= nil end

return sj
