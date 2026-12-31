--- The panels of the Line Manager: bars between the sections, a grip at the bottom right, and a side panel for the
-- vehicles and the stops. The layout is in panels_state.lua, its file in panels_store.lua; panels_seam.lua finds the
-- game's sections. With the panels off nothing here draws, and the window is the game's.
--
--   [ top bar       | |            X]       X: the game's close button
--   [ lines         : | vehicles   >]       >, <: the buttons that move a section, in the empty edge of its column
--   [== bar ==========|== bar ======] tab
--   [ (stops)      >: | stops      >]
--   [ foot                         ◢]
--
-- Nothing dragged and nothing at the side: the window and its sections are as large as the game's, and in the same
-- places. The handles stand in the gaps and the empty edges the game has (panels_state.lua). How the game shares the
-- height is not in its stylesheet alone, so the first time the window opens it is drawn as the game's and measured.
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
local text_width = require(GUI .. "text_width.lua")
local log = require(GUI .. "log.lua")

local panels = {}

panels.CLASS = "lms-panels" -- on LmsManagerWindow while the panels are on; also in panels.css.lua
local RESIZE = 4 -- gui_react_util.getMouseCursorInteger("Resize")
local RULER = 200
local STEADY = 10 -- steps without a change before a measure counts: the window opens with a movement
local GIVE_UP = 180 -- steps of measuring before the sizes of the game's stylesheet are used
local WAIT = 10 -- steps for the game to draw the window again after a section moved

local installed = false
local failed = false
local least = { main = widths.WINDOW, cell = 0 }
local measured = {} -- main, head and unit, from the window as drawn
local baseline = {} -- game: the heights the game gives the sections; key: the text size they were measured with
-- the room for names in a side panel as wide as its rows; wait: steps until the game has laid out the last change of it
local names = { width = panels_state.NAMES_MOST, most = 0, wait = 0 }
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

local function text_key()
	local ok, size = pcall(text_width.font_size)
	return ok and size or 0
end

-- Whether the game's own sizes are needed and not known yet: then its window is drawn, and panels.step measures it.
-- Beside a side panel that is also the width, unless the player has set one.
local function measuring()
	local state = store.state()
	if baseline.game ~= nil and baseline.key == text_key() then return false end
	return not (state.mine and state.height)
		or (state.vehicles or state.stops) and not (state.mine and state.width) and measured.plain == nil
end

--- What only a new drawing of the whole window can change: "" while the panels are off.
function panels.structure()
	if not panels.active() then return "" end
	if measuring() then return "measure" end
	local state = store.state()
	return "on" .. (state.vehicles and " vehicles" or "") .. (state.stops and " stops" or "")
end

--- For window.lua, on every step and drawing: the least widths for the columns shown at `step`. The vehicle rows' cell
-- grows with the window (column_widths.lua), so a side panel with them must grow too.
function panels.set_least(step, cell, sj_size)
	-- What rows.css.lua gives the window at least, without its padding. A column dragged narrower than that left an empty
	-- strip at its right (76 of 802, observed in game, 2026-12-31).
	least.main = widths.WINDOW + widths.wider(step)
	if sj_size then least.main = math.max(least.main, widths.sj_pad(step, sj_size) + 130 - 2 * panels_state.PAD) end
	least.cell = cell - widths.PICTURE_CELL
	least.sj = sj_size ~= nil
	least.rows = tostring(step) .. (sj_size and " sj fit" or "") -- "fit": sizes kept before revision 22 had wider pictures in them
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
	local first
	-- SJ Line Manager UI adds columns to the vehicle rows and lets the game's window grow with them; so does the panel
	local natural = vehicles and least.sj or false
	if vehicles then
		side = side + least.cell
		first = natural and measured.side or side + panels_state.NAMES_MOST - panels_state.NAMES
	end
	return { screen_width = w / u, screen_height = h / u, least_main = least.main, least_side = side, side = first,
		main = measured.main and math.max(least.main, measured.main), head = measured.head,
		game = baseline.game,
		rows = least.rows, side_natural = natural, names = natural and names.width or nil }
end

