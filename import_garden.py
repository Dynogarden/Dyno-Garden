"""Turns your garden drawing into the game's scenery.

1. Save the garden as a PSD named "Garden ....psd" (e.g. "Garden draft.psd")
   in psd_inbox. Only the layers that are switched on are used, except the
   bare trees and loose fruit (see TREES below), which can stay hidden.
2. Run:   python3 import_garden.py

It cuts the drawing into pieces the game places on its own (assets/garden/):
the sky with its clouds, the hill (with the horizon line), the pond, the
stepping stones, a grass tuft, each tree with its fruit as separate pieces,
and each bush with its berry clusters as separate pieces (so fruit can
disappear as it's picked). It also writes assets/garden/garden.js, which
tells the game how big each piece is and where the fruit sits.
The PSD stays in psd_inbox (move it to psd_inbox/done yourself, or leave it
for the next run).
"""
import json, pathlib, sys

import numpy as np
from PIL import Image, ImageChops
from psd_tools import PSDImage
from scipy import ndimage

root = pathlib.Path(__file__).parent
out = root / "assets" / "garden"

SCALE = 0.5        # pieces are saved at half the drawing's size
MIN_ALPHA = 8      # paint fainter than this (out of 255) is dropped, like import_art.py

# Which layers make which piece. Top-level layer names, or "Group/Layer".
SKY = ["Layer 56", "Layer 72", "Layer 73"]            # sky, its bands, the clouds
HILL = ["Grass/Layer 47", "Grass/Layer 71"]           # the grass and the horizon line
HORIZON_THIN = 9   # px shaved off each side of the horizon line (it's ~60 px thick in the drawing); 0 keeps it as drawn
TUFT = "Grass/From selection"
POND = "Pond"                                         # the switched-on Pond group
STONES = "Stepping Stones"
# Each tree: its bare tree layer and its loose fruit layer (these can be hidden).
# Layers with the same name are told apart by order: the first "Tree" is the apple tree.
TREES = {"apple": ("Tree#1", "Apples"), "peach": ("Tree#2", "Peaches")}
# Each bush group: the leaves ("Layer 62", with "Layer 63" shading clipped to it),
# the berries' color, and the outline (whose small rings are the berry outlines).
BUSHES = {"blueberry": "Blueberry Bush", "raspberry": "Raspberry Bush"}
RING = 36          # how far (px) a berry cluster's outline reaches beyond its color


def find_psd():
    psds = sorted((root / "psd_inbox").glob("Garden*.psd"))
    if not psds:
        sys.exit('No "Garden ....psd" in psd_inbox.')
    return psds[-1]


def layers_by_path(psd):
    """Every layer by "Group/Name"; repeated names get #1, #2… (in stacking order)."""
    found, seen = {}, {}
    def walk(group, prefix):
        for layer in group:
            path = prefix + layer.name
            seen[path] = seen.get(path, 0) + 1
            found.setdefault(path, layer)                 # first one wins plain lookups
            found[f"{path}#{seen[path]}"] = layer
            if layer.is_group():
                walk(layer, path + "/")
    walk(psd, "")
    return found


def pixels(layer, size):
    """A layer as a full-canvas RGBA image (clipping not applied)."""
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    im = layer.topil()
    if im is None:
        return canvas
    canvas.alpha_composite(im.convert("RGBA"), (layer.left, layer.top))
    return canvas


def clean(im):
    a = im.getchannel("A").point(lambda v: v if v >= MIN_ALPHA else 0)
    im.putalpha(a)
    return im


def stack(images):
    base = images[0].copy()
    for im in images[1:]:
        base.alpha_composite(im)
    return base


def clip_to(im, base):
    """Clipping mask: im only shows where base is painted."""
    im = im.copy()
    im.putalpha(ImageChops.multiply(im.getchannel("A"), base.getchannel("A")))
    return im


def save(im, name, box=None):
    """Crops to box (or the painted area), halves it, saves it. Returns its box."""
    box = box or clean(im.copy()).getbbox()
    piece = clean(im.crop(box))
    w, h = round(piece.width * SCALE), round(piece.height * SCALE)
    piece.resize((w, h), Image.LANCZOS).save(out / f"{name}.png")
    return box, (w, h)


def blobs(im):
    """The separate painted shapes in a layer, biggest first: [(mask, box)]."""
    alpha = np.array(im.getchannel("A")) >= MIN_ALPHA
    labels, n = ndimage.label(alpha, structure=np.ones((3, 3)))
    shapes = []
    for i, sl in enumerate(ndimage.find_objects(labels), 1):
        mask = labels == i
        shapes.append((mask, (sl[1].start, sl[0].start, sl[1].stop, sl[0].stop), mask.sum()))
    shapes.sort(key=lambda s: -s[2])
    return [(m, b) for m, b, _ in shapes]


def only(im, mask):
    """im with everything outside mask cleared."""
    im = im.copy()
    a = np.array(im.getchannel("A"))
    a[~mask] = 0
    im.putalpha(Image.fromarray(a))
    return im


def union(boxes):
    return (min(b[0] for b in boxes), min(b[1] for b in boxes),
            max(b[2] for b in boxes), max(b[3] for b in boxes))


def inside(box, outer, pad=0):
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    return outer[0] - pad <= cx <= outer[2] + pad and outer[1] - pad <= cy <= outer[3] + pad


