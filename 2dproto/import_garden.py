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
A tree with a "<name> Empty" group (switched on or not) uses that as the tree
under its fruit (shaded for no fruit).

If the drawing has a "Stat Card" group it also cuts out the game's UI
(assets/ui/, listed in assets/ui/ui_art.js; see cut_ui): the stat card's
pieces, the petting hand, and the heart a dino's tail tip turns into.
"""
import json, pathlib, shutil, sys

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


# ---- The UI (stat card, petting hand, heart tail) ----
UI = root / "assets" / "ui"
UI_SCALE = 0.75                    # UI pictures are saved at 3/4 of the drawing's size (crisp on sharp screens)
CARD = "Stat Card"                 # the stat card group, and inside it:
CARD_BG = "Card"                   #   the card itself (fill + outline)
NEEDS = {"affection": ("Affection Meter", "Heart Fill", "Heart Icon"),   # need: group, fill, outline
         "rest": ("Sleep Meter", "Sleep Fill", "Sleep Icon"),
         "fullness": ("Hunger Meter", "Hunger Fill", "Hunger Icon")}
STAT_BARS = {"swim": "Swim Bar", "fly": "Fly Bar", "run": "Run Bar", "power": "Power Bar", "stamina": "Stamina Bar"}
BAR_FILL, BAR_FRAME = "From selection", "Layer 106"
LABELS = "Stats With Example Levels"   # the stat names (with example "Lv N" to their right)
VALUES = "Example Stats"               # the example numbers above each bar (where the numbers go)
LV_FROM = 2770                         # in LABELS, anything right of this x is the "Lv N" lettering
LV_ROW = "fly"                         # the row whose "Lv" is used for every level
EXP_FRAME, EXP_FILL = "EXP Boxes Empty", "Exp Box Fill"
DIGITS = "Numbers"                     # one layer per digit, named 0-9
NAME = "Dino Name"                     # where the name goes
HAND = ("Hand Cursor", "Petting")      # the petting hand (group, layer)
HAND_WIDTH, CURSOR_WIDTH = 150, 40     # px: the patting hand, and the mouse pointer over a dino
HEART_TAIL = "Layer 85"                # the heart a tail tip turns into while being petted
HEART_DINO = "No Expression Dino"      # the triceratops it's drawn on (to size the heart for the game's art)


def child(group, *path):
    for l in group:
        if l.name == path[0]:
            return l if len(path) == 1 else child(l, *path[1:])
    sys.exit(f"Couldn't find {'/'.join(path)} in {group.name}")


def pieces(im, min_size=20):
    """[(mask, box)] of each separate painted shape, left to right."""
    alpha = np.array(im.getchannel("A")) >= 60
    labels, n = ndimage.label(alpha, structure=np.ones((3, 3)))
    found = []
    for i, sl in enumerate(ndimage.find_objects(labels), 1):
        mask = labels == i
        if mask[sl].sum() >= min_size:
            found.append((mask, (sl[1].start, sl[0].start, sl[1].stop, sl[0].stop)))
    return sorted(found, key=lambda p: p[1][0])


def biggest(im):
    """Just the biggest shape (drops stray specks)."""
    return only(im, max(pieces(im), key=lambda p: p[0].sum())[0])


def cut_ui(psd, top, size):
    cardg = top[CARD]
    (UI / "card").mkdir(parents=True, exist_ok=True)
    for old in (UI / "card").glob("*.png"):
        old.unlink()
    bg = render([child(cardg, CARD_BG)], size)
    cb = box_of(bg)
    # Patch little gaps in the card's fill (erased around old example numbers) with the fill.
    px = np.array(bg)
    gaps, n = ndimage.label(px[..., 3] < px[..., 3][cb[1]:cb[3], cb[0]:cb[2]].max() * .3)
    fill = px[(cb[1] + cb[3]) // 2, (cb[0] + cb[2]) // 2].copy()
    for i, sl in enumerate(ndimage.find_objects(gaps), 1):
        if (gaps[sl] == i).sum() < 2000 and sl[0].start > cb[1] and sl[1].start > cb[0]:
            px[ndimage.binary_dilation(gaps == i, iterations=3)] = fill   # (and its soft edge)
    bg = Image.fromarray(px)
    cw, ch = cb[2] - cb[0], cb[3] - cb[1]

    def place(box):
        """A box in % of the card (x, y, w, h)."""
        return {"x": round((box[0] - cb[0]) / cw * 100, 2), "y": round((box[1] - cb[1]) / ch * 100, 2),
                "w": round((box[2] - box[0]) / cw * 100, 2), "h": round((box[3] - box[1]) / ch * 100, 2)}

    def keep(im, name, box=None):
        box = box or box_of(im)
        piece = clean(im.crop(box))
        piece.resize((max(1, round(piece.width * UI_SCALE)), max(1, round(piece.height * UI_SCALE))),
                     Image.LANCZOS).save(UI / "card" / f"{name}.png", optimize=True)
        return {"src": f"assets/ui/card/{name}.png", **place(box)}

    card = {"card": keep(bg, "card", cb), "aspect": round(cw / ch, 4)}
    card["name"] = place(box_of(pixels(child(cardg, NAME), size)))
    card["needs"] = {}
    for need, (group, fill, icon) in NEEDS.items():
        card["needs"][need] = {"fill": keep(pixels(child(cardg, "Need Meters", group, fill), size), f"{need}_fill"),
                               "icon": keep(pixels(child(cardg, "Need Meters", group, icon), size), f"{need}_icon")}
    card["digits"] = {}
    for l in child(cardg, DIGITS):
        if l.name.strip().isdigit() and l.name.strip() not in card["digits"]:
            im = pixels(l, size)
            b = box_of(im)
            card["digits"][l.name.strip()] = {"src": keep(im, "digit_" + l.name.strip())["src"],
                                              "aspect": round((b[2] - b[0]) / (b[3] - b[1]), 3)}
    missing = [str(n) for n in range(10) if str(n) not in card["digits"]]
    if missing:
        sys.exit("Missing digit layers: " + ", ".join(missing))

    # Each stat's row: its name, where the number and level go, its bar and its exp boxes.
    labels = pixels(child(cardg, "Stats", LABELS), size)
    values = pixels(child(cardg, "Stats", VALUES), size)
    exp_frames = pixels(child(cardg, "Exp Bar", EXP_FRAME), size)
    bars = {stat: box_of(pixels(child(cardg, g, BAR_FRAME), size)) for stat, g in STAT_BARS.items()}
    def row_of(box):
        mid = (box[1] + box[3]) / 2
        return min(bars, key=lambda s: abs((bars[s][1] + bars[s][3]) / 2 - mid))
    label_parts, value_parts, frame_parts = {}, {}, {}
    for mask, box in pieces(labels):
        label_parts.setdefault(row_of(box), []).append((mask, box))
    for mask, box in pieces(values):
        value_parts.setdefault(min(bars, key=lambda s: abs(bars[s][1] - box[3])), []).append(box)
    for mask, box in pieces(exp_frames, 400):
        frame_parts[min(bars, key=lambda s: abs(bars[s][3] - box[1]))] = (mask, box)
    card["rows"] = {}
    for stat, group in STAT_BARS.items():
        word = [p for p in label_parts[stat] if p[1][0] < LV_FROM]
        lv = [p for p in label_parts[stat] if p[1][0] >= LV_FROM]
        word_mask = np.logical_or.reduce([m for m, _ in word])
        # An "Lv" drawn touching the word (Swim's L): drop what hangs below the
        # word's first letter near the Lv.
        first = max(word, key=lambda p: p[0].sum())[1]
        word_mask[first[3] - 6:, LV_FROM - 14:] = False
        fmask, fbox = frame_parts[stat]
        holes = ndimage.binary_fill_holes(fmask) & ~fmask
        hl, n = ndimage.label(holes)
        cells = sorted(((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop) for sl in ndimage.find_objects(hl)
                        if (hl[sl] > 0).sum() > 20), key=lambda b: b[0])
        if len(cells) != 8:
            print(f"  ! {stat}: found {len(cells)} exp boxes (expected 8)")
        fw, fh = fbox[2] - fbox[0], fbox[3] - fbox[1]
        card["rows"][stat] = {
            "label": keep(only(labels, word_mask), "label_" + stat, union([b for _, b in word])),
            "level": place(union([b for _, b in lv])),
            "value": place(union(value_parts[stat])),
            "barFill": keep(biggest(pixels(child(cardg, group, BAR_FILL), size)), f"bar_{stat}_fill"),
            "barFrame": keep(biggest(pixels(child(cardg, group, BAR_FRAME), size)), f"bar_{stat}_frame"),
            "exp": keep(only(exp_frames, fmask), f"exp_{stat}", fbox),
            "cells": [{"x": round((c[0] - fbox[0]) / fw * 100, 2), "y": round((c[1] - fbox[1]) / fh * 100, 2),
                       "w": round((c[2] - c[0]) / fw * 100, 2), "h": round((c[3] - c[1]) / fh * 100, 2)} for c in cells],
        }
    # "Lv": the L and v from one row (left of its number), as tall as they sit in the level's box
    lv = sorted([p for p in label_parts[LV_ROW] if p[1][0] >= LV_FROM], key=lambda p: p[1][0])[:2]
    lv_box = union([b for _, b in lv])
    level_box = union([b for _, b in label_parts[LV_ROW] if b[0] >= LV_FROM])
    card["lv"] = {"src": keep(only(labels, lv[0][0] | lv[1][0]), "lv", lv_box)["src"],
                  "aspect": round((lv_box[2] - lv_box[0]) / (lv_box[3] - lv_box[1]), 3),
                  "height": round((lv_box[3] - lv_box[1]) / (level_box[3] - level_box[1]), 3)}
    # One pink exp fill (a middling one), dropped into each filled box
    fills = pieces(pixels(child(cardg, "Exp Bar", EXP_FILL), size))
    singles = sorted(fills, key=lambda p: p[0].sum())
    mask, box = singles[len(singles) // 3]
    card["expFill"] = keep(only(pixels(child(cardg, "Exp Bar", EXP_FILL), size), mask), "exp_fill", box)["src"]

    # The petting hand, big (patting) and small (the pointer over a dino)
    hand_im = pixels(child(top[HAND[0]], HAND[1]), size)
    hb = box_of(hand_im)
    hand = clean(hand_im.crop(hb))
    for name, width in (("hand", HAND_WIDTH), ("hand_cursor", CURSOR_WIDTH)):
        hand.resize((width, round(hand.height * width / hand.width)), Image.LANCZOS).save(UI / f"{name}.png", optimize=True)
    # The heart tail, at the game's dino art size (measured against the triceratops it's drawn on)
    # (its light fill is painted on the dino's layer: take what's inside the outline too)
    outline = pixels(top[HEART_TAIL], size)
    inside = ndimage.binary_fill_holes(np.array(outline.getchannel("A")) >= 60)
    heart_im = only(render([top[HEART_DINO], top[HEART_TAIL]], size), inside | (np.array(outline.getchannel("A")) > 0))
    heart = clean(heart_im.crop(box_of(heart_im)))
    trike = Image.open(root / "assets" / "triceratops" / "normal" / "nub" / "body.png").getchannel("A")
    tb = trike.point(lambda v: 255 if v > 128 else 0).getbbox()
    db = box_of(pixels(top[HEART_DINO], size))
    k = (tb[2] - tb[0]) / (db[2] - db[0])
    heart.resize((round(heart.width * k), round(heart.height * k)), Image.LANCZOS).save(UI / "heart_tail.png", optimize=True)

    (UI / "ui_art.js").write_text(
        "// Written by import_garden.py from the UI drawing. Card pieces are placed in %\n"
        "// of the card (x, y, w, h); see the stat card in the game.\n"
        "window.UI_ART = " + json.dumps({"card": card, "hand": "assets/ui/hand.png",
                                         "cursor": "assets/ui/hand_cursor.png",
                                         "heartTail": "assets/ui/heart_tail.png"}, indent=1) + ";\n")
    print(f"  UI: stat card ({len(card['rows'])} stats), hand, heart tail -> {UI.relative_to(root)}/")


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
        empty = next((l for l in psd if l.name == group + " Empty" and l.is_group()), None)
        if empty is not None:                      # drawn shaded for no fruit: the tree under the fruit
            empty.visible = True
            body = render(list(empty), size)
        else:
            body = render(layers, size, skip={fruit_layer})
        fruit = render([l for l in layers if l.name == fruit_layer], size)
        art[key] = with_fruit(f"{key}_tree", body, fruit)

    for key, group in BUSHES.items():
        layers = list(top[group])
        body = render(layers, size, skip=set(BERRY_LAYERS))
        berries = render([l for l in layers if l.name in BERRY_LAYERS], size)
        art[key] = with_fruit(f"{key}_bush", body, berries)

    if CARD in top:
        cut_ui(psd, top, size)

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
