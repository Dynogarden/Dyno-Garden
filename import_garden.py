"""Turns your garden drawing into the game's scenery.

1. Save the garden as a PSD in psd_inbox named "Garden ....psd" (or pass its
   path: python3 import_garden.py "psd_inbox/UI_Draft.psd").
   Only switched-on layers are used.
2. Run:   python3 import_garden.py

The game lays the garden out exactly as drawn (one scale for everything), so
pieces that overlap in the drawing (the raspberry bush framing the pond) stay
lined up. It cuts the drawing into (assets/garden/):
  sky        the SKY group, as one picture (the back)
  clouds     the CLOUDS group, each cloud on its own (the game drifts them across the sky)
  land       the groups in LAND (hills, grass, fence) as one picture, in front of the clouds
  pond       the "Pond" group; its water is the WATER layer (where dinos paddle)
  planks     the "Planks" group (the path; dinos walk over it)
  each tree  its group without its fruit layer, plus each fruit on its own
  each bush  its group without its berries, plus each berry cluster on its own
and writes assets/garden/garden.js: where each piece sits in the drawing and
where its fruit hang (in the drawing's pixels; the pictures are saved at half size).
"""
import json, pathlib, sys

import numpy as np
from PIL import Image, ImageChops
from psd_tools import PSDImage
from scipy import ndimage

root = pathlib.Path(__file__).parent
out = root / "assets" / "garden"

SCALE = 0.5        # pictures are saved at half the drawing's size
MIN_ALPHA = 8      # paint fainter than this (out of 255) is dropped, like import_art.py

# Which groups make which piece (top-level, switched-on groups and layers).
SKY = "Sky"
CLOUDS = "Clouds"
LAND = ["Hills", "Grass", "Fence"]
POND = "Pond"
WATER = "Layer 93"                 # the pond's water layer
FLAT = {"planks": "Planks"}        # lie on the ground: dinos always walk over them
TREES = {"apple": ("Apple Tree", "Apples"), "peach": ("Peach Tree", "Peaches")}   # group, fruit layer
BUSHES = {"blueberry": "Blueberry Bush", "raspberry": "Raspberry Bush"}
BERRY_LAYERS = ["Berry Color", "Berry Lines"]   # a bush's berries (the rest is the bush)
GRASS = "Grass"                    # dinos walk no further back than where this covers the whole width
GRASS_FULL = 0.97                  # …(this share of it)


def find_psd():
    if len(sys.argv) > 1:
        return pathlib.Path(sys.argv[1])
    psds = sorted((root / "psd_inbox").glob("Garden*.psd"), key=lambda p: p.stat().st_mtime)
    if not psds:
        sys.exit("No Garden*.psd in psd_inbox (or pass the PSD's path).")
    return psds[-1]


