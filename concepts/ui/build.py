"""Packs the UI draft into one file: draft.src.html + img/ + the game's hand
font -> draft.html. `python build.py PICTURES` first remakes img/ from
render_pictures.gd's output folder."""
import base64
import json
import os
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
os.makedirs("img", exist_ok=True)

if len(sys.argv) > 1:
    from PIL import Image

    src = sys.argv[1]

    def small(name, size, q=82):
        i = Image.open(os.path.join(src, name + ".png"))
        i.thumbnail(size, Image.LANCZOS)
        i.save("img/%s.webp" % name, quality=q, method=6)

    for n in ("pip", "clover", "waffles", "pebble", "mochi"):
        small("face_" + n, (260, 260))
        small("body_" + n, (620, 570))
    for n in ("food", "gardens", "settings", "stadium", "colosseum"):
        small("icon_" + n, (200, 200))
    small("hub_wide", (1500, 844), 80)
    small("hub_tall", (840, 1160), 80)
    small("garden_wide", (1500, 844), 78)
    small("garden_tall", (760, 1650), 78)
    for g in ("orchard", "beach", "frost", "hero", "neon"):
        small("g_" + g, (400, 300), 78)
    for f in ("apple", "peach", "blueberry", "raspberry", "heart", "dragon_pitaya", "dragon_golden", "dragon_moon"):
        i = Image.open("../../godot/art/fruit/%s.png" % f).convert("RGBA")
        i.thumbnail((128, 128))
        i.save("img/f_%s.webp" % f, quality=88)


def b64(path):
    return base64.b64encode(open(path, "rb").read()).decode()


s = open("draft.src.html", encoding="utf-8").read()
imgs = {f[:-5]: "data:image/webp;base64," + b64("img/" + f) for f in sorted(os.listdir("img")) if f.endswith(".webp")}
s = s.replace("{{font}}", "data:font/ttf;base64," + b64("../../godot/fonts/gaegu.ttf")).replace("{{imgs}}", json.dumps(imgs))
open("draft.html", "w", encoding="utf-8", newline="\n").write(s)
print(len(s) // 1024, "KB")
