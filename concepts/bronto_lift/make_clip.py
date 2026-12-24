"""Puts show_concept.gd's pictures together: the clip and a storyboard.
python concepts/bronto_lift/make_clip.py <folder with the pictures>"""
import glob, os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
BG, INK, SOFT, BLUE = (239, 233, 247), (27, 22, 36), (84, 74, 100), (92, 158, 196)
files = sorted(glob.glob(os.path.join(sys.argv[1], "*_*_*.png")))
every = 6   # (frames between pictures at 60 a second)
small = [Image.open(p).convert("RGB").resize((576, 324), Image.LANCZOS) for p in files]
small = [p.quantize(80, dither=Image.Dither.NONE) for p in small]
small[0].save(os.path.join(HERE, "bronto_lift.gif"), save_all=True, append_images=small[1:], duration=[every * 1000 // 60] * (len(small) - 1) + [1500], loop=0)


def at(stage, s):
    mine = [(abs(float(os.path.basename(p)[:-4].split("_")[2]) - s), p) for p in files if "_%s_" % stage in os.path.basename(p)]
    return Image.open(min(mine)[1]).convert("RGB")


BOARD = [("pick", 1.9, "You press Bring out. (That bay has some suspicious tape on it.)"), ("up", 1.0, "The parking spot rattles, and lifts..."),
         ("up", 2.5, "...because it's a square of cardboard taped to an enormous bronto's head."), ("up", 7.2, "Up they go. And up. That neck just keeps coming."),
         ("out", 2.6, "The hole in the garden groans open, and out they pop."), ("out", 4.4, "He dips his head, and your dino hops off."),
         ("out", 5.8, "A look at you, and back down he goes."), ("home", 4.3, "The lid fits right back in. What bronto?")]
W, H = 620, 349
im = Image.new("RGB", (W * 4 + 5 * 24, 1010), BG)
d = ImageDraw.Draw(im)
d.rectangle((0, 0, im.width, 14), fill=BLUE)
d.text((24, 40), "HOW DINOS GET BACK UP", font=title(50), fill=BLUE, stroke_width=4, stroke_fill=INK)
for i, (stage, s, words) in enumerate(BOARD):
    x, y = 24 + (i % 4) * (W + 24), 124 + (i // 4) * 448
    im.paste(at(stage, s).resize((W, H), Image.LANCZOS), (x, y))
    d.rounded_rectangle((x - 3, y - 3, x + W + 3, y + H + 3), 14, outline=INK, width=6)
    line, yy = "", y + H + 10
    for q in ("%d. %s" % (i + 1, words)).split():
        if d.textlength(line + " " + q, font=hand(29)) > W:
            d.text((x + 4, yy), line, font=hand(29), fill=SOFT)
            line, yy = q, yy + 34
        else:
            line = (line + " " + q).strip()
    d.text((x + 4, yy), line, font=hand(29), fill=SOFT)
im.save(os.path.join(HERE, "storyboard.png"))
print(len(files), "pictures")
