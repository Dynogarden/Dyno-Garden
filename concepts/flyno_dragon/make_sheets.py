"""Puts show_concept.gd's pictures together: python make_sheets.py PICTURES_FOLDER"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
D = sys.argv[1]; OUT = os.path.dirname(os.path.abspath(__file__))
font = lambda s, b=False: ImageFont.truetype("arialbd.ttf" if b else "arial.ttf", s)
BG, INK, SOFT = (239, 233, 247), (24, 20, 34), (96, 88, 116)
ROWS = [("now_flyno", "Today's Flyno", "Low to the ground, short legs."),
        ("1", "1  A touch of dragon", "Today's Flyno on longer legs, with a neater waist."),
        ("2", "2  Little dragon", "Head held high, deep chest, tucked waist, a tail that sweeps right up."),
        ("3", "3  Sky dragon", "The same, longer: a stretched back and a long, trailing tail.")]
w, h = 760, 345
box = (90, 56, 870, 410)   # (the part of each picture the dinos are in)
s = Image.new("RGB", (40 + 3 * w, 150 + len(ROWS) * (h + 62)), BG); d = ImageDraw.Draw(s)
d.text((34, 24), "Flyno with the little dragon shape", font=font(46, True), fill=INK)
d.text((34, 84), "Same head, feather crest, angel wings and puffball. The baby stands beside each at its real size. Drafts only.", font=font(27), fill=SOFT)
for i, (k, a, b) in enumerate(ROWS):
    y = 142 + i * (h + 62)
    d.line((34, y - 4, s.width - 34, y - 4), fill=(214, 204, 228), width=3)
    d.text((34, y + 10), a, font=font(34, True), fill=INK); d.text((34 + d.textlength(a, font=font(34, True)) + 24, y + 17), b, font=font(26), fill=SOFT)
    for j, v in enumerate(("front", "side", "back")):
        s.paste(Image.open(os.path.join(D, k + "_" + v + ".png")).convert("RGB").crop(box).resize((w, h), Image.LANCZOS), (20 + j * w, y + 54))
s.save(os.path.join(OUT, "1_beside_the_baby.png"), optimize=True)
