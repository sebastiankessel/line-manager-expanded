# Line Manager Stats

A Transport Fever 3 mod that adds seven columns to the game's own Line Manager, so weak, empty or old
lines and vehicles stand out without opening each one.

**Line rows**

- **Cargo:** icons of what the line carries, passengers first. With more than three cargo types,
  two icons and "+N" (its tooltip names the others).
- **Vehicles:** the number of vehicles on the line, red when it has none, orange when
  some are past their lifespan (the tooltip says how many).
- **Balance:** the line's profit or loss over the last 12 months, red when negative. The tooltip
  gives the exact amount. For a line younger than a year the figure is grey, and the tooltip says
  how old the line is, so a partial year isn't compared with full ones.
- **Line load:** how full all the line's vehicles are now, as a percentage of their capacity. The
  tooltip gives the numbers.

**Vehicle rows**

- **Load:** how full the vehicle is now, as a percentage of its capacity.
- **Condition:** the game's condition icon, as in the vehicle window.
- **Age:** the vehicle's age, red once its lifespan is reached. The tooltip shows how much of the
  lifespan is used.

The game's own problem icons stay where they are, after the new columns.

## Settings

Each column has its own On/Off switch: the gear next to the mod in the mod list, also when loading a
savegame. All are on by default. Hover over a setting's name for what it shows.

- **Cargo Icons**, **Vehicle Count**, **12-Month Balance**, **Line Load**: the line-row columns
- **Aging Vehicles**: the orange vehicle count (needs Vehicle Count)
- **Vehicle Load**, **Vehicle Condition**, **Vehicle Age**: the vehicle-row columns

### Switching columns while you play (Mod Settings)

With the [Mod Settings](https://mod.io/g/transportfever3/m/mod-settings) mod (`tuatara_mod_settings`)
in the game, its gear button at the top left opens a window where the same settings can be switched
on and off while you play. A change shows within two seconds. Switches that differ from the mod's
settings are kept in the savegame. Without Mod Settings, nothing changes: the columns follow the mod's
settings. With Mod Settings, the rows are taken over even when every column is off in the mod's
settings, so the columns can still be switched on in the window. When another Line Manager mod's rows
are used (it comes first in the mod list), the window greys the switches out and says why.

## Layout

So the columns line up, line names in the Line Manager get a fixed width and long names are cut
short. In the vehicle list, the vehicle picture gets a fixed width and a long train scrolls inside
it. These layout changes stay even with every column switched off, and when another Line
Manager mod's version of the rows is used (it comes first in the mod list).

## Install

Subscribe on mod.io (in the game's Mod Hub) and enable the mod in the mod list.

**Safe to add and safe to remove at any time.** The mod changes only the user interface, nothing in
the game world. You can add it to a running savegame, and you can switch it off or delete
it at any time: your savegames keep loading as before.

## Compatibility

If you use other mods that change the Line Manager, this mod only works when it loads before them in the mod list.

- With **UI Overhaul**: if Line Manager Stats is above it, the seven columns show and UI Overhaul's
  "Line Manager" part switches itself off (its other features stay). If UI Overhaul is above, its
  version of the rows is used instead.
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
