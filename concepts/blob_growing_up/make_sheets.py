"""Puts show_concept.gd's pictures together: python make_sheets.py PICTURES_FOLDER"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
D = sys.argv[1]; OUT = os.path.dirname(os.path.abspath(__file__)); F = os.path.join(OUT, "..", "..", "godot", "fonts")
font = lambda s, b=False: ImageFont.truetype("arialbd.ttf" if b else "arial.ttf", s)
BG, INK, SOFT = (239, 233, 247), (24, 20, 34), (96, 88, 116)
pic = lambda n, w, h, sub="": Image.open(os.path.join(D, sub, n + ".png")).convert("RGB").resize((w, h), Image.LANCZOS)
ROWS = [("now_grown", "Today's grown blob", "The baby stretched: a flat back, straight pipe legs, a slab of a tail."),
        ("A", "A  Big kid", "Closest to the baby. Rounded back, legs that narrow to the ankle, a tail with a curve."),
        ("B", "B  Gentle giant", "A bit more neck, a big soft arch over the hips, a long low tail."),
        ("C", "C  Cuddly pudge", "Round all over: barrel tummy, short thick legs, chunky tail."),
        ("D", "D  Little dragon", "Slim and alert: high chest, small waist, longer legs, tail swept up.")]


def sheet(name, title, note, sub, rows):
    """Every draft with today's baby standing next to it, from three sides."""
    w, h = 700, 323
    s = Image.new("RGB", (40 + 3 * w, 150 + len(rows) * (h + 62)), BG); d = ImageDraw.Draw(s)
    d.text((34, 24), title, font=font(46, True), fill=INK); d.text((34, 84), note, font=font(27), fill=SOFT)
    for i, (k, a, b) in enumerate(rows):
        y = 142 + i * (h + 62)
        d.line((34, y - 4, s.width - 34, y - 4), fill=(214, 204, 228), width=3)
        d.text((34, y + 10), a, font=font(34, True), fill=INK); d.text((34 + d.textlength(a, font=font(34, True)) + 24, y + 17), b, font=font(26), fill=SOFT)
        for j, v in enumerate(("front", "side", "back")): s.paste(pic(k + "_" + v, w, h, sub), (20 + j * w, y + 54))
    s.save(os.path.join(OUT, name), optimize=True)


sheet("1_beside_the_baby.png", "Growing up: each grown draft beside the baby", "Today's baby (just hatched) on the left, at its real size next to them.", "b1", ROWS)
sheet("2_same_height.png", "The same, with the baby as tall as they are", "To compare shapes: how much of the baby is still in each one.", "b2", ROWS)
