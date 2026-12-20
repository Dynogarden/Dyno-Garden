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

Accessories: a PSD named <species>_<accessory>.psd (e.g. blob_bandana.psd,
trike_bandana.psd) is an accessory drawn on that species' standing pose. The
switched-on group's layer with the accessory's name in it is used (the
reference dino next to it is ignored). It's saved as
assets/accessories/<accessory>/<species>.png, and every run works out where it
sits on each pose by matching the dino's shape around it (see ACCESSORY_*).

Blinking: every run also makes a "blink" pose for each species that has a
standing ("normal") and a "happy" pose: the standing pose with the closed
eyes from the happy pose patched over its open eye (see BLINK_*). The game
flashes it now and then while a dino stands around.

The accessory menu: a PSD named accessory_color_grid*.psd with a switched-on
"Color Grid" group holding "Grid" (the hand-drawn boxes) and the accessory
drawn big (e.g. "Bandana"). They're saved to assets/accessories/menu/, and the
boxes are found automatically (the enclosed spaces in the grid, read left to
right, top to bottom) and listed in manifest.js (window.ACCESSORY_MENU).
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
SHIFT = {"swim_dino": (0, 46)}   # the swim dino is drawn a little high: lowered so it rests on the ground like the others
# Per pose, the same (px on the canvas): the run dino's sleep pose is drawn a
# little high, so it's lowered to rest on the ground like its standing feet.
POSE_SHIFT = {}
# Per-species window, for art too wide for CROP: (left, top, right, bottom) on
# the canvas, keeping the same shape as CROP (it's shrunk to SIZE). Flyno spans
# x 154–1794 across its poses (the bonk mark on the left, the tail on the
# right), so its window is wider; the feet stay on the same ground line. Its
# art comes out ~7% smaller, which the game makes up with its displayScale.
CROPS = {"flyno": (140, -86, 1808, 1554),
         "run_dino": (0, -154, 1737, 1554)}   # its antennae and sleeping wings reach left of / above CROP
# Species whose wings aren't in "Back Wing"/"Front Wing" groups but are the
# bottom (back) and top (front) layers.
WINGS_ARE_FIRST_AND_LAST = {"flyno"}
# Species whose wings are layers named "…Wing…" (not groups):
# the lowest such layer is the back wing, the highest the front wing, and
# every other visible layer is body (even ones above the front wing, like
# the swim dino's head). The swim dino (a plesiosaur) has two "Nub Wings" layers.
WINGS_BY_NAME = {"swim_dino"}
# Pose names in file names that mean another pose in the game.
POSE_ALIASES = {"happy_wag": "wag"}
STAGES = ["nub", "small", "medium", "big"]
# Accessories (see the top of this file). Names used in file names for species.
# Toys (assets/toys): <toy>.psd on the dino canvas, the toy in a group with
# this name (other layers, like a reference dino, are ignored). Cut out at the
# same scale as the dino art and listed as window.TOY_ART in manifest.js
# (x, y, w, h: where it sits in the 777 x 764 art, so it's sized like a dino).
TOYS = {"bouncy_ball": "Bouncy Ball", "trampoline": "Trampoline"}
ACCESSORIES = {"bandana", "antennae", "party_hat", "scarf", "earmuffs", "aviator_goggles", "cool_specs"}   # file names use _ for spaces: blob_party_hat.psd → "Party Hat" layer
# Accessories only drawn on one species so far: every other species wears them
# where it wears another accessory, moved from that accessory's spot on the
# drawn species to its spot on theirs (and scaled to it), e.g. the scarf, drawn
# on the swim dino, sits where each species' bandana does. A species' own
# drawing (a PSD) replaces this. (accessory: (borrowed spot, drawn on))
BORROWED_SPOTS = {"scarf": ("bandana", "swim_dino")}
SPECIES_NAMES = {"trike": "triceratops"}
# Accessories_….psd: one group per dino (named like these), each with that
# dino drawn for reference and its accessories on it; every accessory layer
# switched on in a group is imported for that dino (switched-off ones are skipped).
GROUP_SPECIES = {"trike": "triceratops", "blob": "blob", "bronto": "bronto", "run dino": "run_dino",
                 "plessie": "swim_dino", "flyno": "flyno"}
