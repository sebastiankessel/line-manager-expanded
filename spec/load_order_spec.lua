local load_order

describe("load_order", function()
	before_each(function()
		mock.reset()
		unload_mod()
		load_order = load_mod("load_order")
		mock.generic(5, "ui_overhaul_1::/ui_overhaul/gui/a.res")
		mock.generic(6, "ui_overhaul_1::/ui_overhaul/gui/b.res")
		mock.generic(9, MOD_ID .. "::/line_manager_expanded/gui/install_early.res")
		mock.generic(10, MOD_ID .. "::/line_manager_expanded/gui/install_late.res")
		mock.generic(12, "other_mod::/c.res")
		mock.generic(3, "::/base_game.res") -- the game's own: no mod
		mock.generic(2, "plugin_mod::/p.res", {}, "react-plugin X") -- another type: not read
	end)

	it("reads each mod's smallest config id", function()
		load_order.learn()
		assert.equals(5, load_order.position("ui_overhaul_1"))
		assert.equals(9, load_order.position(MOD_ID))
		assert.equals(12, load_order.position("other_mod"))
		assert.is_nil(load_order.position("plugin_mod"))
		assert.is_nil(load_order.position(""))
	end)

	it("compares positions", function()
		load_order.learn()
		assert.is_true(load_order.comes_before("ui_overhaul_1", MOD_ID))
		assert.is_false(load_order.comes_before("other_mod", MOD_ID))
		assert.is_nil(load_order.comes_before("unknown_mod", MOD_ID))
	end)

	it("raises when the resources cannot be read, and knows no positions", function()
		mock.state.generic_error = true
		assert.is_false(pcall(load_order.learn))
		assert.is_nil(load_order.position(MOD_ID))
	end)

	it("names the mod of a source", function()
		assert.equals("other_mod", load_order.mod_of("other_mod::/gui/x.script.tl"))
		assert.equals("other_mod", load_order.mod_of("@other_mod::/gui/x.script.lua"))
		assert.equals("", load_order.mod_of("::/gui/main/bootstrap_game.tl"))
		assert.is_nil(load_order.mod_of("=[C]"))
		assert.is_nil(load_order.mod_of("@spec/x_spec.lua"))
	end)

	it("finds the calling mod past our own and the game's frames", function()
		-- no tail calls: a tail call leaves no frame of its caller on the stack
		local caller = load("local f = ...; f(); return", "@other_mod::/gui/x.script.tl")
		local game = load("local f = ...; f(); return", "@::/gui/main/bootstrap_game.tl")
		local found
		game(function() caller(function() found = load_order.caller_mod() end) end)
		assert.equals("other_mod", found)
		assert.is_nil(load_order.caller_mod())
	end)
end)
