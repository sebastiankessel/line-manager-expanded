--- Finds the three sections of the Line Manager while the game draws its window, and hands them to panels.lua.
-- The sections are local to the game's file, so they can't be replaced. But the game puts each into a layout beside a
-- cover with a class of its own ("line-manager, greyed-out" ...), and makes these with builtin.Component,
-- FloatingLayoutChild, FloatingLayout and BoxLayout. So: note the node with the class, follow it up through what holds
-- it, and act at the BoxLayout that holds all three. Each must be there exactly once, or the game's window is drawn.
-- While the panels are off every call goes straight on to the game (or to the mod that replaced the builtin before).
local react = require("::/gui/main/react.lua")
local builtin = require("::/gui/main/builtin.lua")
local sj_line_view = require("kesso247_line_manager_stats::/line_manager_stats/gui/sj_line_view.lua")
local log = require("kesso247_line_manager_stats::/line_manager_stats/gui/log.lua")

local panels_seam = {}

panels_seam.CONTENT = "ManagerWindowContent"
panels_seam.LINES = "LineManager" -- the section with the lines
local SECTION = {
	["line-manager, greyed-out"] = "lines",
	["vehicle-manager, greyed-out"] = "vehicles",
	["line-panel, greyed-out"] = "stops",
}
local COUNT = 3

panels_seam.active = false -- set by panels.lua: whether to act
panels_seam.measuring = false -- whether to draw the game's window, only with the covers as large as their sections
panels_seam.refs = nil -- section -> node ref for its cover, to measure it
panels_seam.failed = nil -- why the sections were not found
panels_seam.found = 0 -- how often they were
panels_seam.no_lines = false -- whether the Lines section was last drawn with its message after the list (no_lines_box)

local make -- function(found, before, after) -> node, by panels.lua
local tags = {} -- node -> section, for the drawing under way

local function in_content()
	local ok, name = pcall(react.getCurrentRecipeName)
	return ok and name == panels_seam.CONTENT
end

-- The param table among a recipe's arguments: a ref and a style may come before it.
local function param_of(...)
	for i = 1, select("#", ...) do
		local arg = select(i, ...)
		if type(arg) == "table" and not arg.is_react_ref_info and not arg.is_react_style_info then return arg end
	end
	return nil
end

local function tagged(node)
	if node == nil then return nil end
	return tags[node]
end

local function tag(section, node)
	if node ~= nil then tags[node] = section end
	return node
end

local function on_component(prev, ...)
	if not panels_seam.active then return prev(...) end
	local param = param_of(...)
	if param == nil then return prev(...) end
	local section = type(param.meta) == "table" and SECTION[param.meta.class]
	if section and in_content() then
		if section == "lines" then tags = {} end -- a new drawing of the window
		local ref = panels_seam.refs and panels_seam.refs[section]
		if ref and select("#", ...) == 1 then return tag(section, prev(react.ref(ref), param)) end
		return tag(section, prev(...))
	end
	local inner = tagged(param.layout)
	if inner then return tag(inner, prev(...)) end
	return prev(...)
end

local function on_child(prev, ...)
	if not panels_seam.active then return prev(...) end
	local param = param_of(...)
	if param == nil then return prev(...) end
	local inner = tagged(param.item)
	if select("#", ...) == 1 and (inner
		or (not panels_seam.measuring and param.h == nil and param.v == nil and in_content())) then
		-- a section itself, or its cover: as large as the room it gets, as the game does for its top bar
		local filling = {}
		for key, value in pairs(param) do filling[key] = value end
		filling.h, filling.v = -1, -1
		if inner then return tag(inner, prev(filling)) end
		return prev(filling)
	end
	if inner then return tag(inner, prev(...)) end
	return prev(...)
end

local function on_floating(prev, ...)
	if not panels_seam.active or next(tags) == nil then return prev(...) end
	local param = param_of(...)
	if param and type(param.children) == "table" then
		for _key, child in pairs(param.children) do -- pairs: the game leaves holes
			local inner = tagged(child)
			if inner then return tag(inner, prev(...)) end
		end
	end
	return prev(...)
end