# Fitting an accessory to each pose: the area around it (px) that has to
# match, how far (px) it may move, and how well it must match (1 = perfectly)
# to be worn in that pose. Curled-up sleeping poses come out ~0.7 and don't
# wear it; standing poses come out 0.9+.
ACCESSORY_AREA = 70
ACCESSORY_SEARCH = 90
ACCESSORY_MIN_MATCH = 0.85
# Long accessories are fitted by their top part only (the share of their
# height, from the top): a scarf's tail hangs down over the legs, which move
# in a running pose and would pull it off the neck; its collar fits true.
ACCESSORY_FIT_TOP = {"scarf": .45}
# Accessories worn in the same spot as another take that one's fits on each
# species that has it (the scarf sits where the bandana does; fitting the
# collar alone still slid it down the triceratops' neck when running).
ACCESSORY_FIT_LIKE = {"scarf": "bandana"}
# Accessories drawn a bit short for a species, stretched sideways on import
# (times as wide, keeping their front edge): Flyno's scarf stopped before
# the back of its neck.
ACCESSORY_STRETCH = {("scarf", "flyno"): 1.18}
# Poses that never wear accessories: curled-up sleeping looks too different to
# fit them automatically (a sleeping dino's back can look like the top of its head).
ACCESSORY_SKIP_POSES = {"sleep"}
# The reference dino drawn next to an accessory may sit a little off from the
# game's own sprite (the triceratops reference is 60 px to the right), so the
# accessory moves by however far the reference has to move to line up with the
# game's standing pose, when they match at least this well.
REFERENCE_MIN_MATCH = 0.9
# Blinking (see the top of this file). Species that never stand around in the
# garden don't need it. The open eye is found as a small, solid, dark shape
# inside the body (the highest one), and the happy pose's face is patched in
# around it with a soft edge, BLINK_PATCH px out from the eye.
# Tail tips: species whose tail ends in a round ball, which turns into a heart
# (assets/ui/heart_tail.png, from the UI drawing) while the dino is petted.
# find_tail_tip finds the ball in each pose: the rightmost small, roundish,
# light shape in the body. Saved as window.TAIL_TIPS in manifest.js.
HEART_TAIL = {"blob", "triceratops", "run_dino", "swim_dino"}
HEART_VS_BALL = 3.1    # the heart is this many times as wide as the ball (as drawn in the UI drawing)
BLINK_SKIP = {"bramble"}
# Species whose poses can be sent as just a body (a file without a wing size,
# like run_dino_teal_bonk.psd): every visible layer is body, and the wings are
# the standing pose's, at every wing size it has (a sleep pose sent this way
# gets no wings: they'd be in the wrong place on a curled-up dino).
WINGS_FROM_NORMAL = {"run_dino"}
BLINK_PATCH = 22
# Straining while boosting: species without their own straining poses get
# them made from Flyno's (its squeezed-shut eye and sweat drop, taken from the
# difference between its standing and `stamina` faces): the open eye is
# painted out with the skin around it and Flyno's lines stamped on, sized to
# that dino's eye. Made poses -> the pose they're made from. A folder made this
# way has a made_automatically.txt in it and is rebuilt every run; a drawn
# pose replaces it (and removes the note).
STRAIN_FROM = ("flyno", "normal", "stamina")
STRAIN_POSES = {"stamina_run": "run", "stamina": "normal"}
STRAIN_SIZE = .85      # the stamp's size compared with Flyno's, eye for eye
STRAIN_NOTE = "made_automatically.txt"


def parse_name(stem):
    """blob_teal_run_small_wings -> ("blob", "run", "small")"""
    words = stem.lower().split("_")
    if "teal" in words[1:]:                    # everything before the base color is the species ("run_dino")
        i = words.index("teal", 1)
        species, words = "_".join(words[:i]), words[i + 1:]
    else:
        species = words.pop(0)
    stage = "nub"
    if len(words) >= 2 and words[-1] == "wings" and words[-2] in STAGES:
        stage = words[-2]
        words = words[:-2]
    pose = "_".join(words) or "normal"
    return species, POSE_ALIASES.get(pose, pose), stage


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
    # A wings group and another group both switched on (a duplicate of the body
    # left on): use just the wings group.
    groups_on = [l for l in psd if l.is_visible() and l.is_group()]
    wing_groups = [g for g in groups_on if "wing" in g.name.lower() and g.name.strip().lower() not in WING_GROUPS]
    source = psd
    if len(groups_on) > 1 and len(wing_groups) == 1:
        source = wing_groups[0]
        print(f"  · {path.name}: using only the \"{source.name}\" group "
              f"(also on: {', '.join(g.name for g in groups_on if g is not source)})")
    walk(source)

    species0, pose0, stage0 = parse_name(path.stem)
    if species0 in WINGS_FROM_NORMAL and not path.stem.lower().endswith("_wings"):
        return import_body_only(path, layers, psd.size, species0, pose0)

    if len(layers) < 3:
        print(f"  ! {path.name}: needs at least 3 visible layers (back wing, body, front wing). Skipped.")
        return False

    top_groups = [l.name for l in psd if l.is_visible() and l.is_group()
                  and l.name.strip().lower() not in WING_GROUPS]
    if len(top_groups) > 1 and source is psd:
        print(f"  ! {path.name}: more than one group is switched on ({', '.join(top_groups)}). "
              "Imported anyway; check it looks right.")

    def merge(images):
        out = images[0].copy()
        for im in images[1:]:
            out.alpha_composite(im)
        return out

    species = parse_name(path.stem)[0]
    in_group = {part: [im for _, im, wing in layers if wing == part] for part in WING_GROUPS.values()}
    named = [i for i, (n, _, _) in enumerate(layers) if "wing" in n.lower()]
    if not all(in_group.values()) and species in WINGS_BY_NAME and len(named) >= 2:
        back, front = named[0], named[-1]
        parts = {
            "back_wing": layers[back][1],
            "body": merge([im for i, (_, im, _) in enumerate(layers) if i not in (back, front)]),
            "front_wing": layers[front][1],
        }
    elif not all(in_group.values()) and species in WINGS_ARE_FIRST_AND_LAST:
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
        empty = Image.new("RGBA", psd.size, (0, 0, 0, 0))
        if body_i == 0:
            # Both wings drawn over the body (a sleeping dino's): both go in front.
            print(f"  · {path.name}: both wings are above the body, so both are drawn in front")
            parts = {"back_wing": empty, "body": layers[0][1], "front_wing": merge([im for _, im, _ in layers[1:]])}
        elif body_i == len(layers) - 1:
            print(f"  · {path.name}: both wings are below the body, so both are drawn behind")
            parts = {"back_wing": merge([im for _, im, _ in layers[:-1]]), "body": layers[-1][1], "front_wing": empty}
        else:
          parts = {
            "back_wing": merge([im for _, im, _ in layers[:body_i]]),
            "body": merge([im for _, im, _ in layers[body_i:-1]]),
            "front_wing": layers[-1][1],
          }
    species, pose, stage = parse_name(path.stem)
    dx, dy = SHIFT.get(species, (0, 0))
    pdx, pdy = POSE_SHIFT.get(species, {}).get(pose, (0, 0))
    dx, dy = dx + pdx, dy + pdy
    if dx or dy:
        for name in parts:
            moved = Image.new("RGBA", psd.size, (0, 0, 0, 0))
            moved.paste(parts[name], (dx, dy))
            parts[name] = moved
    out_dir = assets / species / pose / stage
    out_dir.mkdir(parents=True, exist_ok=True)
    window = CROPS.get(species, CROP)
    (assets / species / pose / STRAIN_NOTE).unlink(missing_ok=True)   # (drawn now, not made automatically)
    for name, im in parts.items():
        im.crop(window).resize(SIZE, Image.LANCZOS).save(out_dir / f"{name}.png", optimize=True)
    print(f"  + {path.name} -> assets/{species}/{pose}/{stage}/")
    return True


