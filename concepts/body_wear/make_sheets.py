"""Lays show_concept.gd's pictures out as sheets.
python concepts/body_wear/make_sheets.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = os.path.abspath(sys.argv[1])
BG, INK, SOFT = (239, 233, 247), (27, 22, 36), (84, 74, 100)
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, "gaegu.ttf"), n)
IDEAS = [("Overalls", "A daisy in the pocket. For gardeners.", (91, 131, 196)),
         ("Raincoat", "With a little hood at the back.", (226, 170, 30)),
         ("Hero cape", "It could flap when they run and fly.", (214, 66, 72)),
         ("Tutu", "Made for dancing by the boombox.", (232, 104, 156)),
         ("Swim ring", "Beach day! Best on wobbly paddlers.", (240, 96, 82)),
         ("Champion's jacket", "A prize you win, not one you buy?", (61, 79, 159)),
         ("Puffer vest", "Snug for Frosty Field.", (240, 134, 60)),
         ("Island shirt", "On holiday, permanently.", (52, 168, 180))]


def card(im, x, y, w, h, i, n):
    d = ImageDraw.Draw(im)
    pic = Image.open(os.path.join(SRC, "idea_%d_%d.png" % (i + 1, n))).convert("RGB")
    s = max(w / pic.width, h / pic.height)
    pic = pic.resize((round(pic.width * s), round(pic.height * s)), Image.LANCZOS)
    pic = pic.crop(((pic.width - w) // 2, (pic.height - h) // 2, (pic.width - w) // 2 + w, (pic.height - h) // 2 + h))
    mask = Image.new("L", (w * 2, h * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * 2 - 1, h * 2 - 1), 48, fill=255)
    im.paste(pic, (x, y), mask.resize((w, h), Image.LANCZOS))
    d.rounded_rectangle((x, y, x + w - 1, y + h - 1), 24, outline=INK, width=5)


def words(d, x, y, i):
    name, about, color = IDEAS[i]
    t = "%d  %s" % (i + 1, name.upper())
    w = d.textlength(t, font=title(25)) + 40
    d.rounded_rectangle((x, y, x + w, y + 44), 22, fill=color, outline=INK, width=4)
    d.text((x + 20, y + 22), t, font=title(25), fill="white", anchor="lm")
    d.text((x + 6, y + 68), about, font=hand(29), fill=SOFT, anchor="lm")


def sheet(name, cols, w, h, cells, views):
    pad, foot = 26, 104
    rows = (len(cells) + cols - 1) // cols
    W = pad + cols * (w * len(views) + 10 * (len(views) - 1) + pad)
    im = Image.new("RGB", (W, pad + rows * (h + foot)), BG)
    d = ImageDraw.Draw(im)
    for q, i in enumerate(cells):
        x, y = pad + (q % cols) * (w * len(views) + 10 * (len(views) - 1) + pad), pad + (q // cols) * (h + foot)
        for k, n in enumerate(views):
            card(im, x + k * (w + 10), y, w, h, i, n)
        words(d, x, y + h + 8, i)
    im.save(os.path.join(HERE, name), optimize=True)


sheet("1_all_eight.png", 2, 640, 520, range(8), [0])
sheet("2_side_and_back_1_to_4.png", 1, 640, 520, range(4), [1, 2])
sheet("3_side_and_back_5_to_8.png", 1, 640, 520, range(4, 8), [1, 2])