def piece_with_parts(name, body, parts):
    """Saves body + each part as separate images sharing body's frame, and
    returns where each part sits (in the saved, halved pixels)."""
    frame = union([clean(body.copy()).getbbox()] + [b for _, b in parts])
    _, (w, h) = save(body, name, frame)
    placed = []
    for i, (im, box) in enumerate(parts, 1):
        _, (pw, ph) = save(im, f"{name}_{i}", box)
        placed.append({"src": f"assets/garden/{name}_{i}.png",
                       "x": round((box[0] - frame[0]) * SCALE), "y": round((box[1] - frame[1]) * SCALE),
                       "w": pw, "h": ph})
    return {"src": f"assets/garden/{name}.png", "w": w, "h": h, "fruit": placed}


def main():
    path = find_psd()
    psd = PSDImage.open(path)
    size = psd.size
    layer = layers_by_path(psd)
    out.mkdir(parents=True, exist_ok=True)
    art = {}

    # Sky: everything down to the lowest point of the horizon line.
    horizon = pixels(layer["Grass/Layer 71"], size)
    hb = clean(horizon.copy()).getbbox()
    sky = stack([pixels(layer[n], size) for n in SKY])
    _, (w, h) = save(sky, "sky", (0, 0, size[0], hb[3]))
    art["sky"] = {"src": "assets/garden/sky.png", "w": w, "h": h}

    # Hill: from just above the horizon (leaves poking up) down to a bit below
    # its lowest point. Below that, the game fills in the grass color.
    line = pixels(layer[HILL[1]], size)
    if HORIZON_THIN:
        r = HORIZON_THIN
        disk = np.hypot(*np.mgrid[-r:r + 1, -r:r + 1]) <= r
        line.putalpha(Image.fromarray(ndimage.grey_erosion(np.array(line.getchannel("A")), footprint=disk)))
    hill = stack([pixels(layer[HILL[0]], size), line])
    top = clean(hill.copy()).getbbox()[1]
    _, (w, h) = save(hill, "hill", (0, top, size[0], hb[3] + 40))
    art["hill"] = {"src": "assets/garden/hill.png", "w": w, "h": h,
                   "dip": round((hb[3] - hb[1]) / (hb[3] + 40 - top), 3)}   # how far the edges drop, as a share of its height
    grass = pixels(layer["Grass/Layer 47"], size).getpixel((size[0] // 2, size[1] - 5))
    art["groundColor"] = "#%02x%02x%02x" % grass[:3]

    # Pond: the switched-on Pond group (water, swirl clipped to it, outline).
    pond_group = next(l for l in psd if l.name == POND and l.is_visible())
    parts = list(pond_group)
    water = pixels(parts[0], size)
    pond = stack([water, clip_to(pixels(parts[1], size), water), pixels(parts[2], size)])
    _, (w, h) = save(pond, "pond")
    art["pond"] = {"src": "assets/garden/pond.png", "w": w, "h": h}

    for name, source in (("stones", STONES), ("tuft", TUFT)):
        _, (w, h) = save(pixels(layer[source], size), name)
        art[name] = {"src": f"assets/garden/{name}.png", "w": w, "h": h}

    # Trees: a bare tree, plus each fruit (a separate painted shape) on its own.
    for fruit, (tree_name, fruit_name) in TREES.items():
        tree = pixels(layer[tree_name], size)
        loose = pixels(layer[fruit_name], size)
        parts = [(only(loose, m), b) for m, b in blobs(loose) if m.sum() > 500]
        parts.sort(key=lambda p: (p[1][1], p[1][0]))      # top to bottom
        art[fruit] = piece_with_parts(f"{fruit}_tree", tree, parts)

    # Bushes: leaves + outline, plus each berry cluster (its color and its
    # ring of outline) on its own.
    for fruit, group_name in BUSHES.items():
        g = {l.name: l for l in layer[group_name]}
        leaves = pixels(g["Layer 62"], size)
        shade = clip_to(pixels(g["Layer 63"], size), leaves)
        outline = pixels(g["Bush"], size)
        color = pixels(g["Berry Color"], size)
        # Berries close together (two berries per cluster) form one cluster.
        clusters = []
        for mask, box in blobs(color):
            if mask.sum() < 200:
                continue
            for c in clusters:
                if inside(box, c["box"], pad=60):
                    c["mask"] |= mask
                    c["box"] = union([c["box"], box])
                    break
            else:
                clusters.append({"mask": mask.copy(), "box": box})
        # Each cluster takes the outline right around it (its ring, even where
        # the ring touches the bush's edge); the bush keeps the rest.
        ink = np.array(outline.getchannel("A")) >= MIN_ALPHA
        rings = []
        for c in clusters:
            ring = ink & ndimage.binary_dilation(c["mask"], iterations=RING)
            rings.append(ring)
            c["mask"] = c["mask"] | ring
        taken = np.logical_or.reduce(rings) if rings else np.zeros_like(ink)
        bush = stack([leaves, shade, only(outline, ink & ~taken)])
        parts = []
        for c, ring in zip(clusters, rings):
            im = stack([only(color, c["mask"]), only(outline, ring)])
            ys, xs = np.nonzero(c["mask"])
            parts.append((im, (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)))
        parts.sort(key=lambda p: (p[1][1], p[1][0]))
        art[fruit] = piece_with_parts(f"{fruit}_bush", bush, parts)

    (out / "garden.js").write_text(
        "// Written by import_garden.py from " + path.name + ". Sizes are in the saved pictures' pixels.\n"
        "window.GARDEN_ART = " + json.dumps(art, indent=2) + ";\n")
    for key, value in art.items():
        if isinstance(value, dict) and "fruit" in value:
            print(f"  {key}: {len(value['fruit'])} pieces of fruit")
    print(f"Garden art written to {out.relative_to(root)}/ from {path.name}.")


if __name__ == "__main__":
    main()
