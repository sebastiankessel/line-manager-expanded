# mod.io images (1920x1080, PNG)

In `src/kesso247_line_manager_stats/_metadata/`, built by `tools/mod_images.py` from in-game
screenshots Seb took (medium font, without SJ Line Manager UI): his Argentina save on 2026-12-25 for the line
rows, and version 3.0.0 on 2026-12-30 for the window, the side panel and the vehicle rows. In the game's own
font (Lato 2, from `base/content/locale.zip`; the npm package `lato-font` has the same one):

1. `0.png` (cover in the mod grid) and `1.png` (first gallery image), title card: "Line Insights", a short
   description, the whole window with the vehicles at the side, and three tiles (line health, balance trend,
   vehicle stats), with the Kesso247 logo bottom-left (24 px in, from `~/Development/kesso247-brand/logo/`).
2. `2.png`, Your Layout: the bars, the round buttons and the side panel, with a tile for each handle.
3. `3.png`, Line Rows: the columns with a triangle's tooltip, and tiles for line health, balance trend
   and passengers waiting (each column picked out, the rest dimmed).
4. `4.png`, Vehicle Rows: the vehicle list in the side panel, and tiles for load, condition and age.

The screenshots are in `assets/screenshots/`: `lines.png`, `tooltip.png`, `passengers.png` (cropped) and
`side_vehicles.png` (scaled to 2576 wide). In `passengers.png` the waiting numbers were moved next to their icons
by hand, at Seb's word, to match the build of the same day in which they stand there. To
rebuild, put new crops there, adjust the coordinates in `tools/mod_images.py`, and run
`python3 tools/mod_images.py <folder with the Lato fonts> src/kesso247_line_manager_stats/_metadata`.

When only the mod's name changes, `python3 tools/retitle_images.py` writes the name on the existing cards again.
