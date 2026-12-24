"""Takes show_faces.gd's pictures and lays them out as sheets.
python concepts/faces/make_sheets.py <folder for the pictures>"""
import json, os, random, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "godot") if len(sys.argv) < 3 else sys.argv[2]
FONTS = os.path.join(GAME, "fonts")
SRC = os.path.abspath(sys.argv[1])
os.makedirs(SRC, exist_ok=True)
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
SKIN = {"blob": "#8fd0c0", "triceratops": "#e9a7a0", "flyno": "#b7a0dc", "run_dino": "#93c98d", "swim_dino": "#8fbbe0"}
EYES = [("round", "Round (as now)"), ("sleepy", "Sleepy"), ("cheerful", "Cheerful"), ("shy", "Shy"), ("brave", "Brave")]
MOUTHS = [("vee", "Little v"), ("caret", "Upside-down v"), ("smile", "Smile"), ("frown", "Frown"), ("squiggle", "Squiggle"), ("wobbly", "Wonky")]
# A few to show what each kind of dino tends to hatch with.
KINDS = [("Outgoing", "#f2b84b", [("cheerful", "vee"), ("cheerful", "smile"), ("round", "vee")]),
         ("Playful", "#f49ab5", [("cheerful", "smile"), ("round", "smile"), ("sleepy", "wobbly")]),
         ("Curious", "#7fc8b8", [("round", "wobbly"), ("round", "vee"), ("sleepy", "squiggle")]),
         ("Shy", "#a9b8ea", [("shy", "squiggle"), ("shy", "caret"), ("sleepy", "none")]),
         ("Brave", "#e88a78", [("brave", "none"), ("brave", "caret"), ("brave", "smile")]),
         ("Bossy", "#9a86c2", [("brave", "frown"), ("round", "frown"), ("sleepy", "frown")])]
ORDER = ["blob", "triceratops", "flyno", "run_dino", "swim_dino"]


def take(jobs):
    f = os.path.join(SRC, "jobs.json")
    json.dump(jobs, open(f, "w"))
    subprocess.run(["godot", "--path", GAME, "--rendering-method", "gl_compatibility", "--resolution", "560x560", "--script", os.path.join(HERE, "show_faces.gd"), "--", "--check", "--out=" + SRC, "--jobs=" + f], capture_output=True, timeout=200)


def pic(name, size, crop=(20, 40, 540, 500)):
    im = Image.open(os.path.join(SRC, name + ".png")).convert("RGB").crop(crop)
    return im.resize((size, round(size * im.height / im.width)), Image.LANCZOS)


def sheet(w, h, text, about, color):
    im = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w, 14), fill=color)
    d.text((50, 44), text, font=title(56), fill=color, stroke_width=4, stroke_fill=INK)
    d.text((50, 122), about, font=hand(34), fill=SOFT)
    return im, d


def label(d, x, y, s, color=(255, 255, 255), size=30):
    d.text((x, y), s, font=title(size), fill=color, stroke_width=4, stroke_fill=INK, anchor="mm")


jobs = [["e_%s_%s" % (s, e), s, SKIN[s], e, "none", "stand", 0.68] for s in ORDER for e, _ in EYES]
jobs += [["m_%s_%s" % (s, m), s, SKIN[s], "round", m, "stand", 0.40] for s in ORDER for m, _ in MOUTHS]
jobs += [["k_%d_%d" % (i, j), ORDER[(i * 2 + j) % 5], c, e, m, "stand", 0.52] for i, (_, c, L) in enumerate(KINDS) for j, (e, m) in enumerate(L)]
take(jobs)

W = 340
for file, items, key, head, about, color in (("1_eyes.png", EYES, "e", "Eyes", "A dino keeps its eyes when it evolves.", (92, 178, 160)),
                                             ("2_mouths.png", MOUTHS, "m", "Mouths", "Plenty of dinos still have none, like now. A frown turns into a smile when you pet it.", (226, 120, 120))):
    im, d = sheet(60 + W * len(items), 250 + 300 * 5, head, about, color)
    for c, (k, name) in enumerate(items):
        label(d, 30 + W * c + W // 2, 206, name, color)
        for r, s in enumerate(ORDER):
            im.paste(pic("%s_%s_%s" % (key, s, k), W - 14), (37 + W * c, 240 + 300 * r))
    im.save(os.path.join(HERE, file))
im, d = sheet(60 + 2 * (3 * 300 + 40), 200 + 3 * 330, "Who hatches with what", "Only when one trait really stands out, and even then it's partly luck. About 4 in 10 look just like today.", (150, 120, 210))
for i, (name, c, L) in enumerate(KINDS):
    x, y = 40 + (i % 2) * 940, 190 + (i // 2) * 330
    for j in range(3):
        im.paste(pic("k_%d_%d" % (i, j), 296), (x + j * 300, y + 44))
    d.text((x + 8, y + 4), name, font=title(34), fill=c, stroke_width=4, stroke_fill=INK)
im.save(os.path.join(HERE, "3_who_hatches_with_what.png"))
