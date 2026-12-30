"""Lays out pictures of every second evolution in the game as sheets to show people.
python concepts/second_evolutions/make_sheets.py <folder with the pictures>
(In it, for each dino: final_<species>/c<0-4>_<wf|ws|wb>.png: before, swim, fly, run, power; from the front, side and back.)"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK, SOFT, TEAL = (239, 233, 247), (27, 22, 36), (84, 74, 100), (92, 134, 126)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
STATS = [("BEFORE", TEAL), ("SWIM", (47, 150, 200)), ("FLY", (150, 98, 210)), ("RUN", (46, 160, 100)), ("POWER", (220, 90, 90))]
DINOS = [
    ("triceratops", "Triceratops", [["a round frill and", "three horns"], ["wave horns, a webbed", "frill, webbed feet"], ["tall harp horns, an airy", "frill, bigger wings"],
        ["horns and a spiky frill", "streaming back, long legs"], ["bull horns and thick", "scales round its frill"]]),
    ("blob", "Blob", [["freckles and a", "round tail ball"], ["a spinosaur's sail and", "an axolotl's gills"], ["a pteranodon's crest", "and long wings"],
        ["a parasaurolophus's", "curled, ringed crest"], ["an ankylosaur's armor", "and club tail"]]),
    ("swim_dino", "Swim dino", [["flippers and two", "fins on its head"], ["an elasmosaurus's", "long swan neck"], ["a plesiosaur with four", "broad fins like wings"],
        ["an ichthyosaur, sleek,", "with a crescent tail"], ["a henodus's tall,", "broad shell"]]),
    ("run_dino", "Run dino", [["little arms and", "a row of spikes"], ["a baryonyx's long snout", "and hooked claws"], ["a microraptor's feathers", "on arms, legs and tail"],
        ["a dilophosaurus's", "two tall crests"], ["a pachycephalosaurus's", "helmet and knobs"]]),
]


def shot(species, c, view):
    return Image.open(os.path.join(SRC, "final_" + species, "c%d_%s.png" % (c, view))).convert("RGB")


def around(pictures, room=24):
    """The box that holds the dino in all of these pictures."""
    boxes = []
    for p in pictures:
        a = np.asarray(p).astype(int)
        ys, xs = np.where(np.abs(a - a[2, 2]).sum(2) > 24)
        boxes.append((xs.min(), ys.min(), xs.max(), ys.max()))
        if ys.min() < 3 or xs.min() < 3:
            print("CUT OFF?", boxes[-1])
    b = np.array(boxes)
    w, h = pictures[0].size
    return (max(0, b[:, 0].min() - room), max(0, b[:, 1].min() - room), min(w, b[:, 2].max() + room), min(h, b[:, 3].max() + room))


def words(d, at, text, size, color):
    d.text(at, text, font=title(size), fill=color, stroke_width=max(2, size // 14), stroke_fill=INK, anchor="mt")


def one(n, species, name, notes, cw=460):
    rows = [[shot(species, c, v) for c in range(5)] for v in ("wf", "ws", "wb")]
    boxes = [around(r) for r in rows]
    k = min(cw / (b[2] - b[0]) for b in boxes)   # every row at the same size
    hs = [int((b[3] - b[1]) * k) for b in boxes]
    im = Image.new("RGB", (cw * 5 + 60, 300 + sum(hs) + 30 * 3), BG)
    d = ImageDraw.Draw(im)
    words(d, (im.width / 2, 26), name + ": second evolutions", 64, TEAL)
    for c, (stat, color) in enumerate(STATS):
        x = 30 + c * cw + cw / 2
        words(d, (x, 130), stat, 46, color)
        for i, t in enumerate(notes[c]):
            d.text((x, 196 + i * 36), t, font=hand(33), fill=SOFT, anchor="mt")
    y = 290
    for row, b, h in zip(rows, boxes, hs):
        for c, p in enumerate(row):
            q = p.crop(b)
            q = q.resize((int(q.width * k), h), Image.LANCZOS)
            im.paste(q, (int(30 + c * cw + (cw - q.width) / 2), y))
        y += h + 30
    im.save(os.path.join(HERE, "%d_%s.png" % (n, species)))


def everyone(cw=500):
    rows = [[shot(s, c, "wf") for c in range(1, 5)] for s, _, _ in DINOS]
    boxes = [around(r) for r in rows]
    k = min(cw / (b[2] - b[0]) for b in boxes)
    hs = [int((b[3] - b[1]) * k) for b in boxes]
    im = Image.new("RGB", (cw * 4 + 60, 210 + sum(hs) + 90 * 4), BG)
    d = ImageDraw.Draw(im)
    words(d, (im.width / 2, 26), "Second evolutions", 72, TEAL)
    for c, (stat, color) in enumerate(STATS[1:]):
        words(d, (30 + c * cw + cw / 2, 136), stat, 50, color)
    y = 210
    for (_, name, _), row, b, h in zip(DINOS, rows, boxes, hs):
        for c, p in enumerate(row):
            q = p.crop(b)
            q = q.resize((int(q.width * k), h), Image.LANCZOS)
            im.paste(q, (int(30 + c * cw + (cw - q.width) / 2), y + 50))
        d.text((44, y + 6), name, font=hand(46), fill=SOFT)
        y += h + 90
    im.save(os.path.join(HERE, "1_all_sixteen.png"))


everyone()
for i, (s, name, notes) in enumerate(DINOS):
    one(i + 2, s, name, notes)