def pixels(layer, size):
    """A layer as a full-canvas RGBA image, with its opacity."""
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    im = layer.topil()
    if im is not None:
        canvas.alpha_composite(im.convert("RGBA"), (layer.left, layer.top))
    if layer.opacity < 255:
        canvas.putalpha(canvas.getchannel("A").point(lambda v: v * layer.opacity // 255))
    return canvas


def render(layers, size, skip=()):
    """Stacks layers (bottom to top) the way the PSD does: opacity, clipping
    masks (a clipped layer only shows over the layer below it), nested groups."""
    out_im = Image.new("RGBA", size, (0, 0, 0, 0))
    base = None
    for layer in layers:
        if not layer.is_visible() or layer.name in skip:
            continue
        if layer.blend_mode.name not in ("NORMAL", "PASS_THROUGH"):
            print(f"  ! {layer.name}: blend mode {layer.blend_mode.name} is drawn as normal")
        im = render(list(layer), size) if layer.is_group() else pixels(layer, size)
        if layer.clipping and base is not None:
            im.putalpha(ImageChops.multiply(im.getchannel("A"), base))
        else:
            base = im.getchannel("A")
        out_im.alpha_composite(im)
    return out_im


def clean(im):
    im.putalpha(im.getchannel("A").point(lambda v: v if v >= MIN_ALPHA else 0))
    return im


def box_of(im):
    return clean(im.copy()).getbbox()


def save(im, name, box):
    """Saves the box of a full-canvas image at half size. Returns its place in the drawing."""
    piece = clean(im.crop(box))
    piece.resize((max(1, round(piece.width * SCALE)), max(1, round(piece.height * SCALE))),
                 Image.LANCZOS).save(out / f"{name}.png", optimize=True)
    return {"src": f"assets/garden/{name}.png", "x": box[0], "y": box[1], "w": box[2] - box[0], "h": box[3] - box[1]}


def union(boxes):
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def shapes(im, min_size=150):
    """The separate painted shapes in an image: [(mask, box)], biggest first."""
    alpha = np.array(im.getchannel("A")) >= 40
    labels, n = ndimage.label(alpha, structure=np.ones((3, 3)))
    found = []
    for i, sl in enumerate(ndimage.find_objects(labels), 1):
        mask = labels[sl] == i
        if mask.sum() >= min_size:
            full = np.zeros(alpha.shape, bool)
            full[sl] = mask
            found.append((full, (sl[1].start, sl[0].start, sl[1].stop, sl[0].stop), mask.sum()))
    found.sort(key=lambda s: -s[2])
    return [(m, b) for m, b, _ in found]


def only(im, mask):
    im = im.copy()
    a = np.array(im.getchannel("A"))
    a[~mask] = 0
    im.putalpha(Image.fromarray(a))
    return im


def near(a, b, pad):
    return not (a[2] + pad < b[0] or b[2] + pad < a[0] or a[3] + pad < b[1] or b[3] + pad < a[1])


def clusters(im, pad=4):
    """Groups shapes that touch (a fruit and its outline, berries drawn overlapping)."""
    groups = [{"mask": m, "box": b} for m, b in shapes(im)]
    merged = True
    while merged:
        merged = False
        for i in range(len(groups)):
            for j in range(i + 1, len(groups)):
                if near(groups[i]["box"], groups[j]["box"], pad):
                    groups[i]["mask"] = groups[i]["mask"] | groups[j]["mask"]
                    groups[i]["box"] = union([groups[i]["box"], groups[j]["box"]])
                    del groups[j]
                    merged = True
                    break
            if merged:
                break
    # Two fruit drawn touching (a leaf overlapping the next peach) come out as
    # one shape twice the usual size: split it where it's thinnest.
    sizes = sorted(g["mask"].sum() for g in groups)
    usual = sizes[len(sizes) // 2] if sizes else 0
    for g in list(groups):
        if usual and g["mask"].sum() > 1.6 * usual:
            parts = split(g["mask"])
            if len(parts) > 1:
                groups.remove(g)
                groups += [{"mask": m, "box": bbox(m)} for m in parts]
    groups.sort(key=lambda g: (g["box"][1], g["box"][0]))   # top to bottom
    return groups


def bbox(mask):
    ys, xs = np.nonzero(mask)
    return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def split(mask, most=25):
    """Shrinks a shape until it falls apart into big pieces, then gives every
    pixel back to the nearest piece."""
    for n in range(1, most):
        core = ndimage.binary_erosion(mask, iterations=n)
        labels, count = ndimage.label(core)
        big = [i for i in range(1, count + 1) if (labels == i).sum() > 0.2 * core.sum()]
        if len(big) > 1:
            seeds = np.isin(labels, big) * labels
            _, (iy, ix) = ndimage.distance_transform_edt(seeds == 0, return_indices=True)
            owner = seeds[iy, ix]
            return [mask & (owner == i) for i in big]
    return [mask]


def with_fruit(name, body, fruit_im):
    """Saves a tree or bush and each of its fruit (positions relative to it)."""
    groups = clusters(fruit_im)
    frame = union([box_of(body)] + [g["box"] for g in groups])
    piece = save(body, name, frame)
    piece["fruit"] = []
    for i, g in enumerate(groups, 1):
        f = save(only(fruit_im, g["mask"]), f"{name}_{i}", g["box"])
        f["x"] -= frame[0]
        f["y"] -= frame[1]
        piece["fruit"].append(f)
    return piece


def main():
    path = find_psd()
    psd = PSDImage.open(path)
    size = psd.size
    top = {l.name: l for l in psd if l.is_visible()}     # the switched-on top-level layers and groups
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("*.png"):
        old.unlink()
    art = {}

    sky = render([top[SKY]], size)
    art["sky"] = save(sky, "sky", (0, 0) + size)
    sky_top = sky.getpixel((size[0] // 2, 2))
    clouds = render([top[CLOUDS]], size) if CLOUDS in top else None
    art["clouds"] = [save(only(clouds, g["mask"]), f"cloud_{i}", g["box"])
                     for i, g in enumerate(clusters(clouds), 1)] if clouds else []
    land = render([top[n] for n in LAND if n in top], size)
    art["land"] = save(land, "land", (0, 0) + size)
    grass = render([top[GRASS]], size)
    grass_bottom = grass.getpixel((size[0] // 2, size[1] - 3))
    # How far back dinos may walk: the first row where the grass spans (nearly) the whole width.
    covered = (np.array(grass.getchannel("A")) >= 128).mean(axis=1)
    back_row = int(np.argmax(covered >= GRASS_FULL))
    art["scene"] = {"w": size[0], "h": size[1], "backRowY": back_row,
                    "skyTop": "#%02x%02x%02x" % sky_top[:3], "grassColor": "#%02x%02x%02x" % grass_bottom[:3]}

    pond_layers = list(top[POND])
    pond = render(pond_layers, size)
    art["pond"] = save(pond, "pond", box_of(pond))
    water = next(l for l in pond_layers if l.name == WATER)
    wb = box_of(pixels(water, size))
    art["pond"]["water"] = {"x": wb[0], "y": wb[1], "w": wb[2] - wb[0], "h": wb[3] - wb[1]}

    for key, group in FLAT.items():
        im = render([top[group]], size)
        art[key] = save(im, key, box_of(im))

    for key, (group, fruit_layer) in TREES.items():
        layers = list(top[group])
        body = render(layers, size, skip={fruit_layer})
        fruit = render([l for l in layers if l.name == fruit_layer], size)
        art[key] = with_fruit(f"{key}_tree", body, fruit)

    for key, group in BUSHES.items():
        layers = list(top[group])
        body = render(layers, size, skip=set(BERRY_LAYERS))
        berries = render([l for l in layers if l.name in BERRY_LAYERS], size)
        art[key] = with_fruit(f"{key}_bush", body, berries)

    (out / "garden.js").write_text(
        "// Written by import_garden.py from " + path.name + ". Positions and sizes are in the\n"
        "// drawing's pixels (scene.w x scene.h); the pictures are saved at half size.\n"
        "window.GARDEN_ART = " + json.dumps(art, indent=1) + ";\n")
    for key in list(TREES) + list(BUSHES):
        print(f"  {key}: {len(art[key]['fruit'])} pieces of fruit")
    print(f"  {len(art['clouds'])} clouds")
    print(f"  dinos walk back to y {back_row} of {size[1]}")
    print(f"Garden art written to {out.relative_to(root)}/ from {path.name}.")


if __name__ == "__main__":
    main()
