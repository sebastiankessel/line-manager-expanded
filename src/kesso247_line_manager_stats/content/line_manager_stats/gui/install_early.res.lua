-- Runs install.lua's early step (see there for why there are two configs).
function data()
	return {
		type = "react-replacement-config",
		data = {
			filePath = "kesso247_line_manager_stats::/line_manager_stats/gui/install.script",
			doReplaceFn = "early",
			order = -999999999,
		},
	}
end
