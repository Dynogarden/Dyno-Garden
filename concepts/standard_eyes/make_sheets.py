"""Pictures of draft_eyes.py's eyes beside today's, as sheets.
python concepts/standard_eyes/make_sheets.py <copy of godot> <folder for the pictures> [species,...]"""
import json, os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
GAME, SRC = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
ORDER = sys.argv[3].split(",") if len(sys.argv) > 3 else ["blob", "triceratops", "flyno", "run_dino", "swim_dino"]
os.makedirs(SRC, exist_ok=True)
FONTS = os.path.join(GAME, "fonts")
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
SKIN = {"blob": "#8fd0c0", "triceratops": "#e9a7a0", "flyno": "#b7a0dc", "run_dino": "#93c98d", "swim_dino": "#8fbbe0"}
GREY, TEAL, PINK = (150, 142, 165), (92, 178, 160), (226, 120, 150)
SHEETS = [("1_bold_and_shy", "Bold and shy eyes", "Today's, then the same feeling on the standard eye: A has a small lid, B a little brow.",
           [("round", "Standard", GREY), ("brave", "Bold today", GREY), ("bravelid", "Bold A", TEAL), ("bravebrow", "Bold B", PINK),
            ("shy", "Shy today", GREY), ("shylid", "Shy A", TEAL), ("shybrow", "Shy B", PINK)]),
          ("2_sleepy_and_extras", "Sleepy eyes, and two extras", "Cheerful eyes are closed, so they'd stay as they are.",
           [("round", "Standard", GREY), ("sleepy", "Sleepy today", GREY), ("sleepylid", "Sleepy A", TEAL), ("sleepybrow", "Sleepy B", PINK),
            ("wide", "Wide", (120, 150, 220)), ("lash", "Lashes", (120, 150, 220)), ("cheerful", "Cheerful", GREY)])]
YAWS = [0.68, 0.12]

jobs = [["%s_%s_%d" % (s, e, y), s, SKIN[s], e, "none", "stand", a] for s in ORDER for e in dict.fromkeys(q[0] for sh in SHEETS for q in sh[3]) for y, a in enumerate(YAWS)]
def take(n, part):
    f = os.path.join(SRC, "jobs%d.json" % n)
    json.dump(part, open(f, "w"))
    return subprocess.Popen(["godot", "--path", GAME, "--rendering-method", "gl_compatibility", "--resolution", "560x560", "--script", os.path.join(HERE, "..", "faces", "show_faces.gd"), "--", "--check", "--out=" + SRC, "--jobs=" + f], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
for p in [take(i, jobs[i::3]) for i in range(3) if jobs[i::3]]:
    p.wait(timeout=200)

W = 270
def pic(name, crop):
    im = Image.open(os.path.join(SRC, name + ".png")).convert("RGB").crop(crop)
    return im.resize((W - 10, round((W - 10) * im.height / im.width)), Image.LANCZOS)
for file, head, about, items in SHEETS:
    rows = [(s, y) for s in ORDER for y in range(len(YAWS))]
    H = 202
    im = Image.new("RGB", (60 + W * len(items), 230 + H * len(rows)), BG)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, im.width, 14), fill=TEAL)
    d.text((50, 40), head, font=title(54), fill=TEAL, stroke_width=4, stroke_fill=INK)
    d.text((50, 116), about, font=hand(34), fill=SOFT)
    for c, (e, name, color) in enumerate(items):
        d.text((30 + W * c + W // 2, 196), name, font=title(27), fill=color, stroke_width=4, stroke_fill=INK, anchor="mm")
        for r, (s, y) in enumerate(rows):
            im.paste(pic("%s_%s_%d" % (s, e, y), (110, 120, 530, 430) if y == 0 else (55, 120, 475, 430)), (35 + W * c, 224 + H * r))
    im.save(os.path.join(HERE, file + ".png"))
