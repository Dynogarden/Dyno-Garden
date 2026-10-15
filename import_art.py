"""Turns your Procreate/Photoshop files into game art.

1. Export each pose from Procreate as a PSD and put it in the psd_inbox folder
   next to the game. Name it like the ones you've made so far:
       blob_teal_wag.psd                (nub wings)
       blob_teal_wag_small_wings.psd    (small / medium / big wings)
       triceratops_teal_run_big_wings.psd
       bramble_happy.psd                (rivals have one wing size)
   Only the layers that are switched on are used. Stack them back wing,
   body (any number of layers), front wing, from bottom to top. If you put
   the wings in groups named "Back Wing" and "Front Wing", those are used as
   the wings and everything else is the body, whatever the stacking.
2. Run:   python import_art.py
   (the first time, install its helpers with: pip install psd-tools pillow)

It writes the layers into assets/<species>/<pose>/<wing size>/, lists every
pose it finds in assets/manifest.js (so the game uses new poses on its own),
and refreshes assets/offline_art.js for opening the game from disk.
Imported PSDs move to psd_inbox/done so they aren't imported twice.
"""
import base64, json, pathlib, re, shutil, sys

root = pathlib.Path(__file__).parent
inbox = root / "psd_inbox"
assets = root / "assets"

# Every piece of art is cropped from the same part of the 1808 x 1558 canvas
# and shrunk by half, so all layers from all files line up.
CROP = (183, 26, 1737, 1554)
SIZE = (777, 764)
# Paint fainter than this (out of 255; 8 is about 3%) is dropped. You can't see
# it, but leftovers from a soft eraser can add up to a ghostly shape in the game.
MIN_ALPHA = 8
# Per-species nudge (x, y in canvas pixels) before trimming, for art drawn a
# little off-center. (Every pose of a species gets the same nudge, so they
# still line up.)
SHIFT = {}
# Per-species window, for art too wide for CROP: (left, top, right, bottom) on
# the canvas, keeping the same shape as CROP (it's shrunk to SIZE). Flyno spans
# x 154–1794 across its poses (the bonk mark on the left, the tail on the
# right), so its window is wider; the feet stay on the same ground line. Its
# art comes out ~7% smaller, which the game makes up with its displayScale.
CROPS = {"flyno": (140, -86, 1808, 1554)}
# Species whose wings aren't in "Back Wing"/"Front Wing" groups but are the
# bottom (back) and top (front) layers.
WINGS_ARE_FIRST_AND_LAST = {"flyno"}
STAGES = ["nub", "small", "medium", "big"]


def parse_name(stem):
    """blob_teal_run_small_wings -> ("blob", "run", "small")"""
    words = stem.lower().split("_")
    species = words.pop(0)
    if words and words[0] == "teal":           # the base color isn't part of the name
        words.pop(0)
    stage = "nub"
    if len(words) >= 2 and words[-1] == "wings" and words[-2] in STAGES:
        stage = words[-2]
        words = words[:-2]
    pose = "_".join(words) or "normal"
    return species, pose, stage


