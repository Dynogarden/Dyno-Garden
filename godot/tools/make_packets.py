"""The seed packets in the Shop and Decorate: art/ui/things/<plant>_seed.webp, one for each fruit tree and berry bush,
with the fruit's own picture (art/fruit) on a paper packet. (A planted seed's little mound of earth looks the same for
every kind when it's this small.) Run it again after changing a fruit's picture:  python tools/make_packets.py"""
import math
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "..", "art")
INK = (38, 28, 48, 255)   # (Ui.INK, a bit softer)
K = 8                     # drawn this many times as big, then shrunk, so the edges are smooth
SIDE = 160
PACKETS = {   # packet color, band color
    "apple_tree": ("apple", "#ffb3a7", "#f4705f"), "peach_tree": ("peach", "#ffd9a8", "#ffa55e"),
    "blueberry_bush": ("blueberry", "#b9ccff", "#6f8cf0"), "raspberry_bush": ("raspberry", "#ffbfd6", "#f0689b"),
}


def packet(fruit, paper, band):
    big = Image.new("RGBA", (SIDE * K, SIDE * K))
    d = ImageDraw.Draw(big)
    at = lambda *p: [v * K for v in p]
    line = 5
    left, top, right, bottom = 30, 12, 130, 150
    teeth = [(left + (right - left) * i / 10, top + (5 if i % 2 else 0)) for i in range(11)]   # pinked along the top
    shape = teeth + [(right, bottom - 6), (right - 6, bottom), (left + 6, bottom), (left, bottom - 6)]
    d.polygon([tuple(at(*p)) for p in shape], fill=paper)
    d.rectangle(at(left, top + 6, right, top + 24), fill=band)          # the folded top
    d.rectangle(at(left, bottom - 24, right, bottom - 5), fill=band)
    d.ellipse(at(80 - 41, 82 - 41, 80 + 41, 82 + 41), fill="#fffaf0")
    for s in (-1, 1):                                                    # a little sprout on the band
        leaf = [(80 + s * (1 + 15 * t), bottom - 12 - 7 * t + q * 4.6 * math.sin(math.pi * t)) for q, ts in ((-1, range(0, 11)), (1, range(10, -1, -1))) for t in (j / 10 for j in ts)]
        d.polygon([tuple(at(*p)) for p in leaf], fill="#fffaf0")
    d.line([tuple(at(80, bottom - 12)), tuple(at(80, bottom - 6))], fill="#fffaf0", width=3 * K)
    ring = [tuple(at(*p)) for p in shape]
    d.line(ring + ring[:2], fill=INK, width=line * K, joint="curve")
    d.line([tuple(at(left, top + 24)), tuple(at(right, top + 24))], fill=INK, width=3 * K)
    pic = Image.open(os.path.join(ART, "fruit", fruit + ".png")).convert("RGBA")
    pic = pic.crop(pic.getbbox())
    f = 70 * K / max(pic.size)
    pic = pic.resize((round(pic.width * f), round(pic.height * f)), Image.LANCZOS)
    big.alpha_composite(pic, (80 * K - pic.width // 2, 82 * K - pic.height // 2))
    return big.rotate(7, Image.BICUBIC).resize((SIDE, SIDE), Image.LANCZOS)


if __name__ == "__main__":
    for plant, look in PACKETS.items():
        packet(*look).save(os.path.join(ART, "ui", "things", plant + "_seed.webp"), quality=90)
        print("drew", plant)
