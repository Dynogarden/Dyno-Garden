"""Draws the drafts of smaller, softer accent colors (show_concept.gd) and lays them out as sheets.
python concepts/accent_bands/make_sheets.py <folder for the pictures>"""
import os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.join(HERE, "..", "..", "godot")
FONTS = os.path.join(GODOT, "fonts")
SRC = os.path.abspath(sys.argv[1])
BG, INK, SOFT, TITLE = (239, 233, 247), (27, 22, 36), (84, 74, 100), (150, 98, 210)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
FIVE = ["species=triceratops|color=#b49bd8|accent=330", "species=run_dino|lean=run:1|accent=150", "species=blob|lean=swim:1|accent=240", "species=swim_dino|color=#dea3b9|accent=270", "species=flyno|color=#e8d27a|accent=330"]
PAINTS = [("today", "TODAY", ["the fade covers", "most of the leg"]), ("A", "A: RICH", ["a soft band of the", "body's own color,", "more vivid"]),
          ("B", "B: PALE", ["a thin band in the", "wings' color"]), ("C", "C: ACCENT", ["a thin band in the", "accent color"])]
GROWN = ["species=%s|lean=%s:1|accent=%d" % q for q in (("run_dino", "swim", 240), ("run_dino", "fly", 90), ("run_dino", "power", 150), ("triceratops", "run", 120), ("triceratops", "power", 150), ("blob", "power", 30), ("blob", "fly", 270), ("swim_dino", "run", 330), ("swim_dino", "power", 210))]
COLORS = ["species=triceratops|color=#%s|accent=%d" % q for q in (("eeebe4", 90), ("4a4c52", 180), ("dea3b9", 150), ("9c7458", 120), ("7797c9", 330), ("5b8763", 270), ("d97b6c", 30), ("80a8a0", 150), ("e8d27a", 210))]


def shoot(name, specs):
    out = os.path.join(SRC, name)
    os.makedirs(out, exist_ok=True)
    return subprocess.Popen(["godot", "--path", GODOT, "--script", os.path.join(HERE, "show_concept.gd"), "--", "--check", out, "front,side", ";".join("p%d|fly=30|%s" % q for q in enumerate(specs))], stdout=subprocess.DEVNULL)


def put(im, name, n, view, x, y, w, box=(0, 0, 720, 700)):
    p = Image.open(os.path.join(SRC, name, "p%d_%s.png" % (n, view))).convert("RGB").crop(box)
    h = p.height * w // p.width
    im.paste(p.resize((w, h), Image.LANCZOS), (x, y))
    return h


def top(im, head, about):
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=TITLE, stroke_width=4, stroke_fill=INK)
    d.text((40, 110), about, font=hand(34), fill=SOFT)
    return d


for job in [shoot(k, [s + "|paint=" + k for s in FIVE]) for k, _, _ in PAINTS] + [shoot("grown", [s + "|paint=A" for s in GROWN]), shoot("colors", [s + "|paint=A" for s in COLORS])]:
    job.wait()
im = Image.new("RGB", (2140, 1790), BG)
d = top(im, "Softer accent colors, with a thin band", "Less of the leg, tail and frill is colored in, the fade is softer, and a band marks where it starts.")
for r, (k, name, notes) in enumerate(PAINTS):
    y = 180 + r * 395
    d.text((40, y + 120), name, font=title(38), fill=TITLE, stroke_width=3, stroke_fill=INK)
    for i, t in enumerate(notes):
        d.text((40, y + 176 + i * 32), t, font=hand(30), fill=SOFT)
    for c in range(5):
        put(im, k, c, "front", 300 + c * 365, y, 360)
im.save(os.path.join(HERE, "1_three_versions.png"))
im = Image.new("RGB", (2140, 2600), BG)
d = top(im, "A, on more dinos", "Second evolutions from the front and side, then all sorts of body colors.")
y = 170
for name, views in (("grown", ("front", "side")), ("colors", ("front",))):
    for a in ((0, 5), (5, 9)):
        for view in views:
            for c, n in enumerate(range(*a)):
                put(im, name, n, view, 30 + c * 416 + (208 if a[1] == 9 else 0), y, 412, (0, 0, 720, 660))
            y += 385
im.crop((0, 0, im.width, y + 10)).save(os.path.join(HERE, "2_rich_on_more_dinos.png"))
