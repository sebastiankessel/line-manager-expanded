--- The panels of the Line Manager: bars between the sections, a grip at the bottom right, and a side panel for the
-- vehicles and the stops. The layout is in panels_state.lua, its file in panels_store.lua; panels_seam.lua finds the
-- game's sections. With the panels off nothing here draws, and the window is the game's.
--
--   [ top bar        | head        X]       X: the game's close button
--   [ lines          | vehicles     ]
--   [== bar =========|== bar =======] tab
--   [ (stops)        | stops        ]
--   [ foot                         ◢]
--
-- A section moves to the other column only when the game draws the whole window again (LmsManagerWindow in window.lua
-- asks for that), because the sections are nodes of that drawing. Sizes change with LmsPanels alone, as the game's own
-- ToggleButton does with the content it was given. A hidden side panel is folded, not taken out: a section taken out
-- starts anew.
local GUI = "kesso247_line_manager_stats::/line_manager_stats/gui/"
local react = require("::/gui/main/react.lua")
local builtin = require("::/gui/main/builtin.lua")
local styleutil = require("::/gui/main/styleutil.tl")
local panels_state = require(GUI .. "panels_state.lua")
local store = require(GUI .. "panels_store.lua")
local seam = require(GUI .. "panels_seam.lua")
local widths = require(GUI .. "column_widths.lua")
local log = require(GUI .. "log.lua")

local panels = {}

panels.CLASS = "lms-panels" -- on LmsManagerWindow while the panels are on; also in panels.css.lua
local RESIZE = 4 -- gui_react_util.getMouseCursorInteger("Resize")
local RULER = 200
local SIDE_SJ = 760 -- SJ Line Manager UI puts more into a vehicle row: a wider side panel at first
local WAIT = 10 -- steps for the game to draw the window again after a section moved

local installed = false
local failed = false
local least = { main = panels_state.WINDOW - 2 * panels_state.PAD, cell = 0 }
local measured = {} -- main, head and unit, from the window as drawn
local drag -- the drag under way: the press (panels_state.press), the mouse there, and what to log

local function fail(where, err)
	failed, drag = true, nil
	log.once("the panels are off until the next game start: " .. where .. ": " .. tostring(err))
end

--- Whether the panels are drawn now. Main thread only.
function panels.active()
	if not installed or failed or not store.state().on or store.blocked() then return false end
	local ok, gamepad = pcall(function() return api.util.getInputMode() == api.type["enum"].InputMode.Gamepad end)
	return not (ok and gamepad) -- its focus order and 3D mode are made for the game's window
end

--- What only a new drawing of the whole window can change: "" while the panels are off.
function panels.structure()
	if not panels.active() then return "" end
	local state = store.state()
	return "on" .. (state.vehicles and " vehicles" or "") .. (state.stops and " stops" or "")
end

--- For window.lua, on every step and drawing: the least widths for the columns shown at `step`. The vehicle rows' cell
-- grows with the window (column_widths.lua), so a side panel with them must grow too.
function panels.set_least(step, cell, sj_size)
	local rows = sj_size and widths.sj_pad(step, sj_size) + 130 or panels_state.WINDOW + widths.wider(step)
	least.main = math.max(panels_state.WINDOW, rows) - 2 * panels_state.PAD
	least.cell = cell - widths.PICTURE_CELL
	least.side = sj_size and SIDE_SJ or nil
end

-- MEASURING ----------------------------------------------------------------------------------------------------------

local function screen()
	local ok, w, h = pcall(function()
		local size = api.gui.camera.getSize()
		return size.x, size.y
	end)
	if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then return w, h end
	return 1920, 1080
end

-- Pixels in one UI unit, by the game's settings.
local function unit_by_rule()
	local w, h = screen()
	local ok, unit = pcall(function()
		local config = api.util.getAppConfig()
		local scaling = tonumber(config.uiScaling) or 1
		if scaling <= 0 or scaling > 1 then scaling = 1 end
		return (config.uiAutoScaling == false and 1 or math.min(w / 1920, h / 1080)) * scaling
	end)
	return ok and type(unit) == "number" and unit > 0 and unit or 1
