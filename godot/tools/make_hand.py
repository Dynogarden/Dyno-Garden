"""Draws the petting hand (art/ui/hand.png): a chubby cartoon hand seen
from above, patting downward, in the game's look (flat colors, one cool
shadow band, a thick dark ink outline). Run: python3 tools/make_hand.py"""
import os
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "ui", "hand.png")
W, H = 300, 230                 # the saved picture (drawn 4x bigger, then shrunk: smooth edges)
K = 4
SKIN = (255, 236, 214, 255)     # warm cream
SHADE = (226, 200, 196, 255)    # the shadow band (leans cool, like the dinos')
BLUSH = (247, 168, 178, 255)    # rosy knuckles
INK = (44, 36, 38, 255)         # the outline
LINE = 9                        # outline width (in the saved picture's pixels)


def shapes(grow=0.0):
    """The hand as rounded pieces: palm, four fingers (pointing down, as it
    pats), a thumb. grow: makes every piece that much bigger (the outline)."""
    g = grow
    parts = []
    # The palm: a wide rounded mitten.
    parts.append(("ellipse", (58 - g, 30 - g, 232 + g, 150 + g)))
    # Four fingers fanned along the bottom, a little apart.
    for i, (x, h) in enumerate(((84, 196), (124, 210), (164, 208), (202, 192))):
        parts.append(("rounded", (x - 20 - g, 96 - g, x + 20 + g, h + g), 20 + g))
    # The thumb, off to the left.
    parts.append(("ellipse", (18 - g, 66 - g, 92 + g, 128 + g)))
    return parts


def draw(d, parts, fill):
    for p in parts:
        box = tuple(v * K for v in p[1])
        if p[0] == "ellipse":
            d.ellipse(box, fill=fill)
        else:
            d.rounded_rectangle(box, radius=p[2] * K, fill=fill)


def main():
    big = Image.new("RGBA", (W * K, H * K), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    draw(d, shapes(LINE), INK)                       # the ink outline: everything a bit fatter, dark
    draw(d, shapes(0), SKIN)
    # The shadow band along the lower right of every piece (light from top left).
    shade = Image.new("RGBA", big.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    draw(sd, shapes(0), SHADE)
    lit = Image.new("L", big.size, 0)
    ld = ImageDraw.Draw(lit)
    draw(ld, [(p[0], (p[1][0] - 10, p[1][1] - 12, p[1][2] - 10, p[1][3] - 12)) + p[2:] for p in shapes(0)], 255)
    mask = Image.new("L", big.size, 0)
    ImageDraw.Draw(mask)
    skin_mask = Image.new("L", big.size, 0)
    draw(ImageDraw.Draw(skin_mask), shapes(0), 255)
    band = Image.composite(Image.new("L", big.size, 255), Image.new("L", big.size, 0), skin_mask)
    band = Image.composite(Image.new("L", big.size, 0), band, lit)
    big.paste(shade, (0, 0), band)
    # Ink lines between the fingers (redrawn on top) and rosy knuckles.
    for x, h in ((104, 180), (144, 186), (183, 178)):
        d.line([(x * K, 146 * K), (x * K, h * K)], fill=INK, width=4 * K)
    for x in (84, 124, 164, 202):
        d.ellipse(((x - 9) * K, 112 * K, (x + 9) * K, 124 * K), fill=BLUSH)
    # A little shine on the back of the hand.
    d.ellipse((96 * K, 50 * K, 128 * K, 66 * K), fill=(255, 250, 240, 255))
    img = big.resize((W, H), Image.LANCZOS)
    img.save(OUT)
    print("wrote", OUT, img.size)


main()
