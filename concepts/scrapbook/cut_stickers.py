"""Concept only: turns the photos into stickers (a white border) and into shadows for the ones not found yet."""
import glob, os
import numpy as np
from PIL import Image, ImageFilter
here = os.path.dirname(os.path.abspath(__file__))
extra = [os.path.join(here, "../../godot/art/ui/things", p + ".webp") for a in ("apple_tree", "peach_tree") for p in (a, a + "_seed", a + "_sprout", a + "_sapling", a + "_young")]
extra += [os.path.join(here, "../../godot/art/ui/things", p + ".webp") for a in ("blueberry_bush", "raspberry_bush") for p in (a, a + "_seed", a + "_sprout", a + "_little")]
for p in glob.glob(here + "/photos/*.png") + extra:
    im = Image.open(p).convert("RGBA")
    im.thumbnail((420, 420), Image.LANCZOS)
    pad = 16
    big = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    big.paste(im, (pad, pad))
    a = big.getchannel("A")
    fat = a.point(lambda v: 255 if v > 90 else 0).filter(ImageFilter.MaxFilter(3))
    for _ in range(3):
        fat = fat.filter(ImageFilter.GaussianBlur(4)).point(lambda v: 255 if v > 40 else 0)
    fat = fat.filter(ImageFilter.GaussianBlur(1.1))
    name = os.path.basename(p).rsplit(".", 1)[0]
    st = Image.new("RGBA", big.size, (255, 255, 255, 0)); st.putalpha(fat); st.alpha_composite(big); st.save(f"{here}/cut/{name}.png")
    sh = Image.new("RGBA", big.size, (255, 255, 255, 0)); sh.putalpha(a); sh.save(f"{here}/cut/{name}_shade.png")
    rim = np.asarray(a.filter(ImageFilter.MaxFilter(5))).astype(int) - np.asarray(a.filter(ImageFilter.MinFilter(3))).astype(int)   # its outline, in dashes
    h, w = rim.shape; y, x = np.mgrid[0:h, 0:w]
    dash = (np.sin(np.arctan2(y - h / 2, x - w / 2) * 46) > -0.25)
    li = Image.new("RGBA", big.size, (255, 255, 255, 0)); li.putalpha(Image.fromarray((np.clip(rim, 0, 255) * dash).astype("uint8")).filter(ImageFilter.GaussianBlur(0.7))); li.save(f"{here}/cut/{name}_dash.png")
