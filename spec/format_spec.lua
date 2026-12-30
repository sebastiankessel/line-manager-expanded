local format

local Y = 1000 * 60 -- a test year of 60 000 ms; months are Y / 12

describe("format", function()
	before_each(function()
		unload_mod()
		format = load_mod("format")
	end)
	it("cargo_slots", function()
		local s, m = format.cargo_slots({ 1, 2, 3 }, 3); assert.same({ 1, 2, 3 }, s); assert.same({}, m)
		s, m = format.cargo_slots({ 1, 2, 3, 4, 5 }, 3); assert.same({ 1, 2 }, s); assert.same({ 3, 4, 5 }, m)
		s, m = format.cargo_slots({ 1, 2, 3, 4 }, 3); assert.same({ 1, 2 }, s); assert.same({ 3, 4 }, m)
		s, m = format.cargo_slots({}, 3); assert.same({}, s); assert.same({}, m)
	end)
	it("lifetime", function()
		assert.same({ true }, { format.lifetime(0, 0, 10) }) -- lifespan 0 counts as reached
		assert.same({ true }, { format.lifetime(0, -5, 10) })
		assert.same({ false, 0.25 }, { format.lifetime(0, 100, 25) })
		assert.same({ true }, { format.lifetime(0, 100, 100) })
	end)
	it("years_form", function()
		for years, form in pairs({ [1] = "one", [2] = "few", [5] = "many", [11] = "many", [12] = "many", [20] = "many",
			[21] = "few", [24] = "few", [79] = "many", [100] = "many", [112] = "many", [122] = "few" }) do
			assert.equals(form, format.years_form(years), tostring(years))
		end
	end)

	it("young lines", function()
		assert.is_true(format.is_young(Y * 2 - Y / 6, Y * 2, Y)) -- 2 months old
		assert.equals(2, format.months_old(Y * 2 - Y / 6, Y * 2, Y))
		assert.equals(0, format.months_old(Y * 2 - 1, Y * 2, Y))
		assert.is_false(format.is_young(0, Y, Y))
		assert.is_false(format.is_young(nil, Y, Y)); assert.is_nil(format.months_old(nil, Y, Y))
	end)
	it("styles", function()
		assert.equals("young", format.balance_style(-5, true))
		assert.equals("negative", format.balance_style(-5, false))
		assert.equals("normal", format.balance_style(0, false))
		assert.equals("normal", format.balance_style(10, false))
		assert.equals("negative", format.count_style(0)); assert.equals("normal", format.count_style(3))
	end)
	it("marks a line with vehicles past their lifespan, but an empty line stays red", function()
		assert.equals("aging", format.count_style(3, 1))
		assert.equals("normal", format.count_style(3, 0))
		assert.equals("negative", format.count_style(0, 0))
	end)
	it("load_fraction", function()
		assert.equals(0.5, format.load_fraction(30, 60))
		assert.is_nil(format.load_fraction(0, 0))
		assert.is_nil(format.load_fraction(5, -1))
	end)

	it("trend compares with the year before, with a 10% margin", function()
		assert.is_nil(format.trend(100, nil))
		assert.equals("up", format.trend(111, 100))
		assert.equals("steady", format.trend(110, 100))
		assert.equals("steady", format.trend(90, 100))
		assert.equals("down", format.trend(89, 100))
		assert.equals("up", format.trend(-50, -100))
		assert.equals("down", format.trend(-150, -100))
	end)

	describe("health", function()
		local function health(changes)
			local l = { vehicles = 10, aging = 0, balance = 100, young = false, load = 50, capacity = 100, waiting = 0 }
			for k, v in pairs(changes) do l[k] = v end
			return format.health(l)
		end
		local function is(level, reasons, changes)
			local l, r = health(changes)
			assert.equals(level, l)
			assert.same(reasons, r)
		end

		it("leaves a good line alone, also with a few old vehicles or a low load", function()
			is(nil, {}, {})
			is(nil, {}, { aging = 4 })
			is(nil, {}, { load = 3 })
		end)
		it("is red without vehicles or with a loss", function()
			is("problem", { "no_vehicles" }, { vehicles = 0, balance = -5, load = 0, capacity = 0 })
			is("problem", { "loss" }, { balance = -1 })
			is("problem", { "loss", "aging", "empty" }, { balance = -1, aging = 3, load = 11 })
		end)
		it("doesn't blame a young line for its loss", function() is(nil, {}, { balance = -1, young = true }) end)
		it("is orange when half the vehicles are past their lifespan", function() is("warning", { "aging" }, { aging = 5 }) end)
		it("is orange when full with more passengers waiting than fit", function()
			is("warning", { "crowded" }, { load = 90, waiting = 101 })
			is(nil, {}, { load = 90, waiting = 100 })
			is(nil, {}, { load = 89, waiting = 500 })
		end)
		it("gives only the reasons whose columns are on, and no marker for the others", function()
			local l = { vehicles = 2, aging = 2, balance = -5, young = false, load = 4, capacity = 100, waiting = 0 }
			local function with(...)
				local on = {}
				for _i, column in ipairs({ ... }) do on[column] = true end
				local level, reasons = format.health(l, on)
				return { level or "none", table.concat(reasons, " ") }
			end
			assert.same({ "problem", "loss aging empty" }, with("vehicles", "aging", "balance", "line_load", "waiting"))
			assert.same({ "warning", "aging" }, with("aging"))
			assert.same({ "problem", "loss" }, with("balance"))
			assert.same({ "none", "" }, with("line_load"))
			assert.same({ "none", "" }, with())
			l = { vehicles = 4, aging = 0, balance = 5, load = 95, capacity = 100, waiting = 300 }
			assert.same({ "warning", "crowded" }, with("waiting"))
			assert.same({ "none", "" }, with("aging", "balance", "line_load"))
			l = { vehicles = 0, aging = 0, balance = -5, load = 0, capacity = 0 }
			assert.same({ "problem", "no_vehicles" }, with("vehicles"))
			assert.same({ "none", "" }, with("aging"))
		end)
		it("marks one old vehicle when the count, which would turn orange for it, is off", function()
			local l = { vehicles = 10, aging = 1, balance = 5 }
			assert.is_nil((format.health(l, { vehicles = true, aging = true })))
			local level, reasons = format.health(l, { aging = true })
			assert.equals("warning", level)
			assert.same({ "aging" }, reasons)
		end)
		it("works without load and waiting figures", function()
			local level, reasons = format.health({ vehicles = 2, aging = 0, balance = -1, young = false })
			assert.equals("problem", level)
			assert.same({ "loss" }, reasons)
		end)
	end)
end)
