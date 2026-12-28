"""Lays show_concept.gd's pictures out as sheets.
python concepts/trike_evolutions_subtle/make_sheets.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
KINDS = [("today", "TODAY", (92, 134, 126), ["no changes"]),
         ("swim", "SWIM", (47, 150, 200), ["slightly webbed feet", "one smooth, round frill"]),
         ("fly", "FLY", (150, 98, 210), ["wings 20% bigger", "thin, cloud-edged frill", "with a feathery pale rim"]),
         ("run", "RUN", (46, 160, 100), ["seven soft points on the frill", "leaner body, slimmer legs"]),
         ("power", "POWER", (220, 90, 90), ["wider body, sturdier legs", "horns about 30% bigger"])]


def pic(kind, view, own, box, w):
    im = Image.open(os.path.join(SRC, "own" if own else "", "%s_%s.png" % (kind, view))).convert("RGB")
    im = im.crop(box) if box else im
    return im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)


def sheet(path, head, about, rows, own):
    cw, top = 430, 170
    heights = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, b, _ in rows]
    im = Image.new("RGB", (cw * 5 + 60, top + 200 + sum(heights) + 40 * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), about, font=hand(34), fill=SOFT)
    for c, (kind, name, color, notes) in enumerate(KINDS):
        x = 30 + c * cw
        d.text((x + cw / 2, top + 20), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
        for i, t in enumerate(notes):
            d.text((x + cw / 2, top + 78 + i * 32), t, font=hand(29), fill=SOFT, anchor="mt")
        y = top + 200
        for (view, box, _), h in zip(rows, heights):
            im.paste(pic(kind, view, own, box, cw), (x, y))
            y += h + 40
    im.save(os.path.join(HERE, path))


sheet("1_side_by_side.png", "Triceratops, one step further", "All in one color and from the same spots, so only the shapes differ.",
      [("front", (0, 20, 760, 740), ""), ("side", (0, 60, 760, 720), ""), ("back", (0, 40, 760, 740), "")], False)
sheet("2_close_ups.png", "Up close", "The frill from the front and from behind, the feet, and how they look from the garden's camera.",
      [("face", (130, 0, 630, 420), ""), ("back", (130, 30, 660, 450), ""), ("feet", (0, 200, 760, 640), ""), ("game", (60, 60, 700, 700), "")], True)
