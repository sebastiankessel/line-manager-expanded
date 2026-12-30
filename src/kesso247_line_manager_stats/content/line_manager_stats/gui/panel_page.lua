--- This mod's page in K247 Control Panel (k247_client.lua says what a page is): the same switches as in the mod's own
-- window, which stays for players without the Control Panel.
local GUI = "kesso247_line_manager_stats::/line_manager_stats/gui/"
local client = require(GUI .. "k247_client.lua")
local settings = require(GUI .. "settings.lua")
local sj_line_view = require(GUI .. "sj_line_view.lua")
local panels_settings = require(GUI .. "panels_settings.lua")

local panel_page = {}

local function group(name, columns)
	local rows = {}
	for i, column in ipairs(columns) do
		rows[i] = {
			key = column, name = settings.name(column), help = settings.help(column), description = settings.description(column),
			options = { { value = false, label = _("Off") }, { value = true, label = _("On") } },
			get = function() return settings.enabled(column) end,
			set = function(on) settings.set(column, on) end,
		}
	end
	return { name = name, settings = rows }
end

-- Why the columns can't be switched, while the panels still can. The Control Panel locks a page with a problem as a whole,
-- so then the page has the panels alone, and says why above them.
local function only_panels()
	return panels_settings.note() == nil and settings.reason() or nil
end

panel_page.PAGE = {
	modId = settings.MOD_ID,
	name = "Line Insights",
	intro = function()
		local reason = only_panels()
		if reason then return reason end
		local intro = _("Hover over a column for more details.")
		local note = panels_settings.note()
		if note then intro = intro .. " " .. note end
		if not sj_line_view.active() then return intro end
		return intro .. " " .. _("SJ Line Manager UI already shows the cargo, the vehicle count and the balance, so those columns are left out here.")
	end,
	problem = function()
		if only_panels() then return nil end
		return settings.reason()
	end,
	groups = function()
		local panels = { name = _("Panels (the same in every savegame)"), settings = panels_settings.list() }
		if only_panels() then return { panels } end
		return { group(_("Line rows"), settings.LINE_COLUMNS), group(_("Vehicle rows"), settings.VEHICLE_COLUMNS), panels }
	end,
}

function panel_page.register() client.register(panel_page.PAGE) end

return panel_page
