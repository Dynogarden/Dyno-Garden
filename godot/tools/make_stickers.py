"""Makes the scrapbook's stickers (scripts/scrapbook.gd) -> art/ui/book/:
<id>.webp, a picture with a white sticker border, and <id>_ghost.webp, its
pale shape with a dashed line round it, for what you haven't found yet.

The dinos' and rivals' pictures are photographs of the real models, taken with
concepts/scrapbook/take_photos.gd (into concepts/scrapbook/photos/); the
plants' are the Shop's (art/ui/things, tools/draw_things.gd). Run it again
after changing either, then let Godot import them:
    python godot/tools/make_stickers.py
"""
import glob
import os

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
PHOTOS = os.path.join(HERE, "../../concepts/scrapbook/photos")
THINGS = os.path.join(HERE, "../art/ui/things")
OUT = os.path.join(HERE, "../art/ui/book")
SIZE, GHOST = 320, 168        # px: a sticker's longest side without its border, and its ghost's
PAD = 13                      # the border's room, px
SKIP = {"pearl", "opal", "dress"}
FILL, LINE = (207, 198, 218), (163, 151, 179)


def sticker(im):
    pad = Image.new("RGBA", (im.width + PAD * 2, im.height + PAD * 2))
    pad.paste(im, (PAD, PAD))
    a = pad.getchannel("A")
    fat = a.point(lambda v: 255 if v > 90 else 0).filter(ImageFilter.MaxFilter(3))
    for _ in range(3):
        fat = fat.filter(ImageFilter.GaussianBlur(3.2)).point(lambda v: 255 if v > 40 else 0)
    out = Image.new("RGBA", pad.size, (255, 255, 255, 0))
    out.putalpha(fat.filter(ImageFilter.GaussianBlur(1.0)))
    out.alpha_composite(pad)
    return out, pad


def ghost(pad):
    """Its shape in one pale color, with dashes round the edge."""
    a = pad.getchannel("A")
    grown, inner = a.filter(ImageFilter.MaxFilter(5)), a.filter(ImageFilter.MinFilter(3))
    rim = np.asarray(grown).astype(int) - np.asarray(inner).astype(int)
    h, w = rim.shape
    y, x = np.mgrid[0:h, 0:w]
    dash = np.sin(np.arctan2(y - h / 2, x - w / 2) * 46) > -0.25
    out = Image.new("RGBA", pad.size, FILL + (0,))
    out.putalpha(a)
    line = Image.new("RGBA", pad.size, LINE + (0,))
    line.putalpha(Image.fromarray((np.clip(rim, 0, 255) * dash).astype("uint8")).filter(ImageFilter.GaussianBlur(0.7)))
    out.alpha_composite(line)
    k = GHOST / max(out.size)
    return out.resize((round(out.width * k), round(out.height * k)), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    paths = [p for p in glob.glob(PHOTOS + "/*.png") if os.path.basename(p)[:-4] not in SKIP]
    for plant, stages in {"apple_tree": "tree", "peach_tree": "tree", "blueberry_bush": "bush", "raspberry_bush": "bush"}.items():
        for s in ("", "_seed", "_sprout") + (("_sapling", "_young") if stages == "tree" else ("_little",)):
            paths.append(f"{THINGS}/{plant}{s}.webp")
    total = 0
    for p in paths:
        im = Image.open(p).convert("RGBA")
        im.thumbnail((SIZE, SIZE), Image.LANCZOS)
        st, pad = sticker(im)
        name = os.path.basename(p).rsplit(".", 1)[0]
        st.save(f"{OUT}/{name}.webp", quality=84, method=6)
        ghost(pad).save(f"{OUT}/{name}_ghost.webp", quality=70, method=6)
        total += os.path.getsize(f"{OUT}/{name}.webp") + os.path.getsize(f"{OUT}/{name}_ghost.webp")
    print(len(paths), "stickers,", total // 1024, "KB")


main()
