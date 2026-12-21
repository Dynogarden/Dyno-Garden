"""Makes the game's app icons from the owner's drawing of a happy teal blob.

    python godot/tools/make_icons.py

Writes godot/icon.png (the project icon: the window, the browser tab, and
the Home Screen icon on iPhones and iPads, which Godot's web export makes
from it) and the installed app's icons in godot/web_shell/icons/ (listed in
web_shell/manifest.webmanifest). Each is the blob standing on a little hill
under a blue sky, a full square (phones round the corners themselves).
"maskable" keeps the blob well inside the middle, since Android may cut the
icon to a circle or another shape.

A placeholder until the owner draws an icon: to use a drawing instead, save
it as a square PNG and point ART at it (or replace the files this writes).
Needs: pip install pillow
"""
import pathlib

from PIL import Image, ImageDraw

HERE = pathlib.Path(__file__).resolve().parent.parent          # godot/
ART = HERE.parent / "2dproto" / "assets" / "blob" / "happy" / "small"
OUT = HERE / "web_shell" / "icons"

SKY_TOP = (126, 200, 245)
SKY_BOTTOM = (205, 238, 255)
HILL = (139, 205, 104)
HILL_EDGE = (98, 168, 72)


def blob() -> Image.Image:
    """The owner's happy blob: back wing, body and front wing, trimmed."""
    layers = [Image.open(ART / f"{n}.png").convert("RGBA") for n in ("back_wing", "body", "front_wing")]
    pic = Image.new("RGBA", layers[0].size)
    for layer in layers:
        pic.alpha_composite(layer)
    return pic.crop(pic.getbbox())


def icon(size: int, dino_share: float) -> Image.Image:
    """A full-square icon with the blob taking `dino_share` of its height."""
    big = size * 2   # drawn at twice the size, then shrunk (smoother edges)
    im = Image.new("RGBA", (big, big))
    d = ImageDraw.Draw(im)
    for y in range(big):   # the sky, light toward the bottom
        t = y / big
        d.line([(0, y), (big, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(SKY_TOP, SKY_BOTTOM)))
    hill_top = big * (0.5 + dino_share * 0.42)
    d.ellipse([-big * 0.35, hill_top, big * 1.35, hill_top + big * 1.2], fill=HILL, outline=HILL_EDGE, width=max(2, big // 90))
    dino = blob()
    h = round(big * dino_share)
    w = round(dino.width * h / dino.height)
    dino = dino.resize((w, h), Image.LANCZOS)
    feet = hill_top + big * 0.06   # standing a little way into the hill
    im.alpha_composite(dino, (round((big - w) / 2), round(feet - h)))
    return im.resize((size, size), Image.LANCZOS).convert("RGB")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    icon(512, 0.62).save(HERE / "icon.png")
    icon(192, 0.62).save(OUT / "icon-192.png")
    icon(512, 0.62).save(OUT / "icon-512.png")
    icon(512, 0.46).save(OUT / "icon-maskable-512.png")
    print("Icons written:", HERE / "icon.png", "and", OUT)


if __name__ == "__main__":
    main()
