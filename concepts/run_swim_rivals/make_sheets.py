"""Lays show_concept.gd's pictures out as character sheets.
python concepts/run_swim_rivals/make_sheets.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
SRC = sys.argv[1]
BG, INK = (239, 233, 247), (27, 22, 36)
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
hand = lambda n: ImageFont.truetype(os.path.join(FONTS, HAND), n)
HAND = next(f for f in sorted(os.listdir(FONTS)) if "aegu" in f.lower() and f.endswith((".ttf", ".otf")))

WHO = [
    ("1_swim_nettle", "nettle", "NETTLE", "Swim rival, idea A", (200, 96, 90), "The self-made captain of every pond she's ever been in.",
     ["Loud, dramatic and a terrible loser, but she claps the hardest when you win.", "The joke: her eyepatch swaps eyes from race to race. Nobody mentions it."],
     ["Arr! That's MY lane!", "I LET you win. Captains do that."],
     "After race 5: she takes the patch off. Both eyes are fine. She just liked it.", "Opens in the shop: the eyepatch",
     [("side", "Side"), ("back", "Barnacles on her back"), ("other", "Next race: the other eye!"), ("action", "In the water")]),
    ("2_swim_sundew", "sundew", "SUNDEW", "Swim rival, idea B", (112, 160, 124), "Wins races in her sleep. Really.",
     ["Calm, dreamy and maddeningly fast. The little frog on her lily pad does all the coaching.", "Named after a bog plant: pink hairs down her back, each with a drop of dew."],
     ["Zzz... oh. Did we start?", "Mm. Nice splashing."],
     "After race 5: you finally wake her up. Both eyes open, and she's thrilled.", "Opens in the shop: the lily pad hat",
     [("side", "Side"), ("back", "Back"), ("other", "Awake, for once!"), ("action", "In the water")]),
    ("3_run_teasel", "teasel", "TEASEL", "Run rival, idea A", (226, 134, 72), "Times everything. Even naps.",
     ["Super serious track star: sweatbands, running shoes and a stopwatch she never takes off.", "Her crest and tail are the spiky teasel flower."],
     ["0.04 seconds. I'd like those back.", "I've planned my breathing."],
     "After race 5: she forgot to press the stopwatch. She was having too much fun.", "Opens in the shop: the striped sweatband",
     [("side", "Side"), ("back", "Teasel-flower tail"), ("face", "Race face"), ("action", "Running")]),
    ("4_run_burr", "burr", "BURR", "Run rival, idea B", (158, 154, 84), "Has never walked anywhere in his life.",
     ["Small, scruffy, wildly excited and your biggest fan, all while trying to beat you.", "Odd socks, a bandage on his nose, and burrs stuck all over him."],
     ["Are we starting? Did we start? I started!", "AGAIN AGAIN AGAIN!"],
     "After race 5: he finally sits still, and falls asleep on the finish line mid-sentence.", "Opens in the shop: the nose bandage",
     [("side", "Side"), ("back", "Burr tail"), ("face", "That grin"), ("action", "Running")]),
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
im = Image.open(os.path.join(SRC, "family.png")).convert("RGB")
im.save(os.path.join(HERE, "0_all_the_rivals.png"))
