--- The mod's log lines: "[kesso247_line_manager_stats] <text>", each distinct text once.
local log = {}

local said = {}

function log.once(text)
	text = tostring(text)
	if said[text] then return end
	said[text] = true
	debugPrint("[kesso247_line_manager_stats] " .. text)
end

return log
