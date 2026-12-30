"""Lays show_concept.gd's pictures out as sheets.
python concepts/bows_and_more/make_sheets.py <folder with the pictures, <name>_<view>.png>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK, SOFT, TEAL = (239, 233, 247), (27, 22, 36), (84, 74, 100), (92, 134, 126)
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, "gaegu.ttf"), n)
PINK, BLUE, GREEN, GOLD = (232, 104, 156), (70, 130, 205), (46, 150, 100), (214, 140, 30)
IDEAS = [
    ("bow", "main", "Little bow", "On the side of the head.", PINK, "back"), ("bowtie", "main", "Bowtie", "On a slim band, any color.", PINK, "face"),
    ("flowers", "main", "Flower crown", "Daisies and rosebuds.", BLUE, "back"), ("straw", "main", "Straw hat", "For beach and garden days.", BLUE, "back"),
    ("top_hat", "main", "Tiny top hat", "Pairs with the bowtie.", BLUE, "back"), ("crown", "main", "Little crown", "Maybe a prize you win?", BLUE, "far_back"),
    ("propeller", "main", "Propeller cap", "Could spin as they run or fly.", BLUE, "back"), ("toadstool", "main", "Toadstool cap", "Spotty and very round.", BLUE, "back"),
    ("backpack", "main_back", "Backpack", "Blanket included.", GREEN, "main"), ("key", "main_side", "Wind-up key", "Could turn as they walk.", GREEN, "main"),
    ("back_bow", "main_back", "Big back bow", "With a sash round the middle.", GREEN, "main"), ("balloons", "tall", "Balloons", "Could bob along behind them.", GREEN, "tall_back"),
]


def pic(im, name, view, x, y, c):
    im.paste(Image.open(os.path.join(SRC, "%s_%s.png" % (name, view))).convert("RGB").resize((c, c), Image.LANCZOS), (x, y))


def head(im, text, about):
    d = ImageDraw.Draw(im)
    d.text((im.width / 2, 24), text, font=title(60), fill=TEAL, stroke_width=4, stroke_fill=INK, anchor="mt")
    d.text((im.width / 2, 104), about, font=hand(36), fill=SOFT, anchor="mt")
    return d


def words(d, x, y, text, about, color):
    f = title(29)
    w = d.textlength(text, font=f) + 44
    d.rounded_rectangle((x - w / 2, y, x + w / 2, y + 50), 25, fill=color, outline=INK, width=4)
    d.text((x, y + 25), text, font=f, fill="white", anchor="mm")
    d.text((x, y + 62), about, font=hand(31), fill=SOFT, anchor="mt")


def sheet(file, name, about, cells, cols, c=480, foot=118):
    """cells: (pictures side by side [(name, view)], words, about, color)"""
    wide = max(len(q[0]) for q in cells)
    rows = -(-len(cells) // cols)
    im = Image.new("RGB", (cols * c * wide + 40, 170 + rows * (c + foot)), BG)
    d = head(im, name, about)
    for i, (pics, text, note, color) in enumerate(cells):
        x, y = 20 + i % cols * c * wide, 165 + i // cols * (c + foot)
        for k, (n, v) in enumerate(pics):
            pic(im, n, v, x + k * c, y, c)
        words(d, x + c * wide / 2, y + c - 6, text, note, color)
    im.save(os.path.join(HERE, file), optimize=True)


num = lambda i, t: "%d  %s" % (i + 1, t.upper())
sheet("1_all_twelve.png", "Bows and more", "Pink: what you asked for.  Blue: for the head.  Green: for the back.", [([(n, v)], num(i, t), a, c) for i, (n, v, t, a, c, _o) in enumerate(IDEAS)], 4)
sheet("2_bows_on_everyone.png", "Bows and bowties on every dino", "Ways to make them: they can be mixed freely.", [
    ([("b0", "main")], "LITTLE BOW", "with a plain bowtie", PINK), ([("b1", "main")], "POLKA DOTS", "matching dotted bowtie", PINK), ([("b2", "main")], "RIBBON ENDS", "bowtie on a white collar", PINK),
    ([("b3", "main")], "BIGGER BOW", "a bit more of a statement", PINK), ([("b4", "main")], "ANOTHER COLOR", "every color, like the rest", PINK), ([("bt", "head")], "RIBBON ENDS", "on the blob, up close", PINK)], 3, 560)
sheet("3_other_side.png", "The other ten from another side", "The same dinos, turned round.", [([(n, o)], num(i, t), a, c) for i, (n, _v, t, a, c, o) in enumerate(IDEAS) if i > 1], 5, 420)
sheet("4_dressed_up.png", "Dressed up", "What a few of them look like together.", [
    ([("gent", "main")], "FANCY", "top hat, collar and bowtie", BLUE), ([("trek", "far_side")], "EXPLORER", "straw hat and backpack", GREEN), ([("toy", "main_side")], "TOY", "propeller cap and wind-up key", GOLD),
    ([("party", "main_back")], "GIFT WRAPPED", "little bow and big back bow", PINK), ([("trk", "main")], "ROYAL", "little crown and bowtie", GOLD), ([("bk", "main_back")], "SCHOOL DAY", "backpack and dotted bow", GREEN)], 3, 560)
