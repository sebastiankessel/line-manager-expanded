-- Adapted from UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul),
-- src/ui_overhaul/content/ui_overhaul/gui/vehicle_info.lua (`read`, trimmed to load, capacity and
-- condition) and lvm_rows.lua (`read`), commit fad37645c118ca1289fc86528469d81781d929df.
-- Copyright (c) 2026 maxblan. MIT License: see license_third_party.txt in this mod's folder. The
-- copyright notice and the permission notice there apply to this file.
--
--- The figures of a Line Manager vehicle row, read from the engine. Engine reads only: this runs in
-- a timer callback, where GUI-thread functions such as _() must not be called.
local cargo_util = require("::/gui/main/cargo_util.tl")
local vehicle_util = require("::/gui/line_vehicle_mgmt/vehicle_util.tl")

local vehicle_data = {}

local function transport_vehicle(entity)
	if not api.engine.entityExists(entity) then return nil end
	return api.engine.getComponent(entity, api.type.ComponentType.TRANSPORT_VEHICLE)
end

--- Whether `entity` is a vehicle.
function vehicle_data.is_vehicle(entity)
	return transport_vehicle(entity) ~= nil
end

--- What `vehicle` has on board now, and its capacity.
function vehicle_data.load(vehicle)
	local load, capacity = 0, 0
	-- { cargo type, fill, capacity } per cargo type: the exported function that counts the fill
	for _i, cargo in ipairs(cargo_util.calculateSortedVehicleCargoInfoCompareValue(vehicle) or {}) do
		load = load + (cargo[2] or 0)
		capacity = capacity + (cargo[3] or 0)
	end
	-- compartments for several cargo types not set to one yet: the game counts them in the vehicle's
	-- capacity too (statistic_vehicles.tl, extraCapacity)
	local unset = cargo_util.getVehicleUnsetCapacities(vehicle)
	for _cargo_type, extra in pairs(unset and unset.singleCapacities or {}) do
		capacity = capacity + extra
	end
	for _i, multi in ipairs(unset and unset.multiTypes or {}) do
		capacity = capacity + (multi.capacity or 0)
	end
	return load, capacity
end

--- The figures of `vehicle`, or nil when it is not a vehicle (any more).
function vehicle_data.read(vehicle)
	local tv = transport_vehicle(vehicle)
	if not tv then return nil end
	local purchase_and_lifespan = vehicle_util.getMinPurchaseTimeAndLifespan(tv)
	local load, capacity = vehicle_data.load(vehicle)
	return {
		load = load,
		capacity = capacity,
		condition = (vehicle_util.getAvgMaintenanceState(vehicle)),
		purchase = purchase_and_lifespan[1],
		lifespan = purchase_and_lifespan[2],
	}
end

return vehicle_data
