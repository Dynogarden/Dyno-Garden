"""Lays show_concept.gd's pictures out as sheets.
python concepts/run_evolutions/make_sheets.py <folder with the pictures>
(In it: own/ in their own colors, shadow/ as plain shadows, blob/ and swim/ those dinos' shadows.)"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
KINDS = [("today", "TODAY", (92, 134, 126), ["the run dino:", "a row of spikes, little", "arms, big strong legs"]),
         ("swim", "SWIM", (47, 150, 200), ["like a baryonyx: a long", "snout, wavy fins, webbed", "feet, hooks for fishing"]),
         ("fly", "FLY", (150, 98, 210), ["like a microraptor:", "feathers on its arms, legs", "and tail, a tufted head"]),
         ("run", "RUN", (46, 160, 100), ["like a dilophosaurus:", "a pair of scalloped crests,", "long legs, racing stripes"]),
         ("power_soft", "POWER", (220, 90, 90), ["like a pachycephalosaurus:", "a bonking helmet, knobs", "and bumps down its back"])]


def sheet(path, head, about, rows, own, cw=430):
    top = 170
    heights = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, b in rows]
    im = Image.new("RGB", (cw * len(KINDS) + 60, top + 195 + sum(heights) + 30 * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), about, font=hand(34), fill=SOFT)
    for c, (kind, name, color, notes) in enumerate(KINDS):
        x = 30 + c * cw
        d.text((x + cw / 2, top + 20), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
        for i, t in enumerate(notes):
            d.text((x + cw / 2, top + 78 + i * 32), t, font=hand(29), fill=SOFT, anchor="mt")
        y = top + 195
        for (view, box), h in zip(rows, heights):
            p = Image.open(os.path.join(SRC, "own" if own else "", "%s_%s.png" % (kind, view))).convert("RGB").crop(box)
            im.paste(p.resize((cw, h), Image.LANCZOS), (x, y))
            y += h + 30
    im.save(os.path.join(HERE, path))


def shadows():
    cw, y = 400, 250
    rows = [("The blob's, already in the game", "blob", ("swim_gills", "fly_ptera", "run_low", "power"), (0, 40, 760, 700)),
            ("The swim dino's, already in the game", "swim", ("swim", "fly", "run", "power"), (0, 40, 760, 600)),
            ("The run dino's, in this draft", "shadow", ("swim", "fly", "run", "power_soft"), (0, 90, 760, 620))]
    im = Image.new("RGB", (cw * 4 + 60, 1500), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), "Telling them apart", font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), "As plain shadows, next to the other dinos' evolutions.", font=hand(34), fill=SOFT)
    for c, (_, name, color, _n) in enumerate(KINDS[1:]):
        d.text((30 + c * cw + cw / 2, 180), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
    for words, sub, four, box in rows:
        d.text((40, y), words, font=hand(32), fill=SOFT)
        for c, kind in enumerate(four):
            p = Image.open(os.path.join(SRC, sub, "%s_side.png" % kind)).convert("RGB").crop(box)
            h = int(p.height * cw / p.width)
            im.paste(p.resize((cw, h), Image.LANCZOS), (30 + c * cw, y + 45))
        y += h + 75
    im.crop((0, 0, im.width, y)).save(os.path.join(HERE, "3_telling_them_apart.png"))


sheet("1_in_color.png", "Run dino evolutions", "Beside how it looks today: from the front, the side, behind, and in action.",
      [("front", (0, 60, 760, 660)), ("side", (0, 90, 760, 600)), ("back", (0, 50, 760, 640)), ("act", (0, 50, 760, 750))], True)
sheet("2_shapes_only.png", "Shapes only", "All in one color, so only the shapes differ.",
      [("front", (0, 60, 760, 660)), ("back", (0, 50, 760, 640)), ("side", (0, 90, 760, 600))], False)
shadows()
sheet("4_garden_view_and_big_wings.png", "In the garden", "From above like the usual garden view, and with fully grown wings.",
      [("game", (40, 50, 720, 690)), ("side_big", (0, 60, 760, 600))], True)
