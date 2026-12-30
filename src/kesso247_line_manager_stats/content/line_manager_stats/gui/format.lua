-- cargo_slots and lifetime are adapted from UI Overhaul by maxblan
-- (https://github.com/maxblan/ui-overhaul), src/ui_overhaul/content/ui_overhaul/gui/line_cargo.lua and
-- lvm_rows.lua, commit fad37645c118ca1289fc86528469d81781d929df.
-- Copyright (c) 2026 maxblan. MIT License: see license_third_party.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The rules for what the row columns show, without any engine access.
local format = {}

--- Splits cargo ids into the icons shown and the rest behind a "+N". When they do not all fit, the
-- last slot holds the "+N".
function format.cargo_slots(ids, slots)
	local shown, more = {}, {}
	local fit = #ids <= slots and slots or slots - 1
	for i, id in ipairs(ids) do
		if i <= fit then shown[#shown + 1] = id else more[#more + 1] = id end
	end
	return shown, more
end

--- Whether a vehicle's lifespan is reached and, if not, the share of it used so far. As in the game's
-- vehicle table, a model without a lifespan (0, some modded models) counts as reached, so nothing is
-- divided by it.
function format.lifetime(purchase, lifespan, now)
	if lifespan <= 0 or now >= purchase + lifespan then return true, nil end
	return false, (now - purchase) / lifespan
end

--- Whole months since `oldest` (game time, ms); nil when the age is not known.
function format.months_old(oldest, now, year_ms)
	if oldest == nil then return nil end
	return math.floor((now - oldest) * 12 / year_ms)
end

--- How a language with several plurals counts `years`: "one" (only 1), "few" (ends in 1 to 4, but not 11 to
-- 14: Russian writes 22 with another word than 25) or "many".
function format.years_form(years)
	if years == 1 then return "one" end
	local last, teens = years % 10, math.floor(years % 100 / 10) == 1
	if last >= 1 and last <= 4 and not teens then return "few" end
	return "many"
end

--- Whether a line is younger than a year, so its balance covers only part of the period.
function format.is_young(oldest, now, year_ms)
	return oldest ~= nil and now - oldest < year_ms
end

--- How the balance is shown: "young" (grey) wins over "negative" (red).
function format.balance_style(balance, young)
	if young then return "young" end
	if balance < 0 then return "negative" end
	return "normal"
end

--- How the vehicle count is shown: a line without vehicles stands out in red, one with `aging`
-- vehicles (past their lifespan) in orange.
function format.count_style(count, aging)
	if count == 0 then return "negative" end
	if aging and aging > 0 then return "aging" end
	return "normal"
end

--- How full a vehicle or a line is (0..1); nil without capacity.
function format.load_fraction(load, capacity)
	if capacity <= 0 then return nil end
	return load / capacity
end

local TREND_MARGIN = 0.1 -- a smaller change than this share of the earlier figure counts as steady

--- Where the balance is heading, against the 12 months before: "up", "down" or "steady"; nil when the
-- earlier figure is not known.
function format.trend(balance, previous)
	if previous == nil then return nil end
	local change = balance - previous
	local margin = math.abs(previous) * TREND_MARGIN
	if change > margin then return "up" end
	if change < -margin then return "down" end
	return "steady"
end

local FULL = 0.9 -- from this load on, passengers left behind mean the line needs more room
local EMPTY = 0.25 -- below this load, an extra reason on a line that already has a marker

--- Whether a line needs attention: "problem" (red), "warning" (orange) or nil, and the reasons, the
-- gravest first. `line` has vehicles, aging, balance, young and, when known, load, capacity and waiting.
--   red:    no vehicles, or a loss over the last 12 months (not for a line younger than a year)
--   orange: at least half the vehicles past their lifespan, or nearly full with more passengers
--           waiting than all its vehicles can hold
-- A few old vehicles or a low load (which can be chance) are only reasons beside one of these.
-- `on` (column -> true; nil: all) are the columns that are switched on. What is off is no reason and gives no
-- marker (Seb, 2026-12-27). With the vehicle count off, nothing turns orange for a few old vehicles, so one is enough.
function format.health(line, on)
	on = on or { vehicles = true, aging = true, balance = true, line_load = true, waiting = true }
	if line.vehicles == 0 then
		if on.vehicles then return "problem", { "no_vehicles" } end
		return nil, {}
	end
	local loss = on.balance and line.balance < 0 and not line.young
	local aging = on.aging and line.aging or 0
	local fraction = line.capacity and format.load_fraction(line.load, line.capacity)
	local crowded = on.waiting and fraction ~= nil and fraction >= FULL and line.waiting ~= nil and line.waiting > line.capacity
	local old = aging > 0 and (aging * 2 >= line.vehicles or not on.vehicles)
	if not (loss or crowded or old) then return nil, {} end
	local reasons = {}
	if loss then reasons[#reasons + 1] = "loss" end
	if crowded then reasons[#reasons + 1] = "crowded" end
	if aging > 0 then reasons[#reasons + 1] = "aging" end
	if on.line_load and fraction ~= nil and fraction < EMPTY then reasons[#reasons + 1] = "empty" end
	return loss and "problem" or "warning", reasons
end

return format
