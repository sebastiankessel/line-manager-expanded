"""Draws the icons of the line rows: health (a triangle with an exclamation mark), the trend arrows and the waiting
passengers (a person with a clock).
White masks (L mode, coloured by rows.css.lua), @2x TGA. Dev only (needs Pillow); the TGAs ship, this
script does not.
Usage: python3 tools/art/make_row_icons.py <out dir>"""
import pathlib
import sys
from PIL import Image, ImageDraw

u = 16  # draw at 16x, then shrink for smooth edges
out = pathlib.Path(sys.argv[1])


def draw(name, width, shape):
    im = Image.new("L", (width * u, 32 * u), 0)
    shape(ImageDraw.Draw(im))
    im.resize((width, 32), Image.LANCZOS).save(out / f"{name}@2x.tga")


def polygon(d, points):
    points = [(x * u, y * u) for x, y in points]
    d.polygon(points, fill=255)
    d.line(points + points[:2], fill=255, width=3 * u, joint="curve")  # rounds the corners


def health(d):
    polygon(d, [(16, 4.5), (29, 27), (3, 27)])
    d.rounded_rectangle([14.4 * u, 11 * u, 17.6 * u, 20 * u], radius=1.4 * u, fill=0)
    d.ellipse([14.2 * u, 22 * u, 17.8 * u, 25.6 * u], fill=0)


def waiting(d):
    d.ellipse([7 * u, 2 * u, 17 * u, 12 * u], fill=255)
    d.rounded_rectangle([3 * u, 14 * u, 21 * u, 38 * u], radius=7 * u, fill=255)
    d.rectangle([0, 29 * u, 32 * u, 32 * u], fill=0)
    d.ellipse([13 * u, 12 * u, 33 * u, 32 * u], fill=0)  # a gap around the clock
    d.ellipse([15 * u, 14 * u, 31 * u, 30 * u], fill=255)
    d.line([(23 * u, 17.5 * u), (23 * u, 22.5 * u), (27 * u, 22.5 * u)], fill=0, width=int(2.4 * u), joint="curve")


draw("health", 32, health)
draw("trend_up", 24, lambda d: polygon(d, [(12, 10), (19, 21), (5, 21)]))
draw("trend_down", 24, lambda d: polygon(d, [(12, 22), (19, 11), (5, 11)]))
draw("trend_steady", 24, lambda d: d.rounded_rectangle([4 * u, 14.5 * u, 20 * u, 17.5 * u], radius=u, fill=255))
draw("waiting", 32, waiting)
