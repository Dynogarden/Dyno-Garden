"""Lays show_concept.gd's pictures out as sheets.
python concepts/blob_evolutions/make_sheets.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
KINDS = [("today", "TODAY", (92, 134, 126), ["the grown blob", "freckles and a", "round tail ball"]),
         ("swim", "SWIM", (47, 150, 200), ["like an axolotl:", "frilly gills, a sail of a fin,", "webbed feet", "freckles: a row of dots"]),
         ("fly", "FLY", (150, 98, 210), ["like a moth: feathery", "antennae, a second pair", "of wings, spots on them", "tail ball: a little cloud"]),
         ("run", "RUN", (46, 160, 100), ["like a hare: long ears", "blown back, lean and leggy", "freckles: racing streaks", "tail ball: a comet"]),
         ("power", "POWER", (220, 90, 90), ["like an ankylosaur: blunt", "horns, a broad, heavy body", "freckles: bumps of armor", "tail ball: a club"])]


def pic(kind, view, own, box, w):
    im = Image.open(os.path.join(SRC, "own" if own else "", "%s_%s.png" % (kind, view))).convert("RGB")
    im = im.crop(box) if box else im
    return im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)


def sheet(path, head, about, rows, own, KINDS=KINDS, cw=430):
    top = 170
    heights = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, b, _ in rows]
    im = Image.new("RGB", (cw * len(KINDS) + 60, top + 230 + sum(heights) + 40 * len(rows)), BG)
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


# The second round: prehistoric creatures for Swim, Fly and Run (Power stays as it was).
BLUE, VIOLET, GREEN = (47, 150, 200), (150, 98, 210), (46, 160, 100)
NEW = {"today": KINDS[0], "power": KINDS[4],
       "swim_spino": ("swim_spino", "SWIM A", BLUE, ["like a spinosaur:", "a big striped sail,", "a paddle of a tail", "and webbed feet"]),
       "swim_gills": ("swim_gills", "SWIM B", BLUE, ["a spinosaur and an axolotl:", "a lower sail, frilly gills,", "the same tail and feet"]),
       "fly_ptera": ("fly_ptera", "FLY A", VIOLET, ["like a pteranodon: a long", "crest, long wings with", "colored tips, and a", "kite for a tail ball"]),
       "fly_raptor": ("fly_raptor", "FLY B", VIOLET, ["like a microraptor: four", "wings, two slim plumes,", "and a fan of feathers", "for a tail ball"]),
       "run_para": ("run_para", "RUN A", GREEN, ["like a parasaurolophus:", "one long, round crest", "curving back"]),
       "run_cory": ("run_cory", "RUN B", GREEN, ["like a corythosaur:", "a tall, round crest", "like a helmet's"])}
SIX = [NEW[k] for k in ("today", "swim_spino", "swim_gills", "fly_ptera", "fly_raptor", "run_para", "run_cory")]


def first_round():   # (its pictures were taken from a little closer)
    sheet("1_side_by_side.png", "Blob evolutions", "All in one color and from the same spots, so only the shapes differ.",
          [("front", (0, 20, 760, 720), ""), ("side", (0, 10, 760, 700), ""), ("back", (0, 20, 760, 730), "")], False)
    sheet("2_up_close.png", "Up close", "Each in colors of its own, by the same color rules as every dino.",
          [("face", (130, 40, 630, 720), ""), ("front", (60, 20, 700, 720), ""), ("tail", (0, 0, 760, 720), ""), ("game", (20, 40, 740, 640), "")], True)
    sheet("3_in_action.png", "In action, and with big wings", "What each one is made for, and what each looks like once its wings are fully grown.",
          [("act", (0, 40, 760, 740), ""), ("side_big", (0, 20, 760, 700), "")], True)


sheet("4_prehistoric_takes.png", "Closer to dinosaurs", "Two takes each for Swim, Fly and Run, all in one color so only the shapes differ.",
      [("front", (0, 20, 760, 720), ""), ("side", (0, 80, 760, 680), ""), ("back", (0, 20, 760, 730), "")], False, SIX, 370)
sheet("5_prehistoric_in_color.png", "In their own colors", "From the front, from above like in the garden, in action, and with fully grown wings.",
      [("face", (130, 20, 630, 720), ""), ("game", (20, 30, 740, 640), ""), ("act", (0, 40, 760, 740), ""), ("side_big", (0, 60, 760, 680), "")], True, SIX, 370)
sheet("6_as_a_set.png", "As a set, with Power", "One way the four could look together: Swim B, Fly A, Run A, and Power just as it was.",
      [("front", (0, 20, 760, 720), ""), ("tail", (0, 20, 760, 720), "")], True, [NEW[k] for k in ("today", "swim_gills", "fly_ptera", "run_para", "power")])


def pairs(path, head, about, groups, rows):
    """Fly and Run side by side, a pair to a panel. rows: (which pictures, view, box, how wide)."""
    cw, gap, top = 400, 40, 170
    hs = [int(w * (b[3] - b[1]) / (b[2] - b[0])) for _, _, b, w in rows]
    im = Image.new("RGB", ((cw * 2 + gap) * len(groups) + gap, top + 230 + sum(hs) + 30 * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), about, font=hand(34), fill=SOFT)
    for g, (name, notes, two) in enumerate(groups):
        x = gap + g * (cw * 2 + gap)
        d.text((x + cw, top + 20), name, font=title(40), fill=(230, 150, 60), stroke_width=3, stroke_fill=INK, anchor="mt")
        for i, t in enumerate(notes):
            d.text((x + cw, top + 78 + i * 34), t, font=hand(31), fill=SOFT, anchor="mt")
        if g:
            d.line([(x - gap // 2, top + 20), (x - gap // 2, im.height - 40)], fill=(205, 194, 222), width=4)
        y = top + 230
        for (sub, view, box, w), h in zip(rows, hs):
            for c, kind in enumerate(two):
                p = Image.open(os.path.join(SRC, sub, "%s_%s.png" % (kind, view))).convert("RGB").crop(box).resize((w, h), Image.LANCZOS)
                im.paste(p, (x + c * cw + (cw - w) // 2, y))
            y += h + 30
    im.save(os.path.join(HERE, path))


pairs("7_telling_crests_apart.png", "Telling Fly and Run apart", "Each pair is Fly, then Run: in one color, in their own colors, then small, and as plain shadows.",
      [("Before", ["both crests sweep back", "at nearly the same angle"], ("fly_ptera", "run_para")),
       ("Option 1", ["Fly stays the same. Run's crest curls down", "behind its head, with rings to match its streaks"], ("fly_ptera", "run_low")),
       ("Option 2", ["Run curls down like in option 1, and Fly's", "crest becomes a sail standing on its head"], ("fly_sail", "run_low"))],
      [("", "front", (0, 0, 760, 720), 400), ("own", "side", (0, 40, 760, 680), 400), ("own", "game", (0, 20, 760, 660), 210), ("shadow", "side", (0, 40, 760, 680), 210), ("shadow", "back", (0, 20, 760, 700), 210)])

NEW["run_low"] = ("run_low", "RUN", GREEN, ["like a parasaurolophus:", "a ringed crest curling", "down behind its head,", "long legs, racing streaks"])
NEW["swim"] = ("swim_gills", "SWIM", BLUE, ["a spinosaur and an axolotl:", "a striped sail, frilly gills,", "a paddle of a tail", "and webbed feet"])
NEW["fly"] = ("fly_ptera", "FLY") + NEW["fly_ptera"][2:]
sheet("8_final_four.png", "The final four", "What the grown blob can grow into next, beside how it looks today.",
      [("front", (0, 0, 760, 720), ""), ("side", (0, 60, 760, 680), ""), ("tail", (0, 20, 760, 720), ""), ("act", (0, 40, 760, 740), "")], True,
      [NEW[k] for k in ("today", "swim", "fly", "run_low", "power")])
