# mod.io images (1920x1080, PNG)

In `src/kesso247_line_manager_stats/_metadata/`, built by `tools/mod_images.py` from four in-game
screenshots Seb took on 2026-12-25 (his Argentina save, version 2.0.0, medium font, without SJ Line Manager
UI), in the game's own font (Lato 2, from `base/content/locale.zip`):

1. `0.png` (cover in the mod grid) and `1.png` (first gallery image), title card: "Line Insights", a short
   description, the line list, and three tiles (line health, balance trend, vehicle stats), with the Kesso247
   logo bottom-left (24 px in, from `~/Development/kesso247-brand/logo/`).
2. `2.png`, Line Rows: the columns with a triangle's tooltip, and tiles for line health, balance trend
   and passengers waiting (each column picked out, the rest dimmed).
3. `3.png`, Vehicle Rows: a selected line with its vehicle list, and tiles for load, condition and age.

The cropped screenshots are in `assets/screenshots/`: `lines.png`, `tooltip.png`, `vehicles.png` and
`passengers.png`. In `passengers.png` the waiting numbers were moved next to their icons by hand, at Seb's word,
to match the build of the same day in which they stand there. To
rebuild, put new crops there, adjust the coordinates in `tools/mod_images.py`, and run
`python3 tools/mod_images.py <folder with the Lato fonts> src/kesso247_line_manager_stats/_metadata`.

When only the mod's name changes, `python3 tools/retitle_images.py` writes the name on the existing cards again.

The cards still show ages as "79 years"; since 2.0.4 the game shows "79 y". Seb left that for the next time the
cards change (2026-12-29).
