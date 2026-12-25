#!/usr/bin/env python3
"""Puts the mod's name on the cards in _metadata/ again without the source screenshots, which are not in the repo:
the left column of 0.png and 1.png and the line above the title of 2.png and 3.png. Everything else keeps its pixels.
Same texts and places as in mod_images.py. Dev only, not shipped. Needs Pillow and ~/Development/kesso247-brand."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path("~/Development/kesso247-brand/title").expanduser()))
import make_title as mt  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "src/kesso247_line_manager_stats/_metadata"
BG = mt.background()


def clear(im, box):
    im.paste(BG.crop(box), box[:2])


for n in "01":
    im = Image.open(OUT / f"{n}.png").convert("RGB")
    clear(im, (100, 180, 900, 505))
    d = ImageDraw.Draw(im)
    for y, text in ((190, "Line"), (330, "Insights")):
        d.text((118, y), text, font=mt.font("Bold", 124), fill=mt.WHITE)
    im.save(OUT / f"{n}.png", optimize=True)
for n in "23":
    im = Image.open(OUT / f"{n}.png").convert("RGB")
    clear(im, (100, 290, 900, 345))
    d, x, f = ImageDraw.Draw(im), 120, mt.font("Bold", 32)
    for ch in "LINE INSIGHTS":
        d.text((x, 300), ch, font=f, fill=mt.YELLOW)
        x += d.textlength(ch, font=f) + 7
    im.save(OUT / f"{n}.png", optimize=True)