end

local function unit() return measured.unit or unit_by_rule() end

-- The size of a node in pixels, or nil.
local function pixels(ref)
	local ok, w, h = pcall(function()
		if ref:hasExpired() or ref:get() == nil then return nil end
		local a, b = ref:get():getPosition(0, 0), ref:get():getPosition(1, 1)
		local sw, sh = screen()
		return (b.x - a.x) * sw, (b.y - a.y) * sh
	end)
	if ok and type(w) == "number" and type(h) == "number" then return w, h end
	return nil
end

-- What the layout must fit.
local function room()
	local w, h = screen()
	local u = unit()
	local side = panels_state.WINDOW - 2 * panels_state.PAD
	local vehicles = store.state().vehicles
	if vehicles then side = side + least.cell end
	return { screen_width = w / u, screen_height = h / u, least_main = least.main, least_side = side, side = vehicles and least.side or nil,
		main = measured.main and math.max(least.main, measured.main), head = measured.head }
end

-- Reads the window as drawn.
local function measure(refs)
	local ruler = pixels(refs.ruler)
	if ruler and ruler > 0 then measured.unit = ruler / RULER end
	if panels.asked and panels.asked.width == nil then -- else it is only what we asked for
		local main = pixels(refs.main)
		if main and main > 0 then measured.main = main / unit() end
	end
	local _w, head = pixels(refs.head)
	if head and head > 0 and math.abs(head / unit() - (measured.head or panels_state.HEAD)) > 0.5 then
		measured.head = head / unit()
	end
end

-- DRAGGING -----------------------------------------------------------------------------------------------------------

local function end_drag(how)
	local d = drag
	drag = nil
	store.keep()
	log.debug(string.format("drag %s ends: %s | moves on the handle %d, outside %d | mouse %.0f,%.0f to %.0f,%.0f px",
		d.press.kind, how, d.inside, d.outside, d.x, d.y, d.last_x, d.last_y))
	panels.check_sizes = WAIT
end

-- A mouse event of a handle, or (without `handle`) one that reached LmsPanels around it. The size is always the one at
-- the press plus the whole way of the mouse, so an event that comes twice or not at all does no harm.
local function mouse(evt, handle, on_handle)
	local Type = api.gui.mouse.Event.Type
	if handle and evt.type == Type.Pressed and evt.button == 0 then
		if not on_handle then return false end
		if drag then end_drag("a new press, no release came") end
		if panels.refs then measure(panels.refs) end
		drag = { press = panels_state.press(store.state(), room(), handle.kind, handle.above, handle.below), unit = unit(),
			x = evt.x, y = evt.y, last_x = evt.x, last_y = evt.y, inside = 0, outside = 0 }
		log.debug(string.format("drag %s begins at %.0f,%.0f px, one unit is %.4f px measured, %.4f by the rule", handle.kind,
			evt.x, evt.y, measured.unit or 0, unit_by_rule()))
		return true
	end
	if drag == nil then return false end
	if evt.type == Type.Moved then
		if on_handle then drag.inside = drag.inside + 1 else drag.outside = drag.outside + 1 end
		local dx, dy = (evt.x - drag.x) / drag.unit, (evt.y - drag.y) / drag.unit
		if evt.x ~= drag.last_x or evt.y ~= drag.last_y then
			drag.last_x, drag.last_y = evt.x, evt.y
			store.live(function(state) panels_state.drag(state, drag.press, dx, dy) end)
		end
		return true
	end
	if evt.type == Type.Released and evt.button == 0 then
		end_drag("released " .. (on_handle and "on the handle" or "outside the handle"))
		return true
	end
	return false
end

--- Drops the drag under way (the window closes). What was drawn last stays.
function panels.drop_drag()
	if drag then end_drag("the window closed") end
end

local function guarded_mouse(evt, handle, self_ref)
	local ok, handled = pcall(function()
		local on_handle = handle ~= nil and self_ref:get() ~= nil
			and self_ref:get():containsPosition(api.type.Vec2i.new(evt.x, evt.y)) or false
		return mouse(evt, handle, on_handle)
	end)
	if ok then return handled end
	drag = nil
	log.once("a drag failed: " .. tostring(handled))
	return false
