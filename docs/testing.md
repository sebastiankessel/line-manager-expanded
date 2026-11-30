# In-game test checklist

Deploy with `tools/deploy.sh`, start the game with the mod enabled, then check each point. After
each run, look for lines starting with `[line_manager_expanded]` in
`~/Library/Application Support/Steam/userdata/<id>/3493540/local/crash_dump/stdout.txt`.

## Line rows

- [ ] All three columns show, before the game's problem icons, lined up across rows
- [ ] Passenger line: passenger icon first
- [ ] Lines with 0, 1, 3 and 5 cargo types (5: two icons and "+3", tooltip names the hidden three)
- [ ] Each cargo icon's tooltip names its cargo
- [ ] Vehicle count tooltip "Vehicles"; a line with 0 vehicles shows "0" in red
- [ ] Line with no vehicles and no loading stops: no cargo icons, "0" red, balance in its normal colour, no error
- [ ] Negative balance in red; tooltip "Profit or loss in the last 12 months: $..." matches the line window's figure
- [ ] Line younger than 12 months: balance grey, tooltip says how old it is
- [ ] Depot rows unchanged

## Vehicle rows

- [ ] Load, condition and age show after the vehicle picture, before the problem icons
- [ ] Empty vehicle 0%, full vehicle 100%
- [ ] Vehicle without capacity: load blank
- [ ] Multi-cargo truck with unset compartments: load counts them in the capacity (as the Statistics do)
- [ ] Train with old and new carriages: condition averaged, age from the oldest part
- [ ] Vehicle past its lifespan: age red, tooltip "Lifetime Reached"; otherwise "..% of Lifetime (.. Remaining)"
- [ ] Long vehicle name and long train: the figures stay inside the list (decide here whether the vehicle-list width caps are needed)

## Settings

- [ ] Each of the six columns switched off on its own: only that column disappears
- [ ] All six off: rows exactly as without the mod; log says "all columns off"

## General

- [ ] Problem/caution icons still shown in every row
- [ ] Small, medium and large font: figures not cut off
- [ ] Line Manager with 100+ lines: scrolling as fast as without the mod
- [ ] UI Overhaul below this mod: our columns show; UI Overhaul's Line Manager part off, its other features on
- [ ] UI Overhaul above this mod: UI Overhaul's rows; no errors
- [ ] UI Overhaul's "Line Manager" setting off: our columns show
- [ ] Mod added to an existing save, and removed again: the save loads, no errors
- [ ] No `[line_manager_expanded]` error lines in the log
- [ ] Mod Hub validation (upload screen, without publishing) passes
