# In-game test checklist

Deploy with `tools/deploy.sh`, start the game with the mod enabled, then check each point. After
each run, look for lines starting with `[kesso247_line_manager_stats]` in
`~/Library/Application Support/Steam/userdata/<id>/3493540/local/crash_dump/stdout.txt`.

## Line rows

- [x] All three columns show, before the game's problem icons, lined up across rows
- [x] Passenger line: passenger icon first
- [ ] Lines with 0, 1, 3 and 5 cargo types (5: two icons and "+3", tooltip names the hidden three)
- [ ] Each cargo icon's tooltip names its cargo
- [x] Vehicle count tooltip "Vehicles"; a line with 0 vehicles shows "0" in red
- [ ] Line with no vehicles and no loading stops: no cargo icons, "0" red, balance in its normal colour, no error
- [x] Negative balance in red; tooltip "Profit or loss in the last 12 months: $..." matches the line window's figure
- [x] Line younger than 12 months: balance grey, tooltip says how old it is
- [x] Depot rows unchanged
- [ ] Line load: matches the vehicles' own loads; the tooltip gives on board and capacity
- [ ] Line load: blank for a line without vehicles; "100%" is not cut off at any font size
- [ ] Line load: long line names and the row's hover buttons still fit beside the fourth column
- [ ] Vehicle count orange when vehicles are past their lifespan; the tooltip count matches the red ages in the vehicle rows
- [ ] Line Manager as smooth as before with many vehicles per line (Line load reads every vehicle)

- [ ] Without SJ Line Manager UI, the Line Manager is 302 wider (names of about 50 letters show in full at medium text), also with long line names: line list, vehicle list and line details all fill it, nothing is cut off or doubled, at small, medium and large font
- [ ] All seven columns, a problem icon and the four hover buttons fit in one line row
- [ ] Line health: no triangle on a good line; red on a line without vehicles and on one with a loss; the tooltip gives the reasons
- [x] Line health: orange when half of the vehicles are past their lifespan
- [ ] Line health: the tooltip and the triangle leave out what is switched off. Only Line Health and Aging Vehicles on: an orange triangle on each line with a vehicle past its lifespan, and only that line in the tooltip
- [ ] Line health: no triangle for the loss of a line younger than a year
- [ ] Trend: arrow up, down or dash on a line older than two years, blank on a younger one; the tooltip gives the earlier amount
- [ ] Waiting: matches the sum of the line's stops in the game; blank for a cargo line
- [ ] Waiting: bulldoze a station of a line: the figure goes blank, no crash

- [ ] Every line column off: the Line Manager is as narrow as the game's own (500), and beside SJ Line Manager UI as wide as SJ alone makes it
- [ ] One line column on: only a little wider; the name and the figure don't overlap, and the hover buttons don't cover them
- [ ] Every line column on: as wide as before (as in revision 16)
- [ ] The width changes within about 2 s of a switch in this mod's window, in K247 Control Panel and in SJ Options, with the Line Manager open
- [ ] Switching the vehicle columns does not change the width that the line list asks for

## Vehicle rows

- [x] Load, condition and age show after the vehicle picture, before the problem icons
- [ ] Empty vehicle 0%, full vehicle 100%
- [ ] Vehicle without capacity: load blank
- [ ] Multi-cargo truck with unset compartments: load counts them in the capacity (as the Statistics do)
- [ ] Train with old and new carriages: condition averaged, age from the oldest part
- [ ] Vehicle past its lifespan: age red, tooltip "Lifetime Reached"; otherwise "..% of Lifetime (.. Remaining)"
- [x] Long vehicle name and long train: the figures stay inside the list (decide here whether the vehicle-list width caps are needed)
- [ ] A train with a long engine, and one with two engines: the picture and the wagon count show in full with every line column on, with and without SJ Line Manager UI
- [ ] Every line column off: the picture is narrower, a long train scrolls in it, and load, condition and age still show in full
- [ ] The wagon count sits on the wagon, not at the end of the free room; the figures line up in rows with trains of different lengths
- [x] Beside SJ Line Manager UI, every line column of ours off: the picture has room up to 170; vehicle names and SJ's length, load, balance and row buttons are not cut off at the right
- [ ] Beside SJ Line Manager UI, a list of trams or buses, in the window and in the side panel: the picture's column is only as wide as the longest picture; names, length, load and balance show in full
- [ ] Beside SJ Line Manager UI: condition and age line up in every row, also with a problem icon in one row, a vehicle younger than a year, and trains of different lengths; hovering a row moves nothing
- [ ] Every line column off and only Vehicle Condition on: the picture gets the room of the other two columns, and the condition icon still shows in every row
- [ ] Every vehicle column off: the vehicle rows look as in the game without the mod
- [ ] Age: "79 y", with the game's "79 years" on top of the tooltip; a vehicle younger than a year keeps the game's text

## Settings

- [ ] Each of the ten columns switched off on its own: only that column disappears
- [ ] Aging Vehicles off: the count is never orange
- [ ] All eleven off in the mod list: rows look as without the mod, and the columns come back when switched on in the window

## Settings button and window

