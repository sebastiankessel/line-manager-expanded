--- The mod's log lines: "[kesso247_line_manager_stats] <text>", each distinct text once.
local log = {}

-- For a build that is tested in the game: the lines of log.debug. Off before an upload.
log.DEBUG = false

local said = {}

function log.once(text)
	text = tostring(text)
	if said[text] then return end
	said[text] = true
	debugPrint("[kesso247_line_manager_stats] " .. text)
end

--- A line of a test build, each time.
function log.debug(text)
	if log.DEBUG then debugPrint("[kesso247_line_manager_stats] " .. tostring(text)) end
end

return log
