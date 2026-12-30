--- The settings of the panels, one list for the mod's own window and its page in K247 Control Panel. Each has the fields
-- of a setting there (k247_client.lua). Unlike the columns they are the same in every save.
local GUI = "kesso247_line_manager_stats::/line_manager_stats/gui/"
local store = require(GUI .. "panels_store.lua")
local panels_state = require(GUI .. "panels_state.lua")

local panels_settings = {}

local function setting(key, field, name, help, description, off, on)
	return {
		key = key, name = name, help = help, description = description,
		options = { { value = false, label = off }, { value = true, label = on } },
		get = function() return store.state()[field] end,
		set = function(value)
			if type(value) ~= "boolean" or store.state()[field] == value then return end
			store.change(function(state) panels_state.set(state, field, value) end)
		end,
	}
end

function panels_settings.list()
	return {
		setting("panels", "on", _("Panels"), _("Lets you resize the Line Manager and move its sections to a side panel."),
			_("Adds bars between the sections, a grip at the bottom right and a button to move the vehicles or the stops to a panel at the right. Off: the game's own window."),
			_("Off"), _("On")),
		setting("panel_vehicles", "vehicles", _("Vehicles"), _("Where the list of vehicles is. Needs Panels."),
			_("The button above the vehicles in the Line Manager does the same."), _("In the window"), _("Side panel")),
		setting("panel_stops", "stops", _("Stops"), _("Where the stops and the statistics of the line are. Needs Panels."),
			_("The button above the stops in the Line Manager does the same."), _("In the window"), _("Side panel")),
		setting("panel_open", "open", _("Side panel"), _("Shows or hides the panel at the right."),
			_("The tab at the right edge of the Line Manager does the same. A hidden panel keeps its sections."),
			_("Hidden"), _("Shown")),
		setting("panel_sizes", "mine", _("Sizes"), _("Your own sizes, or the sizes of the game."),
			_("When you drag a bar or the grip, this changes to My sizes. A drag that begins at the game's sizes starts new sizes of yours."),
			_("The game's"), _("My sizes")),
	}
end

--- A text for the player when the panels can't be used in this game, or nil.
function panels_settings.note()
	if not store.blocked() then return nil end
	return _("Resizable Line Manager is active. Turn it off in the mod list to use the panels.")
end

return panels_settings