end

-- DRAWING ------------------------------------------------------------------------------------------------------------

local function layout(orientation, children, class)
	return builtin.BoxLayout{ orientation = builtin.type.Orientation[orientation], children = children,
		meta = { class = class or "lms-panels-lay" } }
end

-- A Component with a size: a layout ignores one. The size is always given, because an inline style stays when a later
-- drawing has none.
local function sized(key, class, width, height, content, ref)
	local param = { meta = { localKey = key, class = class, styleSheet = styleutil.makeStyle{ size = { width, height } } },
		layout = content }
	if ref then return builtin.Component(react.ref(ref), param) end
	return builtin.Component(param)
end

local function icon(path)
	return builtin.ImageView{ meta = { class = "lms-panels-icon", mouseTransparent = true }, path = path,
		scaling = builtin.type.ImageViewScaling.AutoFit }
end

local Handle = react.RegisterRecipe("LmsPanelsHandle", function(params)
	local self_ref = react.useSelfRef()
	react.onMouseEvent(function(evt) return guarded_mouse(evt, params, self_ref) end)
	local ok, node = pcall(function()
		if params.kind == "grip" then return layout("Horizontal", { icon("::/gui/cursors/resize_bottom-right.tga") }) end
		return layout("Horizontal", { builtin.Component{ meta = { class = "lms-panels-line-" .. params.kind, mouseTransparent = true } } })
	end)
	if ok then return node end
	log.once("a handle failed: " .. tostring(node))
	return builtin.BoxLayout{}
end)

local function handle(kind, tooltip, above, below, folded)
	return Handle{ meta = { localKey = "lms-" .. kind .. (above or "") .. (below or ""),
		class = "lms-panels-" .. kind .. (folded and ", lms-panels-folded" or ""),
		tooltip = tooltip, mouseCursorOverride = RESIZE }, kind = kind, above = above, below = below }
end

local TO_SIDE = {
	vehicles = function() return _("Move the vehicles to the side panel.") end,
	stops = function() return _("Move the stops to the side panel.") end,
}
local TO_WINDOW = {
	vehicles = function() return _("Move the vehicles back into the window.") end,
	stops = function() return _("Move the stops back into the window.") end,
}

local function button(key, class, tooltip, path, change)
	return builtin.Button{
		meta = { localKey = key, class = class, tooltip = tooltip },
		content = icon(path),
		onClick = function()
			local ok, err = pcall(store.change, change)
			if not ok then log.once("could not change the panels: " .. tostring(err)) end
		end,
	}
end

local function dock_button(section, docked)
	return button("lms-dock-" .. section, "lms-panels-button", (docked and TO_WINDOW or TO_SIDE)[section](),
		docked and "::/gui/menu/icons/chevron_left.tga" or "::/gui/menu/icons/chevron_right.tga", function(state)
			state[section] = not docked
			if state[section] then state.open = true end -- or it would vanish
		end)
end

-- Nothing, in the place of something. The game keeps a node with a size or a tooltip only while it has the same place
-- among its neighbors (the key is on the node inside it), so what comes and goes must leave its place taken. Else the
-- sections after it start anew.
local function nothing(key) return sized(key, "lms-panels-folded", 0, 0) end

