#!/usr/bin/env python3
"""Builds the mod.io cards, 1920x1080: _metadata/0.png (cover) and 1.png (first gallery image) the title
card, 2.png line rows, 3.png vehicle rows.
Dev only, not shipped. Needs Pillow.

Usage: python3 tools/mod_images.py <assets dir> <output dir>
The cover gets the Kesso247 logo (bottom-left, 24 px in) from <assets dir>/logo/kesso247-logo@2x.png,
else from ~/Development/kesso247-brand/logo/.
<assets dir> holds src/lines.png and src/vehicles.png (⌘⇧3 screenshots, 5120x2880, of the Line Manager:
a hovered young line's balance tooltip, and a selected line with its vehicle list) and fonts/Lato-*.ttf
(from the game's base/content/locale.zip, Lato2OFL). Crop coordinates are those of the 2026-11-29 shots;
new screenshots need new coordinates (see docs/screenshots.md).
"""
import sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = sys.argv[1]
OUT = sys.argv[2]
W, H = 1920, 1080
K = 3.2  # preview (1600x900) coordinates -> 5120x2880 screenshot
LINES = Image.open(S + "/src/lines.png").convert("RGB")
VEHICLES = Image.open(S + "/src/vehicles.png").convert("RGB")
UI_BG = (33, 38, 46)
YELLOW = (240, 184, 64)
SUB = (214, 226, 242)

def font(name, size):
    return ImageFont.truetype(S + "/fonts/Lato-" + name + ".ttf", size)

def crop(img, x0, y0, x1, y1):
    return img.crop((int(x0 * K), int(y0 * K), int(x1 * K), int(y1 * K)))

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

# crops (preview coordinates of the 1600x900 previews)
line_list = crop(VEHICLES, 66, 132, 480, 266)            # five lines and the depot
line_list_tip = crop(LINES, 66, 132, 612, 284)           # with Line 5's balance tooltip
line_and_vehicles = crop(VEHICLES, 66, 176, 480, 384)    # selected line row down to its vehicles

def spotlight(img, region, keep):
    """`region` of `img` with every part but the x-ranges in `keep` dimmed (preview coordinates)."""
    x0, y0, x1, y1 = region
    base = crop(img, x0, y0, x1, y1).convert("RGBA")
    alpha = Image.new("L", base.size, 170)  # how strongly the rest is dimmed
    ad = ImageDraw.Draw(alpha)
    for (a, b) in keep:
        ad.rectangle((int((a - x0) * K), 0, int((b - x0) * K), base.height), fill=0)
    veil = Image.new("RGBA", base.size, UI_BG + (0,))
    veil.putalpha(alpha)
    return Image.alpha_composite(base, veil).convert("RGB")

# Lines 3 to 5 (rows that line up), cargo | vehicles | balance
LINE_ROWS = (240, 178, 394, 245)
cargo_tile = spotlight(LINES, LINE_ROWS, [(250, 300)])
count_tile = spotlight(LINES, LINE_ROWS, [(300, 330)])
money_tile = spotlight(LINES, LINE_ROWS, [(330, 394)])
line_tile = spotlight(LINES, LINE_ROWS, [(240, 394)])
# the two vehicle rows, load | condition | age
VEHICLE_ROWS = (292, 338, 416, 380)
load_tile = spotlight(VEHICLES, VEHICLE_ROWS, [(292, 346)])
cond_tile = spotlight(VEHICLES, VEHICLE_ROWS, [(346, 366)])
age_tile = spotlight(VEHICLES, VEHICLE_ROWS, [(366, 416)])
vehicle_tile = spotlight(VEHICLES, VEHICLE_ROWS, [(292, 416)])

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
    d.text((118, 190), "Line Manager", font=big, fill=(255, 255, 255))
    d.text((118, 330), "Stats", font=big, fill=(255, 255, 255))
    d.rectangle((122, 512, 252, 520), fill=YELLOW)
    text_block(d, 120, 570, "Cargo, vehicles and the 12-month balance for every line; load, condition "
               "and age for every vehicle. Right in the Line Manager.", font("Light", 44), SUB, 700)
    paste_card(bg, line_list, 940, 110, w=920)
    tiles_row(bg, d, [(line_tile, "Line Stats"), (money_tile, "12-Month Balance"), (vehicle_tile, "Vehicle Stats")], 520)
    note = "Six switchable columns  ·  all the game's languages  ·  safe to remove"
    nf = font("Regular", 30)
    d.text((940 + (920 - d.textlength(note, font=nf)) / 2, 860), note, font=nf, fill=SUB)
    add_logo(bg)
    return bg

def add_logo(bg):
    """Kesso247 lion chip, bottom-left, 24 px from the edges (kesso247-brand README)."""
    path = S + "/logo/kesso247-logo@2x.png"
    if not os.path.exists(path):
        path = os.path.expanduser("~/Development/kesso247-brand/logo/kesso247-logo@2x.png")
    logo = Image.open(path).convert("RGBA")
    logo = logo.resize((220, 84), Image.LANCZOS)
    bg.paste(logo, (24, H - 24 - 84), logo)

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
feature_card("LINE MANAGER STATS", "Line Rows",
             "What every line carries, how many vehicles it runs and what it earned over the last 12 months. "
             "Red when a line loses money or has no vehicles; grey while it is younger than a year.",
             line_list_tip, [(cargo_tile, "Cargo"), (count_tile, "Vehicles"), (money_tile, "12-Month Balance")]
             ).save(OUT + "/2.png", optimize=True)
feature_card("LINE MANAGER STATS", "Vehicle Rows",
             "How full each vehicle is right now, its condition and its age. The age turns red once the "
             "vehicle's lifespan is reached.",
             line_and_vehicles, [(load_tile, "Load"), (cond_tile, "Condition"), (age_tile, "Age")]
             ).save(OUT + "/3.png", optimize=True)
for n in "0123":
    p = OUT + "/" + n + ".png"
    print(n, Image.open(p).size, os.path.getsize(p))
