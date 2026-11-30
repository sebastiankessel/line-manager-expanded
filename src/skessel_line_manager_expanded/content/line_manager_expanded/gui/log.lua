--- The mod's log lines: "[line_manager_expanded] <text>", each distinct text once.
local log = {}

local said = {}

function log.once(text)
	text = tostring(text)
	if said[text] then return end
	said[text] = true
	debugPrint("[line_manager_expanded] " .. text)
end

return log
