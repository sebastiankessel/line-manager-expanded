--- The react-replacement-config hooks (install_early.res.lua, install_late.res.lua). The work is in
-- install.lua; if it fails to load, nothing is installed and the Line Manager stays as it is.
local INSTALL = "kesso247_line_manager_stats::/line_manager_stats/gui/install.lua"

local stub = {}

local function call(name, replacement_api)
	local ok, err = pcall(function()
		local install = require(INSTALL)
		install[name](replacement_api)
	end)
	if not ok then debugPrint("[kesso247_line_manager_stats] " .. name .. " failed: " .. tostring(err)) end
end

function stub.early(replacement_api) call("early", replacement_api) end

function stub.late(replacement_api) call("late", replacement_api) end

-- The game loads *.script.lua resources by calling data().
function data()
	return stub
end

return stub
