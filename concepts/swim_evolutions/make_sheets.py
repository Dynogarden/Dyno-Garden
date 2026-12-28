"""Lays show_concept.gd's pictures out as sheets.
python concepts/swim_evolutions/make_sheets.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
KINDS = [("today", "TODAY", (92, 134, 126), ["the swim dino:", "fin ears, flippers and", "a round tail ball"]),
         ("swim", "SWIM", (47, 150, 200), ["like an elasmosaurus: a", "swan's neck with dots, big", "paddles, a diamond fin"]),
         ("fly", "FLY", (150, 98, 210), ["plesiosaurs \"flew\" under", "water: four broad fins like", "wings, ears swept back"]),
         ("run", "RUN", (46, 160, 100), ["like an ichthyosaur: sleek,", "a back fin, half a crescent", "ending in the tail ball"]),
         ("power", "POWER", (220, 90, 90), ["like a henodus: a tall", "shell with round bumps,", "chunky flippers"])]


def pic(kind, view, own, box, w):
    im = Image.open(os.path.join(SRC, "own" if own else "", "%s_%s.png" % (kind, view))).convert("RGB")
    im = im.crop(box) if box else im
    return im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)


def sheet(path, head, about, rows, own, KINDS=KINDS, cw=430):
    top = 170
    heights = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, b, _ in rows]
    im = Image.new("RGB", (cw * len(KINDS) + 60, top + 195 + sum(heights) + 40 * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), about, font=hand(34), fill=SOFT)
    for c, (kind, name, color, notes) in enumerate(KINDS):
        x = 30 + c * cw
        d.text((x + cw / 2, top + 20), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
        for i, t in enumerate(notes):
            d.text((x + cw / 2, top + 78 + i * 32), t, font=hand(29), fill=SOFT, anchor="mt")
        y = top + 195
        for (view, box, _), h in zip(rows, heights):
            im.paste(pic(kind, view, own, box, cw), (x, y))
            y += h + 40
    im.save(os.path.join(HERE, path))


sheet("1_side_by_side.png", "Swim dino evolutions", "All in one color and from the same spots, so only the shapes differ.",
      [("front", (0, 0, 760, 670), ""), ("side", (0, 40, 760, 600), ""), ("back", (0, 0, 760, 660), "")], False)
sheet("2_in_color.png", "In their own colors", "Up close, from above like in the garden, in action, and with fully grown wings.",
      [("front", (40, 10, 720, 670), ""), ("game", (40, 50, 720, 690), ""), ("act", (0, 20, 760, 720), ""), ("side_big", (0, 40, 760, 600), "")], True)


def shadows():
    """The same shapes as plain shadows, with the blob's evolutions above them (their pictures: in <folder>/blob)."""
    cw, rows = 400, [("The blob's evolutions, already in the game", "blob", ("swim_gills", "fly_ptera", "run_low", "power"), (0, 40, 760, 700)), ("The swim dino's, in this draft", "shadow", ("swim", "fly", "run", "power"), (0, 40, 760, 600))]
    im = Image.new("RGB", (cw * 4 + 60, 1080), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), "Telling them apart", font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), "As plain shadows, next to the blob's.", font=hand(34), fill=SOFT)
    for c, (_, name, color, _n) in enumerate(KINDS[1:]):
        d.text((30 + c * cw + cw / 2, 180), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
    y = 250
    for words, sub, four, box in rows:
        d.text((40, y), words, font=hand(32), fill=SOFT)
        for c, kind in enumerate(four):
            p = Image.open(os.path.join(SRC, sub, "%s_side.png" % kind)).convert("RGB").crop(box)
            h = int(p.height * cw / p.width)
            im.paste(p.resize((cw, h), Image.LANCZOS), (30 + c * cw, y + 45))
        y += h + 75
    im.crop((0, 0, im.width, y)).save(os.path.join(HERE, "3_telling_them_apart.png"))


shadows()


def before_after():
    """The second round: a taller shell, broader and shorter fins, a tail ball that stands clear.
    (The first ones: models/<kind>_first.glb.)"""
    cw, top = 400, 290
    three = [("fly", "FLY", KINDS[2][2], "broader, slightly shorter fins"), ("run", "RUN", KINDS[3][2], "a bigger tail ball, clear of the crescent"), ("power", "POWER", KINDS[4][2], "a taller, rounder shell")]
    rows = [("own", "side", (0, 40, 760, 600)), ("own", "back", (0, 0, 760, 660)), ("own", "front", (0, 0, 760, 670)), ("shadow", "side", (0, 40, 760, 600))]
    hs = [int(cw * (b[3] - b[1]) / 760) for _, _, b in rows]
    im = Image.new("RGB", ((cw * 2 + 40) * 3 + 40, top + 40 + sum(hs) + 25 * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), "What changed", font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), "Each pair is the first version, then the new one. Swim stays the same.", font=hand(34), fill=SOFT)
    for g, (kind, name, color, words) in enumerate(three):
        x = 40 + g * (cw * 2 + 40)
        d.text((x + cw, 172), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
        d.text((x + cw, 226), words, font=hand(31), fill=SOFT, anchor="mt")
        for c, t in enumerate(("before", "after")):
            d.text((x + c * cw + cw / 2, top), t, font=hand(30), fill=INK, anchor="mt")
        if g:
            d.line([(x - 20, 190), (x - 20, im.height - 40)], fill=(205, 194, 222), width=4)
        y = top + 40
        for (sub, view, box), h in zip(rows, hs):
            for c, k in enumerate((kind + "_first", "run_two" if kind == "run" else kind)):
                im.paste(Image.open(os.path.join(SRC, sub, "%s_%s.png" % (k, view))).convert("RGB").crop(box).resize((cw, h), Image.LANCZOS), (x + c * cw, y))
            y += h + 25
    im.save(os.path.join(HERE, "4_what_changed.png"))


before_after()


def tails():
    """Four tails for Run (the third round)."""
    G = KINDS[3][2]
    four = [("run_two", "BEFORE", G, ["the ball sits between", "the crescent's points"]), ("run", "A (PICKED)", G, ["the tail curves up as half a", "crescent, with the ball at its", "point; one fin sweeps down"]),
            ("run_side", "B", G, ["the usual curved tail,", "with a fin out to each", "side like a dolphin's"]), ("run_row", "C", G, ["the usual curved tail,", "with a row of little fins", "getting smaller"])]
    sheet("5_run_tails.png", "Tails for Run", "Three new ways to keep the tail ball clear, from the side, behind, above and in action.",
          [("side", (0, 40, 760, 600), ""), ("back", (0, 0, 760, 660), ""), ("game", (0, 30, 760, 700), ""), ("act", (0, 60, 760, 760), "")], True, four, 470)
    path = os.path.join(HERE, "5_run_tails.png")
    top = Image.open(path)
    h = int(470 * 560 / 760)
    im = Image.new("RGB", (top.width, top.height + h + 10), BG)   # (and as plain shadows underneath)
    im.paste(top, (0, 0))
    for c, k in enumerate(four):
        im.paste(Image.open(os.path.join(SRC, "shadow", k[0] + "_side.png")).convert("RGB").crop((0, 40, 760, 600)).resize((470, h), Image.LANCZOS), (30 + c * 470, top.height - 20))
    im.save(path)


tails()
sheet("6_final_four.png", "The final four", "What the swim dino can grow into next, beside how it looks today.",
      [("front", (0, 0, 760, 670), ""), ("side", (0, 40, 760, 600), ""), ("back", (0, 0, 760, 660), ""), ("act", (0, 20, 760, 740), "")], True)
P_ = KINDS[2][2]
sheet("7_fly_fins.png", "Fins for Fly", "From the side, behind, above and in action.",
      [("side", (0, 40, 760, 600), ""), ("back", (0, 0, 760, 660), ""), ("game", (0, 30, 760, 700), ""), ("act", (0, 20, 760, 740), "")], True,
      [("fly_first", "FIRST", P_, ["long and thin"]), ("fly_two", "BEFORE", P_, ["broad"]), ("fly", "NOW", P_, ["slightly narrower"])], 470)
