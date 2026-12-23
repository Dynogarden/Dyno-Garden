"""Records the How to play clips and packs them into the sheets the game
plays (art/ui/howto/, scripts/how_to.gd). Needs Pillow, and godot on the PATH.

    python godot/tools/make_howto.py            all of them
    python godot/tools/make_howto.py race eggs  just these (stills.webp too)

What happens in each clip is in tools/record_howto.gd. If a clip's length
changes, set its number of pictures (printed here) in how_to.gd's LESSONS.
After a first import, the sheets' .import files want compress/mode=1 (lossy)
and lossy_quality=0.6, or the download grows by a lot."""
import glob
import math
import os
import subprocess
import sys

from PIL import Image

GODOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
USER = os.path.join(os.environ["APPDATA"], "Godot", "app_userdata", "Funky Dino World 3D")
OUT = os.path.join(GODOT, "art", "ui", "howto")
W, H, ACROSS = 400, 250, 7
# in how_to.gd's order: the moment on its tile (0 to 1 through the clip)
CLIPS = {"look": .75, "pet": .85, "carry": .5, "food": .5, "train": .55, "grow": .95, "games": .85, "race": .55, "swim": .5, "fly": .5, "power": .5, "ring": .4, "decorate": .55, "eggs": .6}

which = sys.argv[1:] or list(CLIPS)
stills_at = os.path.join(OUT, "stills.webp")
stills = Image.open(stills_at).convert("RGB") if os.path.exists(stills_at) else Image.new("RGB", (4 * 240, 4 * 150))
for name in which:
    for old in glob.glob(os.path.join(USER, "howto", name + "_*.png")):
        os.remove(old)
    subprocess.run(["godot", "--path", GODOT, "--rendering-method", "gl_compatibility", "--fixed-fps", "60", "--resolution", "960x600",
                    "--script", "res://tools/record_howto.gd", "--", "--shot=" + os.path.join(USER, "howto", "x.png"), "--wait=9999", "--hour=12"]
                   + (["--auto"] if name == "games" else []), env=dict(os.environ, TOPIC=name), timeout=180, stdout=subprocess.DEVNULL)
    shots = sorted(glob.glob(os.path.join(USER, "howto", name + "_*.png")))
    if not shots:
        print(name, "didn't record")
        continue
    n = int(len(shots) * 10 / 12)      # (recorded 12 a second, played 10)
    sheet = Image.new("RGB", (ACROSS * W, math.ceil(n / ACROSS) * H))
    for i in range(n):
        pic = Image.open(shots[min(len(shots) - 1, round(i * 1.2))]).convert("RGB")
        sheet.paste(pic.resize((W, H), Image.LANCZOS), (i % ACROSS * W, i // ACROSS * H))
    sheet.save(os.path.join(OUT, name + ".webp"), quality=78, method=6)
    k = list(CLIPS).index(name)
    pic = Image.open(shots[int(CLIPS[name] * (len(shots) - 1))]).convert("RGB")
    stills.paste(pic.resize((240, 150), Image.LANCZOS), (k % 4 * 240, k // 4 * 150))
    print(name, n, "pictures")
stills.save(stills_at, quality=85)
