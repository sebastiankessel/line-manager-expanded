# Line Insights

Called Line Manager Stats before version 2.0.

A Transport Fever 3 mod that adds ten columns to the game's own Line Manager, so weak, empty or old
lines and vehicles stand out without opening each one. It also lets you resize the Line Manager and move
its vehicles and stops to a side panel.

**Line rows**

- **Line health:** a warning triangle right after the name, only on a line that needs attention; the
  tooltip gives the reasons. Red: no vehicles, or a loss over the last 12 months (not for a line younger
  than a year). Orange: half of its vehicles are past their lifespan, or it is at least 90% full and more
  passengers wait than all its vehicles can hold. A reason counts only while
  its column is on. With Vehicle Count off, one vehicle past its lifespan is enough.
- **Cargo:** icons of what the line carries, passengers first. With more than three cargo types,
  two icons and "+N" (its tooltip names the others).
- **Vehicles:** the number of vehicles on the line, red when it has none, orange when
  some are past their lifespan (the tooltip says how many).
- **Balance:** the line's profit or loss over the last 12 months, red when negative. The tooltip
  gives the exact amount. For a line younger than a year the figure is grey, and the tooltip says
  how old the line is, so a partial year isn't compared with full ones.
- **Trend:** an arrow that compares the balance with the 12 months before, a dash for a change of 10% or
  less. The tooltip gives the earlier amount. Blank until the line has run for two years.
- **Line load:** how full all the line's vehicles are now, as a percentage of their capacity. The
  tooltip gives the numbers.
- **Waiting:** how many passengers wait for the line now, at all its stops together. Blank for a line
  without passengers, or with a stop whose station is gone.

**Vehicle rows**

- **Load:** how full the vehicle is now, as a percentage of its capacity.
- **Condition:** the game's condition icon, as in the vehicle window.
- **Age:** the vehicle's age, red once its lifespan is reached. The tooltip shows how much of the
  lifespan is used.

The game's own problem icons stay where they are, after the new columns.

## Resizing and the side panel

The window keeps its size until you drag something.

- Drag the bottom right corner to resize the window, and the bars to make one section taller and the other shorter.
- The round button at Vehicles or Stops moves that section to a panel on the right, as tall as the window, and back.
  With both there, they share one panel with a bar between them.
- The tab on the right edge hides and shows the side panel.
- The layout is the same in every savegame (`mod_presets/kesso247_line_manager_stats` in the game's user data).
- With a gamepad, or while Resizable Line Manager is on, the panels stay off.

## Settings

The Line Insights button at the top of the screen (three rows) opens a window with Off and On
per column, so you can switch columns on and off while you play. A change shows within two seconds and
is kept in the savegame. All are on by default. Hover over a setting's name for what it shows.

- **Line Health**, **Cargo Icons**, **Vehicle Count**, **12-Month Balance**, **Balance Trend**, **Line Load**,
  **Passengers Waiting**: the line-row columns
- **Aging Vehicles**: the orange vehicle count (needs Vehicle Count or Line Health)
- **Vehicle Load**, **Vehicle Condition**, **Vehicle Age**: the vehicle-row columns
- **Panels**, **Vehicles**, **Stops**, **Side panel**, **Sizes**: the resizing and the side panel, the same in
  every savegame

The gear next to the mod in the mod list has the switches for the columns, and Panels, Vehicles and Stops.
A column's switch applies until you change that column in the window. When another Line Manager mod's rows are used (it comes first in the mod list),
the window greys the buttons out and says why.

## Layout

With every line column on, the Line Manager is 302 wider than the game's, to make room for the columns
and the line names. Hide some and it gets narrower; with none shown it has the game's own width.
So the columns line up, line names in the Line Manager get a fixed width and long names are cut
short. In the vehicle list, the vehicle picture is as wide as the train, up to a limit; a longer train
scrolls inside it. The limit is 90 to 240, more when the window is wider and when vehicle columns are
hidden, and always 180 beside SJ Line Manager UI. With every vehicle column off it is the game's own.
The width caps stay even with every column switched off, and when another Line Manager mod's version of
the rows is used (it comes first in the mod list).

## Install

Subscribe on mod.io (in the game's Mod Hub) and enable the mod in the mod list.

**Safe to add and safe to remove at any time.** The mod changes only the user interface, nothing in
the game world. You can add it to a running savegame, and you can switch it off or delete
it at any time: your savegames keep loading as before.

## Compatibility

If you use other mods that change the Line Manager, this mod only works when it loads before them in the mod list.

- With **UI Overhaul**: if Line Insights is above it, the ten columns show and UI Overhaul's
  "Line Manager" part switches itself off (its other features stay). If UI Overhaul is above, its
  version of the rows is used instead.
- With **SJ Line Manager UI**: it already shows the cargo, the vehicle count and the balance in the line
  rows, so Line Insights leaves those three out and adds its other four. A column you switch off in SJ
  Options comes back here. SJ sizes the window.
- The mod relies on internals of the game's user interface, which game updates can change. If a
  part of it fails, the rows fall back to the game's own and the rest of the game keeps working.

## Reporting a problem

Name the window, your mod list in its order, and add the lines starting with
`[kesso247_line_manager_stats]` from the game log: `stdout.txt` in
`Steam/userdata/<your Steam id>/3493540/local/crash_dump` (copy it before you start the game again).

## Development

- `npm install`, then `npm test` runs the Lua specs (Node + fengari, no native Lua needed).
- `python3 tools/check_strings.py` checks the translations; `python3 tools/content_index.py`
  rewrites `_content.json`.
- `tools/deploy.sh` copies `src/kesso247_line_manager_stats` into the game's staging area
  (`--remove` takes it out again).
- `docs/testing.md` is the in-game checklist.

## Credits

Based on UI Overhaul by maxblan (https://github.com/maxblan/ui-overhaul), MIT License. See
`THIRD_PARTY_NOTICES.md`; the shipped mod carries the notice in `license_third_party.txt`.

## License

MIT, see `LICENSE`.
