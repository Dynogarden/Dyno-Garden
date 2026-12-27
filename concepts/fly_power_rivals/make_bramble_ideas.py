"""Lays out six small ideas for Bramble, alone and beside Holly.
python concepts/fly_power_rivals/make_bramble_ideas.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw
from make_pairs import cell, HERE
IDEAS = (("A", "A blackberry for a tail"), ("B", "One little sprout"), ("C", "A mended bandana"), ("D", "Worried eyebrows"), ("E", "Prickles on his frill"), ("F", "A plaster on one horn"))
for file, name, w, h in (("7_bramble_ideas", "bramble_ideas_%s", 568, 568), ("8_bramble_ideas_with_holly", "bramble_ideas+holly_simple_%s", 568, 364)):
    im = Image.new("RGB", (1800, 2 * (h + 88) + 24), (228, 220, 241))
    d = ImageDraw.Draw(im)
    for i, (k, words) in enumerate(IDEAS):
        cell(im, d, name % k.lower(), (24 + i % 3 * 592, 24 + i // 3 * (h + 88), w, h), k, words)
    im.save(os.path.join(HERE, file + ".png"))
