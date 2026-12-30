"""Lays show_concept.gd's pictures out as sheets.
python concepts/sheen/make_sheets.py <folder with the pictures> [folder with the turning frames, for the clip]
python concepts/sheen/make_sheets.py mix <folder with the pictures of pearl and its two mixes>
python concepts/sheen/make_sheets.py glitter <folder with the pictures of the real glitter>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
MIX, GLITTER = sys.argv[1] == "mix", sys.argv[1] == "glitter"
SRC = sys.argv[2 if MIX or GLITTER else 1]
BG, INK, SOFT, TEAL, GREY, PINK = (239, 233, 247), (27, 22, 36), (84, 74, 100), (92, 134, 126), (140, 130, 155), (232, 104, 156)
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, "gaegu.ttf"), n)
KINDS = [("shiny", "TODAY", "a hard white dot"), ("1", "A  SATIN", "a soft glow in its own color"), ("2", "B  PEARL", "the inside of a seashell"), ("3", "C  STARDUST", "tiny flecks that twinkle"),
    ("4", "D  VELVET", "soft fuzz that lights up at the edges"), ("5", "E  PEBBLY SCALES", "scales show where light falls"), ("6", "F  PEARLY SCALES", "each scale its own shell color")]


def pic(name, c, folder=SRC):
    return Image.open(os.path.join(folder, name + ".png")).convert("RGB").resize((c, c), Image.LANCZOS)


def head(im, text, about):
    d = ImageDraw.Draw(im)
    d.text((im.width / 2, 24), text, font=title(60), fill=TEAL, stroke_width=4, stroke_fill=INK, anchor="mt")
    d.text((im.width / 2, 104), about, font=hand(36), fill=SOFT, anchor="mt")
    return d


def pill(d, x, y, text, color, size=29):
    f = title(size)
    w, h = d.textlength(text, font=f) + size * 1.5, size * 1.72
    d.rounded_rectangle((x - w / 2, y, x + w / 2, y + h), h / 2, fill=color, outline=INK, width=4)
    d.text((x, y + h / 2), text, font=f, fill="white", anchor="mm")


def grid(file, name, about, pre, view, c=520, foot=112, framed=False):
    cells = [("0", "NO SHEEN", "the everyday dino")] + KINDS
    im = Image.new("RGB", (4 * c + 40, 165 + 2 * (c + foot)), BG)
    d = head(im, name, about)
    for i, (k, t, note) in enumerate(cells):
        x, y = 20 + i % 4 * c, 155 + i // 4 * (c + foot)
        p = pic("%s%s_%s" % (pre, k, view), c)
        if framed:
            hole = Image.new("L", (c, c), 0)
            ImageDraw.Draw(hole).rounded_rectangle((12, 12, c - 12, c - 12), 40, fill=255)
            im.paste(Image.new("RGB", (c, c), INK), (x, y), hole)
            hole = Image.new("L", (c, c), 0)
            ImageDraw.Draw(hole).rounded_rectangle((16, 16, c - 16, c - 16), 36, fill=255)
            im.paste(p, (x, y), hole)
        else:
            im.paste(p, (x, y))
        pill(d, x + c / 2, y + c - 10, t, PINK if i > 1 else GREY)
        d.text((x + c / 2, y + c + 48), note, font=hand(31), fill=SOFT, anchor="mt")
    im.save(os.path.join(HERE, file), optimize=True)


def turning(file, cells, cols, c, size, name, folder, frames=60, step=80):
    """A clip of dinos turning: cells are (picture's name, words, color)."""
    tall = -(-len(cells) // cols) * (c + 50)
    all_ = []
    for n in range(frames):
        im = Image.new("RGB", (cols * c, tall), BG)
        d = ImageDraw.Draw(im)
        for i, (k, t, color) in enumerate(cells):
            x, y = i % cols * c, i // cols * (c + 50)
            im.paste(pic(name % (k, n), c, folder), (x, y))
            pill(d, x + c / 2, y + c - 2, t, color, size)
        all_.append(im)
    look = Image.new("RGB", (cols * c, tall * 3))   # (one set of colors for the whole clip, or it flickers)
    for i in range(3):
        look.paste(all_[i * frames // 3], (0, tall * i))
    colors = look.quantize(255, method=Image.Quantize.MEDIANCUT)
    all_ = [q.quantize(palette=colors, dither=Image.Dither.NONE) for q in all_]
    all_[0].save(os.path.join(HERE, file), save_all=True, append_images=all_[1:], duration=step, loop=0, optimize=False)


def framed(im, name, x, y, c):
    for inset, what in ((12, Image.new("RGB", (c, c), INK)), (16, pic(name, c))):
        hole = Image.new("L", (c, c), 0)
        ImageDraw.Draw(hole).rounded_rectangle((inset, inset, c - inset, c - inset), 52 - inset, fill=255)
        im.paste(what, (x, y), hole)


if GLITTER:
    c = 660
    im = Image.new("RGB", (3 * c + 40, 170 + c + 100 + 2 * 495 + 20), BG)
    d = head(im, "Pearl with real glitter", "Every fleck is a tiny mirror: it only flashes when it catches the light.")
    for i, (n, t, note) in enumerate([("old_day_close", "BEFORE", "twinkles by itself, wherever the light is"), ("a_day_close", "IN THE SUN", "flashes where the sun hits, quiet in the shade"), ("a_night_close", "BY LANTERN", "fewer, warmer flashes on the lantern's side")]):
        framed(im, n, 20 + i * c, 155, c)
        pill(d, 20 + i * c + c / 2, 155 + c - 6, t, PINK if i else GREY)
        d.text((20 + i * c + c / 2, 155 + c + 50), note, font=hand(33), fill=SOFT, anchor="mt")
    for r, l in enumerate(("day", "night")):
        for j, k in enumerate("abcd"):
            framed(im, "%s_%s_front" % (k, l), 20 + j * 495, 155 + c + 105 + r * 495, 495)
    im.save(os.path.join(HERE, "8_real_glitter.png"), optimize=True)
    turning("9_real_glitter_moving.gif", [("old", "BEFORE", GREY), ("sun", "IN THE SUN", PINK), ("lamp", "A LANTERN GOING BY", PINK)], 3, 460, 24, "%s_front_%03d", SRC, 48, 90)
    sys.exit()

if MIX:
    THREE = [("2", "PEARL", "on its own, as before"), ("7", "1  WHITE DUST", "just a pinch, like tiny stars"), ("8", "2  SHELL DUST", "flecks in seashell colors")]
    c = 640
    im = Image.new("RGB", (3 * c + 40, 170 + c + 120 + 3 * 330), BG)
    d = head(im, "Pearl with a little stardust", "Pearl by itself, and two ways to sprinkle it.")
    for i, (k, t, note) in enumerate(THREE):
        hole = Image.new("L", (c, c), 0)
        ImageDraw.Draw(hole).rounded_rectangle((12, 12, c - 12, c - 12), 40, fill=255)
        im.paste(Image.new("RGB", (c, c), INK), (20 + i * c, 155), hole)
        hole = Image.new("L", (c, c), 0)
        ImageDraw.Draw(hole).rounded_rectangle((16, 16, c - 16, c - 16), 36, fill=255)
        im.paste(pic("h%s_close" % k, c), (20 + i * c, 155), hole)
        pill(d, 20 + i * c + c / 2, 155 + c - 6, t, PINK if i else GREY)
        d.text((20 + i * c + c / 2, 155 + c + 52), note, font=hand(33), fill=SOFT, anchor="mt")
        for j in range(6):
            im.paste(pic("c%d_%s_front" % (j, k), 330).crop((5, 0, 325, 326)), (20 + i * c + j % 2 * 320, 155 + c + 108 + j // 2 * 330))
    im.save(os.path.join(HERE, "6_pearl_and_stardust.png"), optimize=True)
    turning("7_pearl_and_stardust_turning.gif", [(k, t, PINK if i else GREY) for i, (k, t, _n) in enumerate(THREE)], 3, 460, 24, "g%s_front_%03d", SRC, 48, 90)
    sys.exit()


grid("1_six_kinds.png", "Six kinds of sheen", "The same triceratops in each, next to what's in the game today.", "t", "front")
grid("2_up_close.png", "Up close", "A blue blob, for a good look at each surface.", "h", "head", framed=True)

c, left = 400, 330
im = Image.new("RGB", (left + 5 * c + 20, 160 + 7 * 372), BG)
d = head(im, "On light, bright and dark dinos", "Stardust and scales stand out most on dark dinos, pearl shows on nearly all.")
for r, (k, t, note) in enumerate(KINDS):
    y = 150 + r * 372
    for i in range(5):
        im.paste(pic("c%d_%s_front" % (i, k), c).crop((0, 0, c, 372)), (left + i * c, y))
    words = t.split("  ")[-1].split(" ")
    if "  " in t:
        pill(d, left / 2, y + 80, t[0], PINK, 44)
    for j, w in enumerate(words):
        d.text((left / 2, y + 172 + j * 40), w, font=title(36), fill=INK, anchor="mt")
im.save(os.path.join(HERE, "3_more_colors.png"), optimize=True)

w = 260   # (from about as far as the garden's camera usually is, at the size it's drawn there, then doubled)
im = Image.new("RGB", (7 * w + 40, 490), BG)
d = head(im, "From across the garden", "How much of it is left when you're zoomed out.")
for i, (k, t, note) in enumerate(KINDS):
    p = Image.open(os.path.join(SRC, "t%s_far.png" % k)).convert("RGB")
    im.paste(p.crop((400 - 65, 400 - 72, 400 + 65, 400 + 58)).resize((w, w), Image.LANCZOS), (20 + i * w, 152))
    pill(d, 20 + i * w + w / 2, 424, t.split("  ")[-1], PINK if i else GREY, 21)
im.save(os.path.join(HERE, "4_from_across_the_garden.png"), optimize=True)

if len(sys.argv) > 2:
    turning("5_turning.gif", [("0", "NO SHEEN", GREY)] + [(k, t, PINK if i else GREY) for i, (k, t, _n) in enumerate(KINDS)], 4, 300, 19, "s%s_front_%03d", sys.argv[2])
