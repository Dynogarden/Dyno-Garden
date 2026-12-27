"""Holly's smile beside two little v mouths, up close and next to Bramble.
python concepts/fly_power_rivals/make_holly_v.py <folder with the pictures>"""
import os
import sys
from PIL import Image, ImageDraw
SRC = sys.argv[1]
from make_pairs import cell, HERE
im = Image.new("RGB", (1800, 1044), (228, 220, 241))
d = ImageDraw.Draw(im)
for i, (n, k, words) in enumerate((("holly_cane", "NOW", "Her small smile"), ("holly_v_a", "A", "A crisp little v"), ("holly_v_b", "B", "A smaller, softer v"))):
    x = 24 + i * 592
    cell(im, d, n + "_close", (x, 24, 568, 568), k, words)
    cell(im, d, "bramble+%s_pair" % n, (x, 24 + 632, 568, 364), "", "")
im.save(os.path.join(HERE, "11_holly_v_mouth.png"))