--- The classes for LmsManagerWindow, to follow its others: "" while the game's window is drawn. The game's limits for
-- the size of its window stay in force until the player's layout needs more.
function panels.window_class()
	if not panels.active() or measuring() then return "" end
	local state = store.state()
	local class = ", " .. panels.CLASS .. (seam.no_lines and ", lms-panels-no-lines" or "")
	local ok, wide = pcall(panels_state.names, state, room(), least.sj)
	if not ok then
		fail("sizes", wide)
		return ""
	end
	-- a new class draws the whole window again: once at the end of a drag, not on the way
	if drag then wide = drag.names or wide drag.names = wide end
	if wide > panels_state.NAMES then class = class .. ", lms-names-" .. string.format("%d", wide) end
	if state.mine and state.height then return class .. ", lms-panels-any-size" end
	if state.vehicles or state.stops or (state.mine and state.width) then return class .. ", lms-panels-any-width" end
	return class
end

-- Reads the window as drawn.
local function measure(refs)
	local ruler = pixels(refs.ruler)
	if ruler and ruler > 0 then measured.unit = ruler / RULER end
	if panels.asked and panels.asked.width == nil then -- else it is only what we asked for
		local main = pixels(refs.main)
		if main and main > 0 then
			measured.main = main / unit()
			-- how wide the game's window is with these columns: it stays so when a section moves to the side
			if not panels.asked.has_side then measured.plain = { least = least.main, main = measured.main } end
		end
	end
	local asked = panels.asked
	if asked and asked.open and asked.side == nil then
		local side = pixels(refs.side)
		if side and side > 0 then
			measured.side = side / unit()
			local width = names.width
			if asked.side_most > names.most + 1 then
				width = panels_state.NAMES_MOST
			-- the rows want more than there is: the names give way, so that no figure is cut. One step at a time, and
			-- only from a panel that shows the last one: during a drag the names stay as they are.
			elseif names.wait == 0 and not drag and measured.side >= asked.side_most - 1 then
				width = math.max(panels_state.NAMES, width - 40)
			end
			if width ~= names.width then names.width, names.wait = width, WAIT end
			names.most = asked.side_most
		end
	end
	local _w, head = pixels(refs.head)
	if head and head > 0 and math.abs(head / unit() - (measured.head or panels_state.HEAD)) > 0.5 then
		measured.head = head / unit()
	end
end

-- The top and the bottom of a node, and its width, in UI units, or nil.
local function rows_of(ref)
	local ok, top, bottom, width = pcall(function()
		if ref:hasExpired() or ref:get() == nil then return nil end
		local a, b = ref:get():getPosition(0, 0), ref:get():getPosition(1, 1)
		local sw, sh = screen()
		local u = unit_by_rule()
		return a.y * sh / u, b.y * sh / u, (b.x - a.x) * sw / u
	end)
	if ok and type(top) == "number" and type(bottom) == "number" then return top, bottom, width end
	return nil
end

local steady, waited_for, last_seen = 0, 0, nil

