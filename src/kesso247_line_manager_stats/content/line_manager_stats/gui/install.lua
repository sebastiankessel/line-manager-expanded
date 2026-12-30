--- Puts the columns into the Line Manager's rows, unless a mod higher in the mod list changes the
-- same rows. Runs in two react-replacement-configs (install.script.lua):
--   early (order -999999999, before ordinary mods): wraps the ReplaceRecipe of the replacement api
--     the game hands every config (the same table for all of them, observed in game) and records
--     which mods replace line_react_util.ManagerNotificationWidget.
--   late (order 999999999, after ordinary mods): replaces the widget (rows.lua) unless a recorded
--     mod comes first in the mod list. Anything that goes wrong in the check means "replace".
--     It also wraps the window's content, for its width (window.lua), and watches the game's layouts for the
--     sections of the window (panels_seam.lua).
-- A mod whose config has an even higher order still has the last word; UI Overhaul (order 1e9)
-- decides between itself and this mod in its own late config, by the same rule.
local react = require("::/gui/main/react.lua")
local line_react_util = require("::/gui/line_vehicle_mgmt/line_react_util.tl")
local load_order = require("kesso247_line_manager_stats::/line_manager_stats/gui/load_order.lua")
local settings = require("kesso247_line_manager_stats::/line_manager_stats/gui/settings.lua")
local log = require("kesso247_line_manager_stats::/line_manager_stats/gui/log.lua")

local ROWS = "kesso247_line_manager_stats::/line_manager_stats/gui/rows.lua"
local WINDOW = "kesso247_line_manager_stats::/line_manager_stats/gui/window.lua"
local PANELS = "kesso247_line_manager_stats::/line_manager_stats/gui/panels.lua"
local PANELS_SEAM = "kesso247_line_manager_stats::/line_manager_stats/gui/panels_seam.lua"

local install = {}

-- mods that replaced the widget, in call order (each once), and each one's (last) replacement
install.replacers = {}
local replacement_of = {}
-- the widget was replaced from a place on the stack that names no mod
local unknown_replacer = false

local widget = line_react_util.ManagerNotificationWidget

local function is_widget(recipe)
	if recipe == widget then return true end
	local id = react.GetRecipeId(recipe)
	return id ~= nil and id == react.GetRecipeId(widget)
end

local installing = false -- this mod's own replacement is under way

local function record(recipe, replacement)
	if installing or not is_widget(recipe) then return end
	local mod = load_order.caller_mod()
	if mod == nil then
		unknown_replacer = true
		return
	end
	if replacement_of[mod] == nil then install.replacers[#install.replacers + 1] = mod end
	replacement_of[mod] = replacement
end

--- Before ordinary mods: records who replaces the widget, and forwards every call.
function install.early(replacement_api)
	local ok, err = pcall(function()
		local base = replacement_api.ReplaceRecipe
		if type(base) ~= "function" then error("the replacement api has no ReplaceRecipe") end
		replacement_api.ReplaceRecipe = function(recipe, replacement)
			pcall(record, recipe, replacement)
			-- a tail call: this function leaves the stack before `base` runs, so a mod that wrapped
			-- ReplaceRecipe before this one (UI Overhaul) still finds the real caller on the stack
			-- (observed in game: with a plain call, UI Overhaul blamed this mod for others' calls)
			return base(recipe, replacement)
		end
	end)
	if not ok then log.once("could not watch the other mods' changes (" .. tostring(err) .. ")") end
	local found, failure = pcall(function() require(PANELS_SEAM).early() end)
	if not found then log.once("no panels: " .. tostring(failure)) end
end

local function widget_replaced()
	local id = react.GetRecipeId(widget)
	return id ~= nil and _react ~= nil and _react.recipeReplace ~= nil and _react.recipeReplace[id] ~= nil
end

--- Whether to replace: false and the mod that comes first, or true (and a log line or nil).
local function decide()
	local ok, err = pcall(load_order.learn)
	if not ok then
		return true, "could not check the mod list order (" .. tostring(err) .. "); this mod's columns are used"
	end
	local note, winner = nil, nil
	for _i, mod in ipairs(install.replacers) do
		local first = load_order.comes_before(mod, settings.MOD_ID)
		if first == true then
			-- the first-listed of the mods before this one
			if winner == nil or load_order.comes_before(mod, winner) then winner = mod end
		elseif first == nil then
			note = "could not place " .. mod .. " in the mod list; this mod's columns are used"
		end
	end
	if winner then return false, winner end
	if note == nil and (unknown_replacer or (#install.replacers == 0 and widget_replaced())) then
		note = "the rows were changed by an unknown mod; this mod's columns are used"
	end
	return true, note
end

local function other_mod_reason()
	return _("Another mod higher in the mod list changes the Line Manager rows, so this mod's columns are not shown.")
end

local function failed_reason()
	return _("The columns could not be added to the Line Manager in this game: see the game log.")
end

--- After ordinary mods: replaces the widget unless a mod that comes first changed it. Also with every
-- column off, because the settings window can switch them on while the game runs.
function install.late(replacement_api)
	local ok, err = pcall(function()
		local decided, replace, detail = pcall(decide)
		if not decided then
			replace, detail = true, "could not check the mod list order (" .. tostring(replace) .. "); this mod's columns are used"
		end
		if not replace then
			-- A mod after it may have replaced the widget again (the last replacement wins): put the
			-- first-listed mod's version back, so the mod list decides.
			installing = true
			local put_back = pcall(function() replacement_api.ReplaceRecipe(widget, replacement_of[detail]) end)
			installing = false
			if not put_back then log.once("could not put back the version of " .. detail) end
			log.once(detail .. " comes first in the mod list and changes the same rows; its version is used")
			settings.disable(other_mod_reason)
			return
		end
		if detail then log.once(detail) end
		installing = true
		local done, failure = pcall(function() require(ROWS).install(replacement_api) end)
		installing = false
		if not done then error(failure, 0) end
	end)
	if not ok then
		log.once("install failed: " .. tostring(err))
		settings.disable(failed_reason)
	end
	-- also without our columns: the window then keeps the game's width
	local sized, failure = pcall(function() require(WINDOW).install(replacement_api) end)
	if not sized then log.once("could not size the Line Manager window: " .. tostring(failure)) end
	local split, why = pcall(function() require(PANELS).install(replacement_api) end)
	if not split then log.once("no panels: " .. tostring(why)) end
end

return install
