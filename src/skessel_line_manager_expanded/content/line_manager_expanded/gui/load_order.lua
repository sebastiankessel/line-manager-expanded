-- Adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/priority.lua (learn_mods, mod_of, calling_mod), commit
-- fad37645c118ca1289fc86528469d81781d929df.
-- Copyright (c) 2026 maxblan. MIT License: see LICENSE_THIRD_PARTY.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- Which mods come first in the mod list, and which mod made the current call.
--
-- Positions: generic resource ids are handed out in loading order, the game's own first, then mod by
-- mod in mod-list order, and every resource name starts with "<mod id>::" (observed in game, build
-- 40444). A mod's position is its smallest id among the react-replacement-config resources.
-- Callers: debug.getinfo gives "<mod id>::/path" as the source of every mod's script and module
-- ("::/path" for the game's own, "=[C]" for C functions; observed in game, build 40444).
local load_order = {}

local MOD_ID = "skessel_line_manager_expanded"

local positions = {}

--- Reads the mod positions. Raises when the resources cannot be read (positions stay empty).
function load_order.learn()
	positions = {}
	local found = {}
	for _i, id in ipairs(api.res.genericRep.getAllOfType("react-replacement-config")) do
		local name = api.res.genericRep.getName(id)
		local mod = type(name) == "string" and name:match("^(.-)::") or nil
		if mod and mod ~= "" and (found[mod] == nil or id < found[mod]) then found[mod] = id end
	end
	positions = found
end

--- The position of `mod` in the mod list (smaller comes first), or nil when unknown.
function load_order.position(mod)
	return positions[mod]
end

--- Whether mod `a` comes before mod `b` in the mod list; nil when either is unknown.
function load_order.comes_before(a, b)
	local pa, pb = positions[a], positions[b]
	if pa == nil or pb == nil then return nil end
	return pa < pb
end

--- The mod a source belongs to: its id, "" for the game's own files, nil when it names none.
function load_order.mod_of(source)
	if type(source) ~= "string" then return nil end
	return source:gsub("^@", ""):match("^([%w_]*)::/")
end

--- The mod that made the current call: the nearest frame on the stack that belongs to a mod other
-- than this one and the game; nil when there is none or the debug library is missing.
function load_order.caller_mod()
	if type(debug) ~= "table" or type(debug.getinfo) ~= "function" then return nil end
	for level = 2, 40 do
		local ok, info = pcall(debug.getinfo, level, "S")
		if not ok or type(info) ~= "table" then return nil end
		local mod = load_order.mod_of(info.source)
		if mod and mod ~= "" and mod ~= MOD_ID then return mod end
	end
	return nil
end

return load_order