-- One step of measuring the game's window. A section is as high as the way to the next one, less the gap.
local function measure_game(covers)
	waited_for = waited_for + 1
	local lines, _a = rows_of(covers.lines)
	local vehicles, _b = rows_of(covers.vehicles)
	local stops, stops_end = rows_of(covers.stops)
	local _top, bottom, width = rows_of(covers.window)
	if lines and vehicles and stops and bottom then
		local gap = panels_state.GAP
		local seen = { lines = vehicles - lines - gap, vehicles = stops - vehicles - gap,
			-- the game's window can cut the stops off
			stops = math.min(stops_end - stops, bottom - panels_state.BOTTOM - stops) }
		local text = string.format("%.1f %.1f %.1f %.1f", seen.lines, seen.vehicles, seen.stops, width)
		steady = text == last_seen and steady + 1 or 0
		last_seen = text
		if steady >= STEADY then
			local sound = width > 0
			for _i, section in ipairs(panels_state.ORDER) do
				sound = sound and seen[section] >= panels_state.LEAST[section] / 2 and seen[section] <= 2 * panels_state.GAME[section]
			end
			log.debug("the game's sizes (lines, vehicles, stops, window's width): " .. text .. (sound and "" or ", not used"))
			baseline = { game = sound and seen or panels_state.GAME, key = text_key() }
			if sound then measured.plain = { least = least.main, main = width - 2 * panels_state.PAD } end
		end
	end
	if measuring() and waited_for > GIVE_UP then
		log.once("could not measure the Line Manager; the panels use the sizes of the game's stylesheet")
		baseline = { game = panels_state.GAME, key = text_key() }
	end
	if not measuring() then steady, waited_for, last_seen = 0, 0, nil end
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
	-- A press while a drag goes on: its release never came. Not the press the drag began with, which others get too.
	if (evt.type == Type.PressedOutside or evt.type == Type.Pressed) and evt.button == 0 then
		if evt.x ~= drag.x or evt.y ~= drag.y then end_drag("a press elsewhere, no release came") end
		return false
	end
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
local function sized(key, class, width, height, content, ref, most)
	local style = { size = { width, height }, maxSize = most and { most, -1 } or nil }
	local param = { meta = { localKey = key, class = class, styleSheet = styleutil.makeStyle(style) },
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

-- A column: its sections with a bar above each but the first. At the right end of a bar stands the button that moves the
-- section under it.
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
	-- Alone and never dragged, the column takes the width the game gives its window. Beside the side panel this holds it
	-- open: as wide as it was before, or as far as its rows need.
	local strut = 1
	if sizes.has_side and sizes.width == nil then
		strut = least.main
		if measured.plain and measured.plain.least == least.main then
			strut = math.max(strut, math.floor(measured.plain.main + 0.5))
		end
	end
	main[#main + 1] = sized("lms-strut", "lms-panels-strut", strut, 0)
	add_sections(main, main_list, params.nodes, sizes, false)
	for _i, node in ipairs(params.after) do main[#main + 1] = node end
	local class = "lms-panels-main"
	if sizes.width then class = class .. ", lms-panels-wide" elseif not sizes.has_side then class = class .. ", lms-panels-plain" end
	local columns = { sized("lms-main", class, sizes.width or -1, -1, layout("Vertical", main), refs.main) }

	if sizes.has_side then
		columns[#columns + 1] = handle("split", _("Drag to set the width of the side panel."), nil, nil, not sizes.open)
		-- the button stands at the left of the head: the game's close button is at the right
		local side = { sized("lms-side-head", "lms-panels-row", -1, measured.head or panels_state.HEAD,
			layout("Horizontal", { dock_button(side_list[1], true) })) }
		-- holds a column open that is as wide as its content
		side[#side + 1] = sized("lms-side-strut", "lms-panels-strut", sizes.side and 1 or math.min(room().least_side, sizes.side_most), 0)
		add_sections(side, side_list, params.nodes, sizes, true)
		columns[#columns + 1] = sized("lms-side", sizes.open and "lms-panels-side" or "lms-panels-side, lms-panels-folded",
			sizes.side or -1, -1, layout("Vertical", side), refs.side, sizes.side or sizes.side_most)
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
		.. "|" .. tostring(least.sj) .. (names.width) .. "|" .. (measured.head or 0)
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
	log.debug(string.format("sizes at '%s', names %d | window asked %s, got %s (least %.0f) | side %s %.0f, got %s | %s | head got %s", panels.structure(),
		panels_state.names(store.state(), room(), least.sj), asked.width and string.format("%.0f", asked.width) or "its content", got(refs.main), least.main,
		asked.has_side and (asked.open and "shown" or "hidden") or "none", asked.side_shown, got(refs.side),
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
			names.wait = math.max(0, names.wait - 1)
			if steps <= 5 or steps % 30 == 0 then measure(refs) end
			local structure = panels.structure()
			if structure ~= "measure" and structure ~= params.structure and structure ~= late:old() then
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
	covers.window = react.useSelfRef()
	return covers
end

--- For LmsManagerWindow, before it draws the game's window.
function panels.before_drawing(covers)
	seam.active = panels.active()
	seam.measuring = seam.active and measuring()
	seam.refs = (seam.measuring or log.DEBUG) and covers or nil
end

local not_found = 0

local window_seen, window_wait -- for the log of a test build

-- The size of the whole window, also with the panels off, to compare the two.
local function log_window(covers)
	local now = panels.active() and panels.structure() .. panels.window_class() or "off"
	if now ~= window_seen then window_seen, window_wait = now, 3 * WAIT end
	if window_wait == nil then return end
	window_wait = window_wait - 1
	if window_wait > 0 then return end
	window_wait = nil
	local top, bottom, width = rows_of(covers.window)
	if top then log.debug(string.format("the whole window at '%s': %.1f x %.1f", now, width, bottom - top)) end
end

--- For LmsManagerWindow, on every step: measures the game's window, and notices when the sections are not in it.
function panels.step(covers)
	if log.DEBUG then log_window(covers) end
	if not panels.active() then return end
	if seam.failed then
		fail("window", seam.failed)
	elseif seam.found == 0 and seam.active then
		not_found = not_found + 1
		if not_found > 120 then fail("window", "the sections of the Line Manager were not found") end
	elseif seam.measuring and measuring() then
		measure_game(covers)
	end
end

return panels
