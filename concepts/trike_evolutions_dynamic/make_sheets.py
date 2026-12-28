"""Lays show_concept.gd's pictures out as sheets.
python concepts/trike_evolutions_dynamic/make_sheets.py <folder with the pictures>"""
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
         ("swim", "SWIM", (47, 150, 200), ["horns curl like waves", "frill: webbed, with skin", "stretched between soft spines", "webbed feet to match"]),
         ("fly", "FLY", (150, 98, 210), ["tall, slender harp horns", "frill: airy and cloud-edged", "like the edge of a feather", "much bigger wings"]),
         ("run", "RUN", (46, 160, 100), ["sharp horns streaming back", "frill: seven swept-back spikes", "lean body, longer legs", "a long, low tail"]),
         ("power", "POWER", (220, 90, 90), ["heavy bull horns", "frill: chunky rocker scales", "fading to the accent color", "a broad, stocky body"])]


def pic(kind, view, own, box, w):
    im = Image.open(os.path.join(SRC, "own" if own else "", "%s_%s.png" % (kind, view))).convert("RGB")
    im = im.crop(box) if box else im
    return im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)


def sheet(path, head, about, rows, own):
    cw, top = 430, 170
    heights = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, b, _ in rows]
    im = Image.new("RGB", (cw * 5 + 60, top + 230 + sum(heights) + 40 * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), about, font=hand(34), fill=SOFT)
    for c, (kind, name, color, notes) in enumerate(KINDS):
        x = 30 + c * cw
        d.text((x + cw / 2, top + 20), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
        for i, t in enumerate(notes):
            d.text((x + cw / 2, top + 78 + i * 32), t, font=hand(29), fill=SOFT, anchor="mt")
        y = top + 230
        for (view, box, _), h in zip(rows, heights):
            im.paste(pic(kind, view, own, box, cw), (x, y))
            y += h + 40
    im.save(os.path.join(HERE, path))


sheet("1_side_by_side.png", "Triceratops evolutions, livelier", "All in one color and from the same spots, so only the shapes differ.",
      [("front", (0, 30, 760, 750), ""), ("side", (0, 55, 760, 700), ""), ("back", (0, 20, 760, 740), "")], False)
sheet("2_up_close.png", "Up close", "Each in colors of its own: an accent color on the tail, frill tips and feet, and horns and nails about as light as the body.",
      [("face", (125, 0, 635, 450), ""), ("side", (270, 30, 730, 440), ""), ("back", (130, 10, 690, 470), ""), ("feet", (0, 200, 760, 640), ""), ("game", (30, 40, 730, 700), "")], True)
sheet("3_in_action.png", "In action", "What each one is made for.", [("act", (0, 0, 760, 760), "")], True)
