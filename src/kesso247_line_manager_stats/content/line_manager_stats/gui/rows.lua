-- Adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/lvm_rows.lua, commit
-- fad37645c118ca1289fc86528469d81781d929df. Changed: the build-40444 params of the widget, one
-- setting per column, young and empty lines, no status tooltip on vehicle rows.
-- Copyright (c) 2026 maxblan. MIT License: see license_third_party.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The columns in the Line Manager's rows:
--   line rows:    the health marker (a triangle, only on a line that needs attention), cargo icons, vehicle count (red at 0, orange with vehicles past their lifespan),
--                 the 12-month balance (red when negative, grey for a line younger than a year),
--                 its trend (an arrow against the 12 months before), the load of all its vehicles (in % of their
--                 capacity) and the passengers waiting for it
--   vehicle rows: load (in % of the capacity), the condition icon and the age (red once the lifespan
--                 is reached)
-- Replaces the exported base recipe line_react_util.ManagerNotificationWidget, which the game renders
-- at the end of every line, depot and vehicle row; the game's own problem icons stay after ours.
-- Since build 40444 the widget takes { entity, persistingEntity2NotificationRef }: the original is
-- called with exactly the params it was given.
local react = require("::/gui/main/react.lua")
local builtin = require("::/gui/main/builtin.lua")
local engine_react_util = require("::/gui/main/engine_react_util.tl")
local line_react_util = require("::/gui/line_vehicle_mgmt/line_react_util.tl")
local vehicle_util = require("::/gui/line_vehicle_mgmt/vehicle_util.tl")
local lang_util = require("::/scripts/lang_util.tl")
local cargo_react_util = require("::/gui/main/cargo_react_util.tl")
local format = require("kesso247_line_manager_stats::/line_manager_stats/gui/format.lua")
local line_data = require("kesso247_line_manager_stats::/line_manager_stats/gui/line_data.lua")
local vehicle_data = require("kesso247_line_manager_stats::/line_manager_stats/gui/vehicle_data.lua")
local settings = require("kesso247_line_manager_stats::/line_manager_stats/gui/settings.lua")
local sj_line_view = require("kesso247_line_manager_stats::/line_manager_stats/gui/sj_line_view.lua")
local log = require("kesso247_line_manager_stats::/line_manager_stats/gui/log.lua")

local rows = {}

local REFRESH = 2.0 -- seconds; the Line Manager can show many rows
local CARGO_SLOTS = 3 -- icons that fit the cargo column; with more cargo, 2 icons and "+N"
-- "aging" is no column of its own: it colours the vehicle count
local LINE_COLUMNS = { "health", "cargo", "vehicles", "balance", "trend", "line_load", "waiting" }
local VEHICLE_COLUMNS = { "load", "condition", "age" }
local ICONS = "kesso247_line_manager_stats::/line_manager_stats/gui/" -- drawn by tools/art/make_row_icons.py

-- the base recipe as the module holds it while this mod loads (before any replacement)
local widget = line_react_util.ManagerNotificationWidget

local function horizontal(children, class)
	return builtin.BoxLayout{ meta = { class = class }, orientation = builtin.type.Orientation.Horizontal,
		children = children }
end

local function text(value, class, tooltip)
	return builtin.TextView{ meta = { class = class, tooltip = tooltip }, text = value }
end

local function now()
	return api.engine.getComponent(api.engine.util.getWorld(), api.type.ComponentType.GAME_TIME).gameTime
end

--- Plain data for a row (engine reads only: runs in the timer callback).
-- Each result names its entity: the list can reuse a row for another entity, and until the timer
-- reads again the state still holds the previous entity's figures. Each also carries the settings'
-- revision, so a column switched in the settings window shows or goes at the next read (the
-- timer keeps a state only when it differs from the last one). The same goes for SJ's switches; only
-- their number is read here, because this does not run on the main thread.
local function read(entity)
	local rev = settings.revision() .. "/" .. sj_line_view.revision()
	if line_data.is_line(entity) then
		if not settings.any(LINE_COLUMNS) then return { entity = entity, kind = "off", rev = rev } end
		local t = now()
		local d = line_data.read(entity, t, {
			load = settings.enabled("line_load") or (settings.enabled("health") and settings.enabled("waiting")),
			waiting = settings.enabled("waiting"),
			previous = settings.enabled("trend"),
		})
		return d and { entity = entity, kind = "line", data = d, now = t, year = api.util.getDefaultYearDuration(),
			rev = rev } or nil
	end
	if vehicle_data.is_vehicle(entity) then
		if not settings.any(VEHICLE_COLUMNS) then return { entity = entity, kind = "off", rev = rev } end
		local d = vehicle_data.read(entity)
		return d and { entity = entity, kind = "vehicle", data = d, now = now(), rev = rev } or nil
	end
	return nil
