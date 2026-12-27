"""Makes the loading screen's pictures and lettering (web_shell/loading/).

    python godot/tools/make_loading.py

The dino is the game's own 3D baby blob, filmed running from the side by
tools/film_loading.gd, and the plants it runs past are the Orchard's. The page plays the
film like a flip book: a real 3D dino would stop whenever the game is busy, which is just
when the loading screen is up. The lettering is the game's (fonts/title.ttf).
web_shell/loading.js puts it all on the page. Run it again if the baby blob, its colors,
those plants or the lettering change.
Needs: godot on the PATH, pip install pillow fonttools brotli
"""
import json
import pathlib
import re
import subprocess
import sys
import tempfile

from fontTools.ttLib import TTFont
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent.parent          # godot/
OUT = HERE / "web_shell" / "loading"
PAGE = HERE / "web_shell" / "loading.js"
ACROSS = 5          # the film's pictures, laid out this many across
DINO_PX = 200       # pixels per meter: the dino…
PLANT_PX = 110      # …and the plants
FILMED = 400        # film_loading.gd's BIG / TALL
PLANT_FILMED = 150  # …and PX
FEET = 0.5 * 2.6 - 0.86   # meters from the bottom of a dino picture to the ground
HAZE = ((214, 238, 226), 0.16)   # the trees are a way off: this much of this color over them


def film(to: pathlib.Path) -> None:
    subprocess.run(["godot", "--path", str(HERE), "--rendering-method", "gl_compatibility", "--script", "res://tools/film_loading.gd",
                    "--", "--check", f"--out={to.as_posix()}"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        folder = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(tmp)
        if len(sys.argv) < 2:
            film(folder)
        shots = [Image.open(p).convert("RGBA") for p in sorted(folder.glob("run_*.png"))]
        boxes = [im.getbbox() for im in shots]
        box = [min(b[0] for b in boxes) - 6, min(b[1] for b in boxes) - 6, max(b[2] for b in boxes) + 6, max(b[3] for b in boxes) + 6]
        w, h = round((box[2] - box[0]) * DINO_PX / FILMED), round((box[3] - box[1]) * DINO_PX / FILMED)
        rows = -(-len(shots) // ACROSS)
        sheet = Image.new("RGBA", (w * ACROSS, h * rows))
        for i, im in enumerate(shots):
            sheet.paste(im.crop(box).resize((w, h), Image.LANCZOS), (i % ACROSS * w, i // ACROSS * h))
        sheet.save(OUT / "run.webp", quality=80, method=6)
        for name in ("trees", "flowers"):
            im = Image.open(folder / f"{name}.png").convert("RGBA")
            im = im.resize((round(im.width * PLANT_PX / PLANT_FILMED), round(im.height * PLANT_PX / PLANT_FILMED)), Image.LANCZOS)
            if name == "trees":
                alpha = im.getchannel("A")
                im = Image.blend(im.convert("RGB"), Image.new("RGB", im.size, HAZE[0]), HAZE[1]).convert("RGBA")
                im.putalpha(alpha)
            im.save(OUT / f"{name}.webp", quality=80, method=6)
    facts = {"shots": len(shots), "across": ACROSS, "w": round((box[2] - box[0]) / FILMED, 3), "h": round((box[3] - box[1]) / FILMED, 3),
             "feet": round(FEET - (shots[0].height - box[3]) / FILMED, 3)}   # (meters: how big a picture is, and where the ground is in it)
    text = PAGE.read_text(encoding="utf-8")
    text = re.sub(r"const FILM = \{.*?\};", "const FILM = " + json.dumps(facts) + ";", text)
    PAGE.write_text(text, encoding="utf-8", newline="\n")
    print(facts)
    font = TTFont(HERE / "fonts" / "title.ttf")
    font.flavor = "woff2"
    font.save(OUT / "title.woff2")
    for p in sorted(OUT.iterdir()):
        print(p.name, p.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