def import_psd(path):
    from psd_tools import PSDImage
    from PIL import Image, ImageChops

    psd = PSDImage.open(path)
    if psd.size != (1808, 1558):
        print(f"  ! {path.name}: canvas is {psd.size[0]} x {psd.size[1]}, expected 1808 x 1558. Skipped.")
        return False

    WING_GROUPS = {"back wing": "back_wing", "front wing": "front_wing"}
    layers = []   # (name, image, which wing group it's in, or None)
    def walk(group, wing=None):
        # Clipping masks (like Procreate's "Clipping Mask"): a clipped layer only
        # shows where the layer it's clipped to (the nearest unclipped one below) has paint.
        base = None            # that layer's see-through-ness (alpha)
        base_hidden = False
        for layer in group:
            if not layer.clipping:
                base, base_hidden = None, not layer.is_visible()
            if not layer.is_visible():
                continue
            if layer.is_group():
                walk(layer, WING_GROUPS.get(layer.name.strip().lower(), wing))
                continue
            if layer.clipping and base_hidden:
                continue           # clipped to a hidden layer: hidden too
            img = layer.topil()
            if img is None or img.getbbox() is None:
                if not layer.clipping:
                    base = Image.new("L", psd.size, 0)
                continue
            full = Image.new("RGBA", psd.size, (0, 0, 0, 0))
            full.paste(img.convert("RGBA"), (layer.left, layer.top))
            full.putalpha(full.getchannel("A").point(lambda a: 0 if a < MIN_ALPHA else a))
            if layer.clipping and base is not None:
                full.putalpha(ImageChops.multiply(full.getchannel("A"), base))
            elif not layer.clipping:
                base = full.getchannel("A")
            if layer.opacity < 255:
                alpha = full.getchannel("A").point(lambda a: a * layer.opacity // 255)
                full.putalpha(alpha)
            layers.append((layer.name, full, wing))
    walk(psd)
    if len(layers) < 3:
        print(f"  ! {path.name}: needs at least 3 visible layers (back wing, body, front wing). Skipped.")
        return False

    top_groups = [l.name for l in psd if l.is_visible() and l.is_group()
                  and l.name.strip().lower() not in WING_GROUPS]
    if len(top_groups) > 1:
        print(f"  ! {path.name}: more than one group is switched on ({', '.join(top_groups)}). "
              "Imported anyway; check it looks right.")

    def merge(images):
        out = images[0].copy()
        for im in images[1:]:
            out.alpha_composite(im)
        return out

    species = parse_name(path.stem)[0]
    in_group = {part: [im for _, im, wing in layers if wing == part] for part in WING_GROUPS.values()}
    if not all(in_group.values()) and species in WINGS_ARE_FIRST_AND_LAST:
        # Bottom layer is the back wing, top layer the front wing, the rest the body.
        parts = {
            "back_wing": layers[0][1],
            "body": merge([im for _, im, _ in layers[1:-1]]),
            "front_wing": layers[-1][1],
        }
    elif all(in_group.values()):
        # Wings in "Back Wing" / "Front Wing" groups: those are the wings, the rest is the body.
        parts = {
            "back_wing": merge(in_group["back_wing"]),
            "body": merge([im for _, im, wing in layers if wing is None]),
            "front_wing": merge(in_group["front_wing"]),
        }
    else:
        # The body is the biggest layer; everything below it is the back wing and
        # everything above it the front wing (plus body details like blush, merged in).
        sizes = [sum(im.getchannel("A").histogram()[41:]) for _, im, _ in layers]
        body_i = sizes.index(max(sizes))
        if body_i == 0 or body_i == len(layers) - 1:
            print(f"  ! {path.name}: couldn't find wings on both sides of the body. Skipped.")
            return False
        parts = {
            "back_wing": merge([im for _, im, _ in layers[:body_i]]),
            "body": merge([im for _, im, _ in layers[body_i:-1]]),
            "front_wing": layers[-1][1],
        }
    species, pose, stage = parse_name(path.stem)
    dx, dy = SHIFT.get(species, (0, 0))
    if dx or dy:
        for name in parts:
            moved = Image.new("RGBA", psd.size, (0, 0, 0, 0))
            moved.paste(parts[name], (dx, dy))
            parts[name] = moved
    out_dir = assets / species / pose / stage
    out_dir.mkdir(parents=True, exist_ok=True)
    window = CROPS.get(species, CROP)
    for name, im in parts.items():
        im.crop(window).resize(SIZE, Image.LANCZOS).save(out_dir / f"{name}.png", optimize=True)
    print(f"  + {path.name} -> assets/{species}/{pose}/{stage}/")
    return True


def write_manifest():
    manifest = {}
    for species_dir in sorted(p for p in assets.iterdir() if p.is_dir()):
        poses = {}
        for pose_dir in sorted(p for p in species_dir.iterdir() if p.is_dir()):
            stages = [s for s in STAGES if all((pose_dir / s / f"{n}.png").exists()
                                               for n in ("back_wing", "body", "front_wing"))]
            if stages:
                poses[pose_dir.name] = stages
        if poses:
            manifest[species_dir.name] = poses
    (assets / "manifest.js").write_text(
        "// Made by import_art.py: every pose and wing size in the assets folder.\n"
        "window.ART_MANIFEST = " + json.dumps(manifest, indent=1) + ";\n")
    for species, poses in manifest.items():
        print(f"  {species}: " + ", ".join(f"{p} ({len(s)} wing size{'s' if len(s) > 1 else ''})" for p, s in poses.items()))


def write_offline_art():
    art = {}
    for png in sorted(assets.rglob("*.png")):
        art[png.relative_to(root).as_posix()] = "data:image/png;base64," + base64.b64encode(png.read_bytes()).decode()
    (assets / "offline_art.js").write_text(
        "// Made by import_art.py. Used only when the game is opened from disk.\n"
        "window.OFFLINE_ART = " + json.dumps(art, indent=0) + ";\n")


if __name__ == "__main__":
    inbox.mkdir(exist_ok=True)
    # Garden drawings are for import_garden.py, not dino art.
    psds = sorted(p for p in inbox.glob("*.psd") if not p.name.lower().startswith("garden"))
    if psds:
        print(f"Importing {len(psds)} file(s):")
        done = inbox / "done"
        done.mkdir(exist_ok=True)
        for psd in psds:
            if import_psd(psd):
                shutil.move(str(psd), done / psd.name)
    else:
        print("No PSDs in psd_inbox; refreshing the art lists only.")
    print("Poses in the game:")
    write_manifest()
    write_offline_art()
    print("Done. Reload the game to see the new art.")