end

local function cargo_column(ids)
	local shown, more = format.cargo_slots(ids, CARGO_SLOTS)
	local children = {}
	for _i, id in ipairs(shown) do
		children[#children + 1] = cargo_react_util.makeCargoIcon(id, "lms-cargo-icon")
	end
	if #more > 0 then
		local names = {}
		for i, id in ipairs(more) do names[i] = api.res.cargoTypeRep.get(id).name end
		children[#children + 1] = text("+" .. tostring(#more), "font-scale-body, lms-cargo-more",
			table.concat(names, ", "))
	end
	return builtin.Component{ meta = { class = "lms-cargo" }, layout = horizontal(children, "lms-cargo-icons") }
end

local function age_text(months)
	if months <= 0 then return _("Line is less than a month old") end
	if months == 1 then return _("Line is 1 month old") end
	return lang_util.format(_("Line is {months} months old"), { months = months })
end

--- An icon in a cell of fixed width. With nothing to show it holds the same icon, invisible, so the
-- columns after it stay lined up (observed in game: a cell without an icon took no room).
local function icon_cell(cell, icon, class, tooltip)
	return builtin.Component{ meta = { class = cell }, layout = horizontal({
		builtin.ImageView{ meta = { class = class or (cell .. "-icon, lms-none"), tooltip = tooltip },
			path = ICONS .. (icon or "health.tga"), scaling = builtin.type.ImageViewScaling.AutoFit },
	}, cell) }
end

local REASONS = {
	no_vehicles = function() return _("No vehicles on this line") end,
	loss = function(d)
		return lang_util.format(_("Losing money: {amount} in the last 12 months"), { amount = api.util.formatMoney(d.balance) })
	end,
	crowded = function(d)
		return lang_util.format(_("Too full: {waiting} passengers waiting, room for {capacity} in all vehicles"),
			{ waiting = string.format("%.0f", d.waiting), capacity = string.format("%.0f", d.capacity) })
	end,
	aging = function(d)
		return lang_util.format(_("Vehicles past their lifespan: {old} of {total}"),
			{ old = tostring(d.aging), total = tostring(d.vehicles) })
	end,
	empty = function(d)
		return lang_util.format(_("Only {percent} full now"),
			{ percent = api.util.toStringPercentPrecision(format.load_fraction(d.load, d.capacity), 0) })
	end,
}

local function health_column(d, young)
	local on = {}
	for _i, column in ipairs(settings.LINE_COLUMNS) do on[column] = settings.enabled(column) end
	local level, reasons = format.health({ vehicles = d.vehicles, aging = d.aging, balance = d.balance, young = young,
		load = d.load, capacity = d.capacity, waiting = d.waiting }, on)
	if level == nil then return icon_cell("lms-health") end
	local lines = {}
	for i, reason in ipairs(reasons) do lines[i] = REASONS[reason](d) end
	return icon_cell("lms-health", "health.tga", "lms-health-icon, lms-" .. level, table.concat(lines, "\n"))
end

local function trend_column(d)
	local trend = format.trend(d.balance, d.previous)
	if trend == nil then return icon_cell("lms-trend") end
	return icon_cell("lms-trend", "trend_" .. trend .. ".tga", "lms-trend-icon, lms-" .. trend,
		_("Profit or loss in the last 12 months") .. ": " .. api.util.formatMoney(d.balance) .. "\n"
			.. _("Profit or loss in the 12 months before") .. ": " .. api.util.formatMoney(d.previous))
end

--- `sj_icons`: SJ put its cargo icons into this row when the game drew it. Without them ours stay, even
-- when SJ's switch is on by now: SJ adds its icons only when the row is drawn again. `key`: the row's own table.
local function render_line(r, sj_icons, key)
	local d = r.data
	local children = {}
	local young = format.is_young(d.oldest, r.now, r.year)
	local elsewhere = sj_line_view.columns() -- shown by another mod in the same row
	if settings.enabled("health") then children[#children + 1] = health_column(d, young) end
	local cargo = settings.enabled("cargo") and not (sj_icons and sj_line_view.icons_on())
	if cargo then children[#children + 1] = cargo_column(d.cargo) end
	sj_line_view.keep(key, cargo and elsewhere.cargo)
	if settings.enabled("vehicles") and not elsewhere.vehicles then
		local style = format.count_style(d.vehicles, settings.enabled("aging") and d.aging or 0)
		local class, tooltip = "font-scale-body, lms-count", _("Vehicles")
		if style == "negative" then class = "font-scale-body, negative, lms-count" end
		if style == "aging" then
			class = "font-scale-body, lms-aging, lms-count"
			tooltip = tooltip .. "\n" .. lang_util.format(_("Past their lifespan: {old} of {total}"),
				{ old = tostring(d.aging), total = tostring(d.vehicles) })
		end
		children[#children + 1] = text(tostring(d.vehicles), class, tooltip)
	end
	if settings.enabled("balance") and not elsewhere.balance then
		local style = format.balance_style(d.balance, young)
		local class = "font-scale-body, lms-money"
		if style == "negative" then class = "font-scale-body, negative, lms-money" end
		if style == "young" then class = "font-scale-body, lms-young, lms-money" end
		local tooltip = _("Profit or loss in the last 12 months") .. ": " .. api.util.formatMoney(d.balance)
		if young then tooltip = tooltip .. "\n" .. age_text(format.months_old(d.oldest, r.now, r.year)) end
		children[#children + 1] = text(api.util.getAppConfig().moneyPrefix .. api.util.formatKMB(d.balance),
			class, tooltip)
	end
	if settings.enabled("trend") then children[#children + 1] = trend_column(d) end
	if settings.enabled("line_load") then
		-- blank without capacity, and until the first read after the column is switched on
		local fraction = d.capacity and format.load_fraction(d.load, d.capacity)
		children[#children + 1] = text(fraction and api.util.toStringPercentPrecision(fraction, 0) or "",
			"font-scale-body, lms-load", fraction and lang_util.format(_("On board now: {load} of {capacity}"),
				{ load = string.format("%.0f", d.load), capacity = string.format("%.0f", d.capacity) }) or nil)
	end
	if settings.enabled("waiting") then
		-- blank for a line without passengers, or with a broken stop
		local tooltip = d.waiting and _("Passengers waiting for this line now") or nil
		children[#children + 1] = horizontal({
			d.waiting and icon_cell("lms-queue", "waiting.tga", "lms-queue-icon, lms-grey", tooltip) or icon_cell("lms-queue"),
			text(d.waiting and string.format("%.0f", d.waiting) or "", "font-scale-body, lms-waiting", tooltip),
		}, "lms-queued")
	end
	return horizontal(children, "lms-info")
end

local YEARS = {
	one = function() return _("1 y") end,
	few = function() return _("{years} y (number ends in 1 to 4)") end,
	many = function() return _("{years} y") end,
}

--- The age as short as the column shows it, or nil under a year: the game's own text stays then. `full` is
-- that text ("79 years"); its number is used, so the two never differ.
local function short_age(full, purchase, now)
	local years = math.floor((now - purchase) / api.util.getDefaultYearDuration())
	if years < 1 then return nil end
	years = tonumber(full:match("%d+")) or years
	return lang_util.format(YEARS[format.years_form(years)](), { years = tostring(years) })
end

local function render_vehicle(r)
	local d = r.data
	local children = {}
	if settings.enabled("load") then
		local fraction = format.load_fraction(d.load, d.capacity)
		children[#children + 1] = text(fraction and api.util.toStringPercentPrecision(fraction, 0) or "",
			"font-scale-body, lms-load")
	end
	if settings.enabled("condition") then
		if d.condition then
			children[#children + 1] = builtin.ImageView{ meta = { class = "lms-condition" },
				path = vehicle_util.getConditionIcon(d.condition), scaling = builtin.type.ImageViewScaling.AutoFit }
		else
			children[#children + 1] = builtin.Component{ meta = { class = "lms-condition" } }
		end
	end
	if settings.enabled("age") then
		local reached, used = format.lifetime(d.purchase, d.lifespan, r.now)
		-- `used` is nil exactly when the lifespan is reached
		local tooltip = used and lang_util.format(_("{total} of Lifetime ({age} Remaining)"), {
			total = api.util.toStringPercentPrecision(used, 0),
			age = api.engine.util.formatAge(r.now, d.purchase + d.lifespan),
		}) or _("Lifetime Reached")
		local full = api.engine.util.formatAge(d.purchase, r.now)
		local short = short_age(full, d.purchase, r.now)
		local class = short and "lms-age-short" or "lms-age"
		if short then tooltip = full .. "\n" .. tooltip end
		children[#children + 1] = text(short or full,
			reached and "font-scale-body, negative, " .. class or "font-scale-body, " .. class, tooltip)
	end
	return horizontal(children, "lms-info")
end

-- The row's columns. The hook comes first and is declared on every render; its callback catches
-- every error, so the hook is never left half declared. Rendering is guarded on its own.
local RowInfo = react.RegisterRecipe("LmsRowInfo", function(entity, sj_icons)
	local state = engine_react_util.useStepStateTimer(function()
		local ok, r = pcall(read, entity)
		if ok then return r end
		return { entity = entity, kind = "error", message = tostring(r) }
	end, REFRESH)
	local key = react.useState({}):old() -- the same table as long as the row lives
	local ok, node = pcall(function()
		sj_line_view.keep(key, false) -- a reused row; render_line notes it again
		local r = state:old()
		-- nothing until this row's own entity has been read (a reused row; see `read`)
		if r == nil or r.entity ~= entity then return horizontal({}, "lms-info") end
		if r.kind == "error" then
			log.once("could not read a row: " .. r.message)
			return horizontal({}, "lms-info")
		end
		-- an empty layout without lms-info's margin: the row looks as without the mod
		if r.kind == "off" then return horizontal({}, "lms-off") end
		if r.kind == "line" then return render_line(r, sj_icons, key) end
		return render_vehicle(r)
	end)
	if ok then return node end
	log.once("could not render a row: " .. tostring(node))
	return horizontal({}, "lms-info")
end)

--- Which columns a row gets: "line", "vehicle", or nil (depot rows and entities that are gone).
-- A row keeps its slot even with its columns off, because they can be switched on again while the
-- row is shown (`read` then leaves it empty).
local function row_kind(entity)
	if line_data.is_line(entity) then return "line" end
	if vehicle_data.is_vehicle(entity) then return "vehicle" end
	return nil
end

local function original(params)
	local ok, node = pcall(react.CallOriginalRecipe, widget, params)
	if ok then return node end
	log.once("the game's row icons failed: " .. tostring(node))
	return nil
end

local Replacement = react.RegisterRecipe("LmsManagerNotificationWidget", function(params)
	local children = {}
	local fits = false -- a vehicle row beside SJ: its figures line up from the right (column_widths.lua, FIT)
	local ok, err = pcall(function()
		local entity = type(params) == "table" and params.entity or params
		-- this runs when the game draws the row, as SJ's part of it does
		local kind = row_kind(entity)
		if kind then children[#children + 1] = RowInfo(entity, kind == "line" and sj_line_view.icons_drawn()) end
		fits = kind == "vehicle" and sj_line_view.active()
	end)
	if not ok then log.once("could not set up a row: " .. tostring(err)) end
	local node = original(params)
	if node ~= nil then
		local icons = builtin.BoxLayout{ meta = { class = "lms-icons" }, children = { node } }
		if fits then
			-- the same room with and without a problem icon; an image holds it open, as in icon_cell
			icons = builtin.BoxLayout{ meta = { class = "lms-problems" }, orientation = builtin.type.Orientation.Vertical, children = {
				builtin.ImageView{ meta = { class = "lms-problem-room" }, path = ICONS .. "health.tga",
					scaling = builtin.type.ImageViewScaling.AutoFit },
				icons,
			} }
		end
		children[#children + 1] = icons
	end
	return horizontal(children, "lms-row")
end)

--- Called by install.lua before the UI starts.
function rows.install(replacement_api)
	replacement_api.ReplaceRecipe(widget, Replacement)
end

return rows
