"""Puts show_concept.gd's pictures together: python make_sheets.py PICTURES_FOLDER
(first_*.png there are the first grown design's pictures and A_*.png Big kid's, taken for concepts/blob_growing_up)"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
D = sys.argv[1]; OUT = os.path.dirname(os.path.abspath(__file__))
font = lambda s, b=False: ImageFont.truetype("arialbd.ttf" if b else "arial.ttf", s)
BG, INK, SOFT = (239, 233, 247), (24, 20, 34), (96, 88, 116)
ROWS = [("first", "The first grown design", "What it looked like before today: flat back, straight legs, a stiff tail."),
        ("E", "E  First design, tidied", "Same build, nubs and big tail ball. Softer back, a curve in the tail."),
        ("F", "F  First design, rounder", "The same, with a fuller tummy and a chunkier tail."),
        ("G", "G  Halfway to Big kid", "Between the two, and it keeps the tail nubs."),
        ("A", "In the game now: Big kid", "For comparison.")]


BIGGER = [("before", "Big kid, as it was", ""),
          ("H", "H  Bigger head, smaller body", "A shorter neck, back, legs and tail, and a little shorter overall."),
          ("I", "I  The same, further", "The owner's pick, in the game: closer still to the baby.")]


def sheet(name, title, note, sub, ROWS=ROWS):
    w, h = 700, 323
    s = Image.new("RGB", (40 + 3 * w, 150 + len(ROWS) * (h + 62)), BG); d = ImageDraw.Draw(s)
    d.text((34, 24), title, font=font(46, True), fill=INK); d.text((34, 84), note, font=font(27), fill=SOFT)
    for i, (k, a, b) in enumerate(ROWS):
        y = 142 + i * (h + 62)
        d.line((34, y - 4, s.width - 34, y - 4), fill=(214, 204, 228), width=3)
        d.text((34, y + 10), a, font=font(34, True), fill=INK); d.text((34 + d.textlength(a, font=font(34, True)) + 24, y + 17), b, font=font(26), fill=SOFT)
        for j, v in enumerate(("front", "side", "back")):
            s.paste(Image.open(os.path.join(D, sub, k + "_" + v + ".png")).convert("RGB").resize((w, h), Image.LANCZOS), (20 + j * w, y + 54))
    s.save(os.path.join(OUT, name), optimize=True)


sheet("1_beside_the_baby.png", "Grown blobs closer to the first design", "Today's baby (just hatched) on the left, at its real size next to them. Drafts only.", "b1")
sheet("2_same_height.png", "The same, with the baby as tall as they are", "To compare shapes: how much of the baby is still in each one.", "b2")
sheet("3_bigger_head.png", "Big kid with a bigger head", "The baby (just hatched) on the left, at its real size next to them.", "b1", BIGGER)
