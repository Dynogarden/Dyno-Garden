"""Takes show_concept.gd's pictures and lays them out as sheets.
python concepts/trike_evolutions/make_sheets.py <folder for the pictures> [--again: retake them]"""
import os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "godot")
FONTS = os.path.join(GAME, "fonts")
SRC = os.path.abspath(sys.argv[1])
os.makedirs(SRC, exist_ok=True)
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
COLORS = {"swim": (47, 176, 216), "fly": (178, 98, 224), "run": (46, 186, 116), "power": (240, 98, 108), "base": (92, 134, 126)}
TEAL = "#80a8a0"
SKIN = {"swim": "#7eb4d8", "fly": "#b7a0dc", "run": "#93c98d", "power": "#dd9086"}
WING = {"swim": "small", "fly": "big", "run": "small", "power": "small"}


def shot(name, lean, view, wing="small", color=TEAL, size=800, **more):
    path = os.path.join(SRC, name + ".png")
    if not os.path.exists(path) or "--again" in sys.argv:
        subprocess.run(["godot", "--path", GAME, "--resolution", "%dx%d" % (size, size), "--script", os.path.join(HERE, "show_concept.gd"), "--", "--check",
                        "--out=" + SRC, "--name=" + name, "--lean=" + lean, "--view=" + view, "--wing=" + wing, "--color=" + color]
                       + ["--%s=%s" % kv for kv in more.items()], capture_output=True, timeout=90)
    return Image.open(path).convert("RGB")


def wrap(d, s, f, w):
    out, cur = [], ""
    for q in s.split():
        if d.textlength((cur + " " + q).strip(), font=f) > w:
            out.append(cur)
            cur = q
        else:
            cur = (cur + " " + q).strip()
    return out + [cur]


def sheet(w, h, text, about, color=COLORS["base"]):
    im = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w, 14), fill=color)
    d.text((50, 46), text, font=title(58), fill=color, stroke_width=4, stroke_fill=INK)
    y = 128
    for t in wrap(d, about, hand(34), w - 100):
        d.text((50, y), t, font=hand(34), fill=SOFT)
        y += 38
    return im, d


def fit(im, w, h, cut=0.0):
    """Scaled to w wide, with the middle h of it (cut: moved down this share)."""
    p = im.resize((w, w), Image.LANCZOS)
    y = int((w - h) / 2 + cut * w)
    return p.crop((0, y, w, y + h))


WHO = [
    ("1_swim", "swim", "SWIM", "The frill opens into a webbed fin.",
     ["Frill: a wide fan with soft ribs, the lower lobes hanging like cheek fins.", "Horns: short and rounded, so nothing drags in the water.",
      "Wings: turned out flat, like flippers.", "Body: longer, lower and wider, on broad paddle feet.", "Tail: an oval paddle, and the ball still sits on the end."], "swim", "In the water"),
    ("2_fly", "fly", "FLY", "The frill lifts into a second pair of wings.",
     ["Frill: the side lobes spread up and out with feathery edges.", "Horns: long, slim and curving outward.",
      "Wings: a third bigger at every size.", "Body: light, with a puffed chest and slim legs.", "Tail: thin, and the ball turns into a little plume."], "fly", "Flying"),
    ("3_run", "run", "RUN", "Everything sweeps back, like it's always in a hurry.",
     ["Frill: the same three lobes, blown back into a sleek crest.", "Horns: slim and curving backward.",
      "Wings: narrow and swept back.", "Body: lean, a tucked tummy, longer legs and strong back thighs.", "Tail: long and low for balance, with a teardrop tip."], "run", "Running"),
    ("4_power", "power", "POWER", "More triceratops than any triceratops.",
     ["Frill: a big, thick shield with round studs along the edge.", "Horns: huge, bull-like and pointing forward.",
      "Wings: short and chunky.", "Body: heavy shoulders and thick front legs.", "Tail: a fat ball like a club."], "charge", "Charging"),
]

