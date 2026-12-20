"""Copies the owner's 2D art the 3D game uses (the stat card pieces, the
petting hand, menu buttons, clouds) from ../2dproto/assets into godot/art/.
Run it again after re-importing UI or garden art:  python godot/tools/sync_art.py
Also writes art/ui/card_layout.json (where the need fills sit in their icons).
"""
import json
import os
import shutil

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(os.path.dirname(HERE), "2dproto", "assets")
DST = os.path.join(HERE, "art")

COPY = {
    "ui/card": "ui/card",
    "ui/hand.png": "ui/hand.png",
    "ui/hand_cursor.png": "ui/hand_cursor.png",
    "ui/heart_tail.png": "ui/heart_tail.png",
    "ui/btn_food.png": "ui/btn_food.png",
    "ui/btn_settings.png": "ui/btn_settings.png",
    "ui/btn_blank_blue.png": "ui/btn_blank_blue.png",
    "ui/btn_blank_purple.png": "ui/btn_blank_purple.png",
    "ui/btn_open.png": "ui/btn_open.png",
    # the drawn fruit, for the Food tray
    "garden/apple_tree_1.png": "fruit/apple.png",
    "garden/peach_tree_1.png": "fruit/peach.png",
    "garden/blueberry_bush_1.png": "fruit/blueberry.png",
    "garden/raspberry_bush_1.png": "fruit/raspberry.png",
    "garden/cloud_1.png": "garden/cloud_1.png",
    "garden/cloud_2.png": "garden/cloud_2.png",
    "garden/cloud_3.png": "garden/cloud_3.png",
}

for src, dst in COPY.items():
    s, d = os.path.join(SRC, src), os.path.join(DST, dst)
    os.makedirs(os.path.dirname(d), exist_ok=True)
    if os.path.isdir(s):
        shutil.copytree(s, d, dirs_exist_ok=True)
    else:
        shutil.copy2(s, d)
    print("copied", src)

# Where each need's fill sits inside its icon (fractions of the icon's box).
js = open(os.path.join(SRC, "ui", "ui_art.js")).read()
art = json.loads(js[js.index("{"):js.rindex("}") + 1])["card"]
layout = {"needs": {}, "digits": {k: v["aspect"] for k, v in art["digits"].items()}, "lv": art["lv"]["aspect"]}
for need, a in art["needs"].items():
    i, f = a["icon"], a["fill"]
    layout["needs"][need] = {
                             "fill": [(f["x"] - i["x"]) / i["w"], (f["y"] - i["y"]) / i["h"], f["w"] / i["w"], f["h"] / i["h"]]}
json.dump(layout, open(os.path.join(DST, "ui", "card_layout.json"), "w"), indent=1)
print("wrote art/ui/card_layout.json")
