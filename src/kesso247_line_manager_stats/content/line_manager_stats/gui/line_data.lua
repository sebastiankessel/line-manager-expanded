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

--- The figures of line `line` at game time `now` (ms), or nil when it is not a line (any more).
-- `with_load`: also read what its vehicles have on board, which asks the game about every vehicle.
function line_data.read(line, now, with_load)
	if not line_data.is_line(line) then return nil end
	local vehicles = api.engine.system.transportVehicleSystem.getLineVehicles(line) or {}
	local from = math.max(now - api.util.getDefaultYearDuration(), 0)
	local result = read_vehicles(vehicles, now, with_load)
	result.vehicles = #vehicles
	result.balance = api.engine.util.finance.calculateBalance({ line }, from, now, true)
	result.cargo = line_data.cargo_types(line)
	return result
end

return line_data
