-- The shipped folder: _content.json lists the content files, and no dev files ship.
local MOD = "src/" .. MOD_ID

describe("shipped mod", function()
	it("_content.json lists every content file", function()
		local index = read_file(MOD .. "/_content.json")
		for _i, file in ipairs({ "install.lua", "install.script.lua", "install_early.res.lua", "install_late.res.lua",
			"rows.lua", "rows.css.lua", "format.lua", "line_data.lua", "vehicle_data.lua", "load_order.lua",
			"settings.lua", "log.lua" }) do
			assert.is_truthy(index:find('"line_manager_stats/gui/' .. file .. '"', 1, true), file)
		end
	end)
	it("every borrowed file carries the MIT notice", function()
		for _i, file in ipairs({ "rows.lua", "rows.css.lua", "format.lua", "line_data.lua", "vehicle_data.lua", "load_order.lua" }) do
			local text = read_file(MOD .. "/content/line_manager_stats/gui/" .. file)
			assert.is_truthy(text:find("Copyright (c) 2026 maxblan", 1, true), file)
		end
		assert.is_truthy(read_file(MOD .. "/license_third_party.txt"):find("Permission is hereby granted", 1, true))
	end)
end)

describe("mod page links", function()
	-- Seb's rule (2026-12-11): links to mod pages never end in "#description".
	it("no link carries #description", function()
		for _i, file in ipairs({ MOD .. "/_metadata/modinfo.json", "README.md", "CHANGELOG.md" }) do
			assert.is_falsy(read_file(file):find("#description", 1, true), file)
		end
	end)
	-- Seb's rule (2026-12-11): a URL in parentheses has a space on each side, "( https://... )", so
	-- Urban Games' mod page makes it a link. Covers the full-width （ ） of the Chinese text too.
	it("no URL touches its parentheses", function()
		local text = read_file(MOD .. "/_metadata/modinfo.json")
		for _i, open in ipairs({ "(http", "（http" }) do
			assert.is_falsy(text:find(open, 1, true), open)
		end
		for url in text:gmatch("https?://[^%s\\\"]+") do
			assert.is_falsy(url:find(")", 1, true) or url:find("）", 1, true), url)
		end
	end)
end)