def import_body_only(path, layers, size, species, pose):
    """A pose sent as just a body: saved for every wing size the standing pose
    has, with that size's standing wings (see WINGS_FROM_NORMAL)."""
    from PIL import Image
    if not layers:
        print(f"  ! {path.name}: nothing switched on. Skipped.")
        return False
    body = layers[0][1].copy()
    for _, im, _ in layers[1:]:
        body.alpha_composite(im)
    stages = [s for s in STAGES if (assets / species / "normal" / s / "back_wing.png").exists()]
    if not stages:
        print(f"  ! {path.name}: import {species}'s standing pose (normal) first, for its wings. Skipped.")
        return False
    window = CROPS.get(species, CROP)
    body = body.crop(window).resize(SIZE, Image.LANCZOS)
    (assets / species / pose / STRAIN_NOTE).unlink(missing_ok=True)   # (drawn now, not made automatically)
    for stage in stages:
        out_dir = assets / species / pose / stage
        out_dir.mkdir(parents=True, exist_ok=True)
        body.save(out_dir / "body.png", optimize=True)
        for wing in ("back_wing", "front_wing"):
            if pose == "sleep":
                Image.new("RGBA", SIZE, (0, 0, 0, 0)).save(out_dir / f"{wing}.png")
            else:
                shutil.copyfile(assets / species / "normal" / stage / f"{wing}.png", out_dir / f"{wing}.png")
    print(f"  + {path.name} -> assets/{species}/{pose}/ (body; "
          f"{'no wings' if pose == 'sleep' else 'the standing pose' + chr(39) + 's wings'}, {len(stages)} sizes)")
    return True


def import_placements(path):
    """<species>_teal_…_placement.psd: each accessory drawn on the reference dino
    in it (layers named like the accessories), fitted like <species>_<accessory>.psd."""
    from psd_tools import PSDImage
    species = parse_name(path.stem)[0]
    psd = PSDImage.open(path)
    group = next((l for l in psd if l.is_group() and l.is_visible()), psd)
    names = [l.name.lower() for l in group if l.is_visible() and not l.is_group()]
    found = [a for a in sorted(ACCESSORIES) if any(a.replace("_", " ") in n for n in names)]
    if not found:
        print(f"  ! {path.name}: no accessory layers (named like {', '.join(sorted(ACCESSORIES))}). Skipped.")
        return False
    return all([import_accessory(path, species, a) for a in found])


def import_toy(path, toy):
    from psd_tools import PSDImage
    from PIL import Image
    sys.path.insert(0, str(root))
    from import_garden import render          # (clipping masks, opacity, nested groups)
    psd = PSDImage.open(path)
    if psd.size != (1808, 1558):
        print(f"  ! {path.name}: canvas is {psd.size[0]} x {psd.size[1]}, expected 1808 x 1558. Skipped.")
        return False
    group = next((l for l in psd if l.is_group() and l.name == TOYS[toy]), None)
    if group is None:
        print(f'  ! {path.name}: no "{TOYS[toy]}" group. Skipped.')
        return False
    group.visible = True
    art = render([group], psd.size)
    art.putalpha(art.getchannel("A").point(lambda v: v if v >= MIN_ALPHA else 0))
    box = art.getbbox()                          # (its own size: a toy may be wider than the dino window)
    k = SIZE[0] / (CROP[2] - CROP[0])            # the dino art's scale
    piece = art.crop(box)
    piece = piece.resize((round(piece.width * k), round(piece.height * k)), Image.LANCZOS)
    out_dir = assets / "toys"
    out_dir.mkdir(parents=True, exist_ok=True)
    piece.save(out_dir / f"{toy}.png", optimize=True)
    listed = out_dir / "toys.json"
    toys = json.loads(listed.read_text()) if listed.exists() else {}
    box = (round((box[0] - CROP[0]) * k), round((box[1] - CROP[1]) * k), round((box[2] - CROP[0]) * k), round((box[3] - CROP[1]) * k))
    toys[toy] = {"src": f"assets/toys/{toy}.png", "x": box[0], "y": box[1], "w": box[2] - box[0], "h": box[3] - box[1]}
    listed.write_text(json.dumps(toys, indent=1))
    print(f"  + {path.name} -> assets/toys/{toy}.png ({box[2] - box[0]} x {box[3] - box[1]} in the dino art's {SIZE[0]} x {SIZE[1]})")
    return True


def accessory_name(path):
    """("blob", "bandana") for blob_bandana.psd, or None if it isn't an accessory."""
    words = path.stem.lower().split("_")
    accessory = "_".join(words[1:])
    if len(words) >= 2 and accessory in ACCESSORIES:
        return SPECIES_NAMES.get(words[0], words[0]), accessory
    return None


def import_accessory(path, species, accessory):
    from psd_tools import PSDImage

    psd = PSDImage.open(path)
    if psd.size != (1808, 1558):
        print(f"  ! {path.name}: canvas is {psd.size[0]} x {psd.size[1]}, expected 1808 x 1558. Skipped.")
        return False
    group = next((l for l in psd if l.is_group() and l.is_visible()), psd)
    wanted = accessory.replace("_", " ")
    layers = [l for l in group if not l.is_group() and l.is_visible()]
    layer = next((l for l in layers if wanted in l.name.lower()), None)
    if layer is None:
        print(f"  ! {path.name}: no switched-on layer with \"{wanted}\" in its name in the switched-on group. Skipped.")
        return False
    return save_accessory(path, psd, species, accessory, layer, layers)


