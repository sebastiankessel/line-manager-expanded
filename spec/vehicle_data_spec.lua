local vehicle_data

local function load_with(cargo_info, unset, condition)
	GAME_MODULES["::/gui/main/cargo_util.tl"] = {
		calculateSortedVehicleCargoInfoCompareValue = function(v) return cargo_info[v] end,
		getVehicleUnsetCapacities = function(v) return unset[v] end,
	}
	GAME_MODULES["::/gui/line_vehicle_mgmt/vehicle_util.tl"] = {
		getMinPurchaseTimeAndLifespan = function(tv) return { tv.purchase, tv.lifespan } end,
		getAvgMaintenanceState = function(v) return condition[v], 0.1 end,
	}
	unload_mod()
	vehicle_data = load_mod("vehicle_data")
end

describe("vehicle_data", function()
	before_each(function()
		mock.reset()
		GAME_MODULES = {}
	end)

	it("adds unset compartments to the capacity", function()
		mock.entity(40, { TRANSPORT_VEHICLE = { purchase = 100, lifespan = 5000 } })
		load_with({ [40] = { { 1, 30, 60 } } },
			{ [40] = { singleCapacities = { [2] = 5 }, multiTypes = { { capacity = 15 } } } }, { [40] = 0.8 })
		assert.same({ load = 30, capacity = 80, condition = 0.8, purchase = 100, lifespan = 5000 }, vehicle_data.read(40))
		assert.is_true(vehicle_data.is_vehicle(40))
	end)

	it("reads a vehicle without capacity as 0", function()
		mock.entity(41, { TRANSPORT_VEHICLE = { purchase = 0, lifespan = 0 } })
		load_with({}, {}, {})
		assert.same({ load = 0, capacity = 0, purchase = 0, lifespan = 0 }, vehicle_data.read(41))
	end)

	it("returns nil for a sold vehicle", function()
		load_with({}, {}, {})
		assert.is_nil(vehicle_data.read(42))
		assert.is_false(vehicle_data.is_vehicle(42))
	end)

	it("returns nil for a line", function()
		mock.line(10)
		load_with({}, {}, {})
		assert.is_nil(vehicle_data.read(10))
	end)
end)
