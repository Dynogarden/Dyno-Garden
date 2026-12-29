"""Power's helmet, three ways. python concepts/run_evolutions/make_helmet_sheet.py <pics folder> (show_concept.gd's, own colors)"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "godot", "fonts")
title = lambda n: ImageFont.truetype(os.path.join(FONTS, "title.ttf"), n)
im = Image.new("RGB", (2480, 1460), (239, 233, 247))
d = ImageDraw.Draw(im)
d.text((40, 30), "POWER'S HELMET", font=title(56), fill=(220, 90, 90), stroke_width=5, stroke_fill=(40, 32, 56))
for j, (kind, name, note) in enumerate((("power_helmet", "A", "eggshell"), ("power_fade", "B", "fades, pointed"), ("power_soft", "C", "fades, soft edge"))):
    y = 130 + j * 440
    d.text((40, y + 130), name, font=title(90), fill=(60, 50, 80))
    d.text((40, y + 235), note, font=title(26), fill=(100, 88, 120))
    for i, (f, v) in enumerate((("own", "front"), ("own", "side"), ("own", "back"), ("own", "game"), ("teal", "front"))):
        p = Image.open(os.path.join(sys.argv[1], f, "%s_%s.png" % (kind, v))).convert("RGB")
        w, h = p.size
        im.paste(p.crop((int(w * .22), int(h * .09), int(w * .96), int(h * .83))).resize((430, 430), Image.LANCZOS), (310 + i * 430, y))
im.save(os.path.join(HERE, "5_power_helmet.png"))
