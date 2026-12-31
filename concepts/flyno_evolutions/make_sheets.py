"""Lays show_concept.gd's pictures out as sheets.
python concepts/flyno_evolutions/make_sheets.py <folder with the pictures>
(In it: own/ in their own colors, shadow/ as plain shadows, blob/, swim/ and run/ those dinos' shadows.)"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
KINDS = [("today", "TODAY", (92, 134, 126), ["the flyno:", "a leafy crest, angel", "wings, a puffball tail"]),
         ("swim", "SWIM", (47, 150, 200), ["like a hesperornis: a duck", "bill, slicked-back crest,", "webbed feet, paddle tail"]),
         ("fly", "FLY", (150, 98, 210), ["like a confuciusornis:", "big color-tipped wings, a", "fan crest, tail ribbons"]),
         ("run", "RUN", (46, 160, 100), ["like a sinosauropteryx:", "a swept mohawk, ringed", "tail, feathers at its heels"]),
         ("power", "POWER", (220, 90, 90), ["like a yutyrannus: a great", "shaggy mane, feather", "boots, a bigger puffball"])]


def sheet(path, head, about, rows, cw=430):
    top = 170
    heights = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, b in rows]
    im = Image.new("RGB", (cw * len(KINDS) + 60, top + 195 + sum(heights) + 24 * len(rows)), BG)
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
            p = Image.open(os.path.join(SRC, "own", "%s_%s.png" % (kind, view))).convert("RGB").crop(box)
            im.paste(p.resize((cw, h), Image.LANCZOS), (x, y))
            y += h + 24
    im.save(os.path.join(HERE, path))


def shadows():
    cw, y = 400, 250
    rows = [("The blob's, already in the game", "blob", ("swim_gills", "fly_ptera", "run_low", "power")),
            ("The swim dino's, already in the game", "swim", ("swim", "fly", "run", "power")),
            ("The run dino's, already in the game", "run", ("swim", "fly", "run", "power_soft")),
            ("The flyno's, in this draft", "shadow", ("swim", "fly", "run", "power"))]
    im = Image.new("RGB", (cw * 4 + 60, 2400), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), "Telling them apart", font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), "As plain shadows, next to the other dinos' evolutions.", font=hand(34), fill=SOFT)
    for c, (_, name, color, _n) in enumerate(KINDS[1:]):
        d.text((30 + c * cw + cw / 2, 180), name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
    for words, sub, four in rows:
        d.text((40, y), words, font=hand(32), fill=SOFT)
        for c, kind in enumerate(four):
            p = Image.open(os.path.join(SRC, sub, "%s_side.png" % kind)).convert("RGB").crop((0, 60, 760, 640))
            h = int(p.height * cw / p.width)
            im.paste(p.resize((cw, h), Image.LANCZOS), (30 + c * cw, y + 45))
        y += h + 60
    im.crop((0, 0, im.width, y)).save(os.path.join(HERE, "2_telling_them_apart.png"))


sheet("1_in_color.png", "Flyno evolutions", "Beside how it looks today: from the front, the side, behind, from above like in the garden, and in action.",
      [("front", (70, 130, 700, 620)), ("side", (0, 170, 760, 640)), ("back", (30, 130, 730, 620)), ("game", (70, 130, 700, 650)), ("act", (40, 60, 720, 740))])
shadows()


STYLES = [("", "TODAY", ["long, pointed", "feathers"]), ("_petals", "A: PETALS", ["plump, round-ended", "feathers in two rows"]),
          ("_round", "B: LIKE RIFF'S", ["his scalloped shape and", "inner row, Flyno-sized"]), ("_cloud", "C: CLOUD", ["three big, pillowy", "swoops, the simplest"])]


def wings(path, head, about, kinds, views, cw):
    """The softer wings: a column each; views as (view, crop), once for every kind."""
    rows = [(k, v, b) for k in kinds for v, b in views]
    hs = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, _, b in rows]
    im = Image.new("RGB", (cw * 4 + 60, 340 + sum(hs) + 16 * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), about, font=hand(34), fill=SOFT)
    for c, (tail, name, notes) in enumerate(STYLES):
        x, y = 30 + c * cw, 325
        d.text((x + cw / 2, 185), name, font=title(36), fill=(92, 134, 126) if not tail else (150, 98, 210), stroke_width=3, stroke_fill=INK, anchor="mt")
        for i, t in enumerate(notes):
            d.text((x + cw / 2, 238 + i * 32), t, font=hand(29), fill=SOFT, anchor="mt")
        for (k, v, b), h in zip(rows, hs):
            p = Image.open(os.path.join(SRC, "wings" if tail else "own", "%s%s_%s.png" % (k, tail, v))).convert("RGB").crop(b)
            im.paste(p.resize((cw, h), Image.LANCZOS), (x, y))
            y += h + 16
    im.save(os.path.join(HERE, path))


if os.path.isdir(os.path.join(SRC, "wings")):
    wings("3_softer_wings.png", "Softer Flyno wings", "Today's Flyno with each kind: from the front, the side and behind.", ["today"],
          [("front", (70, 130, 700, 610)), ("side", (0, 170, 760, 640)), ("back", (30, 130, 730, 620))], 480)
    wings("4_on_the_evolutions.png", "On its evolutions", "Each kind on Swim, Fly, Run and Power, shaped to suit it.", ["swim", "fly", "run", "power"], [("side", (0, 170, 760, 640))], 480)


def riff(path, head, about, cols, views, cw, sub="riff"):
    """A flyno built on Riff. cols: (picture, name, color, notes); the first may be him (a picture of his own)."""
    hs = [int(cw * (b[3] - b[1]) / (b[2] - b[0])) for _, b in views]
    im = Image.new("RGB", (cw * len(cols) + 60, 325 + sum(hs) + 16 * len(hs)), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 30), head, font=title(56), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((40, 108), about, font=hand(34), fill=SOFT)
    for c, (pic, name, color, notes) in enumerate(cols):
        x, y = 30 + c * cw, 325
        d.text((x + cw / 2, 185), name, font=title(36), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
        for i, t in enumerate(notes):
            d.text((x + cw / 2, 238 + i * 32), t, font=hand(29), fill=SOFT, anchor="mt")
        if pic.endswith(".png"):
            p = Image.open(os.path.join(HERE, "..", "rival", pic)).convert("RGB").crop((60, 130, 690, 680))
            im.paste(p.resize((cw, int(cw * p.height / p.width)), Image.LANCZOS), (x, y + hs[0] // 2))
            continue
        for (v, b), h in zip(views, hs):
            p = Image.open(os.path.join(SRC, sub, "%s_%s.png" % (pic, v))).convert("RGB").crop(b)
            im.paste(p.resize((cw, h), Image.LANCZOS), (x, y))
            y += h + 16
    im.save(os.path.join(HERE, path))


if os.path.isdir(os.path.join(SRC, "riff")):
    PURPLE = (150, 98, 210)
    three = [("front", (70, 130, 700, 610)), ("side", (0, 170, 760, 640)), ("back", (30, 120, 730, 620))]
    riff("5_built_on_riff.png", "A Flyno built on Riff", "His fluffy chest, arched tail and wing shape at an everyday size, with three softer crests. The puffball stays.",
         [("3_two_moods.png", "RIFF", (119, 121, 204), ["for comparison"]), ("today_round", "TODAY", (92, 134, 126), ["today's Flyno,", "with the new wings"]),
          ("today_swoop", "1: SWOOPS", PURPLE, ["his mane, every point", "rounded off"]), ("today_fluff", "2: CLOUD", PURPLE, ["a cap of", "little puffs"]), ("today_curl", "3: COMBED BACK", PURPLE, ["a few long feathers,", "lying low"])], three, 420)
    riff("6_riff_evolutions.png", "Its evolutions on that base", "The same four animals, with the fluffy chest, the new wings and round tips on every feather.",
         [(k + "_soft", n, c, t) for (k, n, c, _), t in zip(KINDS[1:], (["duck bill,", "paddle tail"], ["fan crest,", "tail ribbons"], ["swept mohawk,", "feathered heels"], ["great shaggy mane", "(in place of the chest)"]))], three, 480)


if os.path.isdir(os.path.join(SRC, "dragon")):
    wide = [("front", (70, 90, 700, 610)), ("side", (0, 140, 760, 640)), ("back", (30, 110, 730, 620))]
    riff("7_little_dragons.png", "Leaning toward dragons", "A quick draft on the same swoop-crested Flyno: round-ended horns, webbed wings, and always the fluffy chest and puffball.",
         [("swim_dragon_soft", "SEA", KINDS[1][2], ["Swim: wavy fin, webbed", "ears, long whiskers"]), ("fly_dragon_soft", "SKY", KINDS[2][2], ["Fly: great webbed wings,", "horns swept back"]),
          ("run_dragon_soft", "WIND", KINDS[3][2], ["Run: little antlers, a mane", "flowing to its tail"]), ("power_dragon_soft", "MOUNTAIN", KINDS[4][2], ["Power: stout horns,", "big round back plates"])], wide, 480, "dragon")


def side_by_side(path):
    """Each stat's feathered one and its dragon, in the same colors, from the same places."""
    cw, gap, top = 400, 60, 250
    views = [("front", (70, 80, 700, 640)), ("back", (30, 80, 730, 702)), ("act", (0, 84, 760, 760))]
    rows = [("swim", "duck bill, webbed feet, paddle tail", "SEA", "wavy fin, webbed ears, whiskers"), ("fly", "fan crest, color-tipped wings, tail ribbons", "SKY", "webbed wings, horns swept back"),
            ("run", "swept mohawk, ringed tail, feathered heels", "WIND", "little antlers, a mane down to its tail"), ("power", "a great shaggy mane, feather boots", "MOUNTAIN", "stout horns, nose horn, big round plates")]
    h = 356
    half = cw * 3
    im = Image.new("RGB", (half * 2 + gap * 3, top + (h + 120) * 4 + 10), BG)
    d = ImageDraw.Draw(im)
    d.text((gap, 30), "Feathers or dragons?", font=title(64), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((gap, 116), "The same Flyno, colors and angles: from the front, from behind, and in action.", font=hand(40), fill=SOFT)
    for c, name in enumerate(("FEATHERED", "LITTLE DRAGONS")):
        d.text((gap + c * (half + gap) + half / 2, 178), name, font=title(50), fill=INK, anchor="mt")
    for r, (kind, feathers, name, dragon) in enumerate(rows):
        y, color = top + r * (h + 120), next(k[2] for k in KINDS if k[0] == kind)
        for c, (sub, tail, head, note) in enumerate((("riff", "_soft", kind.upper(), feathers), ("dragon", "_dragon_soft", kind.upper() + ": " + name, dragon))):
            x = gap + c * (half + gap)
            d.text((x + half / 2, y + 8), head, font=title(42), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
            d.text((x + half / 2, y + 60), note, font=hand(36), fill=SOFT, anchor="mt")
            for i, (v, b) in enumerate(views):
                p = Image.open(os.path.join(SRC, sub, "%s%s_%s.png" % (kind, tail, v))).convert("RGB").crop(b)
                im.paste(p.resize((cw, h), Image.LANCZOS), (x + i * cw, y + 108))
    x = gap + half + gap // 2
    d.line((x, 190, x, im.height - 30), fill=(205, 195, 220), width=4)
    im.save(os.path.join(HERE, path))


if os.path.isdir(os.path.join(SRC, "dragon")):
    side_by_side("9_side_by_side.png")


def manes(path):
    """The chest mane ideas: a row each for Swim, Fly and Run, the picks as they are first."""
    cw, gap, h, top = 400, 40, 340, 180
    rows = [("swim", [("swim_pick", "AS IT IS", "the fluffy chest"), ("swim_cape", "A: FINS", "two soft tiers of fins, like its ears"), ("swim_wave", "B: WAVES", "blue curls rolling up into white foam")]),
            ("fly", [("fly_pick", "AS IT IS", "the fluffy chest"), ("fly_puff", "A: CLOUD", "a thick collar of cloud, like a condor's"), ("fly_drops", "B: PEACOCK", "neat tiers with a dot of color on each feather")]),
            ("run", [("run", "AS IT IS", "the fluffy chest"), ("run_bands", "A: BANDS", "two colors in bands, like its ringed tail"), ("run_wind", "B: WINDBLOWN", "long feathers swept back by the wind")])]
    im = Image.new("RGB", (gap * 4 + cw * 6, top + (h + 125) * 3 + 10), BG)
    d = ImageDraw.Draw(im)
    d.text((gap, 30), "Chest manes", font=title(64), fill=KINDS[0][2], stroke_width=4, stroke_fill=INK)
    d.text((gap, 112), "Two ideas each, with the crests left alone. Power keeps its shaggy mane.", font=hand(40), fill=SOFT)
    for r, (kind, cols) in enumerate(rows):
        y, color = top + r * (h + 125), next(k[2] for k in KINDS if k[0] == kind)
        for c, (pic, name, note) in enumerate(cols):
            x = gap + c * (cw * 2 + gap)
            d.text((x + cw, y + 10), kind.upper() + (", " if c == 0 else " ") + name, font=title(40), fill=color, stroke_width=3, stroke_fill=INK, anchor="mt")
            d.text((x + cw, y + 60), note, font=hand(35), fill=SOFT, anchor="mt")
            for i, (v, b) in enumerate((("front", (70, 105, 700, 640)), ("side", (0, 60, 760, 706)))):
                p = Image.open(os.path.join(SRC, "new", "%s%s_%s.png" % (pic, "_soft", v))).convert("RGB").crop(b)
                im.paste(p.resize((cw, h), Image.LANCZOS), (x + i * cw, y + 108))
    im.save(os.path.join(HERE, path))


if os.path.isdir(os.path.join(SRC, "new")):
    riff("10_the_picks.png", "The four picks together", "All with the feathered wings: from the front, the side, behind and in action.",
         [("swim_pick_soft", "SWIM", KINDS[1][2], ["the sea dragon, with no", "white fins on its tail"]), ("fly_pick_soft", "FLY", KINDS[2][2], ["the sky dragon", "without its horns"]),
          ("run_soft", "RUN", KINDS[3][2], ["the feathered one,", "as it was"]), ("power_pick_soft", "POWER", KINDS[4][2], ["the shaggy mane, with", "ridge plates behind it"])],
         [("front", (70, 105, 700, 630)), ("side", (0, 140, 760, 640)), ("back", (30, 110, 730, 640)), ("act", (0, 84, 760, 760))], 480, "new")
    manes("11_chest_manes.png")
    riff("12_final_four.png", "Flyno's second evolutions", "Your four, each with its own chest mane: from the front, straight on, the side, behind and in action.",
         [("swim_brolly_soft", "SWIM", KINDS[1][2], ["fins open like an umbrella,", "body blue fading to pale"]), ("fly_puff_soft", "FLY", KINDS[2][2], ["a thick", "collar of cloud"]),
          ("run_bands_soft", "RUN", KINDS[3][2], ["bands of two colors,", "like its ringed tail"]), ("power_pick_soft", "POWER", KINDS[4][2], ["a shaggy mane and", "ridge plates"])],
         [("front", (70, 105, 700, 630)), ("face", (60, 90, 700, 600)), ("side", (0, 140, 760, 640)), ("back", (30, 110, 730, 640)), ("act", (0, 84, 760, 760))], 480, "new")