-- The children in their order. The game leaves holes, and ipairs would stop at the first.
local function in_order(children)
	local places, result = {}, {}
	for place in pairs(children) do if type(place) == "number" then places[#places + 1] = place end end
	table.sort(places)
	for i, place in ipairs(places) do result[i] = children[place] end
	return result
end

-- Without a line or a depot the game puts "No lines or depots exist." between the toolbar and the list. SJ Line Manager UI
-- has its row of buttons at the top of the list, so the message pushes it down. Then the message goes after the list, and
-- the list keeps its place, so that it does not start anew with the first line. Returns the params to draw, or nil for
-- the game's.
local function no_lines_box(param)
	local children = type(param) == "table" and param.children
	if type(children) ~= "table" or children[1] == nil or children[3] == nil
		or param.orientation ~= builtin.type.Orientation.Vertical then return nil end
	for place in pairs(children) do if place ~= 1 and place ~= 2 and place ~= 3 then return nil end end
	if react.getCurrentRecipeName() ~= panels_seam.LINES then return nil end
	panels_seam.no_lines = false
	if children[2] == nil or not sj_line_view.active() then return nil end
	local changed = {}
	for key, value in pairs(param) do changed[key] = value end
	changed.children = { children[1], nil, children[3], children[2] }
	panels_seam.no_lines = true
	return changed
end

local function on_box(prev, ...)
	if panels_seam.active and select("#", ...) == 1 then
		local ok, changed = pcall(no_lines_box, (...))
		if ok and changed then return prev(changed) end
		if not ok then log.once("the empty list of lines stays as it is: " .. tostring(changed)) end
	end
	if not panels_seam.active or next(tags) == nil then return prev(...) end
	local param = param_of(...)
	if param == nil or type(param.children) ~= "table" or not in_content() then return prev(...) end
	local found, before, after, count, twice = {}, {}, {}, 0, false
	for _i, child in ipairs(in_order(param.children)) do
		local section = tagged(child)
		if section then
			twice = twice or found[section] ~= nil
			found[section], count = child, count + 1
		elseif count == 0 then
			before[#before + 1] = child
		else
			after[#after + 1] = child
		end
	end
	if count == 0 then return prev(...) end
	tags = {}
	if count ~= COUNT or twice then
		panels_seam.failed = "found " .. count .. " sections in the Line Manager instead of 3"
		return prev(...)
	end
	if panels_seam.measuring then
		panels_seam.found = panels_seam.found + 1
		return prev(...)
	end
	local ok, node = pcall(make, found, before, after)
	if ok and node ~= nil then
		panels_seam.found = panels_seam.found + 1
		return prev{ children = { node } }
	end
	panels_seam.failed = "could not make the panels: " .. tostring(node)
	return prev(...)
end

local HOOKS = {
	{ "Component", on_component },
	{ "FloatingLayoutChild", on_child },
	{ "FloatingLayout", on_floating },
	{ "BoxLayout", on_box },
}
local recipes = {}

--- Before ordinary mods: remembers the game's builtins. Some mods put a function of their own into the table later,
-- which the game can't look up as a recipe.
function panels_seam.early()
	for _i, hook in ipairs(HOOKS) do recipes[hook[1]] = builtin[hook[1]] end
end

--- After ordinary mods. Returns whether the seam is in place; anything missing means that nothing is changed.
function panels_seam.install(replacement_api, make_panels)
	make = make_panels
	local internals = _react
	if type(internals) ~= "table" or type(internals.recipeReplace) ~= "table"
		or type(internals.originalRecipeFn) ~= "table" then
		log.once("no panels: the game's builtins were not found")
		return false
	end
	local ids, prevs = {}, {}
	for i, hook in ipairs(HOOKS) do
		local id = recipes[hook[1]] ~= nil and react.GetRecipeId(recipes[hook[1]]) or nil
		local prev = id ~= nil and (internals.recipeReplace[id] or internals.originalRecipeFn[id]) or nil
		if type(prev) ~= "function" then
			log.once("no panels: the game's " .. hook[1] .. " was not found")
			return false
		end
		ids[i], prevs[i] = id, prev
	end
	for i, hook in ipairs(HOOKS) do
		local prev, act = prevs[i], hook[2]
		replacement_api.ReplaceRecipe(recipes[hook[1]], function(...) return act(prev, ...) end)
		if internals.recipeReplace[ids[i]] == nil then
			log.once("no panels: the game's " .. hook[1] .. " could not be replaced")
			return false
		end
	end
	return true
end

return panels_seam