def import_accessory_sheet(path):
    """<species>_accessories.psd: every accessory drawn on the reference dino in
    the switched-on group. Each is the layer named like it there or, if it isn't
    there, a top-level layer named like it (even switched off: the swim dino's
    scarf)."""
    from psd_tools import PSDImage
    species = SPECIES_NAMES.get(path.stem.lower()[: -len("_accessories")], path.stem.lower()[: -len("_accessories")])
    psd = PSDImage.open(path)
    group = next((l for l in psd if l.is_group() and l.is_visible()), None)
    if group is None:
        print(f"  ! {path.name}: no switched-on group with the {species} in it. Skipped.")
        return False
    layers = [l for l in group if not l.is_group() and l.is_visible()]
    found = 0
    for accessory in sorted(ACCESSORIES):
        wanted = accessory.replace("_", " ")
        layer = (next((l for l in layers if wanted in l.name.lower()), None) or
                 next((l for l in psd if not l.is_group() and wanted in l.name.lower()), None))
        if layer is not None and save_accessory(path, psd, species, accessory, layer, layers):
            found += 1
    if not found:
        print(f"  ! {path.name}: no accessory layers (named like {', '.join(sorted(ACCESSORIES))}). Skipped.")
    return found > 0


def import_accessory_groups(path):
    """Accessories_….psd: see GROUP_SPECIES."""
    from psd_tools import PSDImage
    psd = PSDImage.open(path)
    found = 0
    for group in (l for l in psd if l.is_group()):
        species = GROUP_SPECIES.get(group.name.strip().lower())
        if not species:
            continue
        layers = [l for l in group if not l.is_group() and l.visible]   # (switched on in the group, even if the group isn't)
        for accessory in sorted(ACCESSORIES):
            wanted = accessory.replace("_", " ")
            layer = next((l for l in layers if wanted in l.name.lower()), None)
            if layer is None and not (assets / "accessories" / accessory / f"{species}.png").exists():
                layer = next((l for l in group if not l.is_group() and wanted in l.name.lower()), None)   # (new to this dino: even if switched off)
            if layer is not None and save_accessory(path, psd, species, accessory, layer, layers):
                found += 1
    if not found:
        print(f"  ! {path.name}: no groups named like the dinos ({', '.join(GROUP_SPECIES)}) with accessories switched on. Skipped.")
    return found > 0


def save_accessory(path, psd, species, accessory, layer, layers):
    """Cuts an accessory out (on the dino canvas, like the dino art), lined up with the game's standing pose."""
    from PIL import Image
    def on_canvas(l):
        c = Image.new("RGBA", psd.size, (0, 0, 0, 0))
        c.alpha_composite(l.topil().convert("RGBA"), (l.left, l.top))
        return c.crop(CROPS.get(species, CROP)).resize(SIZE, Image.LANCZOS)
    item = on_canvas(layer)
    # Line the reference dino up with the game's standing pose, and move the accessory with it.
    reference = next((l for l in layers if l is not layer and
                      not any(a.replace("_", " ") in l.name.lower() for a in ACCESSORIES)), None)   # the dino drawn for reference
    note = ""
    if reference is not None and (assets / species / "normal").exists():
        dx, dy, match = line_up(on_canvas(reference), pose_picture(species, "normal"))
        if match >= REFERENCE_MIN_MATCH and (dx or dy):
            moved = Image.new("RGBA", SIZE, (0, 0, 0, 0))
            moved.alpha_composite(item, (max(0, dx), max(0, dy)), (max(0, -dx), max(0, -dy)))
            item = moved
            note = f" (moved {dx:+d}, {dy:+d} px to match the game's {species})"
        elif match < REFERENCE_MIN_MATCH:
            note = f" (! the reference {species} doesn't look like the game's standing pose; placed as drawn)"
    item = stretch_accessory(item, ACCESSORY_STRETCH.get((accessory, species), 1))
    out_dir = assets / "accessories" / accessory
    out_dir.mkdir(parents=True, exist_ok=True)
    item.save(out_dir / f"{species}.png", optimize=True)
    mark_borrowed(accessory, species, False)      # (drawn for this species: not borrowed any more)
    print(f"  + {path.name} -> assets/accessories/{accessory}/{species}.png ({path.stem}){note}")
    return True


def stretch_accessory(item, wider):
    """See ACCESSORY_STRETCH: the accessory made `wider` times as wide, its left (front) edge kept."""
    from PIL import Image
    box = item.getbbox()
    if wider == 1 or not box:
        return item
    l, t, r, b = box
    out = Image.new("RGBA", item.size, (0, 0, 0, 0))
    out.alpha_composite(item.crop(box).resize((round((r - l) * wider), b - t), Image.LANCZOS), (l, t))
    return out


def mark_borrowed(accessory, species, borrowed):
    """Keeps assets/accessories/<accessory>/borrowed.json: species wearing it in a borrowed spot."""
    listed = assets / "accessories" / accessory / "borrowed.json"
    names = set(json.loads(listed.read_text())) if listed.exists() else set()
    names = (names | {species}) if borrowed else (names - {species})
    if names or listed.exists():
        listed.parent.mkdir(parents=True, exist_ok=True)
        listed.write_text(json.dumps(sorted(names)))


