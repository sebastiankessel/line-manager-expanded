-- cargo_types is adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/line_cargo.lua and lvm_rows.lua (`read`), commit
-- fad37645c118ca1289fc86528469d81781d929df.
-- Copyright (c) 2026 maxblan. MIT License: see LICENSE_THIRD_PARTY.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The figures of a Line Manager line row, read from the engine. Engine reads only: this runs in a
-- timer callback, where GUI-thread functions such as _() must not be called.
local cargo_util = require("::/gui/main/cargo_util.tl")
local vehicle_util = require("::/gui/line_vehicle_mgmt/vehicle_util.tl")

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

--- The oldest purchase time among the line's vehicles (the game records no creation date for a
-- line); nil for a line without vehicles.
local function oldest_purchase(vehicles)
	local oldest = nil
	for _i, vehicle in ipairs(vehicles) do
		local tv = api.engine.entityExists(vehicle)
			and api.engine.getComponent(vehicle, api.type.ComponentType.TRANSPORT_VEHICLE) or nil
		if tv then
			local purchase = vehicle_util.getMinPurchaseTimeAndLifespan(tv)[1]
			if purchase and (oldest == nil or purchase < oldest) then oldest = purchase end
		end
	end
	return oldest
end

--- The figures of line `line` at game time `now` (ms), or nil when it is not a line (any more).
function line_data.read(line, now)
	if not line_data.is_line(line) then return nil end
	local vehicles = api.engine.system.transportVehicleSystem.getLineVehicles(line) or {}
	local from = math.max(now - api.util.getDefaultYearDuration(), 0)
	return {
		vehicles = #vehicles,
		balance = api.engine.util.finance.calculateBalance({ line }, from, now, true),
		cargo = line_data.cargo_types(line),
		oldest = oldest_purchase(vehicles),
	}
end

return line_data
