"""Lays show_concept.gd's pictures out as character sheets.
python concepts/fly_power_rivals/make_sheets.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK = (228, 220, 241), (27, 22, 36)
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))

WHO = [
    ("1_power_briar", "briar", "BRIAR", "Power, idea A", (205, 78, 122), "The champion. Just ask her.",
     ["Big, booming and never once nervous: everything Bramble isn't. She's his big sister, and his loudest fan.", "Roses in her frill, thorny vines up her horns, and a champion's belt she never takes off."],
     ["Step aside, darling. Champion coming through!", "Did you see that? I'll do it again. Slower."],
     "After race 5: the belt comes off. She's had a gold bandana on under it all along, just like Bramble's.", "Opens in the shop: a rose crown",
     [("side", "Side"), ("back", "Rose tail"), ("b", "After race 5"), ("action", "Pushing the ball")]),
    ("2_power_holly", "holly", "HOLLY", "Power, idea B", (74, 150, 106), "Such lovely manners. Do mind the wall.",
     ["Bramble looks tough and isn't. Holly looks dainty, and is the strongest dino anyone has ever met.", "Berries on her horns so nobody gets poked, and a cup of tea on her head that has never spilled."],
     ["After you. No? Then do excuse me.", "Oh dear. Was that wall important?"],
     "After race 5: you make her laugh so hard that she finally spills her tea.", "Opens in the shop: the teacup hat",
     [("side", "Side"), ("back", "Berry tail"), ("b", "After race 5"), ("action", "Pushing the ball")]),
    ("3_fly_edelweiss", "edelweiss", "EDELWEISS", "Fly, idea A", (104, 126, 170), "Has forgotten more clouds than you've ever seen.",
     ["A grand old flying ace. He taught Thistle everything, and Thistle still tries to look cool in front of him.", "Named after a flower from high up in the mountains: that's his woolly collar and his tail."],
     ["I remember this wind when it was a breeze.", "Chin up, eyes forward. Never look down."],
     "After race 5: he owns up. He's terrified of heights! That's why he's so fast: he wants to get down.", "Opens in the shop: the flying cap",
     [("side", "Side"), ("back", "Flower tail"), ("b", "He looked down"), ("action", "In the air")]),
    ("4_fly_dandelion", "dandelion", "DANDELION", "Fly, idea B", (226, 160, 30), "Special delivery! Possibly for somebody else.",
     ["A sunny, scatterbrained mail carrier who's always being blown off course, and still gets there first.", "The joke: over her races she goes from a golden flower to a ball of white fluff."],
     ["Letter for you! It's a bit late. And a bit wet.", "Was that the finish? I was looking for number 12!"],
     "After race 5: one enormous sneeze, and every seed blows away. She thinks it's hilarious.", "Opens in the shop: the mailbag",
     [("side", "Side"), ("c", "Race 1: still a flower"), ("b", "After race 5: achoo!"), ("action", "In the air")]),
]


def wrap(d, s, f, w):
    out, cur = [], ""
    for q in s.split():
        if d.textlength((cur + " " + q).strip(), font=f) > w:
            out.append(cur)
            cur = q
        else:
            cur = (cur + " " + q).strip()
    return out + [cur]


def pic(name, size, top=0):
    return Image.open(os.path.join(SRC, name + ".png")).convert("RGB").resize((size, size), Image.LANCZOS)


for file, who, name, what, color, tag, notes, says, five, prize, views in WHO:
    im = Image.new("RGB", (1800, 1290), BG)
    d = ImageDraw.Draw(im)
    im.paste(pic(who + "_front", 860), (0, 40))
    d.rectangle((0, 0, 1800, 14), fill=color)
    x, y, W = 880, 60, 860
    d.text((x, y), name, font=title(84), fill=color, stroke_width=5, stroke_fill=INK)
    d.text((x + d.textlength(name, font=title(84)) + 34, y + 44), what, font=hand(38), fill=INK)
    y += 128
    for t in wrap(d, tag, hand(46), W):
        d.text((x, y), t, font=hand(46), fill=INK)
        y += 50
    y += 12
    for n in notes:
        for t in wrap(d, n, hand(35), W):
            d.text((x, y), t, font=hand(35), fill=(70, 60, 84))
            y += 39
        y += 10
    y += 12
    for s in says:
        f = hand(38)
        w = d.textlength(s, font=f)
        d.rounded_rectangle((x, y, x + w + 56, y + 66), 30, fill="white", outline=INK, width=5)
        d.polygon([(x + 6, y + 44), (x - 30, y + 62), (x + 30, y + 58)], fill="white")
        d.line([(x + 2, y + 42), (x - 30, y + 62), (x + 26, y + 63)], fill=INK, width=5)
        d.text((x + 28, y + 9), s, font=f, fill=INK)
        y += 84
    y += 4
    for s, c in ((five, INK), (prize, color)):
        for t in wrap(d, s, hand(36), W):
            d.text((x, y), t, font=hand(36), fill=c, stroke_width=1, stroke_fill=c)
            y += 41
        y += 6
    for i, (v, cap) in enumerate(views):
        bx = 24 + i * 442
        p = pic(who + "_" + v, 426).crop((0, 30, 426, 396))
        im.paste(p, (bx, 862))
        d.rounded_rectangle((bx, 862, bx + 426, 1228), 26, outline=INK, width=5)
        d.text((bx + 213, 1258), cap, font=hand(34), fill=INK, anchor="mm")
    assert y < 860, (name, y)
    im.save(os.path.join(HERE, file + ".png"))
im = Image.open(os.path.join(SRC, "family_all.png")).convert("RGB")
im.save(os.path.join(HERE, "0_all_the_rivals.png"))
