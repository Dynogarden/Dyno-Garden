"""Lays out Bramble and Holly together: which suits them best?
python concepts/fly_power_rivals/make_pairs.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
INK = (27, 22, 36)
title = ImageFont.truetype(os.path.join(FONTS, "title.ttf"), 46)
hand = ImageFont.truetype(os.path.join(FONTS, next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))), 36)


def cell(im, d, name, box, head, words):
    x, y, w, h = box
    im.paste(Image.open(os.path.join(SRC, name + ".png")).convert("RGB").resize((w, h), Image.LANCZOS), (x, y))
    d.rounded_rectangle((x, y, x + w, y + h), 26, outline=INK, width=5)
    d.text((x + 24, y + 18), head, font=title, fill=(74, 150, 106), stroke_width=4, stroke_fill=INK)
    d.text((x + w / 2, y + h + 32), words, font=hand, fill=INK, anchor="mm")


im = Image.new("RGB", (1800, 1260), (228, 220, 241))
d = ImageDraw.Draw(im)
for i, (n, a, b) in enumerate((("bramble+holly", "NOW", "Both as they were"), ("bramble+holly_simple", "A", "Just a simpler Holly"),
                               ("bramble_berries+holly", "B", "Just blackberries for Bramble"), ("bramble_berries+holly_simple", "C", "Both: simpler Holly, blackberries for Bramble"))):
    cell(im, d, n + "_pair", (24 + i % 2 * 888, 24 + i // 2 * 624, 864, 553), a, b)
im.save(os.path.join(HERE, "5_bramble_and_holly.png"))
im = Image.new("RGB", (1800, 690), (228, 220, 241))
d = ImageDraw.Draw(im)
for i, (n, b) in enumerate((("holly_simple_face", "Simpler Holly"), ("holly_simple_b", "After race 5"), ("bramble_berries_front", "Bramble with blackberries"))):
    cell(im, d, n, (24 + i * 592, 24, 568, 568), "", b)
im.save(os.path.join(HERE, "6_up_close.png"))