def borrow_spots():
    """See BORROWED_SPOTS: an accessory drawn on one species, put where each
    other species wears the borrowed accessory (centered on it, scaled to its width)."""
    from PIL import Image
    for accessory, (spot, drawn_on) in BORROWED_SPOTS.items():
        folder = assets / "accessories" / accessory
        src, src_spot = folder / f"{drawn_on}.png", assets / "accessories" / spot / f"{drawn_on}.png"
        if not (src.exists() and src_spot.exists()):
            continue
        listed = folder / "borrowed.json"
        borrowed = set(json.loads(listed.read_text())) if listed.exists() else set()
        item, item_spot = Image.open(src).convert("RGBA"), Image.open(src_spot).convert("RGBA")
        ib, sb = item.getbbox(), item_spot.getbbox()
        for target in sorted((assets / "accessories" / spot).glob("*.png")):
            species = target.stem
            if species == drawn_on or (folder / f"{species}.png").exists() and species not in borrowed:
                continue                                   # (its own drawing wins)
            if not (assets / species).exists():
                continue                                   # (no such dino in the game yet, like the bronto)
            tb = Image.open(target).convert("RGBA").getbbox()
            k = (tb[2] - tb[0]) / (sb[2] - sb[0])          # its spot's size compared to the drawn one's
            piece = item.crop(ib)
            piece = piece.resize((max(1, round(piece.width * k)), max(1, round(piece.height * k))), Image.LANCZOS)
            # the item's offset from the spot's middle, scaled, around this species' spot's middle
            sx, sy = (sb[0] + sb[2]) / 2, (sb[1] + sb[3]) / 2
            tx, ty = (tb[0] + tb[2]) / 2, (tb[1] + tb[3]) / 2
            x, y = round(tx + (ib[0] - sx) * k), round(ty + (ib[1] - sy) * k)
            out = Image.new("RGBA", item.size, (0, 0, 0, 0))
            out.alpha_composite(piece, (max(0, x), max(0, y)), (max(0, -x), max(0, -y)))
            folder.mkdir(parents=True, exist_ok=True)
            out.save(folder / f"{species}.png", optimize=True)
            mark_borrowed(accessory, species, True)
            print(f"  · {accessory} on {species}: where its {spot} is (drawn on the {drawn_on})")


def line_up(reference, sprite, reach=80):
    """How far (dx, dy) the reference dino has to move to sit on the game's sprite, and how well it then matches."""
    import numpy as np
    from scipy import signal
    a = np.where(np.array(reference.getchannel("A")) > 64, 1.0, -1.0)
    b = np.pad(np.where(np.array(sprite.getchannel("A")) > 64, 1.0, -1.0), reach, constant_values=-1.0)
    match = signal.fftconvolve(b, a[::-1, ::-1], mode="valid")
    iy, ix = np.unravel_index(np.argmax(match), match.shape)
    return int(ix - reach), int(iy - reach), float(match[iy, ix] / a.size)


def pose_picture(species, pose):
    from PIL import Image
    stage = next(s for s in STAGES if (assets / species / pose / s / "body.png").exists())
    pic = None
    for name in ("back_wing", "body", "front_wing"):
        im = Image.open(assets / species / pose / stage / f"{name}.png").convert("RGBA")
        pic = im if pic is None else Image.alpha_composite(pic, im)
    return pic


def fit_accessory(stand, pose, item, top_share=1):
    """How far (dx, dy) to move the accessory from the standing pose onto
    another pose, and how well the dino's shape around it matches there."""
    import numpy as np
    from scipy import signal
    a = np.array(stand.getchannel("A")) > 64
    b = np.array(pose.getchannel("A")) > 64
    ys, xs = np.nonzero(np.array(item.getchannel("A")) > 64)
    if top_share < 1:                                  # (only its top part: see ACCESSORY_FIT_TOP)
        keep = ys <= ys.min() + (ys.max() - ys.min()) * top_share
        ys, xs = ys[keep], xs[keep]
    pad, reach = ACCESSORY_AREA, ACCESSORY_SEARCH
    x0, x1 = max(0, xs.min() - pad), min(a.shape[1], xs.max() + pad)
    y0, y1 = max(0, ys.min() - pad), min(a.shape[0], ys.max() + pad)
    window = np.where(a[y0:y1, x0:x1], 1.0, -1.0)
    around = np.pad(np.where(b, 1.0, -1.0), reach, constant_values=-1.0)[y0:y1 + 2 * reach, x0:x1 + 2 * reach]
    match = signal.fftconvolve(around, window[::-1, ::-1], mode="valid")
    iy, ix = np.unravel_index(np.argmax(match), match.shape)
    # How well it fits there: of the dino's shape in that area (in either pose),
    # how much lines up. (Empty space around the head doesn't count, or a hat
    # over a sleeping dino's back would look like a match.)
    mine = window > 0
    there = around[iy:iy + mine.shape[0], ix:ix + mine.shape[1]] > 0
    fit = (mine & there).sum() / max(1, (mine | there).sum())
    return int(ix - reach), int(iy - reach), float(fit)


