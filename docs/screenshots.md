# mod.io images (1920x1080, PNG)

In `src/kesso247_line_manager_stats/_metadata/`, built by `tools/mod_images.py` from two in-game
screenshots taken 2026-11-29 (vanilla test game, build 40444, medium font, ⌘⇧3 on a 5120x2880 display),
in the game's own font (Lato, from `base/content/locale.zip`):

1. `0.png` (cover in the mod grid) and `1.png` (first gallery image), title card: "Line Insights", a one-line description, the line list, and three tiles
   (line stats, 12-month balance, vehicle stats), with the Kesso247 logo bottom-left (24 px in,
   from `~/Development/kesso247-brand/logo/`).
2. `2.png`, Line Rows: description, the line list with a young line's balance tooltip, and tiles for
   cargo, vehicles and 12-month balance (each column picked out, the rest dimmed).
3. `3.png`, Vehicle Rows: description, a selected line with its vehicle list, and tiles for load,
   condition and age.

To rebuild: take the same two views (a hovered gray balance; a selected line with its vehicles), put them
in `<assets>/src/lines.png` and `vehicles.png` with the Lato fonts in `<assets>/fonts/`, adjust the crop
coordinates in `tools/mod_images.py`, and run it.

The two source screenshots are not in the repo. When only the mod's name changes, run
`python3 tools/retitle_images.py`: it writes the name on the existing cards again (done for 2.0.0).
