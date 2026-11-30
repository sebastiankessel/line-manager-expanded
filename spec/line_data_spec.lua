local line_data

local PASSENGERS = 0
local Y = 60000

local function load_with(cargo_types, purchases)
	GAME_MODULES["::/gui/main/cargo_util.tl"] = {
		getSortedProducedCargoTypes = function(params) return cargo_types[params.lineEntity] or {} end,
		getPassengerCargoTypeId = function() return PASSENGERS end,
	}
	GAME_MODULES["::/gui/line_vehicle_mgmt/vehicle_util.tl"] = {
		getMinPurchaseTimeAndLifespan = function(tv) return { purchases[tv.id], Y * 20 } end,
	}
	unload_mod()
	line_data = load_mod("line_data")
end

describe("line_data", function()
	before_each(function()
		mock.reset()
		GAME_MODULES = {}
	end)

	it("reads a line with vehicles", function()
		mock.now(Y * 3)
		mock.line(10, nil, { 21, 22 }, -14400)
		mock.entity(21, { TRANSPORT_VEHICLE = { id = 21 } })
		mock.entity(22, { TRANSPORT_VEHICLE = { id = 22 } })
		load_with({ [10] = { PASSENGERS } }, { [21] = Y * 2, [22] = Y })
		assert.same({ vehicles = 2, balance = -14400, cargo = { PASSENGERS }, oldest = Y }, line_data.read(10, Y * 3))
		local call = mock.state.balance_calls[1]
		assert.same({ 10 }, call.entities)
		assert.equals(Y * 2, call.from)
		assert.equals(Y * 3, call.to)
		assert.is_true(call.flag)
	end)

	it("falls back to the cargo the stops load, for a line without vehicles", function()
		local load = {}
		for id = 0, 6 do load[id + 1] = false end
		load[3 + 1], load[5 + 1] = true, true
		mock.line(11, { stops = { { stopConfig = { load = load } }, { stopConfig = { load = load } } } }, {}, 0)
		load_with({}, {})
		assert.same({ vehicles = 0, balance = 0, cargo = { 3, 5 }, oldest = nil }, line_data.read(11, Y))
	end)

	it("puts passengers first in the fallback", function()
		local load = { true, false, true } -- ids 0 (passengers) and 2
		mock.line(12, { stops = { { stopConfig = { load = { false, false, true } } }, { stopConfig = { load = load } } } })
		load_with({}, {})
		assert.same({ PASSENGERS, 2 }, line_data.read(12, Y).cargo)
	end)

	it("reads a line with no vehicles and no loading stops", function()
		mock.line(13, { stops = {} }, {}, 0)
		load_with({}, {})
		assert.same({ vehicles = 0, balance = 0, cargo = {}, oldest = nil }, line_data.read(13, Y))
	end)

	it("starts the balance period at 0 in the first year", function()
		mock.line(10, nil, {}, 5)
		load_with({}, {})
		line_data.read(10, Y / 2)
		assert.equals(0, mock.state.balance_calls[1].from)
	end)

	it("returns nil for an entity that does not exist", function()
		load_with({}, {})
		assert.is_nil(line_data.read(99, Y))
		assert.is_false(line_data.is_line(99))
	end)

	it("returns nil for a depot", function()
		mock.entity(30, { DEPOT = {} })
		load_with({}, {})
		assert.is_nil(line_data.read(30, Y))
		assert.is_false(line_data.is_line(30))
	end)

	it("skips a vehicle that is gone between the two reads", function()
		mock.line(10, nil, { 21, 22 }, 0)
		mock.entity(21, { TRANSPORT_VEHICLE = { id = 21 } })
		load_with({}, { [21] = Y })
		assert.equals(Y, line_data.read(10, Y * 2).oldest)
	end)
end)
