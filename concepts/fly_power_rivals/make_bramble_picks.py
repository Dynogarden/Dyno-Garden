"""The owner's two favorites for Bramble, one at a time and both, beside the candy cane Holly.
python concepts/fly_power_rivals/make_bramble_picks.py <folder with the pictures>"""
import os, sys
from PIL import Image, ImageDraw
from make_pairs import cell, HERE
im = Image.new("RGB", (1800, 1044), (228, 220, 241))
d = ImageDraw.Draw(im)
for i, (k, look, words) in enumerate((("B", "b", "The little sprout"), ("F", "f", "The plaster on one horn"), ("B+F", "bf", "Both"))):
    x = 24 + i * 592
    cell(im, d, "bramble_ideas_%s" % look, (x, 24, 568, 568), k, words)
    cell(im, d, "bramble_ideas+holly_cane_%s" % look, (x, 24 + 632, 568, 364), "", "")
im.save(os.path.join(HERE, "9_bramble_picks.png"))
