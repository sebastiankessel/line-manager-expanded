--- The player's settings: one On/Off switch per column (the gear next to the mod in the game's mod
-- list). The keys and their order are those of the params in mod.json ("lme_" .. column); the game
-- hands each param over as the 1-based index of the chosen value: 1 = On, 2 = Off. Read once, on the
-- first question; a column is on unless its param says Off, also when the params cannot be read.
local settings = {}

settings.MOD_ID = "skessel_line_manager_expanded"

-- Columns, in the order of mod.json's params.
settings.COLUMNS = { "cargo", "vehicles", "balance", "load", "condition", "age" }

local params -- this mod's params once read; false when they could not be read

local function read()
	if params ~= nil then return params end
	local ok, all = pcall(function() return api.engine.config.getModParams() end)
	local own = ok and type(all) == "table" and all[settings.MOD_ID] or nil
	params = type(own) == "table" and own or false
	return params
end

--- Whether `column` is switched on.
function settings.enabled(column)
	local p = read()
	if not p then return true end
	return p["lme_" .. column] ~= 2
end

--- Whether at least one of `columns` is switched on.
function settings.any(columns)
	for _i, column in ipairs(columns) do
		if settings.enabled(column) then return true end
	end
	return false
end

--- Forgets the params read, so the next question reads them again.
function settings.reset()
	params = nil
end

return settings
