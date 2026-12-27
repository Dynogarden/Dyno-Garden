"""Makes the game's app icons from the 3D teal baby blob of the loading screen.

    python godot/tools/make_icons.py

Writes godot/icon.png (the project icon: the window, the browser tab, and
the Home Screen icon on iPhones and iPads, which Godot's web export makes
from it) and the installed app's icons in godot/web_shell/icons/ (listed in
web_shell/manifest.webmanifest). Each is the baby fluttering over a little
hill under a blue sky, like the loading screen: one pose of the film
tools/film_loading.gd makes (POSE). A full square (phones round the corners
themselves). "maskable" keeps the baby well inside the middle, since Android
may cut the icon to a circle or another shape. Run it again if the baby blob
changes.

To use a drawing instead, save it as a square PNG and replace the files this
writes. Optional argument: a folder with an already made film.
Needs: godot on the PATH, pip install pillow fonttools brotli
"""
import pathlib
import sys
import tempfile

from PIL import Image, ImageDraw

from make_loading import film

HERE = pathlib.Path(__file__).resolve().parent.parent          # godot/
POSE = "hop_05.png"
OUT = HERE / "web_shell" / "icons"

SKY_TOP = (111, 192, 242)       # (the loading screen's colors: web_shell/loading.js)
SKY_BOTTOM = (211, 240, 255)
HILL_TOP = (163, 220, 120)
HILL_BOTTOM = (127, 196, 93)
SHADE = (63, 125, 58, 100)


def fade(size: int, top: tuple, bottom: tuple, start: float, end: float) -> Image.Image:
    """A square going from one color to the other between two heights."""
    im = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(im)
    for y in range(size):
        t = min(1.0, max(0.0, (y - start) / (end - start)))
        d.line([(0, y), (size, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return im


def icon(dino: Image.Image, size: int, dino_share: float) -> Image.Image:
    """A full-square icon with the baby taking `dino_share` of its height."""
    big = size * 2   # drawn at twice the size, then shrunk (smoother edges)
    h = round(big * dino_share)
    w = round(dino.width * h / dino.height)
    top = round(big * 0.47 - h / 2)
    ground = top + h + big * dino_share * 0.17   # it's this far off the ground
    hill_top = ground - big * 0.09
    im = fade(big, SKY_TOP, SKY_BOTTOM, 0, hill_top)
    hill = Image.new("L", (big, big))
    ImageDraw.Draw(hill).ellipse([-big * 0.5, hill_top, big * 1.5, hill_top + big * 1.3], fill=255)
    im.paste(fade(big, HILL_TOP, HILL_BOTTOM, hill_top, big), (0, 0), hill)
    shade = Image.new("RGBA", (big, big))
    ImageDraw.Draw(shade).ellipse([big / 2 - w * 0.33, ground - h * 0.045, big / 2 + w * 0.33, ground + h * 0.045], fill=SHADE)
    im.alpha_composite(shade)
    im.alpha_composite(dino.resize((w, h), Image.LANCZOS), (round((big - w) / 2), top))
    return im.resize((size, size), Image.LANCZOS).convert("RGB")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        folder = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(tmp)
        if len(sys.argv) < 2:
            film(folder)
        dino = Image.open(folder / POSE).convert("RGBA")
    dino = dino.crop(dino.getbbox())
    icon(dino, 512, 0.68).save(HERE / "icon.png")
    icon(dino, 192, 0.68).save(OUT / "icon-192.png")
    icon(dino, 512, 0.68).save(OUT / "icon-512.png")
    icon(dino, 512, 0.5).save(OUT / "icon-maskable-512.png")
    print("Icons written:", HERE / "icon.png", "and", OUT)


if __name__ == "__main__":
    main()
