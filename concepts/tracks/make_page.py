"""Concept only: packs the map picture, the track network, the fonts and the
owner's running blob into one page: concepts/tracks/raceway_map.html.
Run after show_map.gd --scene=map: python concepts/tracks/make_page.py"""
import base64, io, json, os
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.dirname(os.path.dirname(HERE))
b = lambda raw: base64.b64encode(raw).decode()
lay = json.load(open(HERE+"/model/map_layout.json"))
nxt = ["meadow", "quarry", "cliffs", "lagoon"]
ways = {z: [k for k, e in lay["edges"].items() if e["frm"] == z+"_out" and e["kind"] == "link"] for z in nxt}
def count(z, n):                       # every different race: home from here, or on to the next area
    return 1 if n == 1 else 1+len(ways[z])*count(nxt[(nxt.index(z)+1) % 4], n-1)
total = sum(count(z, 4) for z in nxt); print("different races:", total)
im = io.BytesIO(); Image.open(HERE+"/model/map.png").convert("RGB").save(im, "JPEG", quality=88, optimize=True)
d = Image.new("RGBA", (777, 764))
for l in ("back_wing", "body", "front_wing"):
    d.alpha_composite(Image.open(f"{TOP}/2dproto/assets/blob/run/nub/{l}.png").convert("RGBA"))
d = d.crop(d.getbbox()); d.thumbnail((240, 222)); di = io.BytesIO(); d.save(di, "PNG")
s = open(HERE+"/page.html", encoding="utf-8").read()
for k, v in {"TITLE": b(open(TOP+"/godot/fonts/title.ttf", "rb").read()), "HAND": b(open(TOP+"/godot/fonts/gaegu.ttf", "rb").read()), "MAP": b(im.getvalue()),
             "DINO": b(di.getvalue()), "W": str(lay["w"]), "H": str(lay["h"]), "N": str(total), "DATA": json.dumps({"edges": lay["edges"]})}.items():
    s = s.replace(f"@@{k}@@", v)
open(HERE+"/raceway_map.html", "w", encoding="utf-8").write(s); print(len(s)//1024, "KB")
