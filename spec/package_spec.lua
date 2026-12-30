-- The shipped folder: _content.json lists the content files, and no dev files ship.
local MOD = "src/" .. MOD_ID

describe("shipped mod", function()
	it("_content.json lists every content file", function()
		local index = read_file(MOD .. "/_content.json")
		local count = 0
		for _i, path in ipairs(list_files(MOD .. "/content")) do
			local file = path:sub(#(MOD .. "/content/") + 1)
			if not file:find("/%.") then
				count = count + 1
				assert.is_truthy(index:find('"' .. file .. '"', 1, true), file)
			end
		end
		assert.equals(count, select(2, index:gsub('"line_manager_stats/', "")))
	end)
	it("ships without the log lines of a test build", function()
		assert.is_truthy(read_file(MOD .. "/content/line_manager_stats/gui/log.lua"):find("\nlog.DEBUG = false\n", 1, true))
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
	-- Seb's rule (2026-12-12, revision 10): every description is HTML for mod.io (<p>, <ul><li>, <h4>),
	-- so plain line breaks are gone, every URL sits inside <a href="...">, and & < > in text are escaped.
	it("descriptions are HTML with linked URLs", function()
		local text = read_file(MOD .. "/_metadata/modinfo.json")
		local count = 0
		for raw in text:gmatch('"description": "(.-[^\\])"') do
			local desc = raw:gsub('\\"', '"')
			count = count + 1
			assert.is_truthy(desc:find("^<p>"), "starts with <p>")
			assert.is_truthy(desc:find("<p>%-%-%-%-%-%-%-%-%-%-</p>$"), "ends with the divider in its own <p>")
			assert.is_falsy(raw:find("\\n"), "no plain line breaks")
			assert.is_truthy(desc:find("<h4>", 1, true), "headings are <h4>")
			assert.is_truthy(desc:find("<ul><li>", 1, true), "lists are <ul><li>")
			assert.is_truthy(desc:find('<a href="https://mod.io/g/transportfever3/c/kesso247s-mods">Kesso247\'s Mods</a>', 1, true))
			-- "&" only as an entity, "<" only opening a known tag
			for amp in desc:gmatch("&[^;]*;?") do
				assert.is_truthy(amp == "&amp;" or amp == "&lt;" or amp == "&gt;", amp)
			end
			for tag in desc:gmatch("<(/?%a*%d?)") do
				local name = tag:gsub("^/", "")
				assert.is_truthy(({ p = 1, ul = 1, li = 1, h4 = 1, a = 1, strong = 1 })[name], tag)
			end
			-- every URL is an href followed by its anchor, never bare text or in parentheses
			local stripped = desc:gsub('<a href="https?://[^"]+">', "")
			for url in stripped:gmatch("https?://[^%s<\"]+") do
				assert.is_truthy(desc:find('">' .. url .. "</a>", 1, true), url)
			end
			assert.is_falsy(desc:find("( http", 1, true) or desc:find("（ http", 1, true), "no URL in parentheses")
		end
		assert.are.equal(4, count)
	end)
end)

describe("version", function()
	-- Seb's rule (2026-12-21): the mod name shows only X.Y (2026-12-25: no "v", no parentheses); the full vX.Y.Z is only in the changelogs.
	it("shows vX.Y in every name, matching the newest changelog entry", function()
		local version = read_file("CHANGELOG.md"):match("\n## Version (%d+%.%d+%.%d+)")
		assert.is_truthy(version, "CHANGELOG.md lacks X.Y.Z")
		local text = read_file(MOD .. "/_metadata/modinfo.json")
		local count = 0
		for shown in text:gmatch('"name": "K247: Line Insights ([%d%.]+)"') do
			count = count + 1
			assert.are.equal(version:match("^%d+%.%d+"), shown)
		end
		assert.are.equal(4, count)
	end)
	-- Seb (2026-12-29): only the newest entry again; the ones since 2.0.0 are in the git history.
	it("lists only the newest version in every description", function()
		local version = read_file("CHANGELOG.md"):match("\n## Version (%d+%.%d+%.%d+)")
		local text, count = read_file(MOD .. "/_metadata/modinfo.json"), 0
		for shown in text:gmatch("<strong>v(%d+%.%d+%.%d+) %(") do
			count = count + 1
			assert.are.equal(version, shown)
		end
		assert.are.equal(4, count)
		assert.are.equal(1, select(2, read_file("CHANGELOG.md"):gsub("\n## Version ", "")))
	end)
end)