# Everybody side by side.
W = 392
im, d = sheet(W * 5 + 60, 1090, "TRICERATOPS: SECOND EVOLUTIONS", "Today's triceratops on the left, then the four it could grow toward. Same face, three horns, three-lobed frill, wings and tail ball on all of them.")
for i, (k, name) in enumerate([("base", "Today"), ("swim", "Swim"), ("fly", "Fly"), ("run", "Run"), ("power", "Power")]):
    lean = "" if k == "base" else k + ":1"
    for j, v in enumerate(["front", "side"]):
        p = shot("line_%s_%s" % (k, v), lean, v, WING.get(k, "small"), **({"far": 1.12, "x": -0.12} if v == "front" else {}))
        im.paste(fit(p, W, 372 if j == 0 else 330, 0.0 if j == 0 else 0.03), (30 + i * W, 215 + j * 385))
    d.text((30 + i * W + W // 2, 985), name.upper(), font=title(40), fill=COLORS[k], stroke_width=4, stroke_fill=INK, anchor="mm")
d.text((50, 1030), "Wings still grow with Fly, whatever it leans toward: here the Fly one has big wings, the others small ones.", font=hand(30), fill=SOFT)
im.save(os.path.join(HERE, "0_all_four.png"))

# A sheet each.
for file, k, name, tag, notes, pose, cap in WHO:
    im = Image.new("RGB", (1800, 1290), BG)
    d = ImageDraw.Draw(im)
    far = {"far": 1.2, "x": -0.25} if k == "fly" else {"far": 1.02}
    im.paste(shot(k + "_front", k + ":1", "front", WING[k], SKIN[k], 900, **far).resize((840, 840), Image.LANCZOS), (10, 20))
    d.rectangle((0, 0, 1800, 14), fill=COLORS[k])
    x, y = 880, 70
    d.text((x, y), name, font=title(84), fill=COLORS[k], stroke_width=5, stroke_fill=INK)
    d.text((x + d.textlength(name, font=title(84)) + 34, y + 44), "triceratops", font=hand(40), fill=INK)
    y += 140
    for t in wrap(d, tag, hand(46), 860):
        d.text((x, y), t, font=hand(46), fill=INK)
        y += 52
    y += 22
    for n in notes:
        head, rest = n.split(":", 1)
        d.text((x, y), head, font=hand(37), fill=COLORS[k], stroke_width=1, stroke_fill=COLORS[k])
        for t in wrap(d, rest.strip(), hand(35), 720):
            d.text((x + 130, y + 1), t, font=hand(35), fill=SOFT)
            y += 40
        y += 16
    assert y < 850, (name, y)
    views = [("side", "Side", {}), ("face", "From the front", {}), ("back", "From behind", {}), ("act", cap, {"pose": pose})]
    for i, (v, c, more) in enumerate(views):
        bx = 24 + i * 442
        im.paste(fit(shot(k + "_" + v, k + ":1", v, WING[k], SKIN[k], **more), 426, 366, 0.0), (bx, 862))
        d.rounded_rectangle((bx, 862, bx + 426, 1228), 26, outline=INK, width=5)
        d.text((bx + 213, 1258), c, font=hand(34), fill=INK, anchor="mm")
    im.save(os.path.join(HERE, file + ".png"))

# How far it leans.
W = 330
im, d = sheet(W * 5 + 210, 1530, "HOW FAR IT LEANS", "One model with sliders inside it, so there are no steps: the more it trains a stat after growing up, the further it leans that way.")
for i in range(5):
    d.text((190 + i * W + W // 2, 232), ["Just evolved", "A quarter", "Halfway", "Three quarters", "All the way"][i], font=hand(34), fill=INK, anchor="mm")
for j, k in enumerate(["swim", "fly", "run", "power"]):
    d.text((100, 415 + j * 312), k.upper(), font=title(38), fill=COLORS[k], stroke_width=4, stroke_fill=INK, anchor="mm")
    for i in range(5):
        wing = "small" if k != "fly" else ["small", "small", "medium", "medium", "big"][i]
        p = shot("lean_%s_%d" % (k, i), "%s:%.2f" % (k, i / 4), "front", wing, size=600, far=1.12, x=-0.1)
        im.paste(fit(p, W, 304), (190 + i * W, 262 + j * 312))
im.save(os.path.join(HERE, "5_how_far_it_leans.png"))

# Two at once.
W = 470
im, d = sheet(W * 4 + 60, 1230, "A BIT OF BOTH", "Training two stats mixes them. These are half and half; any other share works too.")
MIX = [("swim", "fly"), ("swim", "run"), ("swim", "power"), ("fly", "run"), ("fly", "power"), ("run", "power")]
for i, pair in enumerate(MIX + [("swim", "fly", "run", "power")]):
    share = 1.0 / len(pair)
    x, y = 30 + (i % 4) * W, 195 + (i // 4) * 510
    if i >= 4:
        x += W // 2
    wing = "medium" if "fly" in pair else "small"
    p = shot("mix_" + "_".join(pair), ",".join("%s:%.2f" % (k, share) for k in pair), "front", wing, size=700, far=1.08, x=-0.08)
    im.paste(fit(p, W, 430), (x, y))
    if len(pair) == 2:
        a, b = pair[0].upper(), pair[1].upper()
        f = title(32)
        wa, wp, wb = d.textlength(a, font=f), 46, d.textlength(b, font=f)
        q = x + W / 2 - (wa + wp + wb) / 2
        d.text((q, y + 440), a, font=f, fill=COLORS[pair[0]], stroke_width=4, stroke_fill=INK)
        d.text((q + wa + wp / 2, y + 456), "+", font=f, fill=INK, anchor="mm")
        d.text((q + wa + wp, y + 440), b, font=f, fill=COLORS[pair[1]], stroke_width=4, stroke_fill=INK)
    else:
        d.text((x + W / 2, y + 456), "A little of everything", font=hand(38), fill=INK, anchor="mm")
im.save(os.path.join(HERE, "6_a_bit_of_both.png"))
