"""Draws the friendship hearts, art/ui/hearts/heart_0.png (empty) to
heart_8.png (full), filling from the bottom up in eighths.
    python godot/tools/make_hearts.py
"""
import math
import pathlib

from PIL import Image, ImageDraw

OUT = pathlib.Path(__file__).resolve().parent.parent / "art" / "ui" / "hearts"
W, H, BIG = 48, 44, 8
INK, EMPTY, PINK, SHINE = "#17121f", "#ece7f0", "#ff6f9c", "#ffc4d6"


def heart(k):
    """The outline, k times its size, in the big picture."""
    pts = []
    for i in range(200):
        t = i / 200 * math.tau
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append(((W / 2 + x * 1.28 * k) * BIG, (H / 2 - 2 - (y + 2.5) * 1.2 * k + 1.5) * BIG))
    return pts


OUT.mkdir(parents=True, exist_ok=True)
for step in range(9):
    im = Image.new("RGBA", (W * BIG, H * BIG))
    d = ImageDraw.Draw(im)
    d.polygon(heart(1.0), fill=INK)
    inside = heart(0.76)
    d.polygon(inside, fill=EMPTY)
    if step:
        full = Image.new("RGBA", im.size)
        f = ImageDraw.Draw(full)
        f.polygon(inside, fill=PINK)
        f.ellipse([14 * BIG, 11 * BIG, 19 * BIG, 16 * BIG], fill=SHINE)
        top, low = min(p[1] for p in inside), max(p[1] for p in inside)
        line = int(low - (low - top) * (step / 8 if step < 8 else 1.01))
        im.paste(full.crop((0, line, im.width, im.height)), (0, line), full.crop((0, line, im.width, im.height)))
    im.resize((W, H), Image.LANCZOS).save(OUT / f"heart_{step}.png")
print("drew 9 hearts in", OUT)
