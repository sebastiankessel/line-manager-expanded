#!/usr/bin/env python3
"""Builds the mod.io cards, 1920x1080: _metadata/0.png (cover) and 1.png (first gallery image) the title
card, 2.png the layout (resizing and the side panel), 3.png line rows, 4.png vehicle rows.
Dev only, not shipped. Needs Pillow.

Usage: python3 tools/mod_images.py <fonts dir> <output dir>
<fonts dir> holds Lato-Light.ttf, Lato-Regular.ttf and Lato-Bold.ttf (Lato 2, as in the game's
base/content/locale.zip). The screenshots are in assets/screenshots/ (see docs/screenshots.md); all
coordinates here are pixels in those files, so new screenshots need new coordinates.
The cover gets the Kesso247 logo (bottom-left, 24 px in) from ~/Development/kesso247-brand/logo/, or, where
that is missing, the same pixels from the cover that is in _metadata/ now.
"""
import sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONTS = sys.argv[1]
OUT = sys.argv[2]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "assets/screenshots")
W, H = 1920, 1080
LINES, TOOLTIP, PASSENGERS, SIDE = (Image.open(os.path.join(SHOTS, n + ".png")).convert("RGB")
                            for n in ("lines", "tooltip", "passengers", "side_vehicles"))
UI_BG = (33, 38, 46)
YELLOW = (240, 184, 64)
SUB = (214, 226, 242)

def font(name, size):
    return ImageFont.truetype(FONTS + "/Lato-" + name + ".ttf", size)

def crop(img, x0, y0, x1, y1):
    return img.crop((x0, y0, x1, y1))

def background():
    top, bottom = (38, 82, 138), (84, 138, 196)
    bg = Image.new("RGB", (W, H))
    px = bg.load()
    for y in range(H):
        for x in range(0, W):
            t = min(1.0, max(0.0, (x / W) * 0.65 + (1 - y / H) * 0.35))
            px[x, y] = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
    return bg

