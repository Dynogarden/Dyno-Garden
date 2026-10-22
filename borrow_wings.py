"""Gives a species another species' wings (for now: Flyno wears the blob's Big Wings).

    python3 borrow_wings.py        (then python3 import_art.py, to refresh the lists)

For each of the species' poses, the donor's wings (same pose, or BORROW's
fallback) are scaled to the species' body (by height) and moved so they join
the body where the species' own front wing did (plus NUDGE): the front wing
over the body, the back wing behind it. The species' own wings are kept in
art_originals/<species>/<pose>/ the first time, and the spot is always worked
out from those, so running this again gives the same result. Importing new
wing art for the species (its PSDs) replaces this; delete its folder in
art_originals then, so a later run uses the new wings' spot.
"""
import pathlib, shutil
import numpy as np
from PIL import Image

root = pathlib.Path(__file__).parent
assets, originals = root / "assets", root / "art_originals"
BORROW = {"flyno": {"from": "blob", "stage": "big", "poses": {"stamina": "run", "stamina_run": "run"},
                    "NUDGE": (35, 10),    # px (in the 777 x 764 art): a little further back and down
                    "SIZE": .9}}          # × the donor's wings (scaled to the body); they shrink toward where they join


def solid(im):
    return np.array(im.getchannel("A")) > 100


def joint(body, wing):
    """Where a wing meets the body: the middle of their overlap (or the wing's lowest part)."""
    w, b = solid(wing), solid(body)
    both = w & b
    if both.sum() < 30:
        ys, xs = np.nonzero(w)
        low = ys >= np.percentile(ys, 85)
        return xs[low].mean(), ys[low].mean()
    ys, xs = np.nonzero(both)
    return xs.mean(), ys.mean()


def height(im):
    rows = np.nonzero(solid(im).any(1))[0]
    return rows.max() - rows.min()


def moved(img, scale, src, dst, size):
    s = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    out.paste(s, (round(dst[0] - src[0] * scale), round(dst[1] - src[1] * scale)), s)
    return out


for species, rule in BORROW.items():
    for pose_dir in sorted(p for p in (assets / species).iterdir() if p.is_dir()):
        here = pose_dir / "nub"
        if not (here / "body.png").exists() or pose_dir.name == "blink":   # (blink is remade from normal by import_art.py)
            continue
        kept = originals / species / pose_dir.name
        if not kept.exists():
            kept.mkdir(parents=True)
            for name in ("back_wing.png", "front_wing.png"):
                shutil.copyfile(here / name, kept / name)
        donor = assets / rule["from"] / rule["poses"].get(pose_dir.name, pose_dir.name) / rule["stage"]
        if not donor.exists():
            donor = assets / rule["from"] / "normal" / rule["stage"]
        body = Image.open(here / "body.png").convert("RGBA")
        own_front = Image.open(kept / "front_wing.png").convert("RGBA")
        d_body = Image.open(donor / "body.png").convert("RGBA")
        d_front = Image.open(donor / "front_wing.png").convert("RGBA")
        d_back = Image.open(donor / "back_wing.png").convert("RGBA")
        scale = height(body) / height(d_body) * rule.get("SIZE", 1)
        to = joint(body, own_front)
        to = (to[0] + rule["NUDGE"][0], to[1] + rule["NUDGE"][1])
        frm = joint(d_body, d_front)
        moved(d_front, scale, frm, to, body.size).save(here / "front_wing.png", optimize=True)
        moved(d_back, scale, frm, to, body.size).save(here / "back_wing.png", optimize=True)
        print(f"  {species} {pose_dir.name}: {rule['from']}'s {rule['stage']} wings (from {donor.parent.name}), x{scale:.2f}")
print("Done. Now run python3 import_art.py.")