-- A column: its sections with a bar above each but the first. The bar has the button of the section under it.
local function add_sections(children, list, nodes, sizes, docked)
	local here, above = {}, nil
	for _i, section in ipairs(list) do here[section] = true end
	for _i, section in ipairs(panels_state.ORDER) do
		children[#children + 1] = here[section] and above
			and sized("lms-bar-" .. section, "lms-panels-row", -1, panels_state.BAR, layout("Horizontal", {
				handle("bar", _("Drag to make one section taller and the other shorter."), above, section),
				dock_button(section, docked),
			})) or nothing("lms-no-bar-" .. section)
		children[#children + 1] = here[section]
			and sized("lms-box-" .. section, "lms-panels-box", -1, sizes.heights[section], layout("Vertical", { nodes[section] }))
			or nothing("lms-no-box-" .. section)
		if here[section] then above = section end
	end
end

local function draw(params, docked, refs)
	local state = {}
	for key, value in pairs(store.state()) do state[key] = value end
	state.vehicles, state.stops = docked.vehicles, docked.stops -- where this drawing of the window has them
	local sizes = panels_state.sizes(state, room())
	panels.asked, panels.refs = sizes, refs
	local main_list, side_list = panels_state.columns(state)

	local main = { sized("lms-head", "lms-panels-head", -1, -1, layout("Vertical", params.before), refs.head) }
	-- holds the column open as far as its rows need
	main[#main + 1] = sized("lms-strut", "lms-panels-strut", sizes.width and 1 or least.main, 0)
	add_sections(main, main_list, params.nodes, sizes, false)
	for _i, node in ipairs(params.after) do main[#main + 1] = node end
	local columns = { sized("lms-main", sizes.width and "lms-panels-main, lms-panels-wide" or "lms-panels-main",
		sizes.width or -1, -1, layout("Vertical", main), refs.main) }

	if sizes.has_side then
		columns[#columns + 1] = handle("split", _("Drag to set the width of the side panel."), nil, nil, not sizes.open)
		-- the button stands at the left of the head: the game's close button is at the right
		local side = { sized("lms-side-head", "lms-panels-row", -1, measured.head or panels_state.HEAD,
			layout("Horizontal", { dock_button(side_list[1], true) })) }
		add_sections(side, side_list, params.nodes, sizes, true)
		columns[#columns + 1] = sized("lms-side", sizes.open and "lms-panels-side" or "lms-panels-side, lms-panels-folded",
			sizes.side, -1, layout("Vertical", side), refs.side)
		columns[#columns + 1] = sized("lms-tab", "lms-panels-strip", panels_state.TAB, -1, layout("Horizontal", {
			button("lms-tab-button", "lms-panels-tab", sizes.open and _("Hide the side panel.") or _("Show the side panel."),
				sizes.open and "::/gui/menu/icons/chevron_left.tga" or "::/gui/menu/icons/chevron_right.tga",
				function(now) now.open = not sizes.open end),
		}))
	end
	return layout("Vertical", {
		sized("lms-columns", "lms-panels-columns", -1, -1, layout("Horizontal", columns)),
		sized("lms-foot", "lms-panels-foot", -1, panels_state.FOOT, layout("Horizontal", {
			sized("lms-ruler", "lms-panels-ruler", RULER, 1, nil, refs.ruler),
			builtin.Component{ meta = { localKey = "lms-foot-room", class = "lms-panels-room" } },
			handle("grip", _("Drag to resize the window.")),
		})),
	})
end

-- The game's order, one under the other.
local function draw_plain(params)
	local children = {}
	for _i, node in ipairs(params.before) do children[#children + 1] = node end
	for _i, section in ipairs(panels_state.ORDER) do children[#children + 1] = params.nodes[section] end
	for _i, node in ipairs(params.after) do children[#children + 1] = node end
	return builtin.BoxLayout{ children = children }
end

local function look()
	return panels.structure() .. "|" .. store.revision() .. "|" .. least.main .. "|" .. least.cell
		.. "|" .. (least.side or 0) .. "|" .. (measured.head or 0)
end

-- What a test build logs a moment after a change: whether a section started anew, and the sizes asked for and got.
local function report(refs)
	local ids = {}
	for _i, section in ipairs(panels_state.ORDER) do
		local ok, id = pcall(function() return refs.covers[section]:get():getIdentity() end)
		id = ok and tostring(id) or "unreadable"
		local before = panels.identities and panels.identities[section]
		ids[section] = id
		if before and before ~= id then log.debug("section " .. section .. " started anew (" .. before .. " to " .. id .. ")") end
	end
	panels.identities = ids
	local function got(ref)
		local w, h = pixels(ref)
		return w and string.format("%.0fx%.0f", w / unit(), h / unit()) or "none"
	end
	local asked = panels.asked
	if asked == nil then return end
	local heights = {}
	for _i, section in ipairs(panels_state.ORDER) do
		heights[#heights + 1] = string.format("%s %.0f, got %s", section, asked.heights[section], got(refs.covers[section]))
	end
	log.debug(string.format("sizes at '%s' | window asked %s, got %s (least %.0f) | side %s %.0f, got %s | %s | head got %s", panels.structure(),
		asked.width and string.format("%.0f", asked.width) or "its content", got(refs.main), least.main,
		asked.has_side and (asked.open and "shown" or "hidden") or "none", asked.side, got(refs.side),
		table.concat(heights, " | "), got(refs.head)))
end

local Panels = react.RegisterRecipe("LmsPanels", function(params)
	-- the hooks first, the same on every drawing
	local drawn = react.useState(look())
	local late = react.useState("") -- a structure the game did not draw the window again for
	local refs = { main = react.useNodeRef(), side = react.useNodeRef(), head = react.useNodeRef(), ruler = react.useNodeRef(),
		covers = params.covers }
	local steps, waited = 0, 0
	react.onStep(function() -- on the main thread
		local ok, err = pcall(function()
			steps = steps + 1
			if steps <= 5 or steps % 30 == 0 then measure(refs) end
			local structure = panels.structure()
			if structure ~= params.structure and structure ~= late:old() then
				waited = waited + 1
				if waited > WAIT then
					log.debug("the game did not draw the window again for '" .. structure .. "'")
					late:set(structure)
				end
			end
			if structure ~= panels.reported then panels.reported, panels.check_sizes = structure, WAIT end
			if panels.check_sizes and log.DEBUG then
				panels.check_sizes = panels.check_sizes - 1
				if panels.check_sizes <= 0 then
					panels.check_sizes = nil
					measure(refs)
					local logged, why = pcall(report, refs)
					if not logged then log.once("could not log the sizes: " .. tostring(why)) end
				end
			end
			local now = look()
			if now ~= drawn:old() then drawn:set(now) end
		end)
		if not ok then fail("step", err) end
	end)
	react.onMouseEvent(function(evt) return guarded_mouse(evt) end) -- a drag whose events come here
	react.onUnmount(function()
		pcall(panels.drop_drag)
		panels.refs, panels.asked, panels.identities, panels.reported, measured.main = nil, nil, nil, nil, nil
	end)

	local ok, node = pcall(function()
		if not panels.active() then return draw_plain(params) end
		local structure = late:old() == panels.structure() and late:old() or params.structure
		return draw(params, { vehicles = structure:find("vehicles", 1, true) ~= nil, stops = structure:find("stops", 1, true) ~= nil }, refs)
	end)
	if ok then return node end
	fail("drawing", node)
	return draw_plain(params)
end)

-- INSTALLING ---------------------------------------------------------------------------------------------------------

local function make(nodes, before, after)
	return Panels{ nodes = nodes, before = before, after = after, structure = panels.structure(), covers = seam.refs or {} }
end

--- Called by install.lua after ordinary mods.
function panels.install(replacement_api)
	installed = seam.install(replacement_api, make)
end

--- For LmsManagerWindow: declares its hooks (one ref for each section). Call it on every drawing, before anything that
-- can fail.
function panels.use()
	local covers = {}
	for _i, section in ipairs(panels_state.ORDER) do covers[section] = react.useNodeRef() end
	return covers
end

--- For LmsManagerWindow, before it draws the game's window.
function panels.before_drawing(covers)
	seam.active = panels.active()
	seam.refs = log.DEBUG and covers or nil
end

local not_found = 0

--- For LmsManagerWindow, on every step: notices when the sections are not in the window.
function panels.step()
	if not panels.active() then return end
	if seam.failed then
		fail("window", seam.failed)
	elseif seam.found == 0 and seam.active then
		not_found = not_found + 1
		if not_found > 120 then fail("window", "the sections of the Line Manager were not found") end
	end
end

return panels
