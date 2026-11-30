-- Adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/lvm_rows.lua, commit
-- fad37645c118ca1289fc86528469d81781d929df. Changed: the build-40444 params of the widget, one
-- setting per column, young and empty lines, no status tooltip on vehicle rows.
-- Copyright (c) 2026 maxblan. MIT License: see LICENSE_THIRD_PARTY.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The columns in the Line Manager's rows:
--   line rows:    cargo icons, vehicle count (red at 0) and the 12-month balance (red when negative,
--                 grey for a line younger than a year)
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
local log = require("kesso247_line_manager_stats::/line_manager_stats/gui/log.lua")

local rows = {}

local REFRESH = 2.0 -- seconds; the Line Manager can show many rows
local CARGO_SLOTS = 3 -- icons that fit the cargo column; with more cargo, 2 icons and "+N"
local LINE_COLUMNS = { "cargo", "vehicles", "balance" }
local VEHICLE_COLUMNS = { "load", "condition", "age" }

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
local function read(entity)
	local t = now()
	if line_data.is_line(entity) then
		local d = line_data.read(entity, t)
		return d and { kind = "line", data = d, now = t, year = api.util.getDefaultYearDuration() } or nil
	end
	if vehicle_data.is_vehicle(entity) then
		local d = vehicle_data.read(entity)
		return d and { kind = "vehicle", data = d, now = t } or nil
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

local function render_line(r)
	local d = r.data
	local children = {}
	if settings.enabled("cargo") then children[#children + 1] = cargo_column(d.cargo) end
	if settings.enabled("vehicles") then
		local class = format.count_style(d.vehicles) == "negative" and "font-scale-body, negative, lms-count"
			or "font-scale-body, lms-count"
		children[#children + 1] = text(tostring(d.vehicles), class, _("Vehicles"))
	end
	if settings.enabled("balance") then
		local young = format.is_young(d.oldest, r.now, r.year)
		local style = format.balance_style(d.balance, young)
		local class = "font-scale-body, lms-money"
		if style == "negative" then class = "font-scale-body, negative, lms-money" end
		if style == "young" then class = "font-scale-body, lms-young, lms-money" end
		local tooltip = _("Profit or loss in the last 12 months") .. ": " .. api.util.formatMoney(d.balance)
		if young then tooltip = tooltip .. "\n" .. age_text(format.months_old(d.oldest, r.now, r.year)) end
		children[#children + 1] = text(api.util.getAppConfig().moneyPrefix .. api.util.formatKMB(d.balance),
			class, tooltip)
	end
	return children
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
		children[#children + 1] = text(api.engine.util.formatAge(d.purchase, r.now),
			reached and "font-scale-body, negative, lms-age" or "font-scale-body, lms-age", tooltip)
	end
	return children
end

local function original(params)
	local ok, node = pcall(react.CallOriginalRecipe, widget, params)
	if ok then return node end
	log.once("the game's row icons failed: " .. tostring(node))
	return nil
end

--- The game's own icons in a slot of fixed width, so a row with a problem icon is as wide as one
-- without: the row lines its content up from the right, and the icon moved that row's columns by
-- its width (observed in game). A Component, as only a Component takes a size from the stylesheet.
local function icons(params)
	local node = original(params)
	return builtin.Component{ meta = { class = "lms-icons" },
		layout = builtin.BoxLayout{ children = { node } } }
end

local function with_icons(columns, params)
	local children = {}
	for _i, child in ipairs(columns) do children[#children + 1] = child end
	children[#children + 1] = icons(params)
	return horizontal(children, "lms-info")
end

-- The row's columns, then the game's icons. Rules for both live under R::LmsRowInfo: rules under
-- the replacement recipe's name had no effect in game. The hook comes first and is declared on
-- every render; its callback catches every error, so the hook is never left half declared.
-- Rendering is guarded on its own; whatever fails, the game's icons are still shown.
local RowInfo = react.RegisterRecipe("LmsRowInfo", function(params)
	local entity = params.entity
	local state = engine_react_util.useStepStateTimer(function()
		local ok, r = pcall(read, entity)
		if ok then return r end
		return { kind = "error", message = tostring(r) }
	end, REFRESH)
	local ok, columns = pcall(function()
		local r = state:old()
		if r == nil then return {} end
		if r.kind == "error" then
			log.once("could not read a row: " .. r.message)
			return {}
		end
		if r.kind == "line" then return render_line(r) end
		return render_vehicle(r)
	end)
	if not ok then
		log.once("could not render a row: " .. tostring(columns))
		columns = {}
	end
	return with_icons(columns, params)
end)

--- Which columns a row gets: "line", "vehicle", or nil (depot rows, entities that are gone, rows
-- whose columns are all off).
local function row_kind(entity)
	if line_data.is_line(entity) then return settings.any(LINE_COLUMNS) and "line" or nil end
	if vehicle_data.is_vehicle(entity) then return settings.any(VEHICLE_COLUMNS) and "vehicle" or nil end
	return nil
end

local Replacement = react.RegisterRecipe("LmsManagerNotificationWidget", function(params)
	local ok, kind = pcall(function()
		local entity = type(params) == "table" and params.entity or nil
		return entity ~= nil and row_kind(entity) or nil
	end)
	if not ok then log.once("could not set up a row: " .. tostring(kind)) end
	-- a recipe must return a layout, not another recipe's node ("Recipe child must be a layout")
	if ok and kind then return horizontal({ RowInfo(params) }) end
	-- depot rows, rows without columns: the game's own widget as it is
	local node = original(params)
	return horizontal(node and { node } or {})
end)

--- Called by install.lua before the UI starts.
function rows.install(replacement_api)
	replacement_api.ReplaceRecipe(widget, Replacement)
end

return rows
