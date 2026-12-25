-- cargo_types is adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/line_cargo.lua and lvm_rows.lua (`read`), commit
-- fad37645c118ca1289fc86528469d81781d929df.
-- Copyright (c) 2026 maxblan. MIT License: see license_third_party.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The figures of a Line Manager line row, read from the engine. Engine reads only: this runs in a
-- timer callback, where GUI-thread functions such as _() must not be called.
local cargo_util = require("::/gui/main/cargo_util.tl")
local vehicle_util = require("::/gui/line_vehicle_mgmt/vehicle_util.tl")
local format = require("kesso247_line_manager_stats::/line_manager_stats/gui/format.lua")
local vehicle_data = require("kesso247_line_manager_stats::/line_manager_stats/gui/vehicle_data.lua")

local line_data = {}

--- Whether `entity` is a line.
function line_data.is_line(entity)
	return api.engine.entityExists(entity)
		and api.engine.getComponent(entity, api.type.ComponentType.LINE) ~= nil
end

--- Cargo type ids a line carries, passengers first: the capacities of its vehicles, sorted as the
-- line's header in the Line Manager sorts them. A line without vehicles falls back to the cargo its
-- stops are set to load.
function line_data.cargo_types(line)
	local ids = cargo_util.getSortedProducedCargoTypes(
		{ lineEntity = line, getTendency = true, showEmpty = true }, "CAPACITY", true, nil, true)
	local result = {}
	for i, id in ipairs(ids or {}) do result[i] = id end
	if #result > 0 then return result end

	local component = api.engine.getComponent(line, api.type.ComponentType.LINE)
	local seen = {}
	for _i, stop in ipairs(component and component.stops or {}) do
		for index, load in ipairs(stop.stopConfig and stop.stopConfig.load or {}) do
			local id = index - 1 -- an id vector: index - 1 is the cargo type id
			if load and not seen[id] and api.engine.util.stock.isCargoTypeCurrentlyProduced(id) then
				seen[id] = true
				result[#result + 1] = id
			end
		end
	end
	table.sort(result)
	local passengers = cargo_util.getPassengerCargoTypeId()
	if seen[passengers] then
		for i, id in ipairs(result) do
			if id == passengers then table.remove(result, i) break end
		end
		table.insert(result, 1, passengers)
	end
	return result
end

--- What the line's vehicles tell: `oldest`, the oldest purchase time (the game records no creation
-- date for a line; nil for a line without vehicles), and `aging`, how many are past their lifespan
-- (by the rule that turns a vehicle row's age red). With `with_load` also `load` and `capacity`,
-- summed over the vehicles.
local function read_vehicles(vehicles, now, with_load)
	local result = { aging = 0 }
	if with_load then result.load, result.capacity = 0, 0 end
	for _i, vehicle in ipairs(vehicles) do
		local tv = api.engine.entityExists(vehicle)
			and api.engine.getComponent(vehicle, api.type.ComponentType.TRANSPORT_VEHICLE) or nil
		if tv then
			local purchase_and_lifespan = vehicle_util.getMinPurchaseTimeAndLifespan(tv)
			local purchase, lifespan = purchase_and_lifespan[1], purchase_and_lifespan[2]
			if purchase and (result.oldest == nil or purchase < result.oldest) then result.oldest = purchase end
			if purchase and lifespan and format.lifetime(purchase, lifespan, now) then result.aging = result.aging + 1 end
			if with_load then
				local load, capacity = vehicle_data.load(vehicle)
				result.load, result.capacity = result.load + load, result.capacity + capacity
			end
		end
	end
	return result
end

--- Whether every station and terminal a stop points to still exists. A line can keep a stop whose
-- station was bulldozed or rebuilt smaller, and asking the game about such a stop can crash it, which
-- pcall cannot catch (seen by Seb's TF3 dashboard with the game's other line functions).
local function stop_is_whole(stop)
	local group = stop.stationGroup and api.engine.entityExists(stop.stationGroup)
		and api.engine.getComponent(stop.stationGroup, api.type.ComponentType.STATION_GROUP) or nil
	if not group or #group.stations == 0 then return false end
	for _i, station in ipairs(group.stations) do
		if not api.engine.entityExists(station) then return false end
	end
	local function has_terminal(station_index, terminal_index) -- both from 0
		local entity = group.stations[station_index + 1]
		local station = entity and api.engine.getComponent(entity, api.type.ComponentType.STATION)
		return station ~= nil and terminal_index >= 0 and terminal_index < #station.terminals
	end
	if not has_terminal(stop.station, stop.terminal) then return false end
	for _i, other in ipairs(stop.alternativeTerminals or {}) do
		if not has_terminal(other.station, other.terminal) then return false end
	end
	return true
end

--- The passengers waiting for `line`, summed over its stops: the figure the game's station window
-- shows per stop. nil when a stop is broken, because the sum would be too low.
function line_data.waiting(line)
	local component = api.engine.getComponent(line, api.type.ComponentType.LINE)
	local passengers = cargo_util.getPassengerCargoTypeId()
	local stops = component and component.stops or {}
	for _i, stop in ipairs(stops) do
		if not stop_is_whole(stop) then return nil end
	end
	local total = 0
	for i in ipairs(stops) do
		total = total + (api.engine.util.cargo.getCargoQualityDataAtStop(line, i - 1, passengers).countTotal or 0)
	end
	return total
end

-- line -> { at, balance }: the earlier year hardly changes, so it is read once a game month
local previous_cache = {}

local function balance_between(line, from, to)
	return api.engine.util.finance.calculateBalance({ line }, from, to, true)
end

--- The line's balance over the 12 months before the last 12, or nil when it did not run through all of
-- them. `oldest` is its oldest vehicle's purchase; when that is too recent (all vehicles replaced),
-- a balance in the year before shows that the line is old enough.
local function previous_balance(line, now, year, oldest)
	local cached = previous_cache[line]
	if cached and now >= cached.at and now - cached.at < year / 12 then return cached.balance end
	local balance
	if now >= 2 * year then
		balance = balance_between(line, now - 2 * year, now - year)
		local ran = oldest ~= nil and oldest <= now - 2 * year
			or balance_between(line, math.max(now - 3 * year, 0), now - 2 * year) ~= 0
		-- exactly 0: nothing ran, or the game no longer has the figures
		if balance == 0 or not ran then balance = nil end
	end
	previous_cache[line] = { at = now, balance = balance }
	return balance
end

--- The figures of line `line` at game time `now` (ms), or nil when it is not a line (any more).
-- `want` names the figures that cost more and are read only when a column needs them: `load` (asks
-- the game about every vehicle), `waiting` (about every stop) and `previous` (the year before).
function line_data.read(line, now, want)
	if not line_data.is_line(line) then return nil end
	want = want or {}
	local vehicles = api.engine.system.transportVehicleSystem.getLineVehicles(line) or {}
	local year = api.util.getDefaultYearDuration()
	local result = read_vehicles(vehicles, now, want.load)
	result.vehicles = #vehicles
	result.balance = balance_between(line, math.max(now - year, 0), now)
	result.cargo = line_data.cargo_types(line)
	if want.previous then result.previous = previous_balance(line, now, year, result.oldest) end
	-- passengers come first; no other cargo waits at a station
	if want.waiting and result.cargo[1] == cargo_util.getPassengerCargoTypeId() then
		result.waiting = line_data.waiting(line)
	end
	return result
end

return line_data