- [ ] The button shows at the top of the screen with the three-row icon, next to the other mods' buttons, same size and fill
- [ ] Its tooltip and the window's texts show in the game's language
- [ ] The window has eleven rows in two groups, each with a help text under its name, Off and On, and its tooltip; nothing is cut off at any font size
- [ ] Switching a column off and on with the Line Manager open: it goes and comes back within about 2 s
- [ ] Switching all line columns off, then one back on: it shows again in the same rows
- [ ] Close and reopen the window: the buttons show the switched values
- [ ] Save, load the save again: the switched values hold; another save keeps the mod list's settings
- [ ] A save with columns switched in Mod Settings (revision 14 or older): the values hold
- [ ] UI Overhaul above this mod: the buttons are greyed out with the reason
- [ ] With Mod Settings in the game: its window no longer lists this mod; no errors in the log

## General

- [x] Problem/caution icons still shown in every row
- [ ] Small, medium and large font: figures not cut off
- [ ] Line Manager with 100+ lines: scrolling as fast as without the mod
- [x] UI Overhaul below this mod: our columns show; UI Overhaul's Line Manager part off, its other features on
- [x] UI Overhaul above this mod: UI Overhaul's rows; no errors
- [x] With SJ Line Manager UI: line names show in full, no doubled cargo, count or balance, the columns line up, the New Line button is inside the window
- [ ] With SJ Line Manager UI: "Short Balance" off in SJ Options brings this mod's balance back
- [ ] With SJ Line Manager UI: "Cargo Icons" off in SJ Options with the Line Manager open: this mod's icons appear within about 3 s, also while the game is paused
- [ ] ... then on again: every row keeps cargo icons (both sets for up to about 8 s) without the mouse touching it, also while paused
- [ ] ... then move the mouse over a row, or close and reopen the Line Manager: one set of icons per row, none doubled for good
- [ ] ... off with the Line Manager open, then on with it closed: reopened, the rows show one set of icons, without the mouse touching them
- [ ] ... with only Cargo Icons on in this mod, names and icons don't overlap while this mod's icons are shown
- [ ] UI Overhaul's "Line Manager" setting off: our columns show
- [x] Mod added to an existing save, and removed again: the save loads, no errors
- [x] No `[kesso247_line_manager_stats]` error lines in the log
- [x] Mod Hub validation (upload screen, without publishing) passes

## Panels (on at first; Resizable Line Manager must be off)

- [ ] Off: the Line Manager looks as before
- [ ] On, nothing dragged ("The game's" at Sizes): the window is as large as with the panels off (`the whole window at` in the log gives both sizes). Each section is about 9 units lower: that is the room for the bars and the strip with the grip. No button, the statistics line and the row for the next stop are cut
- [ ] The first time the window opens in a game, it changes to the panels after a moment, without a jump
- [ ] The grip dragged as far left as it goes, with and without SJ Line Manager UI, and with the side panel hidden: the sections reach the right edge of the window, no empty strip beside them; the hover buttons of a line row show in full
- [ ] A section moved to the side: the window keeps its width and height
- [ ] A bar makes one section taller and the other shorter; the grip resizes the window; both follow the mouse, also when it leaves the handle
- [ ] A drag whose button is released outside the game's window (windowed mode) ends there; if it ever goes on, the next click ends it
- [ ] The button at the right end of the bar above Vehicles moves them to the side panel, and the one above the panel back; the same for Stops; the panel is as tall as the window
- [ ] Both at the side: one panel with one bar, which can be dragged; the bar between the columns sets the width
- [ ] The tab at the right edge hides and shows the side panel; the list in it keeps its scroll position; the grip stays
- [ ] Vehicles at the side, beside SJ Line Manager UI: long names show in full, no figure is cut; narrower, the names give way first
- [ ] The game's close button is free in every layout
- [ ] Closed and reopened, in another save, and after a restart: the same layout
- [ ] The settings are in the mod's own window and in K247 Control Panel, and match the buttons
- [ ] The settings window stays open while a section is moved or a bar dragged in the Line Manager: it shows the new values, a drag at its end
- [ ] A value of the mod list (Panels, Vehicles, Stops) counts once in a savegame: changed in the game, then another save and back, it does not return. Moved to the side there or in the settings, a section is shown also when the side panel was hidden
- [ ] Only a height dragged and Vehicles at the side: after a restart the window's column is as wide as before
- [ ] A game without lines and depots, with SJ Line Manager UI: its row (Flat List, Level ...) is right under the toolbar, and "No lines or depots exist." is in the middle of the room below. The same place after the first line or depot, and after the last one is deleted. Without SJ: as in the game
- [ ] With Resizable Line Manager on: the panels stay off, the settings say why, the columns work
- [ ] With SJ Line Manager UI and with Platform Picker
- [ ] Text Scaling Large, and UI scaling below 100%: nothing is cut off

## Results (2026-11-29, build 40444)

- Vanilla test game and the user's own save (with Improved Line Manager and other GUI mods): columns
  shown, no `[kesso247_line_manager_stats]` lines in the log.
- Known limit: a line row with a game problem icon sits one icon-width to the left of the others (the
  row lines its content up from the right; fixed-width slots for the icon had no effect in game).
- UI Overhaul above this mod: UI Overhaul's rows win (its own check); below: our columns, and UI
  Overhaul logs that it steps back for this mod.
- Mod Hub validation (PC and console) passes with the cover image.
- After the review fixes: the new build checked in game, rows show their own figures. (The line list
  can't be sorted; rows are reused when filtering or scrolling.)
- Published on mod.io (entry 6564455; revision 2 since 2026-11-30, history in CHANGELOG.md): https://mod.io/g/transportfever3/m/line-manager-stats
- Not yet run: font sizes other than medium, 100+ lines scrolling, removing the mod from a save.
