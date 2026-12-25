"""Draws the toolbar icon: three Line Manager rows, each a line's color dot, its name and two figures.
White mask (L mode), 48x48 @2x TGA. Dev only (needs Pillow); the rendered TGA ships, this script does not.
Usage: python3 tools/art/make_icon.py <out.tga>"""
import sys
from PIL import Image, ImageDraw

u = 16  # draw at 16x, then shrink for smooth edges
im = Image.new("L", (48 * u, 48 * u), 0)
d = ImageDraw.Draw(im)


def box(x0, y0, x1, y1, radius, fill):
    d.rounded_rectangle([x0 * u, y0 * u, x1 * u, y1 * u], radius=radius * u, fill=fill)


for y in (7, 19.5, 32):
    box(4, y, 44, y + 9.5, 2.5, 255)
    d.ellipse([7.7 * u, (y + 2.45) * u, 12.3 * u, (y + 7.05) * u], fill=0)
    for x0, x1 in ((16, 27), (31, 34), (37, 40)):
        box(x0, y + 3.2, x1, y + 6.3, 0.5, 0)
im.resize((48, 48), Image.LANCZOS).save(sys.argv[1])
