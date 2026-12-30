--- The settings button in the mod button area at the top of the screen. With K247 Control Panel it draws
-- nothing: the switches are on the panel's page for this mod (panel_page.lua). It also reads the switches
-- kept in the save and writes changes back, on the game step. It loads while the game UI starts, so
-- the window loads on the first click, inside pcall: an error is logged and never stops the game UI.
local MOD = "kesso247_line_manager_stats"
local GUI = MOD .. "::/line_manager_stats/gui/"
local req = ug_require or require

local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local styleutil = req("::/gui/main/styleutil.tl")
local log = require(GUI .. "log.lua")
local client = require(GUI .. "k247_client.lua")

local page_ok, page_err = pcall(function() require(GUI .. "panel_page.lua").register() end)
if not page_ok then log.once("no page in K247 Control Panel: " .. tostring(page_err)) end

local area_ok, area = pcall(req, "::/gui/main/main_mod_button_area.tl")
local extension = area_ok and type(area) == "table" and area.MainModButtonAreaExtension or nil

local function step()
	local ok, err = pcall(function()
		local settings = require(GUI .. "settings.lua")
		settings.load()
		local taken, why = pcall(function() require(GUI .. "panels_store.lua").take_params() end)
		if not taken then log.once("could not take the mod list's values for the panels: " .. tostring(why)) end
		settings.step()
	end)
	if not ok then log.once("could not keep the switches: " .. tostring(err)) end
end

-- three Line Manager rows (tools/art/make_icon.py draws it); the file is toolbar_icon@2x.tga
local function icon()
	local ok, node = pcall(function()
		return builtin.ImageView{
			meta = { styleSheet = styleutil.makeStyle{ size = { 26, 26 } } },
			path = GUI .. "toolbar_icon.tga",
			scaling = builtin.type.ImageViewScaling.AutoFit,
		}
	end)
	if ok then return node end
	log.once("toolbar icon failed: " .. tostring(node))
	return builtin.TextView{ text = "LMS" }
end

-- with the panel running (and icons shown there), one window has the switches: the panel's
local function open()
	if client.open() then return end
	local ok, err = pcall(function() require(GUI .. "settings_window.lua").open() end)
	if not ok then log.once("could not open the settings window: " .. tostring(err)) end
end

local function button()
	react.onStep(step) -- also while the button is hidden
	local hidden = client.useHidden()
	local ok, node = pcall(function()
		if hidden then return builtin.BoxLayout{ orientation = builtin.type.Orientation.Horizontal, children = {} } end
		return builtin.BoxLayout{
			orientation = builtin.type.Orientation.Horizontal,
			children = {
				builtin.Button{
					meta = { class = "lms-toolbar", tooltip = _("Line Insights: choose the columns.") },
					content = icon(),
					onClick = open,
				},
			},
		}
	end)
	if ok then return node end
	log.once("settings button failed: " .. tostring(node))
	return builtin.BoxLayout{}
end

local ModButton
if extension then
	ModButton = react.RegisterPluginRecipe(extension, "LmsSettingsButton", button)
else
	log.once("the mod button area was not found; the columns follow the mod's settings")
	ModButton = react.RegisterRecipe("LmsSettingsButton", button)
end

local M = { ModButton = ModButton }

-- The game loads *.script.lua resources by calling data().
function data()
	return M
end

return M
