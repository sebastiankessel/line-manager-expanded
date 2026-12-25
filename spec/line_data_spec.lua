local line_data

local PASSENGERS = 0
local Y = 60000
local loads, load_reads = {}, 0

local function load_with(cargo_types, purchases)
	GAME_MODULES["::/gui/main/cargo_util.tl"] = {
		getSortedProducedCargoTypes = function(params) return cargo_types[params.lineEntity] or {} end,
		getPassengerCargoTypeId = function() return PASSENGERS end,
		calculateSortedVehicleCargoInfoCompareValue = function(v) load_reads = load_reads + 1; return loads[v] end,
		getVehicleUnsetCapacities = function() return nil end,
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
		loads, load_reads = {}, 0
	end)

	it("reads a line with vehicles", function()
		mock.now(Y * 3)
		mock.line(10, nil, { 21, 22 }, -14400)
		mock.entity(21, { TRANSPORT_VEHICLE = { id = 21 } })
		mock.entity(22, { TRANSPORT_VEHICLE = { id = 22 } })
		load_with({ [10] = { PASSENGERS } }, { [21] = Y * 2, [22] = Y })
		assert.same({ vehicles = 2, balance = -14400, cargo = { PASSENGERS }, oldest = Y, aging = 0 }, line_data.read(10, Y * 3))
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
		assert.same({ vehicles = 0, balance = 0, cargo = { 3, 5 }, oldest = nil, aging = 0 }, line_data.read(11, Y))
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
		assert.same({ vehicles = 0, balance = 0, cargo = {}, oldest = nil, aging = 0 }, line_data.read(13, Y))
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

	it("sums load and capacity over the vehicles, skipping one that is gone", function()
		mock.line(10, nil, { 21, 22, 23 }, 0)
		mock.entity(21, { TRANSPORT_VEHICLE = { id = 21 } })
		mock.entity(22, { TRANSPORT_VEHICLE = { id = 22 } })
		loads = { [21] = { { 0, 10, 40 }, { 1, 5, 20 } }, [22] = { { 0, 30, 40 } }, [23] = { { 0, 9, 9 } } }
		load_with({}, { [21] = Y, [22] = Y })
		local r = line_data.read(10, Y, { load = true })
		assert.equals(45, r.load)
		assert.equals(100, r.capacity)
	end)

	it("asks for no loads when the column is off", function()
		mock.line(10, nil, { 21 }, 0)
		mock.entity(21, { TRANSPORT_VEHICLE = { id = 21 } })
		load_with({}, { [21] = Y })
		assert.is_nil(line_data.read(10, Y, {}).load)
		assert.equals(0, load_reads)
	end)

	it("counts the vehicles past their lifespan", function()
		mock.line(10, nil, { 21, 22, 23 }, 0)
		for id = 21, 23 do mock.entity(id, { TRANSPORT_VEHICLE = { id = id } }) end
		load_with({}, { [21] = 0, [22] = Y, [23] = Y * 5 }) -- lifespan: 20 years
		assert.equals(2, line_data.read(10, Y * 21).aging)
	end)

	describe("passengers waiting", function()
		local function stop(group, terminal, alternatives)
			return { stationGroup = group, station = 0, terminal = terminal or 0, alternativeTerminals = alternatives or {} }
		end

		before_each(function()
			mock.entity(50, { STATION_GROUP = { stations = { 51 } } })
			mock.entity(51, { STATION = { terminals = { {}, {} } } })
			load_with({ [10] = { PASSENGERS }, [11] = { 3 } }, {})
		end)

		it("sums the passengers over the stops", function()
			mock.line(10, { stops = { stop(50, 0), stop(50, 1) } })
			mock.state.waiting[10] = { 30, 12 }
			assert.equals(42, line_data.read(10, Y, { waiting = true }).waiting)
			assert.same({ line = 10, stop = 0, cargo = PASSENGERS }, mock.state.waiting_calls[1])
			assert.equals(1, mock.state.waiting_calls[2].stop)
		end)

		it("isn't asked for a cargo line, nor when no column needs it", function()
			mock.line(10, { stops = { stop(50) } })
			mock.line(11, { stops = { stop(50) } })
			assert.is_nil(line_data.read(11, Y, { waiting = true }).waiting)
			assert.is_nil(line_data.read(10, Y).waiting)
			assert.equals(0, #mock.state.waiting_calls)
		end)

		it("never asks the game about a line with a broken stop (it can crash)", function()
			local function broken(s)
				mock.line(10, { stops = { stop(50), s } })
				assert.is_nil(line_data.read(10, Y, { waiting = true }).waiting)
			end
			broken(stop(99)) -- no such group
			broken(stop(50, 2)) -- a terminal the station no longer has
			broken(stop(50, 0, { { station = 1, terminal = 0 } }))
			mock.entity(60, { STATION_GROUP = { stations = { 61 } } })
			broken(stop(60)) -- the station was bulldozed
			mock.entity(62, { STATION_GROUP = { stations = {} } })
			broken(stop(62))
			assert.equals(0, #mock.state.waiting_calls)
		end)
	end)

	describe("the year before", function()
		local by_year
		before_each(function()
			by_year = {} -- the balance by the year it starts in
			mock.line(10, nil, { 21 }, function(from) return by_year[from / Y] or 0 end)
			mock.entity(21, { TRANSPORT_VEHICLE = { id = 21 } })
		end)
		local function previous(now) return line_data.read(10, now, { previous = true }).previous end

		it("is read for a line that ran through it", function()
			by_year = { [3] = 700, [4] = 900 }
			load_with({}, { [21] = Y })
			assert.equals(700, previous(Y * 5))
		end)

		it("is not known when the line started later", function()
			by_year = { [3] = 700 }
			load_with({}, { [21] = Y * 3.5 })
			assert.is_nil(previous(Y * 5))
			load_with({}, { [21] = 0 })
			assert.is_nil(previous(Y * 1.5))
		end)

		it("is known for an old line whose vehicles were all replaced", function()
			by_year = { [2] = 5, [3] = 700 }
			load_with({}, { [21] = Y * 4 })
			assert.equals(700, previous(Y * 5))
		end)

		it("is not known when the game has no figures", function()
			load_with({}, { [21] = 0 })
			assert.is_nil(previous(Y * 5))
		end)

		it("is read once a month, and anew when time went back", function()
			by_year = { [3] = 700 }
			load_with({}, { [21] = 0 })
			previous(Y * 5)
			by_year = { [3] = 800, [2] = 600 }
			assert.equals(700, previous(Y * 5))
			assert.equals(600, previous(Y * 4))
			assert.equals(800, previous(Y * 5))
		end)
	end)
end)