def paste_card(bg, img, x, y, w=None, h=None, radius=14):
    if w and not h:
        h = int(img.height * w / img.width)
    if h and not w:
        w = int(img.width * h / img.height)
    img = img.resize((w, h), Image.LANCZOS)
    shadow = Image.new("RGBA", (w + 60, h + 60), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((30, 36, w + 30, h + 36), radius, fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    bg.paste(shadow, (x - 30, y - 30), shadow)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius, fill=255)
    bg.paste(img, (x, y), mask)
    return w, h

def tile(img, tw, th):
    """`img` fitted into a tw x th tile of the game's panel colour."""
    t = Image.new("RGB", (tw, th), UI_BG)
    scale = min(tw * 0.92 / img.width, th * 0.84 / img.height)
    im = img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.LANCZOS)
    t.paste(im, ((tw - im.width) // 2, (th - im.height) // 2))
    return t

def wrap(draw, text, fnt, width):
    words, lines, line = text.split(), [], ""
    for word in words:
        test = (line + " " + word).strip()
        if draw.textlength(test, font=fnt) <= width:
            line = test
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines

def text_block(draw, x, y, text, fnt, fill, width, spacing=1.32):
    for line in wrap(draw, text, fnt, width):
        draw.text((x, y), line, font=fnt, fill=fill)
        y += int(fnt.size * spacing)
    return y

def caption(draw, cx, y, text, fnt=None):
    fnt = fnt or font("Regular", 36)
    draw.text((cx - draw.textlength(text, font=fnt) / 2, y), text, font=fnt, fill=(255, 255, 255))

line_list_tip = crop(TOOLTIP, 0, 10, 1064, 514)          # the columns, with a triangle's tooltip
window_shot = crop(SIDE, 28, 14, 2566, 1408)             # the whole window, vehicles at the side
layout_shot = crop(SIDE, 621, 16, 2566, 960)             # from the line columns to the right: bars, buttons, side panel
vehicle_list = crop(SIDE, 1344, 90, 2530, 384)           # the side panel's vehicles with their buttons
# the handles: a bar between two sections, a button that moves a section, the tab that hides the side panel
bar_tile = crop(SIDE, 560, 829, 760, 905)
button_tile = crop(SIDE, 1100, 780, 1332, 912)
tab_tile = crop(SIDE, 2430, 640, 2566, 785)

def spotlight(img, region, keep):
    """`region` of `img` with every part but the x-ranges in `keep` dimmed."""
    x0, y0, x1, y1 = region
    base = crop(img, x0, y0, x1, y1).convert("RGBA")
    alpha = Image.new("L", base.size, 170)  # how strongly the rest is dimmed
    ad = ImageDraw.Draw(alpha)
    for (a, b) in keep:
        ad.rectangle((a - x0, 0, b - x0 - 1, base.height), fill=0)
    veil = Image.new("RGBA", base.size, UI_BG + (0,))
    veil.putalpha(alpha)
    return Image.alpha_composite(base, veil).convert("RGB")

# the last three lines: health, cargo and vehicles | balance, trend and load
LEFT, RIGHT = (1035, 306, 1285, 522), (1300, 306, 1655, 522)
health_tile = spotlight(LINES, LEFT, [(1035, 1105)])
trend_tile = spotlight(LINES, RIGHT, [(1470, 1535)])
# three passenger lines: load, and the passengers waiting
waiting_tile = spotlight(PASSENGERS, (1469, 144, 1794, 360), [(1642, 1794)])
# three of the vehicle rows, load | condition | age
VEHICLE_ROWS = (2296, 265, 2482, 382)
load_tile = spotlight(SIDE, VEHICLE_ROWS, [(2296, 2372)])
cond_tile = spotlight(SIDE, VEHICLE_ROWS, [(2372, 2408)])
age_tile = spotlight(SIDE, VEHICLE_ROWS, [(2408, 2482)])
vehicle_tile = crop(SIDE, *VEHICLE_ROWS)

def tiles_row(bg, d, tiles, y):
    tw, th, gap = 290, 190, 25
    for i, (img, label) in enumerate(tiles):
        x = 940 + i * (tw + gap)
        paste_card(bg, tile(img, tw, th), x, y, w=tw)
        caption(d, x + tw / 2, y + th + 18, label)

def title_card():
    bg = background()
    d = ImageDraw.Draw(bg)
    big = font("Bold", 124)
    d.text((118, 190), "Line", font=big, fill=(255, 255, 255))
    d.text((118, 330), "Insights", font=big, fill=(255, 255, 255))
    d.rectangle((122, 512, 252, 520), fill=YELLOW)
    text_block(d, 120, 570, "Make the Line Manager as big as you like, put vehicles and stops at the side, and see which lines "
               "lose money, run old vehicles or leave passengers waiting.", font("Light", 44), SUB, 700)
    paste_card(bg, window_shot, 940, 110, w=920)
    tiles_row(bg, d, [(health_tile, "Line Health"), (trend_tile, "Balance Trend"), (vehicle_tile, "Vehicle Stats")], 690)
    add_logo(bg)
    return bg

def add_logo(bg):
    """Kesso247 lion chip, bottom-left, 24 px from the edges (kesso247-brand README)."""
    box = (24, H - 24 - 84, 24 + 220, H - 24)
    path = os.path.expanduser("~/Development/kesso247-brand/logo/kesso247-logo@2x.png")
    if os.path.exists(path):
        logo = Image.open(path).convert("RGBA").resize((220, 84), Image.LANCZOS)
        bg.paste(logo, box[:2], logo)
    else:  # the background behind it is the same
        cover = os.path.join(ROOT, "src/kesso247_line_manager_stats/_metadata/0.png")
        bg.paste(Image.open(cover).convert("RGB").crop(box), box[:2])

def feature_card(kicker, title, body, panel, tiles):
    bg = background()
    d = ImageDraw.Draw(bg)
    k = font("Bold", 32)
    x = 120
    for ch in kicker:  # letter-spaced kicker
        d.text((x, 300), ch, font=k, fill=YELLOW)
        x += d.textlength(ch, font=k) + 7
    d.text((118, 352), title, font=font("Bold", 104), fill=(255, 255, 255))
    d.rectangle((122, 492, 252, 500), fill=YELLOW)
    text_block(d, 120, 540, body, font("Light", 42), SUB, 700)
    pw, ph = 920, int(panel.height * 920 / panel.width)
    py = 110 if ph < 330 else 70
    paste_card(bg, panel, 940, py, w=pw)
    tiles_row(bg, d, tiles, max(520, py + ph + 70))
    return bg

title = title_card()
title.save(OUT + "/0.png", optimize=True)  # cover (mod grid)
title.save(OUT + "/1.png", optimize=True)  # first gallery image
feature_card("LINE INSIGHTS", "Your Layout",
             "Resize the window by its corner and drag the bars between its parts. Move the vehicles, the stops or "
             "both to the side, and hide them with one click. Every savegame keeps the same layout.",
             layout_shot, [(bar_tile, "Drag a Bar"), (button_tile, "Move to the Side"), (tab_tile, "Hide or Show")]
             ).save(OUT + "/2.png", optimize=True)
feature_card("LINE INSIGHTS", "Line Rows",
             "A triangle marks a line that needs attention, and its tooltip says why. Beside it: cargo, vehicles, "
             "12-month balance, trend, load and the number of passengers waiting.",
             line_list_tip, [(health_tile, "Line Health"), (trend_tile, "Balance Trend"), (waiting_tile, "Passengers Waiting")]
             ).save(OUT + "/3.png", optimize=True)
feature_card("LINE INSIGHTS", "Vehicle Rows",
             "How full each vehicle is right now, its condition and its age. The age turns red once the "
             "vehicle's lifespan is reached.",
             vehicle_list, [(load_tile, "Load"), (cond_tile, "Condition"), (age_tile, "Age")]
             ).save(OUT + "/4.png", optimize=True)
for n in "01234":
    p = OUT + "/" + n + ".png"
    print(n, Image.open(p).size, os.path.getsize(p))