def import_accessory_menu(path):
    from psd_tools import PSDImage
    from PIL import Image
    import numpy as np
    from scipy import ndimage

    psd = PSDImage.open(path)
    group = next((l for l in psd if l.is_group() and l.name == "Color Grid"), None)
    if group is None:
        print(f'  ! {path.name}: no "Color Grid" group. Skipped.')
        return False
    out_dir = assets / "accessories" / "menu"
    out_dir.mkdir(parents=True, exist_ok=True)
    menu = {}
    for layer in group:
        canvas = Image.new("RGBA", psd.size, (0, 0, 0, 0))
        canvas.alpha_composite(layer.topil().convert("RGBA"), (layer.left, layer.top))
        box = canvas.getchannel("A").point(lambda v: 255 if v >= MIN_ALPHA else 0).getbbox()
        piece = canvas.crop(box)
        piece = piece.resize((piece.width // 2, piece.height // 2), Image.LANCZOS)
        name = "grid" if layer.name.lower() == "grid" else layer.name.lower()
        piece.save(out_dir / f"{name}.png", optimize=True)
        entry = {"src": f"assets/accessories/menu/{name}.png", "w": piece.width, "h": piece.height}
        if name == "grid":
            # The boxes: spaces enclosed by the ink (the open space around the grid touches the edge).
            ink = np.array(piece.getchannel("A")) >= 128
            labels, n = ndimage.label(~ink)
            edge = set(labels[0]) | set(labels[-1]) | set(labels[:, 0]) | set(labels[:, -1])
            cells = []
            for i, sl in enumerate(ndimage.find_objects(labels), 1):
                if i in edge or (labels[sl] == i).sum() < 200:
                    continue
                x0, x1, y0, y1 = sl[1].start, sl[1].stop, sl[0].start, sl[0].stop
                cells.append([x0, y0, x1 - x0, y1 - y0])
            # Read by row (a box half a box-height lower starts a new row; hand-drawn
            # rows can slope a little), then left to right.
            height = sum(c[3] for c in cells) / max(1, len(cells))
            rows = []
            for c in sorted(cells, key=lambda c: c[1] + c[3] / 2):
                if rows and (c[1] + c[3] / 2) - (rows[-1][0][1] + rows[-1][0][3] / 2) < height / 2 + 20:
                    rows[-1].append(c)
                else:
                    rows.append([c])
            cells = [c for row in rows for c in sorted(row, key=lambda c: c[0])]
            entry["cells"] = cells
            print(f"  accessory menu grid: {len(cells)} boxes")
        menu[name] = entry
    (out_dir / "menu.json").write_text(json.dumps(menu, indent=1))
    print(f"  + {path.name} -> assets/accessories/menu/")
    return True


def write_accessories(manifest):
    """Where each accessory sits on each pose of each species (null: not worn in that pose)."""
    from PIL import Image
    found = {}
    folder = assets / "accessories"
    pngs = sorted(folder.glob("*/*.png")) if folder.exists() else []
    for png in sorted(pngs, key=lambda png: png.parent.name in ACCESSORY_FIT_LIKE):  # (their models first)
        accessory, species = png.parent.name, png.stem
        if accessory == "menu":
            continue                                  # the accessory menu's art, not something to wear
        poses = manifest.get(species)
        if not poses:
            continue                                  # a species not in the game yet (e.g. bronto)
        item = Image.open(png).convert("RGBA")
        stand = pose_picture(species, "normal" if "normal" in poses else next(iter(poses)))
        fits = {}
        model = found.get(ACCESSORY_FIT_LIKE.get(accessory), {}).get(species)
        for pose in poses:
            if model and pose in model["poses"]:
                fits[pose] = model["poses"][pose]
                continue
            if pose in ACCESSORY_SKIP_POSES:
                fits[pose] = None
                continue
            dx, dy, match = fit_accessory(stand, pose_picture(species, pose), item, ACCESSORY_FIT_TOP.get(accessory, 1))
            fits[pose] = [dx, dy] if match >= ACCESSORY_MIN_MATCH else None
        found.setdefault(accessory, {})[species] = {"src": png.relative_to(root).as_posix(), "poses": fits}
        worn = [p for p, f in fits.items() if f]
        print(f"  {accessory} on {species}: worn in {', '.join(worn)}" +
              (f" (not in {', '.join(p for p, f in fits.items() if not f)})" if len(worn) < len(fits) else ""))
    return found


def find_eye(body):
    """Where the open eye is in a body layer (slices), or None."""
    import numpy as np
    from scipy import ndimage
    a = np.array(body).astype(int)
    dark = (a[..., 3] > 128) & (a[..., :3].max(-1) < 70)
    labels, n = ndimage.label(dark)
    if not n:
        return None
    sizes = ndimage.sum(dark, labels, range(1, n + 1))
    outline = int(np.argmax(sizes)) + 1                  # the dino's outline is the biggest dark shape
    best = None
    for i, sl in enumerate(ndimage.find_objects(labels), 1):
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        size = sizes[i - 1]
        if i == outline or not 40 <= size <= 2500:
            continue
        if h < w * 0.8 or size < 0.55 * h * w:            # eyes are solid dots, a bit taller than wide
            continue
        if best is None or sl[0].start < best[0].start:    # the highest one (not a nostril or spot)
            best = sl
    return best


def make_blink(species, stage):
    """The standing pose with the happy pose's closed eyes. Returns True if made."""
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter
    from scipy import signal
    normal, happy = assets / species / "normal" / stage, assets / species / "happy" / stage
    if not all((d / f"{n}.png").exists() for d in (normal, happy) for n in ("back_wing", "body", "front_wing")):
        return False
    body = Image.open(normal / "body.png").convert("RGBA")
    smile = Image.open(happy / "body.png").convert("RGBA")
    eye = find_eye(body)
    if eye is None:
        return False
    y0, y1, x0, x1 = eye[0].start, eye[0].stop, eye[1].start, eye[1].stop
    # If the happy face sits a little differently, line it up around the eye first
    # (only when that clearly fits better than leaving it where it is).
    area, reach = 70, 12
    win = np.where(np.array(body.getchannel("A"))[max(0, y0 - area):y1 + area, max(0, x0 - area):x1 + area] > 64, 1.0, -1.0)
    around = np.pad(np.where(np.array(smile.getchannel("A")) > 64, 1.0, -1.0), reach, constant_values=-1.0)
    around = around[max(0, y0 - area):y1 + area + 2 * reach, max(0, x0 - area):x1 + area + 2 * reach]
    match = signal.fftconvolve(around, win[::-1, ::-1], mode="valid")
    iy, ix = np.unravel_index(np.argmax(match), match.shape)
    dx, dy = (0, 0) if match[reach, reach] >= 0.985 * match[iy, ix] else (int(ix - reach), int(iy - reach))
    moved = Image.new("RGBA", smile.size, (0, 0, 0, 0))
    moved.alpha_composite(smile, (max(0, -dx), max(0, -dy)), (max(0, dx), max(0, dy)))
    pad = BLINK_PATCH
    mask = Image.new("L", body.size, 0)
    ImageDraw.Draw(mask).ellipse((x0 - pad, y0 - pad, x1 + pad, y1 + pad), fill=255)
    out = assets / species / "blink" / stage
    out.mkdir(parents=True, exist_ok=True)
    Image.composite(moved, body, mask.filter(ImageFilter.GaussianBlur(5))).save(out / "body.png", optimize=True)
    for name in ("back_wing", "front_wing"):
        shutil.copyfile(normal / f"{name}.png", out / f"{name}.png")
    return True


def make_blinks():
    for species_dir in sorted(p for p in assets.iterdir() if p.is_dir() and (p / "normal").exists()):
        if species_dir.name in BLINK_SKIP:
            continue
        made = [s for s in STAGES if make_blink(species_dir.name, s)]
        if not made:
            print(f"  ! {species_dir.name}: couldn't make a blink (no happy pose, or no eye found)")


def strain_stamp():
    """Flyno's straining eye (just its ink lines), and its eye's middle and height, or None."""
    import numpy as np
    from PIL import Image
    from scipy import ndimage
    species, pose, strained = STRAIN_FROM
    if not all((assets / species / p / "nub" / "body.png").exists() for p in (pose, strained)):
        return None
    calm = Image.open(assets / species / pose / "nub" / "body.png").convert("RGBA")
    eye = find_eye(calm)
    if eye is None:
        return None
    a = np.array(calm).astype(int)
    b = np.array(Image.open(assets / species / strained / "nub" / "body.png").convert("RGBA")).astype(int)
    y0, y1, x0, x1 = eye[0].start, eye[0].stop, eye[1].start, eye[1].stop
    reach = 70                                          # how far from the eye the drawing changes (the squint and the drop)
    near = np.zeros(a.shape[:2], bool)
    near[max(0, y0 - reach):y1 + reach, max(0, x0 - reach):x1 + reach] = True
    changed = ndimage.binary_dilation(near & (np.abs(a - b).max(-1) > 40), iterations=2)
    ys, xs = np.nonzero(changed)
    box = (slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1))
    skin = np.median(a[near & (a[..., 3] > 250)][:, :3].mean(-1))
    cut = skin * .6                                     # only the ink: darker than this (not the blush or the skin)
    ink = np.clip((cut - b[..., :3].mean(-1)) / (cut - 30), 0, 1)
    out = np.zeros(b.shape)
    out[..., :3] = np.minimum(b[..., :3], 40)
    out[..., 3] = np.where(changed, b[..., 3] * ink, 0)
    stamp = Image.fromarray(out[box].astype(np.uint8))
    return stamp, ((x0 + x1) / 2 - xs.min(), (y0 + y1) / 2 - ys.min()), y1 - y0


def make_strained(body, stamp):
    """A body with its open eye painted out and the straining eye stamped on, or None."""
    import numpy as np
    from PIL import Image
    from scipy import ndimage
    picture, (mx, my), eye_h = stamp
    eye = find_eye(body)
    if eye is None:
        return None
    y0, y1, x0, x1 = eye[0].start, eye[0].stop, eye[1].start, eye[1].stop
    a = np.array(body).astype(float)
    hole = np.zeros(a.shape[:2], bool)
    hole[y0:y1, x0:x1] = ndimage.binary_fill_holes((a[y0:y1, x0:x1, :3].max(-1) < 150) & (a[y0:y1, x0:x1, 3] > 20))
    hole = ndimage.binary_dilation(hole, iterations=3)  # (with its shine and soft edge)
    known = ~hole
    ring = np.ones((3, 3))
    while not known.all():                              # fill the hole from the skin around it, a ring at a time
        edge = ndimage.binary_dilation(known) & ~known
        if not edge.any():
            break
        count = ndimage.convolve(known.astype(float), ring, mode="constant")
        for c in range(3):
            total = ndimage.convolve(a[..., c] * known, ring, mode="constant")
            a[..., c] = np.where(edge, total / np.maximum(count, 1), a[..., c])
        known |= edge
    out = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    k = (y1 - y0) / eye_h * STRAIN_SIZE
    picture = picture.resize((max(1, round(picture.width * k)), max(1, round(picture.height * k))), Image.LANCZOS)
    out.alpha_composite(picture, (round((x0 + x1) / 2 - mx * k), round((y0 + y1) / 2 - my * k)))
    return out


def make_strains():
    """See STRAIN_POSES."""
    from PIL import Image
    stamp = strain_stamp()
    if stamp is None:
        print(f"  ! couldn't find {STRAIN_FROM[0]}'s straining face; no straining poses made")
        return
    made = []
    for species_dir in sorted(p for p in assets.iterdir() if p.is_dir() and (p / "normal").exists()):
        if species_dir.name == STRAIN_FROM[0]:
            continue                                    # (Flyno's are drawn)
        for pose, source in STRAIN_POSES.items():
            out_pose = species_dir / pose
            if out_pose.exists() and not (out_pose / STRAIN_NOTE).exists():
                continue                                # drawn: leave it alone
            shutil.rmtree(out_pose, ignore_errors=True)
            for stage in STAGES:
                src = species_dir / source / stage
                if not all((src / f"{n}.png").exists() for n in ("back_wing", "body", "front_wing")):
                    continue
                strained = make_strained(Image.open(src / "body.png").convert("RGBA"), stamp)
                if strained is None:
                    continue
                (out_pose / stage).mkdir(parents=True, exist_ok=True)
                strained.save(out_pose / stage / "body.png", optimize=True)
                for name in ("back_wing", "front_wing"):
                    shutil.copyfile(src / f"{name}.png", out_pose / stage / f"{name}.png")
            if out_pose.exists():
                (out_pose / STRAIN_NOTE).write_text(f"Made by import_art.py from {source} (see STRAIN_POSES); rebuilt every run.\n")
                made.append(f"{species_dir.name} {pose}")
    if made:
        print("  Straining faces made for: " + ", ".join(made))


def find_tail_tip(body):
    """[x, y, ball width] of a body's tail ball in px, or None."""
    import numpy as np
    from scipy import ndimage
    a = np.array(body).astype(int)
    light = (a[..., 3] > 200) & (a[..., :3].min(-1) > 205)
    labels, n = ndimage.label(light)
    best = None
    for i, sl in enumerate(ndimage.find_objects(labels), 1):
        size = (labels[sl] == i).sum()
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if not 60 <= size <= 3000 or max(h, w) > 2.6 * min(h, w) or size < 0.5 * h * w:
            continue
        x = (sl[1].start + sl[1].stop) / 2
        if best is None or x > best[0]:
            best = [x, (sl[0].start + sl[0].stop) / 2, (4 * size / np.pi) ** .5]   # (width of a round ball that size)
    return best


def tail_tips(manifest):
    from PIL import Image
    tips = {}
    for species in sorted(HEART_TAIL & set(manifest)):
        tips[species] = {}
        for pose, stages in manifest[species].items():
            body = Image.open(assets / species / pose / stages[0] / "body.png").convert("RGBA")
            tip = find_tail_tip(body)
            if tip is None:
                print(f"  ! {species} {pose}: no tail ball found (no heart tail in that pose)")
                continue
            # as fractions of the picture: middle x, middle y, the heart's width
            tips[species][pose] = [round(tip[0] / body.width, 4), round(tip[1] / body.height, 4),
                                   round(tip[2] * HEART_VS_BALL / body.width, 4)]
    return tips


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
    for species, poses in manifest.items():
        print(f"  {species}: " + ", ".join(f"{p} ({len(s)} wing size{'s' if len(s) > 1 else ''})" for p, s in poses.items()))
    accessories = write_accessories(manifest)
    menu_file = assets / "accessories" / "menu" / "menu.json"
    menu = json.loads(menu_file.read_text()) if menu_file.exists() else None
    toys_file = assets / "toys" / "toys.json"
    toys = json.loads(toys_file.read_text()) if toys_file.exists() else {}
    (assets / "manifest.js").write_text(
        "// Made by import_art.py: every pose and wing size in the assets folder,\n"
        "// where each accessory sits on each pose (null: not worn in that pose),\n"
        "// and the accessory menu's art (the grid's boxes: x, y, width, height in px).\n"
        "window.ART_MANIFEST = " + json.dumps(manifest, indent=1) + ";\n"
        "window.ACCESSORY_ART = " + json.dumps(accessories, indent=1) + ";\n"
        "window.ACCESSORY_MENU = " + json.dumps(menu, indent=1) + ";\n"
        "// Toys: where each sits in the dino art (x, y, w, h of 777 x 764), so it's sized like a dino.\n"
        "window.TOY_ART = " + json.dumps(toys) + ";\n"
        "// Where each pose's tail ball is (x, y, the heart's width; fractions of the picture).\n"
        "window.TAIL_TIPS = " + json.dumps(tail_tips(manifest)) + ";\n")


def write_offline_art():
    art = {}
    for png in sorted(assets.rglob("*.png")):
        art[png.relative_to(root).as_posix()] = "data:image/png;base64," + base64.b64encode(png.read_bytes()).decode()
    (assets / "offline_art.js").write_text(
        "// Made by import_art.py. Used only when the game is opened from disk.\n"
        "window.OFFLINE_ART = " + json.dumps(art, indent=0) + ";\n")


if __name__ == "__main__":
    inbox.mkdir(exist_ok=True)
    # Garden drawings (Garden…, UI_Draft…) are for import_garden.py, not dino art.
    psds = sorted(p for p in inbox.glob("*.psd") if not p.name.lower().startswith(("garden", "ui_draft", "ui draft")))
    # Poses with a wing size first (body-only poses borrow their wings), accessories last (fitted to the poses).
    psds.sort(key=lambda p: (p.stem.lower().endswith(("_placement", "_accessories")) or p.stem.lower().startswith("accessories"),
                             not p.stem.lower().endswith("_wings")))
    if psds:
        print(f"Importing {len(psds)} file(s):")
        done = inbox / "done"
        done.mkdir(exist_ok=True)
        for psd in psds:
            extra = accessory_name(psd)
            if psd.stem.lower().endswith("_placement"):
                imported = import_placements(psd)
            elif psd.stem.lower().endswith("_accessories"):
                imported = import_accessory_sheet(psd)
            elif psd.stem.lower().startswith("accessories"):
                imported = import_accessory_groups(psd)
            elif psd.stem.lower() in TOYS:
                imported = import_toy(psd, psd.stem.lower())
            elif psd.name.lower().startswith("accessory_color_grid"):
                imported = import_accessory_menu(psd)
            else:
                imported = import_accessory(psd, *extra) if extra else import_psd(psd)
            if imported:
                shutil.move(str(psd), done / psd.name)
    else:
        print("No PSDs in psd_inbox; refreshing the art lists only.")
    make_blinks()
    make_strains()
    borrow_spots()
    print("Poses in the game:")
    write_manifest()
    write_offline_art()
    print("Done. Reload the game to see the new art.")
