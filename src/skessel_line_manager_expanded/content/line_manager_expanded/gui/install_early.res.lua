-- Runs install.lua's early step (see there for why there are two configs).
function data()
	return {
		type = "react-replacement-config",
		data = {
			filePath = "skessel_line_manager_expanded::/line_manager_expanded/gui/install.script",
			doReplaceFn = "early",
			order = -999999999,
		},
	}
end
