"""Builds the 3D models for Funky Dino World and saves them as .glb files
in godot/models/. Run it with Blender (no window opens):

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
        --python godot/tools/make_models.py

These are first-pass stand-ins shaped after the owner's 2D drawings (round
soft blobs, big heads, chunky legs, a ball on the tail). They're built from
metaballs, so every piece is smooth and round, which is what the toon outline
shader wants. Each moving part is its own object with its pivot where it
joins the body (legs at the hip, tail at its base, wings at the shoulder),
so the game can animate them without a skeleton.

Dino colors: dinos are painted with a hidden mask in the vertex colors
(red = the pale parts that take the tummy color, green = darker speckles).
The game's dino shader turns that into any color pair.

Coordinates here are Blender's: Z up, the dino faces -Y (toward the camera
in the game once exported).
"""

import colorsys
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt
from mathutils.kdtree import KDTree

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models")

# A metaball's surface sits at about 0.575 of its radius (stiffness 2,
# threshold 0.6), so sizes below are the surface radius we want.
SURFACE = 0.575
RESOLUTION = 0.035  # metaball mesh detail for dinos (smaller = finer)


# ---- Helpers ----

def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.metaballs, bpy.data.materials):
        for item in list(coll):
            coll.remove(item)


def meta_object(name, location=(0, 0, 0), resolution=RESOLUTION):
    mb = bpy.data.metaballs.new(name)
    mb.resolution = resolution
    mb.render_resolution = resolution
    mb.threshold = 0.6
    obj = bpy.data.objects.new(name, mb)
    obj.location = location
    bpy.context.scene.collection.objects.link(obj)
    return obj


def ball(obj, co, r, stiffness=2.0):
    el = obj.data.elements.new(type="BALL")
    el.co = co
    el.radius = r / SURFACE
    el.stiffness = stiffness
    return el


def ellipsoid(obj, co, radii, stiffness=2.0):
    """radii = surface radii along x, y, z."""
    big = max(radii)
    el = obj.data.elements.new(type="ELLIPSOID")
    el.co = co
    el.radius = big / SURFACE
    el.size_x, el.size_y, el.size_z = (r / big for r in radii)
    el.stiffness = stiffness
    return el


def chain(obj, points):
    """A smooth tube through (co, r) points: balls every little step."""
    for (a, ra), (b, rb) in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        steps = max(2, int((b - a).length / 0.03))
        for i in range(steps):
            t = i / steps
            ball(obj, a.lerp(b, t), ra + (rb - ra) * t)
    ball(obj, points[-1][0], points[-1][1])


def to_mesh(meta, name=None):
    """Turns a metaball object into a smooth mesh object (same pivot)."""
    target = name or meta.name
    meta.name = target + "_meta"   # free the name, so the mesh isn't called "Body.001"
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(meta.evaluated_get(dg))
    mesh.name = target
    obj = bpy.data.objects.new(target, mesh)
    obj.location = meta.location.copy()
    bpy.context.scene.collection.objects.link(obj)
    bpy.data.objects.remove(meta, do_unlink=True)
    mesh.shade_smooth()
    return obj


def bm_object(name, bm, location=(0, 0, 0), smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    bpy.context.scene.collection.objects.link(obj)
    if smooth:
        mesh.shade_smooth()
    return obj


def cone(name, base, tip, r, location=(0, 0, 0), segments=16):
    """A rounded horn from base to tip (in the object's space)."""
    bm = bmesh.new()
    base, tip = Vector(base), Vector(tip)
    length = (tip - base).length
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=r, radius2=r * 0.12, depth=length)
    # create_cone is centred on the origin along +Z: move it onto base → tip.
    axis = (tip - base).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(axis).to_matrix().to_4x4()
    for v in bm.verts:
        v.co = rot @ (v.co + Vector((0, 0, length / 2))) + base
    return bm_object(name, bm, location)


def paint(obj, fn):
    """Sets each vertex's color from fn(world_position, normal) -> (r,g,b,a)."""
    mesh = obj.data
    attr = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    mw = obj.matrix_world
    nw = mw.to_3x3()
    for v in mesh.vertices:
        attr.data[v.index].color = fn(mw @ v.co, (nw @ v.normal).normalized())
    mesh.color_attributes.active_color = attr
    mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")


def solid(rgb):
    return lambda p, n: (rgb[0], rgb[1], rgb[2], 1.0)


def material(obj, name):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def surface_point(target, origin, toward):
    """Where a ray from origin toward a point first hits the target mesh."""
    dg = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(target, dg)
    inv = target.matrix_world.inverted()
    o = inv @ Vector(origin)
    d = (inv @ Vector(toward) - o).normalized()
    hit, normal, _, _ = tree.ray_cast(o, d)
    if hit is None:
        return None, None
    mw = target.matrix_world
    return mw @ hit, (mw.to_3x3() @ normal).normalized()


def empty(name, location, parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = location
    bpy.context.scene.collection.objects.link(e)
    if parent:
        e.parent = parent
    return e


def parent_keep(child, parent):
    """Parents child to parent without moving it."""
    child.parent = parent
    child.matrix_parent_inverse = parent.matrix_world.inverted()


def apply_parent_inverse(obj):
    """Bakes the parent inverse into the local transform so exported
    positions are plain offsets from the parent."""
    mw = obj.matrix_world.copy()
    obj.matrix_parent_inverse.identity()
    obj.matrix_world = mw


GLOW_CELL = 2.4   # metres: a glowing part's light is gathered into one lamp per this much of it (strings and long strips get several)
GLOW_MOST = 3     # at most this many per model or piece (the nearest ones merge, whatever their colors)
GLOW_SKIP = ("NeonPlain_Step", "NeonPlain_Flowers", "NeonPlain_Lotus")   # glowing, but too small or too many to light things up


def glow_points(objs, origin, most=GLOW_MOST, by_hue=True):
    """Where the glowing ("Neon…") parts shine from, for the game's neon
    glow (scripts/glow.gd): their glowing points gathered into blobs about
    GLOW_CELL across, each [x, y, z, r, g, b] in the game's axes from
    `origin`, the color at full brightness."""
    cells = {}
    for o in objs:
        if o.type != "MESH" or not o.name.startswith("Neon") or o.name.startswith(GLOW_SKIP):
            continue
        me = o.data
        attr = me.color_attributes.get("Col")
        if attr is None:
            continue
        if attr.domain == "CORNER":
            per = {lp.vertex_index: attr.data[lp.index].color for lp in me.loops}
        else:
            per = {v.index: attr.data[v.index].color for v in me.vertices}
        mw = o.matrix_world
        for i, c in per.items():
            if c[3] < 0.5:   # (alpha 0: a part that doesn't glow)
                continue
            w = mw @ me.vertices[i].co - origin
            h, sat, _v = colorsys.rgb_to_hsv(*c[:3])
            hue = int(h * 6 + 0.5) % 6 if sat > 0.25 and by_hue else 6   # (pink and cyan bands stay pink and cyan, not lavender)
            key = tuple(math.floor(a / GLOW_CELL) for a in w) + (hue,)
            cell = cells.setdefault(key, [Vector((0, 0, 0)), Vector((0, 0, 0)), 0, hue])
            cell[0] += w
            cell[1] += Vector(c[:3])
            cell[2] += 1
    blobs = [[p / n, c / n, n, hue] for p, c, n, hue in cells.values()]
    merged = True
    while merged:   # (a blob cut in two by the grid: one again)
        merged = False
        for i in range(len(blobs)):
            for j in range(i + 1, len(blobs)):
                a, b = blobs[i], blobs[j]
                if a[3] == b[3] and (a[0] - b[0]).length < GLOW_CELL * 0.9:
                    n = a[2] + b[2]
                    blobs[i] = [(a[0] * a[2] + b[0] * b[2]) / n, (a[1] * a[2] + b[1] * b[2]) / n, n, a[3]]
                    del blobs[j]
                    merged = True
                    break
            if merged:
                break
    while len(blobs) > most:
        pairs = [(i, j) for i in range(len(blobs)) for j in range(i + 1, len(blobs))]
        i, j = min(pairs, key=lambda q: (blobs[q[0]][0] - blobs[q[1]][0]).length)
        a, b = blobs[i], blobs[j]
        n = a[2] + b[2]
        blobs[i] = [(a[0] * a[2] + b[0] * b[2]) / n, (a[1] * a[2] + b[1] * b[2]) / n, n, a[3]]
        del blobs[j]
    out = []
    for p, c, n, _h in blobs:
        c = c / max(max(c), 1e-3)
        out.append([round(p.x, 2), round(p.z, 2), round(-p.y, 2), round(c.x, 3), round(c.y, 3), round(c.z, 3)])
    return out


def descendants(o):
    out, stack = [], list(o.children)
    while stack:
        q = stack.pop()
        out.append(q)
        stack.extend(q.children)
    return out


def record_glows(root, filename):
    """Writes the model's glow points into models/glows.json (kept for the
    other models): "<file>" for a model, "<file>/<piece>" for each piece of
    a garden's scenery."""
    found = {}
    if filename.startswith("scenery_"):
        for pe in root.children:
            g = glow_points(descendants(pe), pe.matrix_world.translation.copy())
            if g:
                found[filename + "/" + pe.name] = g
    else:
        g = glow_points(descendants(root), root.matrix_world.translation.copy(), *((999, False) if filename.startswith("terrain") else (GLOW_MOST, True)))   # (the land's string lights: all of them, their bulbs' colors blended)
        if g:
            found[filename] = g
    path = os.path.join(OUT, "glows.json")
    table = {}
    if os.path.exists(path):
        with open(path) as fh:
            table = json.load(fh)
    table = {k: v for k, v in table.items() if k != filename and not k.startswith(filename + "/")}
    table.update(found)
    with open(path, "w") as fh:
        json.dump(dict(sorted(table.items())), fh, indent=0)


def export(root, filename):
    bpy.ops.object.select_all(action="DESELECT")
    stack = [root]
    while stack:
        o = stack.pop()
        o.select_set(True)
        if o.parent:
            apply_parent_inverse(o)
        stack.extend(o.children)
    bpy.context.view_layer.objects.active = root
    bpy.context.view_layer.update()
    record_glows(root, filename)
    path = os.path.join(OUT, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_vertex_color="ACTIVE",
        export_apply=False,
        export_morph=True,
        export_yup=True,
    )
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import accents
    accents.add(path)   # (a dino: where its accent color and nails show)
    print("wrote", path)


def near(p, center, r):
    return (Vector(p) - Vector(center)).length < r


# ---- Dinos ----
#
# Every dino is built on the baby, from the owner's baby paintover and 3D
# mock-up (paintover_refs/Baby_paintover.png): a big
# round head with a wide rounded snout, a thick neck flowing down from the
# back of the skull, a short loaf of a body on four fat stubby legs, a cream
# shield down the chest, a short tail tilted up to a ball, two plump petal
# wings on the shoulders, a rosy cheek and three speckles on each hip.
# A grown blob is the same model, just bigger (the game sizes it); the
# triceratops is the baby with the power hint built in plus its frill and
# horns (TRIKE); the other evolutions are the blob with one hint key at
# full strength until they have models of their own.
# Mask colors (vertex colors, recolored by the game's dino shader), painted
# as smooth ramps (EDGE) so color edges come out round:
#   R = cream chest and belly (and the trike's horns): the tummy color
#   G = darker speckles (the rosy cheek and the hip speckles)
#   B = the pale blue parts (wings, tail ball, tail heart): the accent color
#
# Evolution hints: the blob's body carries four shape keys ("power", "run",
# "swim", "fly"), each the body nudged toward what that stat evolves it into.
# A baby shows a mix of them by how it's being trained; an evolved stand-in
# shows its one key at full strength. The head stays about put in every key
# so the eyes still sit right.

HINTS = ("power", "run", "swim", "fly")
HEAD = Vector((0, -0.42, 1.05))      # center of the head (eyes and horns aim from here)
ACCENT = (0.0, 0.0, 1.0)             # mask color for the pale blue parts


def add_hint_keys(body, smooth=16):
    """Shape keys: the body's vertices moved onto each hint's surface
    (smooth: passes that even out the moves, so no stray specks show)."""
    body.shape_key_add(name="Basis", from_mix=False)
    nbrs = [[] for _ in body.data.vertices]
    for e in body.data.edges:
        a, b = e.vertices
        nbrs[a].append(b)
        nbrs[b].append(a)
    for hint in HINTS:
        m = meta_object("Hint", resolution=BABY["res"])
        body_elements(m, hint)
        target = to_mesh(m, "HintMesh")
        tree = BVHTree.FromObject(target, bpy.context.evaluated_depsgraph_get())
        key = body.shape_key_add(name=hint, from_mix=False)
        for v in body.data.vertices:
            p, n = v.co.copy(), v.normal.copy()
            # The nearest surface along the normal line, out or in (a ray
            # from outside can catch a longer snout first and fold the skin).
            hits = [h for h in (tree.ray_cast(p, n, 0.32)[0], tree.ray_cast(p, -n, 0.32)[0]) if h is not None]
            hit = min(hits, key=lambda h: (h - p).length) if hits else None
            if hit is None:
                hit = tree.find_nearest(p)[0]
            key.data[v.index].co = hit
        base = [v.co.copy() for v in body.data.vertices]
        delta = [key.data[i].co - base[i] for i in range(len(base))]
        for _ in range(smooth):
            delta = [d * 0.5 + sum((delta[j] for j in nb), Vector()) / len(nb) * 0.5 if nb else d
                     for d, nb in zip(delta, nbrs)]
        for i, d in enumerate(delta):
            # ...then back onto the hint's surface, so thin triangles don't fold.
            key.data[i].co = tree.find_nearest(base[i] + d)[0]
        bpy.data.objects.remove(target, do_unlink=True)


# Curling up to sleep, like a cat: the big head and short neck tip down and
# to the side as one piece, chin on the ground. They're told apart from the
# body by a slanted line through the neck ("plane": a point on it (y, z),
# its direction (y, z), and how soft the bend is). The game moves the eyes,
# horns and wings the same way (Tune.CURL and dino.gd's _curled, same
# numbers: keep them in step).
CURL = {"turn": 0.9, "out": 0.22, "drop": 0.40, "pivot_y": -0.25,
        "plane": (-0.10, 0.82, -0.406, 0.914, -0.05, 0.12),
        "pitch": 0.0, "pitch_at": (0.0, 0.0)}   # (a long neck also tips forward and down round pitch_at (y, z))
CURL_BABY = CURL
# Per species (each dino's own curl; the game's Tune.SPECIES "curl" has the same numbers).
CURLS = {
    "run_dino": {"turn": 0.85, "out": 0.24, "drop": 0.52, "pivot_y": -0.25,
                 "plane": (-0.20, 0.96, -0.406, 0.914, -0.06, 0.12), "pitch": 0.0, "pitch_at": (0.0, 0.0)},
    "swim_dino": {"turn": 0.95, "out": 0.14, "drop": 0.20, "pivot_y": -0.25,
                  "plane": (-0.25, 0.56, -0.30, 0.954, -0.02, 0.26), "pitch": 0.70, "pitch_at": (-0.25, 0.50)},
}


FRILL = None   # while a triceratops is built: its body without the frill (see frill_weight)


def frill_weight(p):
    """How much a point on the skin is frill (0 to 1): all of it turns with
    the head, though its lower lobes hang beside the shoulders."""
    if FRILL is None:
        return 0.0
    near, n, _i, _d = FRILL.find_nearest(p)
    return smoothstep(0.01, 0.08, (p - near).dot(n))


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def curled(p, extra=0.0, all_of_it=None):   # (extra: at least this much of the move, for the frill; all_of_it: exactly this much, wherever it is)
    y0, z0, ny, nz, lo, hi = CURL["plane"]
    w = max(extra, smoothstep(lo, hi, (p.y - y0) * ny + (p.z - z0) * nz)) if all_of_it is None else all_of_it
    py, pz = p.y, p.z
    if CURL["pitch"]:
        # The neck tips forward and down (more toward the head), round its base.
        b = CURL["pitch"] * w
        cy, cz = CURL["pitch_at"]
        dy, dz = py - cy, pz - cz
        py, pz = cy + dy * math.cos(b) - dz * math.sin(b), cz + dy * math.sin(b) + dz * math.cos(b)
    a = CURL["turn"] * w
    c, s_ = math.cos(a), math.sin(a)
    y = py - CURL["pivot_y"]
    return Vector((p.x * c - y * s_ + CURL["out"] * w, p.x * s_ + y * c + CURL["pivot_y"], pz - CURL["drop"] * w))


def add_curl_key(body):
    if not body.data.shape_keys:
        body.shape_key_add(name="Basis", from_mix=False)
    key = body.shape_key_add(name="curl", from_mix=False)
    for v in body.data.vertices:
        key.data[v.index].co = curled(v.co, frill_weight(v.co))


# The bonk (the Colosseum): the head swings back and forth on the neck, as one
# piece, round "pivot" (y, z). "plane" tells head from body like CURL's. Two
# shape keys make any angle exactly (a turn is sin * one move + (1 - cos) *
# another): the game sets swing_a to sin / SWING_A and swing_b to
# (1 - cos) / SWING_B (racer.gd), and moves the eyes and horns the same way
# (Tune.HEAD_SWING and Tune.SPECIES "swing", same numbers: keep them in step).
SWING_A, SWING_B = 0.4, 0.4
SWING = {"pivot": (-0.12, 0.74), "plane": (-0.10, 0.82, -0.406, 0.914, -0.12, 0.12)}
SWINGS = {
    "run_dino": {"pivot": (-0.20, 0.90), "plane": (-0.20, 0.96, -0.406, 0.914, -0.12, 0.12)},
    "swim_dino": {"pivot": (-0.25, 0.62), "plane": (-0.25, 0.56, -0.30, 0.954, -0.02, 0.26)},
}


def swung(p, a, b, swing, extra=0.0):
    y0, z0, ny, nz, lo, hi = swing["plane"]
    w = max(extra, smoothstep(lo, hi, (p.y - y0) * ny + (p.z - z0) * nz))
    y, z = p.y - swing["pivot"][0], p.z - swing["pivot"][1]
    return Vector((p.x, p.y + w * (-a * z - b * y), p.z + w * (a * y - b * z)))


def swing_moves(species):
    s = SWINGS.get(species, SWING)
    return {"swing_a": lambda p, extra=0.0: swung(p, SWING_A, 0.0, s, extra), "swing_b": lambda p, extra=0.0: swung(p, 0.0, SWING_B, s, extra)}


def add_swing_keys(body, species):
    for name, move in swing_moves(species).items():
        key = body.shape_key_add(name=name, from_mix=False)
        for v in body.data.vertices:
            key.data[v.index].co = move(v.co, frill_weight(v.co))


# The grown blob ("Big kid", the owner's pick from concepts/blob_growing_up, then
# with a bigger head on a smaller, stockier body: I in concepts/blob_first_design): a
# blob that grew up without a specialty. It's sculpted on its own from these
# numbers, and the baby's skin, legs, tail and clothes carry it as their "grown"
# shape: every point goes to the matching spot on that sculpture. The head itself
# only moves, so faces, glasses and hats stay as they are: the whole model is
# drawn "head" as big instead (Tune.GROWN.HEAD, the same number). Where the legs,
# wings, face and tail ball go is written to models/grown.json for the game
# (scripts/grown.gd). In m as it stands in the end (so after that "head" scaling).
GROWN = {"head": 1.08, "head_goes": (-0.03, 0.055),   # its size, and how far it moves (y, z)
         "chin": -0.0186,                   # asleep, its head comes down this much further: how much more it rose than its hips (Tune.GROWN.CHIN)
         # the lumps of the baby's body, and what each becomes: middle, radii
         "lumps": ((((0, 0.10, 0.49), (0.28, 0.39, 0.245)), ((0, 0.105, 0.515), (0.285, 0.36, 0.243))),
                   (((0, -0.10, 0.64), (0.19, 0.20, 0.17)), ((0, -0.14, 0.61), (0.205, 0.23, 0.21))),
                   (((0, -0.31, 0.50), (0.19, 0.23, 0.25)), ((0, -0.31, 0.52), (0.197, 0.213, 0.25))),
                   (((0, -0.36, 0.68), (0.16, 0.22, 0.16)), ((0, -0.365, 0.72), (0.172, 0.205, 0.17))),
                   (((0, -0.38, 0.86), (0.16, 0.21, 0.16)), ((0, -0.40, 0.88), (0.162, 0.205, 0.165)))),
         "more": (((0, 0.235, 0.565), (0.247, 0.24, 0.225)),),   # its rounded behind
         "under": ((((0, -0.22, 0.30), (0.14, 0.14, 0.20)), ((0, -0.215, 0.345), (0.14, 0.14, 0.17))),   # (these melt into the rest)
                   (((0, 0.34, 0.30), (0.14, 0.13, 0.18)), ((0, 0.325, 0.36), (0.143, 0.135, 0.165)))),
         "legs": {"F": (0.205, -0.205), "B": (0.22, 0.305)}, "hip": 0.315,
         "leg": (0.146, 0.114, 0.128),      # round the thigh, the ankle, the foot
         "haunch": {"F": (0.80, (0.133, 0.153, 0.17)), "B": (0.78, (0.15, 0.19, 0.195))},   # how far out, radii
         "tail": ((0, 0.395, 0.55), (0, 0.885, 0.81), (0, 0.05, -0.11), (0.185, 0.135, 0.093, 0.060, 0.038)),   # from, to, how its middle bends, radii
         "ball": 0.113, "shoulder": (-0.06, 0.74),
         # freckles down its back: x, how far back, radius
         "freckles": ((0.000, 0.05, 0.053), (0.128, 0.11, 0.045), (-0.118, 0.15, 0.051), (0.020, 0.22, 0.043),
                      (-0.226, 0.06, 0.032), (0.231, 0.03, 0.034), (0.160, 0.22, 0.030))}
TAIL_AT = (0.0, 0.33, 0.62, 0.86, 1.0)   # where along a tail its radii are (dino_tail)
SKINS = []      # while a blob is built: [(its points, how they lie, where they go), ...] of the body and each leg


def grown_move():
    """How far the head goes (on the model, before it's drawn "head" as big)."""
    y, z = GROWN["head_goes"]
    at = Vector((0, -0.42, 1.05))
    return (at + Vector((0, y, z))) / GROWN["head"] - at


def grown_lumps():
    """The lumps a blob is made of: [((middle, radii), (grown middle, radii)), ...], head and all."""
    G, out = GROWN, []
    for a, b in G["lumps"] + G["under"]:
        out.append(((Vector(a[0]), Vector(a[1])), (Vector(b[0]), Vector(b[1]))))
    for k, (x, y) in BABY["legs"].items():
        hx, hy = G["legs"][k[0]]
        far, r = G["haunch"][k[0]]
        out.append(((Vector((x * 0.93, y, BABY["hip_z"] + 0.07)), Vector(BABY["haunch"])),
                    (Vector((math.copysign(hx, x) * far, hy, G["hip"] + r[2] * 0.42)), Vector(r))))
    go = grown_move()
    for k in ("skull", "dome", "nape", "snout", "jaw"):
        c, r = face(CUTE_HEAD[k], "run_dino")
        out.append(((Vector(c), Vector(r)), ((Vector(c) + go) * G["head"], Vector(r) * G["head"])))
    return out


def grown_sculpture():
    """The grown blob's body, sculpted on its own (at the model's scale)."""
    G = GROWN
    m = meta_object("GrownBody", resolution=BABY["res"])
    for _a, (c, r) in grown_lumps()[:len(G["lumps"])]:
        ellipsoid(m, tuple(c), tuple(r))
    for c, r in G["more"]:
        ellipsoid(m, c, r)
    rest = grown_lumps()[len(G["lumps"]) + len(G["under"]):]
    for i, (_a, (c, r)) in enumerate(rest):
        k = (None,) * 4 + ("skull", "dome", "nape", "snout", "jaw")
        ellipsoid(m, tuple(c), tuple(r), stiffness=1.7 if i < 4 else HEAD_BLEND.get(k[i], 2.0))
    o = to_mesh(m, "GrownBody")
    for v in o.data.vertices:
        v.co = v.co / G["head"]
    return o


def grown_leg(back):
    """One of its legs, from the hip: thick at the thigh, narrowing to the ankle, on a round foot."""
    top, ankle, foot = GROWN["leg"]
    h = GROWN["hip"]
    top *= 1.1 if back else 1.0
    fz = foot * 0.80
    m = meta_object("GrownLeg")
    chain(m, [((0, 0, 0.04), top), ((0, -0.012 if back else 0.008, -h * 0.42), top * 0.45 + ankle * 0.55), ((0, 0.004, -h + fz + 0.03), ankle)])
    ellipsoid(m, (0, -0.014, -h + fz), (foot, foot * 1.20, fz))
    o = to_mesh(m, "GrownLeg")
    paint(o, solid((0, 0, 0)))
    add_toes(o, (foot, foot * 1.20, fz), h, y=-0.014)
    for v in o.data.vertices:
        v.co = v.co / GROWN["head"]
    return o


def tree_of(pts, faces):
    return BVHTree.FromPolygons([tuple(p) for p in pts], faces)


def settle(mesh, guess, target, which, times=12):
    """Lays the points `which` of a mesh, near `guess` already, onto a sculpture, evenly."""
    tree = tree_of([v.co for v in target.data.vertices], [tuple(f.vertices) for f in target.data.polygons])
    nbrs = {i: [] for i in which}
    for e in mesh.edges:
        a, b = e.vertices
        if a in nbrs and b in nbrs:
            nbrs[a].append(b)
            nbrs[b].append(a)
    off = {}
    for i in which:
        p, n = guess[i], mesh.vertices[i].normal
        hits = [q for q in (tree.ray_cast(p, n, 0.16), tree.ray_cast(p, -n, 0.16)) if q[0] is not None and q[1].dot(n) > 0.2]
        q = min(hits, key=lambda q: q[3])[0] if hits else tree.find_nearest(p)[0]
        off[i] = q - p
    for _ in range(times):
        off = {i: off[i] * 0.5 + sum((off[j] for j in nb), Vector()) / len(nb) * 0.5 if nb else off[i] for i, nb in nbrs.items()}
    return {i: tree.find_nearest(guess[i] + off[i])[0] for i in which}


def grown_skin(body):
    """Where each point of the baby's body goes."""
    lumps = grown_lumps()
    k, go = GROWN["head"], grown_move()
    guess = []
    for v in body.data.vertices:   # with the lumps it's nearest to
        at, all_ = Vector(), 0.0
        for (c, r), (c2, r2) in lumps:
            d = v.co - c
            w = 1.0 / (0.12 + (d.x / r.x) ** 2 + (d.y / r.y) ** 2 + (d.z / r.z) ** 2) ** 4
            at += (c2 + Vector((d.x * r2.x / r.x, d.y * r2.y / r.y, d.z * r2.z / r.z))) * w
            all_ += w
        guess.append(at / all_ / k)
    whole = grown_sculpture()
    lies = settle(body.data, guess, whole, range(len(guess)))
    bpy.data.objects.remove(whole, do_unlink=True)
    out = []
    for i, v in enumerate(body.data.vertices):
        up, fwd = v.co.z, -v.co.y
        w = max(smoothstep(0.82, 0.96, up), smoothstep(0.42, 0.58, fwd) * smoothstep(0.66, 0.76, up))   # (the head, muzzle and all)
        out.append(lies[i].lerp(v.co + go, w))
    return out


def grown_leg_skin(leg, back):
    """The same for a leg's points, from its hip: the skin onto the skin, each toe onto its toe."""
    target = grown_leg(back)
    red = lambda o: [i for i, c in enumerate(o.data.color_attributes["Col"].data) if c.color[0] > 0.5]
    toes, to = red(leg), red(target)
    assert len(toes) == len(to)
    h, h2 = BABY["hip_z"], GROWN["hip"] / GROWN["head"]
    r, r2 = BABY["leg_r"], GROWN["leg"][1] / GROWN["head"]
    guess = [Vector((v.co.x * r2 / r, v.co.y * r2 / r, v.co.z * (h2 / h if v.co.z < 0 else 1.3))) for v in leg.data.vertices]
    skin = sorted(set(range(len(guess))) - set(toes))
    lies = settle(leg.data, guess, target, skin)
    for i, j in zip(toes, to):
        lies[i] = target.data.vertices[j].co.copy()
    bpy.data.objects.remove(target, do_unlink=True)
    return [lies[i] for i in range(len(guess))]


def way_out(trees, p):
    """How far p is outside all of these skins (minus: inside one), and which way is out."""
    best = (9.0, Vector())
    for t in trees:
        at, n, _i, d = t.find_nearest(p)
        q = d if (p - at).dot(n) >= 0 else -d
        if q < best[0]:
            best = (q, n if d < 1e-5 else (p - at).normalized() * (1 if q >= 0 else -1))
    return best


def learn_growing(body, legs):
    """Works out how a blob's skin grows, for its clothes to go by (grown_cloth)."""
    SKINS.clear()
    faces = lambda o: [tuple(f.vertices) for f in o.data.polygons]
    SKINS.append(([v.co.copy() for v in body.data.vertices], faces(body), grown_skin(body)))
    for leg in legs:
        k = leg.name[3:]
        hip = Vector((*BABY["legs"][k], BABY["hip_z"]))
        x, y = GROWN["legs"][k[0]]
        hip2 = Vector((math.copysign(x, hip.x), y, GROWN["hip"])) / GROWN["head"]
        SKINS.append(([v.co + hip for v in leg.data.vertices], faces(leg), [q + hip2 for q in grown_leg_skin(leg, k[0] == "B")]))


def grown_cloth(obj, off, leg=0, pts=None, start=None):
    """Where the points of something it wears go once it's grown: along with the
    skin near them, evenly, and no closer to it than they were. off: from the
    object's own points to the model's; leg: the one (in SKINS) a trouser leg is on.
    pts: where its points are, if not as it stands (blob_evolutions.py). start: how far each goes before it's fitted
    to the skin, snugly, if not along with the skin near it (a scarf on a neck that stretches: swim_evolutions.py)."""
    pts = pts or [v.co + off for v in obj.data.vertices]
    near = {}
    for i in {0, leg}:
        a, f, b = SKINS[i]
        kd = KDTree(len(a))
        for j, q in enumerate(a):
            kd.insert(q, j)
        kd.balance()
        near[i] = (kd, [y - x for x, y in zip(a, b)], tree_of(a, f), tree_of(b, f))

    def on_leg(p):   # (its trouser leg goes over onto the body at the top)
        return 1.0 - smoothstep(BABY["hip_z"] - 0.02, BABY["hip_z"] + 0.14, p.z) if leg else 0.0

    def moved(p, i):
        kd, by, _w, _n = near[i]
        go, all_ = Vector(), 0.0
        for _co, j, d in kd.find_n(p, 24):
            w = 1.0 / (0.02 + d) ** 2
            go += by[j] * w
            all_ += w
        return go / all_
    go = start or [moved(p, leg).lerp(moved(p, 0), 1.0 - on_leg(p)) for p in pts]
    nbrs = [[] for _ in pts]
    for e in obj.data.edges:
        x, y = e.vertices
        nbrs[x].append(y)
        nbrs[y].append(x)

    def even(ds, times):
        for _ in range(times):
            ds = [d * 0.4 + sum((ds[j] for j in nb), Vector()) * (0.6 / len(nb)) if nb else d for d, nb in zip(ds, nbrs)]
        return ds
    loose = obj.name[4:] in ("swim_ring", "tutu")   # (round its legs as well)
    round_ = [(tree_of(a, f), tree_of(b, f)) for a, f, b in SKINS] if loose else []
    go = even(go, 10)
    for times in ((40, 30, 20, 12, 6) if loose else (30, 20, 12, 6, 2) if start else (6, 2, 0)):   # (off the skin, as far as it was on the baby)
        push = []
        for p, d in zip(pts, go):
            i = leg if on_leg(p) > 0.5 else 0
            far = min(way_out([w for w, _n in round_] or [near[i][2]], p)[0], 0.07)
            now, n = way_out([n for _w, n in round_] or [near[i][3]], p + d)
            push.append(n * max(-0.06, min(far - now, 0.06)) if far > 0.0 and (now < far or start) else Vector())
        go = [d + q for d, q in zip(go, even(push, times))]
    return [p + d for p, d in zip(pts, go)]


def grown_asleep(g, w):
    """Where a point that's at g once it's grown goes, curled up asleep (w: how much of the head's move it makes)."""
    global CURL
    was, m = CURL, grown_move()
    CURL = dict(CURL, pivot_y=CURL["pivot_y"] + m.y, drop=CURL["drop"] + GROWN["chin"])
    out = curled(g, 0.0, w)
    CURL = was
    return out


def add_grown_keys(body):
    """"grown", and "grown_curl": what that changes about curling up."""
    y0, z0, ny, nz, lo, hi = CURL["plane"]
    a = body.shape_key_add(name="grown", from_mix=False)
    b = body.shape_key_add(name="grown_curl", from_mix=False)
    for v, g in zip(body.data.vertices, SKINS[0][2]):
        p = v.co.copy()
        w = smoothstep(lo, hi, (p.y - y0) * ny + (p.z - z0) * nz)
        a.data[v.index].co = g
        b.data[v.index].co = p + (grown_asleep(g, w) - g) - (curled(p) - p)


def add_grown_leg_keys(legs):
    """The legs' own "grown" shape, and the trouser legs' on them."""
    for i, (leg, (_a, _f, b)) in enumerate(zip(legs, SKINS[1:]), 1):
        hip = Vector((*BABY["legs"][leg.name[3:]], BABY["hip_z"]))
        x, y = GROWN["legs"][leg.name[3]]
        hip2 = Vector((math.copysign(x, hip.x), y, GROWN["hip"])) / GROWN["head"]
        for o in [leg] + [c for c in leg.children if c.type == "MESH" and not c.name.startswith("Evo_")]:
            off = o.matrix_world.translation - hip
            if not o.data.shape_keys:
                o.shape_key_add(name="Basis", from_mix=False)
            key = o.shape_key_add(name="grown", from_mix=False)
            for j, q in enumerate(b if o is leg else grown_cloth(o, off + hip, i)):
                key.data[j].co = q - hip2 - off


def grown_freckles(body):
    """The freckles only a grown blob has: kept in the skin's alpha (1: none), shown by toon_dino.gdshader."""
    col = body.data.color_attributes["Col"]
    at = [q * GROWN["head"] for q in SKINS[0][2]]
    top = [i for i, v in enumerate(body.data.vertices) if v.normal.z > 0.1 and 0.55 < at[i].z < 1.05 and at[i].y > -0.15]
    spots = []
    for x, back, r in GROWN["freckles"]:
        i = min(top, key=lambda i: (at[i].x - x) ** 2 + (at[i].y - back) ** 2)
        spots.append((at[i], r))
    for i, p in enumerate(at):
        k = max(ramp(r - (p - c).length) for c, r in spots)
        if k > 0.0:
            c = col.data[i].color
            col.data[i].color = (c[0], c[1], c[2], 1.0 - k)


def grown_tail_at(p):
    """The same for a point on the tail, from where the tail joins."""
    ax = Vector(BABY["tail_tip"]) - Vector(BABY["tail_base"])
    L = ax.length
    ax.normalize()
    a, b, bend, radii = GROWN["tail"]
    to, bend = Vector(b) - Vector(a), Vector(bend)
    t = p.dot(ax) / L
    side = p - ax * (L * t)
    s = max(0.0, min(1.0, t))

    def thick(rs):
        for (t0, r0), (t1, r1) in zip(zip(TAIL_AT, rs), list(zip(TAIL_AT, rs))[1:]):
            if s <= t1:
                return r0 + (r1 - r0) * (s - t0) / (t1 - t0)
    k = thick(radii) / thick(BABY["tail_r"])
    run = (to + bend * math.pi * math.cos(math.pi * s)).normalized()
    mid = to * s + bend * math.sin(math.pi * s) + run * ((t - s) * L * k)
    up = side.dot(Vector((0, -ax.z, ax.y)))
    return (mid + (Vector((side.x, 0, 0)) + Vector((0, -run.z, run.y)) * up) * k) / GROWN["head"]


def grown_tail(tail):
    """The tail's own "grown" shape (from its base)."""
    tail.shape_key_add(name="Basis", from_mix=False)
    key = tail.shape_key_add(name="grown", from_mix=False)
    for v in tail.data.vertices:
        key.data[v.index].co = grown_tail_at(v.co)


def write_grown(wings):
    """models/grown.json: how far the parts that aren't skin go, for the game (in
    the models' own axes). wings: (where a wing joins the baby, and the grown one)."""
    k = GROWN["head"]
    a, b, bend, _r = GROWN["tail"]
    to, bend = Vector(b) - Vector(a), Vector(bend)
    last = (to - (to * TAIL_AT[3] + bend * math.sin(math.pi * TAIL_AT[3]))).normalized()
    g = lambda q: [round(q.x, 4), round(q.z, 4), round(-q.y, 4)]
    out = {"head": g(grown_move()), "tail": g(Vector(a) / k - Vector(BABY["tail_base"])),
           "ball": g((to + last * GROWN["ball"] * 0.6) / k),   # (from where the tail joins)
           "ball_size": round(GROWN["ball"] / k / BABY["tail_ball"], 4),
           "hips": [BABY["hip_z"], round(GROWN["hip"] / k, 4)]}
    for n, (x, y) in BABY["legs"].items():
        x2, y2 = GROWN["legs"][n[0]]
        out["Leg" + n] = g(Vector((math.copysign(x2, x), y2, GROWN["hip"])) / k - Vector((x, y, BABY["hip_z"])))
    d = wings[1] - wings[0]
    for s, n in ((-1, "WingL"), (1, "WingR")):
        out[n] = g(Vector((abs(wings[1].x) * s - abs(wings[0].x) * s, d.y, d.z)))
    json.dump(out, open(os.path.join(OUT, "grown.json"), "w", newline="\n"), indent=1, sort_keys=True)


def grown_wing_roots(body):
    """Where the right wing joins, on the baby and once it's grown."""
    out = []
    for pts, (y, z), k in ((SKINS[0][0], BABY["shoulder"], 1.0), (SKINS[0][2], GROWN["shoulder"], GROWN["head"])):
        t = tree_of(pts, SKINS[0][1])
        hit, n, _i, _d = t.ray_cast(Vector((0.9, y / k, z / k)), Vector((-1, 0, 0)))
        out.append(hit - n * 0.025)
    return out


def heart_object(name, location, size):
    """A puffy pillow heart standing in the XZ plane (its face toward -Y,
    the front), painted with R + B both on: the shader's pink heart."""
    n, rings = 48, 7
    outline = []
    for i in range(n):
        t = i / n * math.tau
        x = 16 * math.sin(t) ** 3
        z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        outline.append(Vector((x, z + 2.0)) / 16.0 * size)
    bm = bmesh.new()
    depth = 0.55 * size
    sides = []
    for side in (-1, 1):
        rows = []
        for k in range(rings):
            f = 1.0 - k / rings                      # 1 at the edge, toward 0 in the middle
            puff = depth * math.sqrt(max(0.0, 1.0 - f * f))
            rows.append([bm.verts.new((p.x * f, side * puff, p.y * f)) for p in outline] if k else None)
        tip = bm.verts.new((0, side * depth, outline[0].y * 0.0 + 0.0))
        sides.append((rows, tip))
    edge = [bm.verts.new((p.x, 0, p.y)) for p in outline]
    for side_i, (rows, tip) in enumerate(sides):
        rows[0] = edge
        for k in range(rings - 1):
            a_, b_ = rows[k], rows[k + 1]
            for i in range(n):
                q = (a_[i], a_[(i + 1) % n], b_[(i + 1) % n], b_[i])
                bm.faces.new(q if side_i else q[::-1])
        last = rows[-1]
        for i in range(n):
            tri = (last[i], last[(i + 1) % n], tip)
            bm.faces.new(tri if side_i else tri[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    heart = bm_object(name, bm, location=location)
    paint(heart, solid((1.0, 0.0, 1.0)))
    material(heart, "Skin")
    return heart


def oriented(m, center, radii, frame, stiffness=2.0):
    """An ellipsoid turned to a frame (length, width, thin axes)."""
    big = max(radii)
    el = m.data.elements.new(type="ELLIPSOID")
    el.co = center
    el.radius = big / SURFACE
    el.size_x, el.size_y, el.size_z = (r / big for r in radii)
    el.stiffness = stiffness
    el.rotation = Matrix(frame).transposed().to_quaternion()
    return el


# Faces slimmer than drawn: each head piece (skull, dome, snout, jaw,
# nose) is this much as wide as written. The owner loves the run dino's
# face at 0.9, and the blob, triceratops and flyno wear that same head
# (CUTE_HEAD, below RUN; the flyno has its own, FLY_HEAD).
# The swim dino isn't slimmed. 1.0 = as written.
FACE_SLIM = {"run_dino": 0.9}   # (the blob, triceratops and flyno wear the run dino's head: CUTE_HEAD)


def face(part, species):
    """A head piece (center, radii), slimmed side to side by FACE_SLIM."""
    co, (rx, ry, rz) = part
    return co, (rx * FACE_SLIM.get(species, 1.0), ry, rz)


# The baby's shape, the base of every dino (Blender: z up, facing -y).
BABY = {
    "res": 0.024,                                     # body mesh detail (finer than the grown dinos': round speckles)
    "skull": ((0, -0.46, 1.04), (0.37, 0.29, 0.285)), # the big round head (wider than the body)
    "cheeks": ((0, -0.56, 0.88), (0.31, 0.21, 0.15)), # full round cheeks and jaw under it
    "dome": ((0, -0.38, 1.08), (0.32, 0.24, 0.24)),   # back of the skull, flowing into the neck
    "snout": ((0, -0.75, 0.94), (0.27, 0.19, 0.195)),   # wide, rounded snout
    "neck": (((0, -0.36, 0.68), (0.16, 0.22, 0.16)), ((0, -0.38, 0.86), (0.16, 0.21, 0.16))),  # short and thick
    "chest": ((0, -0.31, 0.50), (0.19, 0.23, 0.25)),  # upright chest under the jaw
    "chest_low": ((0, -0.22, 0.30), (0.14, 0.14, 0.20)),  # ...reaching down between the front legs
    "rump_low": ((0, 0.34, 0.30), (0.14, 0.13, 0.18)),    # and the rump between the back legs
    "torso": ((0, 0.10, 0.49), (0.28, 0.39, 0.245)),  # a short loaf of a body, widest low down
    "shoulders": ((0, -0.10, 0.64), (0.19, 0.20, 0.17)),  # the back rising into the neck, where the wings sit
    "hip_z": 0.30,                                    # where the legs join
    "legs": {"FL": (-0.235, -0.19), "FR": (0.235, -0.19), "BL": (-0.235, 0.30), "BR": (0.235, 0.30)},
    "haunch": (0.135, 0.155, 0.15),                   # the body swelling over each leg's top (radii)
    "leg_r": 0.105,                                   # stubby legs, a bit slimmer than the first paintover (flaring a little at the top)...
    "foot": (0.115, 0.145, 0.10),                     # ...with round bottoms (radii x, y, z)
    "tail_base": (0, 0.36, 0.49),                     # the tail's wag pivot
    "tail_tip": (0, 0.77, 0.80),                      # tilted up, the ball sits just past here
    "tail_r": (0.18, 0.125, 0.075, 0.045, 0.03),      # its thickness from base to tip
    "tail_ball": 0.105,
    "eye_aim": (0.7, -0.35, 0.0),                     # where the eyes sit (from HEAD)
    "eye": ((0.035, 0.052, 0.074), 0.056, 0.027),     # eye radii (depth, width, height); teardrop top (height, radius)
    "cheek": ((0.62, -0.06, -0.13), (0.06, 0.075, 0.045)),  # the rosy cheek: where (from HEAD), radii
    "speckles": ((0.34, 0.62, 0.030), (0.38, 0.55, 0.019), (0.24, 0.57, 0.025)),   # on each hip: y, z, radius
    "shoulder": (-0.03, 0.70),                        # where the wings sit on the side of the shoulders (y, z)
    "wing_up": (0.68, 0.10, 0.73),                    # the wings' main direction: out, back, up
}

# Wing stages, from the owner's wing drawing (drafts: concepts/wings, take B):
# a smooth, arched front edge up to one big round tip, then soft round
# "swoops" down the back, each smaller than the last. A growing wing gains
# another swoop at each stage: nub, small and medium are traced from the
# drawing and big goes one further. All in drawing px, (back, up) from where
# the wing joins: the front edge, the round tip, then a list per swoop,
# starting at the notch before it.
WING_PX = 0.0031       # metres per drawing px
WING_SHAPES = {
    "nub": {"front": [(0, 0), (28, 25), (62, 42)], "tip": [(88, 36), (97, 16)],
            "swoops": [[(72, -6), (58, -25), (34, -31), (12, -18)]]},
    "small": {"front": [(0, 0), (38, 44), (84, 78)], "tip": [(114, 72), (126, 46)],
              "swoops": [[(105, 24), (103, 6), (84, -5)], [(66, -5), (48, -15), (26, -17), (9, -8)]]},
    "medium": {"front": [(0, 0), (46, 68), (92, 128)], "tip": [(122, 142), (154, 122), (158, 90)],
               "swoops": [[(134, 64), (153, 42), (150, 14), (138, 0)], [(118, -5), (106, -21), (76, -29)],
                          [(58, -23), (42, -28), (22, -23), (7, -10)]]},
    "big": {"front": [(0, 0), (58, 96), (112, 178)], "tip": [(152, 206), (198, 190), (210, 148)],
            "swoops": [[(182, 110), (210, 84), (208, 42), (190, 22)], [(166, 14), (164, -10), (140, -28), (118, -28)],
                       [(103, -23), (90, -36), (66, -39)], [(50, -32), (36, -36), (18, -28), (6, -12)]]},
}
WING_STAGE_NAMES = ["nub", "small", "medium", "big"]
# Standing in 3D: turned up a little (degrees) and sized, so the small ones
# perch on the back like the drawn ones.
WING_PERCH = {"nub": (20, 1.22), "small": (15, 1.16), "medium": (9, 1.05), "big": (7, 1.0)}
WING_RAISE = 0.055     # where they join, raised (m)
WING_NOTCH = 0.45      # how filled in the notches are: 0 cuts, as drawn … 1 gone
WING_ARCH = 0.075      # how far the front edge arches forward (share of the wing's length)
EDGE = 12.0   # how sharp painted edges are: the mask is a smooth ramp, so edges come out round, not stair-stepped

# The triceratops: the baby's body with the power hint built in (chunky),
# a big rounded frill behind the head with bumps round its top, and three
# cream horns. Horns: (name, ray from, ray toward: where it sits on the
# head; its tip from there; base radius).
TRIKE = {
    # The frill, from the owner's paintover (paintover_refs/Triceratops_frill_paintover.png):
    # not a plate behind the head but the face itself flaring up, out and
    # back into big soft lobes: one on top, one down each side by the cheek.
    "face": ((0, -0.50, 1.04), (0.25, 0.22)),   # the ring where it leaves the face: center, radii (x, z)
    "rim": ((0, 1.02), 0.27, -0.23),            # its edge between lobes: center (x, z), how far out, y
    # Lobes: angle round the head (degrees, 90 = up), half its width, then at
    # its middle: how far out, and y (bigger = swept further back).
    "lobes": ((90, 47, 0.50, -0.04), (0, 45, 0.45, 0.11), (180, 45, 0.45, 0.11)),   # (all the way round 0.06 shorter than first drawn, so its round edge stops just short of the wings)
    "bulge": (0.05, 0.10),                      # (at the sides, on top) it curves up and out on the way (a dome, not a straight cone)
    "thick": (0.066, 0.058),                    # at the face, at the edge
    "wings": {"shoulder": (0.14, 0.66), "wing_up": (0.60, 0.55, 0.58), "lean": 8},   # a little further back and lower than the blob's, tipped back 8 degrees: just clear of the frill, flapping or not
    "horns": (("HornL", (-0.14, -0.65, 1.8), (-0.14, -0.63, 1.0), (-0.03, -0.05, 0.28), 0.078),   # standing up straight
              ("HornR", (0.14, -0.65, 1.8), (0.14, -0.63, 1.0), (0.03, -0.05, 0.28), 0.078),
              ("HornNose", (0, -0.86, 1.5), (0, -0.83, 0.9), (0, -0.09, 0.14), 0.052)),
}


def frame_of(species):
    """The body's measurements: the baby's (BABY), with a species' own on top
    (its spec's "frame": the flyno is leaner and longer)."""
    return dict(BABY, **SPECS.get(species, {}).get("frame", {}))


def body_elements(m, hint=None, species="blob", bare=False):   # (bare: a triceratops without its frill)
    BABY = frame_of(species)
    trike = species == "triceratops"
    if trike:
        hint = "power"
    torso, chest = BABY["torso"][1], BABY["chest"][1]
    if hint == "run":
        torso = (0.25, 0.42, 0.20)                       # sleek
    elif hint == "swim":
        torso = (0.32, 0.40, 0.20)                       # wide and low
    elif hint == "power":
        torso, chest = (0.30, 0.39, 0.24), (0.25, 0.24, 0.26)   # chunky
    if trike:
        torso, chest = TRIKE.get("lumps", (torso, chest))   # (its second evolutions: trike_evolutions.py)
    elif hint == "fly":
        torso = (0.27, 0.36, 0.215)                      # light
    ellipsoid(m, BABY["torso"][0], torso)
    for part in BABY.get("more", ()):
        ellipsoid(m, *part)
    # Haunches and shoulders swelling down over the top of each leg, so
    # the legs grow out of the body instead of hanging under it.
    hx, hy, hz = BABY["haunch"]
    for k, (x, y) in BABY["legs"].items():
        ellipsoid(m, (x * 0.93, y, BABY["hip_z"] + 0.07), BABY.get("thigh", (hx, hy, hz)) if k[0] == "B" else (hx, hy, hz), stiffness=1.8)
    ellipsoid(m, *BABY["shoulders"])
    ellipsoid(m, BABY["chest"][0], chest)
    ellipsoid(m, *BABY["chest_low"])
    ellipsoid(m, *BABY["rump_low"])
    for co, radii in BABY["neck"]:
        ellipsoid(m, co, radii)
    if species == "flyno":
        for k, part in zip(("skull", "dome", "nape", "jaw", "snout", "nose"), FLY_HEAD):
            ellipsoid(m, *face(part, "run_dino"), stiffness=HEAD_BLEND.get(k, 2.0))
        return
    for k in ("skull", "dome", "nape", "snout", "jaw"):   # the run dino's head (CUTE_HEAD)
        part = TRIKE_SNOUT if (k == "snout" and trike) else CUTE_HEAD[k]
        ellipsoid(m, *face(part, "run_dino"), stiffness=HEAD_BLEND.get(k, 2.0))
    if trike:
        if not bare:
            frill(m)
    elif hint == "power":
        # A little frill ridge on the back of the head and two brow nubs.
        ellipsoid(m, (0, -0.09, 1.13), (0.23, 0.06, 0.16), stiffness=1.4)   # (moved in with the head's back)
        for i in range(3):
            a = math.radians(40 + i * 50)
            ball(m, (0.20 * math.cos(a), -0.08, 1.13 + 0.15 * math.sin(a)), 0.06, stiffness=1.4)
        for sx in (-1, 1):
            ball(m, (sx * 0.12, -0.60, 1.20), 0.055)
    elif hint == "fly":
        # A soft crest tuft on top of the head.
        for co, r in (((0, -0.42, 1.39), 0.08), ((0, -0.30, 1.38), 0.07), ((0, -0.17, 1.31), 0.055)):
            ball(m, co, r)
    elif hint == "swim":
        # A fin ridge down the back.
        for i in range(5):
            ball(m, (0, -0.02 + i * 0.09, 0.71 - i * 0.012), 0.062 - i * 0.006)


def frill(m):
    """The triceratops's frill: the face flaring out into soft lobes (TRIKE)."""
    T = TRIKE
    (fx, fy, fz), (frx, frz) = T["face"]
    (cx, cz), r0, y0 = T["rim"]
    lo = min(a - w for a, w, _, _ in T["lobes"])
    hi = max(a + w for a, w, _, _ in T["lobes"])
    n = 72
    for i in range(n + 1):
        deg = lo + (hi - lo) * i / n
        out, y = r0, y0
        for a, w, far, back in T["lobes"]:
            k = math.sqrt(max(0.0, 1.0 - ((deg - a) / w) ** 2))   # (each lobe's edge is round)
            if k > 0.0:
                out, y = r0 + (far - r0) * k, y0 + (back - y0) * k
        q = math.radians(deg)
        c, s = math.cos(q), math.sin(q)
        face_at = Vector((fx + frx * c, fy, fz + frz * s))
        edge = Vector((cx + out * c, y, cz + out * s))
        for j in range(11):
            t = j / 10
            p = face_at.lerp(edge, t) + Vector((c, 0, s)) * (T["bulge"][0] + (T["bulge"][1] - T["bulge"][0]) * max(0.0, s) ** 2) * math.sin(math.pi * t ** 0.8)
            ball(m, p, T["thick"][0] + (T["thick"][1] - T["thick"][0]) * t, stiffness=T.get("stiff", 1.0))


def ramp(d):
    """A signed distance (+ inside) as a mask value, 0.5 right on the edge."""
    return max(0.0, min(1.0, 0.5 + EDGE * d))


def dino_body(species):
    BABY = frame_of(species)
    m = meta_object("Body", resolution=BABY["res"])
    body_elements(m, species=species)
    body = to_mesh(m)

    # The rosy cheek (an oval) and three speckles on each hip, on the skin.
    ovals, spots = [], []
    for s in (-1, 1):
        aim, radii = (TRIKE_FACE if species == "triceratops" else CUTE_FACE)["cheek"]
        hit, _ = surface_point(body, HEAD + Vector((s * aim[0], aim[1], aim[2])), HEAD)
        if hit:
            ovals.append((hit, Vector(radii)))
        for y, z, r in BABY["speckles"]:
            hit, _ = surface_point(body, (s * 0.8, y, z + 0.1), (0, y, z - 0.1))
            if hit:
                spots.append((hit, r))

    def shield(z):
        """Half-width of the cream chest: rounded under the jaw, widest at the
        chest, coming to a point between the front legs."""
        if z > 0.45:
            return 0.15 * math.sqrt(max(0.0, 1.0 - ((z - 0.45) / 0.40) ** 2))
        return 0.15 * max(0.0, (z - 0.05) / 0.40) ** 0.75

    def mask(p, n):
        pale = 0.0
        # The cream shield down the front, from under the jaw to between the front legs.
        if p.y < -0.08 and (n.y < -0.2 or (n.z < -0.5 and p.z < 0.4)):
            pale = ramp(min(shield(p.z) - abs(p.x), 0.725 - p.z))
        # ...and the tummy, seen between the legs.
        if -0.12 < p.y < BABY["legs"]["BL"][1] - 0.02 and n.z < -0.55:
            pale = max(pale, ramp(min(0.30 - p.z, 0.15 - abs(p.x))))
        speck = 0.0
        for c, radii in ovals:
            q = p - c
            d = math.sqrt((q.x / radii.x) ** 2 + (q.y / radii.y) ** 2 + (q.z / radii.z) ** 2)
            speck = max(speck, ramp((1.0 - d) * radii.z))
        for c, r in spots:
            speck = max(speck, ramp(r - (p - c).length))
        return (pale, speck, 0.0, 1.0)

    paint(body, mask)
    material(body, "Skin")
    if species == "blob":
        add_hint_keys(body)
    return body


# Three little toes on the front of each foot, in the horns' color (accents.py; every dino
# but the swim dino; the owner's wish). For a blob's foot, in m: how far round
# the foot the outer ones sit (radians), how high, radii (across, up, along).
TOES = {"around": 0.62, "up": 0.050, "size": (0.036, 0.040, 0.030), "for": 0.115}


def add_toes(leg, foot, h, color=(1.0, 0.0, 0.0), y=-0.008):
    """foot: its radii; h: how far the ground is below the hip; y: the foot's middle.
    Part of the leg's own mesh, so they cost nothing extra to draw."""
    k = foot[0] / TOES["for"]
    skin = BVHTree.FromObject(leg, bpy.context.evaluated_depsgraph_get())
    bm = bmesh.new()
    bm.from_mesh(leg.data)
    col = bm.verts.layers.float_color.get("Col")
    for a in (-TOES["around"], 0.0, TOES["around"]):
        d = Vector((math.sin(a), -math.cos(a), 0))
        c = Vector((0, y, -h + TOES["up"] * k))
        hit = skin.ray_cast(c + d * 0.5, -d)[0] or c + d * foot[1]
        made = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=7, radius=1.0)["verts"]
        turn = Matrix.Rotation(-a * 0.6, 3, "Z")
        for v in made:
            q = Vector((v.co.x * TOES["size"][0], v.co.y * TOES["size"][2], v.co.z * TOES["size"][1])) * k
            v.co = hit - d * 0.006 * k + turn @ q
            v[col] = color + (1.0,)
        for f in {f for v in made for f in v.link_faces}:
            f.smooth = True
    bm.to_mesh(leg.data)
    bm.free()


def dino_leg(name, hip, species="blob", toes=True):
    """A fat stubby column with a round bottom."""
    BABY = frame_of(species)
    m = meta_object(name, location=hip)
    h, r = hip[2], BABY["leg_r"]
    fx, fy, fz = BABY["foot"]
    chain(m, [((0, 0, 0.05), r * 1.18), ((0, -0.003, -h * 0.4), r * 1.02), ((0, -0.005, -h + fz + 0.02), r * 0.96)])
    ellipsoid(m, (0, -0.008, -h + fz), (fx, fy, fz))
    leg = to_mesh(m)
    paint(leg, solid((0, 0, 0)))
    material(leg, "Skin")
    if toes:
        add_toes(leg, BABY["foot"], h)
    return leg


def dino_tail(spec=None):
    spec = spec or BABY
    base = Vector(spec["tail_base"])
    tip = Vector(spec["tail_tip"]) - base
    bend = Vector(spec.get("tail_bend", (0, 0, 0)))   # pushes the middle of the tail (a gentle curve)
    m = meta_object("Tail", location=base)
    rs = spec["tail_r"]
    pts = [Vector((0, -0.04, -0.02))] + [tip * t + bend * math.sin(math.pi * t) for t in (0.33, 0.62, 0.86, 1.0)]
    chain(m, [(tuple(p), r) for p, r in zip(pts, rs)])
    tail = to_mesh(m)
    pale = spec.get("tail_pale")   # a pale underside (run dino)

    def mask(p, n):
        if pale and n.z < -0.25:
            return (ramp((-n.z - 0.25) * 0.35), 0.0, 0.0, 1.0)
        return (0.0, 0.0, 0.0, 1.0)
    paint(tail, mask)
    material(tail, "Skin")
    # The tail ball (pale): its own object so it can bounce and swap for the heart.
    r = spec["tail_ball"]
    d = (pts[-1] - pts[-2]).normalized()
    tb = meta_object("TailBall", location=base + pts[-1] + d * (r * 0.6), resolution=0.015)
    ball(tb, (0, 0, 0), r)
    if spec.get("tail_puff"):   # a puffball: little tufts all round it
        for i in range(14):
            a = i * 2.39996        # golden angle: evenly spread
            zc = 1.0 - 2.0 * (i + 0.5) / 14
            rr = math.sqrt(1 - zc * zc)
            ball(tb, (r * 0.72 * rr * math.cos(a), r * 0.72 * rr * math.sin(a), r * 0.72 * zc), r * 0.42, stiffness=2.6)
    tball = to_mesh(tb)
    paint(tball, solid(ACCENT))
    material(tball, "Skin")
    parent_keep(tball, tail)
    heart = heart_object("TailHeart", tball.location, r * 1.45)
    parent_keep(heart, tail)
    return tail


def wing_curve(points, n=7):
    """A smooth closed outline through the points, sharp at the notches."""
    P = [Vector((p[0], p[1])) for p in points]
    sharp = [len(p) > 2 for p in points]
    out, N = [], len(P)
    for i in range(N):
        p1, p2 = P[i], P[(i + 1) % N]
        p0 = P[i - 1] if not sharp[i] else p1 - (p2 - p1) * 0.4
        p3 = P[(i + 2) % N] if not sharp[(i + 1) % N] else p2 + (p2 - p1) * 0.4
        for j in range(n):
            t = j / n
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return out


def in_loop(p, loop):
    c = False
    for a, b in zip(loop, loop[1:] + loop[:1]):
        if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
            c = not c
    return c


def loop_dist(p, loop):
    best = 1e9
    for a, b in zip(loop, loop[1:] + loop[:1]):
        d = b - a
        t = max(0.0, min(1.0, (p - a).dot(d) / max(1e-9, d.length_squared)))
        best = min(best, (p - a - d * t).length)
    return best


def even_points(pts, n):
    """n + 1 points spaced evenly along a line of points."""
    d = [0.0]
    for a, b in zip(pts, pts[1:]):
        d.append(d[-1] + (b - a).length)
    out, k = [], 0
    for i in range(n + 1):
        t = d[-1] * i / n
        while k < len(d) - 2 and d[k + 1] < t:
            k += 1
        out.append(pts[k].lerp(pts[k + 1], (t - d[k]) / max(1e-9, d[k + 1] - d[k])))
    return out


def wing_parts(stage, n=26):
    """A stage's outline in parts that match from stage to stage: the front
    and tip, then each swoop (n steps each)."""
    S = WING_SHAPES[stage]
    size = max(math.hypot(*p) for p in S["tip"])
    pts = [(0.0, 0.0, 1)]
    for x, y in S["front"][1:]:
        pts.append((x - WING_ARCH * size * math.sin(math.pi * min(1, math.hypot(x, y) / size)), y + 0.02 * size))
    pts += S["tip"]
    firsts = [0]
    for sw in S["swoops"]:
        firsts.append(len(pts))
        mid = ((pts[-1][0] + sw[1][0]) / 2, (pts[-1][1] + sw[1][1]) / 2)
        pts.append(tuple(a + (m - a) * WING_NOTCH for a, m in zip(sw[0], mid)))   # (a wave, not a cut)
        pts += sw[1:]
    loop = wing_curve(pts, 12)
    cuts = [f * 12 for f in firsts] + [len(loop)]
    loop.append(loop[0])
    return [even_points(loop[a:b + 1], n) for a, b in zip(cuts, cuts[1:])]


def wing_loops(i):
    """Stage i's outline and the next one's, point for point: its last swoop
    splits in two there, so a new one buds out of it. (The last: no next.)"""
    A = wing_parts(WING_STAGE_NAMES[i])
    B = wing_parts(WING_STAGE_NAMES[i + 1]) if i + 1 < len(WING_STAGE_NAMES) else None
    if B:
        last = even_points(A[-1], 200)
        A = A[:-1] + [even_points(last[:125], 26), even_points(last[124:], 26)]
    join = lambda parts: [p for part in parts for p in part[:-1]]
    return join(A), join(B) if B else None


def carried(p, A, B):
    """Where a point inside outline A goes when A becomes B (mean value
    coordinates: it keeps its place among the edge's points)."""
    n = len(A)
    s = [a - p for a in A]
    r = [max(1e-9, v.length) for v in s]
    tan = []
    for i in range(n):
        j = (i + 1) % n
        cross, dot = s[i].x * s[j].y - s[i].y * s[j].x, s[i].dot(s[j])
        tan.append((r[i] * r[j] - dot) / cross if abs(cross) > 1e-9 else 0.0)
    w = [(tan[i - 1] + tan[i]) / r[i] for i in range(n)]
    total = sum(w)
    return sum((B[i] * w[i] for i in range(n)), Vector((0.0, 0.0))) / total


def wing_place(stage, loop, s, k, lean=0.0):
    """A function putting a point of a stage's outline in space (from where
    the wing joins), on its outer (h = 1) or inner (-1) face."""
    turn, grow = WING_PERCH[stage]
    a, px = math.radians(turn - lean), WING_PX * grow * k   # (lean: tipped back, degrees)
    up = Vector((s * 0.52, 0.0, 0.86)).normalized()
    back = Vector((s * 0.16, 1.0, 0.0))
    back = (back - up * back.dot(up)).normalized()
    out = up.cross(back)
    out = out if out.x * s > 0 else -out
    size = max(p.length for p in loop) * px
    thick, puff = (0.030 + 0.030 * size), (20.0 + 30.0 * size) / grow
    root = Vector((-s * 0.02, 0, WING_RAISE * k))

    def place(p, face, rim):
        d = 0.0 if rim else loop_dist(p, loop)
        h = thick * math.sqrt(max(0.0, 1 - (1 - min(1.0, d / puff)) ** 2))
        x, y = (p.x * math.cos(a) - p.y * math.sin(a)) * px, (p.x * math.sin(a) + p.y * math.cos(a)) * px
        r = math.hypot(x, y)
        near = 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.25 * size, r))   # (a little slimmer where it joins)
        return root + up * y + back * x + out * (0.16 * r * r + face * (h * near + 0.004))   # (bowed gently outward)
    return place


def dino_wings(side, body, spec=None):
    """Soft, plump wings on the shoulder, one mesh per stage (WING_SHAPES).
    Each has a "grow" shape key that turns it into the next stage, so wings
    grow smoothly with Fly (dino.gd, Tune.WINGS)."""
    spec = spec or BABY
    s = 1 if side == "R" else -1
    sy, sz = spec["shoulder"]
    hit, normal = surface_point(body, (s * 0.9, sy, sz), (0, sy, sz))
    root = hit - normal * 0.025
    k = spec.get("wing_size", 1.0)
    wings = []
    if spec.get("soft_wing"):
        u = Vector((s * spec["wing_up"][0], *spec["wing_up"][1:])).normalized()
        b = Vector((s * 0.10, 1, 0.1))
        b = (b - u * b.dot(u)).normalized()
        out = u.cross(b)
        return [soft_wing("Wing%s_big" % side, hit - normal * 0.03, u, b, out if out.x * s > 0 else -out, k)]
    if spec.get("angel"):
        ux, uy, uz = spec["wing_up"]
        u = Vector((s * ux, uy, uz)).normalized()
        back = Vector((0, 1, 0.1))
        b = (back - u * back.dot(u)).normalized()
        n = u.cross(b)
        for stage, grow in ANGEL_STAGES.items():
            wings.append(angel_wing("Wing%s_%s" % (side, stage), root, u, b, n, k * grow))
        return wings
    step = 7.0
    for i, stage in enumerate(WING_STAGE_NAMES):
        A, B = wing_loops(i)
        pts = list(A)
        y, row = min(p.y for p in A), 0
        while y < max(p.y for p in A):
            x = min(p.x for p in A) + (step / 2 if row % 2 else 0)
            while x < max(p.x for p in A):
                p = Vector((x, y))
                if in_loop(p, A) and loop_dist(p, A) > step * 0.45:
                    pts.append(p)
                x += step
            y += step * 0.87
            row += 1
        vs, _e, fs, *_ = delaunay_2d_cdt(pts, [], [list(range(len(A)))], 1, 1e-5)
        n = len(A)
        here = wing_place(stage, A, s, k, spec.get("lean", 0.0))
        bm = bmesh.new()
        top = [bm.verts.new(here(p, 1, q < n)) for q, p in enumerate(vs)]
        bot = [bm.verts.new(here(p, -1, q < n)) for q, p in enumerate(vs)]
        for f in fs:
            bm.faces.new([top[q] for q in f])
            bm.faces.new([bot[q] for q in reversed(f)])
        for q in range(n):
            j = (q + 1) % n
            bm.faces.new((top[j], top[q], bot[q], bot[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        wing = bm_object("Wing%s_%s" % (side, stage), bm)
        if B:
            there = wing_place(WING_STAGE_NAMES[i + 1], B, s, k, spec.get("lean", 0.0))
            moved = [B[q] if q < n else carried(p, A, B) for q, p in enumerate(vs)]
            wing.shape_key_add(name="Basis", from_mix=False)
            key = wing.shape_key_add(name="grow", from_mix=False)
            for q, p in enumerate(moved):
                key.data[q].co = there(p, 1, q < n)
                key.data[q + len(vs)].co = there(p, -1, q < n)
        wing.location = root
        paint(wing, solid(ACCENT))
        material(wing, "Skin")
        wings.append(wing)
    return wings


# The flyno's wings: Riff's shape at an everyday size (the owner's pick). One soft sheet with a scalloped edge, and a
# smaller row of scallops lying on each side of it, in a blush of the accent color (accents.py). Outlines: (back, up) in m
# from the shoulder; a third number marks a notch between two feathers.
SOFT_WING = {
    "edge": [(0.0, 0.0), (0.00, 0.20), (0.05, 0.42), (0.15, 0.62), (0.28, 0.75), (0.41, 0.79), (0.50, 0.73), (0.515, 0.64), (0.475, 0.575, 1),
             (0.55, 0.53), (0.585, 0.44), (0.56, 0.355), (0.485, 0.325, 1), (0.53, 0.26), (0.53, 0.175), (0.475, 0.11), (0.39, 0.105, 1), (0.385, 0.04), (0.325, -0.015), (0.23, -0.02), (0.10, -0.03)],
    "pane": [(0.045, 0.06), (0.075, 0.24), (0.145, 0.42), (0.235, 0.525), (0.315, 0.525), (0.340, 0.455), (0.300, 0.405, 1),
             (0.365, 0.365), (0.370, 0.285), (0.305, 0.245, 1), (0.335, 0.195), (0.315, 0.125), (0.245, 0.105, 1), (0.215, 0.055), (0.13, 0.03)],
    "thick": (0.034, 0.026), "puff": (0.085, 0.050), "lift": 0.048, "step": 0.024, "bow": 0.10,
}


def soft_wing(name, root, u, b, out, k):
    """A flyno's wing standing at `root`: u up along it, b back, out away from the body."""
    W = SOFT_WING
    bm = bmesh.new()

    def sheet(points, thick, puff, lift):
        loop = wing_curve(points)
        n, step = len(loop), W["step"]
        pts = list(loop)
        y, row = min(p.y for p in loop), 0
        while y < max(p.y for p in loop):
            x = min(p.x for p in loop) + (step / 2 if row % 2 else 0)
            while x < max(p.x for p in loop):
                p = Vector((x, y))
                if in_loop(p, loop) and loop_dist(p, loop) > step * 0.45:
                    pts.append(p)
                x += step
            y += step * 0.87
            row += 1
        vs, _e, fs, *_ = delaunay_2d_cdt(pts, [], [list(range(n))], 1, 1e-6)
        sides = []
        for face in (1, -1):
            side = []
            for i, p in enumerate(vs):
                q = 0.0 if i < n else loop_dist(p, loop)
                h = face * (thick * math.sqrt(max(0.0, 1 - (1 - min(1.0, q / puff)) ** 2)) + 0.004) + lift
                side.append(bm.verts.new(u * (p.y * k) + b * (p.x * k) + out * (k * (h + W["bow"] * p.length_squared))))
            sides.append(side)
        top, bot = sides
        faces = [bm.faces.new([top[i] for i in f]) for f in fs] + [bm.faces.new([bot[i] for i in reversed(f)]) for f in fs]
        faces += [bm.faces.new((top[(i + 1) % n], top[i], bot[i], bot[(i + 1) % n])) for i in range(n)]
        bmesh.ops.recalc_face_normals(bm, faces=faces)
    sheet(W["edge"], W["thick"][0], W["puff"][0], 0.0)
    for face in (1, -1):
        sheet(W["pane"], W["thick"][1], W["puff"][1], face * W["lift"])
    wing = bm_object(name, bm)
    wing.location = root
    paint(wing, solid(ACCENT))
    material(wing, "Skin")
    for f in wing.data.polygons:
        f.use_smooth = True
    return wing


# Angel wings (the flyno's first ones; Edelweiss's): an arched leading edge rising off the shoulder and
# sweeping back, with a row of long rounded flight feathers hanging from
# it (longest at the tip) over a soft layer of short covert feathers.
ANGEL_STAGES = {"nub": 0.55, "small": 0.7, "medium": 0.85, "big": 1.0}   # (the flyno always shows "big")
ANGEL = {
    "arm": ((0.0, 0.0), (0.34, 0.00), (0.58, 0.10), (0.68, 0.30)),   # leading edge: (up, back) along the wing
    "arm_r": (0.060, 0.056, 0.050, 0.040),
    # Flight feathers, from nearest the body to the tip: where along the
    # leading edge (0..1), angle down from "back" (radians), length, width.
    "feathers": ((0.15, 1.45, 0.30, 0.10), (0.32, 1.25, 0.38, 0.105), (0.48, 1.05, 0.44, 0.11),
                 (0.62, 0.85, 0.50, 0.11), (0.75, 0.62, 0.52, 0.105), (0.87, 0.40, 0.50, 0.10),
                 (0.97, 0.18, 0.44, 0.09)),
    "coverts": 5,                  # the short soft feathers along the top
}


def angel_wing(name, root, u, b, n, k):
    A = ANGEL
    m = meta_object(name, location=root, resolution=0.011)
    arm = [u * (a * k) + b * (c * k) for a, c in A["arm"]]
    chain(m, [(tuple(p), r * k) for p, r in zip(arm, A["arm_r"])])

    def along(t):   # a point on the leading edge, t from 0 (shoulder) to 1 (tip)
        s = t * (len(arm) - 1)
        i = min(int(s), len(arm) - 2)
        return arm[i].lerp(arm[i + 1], s - i)
    # Coverts: a soft scalloped layer just under the leading edge.
    nc = A["coverts"]
    for i in range(nc):
        t = 0.12 + 0.85 * i / (nc - 1)
        d = (b * 0.55 - u * 0.85).normalized()
        w = n.cross(d).normalized()
        oriented(m, tuple(along(t) + d * 0.07 * k), (0.10 * k, 0.075 * k, 0.045 * k), (d, w, n), stiffness=2.0)
    wing = to_mesh(m)
    paint(wing, solid(ACCENT))
    material(wing, "Skin")
    # Flight feathers: long rounded leaves hanging from the leading edge,
    # each a little in front of the last so they overlap like shingles.
    spots = []
    for i, (t, ang, L, W) in enumerate(A["feathers"]):
        d = (b * math.cos(ang) - u * math.sin(ang)).normalized()
        start = root + along(t) - d * 0.03 * k + n * (0.012 * k * (i - 3))
        spots.append((start, d, L * k, W * k, n.cross(d)))
    add_feathers(wing, spots, color=ACCENT + (1.0,))
    return wing


def feather_bm(bm, root, d, L, W, T, sweep):
    """One soft leaf-shaped feather from `root` along `d`: broad across
    `sweep` (the way its tip curls), round-bellied, to a soft point."""
    d = d.normalized()
    sweep = sweep - d * sweep.dot(d)
    if sweep.length < 0.2:                 # (too close to `d`: pick any side)
        sweep = d.cross(Vector((1, 0, 0)))
    sweep.normalize()
    thin = d.cross(sweep).normalized()
    res = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=1.0)
    for v in res["verts"]:
        x, y, z = v.co        # x: along, y: across, z: thickness
        t = (x + 1.0) * 0.5   # 0 root .. 1 tip
        prof = math.sin(math.pi * min(0.999, max(0.001, t)) ** 0.8) ** 0.6   # widest past the middle, round
        w = W * prof
        v.co = (root + d * (L * t) + sweep * (y * w + 0.30 * L * t * t)
                + thin * (z * T * (0.35 + 0.65 * prof)))


def add_feathers(obj, spots, color=(0.0, 0.0, 1.0, 1.0)):
    """Feathers (accent color) added into an object's own mesh, so they bend
    with it (the sleepy curl). spots: (root, dir, length, width, sweep)."""
    bpy.context.view_layer.update()   # (so matrix_world below is current)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    col = bm.verts.layers.float_color.get("Col")
    before = set(bm.verts)
    inv = obj.matrix_world.inverted()
    rot = inv.to_3x3()
    for root, d, L, W, sweep in spots:
        feather_bm(bm, inv @ root, rot @ d, L, W, W * 0.38, rot @ sweep)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    for v in bm.verts:   # (built facing out: no normal recalculation, which can flip thin shapes)
        if v not in before:
            v[col] = color
    bm.to_mesh(obj.data)
    bm.free()
    for f in obj.data.polygons:
        f.use_smooth = True


def soft_leaf(bm, col, line, wide, thick, shape, face_to, color):
    """A plump leaf along a line (a list of points) added to `bm`: half as wide as `wide` says at most (times shape(t), root
    0 to tip 1), its flat side looking toward face_to."""
    P = [Vector(p) for p in line]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    fine = []
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        fine += [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for t in (q / 10 for q in range(10))]
    L = even_points(fine + [P[-2]], 22)
    n, segs, rings = len(L) - 1, 16, []
    for i, p in enumerate(L):
        go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
        side = Vector(face_to).cross(go).normalized()
        flat = go.cross(side).normalized()
        k = max(0.03, shape(i / n))
        th = thick * (0.45 + 0.55 * k) * (1 - 0.45 * i / n) if k > 0.031 else thick * 0.03
        rings.append([p + side * math.cos(a) * wide * k + flat * math.copysign(abs(math.sin(a)) ** 1.15, math.sin(a)) * min(th, wide * k) for a in (math.tau * j / segs for j in range(segs))])
    rows = [[bm.verts.new(p) for p in r] for r in rings]
    for r in rows:
        for v in r:
            v[col] = tuple(color) + (1.0,)
    faces = [bm.faces.new((a[j], a[(j + 1) % segs], b[(j + 1) % segs], b[j])) for a, b in zip(rows, rows[1:]) for j in range(segs)]
    faces += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    mid = sum(L, Vector()) / len(L)
    if sum((f.calc_center_median() - mid).dot(f.normal) * f.calc_area() for f in faces) < 0:   # (a thin one can come out inside out)
        bmesh.ops.reverse_faces(bm, faces=faces)


def round_tip(t):
    """soft_leaf's shape: fuller toward its end, which is round."""
    return (0.60 + 0.40 * smoothstep(0.0, 0.55, t)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.56) / 0.44) ** 2.2))


def fly_crest(body):
    """The flyno's crest, part of its body's own mesh so it bends with it (the sleepy curl); each feather is a
    piece of its own, for hats to go over (accents.py, `tag`)."""
    bpy.context.view_layer.update()
    roots = [surface_point(body, (*c[0], 2.4), (*c[0], 0.5)) for c in FLY["crest"]]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    col = bm.verts.layers.float_color.get("Col")
    for (p, n), ((x, _y), way, curl, much, long, wide) in zip(roots, FLY["crest"]):
        way, curl = Vector(way).normalized(), Vector(curl).normalized()
        q = p - n * 0.06 - body.location
        flat = Vector((1, 0, 0)) if abs(x) < 0.01 else Vector((math.copysign(0.9, x), 0.1, 0.55))
        soft_leaf(bm, col, [q + way * long * t + curl * long * much * t * t for t in (0, 0.25, 0.5, 0.75, 1.0)], wide, 0.062, round_tip, flat, ACCENT)
    bm.to_mesh(body.data)
    bm.free()
    for f in body.data.polygons:
        f.use_smooth = True


def fly_ruff(body):
    """The flyno's fluffy chest: tufts lying over each other, down from under its chin. Its own part ("Ruff"), so clothes
    can cover it; its "flat" shape lies close to the skin, under a bandana or scarf (evolved.gd, make_room)."""
    bpy.context.view_layer.update()
    skin = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    shape = lambda t: (0.70 + 0.30 * smoothstep(0.0, 0.35, t)) * max(0.0, 1 - max(0.0, (t - 0.38) / 0.62) ** 2.3) ** 0.62
    seats = []   # (each tuft's three points on the skin: its root, further down, and off to the side)
    for row, (z, half, count, L, W) in enumerate(FLY["ruff"]):
        for i in range(count):
            a = math.radians(-half + 2 * half * i / (count - 1))
            at = lambda h: surface_point(body, Vector((math.sin(a) * 0.8, -0.24 - math.cos(a) * 0.8, h)), Vector((0, -0.24, h)))
            hit, n = at(z)
            if hit is None or hit.y < -0.52:   # (that's its chin)
                hit, n = at(z - 0.07)
            way = (Vector((math.sin(a) * 0.35, 0.45 * abs(math.sin(a)) ** 2, -1.0)) + n * (0.30 + 0.03 * row)).normalized()
            p, long = hit - n * 0.040 + Vector((0, 0, 0.05)), L * (1.0 - 0.12 * (i % 2))
            soft_leaf(bm, col, [p + way * long * t - n * 0.03 * t * t for t in (0, 0.33, 0.67, 1.0)], W, 0.050, shape, n, ACCENT)
            seats.append([skin.find_nearest(q)[0] for q in (hit, hit + way * long * 0.5, hit + n.cross(way).normalized() * W)])
    o = bm_object("Ruff", bm)
    use_colors(o)
    material(o, "Skin")
    for f in o.data.polygons:
        f.use_smooth = True
    low = []
    for v in o.data.vertices:
        near, n, _i, _d = skin.find_nearest(v.co)
        up = (v.co - near).dot(n)
        low.append(near + n * (0.005 + 0.10 * max(0.0, up) if up > 0 else max(up, -0.02)))
    return o, low, seats


def fold_ruff(ruff, seats):
    """Asleep, each tuft of the chest goes over whole with the skin it grows from (stretched along with every
    fold of the neck, they came out as streaks)."""
    k, rest = ruff.data.shape_keys.key_blocks["curl"], ruff.data.shape_keys.key_blocks["Basis"]
    each = len(rest.data) // len(seats)

    def frame(a, b, c):
        x = (b - a).normalized()
        z = x.cross(c - a).normalized()
        return Matrix((x, z.cross(x), z)).transposed()
    for i, at in enumerate(seats):
        to = [curled(q, 0.0, None) for q in at]
        turn = frame(*to) @ frame(*at).inverted()
        for j in range(i * each, (i + 1) * each):
            k.data[j].co = to[0] + turn @ (rest.data[j].co - at[0])


def dino_eyes(body, spec=None):
    """Two black teardrop eyes (point up) on the sides of the head."""
    spec = spec or CUTE_FACE
    radii, top_h, top_r = BABY["eye"]
    k = spec.get("eye_size", 1.0)
    eyes = []
    for side, s in (("L", -1), ("R", 1)):
        ax, ay, az = spec["eye_aim"]
        hit, normal = surface_point(body, HEAD + Vector((s * ax, ay, az)), HEAD)
        m = meta_object("Eye" + side, location=hit, resolution=0.01)
        ellipsoid(m, (0, 0, -0.015 * k), tuple(x * k for x in radii))
        ball(m, (0, 0, top_h * k), top_r * k)
        eye = to_mesh(m)
        eye.rotation_mode = "QUATERNION"
        eye.rotation_quaternion = Vector((s, 0, 0)).rotation_difference(normal)
        eye.location = hit - normal * 0.012
        paint(eye, solid((0, 0, 0)))
        material(eye, "Eye")
        eyes.append(eye)
        eyes.append(dino_squint(side, s, hit, normal, k, body))
    return eyes


SQUINT = {"wide": 0.11, "tall": 0.075, "thick": 0.02, "inward": 0.78}   # the >~< eyes' chevrons (times the eye size); inward: nearer the face's front than the eye


def dino_squint(side, s, hit, normal, k, body):
    """A > or < ink chevron where the eye is, pointing toward the face's
    middle, drawn as seen from the front and laid onto the head (hidden:
    the game shows it in place of the eye for a >~< oops face)."""
    w, h, r = SQUINT["wide"] * k, SQUINT["tall"] * k, SQUINT["thick"] * k
    cx, cz = hit.x * SQUINT["inward"], hit.z
    key = [(cx + s * w * 0.5, cz + h), (cx - s * w * 0.5, cz), (cx + s * w * 0.5, cz - h)]
    m = meta_object("Squint" + side, location=hit, resolution=0.005)
    pts = []
    for (x0, z0), (x1, z1) in zip(key, key[1:]):
        n = 16
        for i in range(n + (1 if (x1, z1) == key[-1] else 0)):
            t = i / n
            x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
            q, nq = surface_point(body, Vector((x, hit.y - 1.5, z)), Vector((x, hit.y + 0.5, z)))
            if q is None:
                continue
            pts.append((tuple(q + nq * 0.012 - hit), r))
    for co, rr in pts:   # (dense, so the strokes come out smooth, not beaded)
        ball(m, co, rr)
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    return o


WOBBLE = {"half_width": 0.07, "wave": 0.014, "thick": 0.012, "below": 0.22, "swim_below": 0.17}   # the >~< face's wavy mouth


def dino_wobble(body, eyes, below=WOBBLE["below"]):
    """A little ~ ink mouth on the snout, a bit below and in front of the
    eyes (hidden: shown with the squint)."""
    mid = sum((e.location for e in eyes if e.name.startswith("Eye")), Vector()) / 2
    z = mid.z - below
    hit, normal = surface_point(body, Vector((0, mid.y - 1.5, z)), Vector((0, mid.y + 0.5, z)))
    if hit is None:
        return None
    side = Vector((1, 0, 0))
    up = normal.cross(side).normalized()
    if up.z < 0:
        up = -up
    m = meta_object("Wobble", location=hit, resolution=0.006)
    pts = []
    for i in range(13):
        u = -1 + 2 * i / 12
        q = side * (u * WOBBLE["half_width"]) + up * (WOBBLE["wave"] * math.sin(u * math.pi * 2)) + normal * 0.006
        pts.append((tuple(q), WOBBLE["thick"]))
    chain(m, pts)
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    return o


FROWN = {"from": (0, -1.3, 0.80), "toward": (0, -0.42, 0.86),   # a ray onto the snout, under the nose horn
         "half_width": 0.075, "arch": 0.03, "thick": 0.014}


def dino_frown(body):
    """A little ∩ ink frown on the snout (hidden: the game shows it for
    Bramble, who always looks a bit glum)."""
    hit, normal = surface_point(body, Vector(FROWN["from"]), Vector(FROWN["toward"]))
    side = Vector((1, 0, 0))
    up = normal.cross(side).normalized()
    if up.z < 0:
        up = -up
    m = meta_object("Frown", location=hit, resolution=0.006)
    pts = []
    for i in range(9):
        u = -1 + 2 * i / 8
        p = side * (u * FROWN["half_width"]) + up * (FROWN["arch"] * (1 - u * u) - FROWN["arch"] * 0.5) + normal * 0.006
        pts.append((tuple(p), FROWN["thick"]))
    chain(m, pts)
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    return o


def horn_plaster(horn, tip, r):
    """The plaster on one of Bramble's horns (hidden: the game shows it only on
    him, like the frown). It hangs on the horn, so it goes where that goes."""
    tip = Vector(tip)
    ax = tip.normalized()
    e1 = (Vector((0, -1, 0)) - ax * -ax.y).normalized()
    e2 = e1.cross(ax)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for half, wide, gap, tone in ((2.6, 0.032, 0.003, (0.95, 0.70, 0.52)), (0.42, 0.019, 0.007, (0.84, 0.56, 0.40))):
        P, N = [], []
        for i in range(15 if half > 1 else 5):
            u = i / (14 if half > 1 else 4) * 2 - 1
            d = e1 * math.cos(u * half) + e2 * math.sin(u * half)
            row = []
            for v in (-1, 0, 1):
                t = 0.50 + (v * wide * (1 - 0.35 * abs(u) ** 6) + 0.012 * u) / tip.length
                row.append(tip * t + d * r * (1 - 0.88 * t))
            P.append(row)
            N.append([d] * 3)
        _colored(bm, col, tone, lambda: add_sheet(bm, P, N, gap, 0.008))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object("Plain_Plaster", bm, location=horn.location)
    use_colors(o)
    material(o, "Scenery")
    bpy.context.view_layer.update()
    parent_keep(o, horn)
    return o


def dino_horns(body):
    """The triceratops's horns (cream), each set into the head where its ray meets it."""
    horns = []
    for name, start, toward, tip, r in TRIKE["horns"]:
        hit, normal = surface_point(body, start, toward)
        horn = cone(name, (0, 0, 0), tip, r, location=hit - normal * 0.03)
        paint(horn, solid((1, 0, 0)))
        material(horn, "Skin")
        horns.append(horn)
    return horns


# ---- The run dino and the swim dino ----
# From the owner's drawings (run_dino_teal_nub_wings.psd, swim_dino_teal.psd),
# built the baby's way (metaballs, the same parts and mask colors) so they
# pet, wag, wear things and curl up like every other dino.
#
# Run dino: a chunky little T. rex standing up on two big legs, a big round
# head with a long rounded snout, tiny arms (the game's front legs), a pale
# tummy, and soft cream spikes from the top of its head down its back and
# tail (tummy color, like the trike's horns). Nub wings that grow with Fly.
RUN = {
    "head": (0, -0.47, 1.22),
    "skull": ((0, -0.40, 1.24), (0.34, 0.33, 0.31)),
    "dome": ((0, -0.27, 1.25), (0.28, 0.26, 0.27)),
    "snout": ((0, -0.76, 1.14), (0.27, 0.25, 0.19)),
    "jaw": ((0, -0.60, 1.03), (0.29, 0.25, 0.15)),
    "neck": (((0, -0.24, 0.90), 0.21), ((0, -0.30, 1.08), 0.21)),
    "chest": ((0, -0.20, 0.72), (0.25, 0.22, 0.27)),
    "belly": ((0, -0.07, 0.52), (0.29, 0.29, 0.27)),
    "hips": ((0, 0.14, 0.52), (0.27, 0.27, 0.23)),
    "back": ((0, 0.06, 0.76), (0.22, 0.24, 0.20)),
    "legs": {"BL": (-0.20, 0.10, 0.44), "BR": (0.20, 0.10, 0.44)},   # two big legs (hip)
    "thigh": (0.15, 0.20, 0.21),
    "leg_r": 0.12,
    "foot": (0.14, 0.21, 0.10),
    "arms": {"FL": (-0.21, -0.33, 0.74), "FR": (0.21, -0.33, 0.74)},  # tiny arms (shoulder)
    "tail_base": (0, 0.36, 0.52),
    "tail_tip": (0, 1.12, 0.80),
    "tail_bend": (0, 0.0, -0.10),
    "tail_r": (0.21, 0.15, 0.10, 0.062, 0.04),
    "tail_ball": 0.10,
    "tail_pale": True,
    "eye_aim": (0.62, -0.42, 0.10),
    "eye_size": 1.05,
    "cheek": ((0.58, -0.18, -0.10), (0.065, 0.08, 0.045)),
    "speckles": ((0.06, 0.86, 0.034), (0.18, 0.80, 0.042), (0.26, 0.70, 0.024)),   # high on each side of the back: y, z, radius
    "shoulder": (0.02, 0.86),
    "wing_up": (0.62, 0.30, 0.73),
    "wing_size": 1.0,
    # The spikes: (y, z) on the middle line, from the top of the head back,
    # where a ray from above / behind meets the skin; then their height.
    "spikes": ((-0.52, 1.50, 0.13), (-0.36, 1.53, 0.16), (-0.19, 1.47, 0.16), (-0.07, 1.33, 0.14),
               (0.00, 1.15, 0.12), (0.06, 0.98, 0.11), (0.17, 0.86, 0.10), (0.30, 0.76, 0.09)),
    "tail_spikes": (0.22, 0.42, 0.60, 0.78),   # where along the tail (0 base, 1 tip)
}

# The run dino's head (the owner's favorite face) is the blob's, the
# babies' and the triceratops's head too: the same pieces, moved down so
# the head's middle sits where the baby's always did (HEAD), with the run
# dino's eyes and rosy cheeks aimed the same way from there. The
# triceratops gets a shorter snout (TRIKE_SNOUT). The flyno keeps its own.
_DOWN = Vector((0, -0.42, 1.05)) - Vector(RUN["head"])
CUTE_HEAD = {k: (tuple(Vector(RUN[k][0]) + _DOWN), RUN[k][1]) for k in ("skull", "dome", "snout", "jaw")}
# From the owner's paintover: a less prominent forehead, and the back of
# the head sloping down into the neck instead of bulging back over the
# wings. The face's front (eyes, snout) stays where it was: the skull is a
# little lower and shorter at the back (its front edge unchanged), the
# dome sits lower and further forward, and a nape fills in the slope.
CUTE_HEAD["skull"] = ((0, -0.37, 1.06), (0.34, 0.31, 0.29))   # was (0, -0.35, 1.07), (0.34, 0.33, 0.31)
CUTE_HEAD["dome"] = ((0, -0.30, 1.03), (0.27, 0.22, 0.24))    # was (0, -0.22, 1.08), (0.28, 0.26, 0.27)
CUTE_HEAD["nape"] = ((0, -0.23, 0.93), (0.19, 0.19, 0.21))
HEAD_BLEND = {"dome": 1.5, "nape": 1.2}   # softer blending for these (metaball stiffness; 2 is usual), so the slope has no bumps
TRIKE_SNOUT = (tuple(Vector((0, -0.70, 1.14)) + _DOWN), (0.27, 0.20, 0.19))   # ~0.1 shorter than the run dino's
CUTE_FACE = {"eye_aim": RUN["eye_aim"], "eye_size": RUN["eye_size"], "cheek": RUN["cheek"]}
TRIKE_FACE = dict(CUTE_FACE, eye_aim=(0.60, -0.36, 0.03), cheek=((0.58, -0.10, -0.17), RUN["cheek"][1]))   # a little lower and further back, as in the paintover


# Swim dino: a plesiosaur. A wide, low body on four flippers (the game's
# legs), a long neck curving up to a small round head with two fin ears,
# a pale stripe down the front of its neck, and a tail rising to its ball.
SWIM = {   # proportions from the owner's sketch (concepts/swim_dino, take B; its first, long-necked shape: backups/swim_dino_long_neck)
    "head": (0.0, -0.475, 1.0),
    "skull": ((0.0, -0.438, 1.025), (0.273, 0.26, 0.248)),
    "snout": ((0.0, -0.673, 0.95), (0.211, 0.198, 0.161)),
    "jaw": ((0.0, -0.562, 0.888), (0.236, 0.211, 0.149)),
    "neck": (((0.0, -0.209, 0.532), 0.186), ((0.0, -0.296, 0.647), 0.17), ((0.0, -0.35, 0.755), 0.155), ((0.0, -0.376, 0.851), 0.177)),
    "torso": ((0.0, 0.133, 0.389), (0.38, 0.494, 0.287)),
    "chest": ((0.0, -0.19, 0.418), (0.257, 0.209, 0.257)),
    "back": ((0.0, 0.038, 0.522), (0.246, 0.285, 0.164)),
    "rump": ((0.0, 0.494, 0.38), (0.226, 0.209, 0.185)),
    "ears": ((0.161, -0.376, 1.248), (0.55, 0.25, 1.0), (0.247, 0.1, 0.035)),
    "flippers": {"FL": ((-0.247, -0.133, 0.266), (-0.532, 0.038, 0.05)),
                 "FR": ((0.247, -0.133, 0.266), (0.532, 0.038, 0.05)),
                 "BL": ((-0.237, 0.437, 0.257), (-0.475, 0.627, 0.05)),
                 "BR": ((0.237, 0.437, 0.257), (0.475, 0.627, 0.05))},
    "flipper_w": (0.17, 0.05),
    "tail_base": (0.0, 0.589, 0.399),
    "tail_tip": (0.0, 0.968, 0.861),
    "tail_bend": (0.0, 0.12, -0.142),
    "tail_r": (0.19, 0.12, 0.08, 0.05, 0.032),
    "tail_ball": 0.095,
    "eye_aim": (0.7, -0.4, 0.08),
    "eye_size": 1.017,
    "cheek": ((0.62, -0.22, -0.18), (0.05, 0.06, 0.035)),
    "speckles": ((0.19, 0.589, 0.032), (0.399, 0.532, 0.04), (0.532, 0.475, 0.026)),
    "shoulder": (-0.019, 0.589),
    "wing_up": (0.55, 0.35, 0.76),
    "wing_size": 0.95,
}
# Flyno: the baby's four-legged body, a bit lighter, with less forehead and a
# slimmer, slightly pointed muzzle. Built on Riff, the Fly rival (the owner's
# idea and drawing): his mane with its points rounded off, a fluffy chest,
# his wing shape at an everyday size (fixed: they grow gently with Fly) and
# his long arching tail, with a puffball at its tip.
FLY = {
    # The head has the shape of the owner's rival drawing (concepts/rival):
    # round and high, dipping at the eyes to a short soft muzzle.
    "skull": ((0, -0.37, 1.05), (0.345, 0.30, 0.285)),
    "dome": ((0, -0.35, 1.10), (0.30, 0.25, 0.25)),
    "nape": ((0, -0.23, 0.89), (0.175, 0.175, 0.21)),
    "jaw": ((0, -0.51, 0.885), (0.275, 0.24, 0.150)),
    "snout": ((0, -0.67, 0.925), (0.255, 0.215, 0.175)),
    "nose": ((0, -0.82, 0.905), (0.190, 0.125, 0.130)),
    # Its crest: Riff's mane with every point rounded off (the owner's pick, "swoops"). Each feather: where on the head it
    # starts (x, y), which way it sets off, which way it curls and how much, its length, half its width.
    "crest": (((0.0, -0.50), (0, -0.25, 0.97), (0, -0.80, -0.65), 0.85, 0.29, 0.120), ((0.0, -0.43), (0, 0.22, 0.97), (0, 0.6, -0.8), 0.48, 0.33, 0.128),
              ((0.0, -0.34), (0, 0.72, 0.70), (0, 0.4, -0.9), 0.42, 0.40, 0.126), ((0.0, -0.22), (0, 0.95, 0.28), (0, 0.1, -1.0), 0.40, 0.38, 0.116),
              ((0.0, -0.13), (0, 0.95, -0.20), (0, 0.0, -1.0), 0.25, 0.30, 0.100),
              ((-0.11, -0.37), (-0.42, 0.80, 0.42), (0, 0.2, -1.0), 0.40, 0.30, 0.090), ((0.11, -0.37), (0.42, 0.80, 0.42), (0, 0.2, -1.0), 0.40, 0.30, 0.090)),
    # His fluffy chest, softer: rows of round-ended tufts (how high, how far round to each side in degrees, how many, length, half its width).
    "ruff": ((0.50, 26, 3, 0.25, 0.092), (0.60, 52, 5, 0.27, 0.098), (0.70, 84, 6, 0.27, 0.104)),
    # Leaner and longer than the blob (over BABY's measurements), with an
    # animal's lines, not a tube's: a deep chest, a waist tucked up behind
    # it, round hips with real thighs, slim legs, and a long tail that
    # flows out of the hips and sweeps up.
    "frame": {
        "torso": ((0, -0.02, 0.555), (0.205, 0.27, 0.205)),   # the ribs
        "more": (((0, 0.20, 0.605), (0.145, 0.22, 0.115)),     # the waist
                 ((0, 0.35, 0.575), (0.185, 0.19, 0.170))),    # the hips
        "chest": ((0, -0.26, 0.55), (0.165, 0.20, 0.225)),
        "chest_low": ((0, -0.20, 0.40), (0.115, 0.13, 0.15)),
        "rump_low": ((0, 0.38, 0.46), (0.115, 0.12, 0.12)),
        "shoulders": ((0, -0.10, 0.66), (0.165, 0.20, 0.155)),
        "hip_z": 0.36,
        "legs": {"FL": (-0.18, -0.17), "FR": (0.18, -0.17), "BL": (-0.185, 0.37), "BR": (0.185, 0.37)},
        "haunch": (0.105, 0.130, 0.15),
        "thigh": (0.115, 0.170, 0.185),   # (the back legs' haunches)
        "leg_r": 0.078,
        "foot": (0.092, 0.122, 0.082),
        "speckles": ((0.36, 0.66, 0.030), (0.42, 0.58, 0.019), (0.27, 0.62, 0.025)),
    },
    "tail_base": (0, 0.48, 0.60),   # (Riff's long tail, arching over and down)
    "tail_tip": (0, 1.38, 0.60),
    "tail_bend": (0, 0.03, 0.15),
    "tail_r": (0.150, 0.110, 0.080, 0.058, 0.042),
    "tail_ball": 0.135,
    "tail_puff": True,             # a fluffy puffball, not a smooth ball
    "head": (0, -0.42, 1.0),   # (its middle: the eyes aim from here)
    "eye_aim": RUN["eye_aim"],
    "eye_size": RUN["eye_size"],
    "shoulder": (-0.04, 0.70),
    "wing_up": (0.34, 0.10, 0.93),  # standing up high off the back
    "wing_size": 1.0,
    "soft_wing": True,              # Riff's wings at an everyday size (soft_wing)
}
# Its first look (from the owner's concept, flyno_teal.psd): angel wings and a tail that sweeps up. Edelweiss still has them.
FLY_FIRST = {"soft_wing": False, "angel": True, "tail_tip": (0, 1.34, 0.95), "tail_bend": (0, 0.05, -0.17), "tail_r": (0.150, 0.112, 0.078, 0.054, 0.038), "tail_ball": 0.12}
FLY_HEAD = [FLY[k] for k in ("skull", "dome", "nape", "jaw", "snout", "nose")]
SPECS = {"run_dino": RUN, "swim_dino": SWIM, "flyno": FLY}


def spec_cheeks_and_speckles(body, spec):
    head = Vector(spec["head"])
    ovals, spots = [], []
    for s in (-1, 1):
        aim, radii = spec["cheek"]
        hit, _ = surface_point(body, head + Vector((s * aim[0], aim[1], aim[2])), head)
        if hit:
            ovals.append((hit, Vector(radii)))
        for y, z, r in spec["speckles"]:
            hit, _ = surface_point(body, (s * 0.9, y, z + 0.1), (0, y, z - 0.1))
            if hit:
                spots.append((hit, r))
    return ovals, spots


def speckle_amount(p, ovals, spots):
    speck = 0.0
    for c, radii in ovals:
        q = p - c
        d = math.sqrt((q.x / radii.x) ** 2 + (q.y / radii.y) ** 2 + (q.z / radii.z) ** 2)
        speck = max(speck, ramp((1.0 - d) * radii.z))
    for c, r in spots:
        speck = max(speck, ramp(r - (p - c).length))
    return speck


def run_body():
    m = meta_object("Body", resolution=BABY["res"])
    S = RUN
    for k in ("skull", "dome", "snout", "jaw"):
        ellipsoid(m, *face(S[k], "run_dino"))
    for k in ("chest", "belly", "hips", "back"):
        ellipsoid(m, *S[k])
    chain(m, [(co, r) for co, r in S["neck"]])
    body = to_mesh(m)
    ovals, spots = spec_cheeks_and_speckles(body, S)

    def shield(z):
        """Half-width of the pale tummy: round under the jaw, widest at the belly."""
        if z > 0.62:
            return 0.20 * math.sqrt(max(0.0, 1.0 - ((z - 0.62) / 0.38) ** 2))
        return 0.20 * max(0.0, (z - 0.22) / 0.40) ** 0.6

    def mask(p, n):
        pale = 0.0
        if p.y < 0.12 and n.y < -0.12:
            pale = ramp(min(shield(p.z) - abs(p.x), 0.99 - p.z) * 0.8)
        if -0.2 < p.y < 0.3 and n.z < -0.5:
            pale = max(pale, ramp(min(0.40 - p.z, 0.17 - abs(p.x))))
        return (pale, speckle_amount(p, ovals, spots), 0.0, 1.0)
    paint(body, mask)
    material(body, "Skin")
    return body


def swim_body():
    m = meta_object("Body", resolution=BABY["res"])
    S = SWIM
    for k in ("skull", "snout", "jaw", "torso", "chest", "back", "rump"):
        ellipsoid(m, *S[k])
    chain(m, [(co, r) for co, r in S["neck"]])
    # The two fin ears: flat leaves standing up off the top of the head.
    (ex, ey, ez), (ox, oy, oz), radii = S["ears"]
    for s in (-1, 1):
        d = Vector((s * ox, oy, oz)).normalized()
        side = Vector((0, -1, 0)).cross(d).normalized()
        thin = d.cross(side).normalized()
        oriented(m, (s * ex, ey, ez), radii, (d, side, thin), stiffness=1.8)
    body = to_mesh(m)
    ovals, spots = spec_cheeks_and_speckles(body, S)
    head = Vector(S["head"])

    def mask(p, n):
        pale = 0.0
        # The pale stripe down the front of the neck, widening onto the chest.
        if p.y < -0.05 and n.y < -0.2 and p.z < head.z - 0.125:
            half = 0.075 + 0.08 * max(0.0, 0.7 - p.z)
            pale = ramp((half - abs(p.x)) * 0.8)
        if n.z < -0.55 and p.z < 0.32:
            pale = max(pale, ramp((0.30 - abs(p.x)) * 0.5))   # the tummy, underneath
        speck = speckle_amount(p, ovals, spots)
        # A darker patch on each fin ear.
        if p.z > head.z + 0.12 and abs(p.x) > 0.13:
            speck = max(speck, ramp((p.z - head.z - 0.20) * 0.6))
        return (pale, speck, 0.0, 1.0)
    paint(body, mask)
    material(body, "Skin")
    return body


def run_leg(name, hip, toes=True):
    """A big strong leg: a round thigh, a thick shin and a long foot."""
    S = RUN
    m = meta_object(name, location=hip)
    h = hip[2]
    fx, fy, fz = S["foot"]
    ellipsoid(m, (0, 0, -0.02), S["thigh"])
    chain(m, [((0, 0.02, -0.10), S["leg_r"] * 1.1), ((0, 0.0, -h + fz + 0.02), S["leg_r"])])
    ellipsoid(m, (0, -0.05, -h + fz), (fx, fy, fz))
    leg = to_mesh(m)
    paint(leg, solid((0, 0, 0)))
    material(leg, "Skin")
    if toes:
        add_toes(leg, S["foot"], h, y=-0.05)
    return leg


def run_arm(name, shoulder):
    """A tiny arm hanging forward off the chest."""
    m = meta_object(name, location=shoulder, resolution=0.016)
    chain(m, [((0, 0, 0), 0.07), ((0, -0.07, -0.10), 0.058), ((0, -0.12, -0.16), 0.052)])
    ball(m, (0, -0.13, -0.18), 0.058)
    arm = to_mesh(m)
    paint(arm, solid((0, 0, 0)))
    material(arm, "Skin")
    return arm


def swim_flipper(name, root, tip):
    """A flat, rounded paddle from the side of the body out to the ground."""
    w, th = SWIM["flipper_w"]
    root, tip = Vector(root), Vector(tip)
    m = meta_object(name, location=root, resolution=0.016)
    d = (tip - root)
    L = d.length
    d.normalize()
    side = Vector((0, 0, 1)).cross(d).normalized()
    flat = d.cross(side).normalized()
    ball(m, (0, 0, 0), 0.10)
    oriented(m, d * (L * 0.30), (L * 0.32, w * 0.75, th * 1.6), (d, side, flat), stiffness=1.6)
    oriented(m, d * (L * 0.68), (L * 0.36, w, th), (d, side, flat), stiffness=1.6)
    fl = to_mesh(m)
    paint(fl, solid((0, 0, 0)))
    material(fl, "Skin")
    return fl


def spike_bm(bm, base, up, back, height, width):
    """One soft spike: a flattened cone, tip leaning back, rounded off."""
    up = up.normalized()
    side = up.cross(back).normalized()
    fwd = side.cross(up).normalized()        # along the back, toward the tail
    tip = base + up * height + fwd * height * 0.35
    rings = [(0.0, 1.0), (0.35, 0.80), (0.65, 0.52), (0.85, 0.28), (0.96, 0.10)]
    segs = 12
    loops = []
    for t, r in rings:
        c = base.lerp(tip, t) - up * height * 0.12 * (1 - t)
        loops.append([bm.verts.new(c + side * math.cos(math.tau * k / segs) * width * 0.42 * r
                                   + fwd * math.sin(math.tau * k / segs) * width * r) for k in range(segs)])
    for a, b2 in zip(loops, loops[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b2[(k + 1) % segs], b2[k]))
    top = bm.verts.new(tip)
    for k in range(segs):
        bm.faces.new((loops[-1][k], loops[-1][(k + 1) % segs], top))
    bottom = bm.verts.new(base - up * height * 0.15)
    for k in range(segs):
        bm.faces.new((loops[0][(k + 1) % segs], loops[0][k], bottom))


def add_spikes(obj, spots, color=(1.0, 0.0, 0.0, 1.0)):
    """Adds spikes (painted the tummy color) into an object's own mesh, so
    they bend with it (the sleepy curl). spots: (base, up, height, width),
    in world space."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    col = bm.verts.layers.float_color.get("Col")
    first = len(bm.verts)
    first_face = len(bm.faces)
    inv = obj.matrix_world.inverted()
    rot = inv.to_3x3()
    for base, up, h, w in spots:
        spike_bm(bm, inv @ base, rot @ up, rot @ Vector((0, 1, 0)), h, w)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces[first_face:]))
    for v in bm.verts[first:]:
        v[col] = color
    bm.to_mesh(obj.data)
    bm.free()
    for f in obj.data.polygons:
        f.use_smooth = True


def run_spikes(body, tail):
    spots = []
    for y, z, h in RUN["spikes"]:
        hit, n = surface_point(body, (0, y, z + 0.6), (0, y, z - 0.6))
        if hit is None:
            continue
        up = (n + Vector((0, 0.15, 0.6))).normalized()
        spots.append((hit - n * 0.03, up, h, h * 0.85))
    add_spikes(body, spots)
    # Along the tail (in the tail's own space, so they wag with it).
    base = Vector(RUN["tail_base"])
    tip = Vector(RUN["tail_tip"]) - base
    bend = Vector(RUN["tail_bend"])
    tspots = []
    for i, t in enumerate(RUN["tail_spikes"]):
        p = base + tip * t + bend * math.sin(math.pi * t)
        hit, n = surface_point(tail, p + Vector((0, 0, 0.6)), p)
        if hit is None:
            continue
        h = 0.10 - 0.016 * i
        tspots.append((hit - n * 0.025, (n + Vector((0, 0, 0.5))).normalized(), h, h * 0.85))
    add_spikes(tail, tspots)


def build_dino(species):
    global HEAD, CURL, FRILL
    clear_scene()
    spec = SPECS.get(species)
    HEAD = Vector(spec["head"]) if spec else Vector((0, -0.42, 1.05))
    CURL = CURLS.get(species, CURL_BABY)
    root = empty("Dino", (0, 0, 0))
    if species == "run_dino":
        body = run_body()
        parts = [body]
        for k, hip in RUN["legs"].items():
            parts.append(run_leg("Leg" + k, hip))
        for k, sh in RUN["arms"].items():
            parts.append(run_arm("Leg" + k, sh))
    elif species == "swim_dino":
        body = swim_body()
        parts = [body]
        for k, (r0, r1) in SWIM["flippers"].items():
            parts.append(swim_flipper("Leg" + k, r0, r1))
    else:
        body = dino_body(species)
        parts = [body]
        F = frame_of(species)
        for k, (x, y) in F["legs"].items():
            parts.append(dino_leg("Leg" + k, (x, y, F["hip_z"]), species))
    tail = dino_tail(spec)
    parts.append(tail)
    eyes = dino_eyes(body, TRIKE_FACE if species == "triceratops" else spec)
    parts += eyes
    wob = dino_wobble(body, eyes, WOBBLE["swim_below" if species == "swim_dino" else "below"])
    if wob:
        parts.append(wob)
    if species == "triceratops":
        horns = dino_horns(body)
        parts += horns + [horn_plaster(horns[0], *TRIKE["horns"][0][3:])]
    if species in ("triceratops", "blob"):   # (Bramble: a blob as a baby)
        parts.append(dino_frown(body))
    for side in ("L", "R"):
        parts += dino_wings(side, body, dict(BABY, **TRIKE["wings"]) if species == "triceratops" else spec)
    bare = None
    FRILL = None
    if species == "triceratops":   # neckwear and sweaters fit the body under the frill
        m = meta_object("Bare", resolution=BABY["res"])
        body_elements(m, species=species, bare=True)
        bare = to_mesh(m)
        bpy.context.view_layer.update()
        FRILL = BVHTree.FromObject(bare, bpy.context.evaluated_depsgraph_get())
        evolutions().get_ready(globals(), body)
    if species == "blob":
        legs = [p for p in parts if p.name.startswith("Leg")]
        learn_growing(body, legs)
    swims = {"swim_dino": swim_evolutions, "run_dino": run_evolutions, "flyno": flyno_evolutions}.get(species, lambda: None)()
    if swims:
        swims.get_ready(globals(), body)
    gear = build_accessories(body, species, bare or body)
    parts += gear
    skin_n = len(body.data.vertices)   # (spikes and a crest come after these)
    evolves = evolutions() if species == "triceratops" else None
    leans = blob_evolutions() if species == "blob" else None
    if leans:   # the grown blob's second evolutions
        extras = leans.learn(globals(), body, legs, tail)
        parts += [o for o in extras if o.parent is None]
    if evolves:   # its second evolutions
        legs = [p for p in parts if p.name.startswith("Leg")]
        scales = evolves.learn(body, bare, legs, tail, horns)
        evolves.note_today(next(p for p in parts if p.name == "WingR_nub").location)
        parts.append(scales)
    if swims:   # and the swim dino's, run dino's or flyno's
        legs = [p for p in parts if p.name.startswith("Leg")]
        parts += [o for o in swims.learn(body, legs, tail) if o.parent is None]
    if species == "run_dino":
        run_spikes(body, tail)   # after the accessories, so they sit on the skin, not the spikes
    if species == "flyno":
        fly_crest(body)
        ruff, ruff_low, seats = fly_ruff(body)
        parts.append(ruff)
    add_curl_key(body)   # last: raycasts onto the body see the evaluated mesh
    add_swing_keys(body, species)
    if evolves:
        evolves.shape_skin(body, legs, tail, scales)
    if swims:
        swims.shape_skin(body, legs, tail, *([[p for p in parts if p.name.startswith("Wing")]] if species == "flyno" else []))
    if species == "blob":
        add_grown_keys(body)
        add_grown_leg_keys(legs)
        grown_freckles(body)
        grown_tail(tail)
        write_grown(grown_wing_roots(body))
        leans.shape_skin(body, legs, tail, [p for p in parts if p.name.startswith("Wing")])
    if species == "flyno":
        follow_body_keys(ruff, body, swing_moves(species))
        fold_ruff(ruff, seats)
        k = ruff.shape_key_add(name="flat", from_mix=False)
        for v, q in zip(ruff.data.vertices, ruff_low):
            k.data[v.index].co = q
        swims.shape_ruff(ruff, seats)
    for g in gear:
        if g.parent:   # (trouser legs: they ride on the leg)
            continue
        follow_body_keys(g, body, swing_moves(species), NAP_NECK.get(species) if g.name in ("Acc_bandana", "Acc_scarf") else None,
                         species if species == "triceratops" and g.name in ("Acc_bandana", "Acc_scarf") else "")
        add_over_key(g)
    pin_clothes(gear, body, species, skin_n, bare)
    if evolves:
        evolves.shape_clothes(gear, legs, [k for k in ("bandana", "scarf") if NAP_NECK[species] == 0.0])
        evolves.write()
    if leans:
        leans.shape_clothes(gear, legs, [k for k in ("bandana", "scarf") if NAP_NECK.get(species) == 0.0])
        leans.write()
    if swims:
        swims.shape_clothes(gear, legs)
        swims.write()
        if species == "run_dino":
            swims.shape_face([wob])
    rest_on_ground(gear, REST_SINK.get(species, 0.25), leans, {"lean_" + k: swims.lift_of(k) for k in swims.KEYS} if swims else None)
    if bare:
        bpy.data.objects.remove(bare, do_unlink=True)
    for g in gear:
        if not g.parent:
            drop_still_keys(g)
    if species in ("triceratops", "blob"):
        parts.append(bandana_mend(next(g for g in gear if g.name == "Acc_bandana")))
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, species + ".glb")


# ---- Accessories ----
# Things dinos wear, built over each species' own body (rays cast onto it)
# so they fit snugly, and saved in the dino's glb as hidden parts named
# "Acc_<kind>" that the game shows when worn. They get the body's shape
# keys too (the blob's evolution leans and the sleepy curl), copied from the
# nearest bit of skin, so they move with it.
# Vertex mask (shaders/toon_gear.gdshader): black = the accessory's color,
# red = trim (stripes, dots, rims, the earmuff band), blue = a fixed part
# (lenses, the pompom), green = darker knit lines.

ACC = {
    # per species: where the neck ring sits (center, axis end), the side of
    # the head the earmuffs and hat sit at (y offset from HEAD), and how far
    # back the goggle strap / glasses arms may go (the trike's frill).
    "blob": {"neck": ((0, -0.33, 0.67), (0, -0.38, 0.88)), "muff_y": 0.08, "hat_y": -0.42,
             "eye_aim": CUTE_FACE["eye_aim"]},   # all the way round
    "triceratops": {"neck": ((0, -0.33, 0.67), (0, -0.38, 0.88)), "muff_y": 0.08, "hat_y": -0.44,
                    "eye_aim": TRIKE_FACE["eye_aim"]},  # stops at the frill
    "run_dino": {"neck": ((0, -0.25, 0.90), (0, -0.31, 1.08)), "muff_y": 0.10, "hat_y": -0.62,   # hat on the forehead, in front of the spikes
                 "eye_aim": RUN["eye_aim"]},
    "flyno": {"neck": ((0, -0.33, 0.67), (0, -0.38, 0.88)), "muff_y": 0.08, "hat_y": -0.50,   # hat in front of the crest
              "eye_aim": RUN["eye_aim"]},
    "swim_dino": {"neck": ((0, -0.315, 0.69), (0, -0.375, 0.85)), "muff_y": 0.05, "hat_y": -0.475,
                  "eye_aim": SWIM["eye_aim"]},
}
# The sweater, a knitted tube from the base of the neck to just in front of
# the back legs. "collar" / "hem": where each end goes round the body, as a
# cut straight through it: a point (y, z) on the cut and which way it faces
# (y, z), both toward the head. The rows between lean over evenly from one
# to the other.
SWEATER = {
    "blob": {"collar": ((-0.33, 0.665), (-0.23, 0.97)), "hem": ((0.09, 0.40), (-0.95, 0.31))},
    "run_dino": {"collar": ((-0.25, 0.885), (-0.32, 0.95)), "hem": ((0.0, 0.565), (-0.14, 0.99))},
    "swim_dino": {"collar": ((-0.27, 0.635), (-0.42, 0.91)), "hem": ((0.257, 0.38), (-0.97, 0.24))},
    "flyno": {"collar": ((-0.33, 0.665), (-0.23, 0.97)), "hem": ((0.13, 0.46), (-0.95, 0.31))},
}
SWEATER["triceratops"] = SWEATER["blob"]
KNITS = {"around": 120, "rows": 44, "cuff": 0.13,   # stitches round it, rows along it, how much of its length each ribbed end takes
         "thick": 0.036, "roll": 0.056,             # how far it stands off the skin, and the ribbed ends
         "line": 4, "zig": (0.50, 0.055, 12, 0.026)}   # a knit line every so many stitches; the zigzag: where along, how tall, how many points, half its width
MAIN, TRIM, PART, KNIT = (0.0, 0.0, 0.0, 1.0), (1.0, 0.0, 0.0, 1.0), (0.0, 0.0, 1.0, 1.0), (0.0, 1.0, 0.0, 1.0)


def perp_basis(a, ref=Vector((0, -1, 0))):
    a = Vector(a).normalized()
    if abs(a.dot(ref)) > 0.9:
        ref = Vector((0, 0, 1))
    e1 = (ref - a * ref.dot(a)).normalized()
    return a, e1, a.cross(e1)


def cast_out(body, inside, d, fallback=0.2):
    """From a point inside the body, out along d to the skin (first hit)."""
    hit, n = surface_point(body, inside, Vector(inside) + Vector(d))
    if hit is None:
        return Vector(inside) + Vector(d).normalized() * fallback, Vector(d).normalized()
    if n.dot(d) < 0:
        n = -n
    return hit, (n + Vector(d).normalized()).normalized()


def ring_grid(body, c, axis_end, ts, n=48, keep=None):
    """Rows of skin points round an axis (from c toward axis_end), one row
    per angle, one point per t across. keep(point) drops angles (open band)."""
    a, e1, e2 = perp_basis(Vector(axis_end) - Vector(c))
    P, N = [], []
    for k in range(n):
        th = math.tau * k / n
        d = e1 * math.cos(th) + e2 * math.sin(th)
        row, nrow = [], []
        for t in ts:
            hp, hn = cast_out(body, Vector(c) + a * t, d)
            row.append(hp)
            nrow.append(hn)
        if keep and not keep(row[len(row) // 2]):
            P.append(None)
            N.append(None)
            continue
        P.append(row)
        N.append(nrow)
    return P, N


def split_runs(P, N):
    """An open ring (some angles dropped) as its separate runs."""
    n = len(P)
    if all(p is not None for p in P):
        return [(P, N, True)]
    start = next(i for i in range(n) if P[i] is None)
    runs, cur = [], ([], [])
    for k in range(1, n + 1):
        i = (start + k) % n
        if P[i] is None:
            if len(cur[0]) > 1:
                runs.append((cur[0], cur[1], False))
            cur = ([], [])
        else:
            cur[0].append(P[i])
            cur[1].append(N[i])
    if len(cur[0]) > 1:
        runs.append((cur[0], cur[1], False))
    return runs


def push_over(P, N, sweater, closed):
    """How far out each point of a strip of neckwear has to go to lie on top
    of the sweater instead of on the skin (0 where there's no sweater)."""
    tree = BVHTree.FromObject(sweater, bpy.context.evaluated_depsgraph_get())
    loc = sweater.location
    rows, cols = len(P), len(P[0])
    far = [[0.0] * cols for _ in range(rows)]
    for i in range(rows):
        for j in range(cols):
            hit = tree.ray_cast(P[i][j] + N[i][j] * 0.16 - loc, -N[i][j], 0.17)[0]
            if hit is not None:
                far[i][j] = max(0.0, (hit + loc - P[i][j]).dot(N[i][j]))
    top = [list(q) for q in far]
    for _ in range(8):   # evened out, so it lies smoothly, but never under the wool
        def at(i, j):
            i = i % rows if closed else max(0, min(rows - 1, i))
            return far[i][max(0, min(cols - 1, j))]
        far = [[max(top[i][j], 0.4 * far[i][j] + 0.15 * (at(i - 1, j) + at(i + 1, j) + at(i, j - 1) + at(i, j + 1))) for j in range(cols)] for i in range(rows)]
    return far


def add_sheet(bm, P, N, gap, th, closed=False, over=None):
    """A thick strip lying over the skin: P/N are rows (along it) of points
    (across it) and their outward normals. over: the sweater it lies on when
    both are worn (kept as each point's "over" move: add_over_key)."""
    rows, cols = len(P), len(P[0])
    lay = (bm.verts.layers.float_vector.get("over") or bm.verts.layers.float_vector.new("over")) if over else None   # (before any points: it would lose track of them)
    out = [[bm.verts.new(P[i][j] + N[i][j] * (gap + th)) for j in range(cols)] for i in range(rows)]
    inn = [[bm.verts.new(P[i][j] + N[i][j] * gap) for j in range(cols)] for i in range(rows)]
    if over:
        far = push_over(P, N, over, closed)
        for i in range(rows):
            for j in range(cols):
                out[i][j][lay] = inn[i][j][lay] = N[i][j] * far[i][j]
    for i in range(rows if closed else rows - 1):
        i2 = (i + 1) % rows
        for j in range(cols - 1):
            bm.faces.new((out[i][j], out[i2][j], out[i2][j + 1], out[i][j + 1]))
            bm.faces.new((inn[i][j + 1], inn[i2][j + 1], inn[i2][j], inn[i][j]))
        bm.faces.new((out[i][0], inn[i][0], inn[i2][0], out[i2][0]))
        bm.faces.new((out[i2][-1], inn[i2][-1], inn[i][-1], out[i][-1]))
    if not closed:
        for i in (0, rows - 1):
            for j in range(cols - 1):
                bm.faces.new((out[i][j], out[i][j + 1], inn[i][j + 1], inn[i][j]))


def add_lathe(bm, center, axis, profile, segs=24, closed=False):
    """A round shape spun round an axis from (height, radius) pairs."""
    a, e1, e2 = perp_basis(axis, Vector((1, 0, 0)))
    rings = []
    for h, r in profile:
        rings.append([bm.verts.new(Vector(center) + a * h + (e1 * math.cos(math.tau * k / segs) + e2 * math.sin(math.tau * k / segs)) * r)
                      for k in range(segs)])
    for i in range(len(rings) if closed else len(rings) - 1):
        r0, r1 = rings[i], rings[(i + 1) % len(rings)]
        for k in range(segs):
            bm.faces.new((r0[k], r0[(k + 1) % segs], r1[(k + 1) % segs], r1[k]))


def add_torus(bm, center, axis, R, r, segs=28, sides=8):
    add_lathe(bm, center, axis, [(r * math.sin(math.tau * i / sides), R + r * math.cos(math.tau * i / sides)) for i in range(sides)], segs, closed=True)


def add_ball(bm, center, axis, r, segs=16, rings=8, squash=1.0):
    prof = [(-r * squash * math.cos(math.pi * i / rings), max(1e-4, r * math.sin(math.pi * i / rings))) for i in range(rings + 1)]
    add_lathe(bm, center, axis, prof, segs)


def acc_object(name, bm, mask, recalc=True):
    """Finishes an accessory: pivot at its middle, painted, gear material.
    (recalc: turn its faces outward; the sweater keeps the skin's, since
    guessing goes wrong on an open shell.)"""
    if recalc:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    c = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    for v in bm.verts:
        v.co -= c
    obj = bm_object(name, bm, location=c)
    bpy.context.view_layer.update()   # so paint() sees where it really is
    for attr in list(obj.data.color_attributes):   # (the sweater starts as a copy of the skin and its mask)
        obj.data.color_attributes.remove(attr)
    paint(obj, mask)
    material(obj, "Gear")
    return obj


# Asleep, neckwear keeps its shape instead of bending with the neck (half
# went with the head and half stayed on the chest, torn through the chin):
# all of it makes this much of the head's move, and the head rests over it.
# (Not the swim dino: its long neck bends gently enough.)
NAP_NECK = {"blob": 0.0, "triceratops": 0.0, "run_dino": 0.0, "flyno": 0.0, "swim_dino": None}


UNDER_AT = (0.20, 0.45)   # from this much head (head_part) on, it covers neckwear


def head_part(p):
    """How much a point on the body goes with the head when it curls up (0 to 1)."""
    y0, z0, ny, nz, lo, hi = CURL["plane"]
    return max(frill_weight(p), smoothstep(lo, hi, (p.y - y0) * ny + (p.z - z0) * nz))


def tuck_under(obj, key, body):
    """Asleep, a triceratops's frill and head lie on top of what's round its
    neck: cloth that would lie over them slips in just under their surface,
    by the shortest way, and the rest stays as it was. Neckwear over a
    sweater sits further out, so it gets a second shape, "nap_over", for
    sleeping with both on (gear.gd). Says how many points still lie over the
    frill (it should be about none)."""
    asleep = body.data.shape_keys.key_blocks["curl"].data
    faces = [tuple(q.vertices) for q in body.data.polygons]
    whole = BVHTree.FromPolygons([v.co.copy() for v in asleep], faces)
    part = [head_part(v.co) for v in body.data.vertices]
    heady = [sum(part[k] for k in f) / len(f) for f in faces]
    loc = obj.location

    def over_head(q):
        """How far q is outside the head right by it (minus: inside), the way out, and how much this counts."""
        at, nn, f, _d = whole.find_nearest(q, 0.3)
        if at is None:
            return 1.0, Vector(), 0.0
        sd = (q - at).dot(nn)
        return sd, nn, smoothstep(UNDER_AT[0], UNDER_AT[1], heady[f]) * smoothstep(0.24, 0.16, sd)

    def tucked(pts):
        pts = [q.copy() for q in pts]
        for _go in range(8):
            for k, q in enumerate(pts):
                sd, nn, w = over_head(q)
                pts[k] = q - nn * (max(0.0, sd + 0.028) * w)
        left = sum(1 for q in pts for sd, _n, w in [over_head(q)] if sd > 0 and w > 0.5)
        print("TUCK %s: %d of %d points still over the head" % (obj.name, left, len(pts)))
        return pts
    was = [key.data[v.index].co + loc for v in obj.data.vertices]
    now = tucked(was)
    for k, q in enumerate(now):
        key.data[k].co = q - loc
    over = obj.data.attributes.get("over")
    if over:
        moves = [Vector(d.vector) for d in over.data]
        far = tucked([q + m for q, m in zip(was, moves)])
        extra = obj.shape_key_add(name="nap_over", from_mix=False)
        for v, a, b, m in zip(obj.data.vertices, now, far, moves):
            extra.data[v.index].co = v.co + (b - a - m)


# Clothes asleep: every point is pinned to the spot of skin it sits on, and as far off
# that same spot once the dino has curled up, so cloth folds wherever the skin folds and a
# cheek simply lies on top of it (tools/bake_naps.gd does the same for bandanas and scarves).
PINNED = {
    "soft": 0.045,      # m: how evenly the cloth follows the skin
    "reach": 0.16,      # m: closer than this, a cheek (or a fold of skin) presses it flat
    "thin": 0.35,       # …but never thinner than this much of itself (its layers would run into each other)
    "low": -0.065, "over": 0.22, "top": 0.045,   # at the throat a collar settles this low (along the neck from where it bends), clear of the chin: everything from "over" m below that up to "top"
    "round": (0.9, 2.4),   # …less and less from here round to here (radians from the throat)
    "solid": 0.36,      # m: pieces smaller than this (stars, buttons) keep their shape
    "roll": 0.044,      # m: a padded collar's middle sits this far off the skin…
    "least": 0.7,       # …and never gets flatter than this much of that
    "hangs": (0.07, 0.17),   # m: what hangs this far off the skin (a cape) swings along with it instead
}
ROLLS = ("puffer_vest__neck", "raincoat__neck", "hero_cape__neck")   # (they have a ring that bends as a tube)
WHOLE = ("raincoat__back", "swim_ring")                             # (the hood and the swim ring keep their shape)
PINS = ("sweater", "puffer_vest", "champion_jacket", "raincoat", "island_shirt", "overalls", "hero_cape", "swim_ring")   # (and the swim dino's tutu: the others' sits behind the bend and just rides along)


class Skin:
    """The body's skin standing and asleep (grown: as a grown blob), to pin clothes to."""

    def __init__(self, body, grown, skin_n, bare):
        import numpy as np
        keys = body.data.shape_keys.key_blocks

        def at(name):
            a = np.empty(len(body.data.vertices) * 3)
            keys[name].data.foreach_get("co", a)
            return a.reshape(-1, 3)
        body.data.calc_loop_triangles()
        self.tris = np.array([t.vertices[:] for t in body.data.loop_triangles])
        self.stand = at("Basis")
        self.asleep = at("curl")
        if grown:
            self.asleep = self.asleep + (at("grown") - self.stand) + (at("grown_curl") - self.stand)

        def out(p):
            a, b, c = (p[self.tris[:, k]] for k in range(3))
            n = np.cross(b - a, c - a)
            v = np.zeros_like(p)
            for k in range(3):
                np.add.at(v, self.tris[:, k], n)
            return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-12)
        tree = lambda pts, tris: BVHTree.FromPolygons([Vector(p) for p in pts], [tuple(map(int, t)) for t in tris])
        self.neck = self.tris[self.tris.max(axis=1) < skin_n]   # (nothing's pinned to a spike)
        self.whole = tree(self.asleep, self.neck)
        if bare:   # (nor to a frill: to the body under it, which is what clothes are made to fit)
            bare.data.calc_loop_triangles()
            self.neck = self.tris = np.array([t.vertices[:] for t in bare.data.loop_triangles])
            self.stand = np.array([tuple(v.co) for v in bare.data.vertices])
            self.asleep = np.array([tuple(curled(v.co)) for v in bare.data.vertices])
        self.out0, self.out1 = out(self.stand), out(self.asleep)
        self.near = tree(self.stand, self.neck)

    def pin(self, p):
        """Where p sits: (the skin's corners, how much of each)."""
        from mathutils.geometry import barycentric_transform
        q, _n, i, _d = self.near.find_nearest(p)
        t = self.neck[i]
        w = barycentric_transform(q, *(Vector(self.stand[k]) for k in t), Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
        if any(not -0.01 <= x <= 1.01 for x in w):   # (a sliver with next to no width: its nearest corner)
            near = min(range(3), key=lambda k: (Vector(self.stand[t[k]]) - q).length)
            w = Vector([float(k == near) for k in range(3)])
        return t, w


def throat_slide(p):
    """How far down a collar's point slides at the throat."""
    y0, z0, ny, nz, _lo, _hi = CURL["plane"]
    up = Vector((0, ny, nz)).normalized()
    q = Vector((p.x, p.y - y0, p.z - z0))
    t = q.dot(up)
    r = q - up * t
    a = abs(math.atan2(r.x, r.dot(Vector((0, -up.z, up.y)))))
    P = PINNED
    return up * -(max(0.0, t - (P["low"] - P["over"])) * (P["top"] - P["low"]) / (P["over"] + P["top"] - P["low"]) * (1 - smoothstep(*P["round"], a)))


def pinned(obj, skin, slides, swings):
    """Where each point of the clothes is asleep (swings: where each would be if it only swung along)."""
    import numpy as np
    P, kind = PINNED, obj.name[4:]
    loc = obj.location
    ids, at, seen, swung = [], [], {}, []   # (points at the same spot, where two colors meet, stay together)
    for v in obj.data.vertices:
        p = v.co + loc
        k = tuple(round(x * 5000) for x in p)
        if k not in seen:
            seen[k] = len(at)
            at.append(p)
            swung.append(tuple(swings[v.index] + loc))
        ids.append(seen[k])
    n, swung = len(at), np.array(swung)

    def feet(points):
        c, w = zip(*(skin.pin(p) for p in points))
        c, w = np.array(c), np.array([tuple(x) for x in w])[:, :, None]
        mix = lambda a: (a[c] * w).sum(axis=1)
        unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-12)
        return mix(skin.stand), mix(skin.asleep), unit(mix(skin.out0)), unit(mix(skin.out1))
    A = np.array([tuple(p) for p in at])
    foot, _f, n0, _n = feet(at)
    high = ((A - foot) * n0).sum(axis=1)
    side = A - foot - n0 * high[:, None]
    foot0, foot1, n0, n1 = feet([p + throat_slide(p) for p in at] if slides else at)
    # Evenly: how far each spot goes, and which way is out there.
    far = np.empty((n, n), dtype=np.float32)
    for i in range(0, n, 500):
        far[i:i + 500] = ((A[i:i + 500, None, :] - A[None, :, :]) ** 2).sum(axis=2)
    g = np.exp(-far / (P["soft"] ** 2 * 0.8))
    g[far > (P["soft"] * 2.4) ** 2] = 0.0
    go = g @ (foot1 - foot0) / g.sum(axis=1, keepdims=True)
    out = g @ n1
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)
    # Pressed flat where a cheek lies on it, bit by bit; and right under it where it's inside one.
    press = np.ones(n)
    for i in range(n):
        d = Vector(n1[i])
        hit, hn, _i, dist = skin.whole.ray_cast(Vector(foot1[i]) + d * 0.004, d, P["reach"])
        if hit is not None and high[i] > 0.0:
            press[i] = 0.0 if hn.dot(d) > 0.0 else min(1.0, max(P["thin"], dist * 0.6 / high[i]))
    by = (far < P["soft"] ** 2 * 0.8).astype(np.float32)
    many = by.sum(axis=1)
    for _go in range(5):
        press = np.minimum(press, by @ press / many + 0.05)
    for _go in range(2):
        press = by @ press / many
    low = foot0 + go
    under = np.maximum(0.0, ((foot1 - low) * out).sum(axis=1))   # (never under the skin it's on)
    up = np.where(high > 0.0, high * press, high) + under
    done = low + out * up[:, None] + side * press[:, None]
    if kind == "hero_cape" and slides:   # (the swim dino's neck dips so far that this would crease its cape)
        w = np.array([smoothstep(*P["hangs"], h) for h in high])
        w = (by @ w / many)[:, None]
        done = done * (1 - w) + swung * w
    # Its separate pieces.
    near = [[] for _ in range(n)]
    for e in obj.data.edges:
        a, b = ids[e.vertices[0]], ids[e.vertices[1]]
        near[a].append(b)
        near[b].append(a)
    left, pieces = set(range(n)), []
    while left:
        todo = [left.pop()]
        piece = list(todo)
        while todo:
            for j in near[todo.pop()]:
                if j in left:
                    left.discard(j)
                    todo.append(j)
                    piece.append(j)
        pieces.append(np.array(piece))
    if kind in WHOLE:
        pieces = [np.arange(n)]
    for q in pieces:
        size = np.ptp(A[q], axis=0).max()
        if kind in ROLLS and size > P["solid"]:
            done[q] = rolled(A[q], n0[q], (low + out * under[:, None])[q], out[q], press[q])
        elif kind in WHOLE or size < P["solid"]:   # (the best fit, turned and moved but not bent)
            a, b = A[q].mean(axis=0), done[q].mean(axis=0)
            u, _s, vt = np.linalg.svd((A[q] - a).T @ (done[q] - b))
            flip = np.diag([1, 1, np.sign(np.linalg.det(vt.T @ u.T))])
            done[q] = (A[q] - a) @ (vt.T @ flip @ u.T).T + b
            if kind in WHOLE:   # (and lifted until it's no deeper in the skin than it was)
                was = [depth(skin.near, p) for p in A[q]]
                for _go in range(12):
                    now = [depth(skin.whole, p) for p in done[q]]
                    push = [n * (d - max(w, 0.0)) for (d, n), (w, _n) in zip(now, was) if 0.0 < d < 0.16 and d > w + 0.004]
                    if not push:
                        break
                    done[q] += np.array(sum(push, Vector()) / len(push)) * 0.8
    return [Vector(done[i]) for i in ids]


def depth(tree, p):
    """How deep under the skin p is, and which way is out."""
    q, n, _i, _d = tree.find_nearest(Vector(p))
    return (q - Vector(p)).dot(n), n


def rolled(A, n0, low, n1, press):
    """A padded collar bends along its middle and stays round."""
    import numpy as np
    N = 48
    c = A.mean(axis=0)
    up = np.linalg.svd(A - c)[2][2]   # (which way the ring faces)
    ex = np.array([1.0, 0.0, 0.0])
    ey = np.cross(up, ex)
    ey /= np.linalg.norm(ey)
    b = np.round(np.arctan2((A - c) @ ey, (A - c) @ ex) / math.tau * N).astype(int) % N
    mean = lambda a: np.array([a[b == k].mean(axis=0) for k in range(N)])
    unit = lambda a: a / np.linalg.norm(a, axis=1, keepdims=True)
    even = lambda a: a * 0.5 + (np.roll(a, 1, axis=0) + np.roll(a, -1, axis=0)) * 0.25
    mid0, o0, mid1, o1, k = mean(A), unit(mean(n0)), mean(low), unit(mean(n1)), mean(press)
    for _go in range(6):
        mid1, o1, k = even(mid1), unit(even(o1)), np.minimum(k, even(k) + 0.02)
    k = np.maximum(k, PINNED["least"])
    mid1 = mid1 + o1 * PINNED["roll"] * k[:, None]
    for _go in range(3):
        mid1 = even(mid1)

    def frames(m, o):
        t = unit(np.roll(m, -1, axis=0) - np.roll(m, 1, axis=0))
        o = unit(o - t * (o * t).sum(axis=1, keepdims=True))
        return o, np.cross(t, o)
    (a0, s0), (a1, s1) = frames(mid0, o0), frames(mid1, o1)
    q = A - mid0[b]
    return mid1[b] + (a1[b] * (q * a0[b]).sum(axis=1, keepdims=True) + s1[b] * (q * s0[b]).sum(axis=1, keepdims=True)) * k[b][:, None]


def pin_clothes(gear, body, species, skin_n, bare):
    """The sleeping shape of what's worn on the body (PINS)."""
    blob = species == "blob"
    skin, big = Skin(body, False, skin_n, bare), Skin(body, True, skin_n, None) if blob else None
    for g in gear:
        if g.parent or g.name[4:].split("__")[0] not in PINS and not (species == "swim_dino" and g.name == "Acc_tutu"):
            continue
        keys, loc = g.data.shape_keys.key_blocks, g.location
        slides = species != "swim_dino"   # (its neck starts further up)
        swing = [k.co.copy() for k in keys["curl"].data]
        now = pinned(g, skin, slides, swing)
        if blob:
            swing = [a + (b.co - v.co) + (c.co - v.co) for a, b, c, v in zip(swing, keys["grown"].data, keys["grown_curl"].data, g.data.vertices)]
            grown = pinned(g, big, slides, swing)
        for v in g.data.vertices:
            i = v.index
            keys["curl"].data[i].co = now[i] - loc
            if blob:   # (what being grown changes about it: the game adds the three up)
                keys["grown_curl"].data[i].co = v.co + (grown[i] - loc) - (keys["grown"].data[i].co - v.co) - (now[i] - loc)
        print("PINNED", g.name)


def follow_body_keys(obj, body, moves, nap=None, tuck=""):
    """Copies the body's shape keys onto an accessory: each of its points
    moves like the nearest bit of skin (the curl and the head swing, `moves`,
    are worked out exactly)."""
    keys = body.data.shape_keys
    if not keys:
        return
    bverts = body.data.vertices
    kd = KDTree(len(bverts))
    for v in bverts:
        kd.insert(v.co, v.index)
    kd.balance()
    basis = keys.key_blocks["Basis"]
    loc = obj.location
    obj.shape_key_add(name="Basis", from_mix=False)
    if "rigid" in obj:   # a hard thing on the back: all of it moves like the skin it sits on
        seat = Vector(obj["rigid"])
        i = kd.find(seat)[1]
        for kb in keys.key_blocks:
            if kb.name != "Basis" and kb.name != "curl" and kb.name not in moves and not kb.name.startswith("lean_"):
                k = obj.shape_key_add(name=kb.name, from_mix=False)
                for v in obj.data.vertices:
                    k.data[v.index].co = v.co + (kb.data[i].co - basis.data[i].co)
        del obj["rigid"]
        return
    on_head = obj.name.startswith("Acc_") and obj.name[4:] in HEADWEAR
    for kb in keys.key_blocks:
        if kb.name == "Basis" or kb.name in ("grown", "grown_curl") and on_head:   # (the head only moves: the game moves these along, gear.gd)
            continue
        if kb.name == "grown_curl" and nap == 0.0 or kb.name.startswith("lean_"):   # (a triceratops's second evolutions: trike_evolutions.py does those)
            continue
        k = obj.shape_key_add(name=kb.name, from_mix=False)
        if kb.name == "grown":
            at = grown_cloth(obj, loc)
        for v in obj.data.vertices:
            w = v.co + loc
            if kb.name == "grown":
                k.data[v.index].co = at[v.index] - loc
            elif kb.name == "grown_curl":
                k.data[v.index].co = v.co + (grown_asleep(at[v.index], head_part(w)) - at[v.index]) - (curled(w, 0.0, nap) - w)
            elif kb.name == "curl":
                k.data[v.index].co = curled(w, 0.0, nap) - loc
            elif kb.name in moves:
                k.data[v.index].co = moves[kb.name](w) - loc
            else:
                _, i, _ = kd.find(w)
                k.data[v.index].co = v.co + (kb.data[i].co - basis.data[i].co)
        if kb.name == "curl" and tuck:
            tuck_under(obj, k, body)


HEADWEAR = ("party_hat", "winter_hat", "earmuffs", "headphones", "sweatband", "lily_pad", "eyepatch", "nose_bandage", "holly_sprig", "flying_cap",
            "swim_goggles", "pilot_goggles", "sunglasses", "shutter_shades", "slick_shades", "round_glasses")


REST_SINK = {"run_dino": 0.29, "swim_dino": 0.13}   # (Tune.CURL "SINK", less a hair: how far lying down lowers the body)
REST = {"on": ("tutu", "swim_ring"), "soft": 0.035, "tilt": 0.064, "up": 0.012}


def rest_on_ground(gear, sink, blob=None, lifts=None):
    """The tutu and the swim ring never go into the grass: what would is pressed
    flat on it, standing or lying down (asleep the body comes down by `sink`,
    Tune.CURL, and tips forward a little)."""
    def press(p, floor):
        m = REST["soft"]
        return Vector((p.x, p.y, floor + m * math.exp((p.z - floor - m) / m))) if p.z < floor + m else p.copy()
    for g in gear:
        if g.parent or g.name[4:] not in REST["on"]:
            continue
        o = g.location
        keys = g.data.shape_keys.key_blocks if g.data.shape_keys else {}
        curl, grown, both = (keys.get(k) for k in ("curl", "grown", "grown_curl"))
        up = lifts or {"lean_" + k: blob.lift_of(k) / GROWN["head"] if blob else n.get("lift", 0.0) for k, n in evolutions().NUMBERS.items()}
        for v in g.data.vertices:
            i, at = v.index, v.co.copy()
            still, lying = -o.z + REST["up"], sink + REST["up"] - o.z - REST["tilt"] * at.y
            old = {k: (k.data[i].co - at) for k in keys if k.name != "Basis"} if keys else {}
            now = press(at, still)
            v.co = now
            if not keys:
                continue
            keys["Basis"].data[i].co = now
            for k, d in old.items():
                k.data[i].co = now + d
                if k.name in up and blob:   # (on top of being grown)
                    k.data[i].co = now + press(at + old[grown] + d, still - up[k.name]) - press(at + old[grown], still)
                elif k.name in up:   # (a triceratops leaning toward Run stands taller)
                    k.data[i].co = press(at + d, still - up[k.name])
            c = d_g = Vector()
            if curl:
                c = press(at + old[curl], lying) - now
                curl.data[i].co = now + c
            if grown:
                d_g = press(at + old[grown], still) - now
                grown.data[i].co = now + d_g
                all_ = at + old[grown] + (old[curl] if curl else Vector()) + (old[both] if both else Vector())
                if both:
                    both.data[i].co = press(all_, lying) - c - d_g


def drop_still_keys(obj, least=0.002):
    """Outfits: leaves out the shapes that hardly move them (a smaller download)."""
    if obj.name.split("__")[0][4:] not in OUTFITS or not obj.data.shape_keys:
        return
    keys = obj.data.shape_keys.key_blocks
    for kb in [k for k in keys if k.name != "Basis"]:
        if max((kb.data[v.index].co - v.co).length for v in obj.data.vertices) < least:
            obj.shape_key_remove(kb)


OUTFITS = ("overalls", "raincoat", "hero_cape", "tutu", "swim_ring", "champion_jacket", "puffer_vest", "island_shirt")


def add_over_key(obj):
    """The "over" shape: neckwear moved out onto the sweater (gear.gd turns
    it on when both are worn)."""
    att = obj.data.attributes.get("over")
    if att is None:
        return
    moves = [Vector(d.vector) for d in att.data]
    obj.data.attributes.remove(att)
    k = obj.shape_key_add(name="over", from_mix=False)
    for v, mv in zip(obj.data.vertices, moves):
        k.data[v.index].co = v.co + mv


def eye_spots(body, species):
    spots = []
    ax, ay, az = ACC[species]["eye_aim"]
    for s in (-1, 1):
        hit, n = surface_point(body, HEAD + Vector((s * ax, ay, az)), HEAD)
        spots.append((hit, n))
    return spots


def acc_bandana(body, species, over=None):
    """A kerchief: a band round the neck and a dotted triangle on the chest."""
    bm = bmesh.new()
    c, e = ACC[species]["neck"]
    P, N = ring_grid(body, c, e, (-0.03, 0.0, 0.03))
    add_sheet(bm, P, N, 0.012, 0.018, closed=True, over=over)
    # The flap: hangs from the front of the band down over the chest.
    top = min((row[1] for row in P), key=lambda p: p.y)
    rowsP, rowsN = [], []
    nv, nu = 7, 9
    for i in range(nv):
        v = i / (nv - 1)
        z = top.z - 0.01 - v * 0.24
        w = 0.17 * (1 - v) + 0.006
        row, nrow = [], []
        for j in range(nu):
            x = (j / (nu - 1) * 2 - 1) * w
            hit, n = surface_point(body, (x, -1.5, z), (x, 0.0, z))
            if hit is None:
                hit, n = Vector((x, top.y, z)), Vector((0, -1, 0))
            row.append(hit)
            nrow.append(n)
        rowsP.append(row)
        rowsN.append(nrow)
    add_sheet(bm, rowsP, rowsN, 0.016, 0.016, over=over)

    def mask(p, n):
        gx, gz = (p.x + 0.3) / 0.055, (p.z - 0.2) / 0.055
        fx, fz = gx - round(gx), gz - round(gz)
        return TRIM if fx * fx + fz * fz < 0.07 else MAIN
    return acc_object("Acc_bandana", bm, mask)


def bandana_mend(cloth):
    """Bramble's bandana has been mended: a small square patch and its stitches,
    lying on the finished bandana and moving with it (all its shape keys).
    Shown only on a "mended" one (Tune.ACCESSORIES, gear.gd)."""
    loc = cloth.location.copy()     # (its resting shape: not as any of its shape keys bend it)
    rest = BVHTree.FromPolygons([v.co + loc for v in cloth.data.shape_keys.key_blocks["Basis"].data], [tuple(q.vertices) for q in cloth.data.polygons])

    def at(a, b):
        got = rest.ray_cast(Vector(a), (Vector(b) - Vector(a)).normalized())
        return got[0], got[1]
    low = min(v.co.z for v in cloth.data.shape_keys.key_blocks["Basis"].data) + loc.z
    mid, n = at((-0.030, -1.6, low + 0.165), (-0.030, 0.0, low + 0.165))
    n = n if n.y < 0 else -n
    side = (Vector((1, 0, 0)) - n * n.x).normalized()
    up = side.cross(n)
    up = up if up.z > 0 else -up
    side, up = side * math.cos(0.16) + up * math.sin(0.16), up * math.cos(0.16) - side * math.sin(0.16)   # (a bit crooked)
    r = 0.040

    def on(a, b):
        w = mid + side * a * r + up * b * r
        p, m = at(w + n * 0.2, w)
        return (p, m if m.dot(n) > 0 else -m) if p is not None and (p - w).length < 0.03 else (w, n)
    bm = bmesh.new()
    tag, paint_new = _tagger(bm)

    def strip(rows, gap, thick, mask):
        was = set(bm.verts)
        got = [[on(*q) for q in row] for row in rows]
        add_sheet(bm, [[p for p, _m in row] for row in got], [[m for _p, m in row] for row in got], gap, thick)
        paint_new(was, mask)
    steps = (-1, -0.5, 0, 0.5, 1)
    strip([[(a, b) for b in steps] for a in steps], 0.0, 0.006, PART)
    for turn in range(4):
        for j in (-0.55, 0.0, 0.55):
            def q(t, w):
                a, b = t, j + w
                for _ in range(turn):
                    a, b = -b, a
                return a, b
            strip([[q(t, w) for w in (-0.09, 0.09)] for t in (0.74, 1.0, 1.26)], 0.005, 0.006, TRIM)
    o = _mask4("Acc_bandana__mend", bm, tag)
    keys = cloth.data.shape_keys.key_blocks
    basis = keys["Basis"].data
    kd = KDTree(len(basis))
    for i, v in enumerate(basis):
        kd.insert(v.co + cloth.location, i)
    kd.balance()
    near = []     # (each point goes along with the cloth right round it)
    for v in o.data.vertices:
        got = [(i, 1 / (d + 0.004) ** 2) for _c, i, d in kd.find_n(v.co + o.location, 6)]
        near.append((got, sum(w for _i, w in got)))
    o.shape_key_add(name="Basis", from_mix=False)
    for kb in keys:
        if kb.name == "Basis":
            continue
        k = o.shape_key_add(name=kb.name, from_mix=False)
        for v, (got, total) in zip(o.data.vertices, near):
            k.data[v.index].co = v.co + sum(((kb.data[i].co - basis[i].co) * w for i, w in got), Vector()) / total
    return o


def acc_scarf(body, species, over=None):
    """A chunky striped winter scarf with one end hanging down the front."""
    bm = bmesh.new()
    c, e = ACC[species]["neck"]
    c = Vector(c) + Vector((0, 0, 0.015))
    P, N = ring_grid(body, c, e, (-0.055, -0.02, 0.02, 0.055))
    add_sheet(bm, P, N, 0.022, 0.05, closed=True, over=over)
    front = min((row[1] for row in P), key=lambda p: p.y)
    rowsP, rowsN = [], []
    nv, nu = 9, 5
    for i in range(nv):
        v = i / (nv - 1)
        z = front.z - 0.02 - v * 0.34
        x0 = -0.10 - 0.03 * v
        row, nrow = [], []
        for j in range(nu):
            x = x0 + (j / (nu - 1) - 0.5) * 0.11
            hit, n = surface_point(body, (x, -1.5, z), (x, 0.0, z))
            if species == "flyno" and rowsP:   # (its chest tucks up high: past it the end just hangs down)
                y = rowsP[-1][j].y + 0.012
                if hit is None or hit.y > y:
                    hit, n = Vector((x, y, z)), Vector((0, -1, 0.1)).normalized()
            if hit is None:
                hit, n = Vector((x, front.y, z)), Vector((0, -1, 0))
            row.append(hit + Vector((0, -0.03 * (1 - v), 0)))
            nrow.append(n)
        rowsP.append(row)
        rowsN.append(nrow)
    add_sheet(bm, rowsP, rowsN, 0.03, 0.04, over=over)

    def mask(p, n):
        if p.z < front.z - 0.05:     # the hanging end: stripes across it
            return TRIM if int((front.z - p.z) / 0.055) % 2 == 1 else MAIN
        a = math.atan2(p.x, -(p.y - c.y))
        return TRIM if int((a + math.pi) / (math.tau / 12)) % 2 == 1 else MAIN
    return acc_object("Acc_scarf", bm, mask)


def acc_party_hat(body, species):
    """A striped cone hat with a pompom, tipped a little forward."""
    bm = bmesh.new()
    hy = ACC[species]["hat_y"]
    top, n = cast_out(body, (0, hy, HEAD.z), (0, -0.25, 1))
    axis = Vector((0.12, -0.28, 1)).normalized()
    base = top - axis * 0.035
    H, R = 0.40, 0.13
    prof = [(0, 0.0), (0, R)] + [(H * k / 8, R * (1 - k / 8) + 0.008) for k in range(1, 9)]
    add_lathe(bm, base, axis, prof, 28)
    tip = base + axis * (H + 0.035)
    add_ball(bm, tip, axis, 0.055)
    ahat, e1, e2 = perp_basis(axis, Vector((1, 0, 0)))

    def mask(p, nn):
        if (p - tip).length < 0.07:
            return PART
        q = p - base
        h = q.dot(ahat) / H
        ang = math.atan2(q.dot(e2), q.dot(e1))
        return TRIM if int((h * 5 + ang / math.tau) * 2) % 2 == 1 else MAIN
    return acc_object("Acc_party_hat", bm, mask)


def acc_earmuffs(body, species, kind="earmuffs"):
    """Two fluffy muffs where ears would be, joined by a band over the head.
    kind "headphones" (Neon Night): round cups instead, each with a glowing
    face (PART), on a thicker dark band (TRIM)."""
    bm = bmesh.new()
    my = ACC[species]["muff_y"]
    c = HEAD + Vector((0, my, 0.04))
    phones = kind == "headphones"
    muffs = []
    faces = []
    for s in (-1, 1):
        hit, n = cast_out(body, c, (s, 0, 0.05))
        muffs.append((hit, n))
        if phones:
            # A short round cup: rim on the head, a slightly smaller face out front.
            add_lathe(bm, hit + n * 0.005, n, [(0.0, 0.0), (0.0, 0.105), (0.05, 0.112), (0.085, 0.1), (0.095, 0.07), (0.098, 0.0)], 28)
            faces.append(hit + n * 0.098)
        else:
            add_ball(bm, hit + n * 0.035, n, 0.095, segs=20, rings=10, squash=0.55)
    a = Vector((0, -1, 0))
    P, N = ring_grid(body, c, c + a, (-0.03, 0.0, 0.03) if phones else (-0.022, 0.0, 0.022), n=48,
                     keep=lambda p: p.z > c.z + 0.02)
    for rp, rn, closed in split_runs(P, N):
        add_sheet(bm, rp, rn, 0.04 if phones else 0.035, 0.034 if phones else 0.026, closed=closed)

    def mask(p, n):
        if phones and min((p - f).length for f in faces) < 0.075:
            return PART
        return MAIN if min((p - h).length for h, _ in muffs) < 0.13 else TRIM
    return acc_object("Acc_" + kind, bm, mask)


# Eyewear: one piece across the front of the face, resting on the snout (the
# owner's references; first drafts in concepts/glasses). Everything is laid
# out as (degrees round the head, height from the eyes' middle) on a wide,
# flattish curve in front of the face.
# side / front: how far that curve stands from the middle of the head beside
# the eyes and over the snout; strap: how far round the goggles' strap goes.
EYEWEAR = {
    "blob": {"side": 0.405, "front": 0.500, "strap": 180},
    "triceratops": {"side": 0.450, "front": 0.500, "strap": 112},   # tucks in behind the frill
    "flyno": {"side": 0.405, "front": 0.500, "strap": 180},
    "run_dino": {"side": 0.405, "front": 0.505, "strap": 180},
    "swim_dino": {"side": 0.372, "front": 0.496, "strap": 180},
}
# The outlines' right halves, from the middle of the top edge round to the
# middle of the bottom (which then rests wherever the snout is).
GOGGLES = [(0, .165), (20, .185), (46, .185), (67, .155), (74, .03), (67, -.10), (48, -.15), (29, -.125), (17, -.02), (0, .06)]
# Aviator goggles: one round, slightly teardrop lens per eye (whole outline,
# right side), in soft leather cups with brass rims.
AVIATOR = [(17, .125), (29, .185), (46, .195), (62, .15), (70, .045), (67, -.075), (55, -.155), (40, -.155), (26, -.095), (16, .01), (13, .075)]
SHADES = [(0, .125), (16, .135), (80, .235), (72, .05), (50, -.155), (24, -.03), (10, .07), (0, .078)]
SHADES_LENS = [(9, .106), (17, .112), (68, .182), (63, .04), (49.5, -.112), (27, -.01), (14, .083)]


# Slick shades (Riff's): a slanted lens per eye, high at the temples and
# low by the nose, with a streak of light down each.
SLICK = [(17, .030), (40, .078), (71, .135), (73, .06), (67, -.085), (45, -.092), (22, -.085)]
SLICK_STREAK = [(37, .062), (52, .090), (46, .02), (50, -.082), (35, -.082), (40, .0)]


class FaceCurve:
    """The curve eyewear is built on, for one dino's head."""

    def __init__(self, body, species):
        dg = bpy.context.evaluated_depsgraph_get()
        self.skin = BVHTree.FromObject(body, dg)
        eye = bpy.data.objects["EyeL"]
        pts = [eye.matrix_world @ v.co for v in eye.data.vertices]
        ys, zs = [p.y for p in pts], [p.z for p in pts]
        self.z = (min(zs) + max(zs)) / 2
        self.cy = (min(ys) + max(ys)) / 2 + 0.28
        self.fit = EYEWEAR[species]
        self.k = min(1.0, max(0.74, self.skin_r(45, 0.0) / 0.37))   # smaller heads, smaller glasses

    def way(self, deg):
        a = math.radians(deg)
        return Vector((math.sin(a), -math.cos(a), 0))

    def skin_r(self, deg, h):
        d = self.way(deg)
        c = Vector((0.0007, self.cy, self.z + h))
        hit = self.skin.ray_cast(c + d * 3 + Vector((0, 0, 0.0009)), -d)[0]
        return max(0.0, (hit - c).dot(d)) if hit else 0.0

    def curve(self, deg, h):
        a = math.radians(min(abs(deg), 90))
        n = 2.5
        r = 1.0 / ((math.sin(a) / self.fit["side"]) ** n + (math.cos(a) / self.fit["front"]) ** n) ** (1 / n)
        return r - 0.42 * max(0.0, h)   # (leaning back toward the forehead)

    def at(self, deg, h, out=0.0):
        return Vector((0, self.cy, self.z + h)) + self.way(deg) * (self.curve(deg, h) + out)

    def rest(self, deg, h, gap):
        while h < 0.16 and self.skin_r(deg, h) > self.curve(deg, h) - gap:
            h += 0.004
        return h

    def outline(self, half, gap, soft):
        """A closed outline, resting on the face, its corners rounded `soft` times."""
        pts = [(d, h * self.k) for d, h in half]
        if half[0][0] == 0:
            pts = pts + [(-d, h) for d, h in reversed(pts[1:-1])]
        n = len(pts)
        out = []
        for i in range(n):
            (a, b), (c, d) = pts[i], pts[(i + 1) % n]
            for t in range(7):
                q = (a + (c - a) * t / 7, b + (d - b) * t / 7)
                out.append(q if q[1] > 0.1 * self.k else (q[0], self.rest(q[0], q[1], gap)))
        for _ in range(soft):
            m = len(out)
            out = [tuple((out[i - 1][j] + 2 * out[i][j] + out[(i + 1) % m][j]) / 4 for j in (0, 1)) for i in range(m)]
        return out


# Round glasses: a true circle of wire round each eye, tipped to face the way
# the eye does. r: its size; wire: half its thickness; in: a little toward
# the snout; up: from the middle of the eye; lift: off the skin (all metres).
ROUND = {"r": 0.158, "wire": 0.0165, "in": 0.012, "up": 0.008, "lift": 0.030}


OUTLINE_K = 220.0   # (puts degrees and metres on one scale, to work on outlines flat)


def in_outline(loop, d, h):
    c = False
    for (x0, y0), (x1, y1) in zip(loop, loop[1:] + loop[:1]):
        if (y0 > h) != (y1 > h) and d < (x1 - x0) * (h - y0) / (y1 - y0) + x0:
            c = not c
    return c


def eyewear_plate(bm, face, loop, front, back, step=5.0):
    """The outline filled in as a curved plate, `front` to `back` metres off the curve."""
    P = [Vector((d, h * OUTLINE_K)) for d, h in loop]
    grid = []
    y = min(p.y for p in P)
    while y < max(p.y for p in P):
        x = min(p.x for p in P)
        while x < max(p.x for p in P):
            q = Vector((x, y))
            if in_outline(loop, x, y / OUTLINE_K) and min((q - p).length for p in P) > step * 0.6:
                grid.append(q)
            x += step
        y += step
    pts, _e, tris, *_ = delaunay_2d_cdt(P + grid, [], [list(range(len(P)))], 1, 1e-5)
    layers = [[bm.verts.new(face.at(p.x, p.y / OUTLINE_K, o)) for p in pts] for o in (front, back)]
    edges = {}
    for t in tris:
        bm.faces.new([layers[0][i] for i in t])
        bm.faces.new([layers[1][i] for i in reversed(t)])
        for i in range(len(t)):
            e = (t[i], t[(i + 1) % len(t)])
            if (e[1], e[0]) in edges:
                del edges[(e[1], e[0])]
            else:
                edges[e] = True
    for a, b in edges:
        bm.faces.new((layers[0][b], layers[0][a], layers[1][a], layers[1][b]))


def eyewear_tube(bm, P, out, wide, deep, sides=12, closed=True):
    """A rounded rim along a line (`out`: which way is away from the face)."""
    n = len(P)
    rings = []
    for i in range(n):
        a, b = (P[(i + 1) % n], P[i - 1]) if closed else (P[min(i + 1, n - 1)], P[max(i - 1, 0)])
        t = (a - b).normalized()
        o = (out[i] - t * out[i].dot(t)).normalized()
        s = t.cross(o)
        ring = []
        for k in range(sides):
            c, d = math.cos(math.tau * k / sides), math.sin(math.tau * k / sides)
            sq = [math.copysign(abs(x) ** 0.72, x) for x in (c, d)]   # (squarish, like moulded rubber)
            ring.append(bm.verts.new(P[i] + s * sq[0] * wide + o * sq[1] * deep))
        rings.append(ring)
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if not closed:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])


def eyewear_band(bm, face, deg0, deg1, h0, h1, half0, half1, gap, thick):
    """A strap (or an arm) over the skin from one angle to another, both sides."""
    level = face.fit["strap"] < 180   # (over the triceratops's bumpier cheeks)
    for side in (1, -1):
        rows = []
        n = max(6, int(abs(deg1 - deg0) / 4))
        for i in range(n + 1):
            t = i / n
            d, h, w = deg0 + (deg1 - deg0) * t, h0 + (h1 - h0) * t, half0 + (half1 - half0) * t
            row = []
            for q in (-1, 0, 1):
                r = max(face.skin_r(side * d, h + q * w), 0.04)
                if t < 0.35:   # from the frame's edge down onto the skin
                    r = max(r, (face.curve(d, h + q * w) - 0.03) * (1 - t / 0.35) + r * (t / 0.35))
                row.append(r)
            if level:
                row = [max(row) - 0.16 * max(0.0, t - 0.55) / 0.45] * 3   # (its end sinks in under the frill)
            u = face.way(side * d)
            c = [Vector((0, face.cy, face.z + h + q * w)) for q in (-1, 0, 1)]
            rows.append([[bm.verts.new(c[k] + u * (row[k] + gap + e)) for k in range(3)] for e in (thick, 0.0)])
        for (o0, i0), (o1, i1) in zip(rows, rows[1:]):
            for k in range(2):
                bm.faces.new((o0[k], o1[k], o1[k + 1], o0[k + 1]))
                bm.faces.new((i0[k + 1], i1[k + 1], i1[k], i0[k]))
            bm.faces.new((o0[0], i0[0], i1[0], o1[0]))
            bm.faces.new((o1[2], i1[2], i0[2], o0[2]))
        for o, i in (rows[0], rows[-1]):
            for k in range(2):
                bm.faces.new((o[k], o[k + 1], i[k + 1], i[k]))


def eyewear_shine(bm, face, strips, out):
    """Slanted shines on the lenses: flat strips facing outward (one-sided,
    so they get no ink line)."""
    for d0, d1, h0, h1, lean in strips:
        for side in (1, -1):
            a, b = (d0, d1) if side > 0 else (-d1, -d0)
            rows = []
            for i in range(9):
                t = i / 8
                h = (h0 + (h1 - h0) * t) * face.k
                rows.append([bm.verts.new(face.at(x + lean * t, h, out)) for x in (a, b)])
            for p, q in zip(rows, rows[1:]):
                f = bm.faces.new((p[0], p[1], q[1], q[0]))
                f.normal_update()
                if f.normal.dot(f.calc_center_median() - Vector((0, face.cy, face.z))) < 0:
                    f.normal_flip()


def acc_eyewear(body, species, kind):
    """Aviator goggles (a round lens per eye in leather cups with brass rims,
    joined by a bridge), swimming goggles (a chunky rounded frame on a strap; the lens is open,
    with just the shine, so the eyes show), sunglasses (sharp dark lenses in a
    pointy frame), shutter shades (the same frame with glowing slats) or round
    glasses (a circle of wire per eye, with no lenses in them)."""
    face = FaceCurve(body, species)
    k = face.k
    parts = []           # (its mesh, its mask, whether it's solid)

    def part(mask, make, solid_part=True):
        bm = bmesh.new()
        make(bm)
        if solid_part:
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        parts.append((bm, mask))

    if kind == "pilot_goggles":
        for s in (1, -1):
            half = [(s * d, h) for d, h in AVIATOR]
            loop = face.outline(half if s > 0 else half[::-1], 0.034 * k, 26)
            out = [face.way(d) for d, h in loop]
            mid = sum((face.at(d, h) for d, h in loop), Vector()) / len(loop)

            def cup(bm):   # the soft leather, from the face out to the rim
                rows = []
                for d, h in loop:
                    p = face.at(d, h, 0.004)
                    r = min(face.skin_r(d, h), face.curve(d, h) - 0.01) - 0.02
                    q = Vector((0, face.cy, face.z + h)) + face.way(d) * max(r, 0.12)
                    away = (p - mid)
                    away = (away - face.way(d) * away.dot(face.way(d))).normalized()
                    puff = (p + q) / 2 + away * 0.044 * k   # (it bulges, like padding)
                    rows.append([bm.verts.new(x) for x in (p + away * 0.022 * k, puff, q + away * 0.03 * k, q - away * 0.004, p - away * 0.010 * k)])
                for a, b in zip(rows, rows[1:] + rows[:1]):
                    for j in range(5):
                        bm.faces.new((a[j], b[j], b[(j + 1) % 5], a[(j + 1) % 5]))
            part(MAIN, cup)
            part(TRIM, lambda bm: eyewear_tube(bm, [face.at(d, h, 0.012 * k) for d, h in loop], out, 0.020 * k, 0.020 * k, 10))
        # The bridge over the snout, and the strap with a brass buckle each side.
        b = [(d, 0.105 * k) for d in range(-17, 18, 2)]
        part(TRIM, lambda bm: eyewear_tube(bm, [face.at(d, h, 0.012 * k) for d, h in b], [face.way(d) for d, h in b], 0.017 * k, 0.015 * k, 8, closed=False))
        part(MAIN, lambda bm: eyewear_band(bm, face, 64, face.fit["strap"], 0.02 * k, 0.0, 0.034 * k, 0.034 * k, 0.010, 0.022))

        def buckles(bm):
            for s in (1, -1):
                d = 84
                c = Vector((0, face.cy, face.z + 0.016 * k)) + face.way(s * d) * (face.skin_r(s * d, 0.016 * k) + 0.036)
                t, u = Vector((-face.way(s * d).y, face.way(s * d).x, 0)), Vector((0, 0, 1))
                P = [c + t * x * 0.030 * k + u * y * 0.046 * k for x, y in ((-1, -1), (0, -1.08), (1, -1), (1.08, 0), (1, 1), (0, 1.08), (-1, 1), (-1.08, 0))]
                eyewear_tube(bm, P, [face.way(s * d)] * len(P), 0.009 * k, 0.009 * k, 8)
        part(TRIM, buckles)
        part(PART, lambda bm: eyewear_shine(bm, face, [(51, 55, -0.01, 0.105, 6), (58, 59.5, 0.01, 0.095, 6)], 0.010 * k), False)
    elif kind == "round_glasses":
        R = ROUND
        r, wire = R["r"] * k, R["wire"] * k
        eye = bpy.data.objects["EyeL"]
        pts = [eye.matrix_world @ v.co for v in eye.data.vertices]
        e = sum(pts, Vector()) / len(pts)
        deg = math.degrees(math.atan2(abs(e.x), -(e.y - face.cy)))
        ends = {}
        for s in (1, -1):
            n = face.way(s * deg)
            t = Vector((-n.y, n.x, 0)) * s          # (toward the back of the head)
            mid = Vector((abs(e.x) * s, e.y, face.z + R["up"] * k)) - t * R["in"] * k
            m = 72
            ring = [mid + (t * math.cos(math.tau * i / m) + Vector((0, 0, 1)) * math.sin(math.tau * i / m)) * r for i in range(m)]

            def off(q):   # how far out along n the skin is there
                hit = face.skin.ray_cast(q + n * 2 + Vector((0.0007, 0, 0.0009)), -n)[0]
                return (hit - q).dot(n) if hit and (hit - q).dot(n) > -0.25 else -0.25
            need = [off(q) + R["lift"] * k for q in ring]
            flat = sorted(need)[int(m * 0.80)]      # flat, but for where the snout is in the way
            push = [max(flat, x) for x in need]
            for _ in range(10):
                push = [max(need[i] - 0.010 * k, (push[i - 1] + 2 * push[i] + push[(i + 1) % m]) / 4) for i in range(m)]
            P = [q + n * o for q, o in zip(ring, push)]
            part(MAIN, lambda bm: eyewear_tube(bm, P, [n] * m, wire, wire, 10))
            ends[s] = (P[m // 2 - 5], P[2])         # by the snout, and by the temple

            def hinge(bm):   # a little rounded tab where the arm starts
                a = P[0]
                w = [a + t * x * k + n * (-0.008 * k) for x in (0.004, 0.018, 0.034)]
                rows = []
                for q, h in zip(w, (0.036, 0.040, 0.026)):
                    rows.append([bm.verts.new(q + Vector((0, 0, z * h * k)) + n * o * 0.015 * k)
                                 for z, o in ((-1, -1), (-1, 0.5), (-0.6, 1), (0.6, 1), (1, 0.5), (1, -1))])
                for u, v in zip(rows, rows[1:]):
                    for j in range(6):
                        bm.faces.new((u[j], v[j], v[(j + 1) % 6], u[(j + 1) % 6]))
                bm.faces.new(rows[0])
                bm.faces.new(rows[-1])
            part(MAIN, hinge)
        # The bridge: a small arch over the snout.
        a, b = ends[1][0], ends[-1][0]
        c = Vector((0, face.cy, 0))
        d0 = math.degrees(math.atan2(a.x, -(a.y - face.cy)))
        r0 = math.hypot(a.x, a.y - face.cy)
        line = []
        for i in range(21):
            f = i / 20 * 2 - 1
            h = a.z - face.z + 0.030 * k * (1 - f * f) + 0.006 * k * math.cos(f * math.pi * 1.5)
            d = -d0 * f
            over = max(r0 * (1 - 0.0 * f), face.skin_r(d, h) + 0.022 * k) if abs(f) < 0.98 else r0
            line.append((d, h, over))
        rr = [q[2] for q in line]
        for _ in range(4):
            rr = [rr[0]] + [max(line[i][2] - 0.012 * k, (rr[i - 1] + 2 * rr[i] + rr[i + 1]) / 4) for i in range(1, 20)] + [rr[-1]]
        part(MAIN, lambda bm: eyewear_tube(bm, [Vector((0, face.cy, face.z + h)) + face.way(d) * o for (d, h, _q), o in zip(line, rr)],
                                           [face.way(d) for d, _h, _q in line], wire * 0.95, wire * 0.95, 10, closed=False))
        # The arms, along the side of the head.
        for s in (1, -1):
            p0 = ends[s][1]
            g0 = math.degrees(math.atan2(p0.x * s, -(p0.y - face.cy))) + 4
            q0 = math.hypot(p0.x, p0.y - face.cy) - 0.004
            g1 = min(128, face.fit["strap"])
            arm = []
            for i in range(17):
                f = i / 16
                d = g0 + (g1 - g0) * f
                h = R["up"] * k + 0.012 * k * f
                skin = face.skin_r(s * d, h) + 0.019 * k
                if face.fit["strap"] < 180:
                    skin -= 0.16 * max(0.0, f - 0.55) / 0.45
                o = max(skin, q0 * (1 - f / 0.4) + skin * f / 0.4) if f < 0.4 else skin
                arm.append((s * d, h, o))
            part(MAIN, lambda bm: eyewear_tube(bm, [Vector((0, face.cy, face.z + h)) + face.way(d) * o for d, h, o in arm],
                                               [face.way(d) for d, _h, _o in arm], wire * 0.9, wire * 0.7, 8, closed=False))
    elif kind == "slick_shades":
        face.z += 0.022
        for s in (1, -1):
            half = [(s * d, h) for d, h in SLICK]
            loop = face.outline(half if s > 0 else half[::-1], 0.012 * k, 2)
            P = [face.at(d, h) for d, h in loop]
            part(TRIM, lambda bm: eyewear_plate(bm, face, loop, 0.006 * k, -0.010 * k))
            part(MAIN, lambda bm: eyewear_tube(bm, P, [face.way(d) for d, h in loop], 0.018 * k, 0.019 * k, 8))
            half = [(s * d, h) for d, h in SLICK_STREAK]
            glare = face.outline(half if s > 0 else half[::-1], -1.0, 3)
            part(PART, lambda bm: eyewear_plate(bm, face, glare, 0.013 * k, 0.004 * k))
        b = [(d, (0.030 + 0.020 * math.cos(math.radians(d * 4.6))) * k) for d in range(-19, 20, 2)]
        part(MAIN, lambda bm: eyewear_tube(bm, [face.at(d, h, 0.004) for d, h in b], [face.way(d) for d, h in b], 0.013 * k, 0.012 * k, 8, closed=False))
        part(MAIN, lambda bm: eyewear_band(bm, face, 72, min(112, face.fit["strap"]), 0.095 * k, 0.05 * k, 0.020 * k, 0.012 * k, 0.010, 0.018))
    elif kind == "swim_goggles":
        loop = face.outline(GOGGLES, 0.022 * k, 5)
        P = [face.at(d, h) for d, h in loop]

        def frame(bm):
            eyewear_tube(bm, P, [face.way(d) for d, h in loop], 0.025 * k, 0.034 * k)

        def skirt(bm):   # behind the rim, back to the face all the way round
            rows = []
            for (d, h), p in zip(loop, P):
                r = min(face.skin_r(d, h), face.curve(d, h) - 0.01) - 0.02
                q = Vector((0, face.cy, face.z + h)) + face.way(d) * max(r, 0.12)
                s = (p - Vector((0, face.cy, face.z + 0.02))).normalized() * 0.008
                rows.append([bm.verts.new(x) for x in (p + s, q + s, q - s, p - s)])
            for a, b in zip(rows, rows[1:] + rows[:1]):
                for j in range(4):
                    bm.faces.new((a[j], b[j], b[(j + 1) % 4], a[(j + 1) % 4]))
        part(TRIM, frame)
        part(TRIM, skirt)
        part(MAIN, lambda bm: eyewear_band(bm, face, 70, face.fit["strap"], 0.03 * k, 0.0, 0.040 * k, 0.036 * k, 0.010, 0.022))
        part(PART, lambda bm: eyewear_shine(bm, face, [(51, 55, -0.02, 0.115, 7), (58, 59.5, 0.0, 0.115, 7)], 0.012 * k), False)
    else:
        loop = face.outline(SHADES, 0.012 * k, 1)
        P = [face.at(d, h, -0.002) for d, h in loop]
        out = [face.way(d) for d, h in loop]
        if kind == "sunglasses":
            part(MAIN, lambda bm: eyewear_plate(bm, face, loop, 0.012 * k, -0.016 * k))
            part(MAIN, lambda bm: eyewear_tube(bm, P, out, 0.013 * k, 0.017 * k, 8))   # (a rounded edge: the ink line stays whole round the points)
            for s in (1, -1):
                half = [(s * d, h) for d, h in SHADES_LENS]
                lens = face.outline(half if s > 0 else half[::-1], 0.03 * k, 1)
                part(PART, lambda bm: eyewear_plate(bm, face, lens, 0.022 * k, 0.008 * k))
            part(TRIM, lambda bm: eyewear_shine(bm, face, [(37, 42, 0.015, 0.105, 8), (46, 48, 0.02, 0.11, 8)], 0.026 * k), False)
        else:
            part(MAIN, lambda bm: eyewear_tube(bm, P, out, 0.017 * k, 0.019 * k, 8))
            for h in (0.125, 0.035, -0.055):   # the slats, wherever the frame's open at that height
                run = []
                for i in range(-88, 90, 2):
                    if in_outline(loop, i, h * k):
                        run.append(i)
                    if run and (run[-1] != i or i == 88):
                        if len(run) > 3:
                            part(MAIN, lambda bm: eyewear_tube(bm, [face.at(d, h * k, -0.002) for d in run], [face.way(d) for d in run], 0.017 * k, 0.010 * k, 6, closed=False))
                        run = []
        part(MAIN, lambda bm: eyewear_band(bm, face, 74, min(112, face.fit["strap"]), 0.135 * k, 0.05 * k, 0.030 * k, 0.012 * k, 0.012, 0.020))
    # All in one mesh; the mask goes by which part a point came from.
    whole = bmesh.new()
    spots = []
    for bm, mask in parts:
        new = {v: whole.verts.new(v.co) for v in bm.verts}
        spots += [(v.co.copy(), mask) for v in bm.verts]
        for f in bm.faces:
            whole.faces.new([new[v] for v in f.verts])
        bm.free()
    near = KDTree(len(spots))
    for i, (co, _m) in enumerate(spots):
        near.insert(co, i)
    near.balance()
    return acc_object("Acc_" + kind, whole, lambda p, n: spots[near.find(p)[1]][1], recalc=False)


def acc_sweater(body, species):
    """A cozy knit sweater: rings of stitches round the body from the collar
    to the hem (SWEATER), with thick ribbed ends that close onto the skin and
    a zigzag band. Built as an even grid, so its edges and lines are clean."""
    sw, K = SWEATER[species], KNITS
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    inv = body.matrix_world.inverted()

    def outside_in(c, d):   # the outermost skin that way
        hit = tree.ray_cast(inv @ (c + d * 1.6), -d)[0]
        return None if hit is None else (hit - inv @ c).dot(d)
    ends = []
    for (y, z), n in (sw["collar"], sw["hem"]):
        n = Vector((0, n[0], n[1])).normalized()
        ends.append((n, n.dot(Vector((0, y, z))), Vector((0, y, z))))
    cu = K["cuff"]
    m = K["rows"]
    # (how far along, how far off the skin, is it ribbing) for each row
    prof = [(0.0, -0.012, 1), (0.0, 0.030, 1), (0.012, K["roll"] * 0.93, 1), (cu * 0.5, K["roll"], 1), (cu * 0.93, K["roll"] * 0.93, 1), (cu, K["thick"] + 0.004, 1), (cu, K["thick"], 0)]
    mid = [(cu + (1 - 2 * cu) * i / m, K["thick"], 0) for i in range(1, m)]
    prof = prof + mid + [(1 - t, o, k) for t, o, k in reversed(prof)]
    nu = K["around"]
    X = Vector((1, 0, 0))
    P = []
    for t, _o, _k in prof:
        n = ends[0][0] * (1 - t) + ends[1][0] * t
        d = ends[0][1] * (1 - t) + ends[1][1] * t
        size = n.length
        n, d = n / size, d / size
        e = n.cross(X).normalized()          # along the cut, front to back
        c = ends[0][2].lerp(ends[1][2], t)
        c = c - n * (n.dot(c) - d)
        a, b = outside_in(c, e), outside_in(c, -e)
        c = c + e * ((a if a else 0.2) - (b if b else 0.2)) * 0.5   # (its middle)
        P.append((c, [X * math.cos(math.tau * i / nu) + e * math.sin(math.tau * i / nu) for i in range(nu)]))
    rad = []
    for c, dirs in P:
        r = [outside_in(c, q) for q in dirs]
        for i in range(nu):
            if r[i] is None:
                r[i] = next((r[(i + k) % nu] for k in range(1, nu) if r[(i + k) % nu]), 0.2)
        rad.append(r)
    raw = [list(r) for r in rad]
    for _ in range(10):   # knitted wool bridges the hollows: smooth, but never inside the skin
        new = []
        for j in range(len(rad)):
            up, dn = rad[max(0, j - 1)], rad[min(len(rad) - 1, j + 1)]
            new.append([max(raw[j][i], 0.4 * rad[j][i] + 0.2 * (rad[j][i - 1] + rad[j][(i + 1) % nu]) + 0.1 * (up[i] + dn[i])) for i in range(nu)])
        rad = new
    skin = [[c + dirs[i] * rad[j][i] for i in range(nu)] for j, (c, dirs) in enumerate(P)]
    # Which way is out, from the grid itself (evened out, so it's soft).
    out = []
    for j, (c, dirs) in enumerate(P):
        row = []
        for i in range(nu):
            j0, j1 = max(0, j - 3), min(len(P) - 1, j + 3)
            n = (skin[j][(i + 2) % nu] - skin[j][i - 2]).cross(skin[j1][i] - skin[j0][i])
            n = n.normalized() if n.length > 1e-9 else dirs[i].copy()
            if n.dot(dirs[i]) < 0:
                n = -n
            row.append((n + dirs[i] * 0.5).normalized())
        out.append(row)
    for _ in range(4):
        out = [[(out[j][i] * 2 + out[j][i - 1] + out[j][(i + 1) % nu] + out[max(0, j - 1)][i] + out[min(len(P) - 1, j + 1)][i]).normalized() for i in range(nu)] for j in range(len(P))]
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    at, tall, points, half = K["zig"]
    grid = []
    for j, (t, off, rib) in enumerate(prof):
        row = []
        for i in range(nu):
            v = bm.verts.new(skin[j][i] + out[j][i] * off)
            zig = abs(((i / nu * points) % 1.0) * 2 - 1) - 0.5
            trim = 1.0 if rib else max(0.0, min(1.0, 0.5 + 14.0 * (half - abs(t - at - zig * tall))))
            v[col] = (trim, 1.0 if i % K["line"] == 0 else 0.0, 0.0, 1.0)
            row.append(v)
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for i in range(nu):
            i2 = (i + 1) % nu
            bm.faces.new((a[i], a[i2], b[i2], b[i]))
    bm.normal_update()
    f = bm.faces[:] and max(bm.faces, key=lambda q: q.calc_area())
    if f.normal.dot(f.calc_center_median() - P[len(P) // 2][0]) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    c = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    for v in bm.verts:
        v.co -= c
    obj = bm_object("Acc_sweater", bm, location=c)
    use_colors(obj)
    material(obj, "Gear")
    bpy.context.view_layer.update()
    return obj


# The winter hat: the sweater's knit (same stitches, cream ribbed cuff and
# zigzag band) as a cozy cap with a big pompom. Per species: a point inside the
# head it's wrapped round, which way its top points (y, z), and how far down it
# comes (degrees from the top), and how much it stands up at the top (0.10 m
# if not given). The triceratops's sits on its forehead. Fin ears,
# spikes and crests poke out through it.
WINTER_HAT = {
    "blob": ((0, -0.37, 1.06), (0.26, 1.0), 62),
    "run_dino": ((0, -0.38, 1.24), (0.22, 1.0), 60),
    "swim_dino": ((0, -0.44, 1.02), (0.22, 1.0), 60),
    "flyno": ((0, -0.36, 1.06), (0.24, 1.0), 60),
    "triceratops": ((0, -0.20, 1.06), (-0.36, 1.0), 33, 0.19),   # (on the forehead, behind the horns: further back it hung off the frill's edge)
}


def acc_winter_hat(body, species):
    (cx, cy, cz), (ay, az), low, *up = WINTER_HAT[species]
    up = up[0] if up else 0.10
    K = KNITS
    c = Vector((cx, cy, cz))
    axis = Vector((0, ay, az)).normalized()
    X = Vector((1, 0, 0))
    e = axis.cross(X).normalized()
    nu, m, cu = 96, 34, 0.26
    # (how far up from the rim, how far off the skin, is it ribbing)
    prof = [(0.0, -0.012, 1), (0.0, 0.034, 1), (0.015, K["roll"], 1), (cu * 0.5, K["roll"] + 0.006, 1), (cu * 0.93, K["roll"], 1), (cu, K["thick"] + 0.004, 1), (cu, K["thick"], 0)]
    prof += [(cu + (1 - cu) * i / m, K["thick"], 0) for i in range(1, m)]
    dirs = []
    for t, _o, _k in prof:
        a = math.radians(low) * (1 - t)
        dirs.append([axis * math.cos(a) + (X * math.cos(math.tau * i / nu) + e * math.sin(math.tau * i / nu)) * math.sin(a) for i in range(nu)])
    rad = []
    for row in dirs:
        r = []
        for d in row:
            hit = surface_point(body, tuple(c + d * 1.4), tuple(c))[0]
            r.append((hit - c).length if hit is not None else 0.25)
        mid = sorted(r)[len(r) // 2]
        rad.append([min(q, mid * 1.16) for q in r])   # (over the ears' roots, not up them)
    for _ in range(12):
        rad = [[0.4 * rad[j][i] + 0.2 * (rad[j][i - 1] + rad[j][(i + 1) % nu]) + 0.1 * (rad[max(0, j - 1)][i] + rad[min(len(rad) - 1, j + 1)][i]) for i in range(nu)] for j in range(len(rad))]
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    points, half = 10, 0.05
    grid = []
    for j, (t, off, rib) in enumerate(prof):
        rise = up * smoothstep(0.30 if up > 0.1 else 0.45, 1.0, t)        # it stands up a little at the top
        row = []
        for i in range(nu):
            d = dirs[j][i]
            v = bm.verts.new(c + d * (rad[j][i] + off) + axis * rise)
            zig = abs(((i / nu * points) % 1.0) * 2 - 1) - 0.5
            trim = 1.0 if rib else max(0.0, min(1.0, 0.5 + 14.0 * (half - abs(t - 0.50 - zig * 0.13))))
            v[col] = (trim, 1.0 if i % K["line"] == 0 and t < 0.93 else 0.0, 0.0, 1.0)
            row.append(v)
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for i in range(nu):
            i2 = (i + 1) % nu
            bm.faces.new((a[i], a[i2], b[i2], b[i]))
    top = bm.verts.new(c + axis * (rad[-1][0] + K["thick"] + up + 0.004))
    top[col] = (0.0, 0.0, 0.0, 1.0)
    for i in range(nu):
        bm.faces.new((grid[-1][i], grid[-1][(i + 1) % nu], top))
    # The pompom: one fluffy ball, softly lumpy all over.
    at = top.co + axis * 0.065
    tufts = []
    for i in range(22):
        z = 1 - 2 * (i + 0.5) / 22
        q = math.sqrt(1 - z * z)
        tufts.append(Vector((q * math.cos(i * 2.39996), q * math.sin(i * 2.39996), z)))
    for v in bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)["verts"]:
        d = v.co.normalized()
        near = max(d.dot(q) for q in tufts)
        v.co = at + d * (0.088 + 0.016 * smoothstep(0.86, 1.0, near))
        v[col] = (1.0, 0.0, 0.0, 1.0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mid = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    for v in bm.verts:
        v.co -= mid
    obj = bm_object("Acc_winter_hat", bm, location=mid)
    use_colors(obj)
    material(obj, "Gear")
    bpy.context.view_layer.update()
    return obj


# The snail shell, worn on the back: from the owner's sketchover
# (concepts/swim_dino/6_your_shell.png). Seen from the dino's side it winds up
# over the top and down the front, snug against the neck, its opening down
# against the back. Per species: where its middle is (back, y), how big it is
# (from the middle to the front, m), and how high it rides (× that size above
# the back).
SHELL = {
    "swim_dino": (0.387, 0.54, 0.60),
    "blob": (0.38, 0.47, 0.60),
    "triceratops": (0.41, 0.47, 0.60),
    "run_dino": (0.30, 0.45, 0.62),
    "flyno": (0.34, 0.41, 0.60),
}
SHELL_TURNS, SHELL_GROW = 2.6, 2.0   # how many times it winds; how much bigger each time round
SHELL_BAND = (0.02, 0.60)              # the color band along the coil: from … to (0 the coil's middle, 1 its outside)


def acc_shell(body, species):
    y0, size, ride = SHELL[species]
    top, _n = surface_point(body, (0, y0, 3.0), (0, y0, 0.0))
    mid = Vector((0, y0, top.z + size * ride))

    end = math.radians(252)                     # the opening: low at the front, against the back
    N, M = 220, 30
    out_at = lambda a_back: size * SHELL_GROW ** ((math.degrees(a_back) - 180.0) / 360.0)   # the outside edge, by angle (180: the front)
    bm = bmesh.new()
    tag = bm.verts.layers.float.new("across")   # where round the tube each point is (for the band and the groove)
    rows = []
    for i in range(N + 1):
        f = i / N
        w = SHELL_TURNS * (f - 1.0)             # turns before the opening
        a = end + math.tau * w
        R = out_at(a)
        r = R * (1 - 1 / SHELL_GROW) * 0.5      # each turn just reaches the last one's edge
        rad = Vector((0, math.cos(a), math.sin(a)))
        c = mid + rad * (R - r)
        wide = max(r * 1.25, size * (0.20 + 0.10 * f))   # (the middle bulges out to the sides a little)
        ring = []
        for j in range(M):
            b = math.tau * j / M
            v = bm.verts.new(c + rad * (r * 1.04 * math.cos(b)) + Vector((wide * math.sin(b), 0, 0)))
            v[tag] = math.cos(b)
            ring.append(v)
        rows.append(ring)
    for p, q in zip(rows, rows[1:]):
        for j in range(M):
            bm.faces.new((p[j], p[(j + 1) % M], q[(j + 1) % M], q[j]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    first = out_at(end - math.tau * SHELL_TURNS)   # a round button in the middle, that the coil winds out of
    res = bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=1.0)
    for v in res["verts"]:
        x, y, z = v.co
        v.co = mid + Vector((x * size * 0.215, y * first * 1.12, z * first * 1.12))
        v[tag] = -0.3
    spots = [(v.co.copy(), v[tag]) for v in bm.verts]
    kd = KDTree(len(spots))
    for i, (co, _u) in enumerate(spots):
        kd.insert(co, i)
    kd.balance()
    lo, hi = SHELL_BAND

    def mask(p, n):
        u = spots[kd.find(p)[1]][1]
        band = smoothstep(lo - 0.03, lo + 0.03, u) * (1 - smoothstep(hi - 0.03, hi + 0.03, u))
        groove = smoothstep(0.86, 0.93, -u)     # the spiral line
        return (band * (1 - groove), 0.0, groove, 1.0)
    shell = acc_object("Acc_snail_shell", bm, mask)
    shell["rigid"] = tuple(top)                 # (it rides on the back in one piece)
    return shell


# ---- The rivals' accessories ----
# What Burr, Nettle, Teasel and Sundew wear (tools/make_rivals.py builds
# theirs with the same helpers), for any dino: opened in the shop by their
# rival races (Tune.CUPS.CAST).

def at_skin(face, deg, h, out):
    """A point `out` metres off the skin, deg round the head, h above the eyes."""
    return Vector((0, face.cy, face.z + h)) + face.way(deg) * (max(face.skin_r(deg, h), 0.05) + out)


def smooth_loop(P, times=3):
    for _ in range(times):
        P = [(P[i - 1] + P[i] * 2 + P[(i + 1) % len(P)]) / 4 for i in range(len(P))]
    return P


def skin_loop(face, h_of, out, n=72):
    """Points all round the head, resting on the skin; h_of(degrees): how
    high. (It goes straight across a hollow or a hump at the nape, and in
    under the triceratops's frill.)"""
    degs = [360 * i / n for i in range(n)]
    R = [max(face.skin_r(d, h_of(d)), 0.05) for d in degs]
    if face.fit["strap"] < 180:
        for i, d in enumerate(degs):
            off = abs((d + 180) % 360 - 180)
            R[i] = R[i] + (0.16 - R[i]) * smoothstep(82, 108, off)
    else:
        side = max(R[i] for i, d in enumerate(degs) if 60 <= abs((d + 180) % 360 - 180) <= 100)
        R = [min(r, side * 1.04) if abs((d + 180) % 360 - 180) > 100 else r for r, d in zip(R, degs)]
    return [Vector((0, face.cy, face.z + h_of(d))) + face.way(d) * (r + out) for r, d in zip(R, degs)]


def loop_tube(bm, P, r, sides=6):
    """A round cord along a closed loop of points."""
    mid = sum(P, Vector()) / len(P)
    eyewear_tube(bm, P, [(p - mid).normalized() for p in P], r, r, sides)


def head_band(bm, face, h_of, half, thick, tag, rows=7, n=60):
    """A cloth band round the head; tag(vertex, -1 … 1 across it) for its colors."""
    grid = []
    for j in range(rows):
        q = 2 * j / (rows - 1) - 1
        P = smooth_loop(skin_loop(face, lambda d: h_of(d) + q * half, 0.012 + thick * (1 - q ** 4), n), 4)
        row = [bm.verts.new(p) for p in P]
        for v in row:
            tag(v, q)
        grid.append(row)
    ends = []
    for row in (grid[0], grid[-1]):   # turned in to the skin
        inner = [bm.verts.new(v.co + (Vector((0, face.cy, v.co.z)) - v.co).normalized() * 0.03) for v in row]
        for v in inner:
            tag(v, 1.0)
        ends.append(inner)
    for a, b in list(zip(grid, grid[1:])) + [(ends[0], grid[0]), (grid[-1], ends[1])]:
        for i in range(n):
            k = (i + 1) % n
            bm.faces.new((a[i], a[k], b[k], b[i]))


def round_sheet(bm, make, n, rows, thick, tag):
    """A round, two-sided sheet: make(angle, 0 inner … 1 outer) -> a point."""
    layers = []
    for off in (thick / 2, -thick / 2):
        grid = []
        for j in range(rows + 1):
            t = j / rows
            ring = []
            for i in range(n):
                a = math.tau * i / n
                p = Vector(make(a, t))
                nn = (Vector(make(a + 0.01, t)) - p).cross(Vector(make(a, t + 0.01)) - p).normalized()
                v = bm.verts.new(p + nn * off)
                tag(v, a, t)
                ring.append(v)
            grid.append(ring)
        layers.append(grid)
    top, bot = layers
    for j in range(rows):
        for i in range(n):
            k = (i + 1) % n
            bm.faces.new((top[j][i], top[j][k], top[j + 1][k], top[j + 1][i]))
            bm.faces.new((bot[j][i], bot[j + 1][i], bot[j + 1][k], bot[j][k]))
    for j in (0, rows):
        for i in range(n):
            k = (i + 1) % n
            bm.faces.new((top[j][i], top[j][k], bot[j][k], bot[j][i]))


def leaf_petal(bm, root, d, L, W, T, sweep, curl=0.0, rings=7, segs=10):
    """A soft petal or tuft: full near its root, drawn out to a point that
    curls toward `sweep` (its broad side). Returns its points."""
    d = Vector(d).normalized()
    sweep = Vector(sweep)
    sweep = (sweep - d * sweep.dot(d)).normalized()
    thin = d.cross(sweep).normalized()
    loops = []
    for i in range(rings + 1):
        t = 0.5 - 0.5 * math.cos(math.pi * i / rings)
        w = (t / 0.38) ** 0.55 if t < 0.38 else max(0.0, 1 - ((t - 0.38) / 0.62) ** 1.7) ** 0.95
        w = max(0.02, min(1.0, w))
        c = Vector(root) + d * (L * t) + sweep * (curl * L * t ** 2.2)
        loops.append([bm.verts.new(c + sweep * math.cos(math.tau * k / segs) * W * w + thin * math.sin(math.tau * k / segs) * T * w ** 0.8) for k in range(segs)])
    for a, b in zip(loops, loops[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    bm.faces.new(loops[0][::-1])
    bm.faces.new(loops[-1])
    return [v for l in loops for v in l]


def leaning(center, up):
    """Turns a point built round (0, 0, 0) standing up into one round center, leaning."""
    m = Vector((0, 0, 1)).rotation_difference(Vector(up).normalized()).to_matrix()
    c = Vector(center)
    return lambda p: c + m @ Vector(p)


def _tagger(bm):
    tag = bm.verts.layers.float_vector.new("mask")

    def paint_new(before, mask):
        for v in bm.verts:
            if v not in before:
                v[tag] = Vector(mask[:3])
    return tag, paint_new


def _mask4(name, bm, tag):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    spots = [(v.co.copy(), (*v[tag], 1.0)) for v in bm.verts]
    bm.verts.layers.float_vector.remove(tag)
    kd = KDTree(len(spots))
    for i, (co, _c) in enumerate(spots):
        kd.insert(co, i)
    kd.balance()
    return acc_object(name, bm, lambda p, n: spots[kd.find(p)[1]][1], recalc=False)


EYEPATCH = [(22, .055), (41, .105), (62, .070), (58, -.055), (42, -.125), (26, -.060)]   # its outline: degrees round the face, height


def acc_eyepatch(body, species, side=1):
    """Nettle's eyepatch: a soft dark plate over one eye, on a cord that goes up over the other."""
    face = FaceCurve(body, species)
    bm = bmesh.new()
    tag, paint_new = _tagger(bm)
    half = [(side * d, h) for d, h in EYEPATCH]
    loop = face.outline(half if side > 0 else half[::-1], 0.012, 3)
    was = set(bm.verts)
    eyewear_plate(bm, face, loop, 0.012, -0.012)
    paint_new(was, MAIN)
    was = set(bm.verts)
    eyewear_tube(bm, [face.at(d, h, 0.004) for d, h in loop], [face.way(d) for d, h in loop], 0.011, 0.013, 8)
    loop_tube(bm, smooth_loop(skin_loop(face, lambda d: (0.095 - side * 0.085 * math.sin(math.radians(d))) * face.k, 0.007), 3), 0.011)
    paint_new(was, TRIM)
    return _mask4("Acc_eyepatch", bm, tag)


SWEATBAND = {"blob": 0.150, "triceratops": 0.135, "flyno": 0.145, "run_dino": 0.135, "swim_dino": 0.115}   # how far above the eyes it sits (m)


def acc_sweatband(body, species):
    """Teasel's sweatband: a soft band round the forehead with a stripe along its middle."""
    face = FaceCurve(body, species)
    bm = bmesh.new()
    tag, _p = _tagger(bm)

    def color(v, q):
        v[tag] = Vector((1, 0, 0)) if abs(q) < 0.34 else Vector((0, 0, 0))
    base = SWEATBAND[species]
    head_band(bm, face, lambda d: base + 0.045 * math.cos(math.radians(d)), 0.038, 0.018, color, rows=9)
    return _mask4("Acc_sweatband", bm, tag)


# Where the lily pad sits: how far along the head (y), how far it leans back, its radius.
LILY = {"blob": (-0.44, 0.10, 0.31), "triceratops": (-0.46, -0.05, 0.27), "flyno": (-0.41, 0.0, 0.29), "run_dino": (-0.62, -0.22, 0.27), "swim_dino": (-0.40, 0.0, 0.33)}


def acc_lily_pad(body, species):
    """Sundew's hat: a lily pad with a notch in it, and a lotus."""
    y, lean, R = LILY[species]
    top, _n = surface_point(body, (0, y, 3.0), (0, y + 0.001, 0.5))
    up = Vector((-0.10, lean, 1)).normalized()
    T = leaning(top + up * 0.006, up)
    bm = bmesh.new()
    tag, paint_new = _tagger(bm)
    notch = math.radians(48)

    def make(a, t):
        d = math.atan2(math.sin(a - notch), math.cos(a - notch))
        r = max(0.004, R * t * (1 - 0.62 * math.exp(-(d / 0.15) ** 2)) * (1 + 0.02 * math.sin(5 * a)))
        return T((math.sin(a) * r, -math.cos(a) * r, 0.018 - 0.055 * t * t + 0.17 * max(0.0, t - 0.72)))

    def color(v, a, t):
        v[tag] = Vector((1, 0, 0)) if (abs(math.sin(4.5 * a)) < 0.13 and 0.10 < t < 0.86) or t > 0.93 else Vector((0, 0, 0))
    round_sheet(bm, make, 96, 10, 0.022, color)
    was = set(bm.verts)
    c = Vector(T((R * 0.40, R * 0.10, 0.03)))
    for ring, (n, out, L, W) in enumerate(((8, 0.95, 0.125, 0.034), (6, 0.45, 0.120, 0.031))):
        for i in range(n):
            a = math.tau * (i + 0.5 * ring) / n
            o = Vector((math.cos(a), math.sin(a), 0))
            leaf_petal(bm, c + o * 0.012, up + o * out * 1.4, L, W, 0.014, up.cross(o))
    paint_new(was, PART)
    return _mask4("Acc_lily_pad", bm, tag)


# Where the sprig of holly sits: degrees round the head, how far above the eyes, its size.
SPRIG = {"blob": (52, 0.225, 1.0), "triceratops": None, "flyno": (52, 0.225, 0.95), "run_dino": (52, 0.225, 0.95), "swim_dino": (50, 0.185, 0.85)}


def holly_leaf(bm, root, d, n, L, W, put, thick=0.014):
    """A spiny holly leaf from root along d, its face to n; put(vertex, is it the edge or midrib)."""
    d, n = Vector(d).normalized(), Vector(n)
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)
    nv, us = 21, (-1.0, -0.86, -0.45, 0.0, 0.45, 0.86, 1.0)
    sheet = []
    for off in (thick / 2, -thick / 2):
        rows = []
        for j in range(nv + 1):
            t = j / nv
            w = W * (math.sin(math.pi * min(0.985, 0.03 + t * 0.95) ** 0.85)) ** 0.7
            w *= 0.62 + 0.48 * ((t * 3.5) % 1.0) ** 1.5 if t < 0.97 else 0.6
            row = []
            for u in us:
                v = bm.verts.new(root + d * L * t + s * u * w + n * (abs(u) * w * 0.38 + L * 0.3 * t * (1 - t) - L * 0.125 * t * t + off))
                put(v, abs(u) > 0.9 or u == 0.0)
                row.append(v)
            rows.append(row)
        sheet.append(rows)
    m = len(us) - 1
    for rows in sheet:
        for a, b in zip(rows, rows[1:]):
            for i in range(m):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    edge = [(0, i) for i in range(m + 1)] + [(j, m) for j in range(1, nv + 1)] + [(nv, i) for i in range(m - 1, -1, -1)] + [(j, 0) for j in range(nv - 1, 0, -1)]
    for (j, i), (k, l) in zip(edge, edge[1:] + edge[:1]):
        bm.faces.new((sheet[0][j][i], sheet[0][k][l], sheet[1][k][l], sheet[1][j][i]))


def acc_holly_sprig(body, species):
    """Holly's sprig: three spiny leaves and three berries, tucked by the ear (on the triceratops, on its frill), on the side you see when a dino faces right."""
    if SPRIG[species] is None:
        q = math.radians(41)
        x, z, size = -0.385 * math.cos(q), 1.02 + 0.385 * math.sin(q), 1.0
        p, n = surface_point(body, (x, -2.0, z), (x, 0.4, z))
        n = (n + Vector((0, -0.8, 0.1))).normalized()
    else:
        deg, h, size = SPRIG[species]
        face = FaceCurve(body, species)
        c = Vector((0, face.cy, face.z + h))
        p, n = surface_point(body, c + face.way(-deg) * 1.2, c)
    up = (Vector((0, 0, 1)) - n * n.z).normalized()
    side = up.cross(n)
    lean = side if side.x < 0 else -side
    bm = bmesh.new()
    tag, paint_new = _tagger(bm)

    def put(v, line):
        v[tag] = Vector((TRIM if line else PART)[:3])
    for a in (-1.15, 0.0, 1.15):
        d = (up * math.cos(a + 0.75) + lean * math.sin(a + 0.75))
        holly_leaf(bm, p + d * 0.020 + n * 0.018, d + n * 0.10, n, 0.195 * size, 0.070 * size, put)
    was = set(bm.verts)
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        add_ball(bm, p + n * 0.045 + (up * math.cos(a) + side * math.sin(a)) * 0.032 * size, n, 0.036 * size, 14, 8)
    paint_new(was, MAIN)
    return _mask4("Acc_holly_sprig", bm, tag)


# Edelweiss's flying cap goes on like the winter hat (WINTER_HAT), only thin and
# close, further down at the sides. goggles: how far down the front they sit (0
# the top, 1 the rim), how far apart (degrees round the cap), their size; flaps:
# degrees round the face, from … to (heights), or none.
FLYING_CAP = {
    "blob": {"goggles": (0.66, 33, 0.092), "flaps": (100, 0.150, -0.150)},
    "run_dino": {"goggles": (0.66, 33, 0.088), "flaps": (100, 0.150, -0.130)},
    "swim_dino": {"goggles": (0.66, 34, 0.080), "flaps": (100, 0.110, -0.130)},
    "flyno": {"goggles": (0.66, 33, 0.088), "flaps": (98, 0.130, -0.150)},
    "triceratops": {"goggles": (0.80, 46, 0.074), "flaps": None, "rise": 0.13},   # (a small, taller one behind the horns: its frill is in the way of flaps)
}


def acc_flying_cap(body, species):
    """A leather flying cap with a seam over the top, ear flaps, and goggles pushed up on it."""
    (cx, cy, cz), (ay, az), low, *_up = WINTER_HAT[species]
    G = FLYING_CAP[species]
    c = Vector((cx, cy, cz))
    axis = Vector((0, ay, az)).normalized()
    X = Vector((1, 0, 0))
    e = axis.cross(X).normalized()          # (points back)
    e = e if e.y > 0 else -e
    way = lambda t, a: axis * math.cos(math.radians(low) * (1 - t)) + (X * math.sin(a) - e * math.cos(a)) * math.sin(math.radians(low) * (1 - t))
    nu, m = 72, 22
    ts = [i / m for i in range(m)]
    rad = []
    for t in ts:
        r = []
        for i in range(nu):
            d = way(t, math.tau * i / nu)
            hit = surface_point(body, tuple(c + d * 1.4), tuple(c))[0]
            r.append((hit - c).length if hit is not None else 0.25)
        mid = sorted(r)[nu // 2]
        rad.append([min(q, mid * 1.16) for q in r])
    for _ in range(8):
        rad = [[0.4 * rad[j][i] + 0.2 * (rad[j][i - 1] + rad[j][(i + 1) % nu]) + 0.1 * (rad[max(0, j - 1)][i] + rad[min(m - 1, j + 1)][i]) for i in range(nu)] for j in range(m)]
    # (how far up from the rim, how far off the skin): a rolled edge, then smooth leather
    prof = [(0.0, -0.012), (0.0, 0.030), (0.02, 0.042), (0.10, 0.042), (0.13, 0.030)] + [(t, 0.026) for t in ts if t > 0.15]
    rise = lambda t: axis * G.get("rise", 0.0) * math.sin(math.pi / 2 * min(1.0, t * 1.15))      # (standing up off a flat forehead)

    def radius(t, i):
        j = min(m - 1.001, t * m)
        a, f = int(j), j - int(j)
        return rad[a][i] * (1 - f) + rad[a + 1][i] * f
    bm = bmesh.new()
    tag, _p = _tagger(bm)
    grid = []
    for t, off in prof:
        row = []
        for i in range(nu):
            a = math.tau * i / nu
            d = way(t, a)
            seam = max(0.0, 1 - abs(d.x) * radius(t, i) / 0.026) if t > 0.15 else 0.0
            v = bm.verts.new(c + rise(t) + d * (radius(t, i) + off + 0.008 * min(1.0, seam * 2)))
            v[tag] = Vector(KNIT[:3]) if seam > 0.0 or 0.0 < t < 0.12 else Vector((0, 0, 0))
            row.append(v)
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for i in range(nu):
            bm.faces.new((a[i], a[(i + 1) % nu], b[(i + 1) % nu], b[i]))
    top = bm.verts.new(c + rise(1.0) + axis * (sum(rad[-1]) / nu + 0.030))
    top[tag] = Vector(KNIT[:3])
    for i in range(nu):
        bm.faces.new((grid[-1][i], grid[-1][(i + 1) % nu], top))

    def on_cap(t, a, out):
        i = a / math.tau * nu
        k0 = int(math.floor(i))
        r = radius(t, k0 % nu) * (1 - (i - k0)) + radius(t, (k0 + 1) % nu) * (i - k0)
        return c + rise(t) + way(t, a) * (r + 0.026 + out)
    if G["flaps"]:
        face = FaceCurve(body, species)
        mid, hi, lo = G["flaps"]
        for s in (-1, 1):
            was = set(bm.verts)
            sheet = []
            for off in (0.040, 0.014):
                rows = []
                for j in range(9):
                    q = j / 8
                    row = []
                    for i in range(9):
                        u = i / 8 * 2 - 1
                        d = mid + u * 23 * max(0.0, 1 - 0.85 * q ** 3.0) ** 0.6
                        v = bm.verts.new(at_skin(face, s * d, hi + (lo - hi) * q, off - (0.012 if abs(u) == 1 or j == 8 else 0.0) * (1 if off > 0.02 else 0)))
                        v[tag] = Vector(KNIT[:3]) if abs(u) > 0.7 or q > 0.86 else Vector((0, 0, 0))
                        row.append(v)
                    rows.append(row)
                sheet.append(rows)
            for rows in sheet:
                for r0, r1 in zip(rows, rows[1:]):
                    for i in range(8):
                        bm.faces.new((r0[i], r0[i + 1], r1[i + 1], r1[i]))
            edge = [(0, i) for i in range(9)] + [(j, 8) for j in range(1, 9)] + [(8, i) for i in range(7, -1, -1)] + [(j, 0) for j in range(7, 0, -1)]
            for (j, i), (k, l) in zip(edge, edge[1:] + edge[:1]):
                bm.faces.new((sheet[0][j][i], sheet[0][k][l], sheet[1][k][l], sheet[1][j][i]))
            was = set(bm.verts)
            add_ball(bm, at_skin(face, s * mid, lo + 0.055, 0.044), face.way(s * mid), 0.023, 12, 7, 0.6)
            for v in set(bm.verts) - was:
                v[tag] = Vector(PART[:3])
    t, apart, r = G["goggles"]
    t = 1 - t
    was = set(bm.verts)
    a0 = math.radians(apart)
    for s in (-1, 1):
        n = (way(t, s * a0) * 1.0 + Vector((0, -0.25, 0))).normalized()
        g = on_cap(t, s * a0, 0.012)
        add_lathe(bm, g, n, [(-0.030, r * 0.98), (0.004, r * 1.14), (0.024, r * 1.14), (0.034, r * 1.02), (0.034, r * 0.86), (0.020, r * 0.82), (0.018, r * 0.80)], 28)
    line = [on_cap(t, -a0 * 0.62 + a0 * 1.24 * i / 10, 0.022) for i in range(11)]      # (the bridge)
    eyewear_tube(bm, line, [way(t, 0)] * 11, 0.013, 0.013, 8, closed=False)
    for v in set(bm.verts) - was:
        v[tag] = Vector(PART[:3])
    was = set(bm.verts)
    for s in (-1, 1):
        n = (way(t, s * a0) * 1.0 + Vector((0, -0.25, 0))).normalized()
        g = on_cap(t, s * a0, 0.012)
        add_lathe(bm, g, n, [(0.016, r * 0.84), (0.026, r * 0.66), (0.032, r * 0.34), (0.034, 1e-4)], 26)
    for v in set(bm.verts) - was:
        v[tag] = Vector(TRIM[:3])
    was = set(bm.verts)
    n = 41
    P = [on_cap(t, a0 * 1.15 + (math.tau - a0 * 2.3) * i / (n - 1), 0.006) for i in range(n)]      # (the strap, right round the back)
    eyewear_tube(bm, P, [way(t, a0 * 1.15 + (math.tau - a0 * 2.3) * i / (n - 1)) for i in range(n)], 0.020, 0.009, 8, closed=False)
    for v in set(bm.verts) - was:
        v[tag] = Vector(KNIT[:3])
    return _mask4("Acc_flying_cap", bm, tag)


# Where the bandage goes: how far forward on top of the snout (y), how far round it leans, its size.
BANDAGE = {"blob": (-0.80, 0.35, 1.0), "triceratops": (-0.70, 0.0, 0.85), "flyno": (-0.80, 0.35, 0.9), "run_dino": (-0.86, 0.35, 1.0), "swim_dino": (-0.72, 0.35, 0.95)}


def acc_nose_bandage(body, species):
    """Burr's bandage, stuck across the bridge of the nose."""
    y, lean, k = BANDAGE[species]
    hit, n = surface_point(body, (0, y, 3.0), (0, y + 0.02, HEAD.z - 0.1))
    x = Vector((1, 0, 0))
    u = n.cross(x).normalized()
    a, b = (x * math.cos(lean) + u * math.sin(lean)).normalized(), None
    b = n.cross(a).normalized()
    bm = bmesh.new()
    tag, _p = _tagger(bm)
    for wide, tall, lift, mask in ((0.112, 0.036, 0.013, MAIN), (0.040, 0.029, 0.019, PART)):
        rows = []
        for j in range(9):
            t = j / 8
            row = []
            for i in range(40):
                q = math.tau * i / 40
                c, s = math.cos(q), math.sin(q)
                px, py = math.copysign(abs(c) ** 0.5, c) * wide * k * t, math.copysign(abs(s) ** 0.7, s) * tall * k * t
                w = hit + a * px + b * py
                p, nn = surface_point(body, w + n * 0.3, w - n * 0.3)
                if p is None:
                    p, nn = w, n
                v = bm.verts.new(p + nn * (lift * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.72) / 0.28) ** 2)) - (0.004 if j == 8 else 0.0)))
                v[tag] = Vector(mask[:3])
                row.append(v)
            rows.append(row)
        for r0, r1 in zip(rows[1:], rows[2:]):
            for i in range(40):
                bm.faces.new((r0[i], r0[(i + 1) % 40], r1[(i + 1) % 40], r1[i]))
        for i in range(40):
            bm.faces.new((rows[0][0], rows[1][i], rows[1][(i + 1) % 40]))
        for v in rows[0][1:]:
            bm.verts.remove(v)
    out = _mask4("Acc_nose_bandage", bm, tag)
    mw = out.matrix_world
    if sum((mw.to_3x3() @ f.normal).dot(n) for f in out.data.polygons) < 0:   # (an open patch: its faces outward)
        out.data.flip_normals()
    return out


def build_accessories(body, species, under):   # (under: the body without a frill in the way)
    leans = [(k, k.value) for k in (under.data.shape_keys.key_blocks if under.data.shape_keys else [])]
    for k, _v in leans:   # (the blob's evolution leans are all at full just now: a sweater made round those let its back through)
        k.value = 0.0
    bpy.context.view_layer.update()
    sweater = acc_sweater(under, species)
    for k, v in leans:
        k.value = v
    bpy.context.view_layer.update()
    parts = [acc_bandana(under, species, sweater), acc_scarf(under, species, sweater), acc_party_hat(body, species),
             acc_earmuffs(body, species), acc_eyewear(body, species, "swim_goggles"),
             acc_eyewear(body, species, "pilot_goggles"),
             acc_eyewear(body, species, "sunglasses"), acc_eyewear(body, species, "slick_shades"), sweater,
             acc_eyewear(body, species, "round_glasses"),
             acc_eyewear(body, species, "shutter_shades"), acc_earmuffs(body, species, "headphones"),
             acc_shell(under, species), acc_winter_hat(body, species)]
    keys = [k for k in (body.data.shape_keys.key_blocks if body.data.shape_keys else [])]
    was = [k.value for k in keys]       # (the blob's evolution leans, all at full just now: these go on it at rest)
    for k in keys:
        k.value = 0.0
    bpy.context.view_layer.update()
    parts += [acc_eyepatch(body, species), acc_sweatband(body, species), acc_lily_pad(body, species), acc_nose_bandage(body, species),
              acc_holly_sprig(body, species), acc_flying_cap(body, species)]
    parts += outfits().build(globals(), under, species)
    for k, v in zip(keys, was):
        k.value = v
    bpy.context.view_layer.update()
    return parts


def decor_models():
    """tools/decor_models.py: the Beach's, Frosty Field's and Temple Terrace's props, bridges and shrine."""
    import sys
    here = os.path.dirname(os.path.abspath(__file__))
    if here not in sys.path:
        sys.path.insert(0, here)
    import decor_models
    return decor_models


def evolutions():
    """tools/trike_evolutions.py: what a triceratops leans toward as it trains."""
    import sys
    here = os.path.dirname(os.path.abspath(__file__))
    if here not in sys.path:
        sys.path.insert(0, here)
    import trike_evolutions
    return trike_evolutions


def blob_evolutions():
    """tools/blob_evolutions.py: what a grown blob leans toward as it trains."""
    evolutions()   # (this folder's on the path from then on)
    import blob_evolutions
    return blob_evolutions


def swim_evolutions():
    """tools/swim_evolutions.py: what a swim dino leans toward as it trains."""
    evolutions()
    import swim_evolutions
    return swim_evolutions


def flyno_evolutions():
    """tools/flyno_evolutions.py: what a flyno leans toward as it trains."""
    swim_evolutions()
    import flyno_evolutions
    return flyno_evolutions


def run_evolutions():
    """tools/run_evolutions.py: what a run dino leans toward as it trains."""
    swim_evolutions()
    import run_evolutions
    return run_evolutions


def outfits():
    """tools/outfits.py: overalls, raincoat, cape, tutu and the rest."""
    import sys
    here = os.path.dirname(os.path.abspath(__file__))
    if here not in sys.path:
        sys.path.insert(0, here)
    import outfits
    return outfits


# ---- Garden pieces ----

def vary(rgb, p, amount=0.06, seed=0.0):
    """A soft painted wobble in a color, so big shapes aren't flat."""
    w = (math.sin(p.x * 3.1 + seed) * math.cos(p.y * 2.7 - seed) + math.sin(p.z * 3.7)) * 0.5
    return tuple(max(0.0, min(1.0, c * (1 + amount * w))) for c in rgb)


# The fruit trees and berry bushes: tools/plant_models.py (their shapes and
# colors are its TREES and BUSHES).
def plant_models():
    decor_models()   # (finds the tools folder)
    import plant_models as p
    return p


def build_tree(name, seed):
    clear_scene()
    export(plant_models().tree(globals(), name, seed), name + ".glb")


def build_bush(name, seed):
    clear_scene()
    export(plant_models().bush(globals(), name, seed), name + ".glb")


def build_minigame():
    """The minigames' stars, fish, balloons, cloud and basket: tools/game_models.py."""
    clear_scene()
    decor_models()   # (finds the tools folder)
    import game_models
    root = empty("Minigame", (0, 0, 0))
    for o in game_models.everything(globals()):
        parent_keep(o, root)
    export(root, "minigame.glb")


def build_fruit(name, kind):
    clear_scene()
    root = empty("Fruit", (0, 0, 0))
    m = meta_object("Fruit", resolution=0.012)
    if kind == "apple":
        ellipsoid(m, (0, 0, 0.0), (0.13, 0.13, 0.115))
        color = (0.88, 0.20, 0.20)
    elif kind == "peach":
        ball(m, (0.03, 0, 0.0), 0.11)
        ball(m, (-0.03, 0, 0.0), 0.11)
        color = (1.0, 0.65, 0.45)
    elif kind == "heart":
        # Heart fruit: two round lobes on top, a soft point below.
        for x in (-0.055, 0.055):
            ball(m, (x, 0, 0.03), 0.075)
        ball(m, (0, 0, -0.04), 0.06)
        ball(m, (0, 0, -0.09), 0.03)
        color = (0.96, 0.42, 0.60)
    elif kind == "blueberry":
        for x, z in ((-0.045, 0), (0.045, 0), (0, 0.06)):
            ball(m, (x, 0, z), 0.055)
        color = (0.30, 0.38, 0.78)
    else:  # raspberry: a clump of little drupelets
        for i in range(14):
            a = i * 2.4
            z = -0.06 + 0.012 * i
            r = 0.05 * math.sqrt(max(0.0, 1 - (z / 0.1) ** 2)) + 0.02
            ball(m, (math.cos(a) * r, math.sin(a) * r, z), 0.04)
        color = (0.88, 0.25, 0.40)
    fruit = to_mesh(m)
    paint(fruit, lambda p, n: tuple(min(1.0, c * (1.0 + 0.25 * max(0.0, n.z))) for c in color) + (1.0,))
    material(fruit, "Fruit")
    parent_keep(fruit, root)
    if kind in ("apple", "peach", "heart"):
        stem = cone("Stem", (0, 0, 0.08), (0.02, 0, 0.17), 0.015)
        paint(stem, solid((0.45, 0.30, 0.2)))
        material(stem, "Fruit")
        parent_keep(stem, root)
        lm = meta_object("Leaf", resolution=0.012)
        ellipsoid(lm, (0.06, 0, 0.15), (0.06, 0.012, 0.025))
        leaf = to_mesh(lm)
        paint(leaf, solid((0.30, 0.70, 0.35)))
        material(leaf, "Fruit")
        parent_keep(leaf, root)
    export(root, "fruit_" + name + ".glb")


def build_pond():
    clear_scene()
    root = empty("Pond", (0, 0, 0))
    rnd = random.Random(7)
    rx, ry = 2.6, 1.5
    rim = meta_object("Rim", resolution=0.05)
    n = 26
    for i in range(n):
        a = i / n * math.tau + rnd.uniform(-0.05, 0.05)
        ellipsoid(rim, (math.cos(a) * rx, math.sin(a) * ry, -0.06),   # dipping into the water (foam round them)
                  (rnd.uniform(0.22, 0.32), rnd.uniform(0.2, 0.28), rnd.uniform(0.08, 0.13)))
    rim_obj = to_mesh(rim)
    paint(rim_obj, lambda p, n: vary((0.72, 0.74, 0.76), p, 0.15, 2.0) + (1.0,))
    material(rim_obj, "Scenery")
    parent_keep(rim_obj, root)
    # The water: a flat oval the game gives a water shader.
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=48, radius=1.0)
    for v in bm.verts:
        v.co.x *= rx
        v.co.y *= ry
        v.co.z = LAYOUT["water_y"]   # level with the river, below the grass
    water = bm_object("Water", bm, smooth=False)
    paint(water, solid((0.45, 0.75, 0.95)))
    material(water, "Water")
    parent_keep(water, root)
    export(root, "pond.glb")


def _old_build_fence():   # (the 2 m picket fence before the grid pieces; unused)
    clear_scene()
    root = empty("Fence", (0, 0, 0))
    m = meta_object("Posts", resolution=0.03)
    for x in (-1.0, 0.0, 1.0):
        chain(m, [((x, 0, 0), 0.08), ((x, 0, 0.75), 0.075)])
    for z in (0.32, 0.62):
        ellipsoid(m, (0, 0.02, z), (1.05, 0.035, 0.06))
    posts = to_mesh(m)
    paint(posts, lambda p, n: vary((0.93, 0.85, 0.70), p, 0.08, 3.0) + (1.0,))
    material(posts, "Scenery")
    parent_keep(posts, root)
    export(root, "fence.glb")


def build_hills():
    """Rolling hills for the back of the garden, like the drawing's."""
    clear_scene()
    root = empty("Hills", (0, 0, 0))
    m = meta_object("Hills", resolution=0.4)
    for x, h, w in ((-16, 4.0, 5), (-9, 5.0, 5), (-2, 4.2, 5.5), (5, 7.0, 4.5), (11, 4.5, 5), (17, 5.5, 5)):
        ellipsoid(m, (x, 0, 0), (w, 3.0, h))
    hills = to_mesh(m)
    paint(hills, lambda p, n: vary((0.29, 0.61, 0.42), p, 0.10, 4.0) + (1.0,))
    material(hills, "Scenery")
    parent_keep(hills, root)
    export(root, "hills.glb")


# ---- The garden's land: cliffs, waterfalls, river, island ----
#
# A lawn ringed by tall layered cliffs, open at the
# front. A waterfall pours off the back cliff into a pool that feeds a river;
# the river runs forward and curls right into a cave in the side cliff,
# cutting off a little island (reached by the owner's wooden bridge). A
# second, thinner waterfall feeds the pond through a creek.
#
# Positions here are the game's (x right, z toward the camera, y up); they
# are saved to garden_layout.json so the game knows where the water and the
# lawn are. In Blender, game (x, y, z) is (x, -z, y).

LAYOUT = {
    # The foot of the cliffs, from the front left round the back to the front
    # right and on round the front (lower there; those phase out of the
    # camera's way in the game) back to the start.
    "cliff": [(-16, 14), (-16, -3), (-14.8, -9.5), (-11, -12.8), (-5, -13.6), (1, -13.2),
              (5.5, -13.8), (9, -13.4), (13, -12), (15.6, -8), (16.4, -2), (16.4, 14),
              (15.0, 17.2), (11.2, 19.6), (5, 20.6), (-2, 20.8), (-8.8, 19.8), (-13.6, 17.4), (-16, 14)],
    "cliff_height": 9.5,
    # The whole garden is a round disk floating in space, a diorama on top:
    # center (x, z) and radius; everything is cut to it, and under it hangs
    # an island of soil and rock (build_disk_side).
    "disk": [0.0, 1.0, 22.0],
    # Where dinos may walk (a bit in from the cliffs; water is left out
    # separately), including the strip of lawn in front of the river's bend
    # (a walk there that would cut across the river goes round the bend
    # instead: garden.gd _route_on_side).
    "roam": [(-14.6, 7.5), (-14.6, -3), (-13.6, -8.6), (-10.4, -11.4), (-5, -12.2), (1, -11.9),
             (5.5, -12.4), (12.2, -10.8), (14.4, -7.6), (15.1, -2), (15.1, 9.0), (6.5, 9.0), (6.5, 7.5)],
    "river": [(8.8, -12.6), (8.6, -9.8), (7.8, -6.5), (7.1, -3.0), (7.0, -0.5), (7.6, 2.4),
              (9.4, 4.6), (12.4, 5.7), (18.5, 6.0)],
    "river_half": 1.1,          # half the river's width
    "pool": [8.8, -11.0, 2.0],  # the plunge pool under the big waterfall: x, z, radius
    "creek": [(-5.6, -14.2), (-5.5, -11.4), (-5.4, -9.4)],
    "creek_half": 0.45,
    # The pond (Tune.POND.CENTER), carved into the lawn like the river: its
    # water sits at water_y with a sloping bank inside the rim stones.
    # Big enough for a whole garden of dinos to be in at once.
    "pond": [-5.5, -7.9, 4.2, 2.6],   # x, z, half width, half depth (about: its bank's oval)
    # The pond's outline isn't a plain oval: its radius swells and dips round
    # it by these waves (share of the radius, waves round it, where they
    # start); the game's GardenMap.in_pond uses the same. pond_sx -1: mirrored.
    "pond_wobble": [[0.10, 2, 0.6], [0.07, 3, 2.3], [0.04, 5, 4.0]],
    "pond_sx": 1,
    "falls": [{"x": 8.9, "width": 2.2, "into": [8.9, -11.4]},
              {"x": -5.6, "width": 1.0, "into": [-5.6, -12.6]}],
    "water_y": -0.28,           # the river's surface
    # Bridges: middle (x, z), half its length, how high it arches, which way
    # its deck runs (degrees: 0 along x, 90 along z) and its model.
    "bridges": [{"x": 7.0, "z": -0.5, "half_length": 1.78, "rise": 0.2, "angle": 0, "model": "bridge"}],
    "caves": [[1, 6.0]],        # where the river runs into the cliffs: side (+1 right, -1 left), z
    "island_sign": -1,          # which side of the river is the island (see GardenMap.side)
    "theme": "orchard",
    "blocks": [],               # props dinos walk round: x, z, radius
    "props": [],                # the garden's own fixed props (build_props)
}
ORCHARD = LAYOUT


def mirrored(L):
    """A layout flipped left to right."""
    fx = lambda pts: [(-x, z) for x, z in pts]
    M = dict(L)
    M["cliff"] = fx(L["cliff"])[::-1]   # (reversed, so the cliffs still face inward)
    M["roam"] = fx(L["roam"])[::-1]
    M["river"] = fx(L["river"])
    M["creek"] = fx(L["creek"])
    M["pool"] = [-L["pool"][0], L["pool"][1], L["pool"][2]]
    M["pond"] = [-L["pond"][0], L["pond"][1], L["pond"][2], L["pond"][3]]
    M["pond_sx"] = -L.get("pond_sx", 1)
    M["falls"] = [dict(f, x=-f["x"], into=[-f["into"][0], f["into"][1]]) for f in L["falls"]]
    M["bridges"] = [dict(b, x=-b["x"]) for b in L["bridges"]]
    M["caves"] = [[-s, z] for s, z in L["caves"]]
    M["island_sign"] = -L["island_sign"]
    return M


# Frostlands: the orchard's shape flipped (the river and island on the
# left), under snow: icy cliffs, a cold blue river and pond, snowy pines,
# ice crystals and a snowman.
FROST = mirrored(ORCHARD)
FROST.update({
    "theme": "frost",
    "props": [("snow_pine", 13.5, -8.0, 1.0), ("snow_pine", 11.0, -10.2, 0.8), ("snow_pine", -2.5, -11.6, 0.9),
              ("snow_pine", 14.2, 2.5, 0.75), ("snowman", 9.5, 1.5, 1.0), ("ice", 2.5, -10.8, 1.0),
              ("ice", 12.8, -4.2, 0.7), ("ice", -13.2, 3.8, 0.8)],
})

# The beach: open sand with low rocky dunes only round the back, and the
# sea along the front right: the sand slopes gently down into it, and it
# spills over the edge of the floating disk. Dinos swim in the sea (it's
# the beach's "pond"). Palm trees, a beach umbrella, a sand castle,
# starfish and shells. No river or waterfalls.
SEA = {"n": (0.6, 0.8),      # the sea is where x*n[0] + z*n[1] is more than d…
       "d": 7.5,
       "wet": 0.5,           # …the water starts this far past that line…
       "shore": 2.2,         # …and the sand starts sloping down this far before it
       "deep": -1.0}         # the sea bed out past the shore


def clip_half(poly, n, c):
    """The part of a polygon where p·n <= c (Sutherland–Hodgman)."""
    out = []
    f = lambda q: q[0] * n[0] + q[1] * n[1] - c
    for a, b in zip(poly, poly[1:] + poly[:1]):
        fa, fb = f(a), f(b)
        if fa <= 0:
            out.append(a)
        if (fa <= 0) != (fb <= 0):
            k = fa / (fa - fb)
            out.append((round(a[0] + (b[0] - a[0]) * k, 2), round(a[1] + (b[1] - a[1]) * k, 2)))
    return out


BEACH = dict(ORCHARD)
BEACH.update({
    "theme": "beach",
    "cliff_height": 2.4,
    "open_cliff": True,      # the dunes don't go all the way round: they taper off at both ends
    "cliff": [(-16.6, 9.5), (-16, -3), (-14.8, -9.5), (-11, -12.8), (-5, -13.6), (1, -13.2),
              (5.5, -13.8), (9, -13.4), (13, -12), (15.6, -8), (16.8, -3.2)],
    "sea": SEA,
    # The sand dinos walk on: in from the dunes and the disk's edge, up to the water.
    "roam": clip_half([(-14.8, 9.0), (-14.6, -3), (-13.6, -8.6), (-10.4, -11.4), (-5, -12.2), (1, -11.9),
                       (5.5, -12.4), (12.2, -10.8), (14.4, -7.6), (15.4, -2), (15.6, 6.0), (13.0, 14.0),
                       (6.0, 19.0), (-2.0, 20.3), (-9.0, 18.6), (-14.0, 15.4), (-16.6, 12.0)],
                      SEA["n"], SEA["d"] - 0.1),
    "river": [], "creek": [], "pool": None, "falls": [], "bridges": [], "caves": [],
    "pond": None,
    "props": [("palm", -12.0, -6.5, 1.0), ("palm", -9.6, -9.6, 0.85), ("palm", 12.8, -2.5, 1.05),
              ("palm", -15.2, 12.5, 0.95), ("palm", -12.6, 15.0, 0.8), ("umbrella", -6.0, 2.5, 1.0),
              ("castle", 5.0, 1.5, 1.0), ("starfish", -3.0, 5.5, 1.0), ("starfish", 10.5, -4.0, 0.8),
              ("starfish", 2.0, 9.6, 0.9), ("shell", 0.5, 7.4, 1.0), ("shell", -9.5, 5.0, 0.9),
              ("shell", 4.5, -3.0, 0.8), ("shell", -4.0, 12.5, 0.9)],
})

# The hero garden: a long, wide pond
# right across the garden (water from cave to cave), two stone overpasses
# to a marble terrace at the back with Greek pillars and a bell on a
# pedestal (tap it to ring it), and a round fountain basin at the front
# for paddling. Pale marble cliffs.
HERO = dict(ORCHARD)
HERO.update({
    "theme": "hero",
    "cliff_height": 7.5,
    "roam": [(-14.6, 7.5), (-14.6, -3), (-13.6, -8.6), (-10.4, -11.4), (-5, -12.2), (1, -11.9),
             (5.5, -12.4), (12.2, -10.8), (14.4, -7.6), (15.1, -2), (15.1, 7.5)],
    "river": [(-18.5, -5.0), (-10.0, -5.4), (0.0, -5.6), (10.0, -5.4), (18.5, -5.0)],
    "river_half": 1.9,
    "creek": [], "pool": None, "falls": [],
    "caves": [[1, -5.0], [-1, -5.0]],
    "bridges": [{"x": -5.0, "z": -5.5, "half_length": 2.9, "rise": 0.55, "angle": 90, "model": "stone_bridge"},
                {"x": 5.0, "z": -5.5, "half_length": 2.9, "rise": 0.55, "angle": 90, "model": "stone_bridge"}],
    "island_sign": -1,
    "pond": [-8.2, 3.3, 3.7, 2.5],
    "pond_wobble": [],
    "props": [("bell", 0.0, -10.2, 1.0),
              ("pillar", -12.0, -9.0, 1.0), ("pillar", -8.5, -10.8, 1.0), ("pillar", 8.5, -10.8, 1.0), ("pillar", 12.0, -9.0, 1.0),
              ("pillar", -3.4, -8.2, 0.75), ("pillar", 3.4, -8.2, 0.75),
              ("broken_pillar", 11.5, 4.5, 1.0), ("broken_pillar", -13.0, 0.8, 0.9), ("pillar", 13.6, -2.5, 0.9)],
})
# Neon Night: a dreamy synthwave garden at night (the Orchard's land, with
# lower cliffs so the distant mountains and the big striped sun show over
# them). Neon palms, glowing crystals and mushrooms, a boombox the dinos
# dance to ("music"), a neon sign, star lamps, a portal on the island and
# glowing stepping stones ("steps") lighting up in turn with the beat. The
# game adds the sky, the sun, the mountains and the floating shapes
# ("floaters": x, height, z, shape, color).
NEON = dict(ORCHARD)
NEON.update({
    "theme": "neon",
    "cliff_height": 4.4,
    "music": [-3.0, 1.6],
    "steps": [(-3.0, 0.0), (-2.2, -1.1), (-1.6, -2.4), (-0.6, -3.4), (0.6, -4.2), (1.9, -4.7),
              (4.4, 2.6), (6.0, 3.4), (-6.4, 4.4)],
    # Neon outlines hanging in the air by the cliffs: x, height, z, shape (tri / square / ring), color.
    "floaters": [[-6.6, 3.4, -12.6, "tri", "#62e6ff"], [9.8, 3.6, -11.0, "tri", "#e07bff"],
                 [15.0, 3.0, -4.6, "square", "#ff86d6"], [-15.2, 3.2, -2.0, "tri", "#62e6ff"],
                 [3.0, 4.4, -13.2, "ring", "#ffb38a"]],
    # String lights: wires between two points (x, height, z), bulbs along them.
    "lights": [[-13.2, 3.3, -6.0, -9.4, 3.2, -11.2], [-12.6, 3.0, 4.8, -13.2, 3.3, -6.0],
               [13.4, 3.4, -3.0, 12.2, 2.9, 3.6], [3.8, 3.1, -11.6, -0.6, 2.1, -11.4]],
    "props": [("neon_palm", -13.2, -6.0, 1.0), ("neon_palm", -12.6, 4.8, 0.9), ("neon_palm", 13.4, -3.0, 1.05),
              ("neon_palm", 12.2, 3.6, 0.85), ("neon_palm", -9.4, -11.2, 0.95), ("neon_palm", 3.8, -11.6, 0.9),
              ("crystal", -13.0, -1.2, 1.0), ("crystal", 2.6, -9.4, 0.85), ("crystal", 13.6, -8.2, 1.1),
              ("crystal", -1.8, 6.6, 0.7),
              ("mushroom", -8.6, 0.8, 1.0), ("mushroom", -1.6, -10.6, 0.9), ("mushroom", 5.0, 1.8, 0.8),
              ("mushroom", 11.2, -6.6, 1.0),
              ("boombox", -3.0, 1.6, 1.0), ("neon_sign", -0.6, -11.4, 1.0),
              ("star_lamp", -10.6, 1.2, 1.0), ("star_lamp", 6.4, -6.2, 0.9),
              ("terrarium", -7.0, -4.6, 1.0), ("portal", 12.8, -0.6, 1.0)],
})
LAYOUTS = {"orchard": ORCHARD, "frost": FROST, "beach": BEACH, "hero": HERO, "neon": NEON}

# Each garden's colors.
THEMES = {
    # Deep indigo lawn, violet cliffs with teal tops, lavender stones; the
    # lawn flowers glow in neon colors ("neon").
    # (Refined from the owner's concept: purpler, lusher, vines over the cliffs.)
    "neon": {"grass": (0.31, 0.27, 0.58), "damp": (0.24, 0.21, 0.50), "bed": (0.11, 0.09, 0.30),
             "top": (0.24, 0.22, 0.48), "lip": (0.20, 0.30, 0.46),
             "rock": [(0.40, 0.28, 0.62), (0.34, 0.24, 0.55), (0.46, 0.32, 0.68), (0.30, 0.21, 0.50)],
             "rim": (0.50, 0.40, 0.74), "boulder": (0.42, 0.31, 0.66), "lawn_bits": True, "stones": True,
             "neon": True, "lily": (0.16, 0.40, 0.50), "drape": {"depth": 0.55, "drip": 1.5},
             "lawn_counts": {"flowers": 80, "tufts": 110, "plants": 75, "flat_stones": 0, "rocks": 24}},
    # (Inspired by the owner's painted reference: sunny yellow-green grass,
    # pale cream cliffs with grass hanging over their tops, beige stone
    # edges where the land meets the water, pink flowers in the lawn.)
    "orchard": {"grass": (0.60, 0.86, 0.38), "damp": (0.42, 0.68, 0.34), "bed": (0.36, 0.62, 0.60),
                "top": (0.54, 0.82, 0.34), "lip": (0.54, 0.82, 0.34),
                "rock": [(0.93, 0.85, 0.71), (0.87, 0.78, 0.64), (0.95, 0.88, 0.76), (0.83, 0.74, 0.61)],
                "rim": (0.88, 0.82, 0.68), "shore": (0.86, 0.79, 0.64), "lawn_bits": True, "stones": True,
                "boulder": (0.68, 0.66, 0.63)},
    "frost": {"grass": (0.93, 0.96, 1.0), "damp": (0.80, 0.88, 0.96), "bed": (0.56, 0.66, 0.74),
              "top": (0.95, 0.97, 1.0), "lip": (0.95, 0.97, 1.0),
              "rock": [(0.74, 0.80, 0.90), (0.66, 0.73, 0.85), (0.82, 0.87, 0.95), (0.62, 0.68, 0.80)],
              "rim": (0.80, 0.86, 0.94), "stones": True},
    "beach": {"grass": (0.97, 0.89, 0.67), "damp": (0.88, 0.77, 0.56), "bed": (0.80, 0.86, 0.80),
              "top": (0.74, 0.80, 0.46), "lip": (0.97, 0.89, 0.67),
              "rock": [(0.86, 0.76, 0.60), (0.80, 0.70, 0.56), (0.90, 0.82, 0.66), (0.76, 0.66, 0.54)],
              "rim": (0.84, 0.78, 0.68)},
    "hero": {"grass": (0.56, 0.86, 0.42), "damp": (0.44, 0.70, 0.40), "bed": (0.50, 0.70, 0.72),
             "top": (0.52, 0.82, 0.38), "lip": (0.52, 0.82, 0.38), "shore": (0.92, 0.89, 0.82), "lawn_bits": True,
             "rock": [(0.96, 0.94, 0.89), (0.90, 0.88, 0.84), (0.98, 0.96, 0.92), (0.86, 0.84, 0.80)],
             "rim": (0.97, 0.95, 0.90)},
}
THEME = THEMES["orchard"]
BANK = 0.65      # river bank width
BED = -0.75      # river bed depth


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * t)).length


def path_dist(p, pts):
    return min(seg_dist(p, Vector(a), Vector(b)) for a, b in zip(pts, pts[1:]))


def water_dist(x, z):
    """How far (x, z) is outside the river, pool or creek (negative inside)."""
    p = Vector((x, z))
    L = LAYOUT
    d = 1e9
    if len(L["river"]) > 1:
        d = path_dist(p, L["river"]) - L["river_half"]
    if L["pool"]:
        px, pz, pr = L["pool"]
        d = min(d, (p - Vector((px, pz))).length - pr)
    if len(L["creek"]) > 1:
        d = min(d, path_dist(p, L["creek"]) - L["creek_half"])
    # The pond's bowl (its wobbly outline: pond_shape).
    if L["pond"]:
        d = min(d, (pond_k(x, z) - 1.0) * (L["pond"][3] - BANK))
    if L.get("sea"):
        d = min(d, -sea_s(x, z) + L["sea"]["wet"])
    return d


def sea_s(x, z):
    """How far past the beach's sea line (x, z) is (negative: on the sand)."""
    S = LAYOUT.get("sea")
    if not S:
        return -1e9
    return x * S["n"][0] + z * S["n"][1] - S["d"]


def noise2(x, z, seed=0.0):
    return (math.sin(x * 0.9 + seed) * math.cos(z * 0.7 - seed * 1.3) +
            0.5 * math.sin(x * 2.3 - z * 1.9 + seed * 2.1) +
            0.25 * math.sin(x * 5.1 + z * 4.7 + seed)) / 1.75


def g2b(x, y, z):
    return Vector((x, -z, y))


def in_disk(x, z, margin=0.0):
    cx, cz, R = LAYOUT["disk"]
    return math.hypot(x - cx, z - cz) <= R - margin


def onto_disk(x, z, margin=0.0):
    """(x, z), pulled in to the disk's edge if it's outside."""
    cx, cz, R = LAYOUT["disk"]
    d = math.hypot(x - cx, z - cz)
    if d <= R - margin:
        return x, z
    k = (R - margin) / d
    return cx + (x - cx) * k, cz + (z - cz) * k


def ground_height(x, z):
    if LAYOUT.get("sea"):   # the beach: the sand slopes gently down into the sea
        S = LAYOUT["sea"]
        s = sea_s(x, z)
        if s > -S["shore"]:
            t = max(0.0, min(1.0, (s + S["shore"]) / (S["shore"] + 5.0)))
            return S["deep"] * t * t * (3 - 2 * t) + 0.03 * noise2(x * 2, z * 2) * t
        return 0.0
    d = water_dist(x, z)
    if d >= BANK:
        return 0.0
    if d <= 0:
        return BED + 0.04 * noise2(x * 3, z * 3)
    t = d / BANK
    return BED * (1 - t * t * (3 - 2 * t))


def build_ground():
    bm = bmesh.new()
    cx, cz, R = LAYOUT["disk"]
    step = 0.35
    x0, x1, z0, z1 = cx - R - step, cx + R + step, cz - R - step, cz + R + step
    nx, nz = int((x1 - x0) / step) + 1, int((z1 - z0) / step) + 1
    grid = []
    for j in range(nz):
        row = []
        for i in range(nx):
            x, z = x0 + i * step, z0 + j * step
            # Cut round: points just past the disk's edge are pulled onto it.
            if in_disk(x, z, -step * 1.5):
                x, z = onto_disk(x, z)
                row.append(bm.verts.new(g2b(x, ground_height(x, z), z)))
            else:
                row.append(None)
        grid.append(row)
    for j in range(nz - 1):
        for i in range(nx - 1):
            q = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
            if all(q) and len({v.co.to_tuple(4) for v in q}) == 4:
                bm.faces.new(q)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    for f in bm.faces:   # (all facing up)
        if f.normal.z < 0:
            f.normal_flip()
    ground = bm_object("Ground", bm)
    cliff = [Vector(c) for c in LAYOUT["cliff"]]

    def color(p, n):
        x, z = p.x, -p.y
        d = water_dist(x, z)
        grass = THEME["grass"]
        # Gentle, broad shading only: darker or hard-edged patches read
        # as shadows that came loose from things.
        patch = noise2(x * 0.18, z * 0.18, 3.0)
        c = tuple(g * (1.0 + 0.035 * max(patch, 0.0)) for g in grass)
        # Darker, lusher grass at the foot of the cliffs.
        near = path_dist(Vector((x, z)), cliff)
        if near < 2.5:
            k = 1 - near / 2.5
            c = tuple(a * (1 - (0.12 if THEME is not THEMES["orchard"] else 0.25) * k) for a in c)
        if d < BANK and THEME.get("shore"):
            # A beige stone edge where the land drops into the water (like
            # the rocky rims of the islands in the owner's reference), its
            # top edge wavy.
            top = BANK * (0.9 + 0.25 * noise2(x * 1.3, z * 1.3, 5.0))   # (the waterline is about 0.35 m out)
            k = smoothstep(top, top - 0.1, d)
            stone = vary(THEME["shore"], Vector((x, z, 0.0)), 0.07, 6.0)
            c = tuple(a + (b - a) * k for a, b in zip(c, stone))
        elif d < BANK:
            # The bank: damp, deeper green grass sloping down to a muddy
            # bed (no pale sand: on the coarse ground grid it smeared into a
            # glowing halo round the water).
            damp = THEME["damp"]
            k = min(1.0, (BANK - d) / 0.35)
            c = tuple(a + (b - a) * k for a, b in zip(c, damp))
        if d < BANK:
            if d < 0.05:
                bed = THEME["bed"]   # under the water
                k = min(1.0, (0.2 - d) / 0.3)
                c = tuple(a + (b - a) * k for a, b in zip(c, bed))
        return c + (1.0,)

    paint(ground, color)
    material(ground, "Scenery")
    return ground


def cliff_samples(step=0.35):
    """Points every `step` m along the foot of the cliffs, with inward normals."""
    pts = [Vector(c) for c in LAYOUT["cliff"]]
    # Smooth the corners a little (Chaikin) so the wall curves round.
    for _ in range(3):
        new = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            new += [a.lerp(b, 0.25), a.lerp(b, 0.75)]
        new.append(pts[-1])
        pts = new
    out = []
    s = 0.0
    for a, b in zip(pts, pts[1:]):
        seg = b - a
        n = max(1, int(seg.length / step))
        d = seg.normalized()
        inward = Vector((-d.y, d.x))
        for i in range(n):
            out.append((s + seg.length * i / n, a.lerp(b, i / n), inward))
        s += seg.length
    out.append((s, pts[-1], inward))
    return out


CLIFF_DRAPE = {"depth": 0.38, "drip": 0.55}   # m of grass hanging over the cliffs' top edge, and the longer drips

def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def ribbon(name, centers, half_widths, ys, uv_len=1.0):
    """A strip of water along points (game x, z), with UVs: u along, v across."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rows = []
    dist = [0.0]
    for a, b in zip(centers, centers[1:]):
        dist.append(dist[-1] + (Vector(b) - Vector(a)).length)
    for i, c in enumerate(centers):
        a = Vector(centers[max(0, i - 1)])
        b = Vector(centers[min(len(centers) - 1, i + 1)])
        d = (b - a).normalized()
        side = Vector((-d.y, d.x))
        c = Vector(c)
        edge = [c + side * k * half_widths[i] for k in (-1, 1)]
        rows.append([bm.verts.new(g2b(q.x, ys[i], q.y)) for q in edge])
    for i in range(len(rows) - 1):
        f = bm.faces.new((rows[i][0], rows[i + 1][0], rows[i + 1][1], rows[i][1]))
        for loop, (u, v) in zip(f.loops, ((dist[i], 0), (dist[i + 1], 0), (dist[i + 1], 1), (dist[i], 1))):
            loop[uv].uv = (u / uv_len, v)
    obj = bm_object(name, bm, smooth=False)
    paint(obj, solid((0.45, 0.75, 0.95)))
    material(obj, "Water")
    return obj


def resample(pts, step=0.5):
    pts = [Vector(p) for p in pts]
    out = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        n = max(1, int((b - a).length / step))
        out += [a.lerp(b, (i + 1) / n) for i in range(n)]
    # Soften the bends.
    for _ in range(2):
        out = [out[0]] + [(out[i - 1] + out[i] * 2 + out[i + 1]) / 4 for i in range(1, len(out) - 1)] + [out[-1]]
    return [tuple(p) for p in out]


# ---- The cliffs ----
# Soft rounded layers of rock with grass hanging over the rim in rounded
# tongues, and a bed worn into the top for each stream, which bends over a
# round lip between a few stones (the owner picked these: concepts/cliffs, A).
# The rock's layers: how tall each is (m), how round and far they stick out,
# how much each swells and dips along the wall and how often (m), and how dark
# the lines between them are.
LAYERS = {"band": 1.25, "bulge": 0.30, "lobes": 0.16, "lobe_m": 5.2, "crease": 0.80}
# Rows of points up each layer (more by the lines between them), and how far
# apart they are along the wall: as few as still look smooth (phones).
LAYER_ROWS = (0.0, 0.11, 0.26, 0.48, 0.70, 0.84, 0.93)
WALL_STEP = 0.30
DRAPE_ROWS = 5
CHANNEL = {"deep": 0.95, "bank": 1.25, "water": 0.42, "recess": 1.0}   # m: the bed the stream has worn into the cliff top, its sloping banks, the water in it


def channel(x, z):
    """1 on the bed of a stream on the cliff top (and behind its waterfall), easing up its banks to 0."""
    best = 0.0
    for f in LAYOUT["falls"]:
        if z < f["into"][1] + 1.5:
            half = f["width"] * 0.46
            best = max(best, 1.0 - smoothstep(half, half + CHANNEL["bank"], abs(x - f["x"])))
    return best


def soft_height(s, x, z):
    H0 = LAYOUT["cliff_height"]
    h = H0 + 1.2 * math.sin(s * 0.21) * H0 / 9.5 + 0.6 * math.sin(s * 0.57 + 1.0) * H0 / 9.5
    if z > 12:
        h -= min(4.0 * H0 / 9.5, (z - 12) * 0.8)
    if LAYOUT.get("open_cliff"):
        total = LAYOUT.get("_cliff_len", 1e9)
        h *= smoothstep(0.0, 5.0, s) * smoothstep(0.0, 5.0, total - s)
    return h


def fall_top(f):
    """The rim's height and foot point where a waterfall pours over."""
    s, p, n = min(cliff_samples(), key=lambda q: (q[1] - Vector((f["x"], -14))).length)
    return s, p, n, soft_height(s, p.x, p.y)


def build_cliffs():
    st = LAYERS
    BANDH = st["band"]
    rnd = random.Random(21)
    pushes = [rnd.uniform(0.0, 1.0) for _ in range(21)]
    samples = cliff_samples(WALL_STEP)
    # The rim is level across each waterfall, so its bed is too.
    level = [(f, fall_top(f)[3]) for f in LAYOUT["falls"]]

    def rim(s, x, z):
        h = soft_height(s, x, z)
        for f, hf in level:
            if z < f["into"][1] + 1.5:
                k = 1.0 - smoothstep(f["width"] * 0.6 + 1.0, f["width"] * 0.6 + 4.0, abs(x - f["x"]))
                h += (hf - h) * k
        return h

    def wall(s, p, n, y, k, cave):
        b = int(max(0.0, y) / BANDH)
        f = (max(0.0, y) % BANDH) / BANDH
        here = pushes[b % 21] * st["bulge"] * 0.6
        above = pushes[(b + 1) % 21] * st["bulge"] * 0.6
        push = here + (above - here) * smoothstep(0.7, 1.0, f)
        push += st["bulge"] * (math.sin(math.pi * min(1.0, max(0.0, f))) ** 0.6 - 0.5)     # each layer a soft round roll
        push += st["lobes"] * math.sin(s * math.tau / st["lobe_m"] + b * 2.1 + 0.8 * math.sin(s * 0.31 + b))
        push += 0.25 * noise2(s * 0.18, 0.0, 9.0)
        push = push * (1 - k) - CHANNEL["recess"] * k
        q = p + n * push - n * (1.6 * cave)
        return q

    bm = bmesh.new()
    lay = bm.verts.layers.float.new("cave")
    tint = bm.verts.layers.float_color.new("Col")
    half = LAYOUT["river_half"] + 0.4
    rock = THEME["rock"]
    cols, tops = [], []
    tallest = LAYOUT["cliff_height"] * 1.25 + 1.0
    heights = [-0.6, -0.2] + [(b + f) * BANDH for b in range(int(tallest / BANDH) + 1) for f in LAYER_ROWS]
    for s, p, n in samples:
        k = channel(p.x, p.y)
        H = rim(s, p.x, p.y) - CHANNEL["deep"] * k
        col = []
        for y in heights:
            y = min(H, y)     # (the same heights all along, so the layers' lines stay clean)
            cave = 0.0
            for cs, cz_ in LAYOUT["caves"]:
                if p.x * cs > 15 and abs(p.y - cz_) < half and y < 1.9 * math.sqrt(max(0.0, 1 - ((p.y - cz_) / half) ** 2)):
                    cave = 1.0
            q = wall(s, p, n, y, k, cave)
            # The rim rounds over instead of ending in a sharp corner.
            u = smoothstep(H - 0.45, H, y)
            q = q - n * 0.22 * u * u
            v = bm.verts.new(g2b(q.x, y, q.y))
            v[lay] = cave
            b = int(max(0.0, y) / BANDH)
            f = (max(0.0, y) % BANDH) / BANDH
            a, c2 = rock[b % len(rock)], rock[(b + 1) % len(rock)]
            m = smoothstep(0.82, 1.0, f)
            c = tuple(i + (j - i) * m for i, j in zip(a, c2))
            shade = st["crease"] + (1.0 - st["crease"]) * smoothstep(0.0, 0.30, min(f, (1.0 - f) * 1.6))
            shade *= 1.0 + 0.05 * math.sin(math.pi * f)
            wet = 1.0 - 0.16 * k
            c = tuple(min(1.0, i * shade * wet) for i in vary(c, v.co, 0.04, 1.0))
            v[tint] = ((0.10, 0.12, 0.16) if cave else c) + (1.0,)
            col.append(v)
        cols.append(col)
        tops.append((col[-1].co.copy(), s, p, n, H, k))
    for a, b in zip(cols, cols[1:]):
        for r in range(len(a) - 1):
            bm.faces.new((a[r], b[r], b[r + 1], a[r + 1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    cliffs = bm_object("Cliffs", bm)
    use_colors(cliffs)
    material(cliffs, "Scenery")

    # The grass on top, with the streams' beds worn into it.
    bm = bmesh.new()
    tint = bm.verts.layers.float_color.new("Col")
    rings = []
    for top, s, p, n, H, k in tops:
        edge = Vector((top.x, -top.y))
        ring = []
        for d in (0.0, 0.25, 0.9, 2.6, 6.0, 12.0, 30.0):
            q = edge - n * d
            q = Vector(onto_disk(q.x, q.y))
            went = (q - edge).length   # (some stop at the disk's rim: as high as others that get there)
            lift = 0.24 * (1.0 - math.exp(-went / 0.8)) + 0.03 * went
            kk = channel(q.x, q.y) if q.y < 0 else k
            low = min(1.0, H / (0.5 * LAYOUT["cliff_height"]))
            full = H + CHANNEL["deep"] * k
            y = full - CHANNEL["deep"] * kk + (lift + 0.35 * smoothstep(1.0, 8.0, went) * math.sin(q.x * 0.21 + 1.0) * math.cos(q.y * 0.17)) * (1 - kk) * low
            v = bm.verts.new(g2b(q.x, y, q.y))
            c = vary(THEME["top"], v.co, 0.08, 2.0)
            bed = tuple(i * 0.9 for i in THEME.get("shore", rock[0]))
            m = smoothstep(0.30, 0.62, kk)
            v[tint] = tuple(i + (j - i) * m for i, j in zip(c, bed)) + (1.0,)
            ring.append(v)
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for r in range(len(a) - 1):
            bm.faces.new((a[r], a[r + 1], b[r + 1], b[r]))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    top = bm_object("CliffTop", bm)
    use_colors(top)
    material(top, "Scenery")

    # The grass hanging over the rim: soft rounded tongues with some thickness,
    # each its own length, instead of color painted on the rock.
    bm = bmesh.new()
    tint = bm.verts.layers.float_color.new("Col")
    drape = THEME.get("drape", CLIFF_DRAPE)
    fine = []
    for (t0, s0, p0, n0, H0, k0), (t1, s1, p1, n1, H1, k1) in zip(tops, tops[1:]):
        for i in range(3):   # (rounder than the wall behind it)
            u = i / 3
            fine.append((s0 + (s1 - s0) * u, p0.lerp(p1, u), n0.lerp(n1, u).normalized(), H0 + (H1 - H0) * u, k0 + (k1 - k0) * u))
    # tongues: widths and lengths, one after another
    cuts, at = [], 0.0
    while at < fine[-1][0] + 2:
        w = rnd.uniform(0.45, 0.95)
        cuts.append((at, w, rnd.uniform(0.25, 1.0) + (rnd.uniform(0.5, 1.0) if rnd.random() < 0.16 else 0.0)))
        at += w
    strips, ci = [], 0
    for s, p, n, H, k in fine:
        while ci < len(cuts) - 1 and s >= cuts[ci][0] + cuts[ci][1]:
            ci += 1
        a, w, long = cuts[ci]
        u = min(1.0, max(0.0, (s - a) / w))
        round_ = math.sqrt(max(0.0, 1.0 - (2 * u - 1) ** 2))
        hang = (drape["depth"] * 0.75 + (drape["depth"] * 0.55 + drape["drip"] * 0.25) * long * round_)
        hang *= 1.0 - smoothstep(0.15, 0.75, k)
        strip = []
        for j in range(DRAPE_ROWS + 1):
            v_ = (0.0, 0.25, 0.42, 0.66, 0.88, 1.0)[j]
            if v_ < 0.25:      # from the grass on top to the rim
                m = v_ / 0.25
                q = wall(s, p, n, H, k, 0.0) - n * (0.22 + 0.35 * (1 - m)) + n * 0.10 * m
                y = H - 0.05 + 0.12 * m   # (it comes out from under the grass on top)
            else:              # over it and down, tucked in at the bottom
                m = (v_ - 0.25) / 0.75
                y = H + 0.07 - (hang + 0.07) * m
                fat = 0.13 * math.sqrt(max(0.0, 1.0 - m ** 3)) + 0.015 - 0.05 * (m == 1.0)
                uu = smoothstep(H - 0.45, H, y)
                q = wall(s, p, n, y, k, 0.0) - n * 0.22 * uu * uu + n * fat * (0.65 + 0.35 * round_)
            v = bm.verts.new(g2b(q.x, y, q.y))
            c = vary(THEME["top"], v.co, 0.05, 2.0)
            g = 1.0 - 0.14 * max(0.0, (v_ - 0.4) / 0.6)
            v[tint] = tuple(i * g for i in c) + (1.0,)
            strip.append(v)
        strips.append((strip, hang))
    for (a, ha), (b, hb) in zip(strips, strips[1:]):
        if ha < 0.03 and hb < 0.03:
            continue
        for j in range(DRAPE_ROWS):
            bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    if sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    hangs = bm_object("CliffDrape", bm)
    use_colors(hangs)
    material(hangs, "Scenery")

    # Rounded stones framing each waterfall's mouth.
    bm = bmesh.new()
    tint = bm.verts.layers.float_color.new("Col")
    stone = THEME.get("boulder", rock[0])
    for f, hf in level:
        _s, p, n, _h = fall_top(f)
        for side in (-1, 1):
            for dx, back, dy, r in ((0.10, 0.55, -0.52, 0.46), (0.62, 1.25, -0.22, 0.34), (0.05, 1.75, -0.55, 0.30), (0.45, 0.28, -0.42, 0.26)):
                x = f["x"] + side * (f["width"] * 0.5 + dx + rnd.uniform(-0.05, 0.08))
                q = Vector((x, p.y)) - n * (back + CHANNEL["recess"] * 0.55)
                boulder(bm, tint, g2b(q.x, hf + dy, q.y), r * rnd.uniform(0.9, 1.12), rnd, stone)
    stones = bm_object("CliffStones", bm)
    use_colors(stones)
    material(stones, "Scenery")
    return [cliffs, top, hangs, stones]


def build_waterfall(name, f):
    """The stream fills its bed to the banks, bends over the rim in a smooth
    round lip, and falls."""
    s, p, n, H = fall_top(f)
    x, w = f["x"], f["width"]
    tz = f["into"][1]
    top_y = H - CHANNEL["deep"] + CHANNEL["water"]
    # How wide the water is at that height: where it meets the sloping banks.
    k_at = CHANNEL["water"] / CHANNEL["deep"]
    wide = w * 0.46
    while 1.0 - smoothstep(w * 0.46, w * 0.46 + CHANNEL["bank"], wide) > 1.0 - k_at:
        wide += 0.01
    rim_z = p.y - CHANNEL["recess"]           # the wall's edge behind the fall
    R = 0.55
    path = [(rim_z - 0.9 + 0.225 * i, top_y - 0.004 * i) for i in range(4)]
    for i in range(9):
        a = math.pi / 2 * i / 8
        path.append((rim_z + R * math.sin(a) * 1.15, top_y - 0.015 - R * (1 - math.cos(a))))
    z0, y0 = path[-1]
    end = max(tz, z0 + 0.15)
    for i in range(1, 21):
        t = i / 20
        path.append((z0 + (end - z0) * t ** 1.6, y0 + (LAYOUT["water_y"] - y0) * t))
    length = [0.0]
    for a, b in zip(path, path[1:]):
        length.append(length[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rows = []
    for (z, y), L_ in zip(path, length):
        drop = max(0.0, (top_y - y) / (top_y - LAYOUT["water_y"]))
        lip = smoothstep(0.0, 0.10, drop)
        hw = (wide + 0.03) * (1 - lip) + w * 0.5 * lip          # drawing in as it pours over…
        hw *= 1.0 + 0.24 * smoothstep(0.1, 1.0, drop)           # …and spreading as it falls
        row = []
        for j in range(9):
            u = j / 8 * 2 - 1
            belly = 0.16 * (1 - u * u) * smoothstep(0.02, 0.2, drop)   # (rounded, not a flat sheet)
            row.append(bm.verts.new(g2b(x + u * hw, y, z + belly)))
        rows.append(row)
    for i in range(len(rows) - 1):
        for j in range(8):
            fc = bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
            for loop, (a, b) in zip(fc.loops, ((j / 8, i), ((j + 1) / 8, i), ((j + 1) / 8, i + 1), (j / 8, i + 1))):
                loop[uv].uv = (a, length[b] / length[-1])
    obj = bm_object(name, bm)
    paint(obj, solid((0.8, 0.9, 1.0)))
    material(obj, "Water")
    cx, cz, R_ = LAYOUT["disk"]
    start = max(rim_z - 9, cz - math.sqrt(max(0.0, (R_ - 0.8) ** 2 - (x - cx) ** 2)))
    stream = ribbon(name + "_Stream", [(x, start), (x, rim_z - 0.35)], [wide + 0.05, wide + 0.05], [top_y + 0.01, top_y + 0.01], uv_len=4.0)
    return [obj, stream]


def build_terrain(gid="orchard"):
    """One garden's land (terrain[_<gid>].glb) and its map for the game
    (garden_layout[_<gid>].json)."""
    global LAYOUT, THEME
    LAYOUT = LAYOUTS[gid]
    THEME = THEMES[LAYOUT["theme"]]
    LAYOUT["_cliff_len"] = cliff_samples(0.28)[-1][0]
    clear_scene()
    root = empty("Terrain", (0, 0, 0))
    parts = [build_ground()]
    parts += build_cliffs()
    L = LAYOUT
    sheet = build_water_sheet()
    if sheet:
        parts.append(sheet)
    parts.append(build_disk_side(parts[:3]))
    samples = cliff_samples()
    for i, f in enumerate(L["falls"]):
        parts += build_waterfall("Waterfall_%d" % i, f)
    if L["pond"] and not natural_water():
        parts += garden_pond()
    if natural_water():
        parts.append(build_shore_stones())
        if THEME.get("lawn_bits") and L["pond"]:
            lp = build_lily_pads()
            parts += lp if isinstance(lp, list) else [lp]
    if L.get("sea"):
        parts += build_sea()
    kept = kept_scenery(gid) if "--keep-scenery" in sys.argv else None
    pieces = build_lawn_bits() if THEME.get("lawn_bits") and kept is None else []
    parts += build_steps()
    parts += build_string_lights()
    blocks = []
    for kind, x, z, k in L["props"]:
        if kept is not None and kind not in FIXED_PROPS:
            continue
        objs, r = PROPS[kind](x, z, k)
        if kind in FIXED_PROPS:   # (stays put, part of the land)
            parts += objs
            if r > 0:
                blocks.append([x, z, round(r, 2)])
        else:
            pieces.append((kind, x, z, r if r > 0 else 0.5 * k, objs))
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    suffix = "" if gid == "orchard" else "_" + gid
    export(root, "terrain%s.glb" % suffix)
    # Every prop, flower clump, grass patch, plant and stone as its own
    # piece (an empty at its spot holding its meshes) in scenery_<gid>.glb;
    # the game places them as decorations you can move (Tune.DECOR "scn_…").
    scen = empty("Scenery", (0, 0, 0))
    scenery = kept or []
    for i, (kind, x, z, r, objs) in enumerate(pieces):
        name = "S%d_%s" % (i, kind)
        pe = empty(name, g2b(x, 0, z))
        bpy.context.view_layer.update()   # (so its spot is known before the meshes are tucked under it)
        for o in objs:
            if o.parent is None:
                parent_keep(o, pe)
        parent_keep(pe, scen)
        scenery.append([name, kind, round(x, 2), round(z, 2), round(r, 2)])
    if kept is None:
        export(scen, "scenery_%s.glb" % gid)
    out = {k: v for k, v in LAYOUT.items() if not k.startswith("_")}
    out["blocks"] = blocks
    out["scenery"] = scenery
    out["props"] = [list(p) for p in L["props"] if p[0] in FIXED_PROPS]
    with open(os.path.join(OUT, "garden_layout%s.json" % suffix), "w") as fh:
        json.dump(out, fh, indent=1)


def kept_scenery(gid):
    """--keep-scenery: the garden's own plants and stones stay the ones they
    are. Saves remember the ones you've moved by name, and planting them all
    afresh renames them, so do this whenever only the land or water changes.
    Any that would now be in the water step back onto the bank."""
    with open(os.path.join(OUT, "garden_layout%s.json" % ("" if gid == "orchard" else "_" + gid))) as fh:
        scenery = json.load(fh)["scenery"]
    here = []
    for s in scenery:
        x, z, r = s[2:]
        if in_disk(x, z) and abs(sea_s(x, z)) > 1.0 and water_dist(x, z) < BANK + 0.1:
            spots = [(x + math.cos(a / 24 * math.tau) * d * 0.1, z + math.sin(a / 24 * math.tau) * d * 0.1) for d in range(1, 60) for a in range(24)]
            ok = [q for q in spots if water_dist(*q) > BANK + 0.35 + r * 0.4
                  and path_dist(Vector(q), [Vector(c) for c in LAYOUT["cliff"]]) > 0.6
                  and all(math.hypot(q[0] - o[2], q[1] - o[3]) > (r + o[4]) * 0.8 for o in scenery if o is not s)]
            if ok:
                s[2:4] = [round(c, 2) for c in ok[0]]
                here.append(s[0])
    print("KEPT", len(scenery), "moved", here)
    return scenery


FIXED_PROPS = ("bell",)   # props that stay part of the land (the temple's bell shrine); the rest can be moved
FLOWERS_OPEN = 0.12   # share of flower clumps out on the open lawn (the rest by cliffs and water)
LAWN_BITS = {"flowers": 34, "tufts": 150, "plants": 28, "flat_stones": 10, "rocks": 8}   # flower clumps and grass tufts dotted over the lawn


def lawn_spot_ok(x, z, props):
    if not in_disk(x, z, -1.0) or water_dist(x, z) < BANK + 0.4 or abs(ground_height(x, z)) > 0.02:
        return False
    if path_dist(Vector((x, z)), [Vector(c) for c in LAYOUT["cliff"]]) < 0.6:
        return False
    return all((Vector((x, z)) - Vector((px, pz))).length > 1.6 for _k, px, pz, _s in props)


def use_colors(obj):
    """Makes the mesh's "Col" colors (set while building it) the ones exported."""
    cols = obj.data.color_attributes
    cols.active_color = cols["Col"]
    cols.render_color_index = cols.find("Col")


def build_lawn_bits():
    """Little pink (and a few white) flowers and darker grass tufts dotted
    over the lawn, like the owner's painted reference. Tufts gather near
    the cliffs' feet. Drawn without an ink line (named Plain_…).
    Each clump, patch, plant and stone is its own piece (the game lets you
    move them): returns [(kind, x, z, radius, [objects])]."""
    rnd = random.Random(12)
    props = LAYOUT["props"]
    cx, cz, R = LAYOUT["disk"]
    counts = dict(LAWN_BITS, **THEME.get("lawn_counts", {}))
    neon = THEME.get("neon", False)
    cliff = [Vector(c) for c in LAYOUT["cliff"]]

    def spot(near_cliff=False):
        for _ in range(60):
            a, r = rnd.uniform(0, math.tau), R * math.sqrt(rnd.random())
            x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
            if near_cliff and path_dist(Vector((x, z)), cliff) > 3.0 and rnd.random() < 0.6:
                continue
            if lawn_spot_ok(x, z, props):
                return x, z
        return None

    # Flowers: clumps of 2 to 5 little five-petal flowers lying on the grass,
    # mostly where a gardener would put them: along the cliffs' feet and
    # the water's edge, only now and then out on the open lawn
    # (FLOWERS_OPEN), so the middle stays calm.
    def flower_spot():
        for _ in range(80):
            q = spot()
            if not q:
                return None
            edge = path_dist(Vector(q), cliff) < 2.6 or water_dist(*q) < BANK + 1.8
            if edge or rnd.random() < FLOWERS_OPEN:
                return q
        return None

    pieces = []
    for _ in range(counts["flowers"]):
        s = flower_spot()
        if not s:
            continue
        bm = bmesh.new()
        col = bm.verts.layers.float_color.new("Col")
        petal = rnd.choices([(0.99, 0.98, 0.94), (1.0, 0.88, 0.42), (0.98, 0.66, 0.78), (0.62, 0.72, 0.98)],
                            weights=[45, 30, 15, 10])[0]
        if neon:   # pink, blue, violet, a little peach (and they glow, with white middles)
            petal = rnd.choices([(1.0, 0.42, 0.85), (0.45, 0.78, 1.0), (0.80, 0.52, 1.0), (1.0, 0.72, 0.55)],
                                weights=[40, 30, 22, 8])[0]
        for _k in range(3):   # a little rosette of leaves under the clump
            a = rnd.uniform(0, math.tau)
            lx, lz = s[0] + math.cos(a) * 0.18, s[1] + math.sin(a) * 0.18
            leaf_y = ground_height(lx, lz) + 0.02
            ring = []
            for i in range(10):
                b = i / 10 * math.tau
                u, w = math.cos(b) * 0.2, math.sin(b) * 0.08
                ring.append(bm.verts.new(g2b(lx + u * math.cos(a) - w * math.sin(a), leaf_y, lz + u * math.sin(a) + w * math.cos(a))))
            for v in ring:
                v[col] = (0.12, 0.36, 0.42, 0.0) if THEME.get("neon") else (0.30, 0.58, 0.26, 1.0)   # (neon: alpha 0 = no glow)
            bm.faces.new(ring)
        for _k in range(rnd.randint(2, 5)):
            x, z = s[0] + rnd.uniform(-0.45, 0.45), s[1] + rnd.uniform(-0.45, 0.45)
            if not lawn_spot_ok(x, z, props):
                continue
            y = ground_height(x, z) + 0.06
            r = rnd.uniform(0.12, 0.17) * (1.3 if neon else 1.0)
            turn = rnd.uniform(0, math.tau)
            mid = bm.verts.new(g2b(x, y + 0.005, z))
            mid[col] = (1.0, 0.95, 1.0, 1.0) if neon else (1.0, 0.86, 0.35, 1.0)
            ring = []
            for i in range(15):
                a = turn + i / 15 * math.tau
                rr = r * (0.55 + 0.45 * abs(math.cos(a * 2.5 - turn * 2.5)))   # five round petals
                v = bm.verts.new(g2b(x + math.cos(a) * rr, y, z + math.sin(a) * rr))
                v[col] = petal + (1.0,)
                ring.append(v)
            for i in range(15):
                bm.faces.new((mid, ring[i], ring[(i + 1) % 15]))
            core = [bm.verts.new(g2b(x + math.cos(turn + i / 6 * math.tau) * r * 0.28, y + 0.008,
                                     z + math.sin(turn + i / 6 * math.tau) * r * 0.28)) for i in range(6)]
            for v in core:
                v[col] = (1.0, 0.97, 1.0, 1.0) if neon else (1.0, 0.82, 0.30, 1.0)
            bm.faces.new(core)
        for fc in bm.faces:
            fc.normal_update()
            if fc.normal.z < 0:
                fc.normal_flip()
        flowers = bm_object("NeonPlain_Flowers" if THEME.get("neon") else "Plain_Flowers", bm, smooth=False)
        use_colors(flowers)
        material(flowers, "Scenery")
        pieces.append(("flowers", s[0], s[1], 0.55, [flowers]))

    # Tufts: little bunches of pointed blades, darker at the foot, in
    # patches of a few (each patch one piece).
    g = THEME["grass"]
    foot, tip = tuple(a * 0.62 for a in g), tuple(min(1.0, a * 1.05) for a in g)
    for _p in range(max(1, counts["tufts"] // 4)):
        s = spot(near_cliff=True)
        if not s:
            continue
        bm = bmesh.new()
        col = bm.verts.layers.float_color.new("Col")
        for _t in range(rnd.randint(3, 6)):
            x0, z0 = s[0] + rnd.uniform(-0.4, 0.4), s[1] + rnd.uniform(-0.4, 0.4)
            if _t and not lawn_spot_ok(x0, z0, props):
                continue
            h0 = rnd.uniform(0.16, 0.3)
            for b in range(rnd.randint(4, 7)):
                a = rnd.uniform(0, math.tau)
                x, z = x0 + math.cos(a) * rnd.uniform(0.0, 0.12), z0 + math.sin(a) * rnd.uniform(0.0, 0.12)
                y = ground_height(x, z) - 0.02
                lean = Vector((math.cos(a), math.sin(a))) * rnd.uniform(0.04, 0.12)
                h = h0 * rnd.uniform(0.7, 1.15)
                w = 0.035
                base = [bm.verts.new(g2b(x + math.cos(a + k * math.tau / 3) * w, y, z + math.sin(a + k * math.tau / 3) * w)) for k in range(3)]
                top = bm.verts.new(g2b(x + lean.x, y + h, z + lean.y))
                for v in base:
                    v[col] = foot + (1.0,)
                top[col] = tip + (1.0,)
                for k in range(3):
                    bm.faces.new((base[k], base[(k + 1) % 3], top))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)   # (outward)
        tufts = bm_object("Plain_Tufts", bm, smooth=False)
        use_colors(tufts)
        material(tufts, "Scenery")
        pieces.append(("tufts", s[0], s[1], 0.55, [tufts]))

    # Broad-leaf plants: fans of big pointed leaves, by the cliffs' feet and
    # just back from the water (drawn with an ink line, like the concept's).
    for i in range(counts["plants"]):
        s = None
        for _ in range(80):
            q = spot(near_cliff=True)
            if q and (path_dist(Vector(q), cliff) < 2.2 or water_dist(*q) < BANK + 1.6):
                s = q
                break
        if not s:
            continue
        bm = bmesh.new()
        col = bm.verts.layers.float_color.new("Col")
        x0, z0 = s
        base_leaf = rnd.choice([(0.12, 0.34, 0.46), (0.25, 0.19, 0.48), (0.13, 0.26, 0.50)]) if neon else (0.24, 0.52, 0.26)
        dark = vary(base_leaf, Vector((x0, z0, 0)), 0.08, 4.0)
        light = tuple(min(1.0, c * 1.45) for c in dark)
        n = rnd.randint(4, 6)
        size = rnd.uniform(1.4, 2.0)
        for k in range(n):
            a = k / n * math.tau + rnd.uniform(-0.3, 0.3)
            L = 0.42 * size * rnd.uniform(0.85, 1.1)
            up = rnd.uniform(0.5, 0.9)
            leaf = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
            for v in leaf["verts"]:
                u = (v.co.x + 1) / 2                     # 0 at the foot, 1 at the tip
                w = math.sin(math.pi * u) ** 0.8 * 0.32  # widest in the middle, pointed
                lx, ly, lz = u * L, v.co.y * w * L * 0.5, v.co.z * 0.02 + 0.06 * math.sin(math.pi * u)
                # tilt up, then turn round the plant's middle
                lz += lx * up * (1 - 0.35 * u)
                px, py = lx * math.cos(a) - ly * math.sin(a), lx * math.sin(a) + ly * math.cos(a)
                v.co = Vector(g2b(x0, ground_height(x0, z0), z0)) + Vector((px, py, lz))
                v[col] = tuple(d + (l - d) * u for d, l in zip(dark, light)) + (1.0,)
        plants = bm_object("Plants", bm)
        use_colors(plants)
        material(plants, "Scenery")
        pieces.append(("plant", x0, z0, 0.3 * size, [plants]))

    # Stones on the lawn: flat stepping stones to walk over, and a few
    # boulders by the cliffs' feet.
    grey = THEME.get("boulder", THEME["rim"])

    def stone_piece(kind, q, sink, r):
        bm = bmesh.new()
        col = bm.verts.layers.float_color.new("Col")
        boulder(bm, col, Vector(g2b(q[0], ground_height(*q) - sink, q[1])), r, rnd, grey)
        o = bm_object("LawnStones", bm)
        use_colors(o)
        material(o, "Scenery")
        pieces.append((kind, q[0], q[1], r * 1.2, [o]))
    for i in range(counts["flat_stones"]):
        q = spot()
        if q:
            stone_piece("stone", q, 0.12, rnd.uniform(0.22, 0.32))
    for i in range(counts["rocks"]):
        for _ in range(60):
            q = spot(near_cliff=True)
            if q and path_dist(Vector(q), cliff) < 1.8:
                stone_piece("rock", q, 0.05, rnd.uniform(0.35, 0.55))
                break
    return pieces


SHORE_STONES = {"spacing": 0.7, "skip": 0.15, "size": (0.28, 0.46)}   # m apart, share left out, radius range


LILY_PADS = 8   # on the pond, toward its edges so there's room to swim (Neon Night: 11, most with a glowing lotus)


def build_lily_pads():
    """A few round green lily pads (a notch cut out of each, one with a
    pink flower) floating on the pond."""
    rnd = random.Random(23)
    ox, oz, rx, rz = LAYOUT["pond"]
    wy = LAYOUT["water_y"]
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    done = []
    neon = THEME.get("neon", False)
    lbm = bmesh.new()
    lcol = lbm.verts.layers.float_color.new("Col")
    want = LILY_PADS + 3 if neon else LILY_PADS
    for i in range(want * 20):
        if len(done) >= want:
            break
        x, z = ox + rnd.uniform(-1.0, 1.0) * rx, oz + rnd.uniform(-1.0, 1.0) * rz
        if not 0.72 < pond_k(x, z) < 0.98 or path_dist(Vector((x, z)), [Vector(c) for c in LAYOUT["creek"]]) < 0.9 or any((x - a) ** 2 + (z - b) ** 2 < 0.8 ** 2 for a, b in done):
            continue
        done.append((x, z))
        r = rnd.uniform(0.24, 0.34)
        turn = rnd.uniform(0, math.tau)
        green = vary(THEME.get("lily", (0.36, 0.66, 0.30)), Vector((x, z, 0)), 0.08, 3.0)
        mid_top = bm.verts.new(g2b(x, wy + 0.035, z))
        mid_bot = bm.verts.new(g2b(x, wy + 0.0, z))
        mid_top[col] = green + (1.0,)
        mid_bot[col] = green + (1.0,)
        ring_t, ring_b = [], []
        n = 18
        for k in range(n + 1):
            a = turn + 0.35 + k / n * (math.tau - 0.7)   # (the notch)
            for ring, y in ((ring_t, wy + 0.03), (ring_b, wy)):
                v = bm.verts.new(g2b(x + math.cos(a) * r, y, z + math.sin(a) * r))
                v[col] = tuple(c * 0.9 for c in green) + (1.0,)
                ring.append(v)
        for k in range(n):
            bm.faces.new((mid_top, ring_t[k], ring_t[k + 1]))
            bm.faces.new((mid_bot, ring_b[k + 1], ring_b[k]))
            bm.faces.new((ring_t[k], ring_b[k], ring_b[k + 1], ring_t[k + 1]))
        bm.faces.new((mid_top, ring_t[n], ring_b[n], mid_bot))
        bm.faces.new((mid_top, mid_bot, ring_b[0], ring_t[0]))
        if neon and len(done) % 3 != 0:   # a glowing lotus: two rings of pointed petals
            for ring_i, (cnt, ln, up) in enumerate(((7, 0.17, 0.5), (5, 0.12, 1.0))):
                for k in range(cnt):
                    a = k / cnt * math.tau + ring_i * 0.4
                    d = Vector((math.cos(a), math.sin(a), 0))
                    side = Vector((-d.y, d.x, 0)) * 0.05
                    foot = Vector(g2b(x, wy + 0.05, z))
                    tip = foot + d * ln + Vector((0, 0, ln * up))
                    midp = foot + d * ln * 0.5 + Vector((0, 0, ln * up * 0.4))
                    for flip in (False, True):   # (both sides)
                        vs = [lbm.verts.new(q) for q in (foot, midp + side, tip, midp - side)]
                        for v, c in zip(vs, [(1.0, 0.85, 0.95), (1.0, 0.45, 0.80), (1.0, 0.62, 0.88), (1.0, 0.45, 0.80)]):
                            v[lcol] = c + (1.0,)
                        lbm.faces.new(vs[::-1] if flip else vs)
        elif len(done) == 2 and not neon:   # one little pink water lily
            for k in range(6):
                a = k / 6 * math.tau
                petal = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
                for v in petal["verts"]:
                    q = v.co
                    v.co = Vector(g2b(x + math.cos(a) * 0.07 + q.x * 0.06, wy + 0.08 + q.z * 0.03, z + math.sin(a) * 0.07 + q.y * 0.035))
                    v[col] = (0.98, 0.66, 0.80, 1.0)
    LAYOUT["pads"] = [[round(x, 2), round(z, 2)] for x, z in done]   # (dinos float clear of them)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = bm_object("LilyPads", bm, smooth=False)
    use_colors(obj)
    material(obj, "Scenery")
    if neon:
        lotus = bm_object("NeonPlain_Lotus", lbm, smooth=False)
        use_colors(lotus)
        material(lotus, "Scenery")
        return [obj, lotus]
    return obj


def boulder(bm, col, at, r, rnd, color, tall=False):
    """A chunky rounded stone with a flat-ish top (lighter on top, like the
    concept's grey boulders), added to bm."""
    ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    sx, sy = r * rnd.uniform(1.0, 1.35), r * rnd.uniform(0.8, 1.05)
    sz = r * (rnd.uniform(0.8, 1.05) if tall else rnd.uniform(0.6, 0.85))
    turn = rnd.uniform(0, math.tau)
    flat = rnd.uniform(0.55, 0.75)
    base = vary(color, at, 0.08, 2.0)
    for v in ret["verts"]:
        q = v.co.copy()
        top = q.z > flat
        q.z = min(q.z, flat + (q.z - flat) * 0.25)   # a flattened top
        q = Vector((q.x * sx, q.y * sy, q.z * sz))
        q.x, q.y = q.x * math.cos(turn) - q.y * math.sin(turn), q.x * math.sin(turn) + q.y * math.cos(turn)
        v.co = at + q
        k = 1.12 if top else (0.82 if v.co.z < at.z else 1.0)
        v[col] = tuple(min(1.0, c * k) for c in base) + (1.0,)


def build_shore_stones():
    """Little stones along every shore (the pond, river, pool and creek),
    sitting at the waterline: none where one body of water runs into
    another, under bridges, by the cliffs' feet or past the disk's edge."""
    L = LAYOUT
    rnd = random.Random(17)
    wy = L["water_y"]
    creek = [Vector(c) for c in L["creek"]]
    cliff = [Vector(c) for c in L["cliff"]]

    def surface(x, z):
        if len(creek) > 1 and path_dist(Vector((x, z)), creek) < L["creek_half"] + BANK:
            return min(wy, creek_water_y(x, z)) if (L["pond"] and pond_k(x, z) < 1.4) else creek_water_y(x, z)
        return wy

    def wet(x, z):
        return water_dist(x, z) < BANK and ground_height(x, z) < surface(x, z)

    cx, cz, R = L["disk"]
    step = 0.1
    edge = []
    n = int(2 * R / step)
    for j in range(n):
        for i in range(n):
            x, z = cx - R + i * step, cz - R + j * step
            if water_dist(x, z) > BANK or not in_disk(x, z, 0.8) or not wet(x, z):
                continue
            if all(wet(x + dx, z + dz) for dx, dz in ((step, 0), (-step, 0), (0, step), (0, -step))):
                continue
            edge.append((x, z))
    rnd.shuffle(edge)
    picked = []
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for x, z in edge:
        if any((x - a) ** 2 + (z - b) ** 2 < SHORE_STONES["spacing"] ** 2 for a, b in picked):
            continue
        picked.append((x, z))
        if rnd.random() < SHORE_STONES["skip"]:
            continue
        if path_dist(Vector((x, z)), cliff) < 1.0:
            continue
        if any((Vector((x, z)) - Vector((b["x"], b["z"]))).length < b["half_length"] + 0.5 for b in L["bridges"]):
            continue
        r = rnd.uniform(*SHORE_STONES["size"])
        # Sit it on the bank, just back from the waterline (uphill: away
        # from the water), so it stands up out of the water like the concept's.
        e = 0.05
        gx = water_dist(x + e, z) - water_dist(x - e, z)
        gz = water_dist(x, z + e) - water_dist(x, z - e)
        g = Vector((gx, gz))
        if g.length > 1e-6:
            g.normalize()
            x, z = x + g.x * r * 0.45, z + g.y * r * 0.45
        y = max(surface(x, z) - 0.08, ground_height(x, z) - r * 0.25)
        boulder(bm, col, Vector(g2b(x, y, z)), r, rnd, THEME.get("boulder", THEME["rim"]), tall=True)
    obj = bm_object("Shore_Stones", bm)
    use_colors(obj)
    material(obj, "Scenery")
    return obj


def garden_pond():
    """The garden's pond: rim stones (or marble, or snowy rocks) round a
    flat oval of water the game gives its water shader."""
    rnd = random.Random(7)
    ox, oz, rx, ry = LAYOUT["pond"]
    theme = LAYOUT["theme"]
    rim = meta_object("Rim", location=g2b(ox, 0, oz), resolution=0.05)
    if theme != "hero":
        n = int(26 * (rx + ry) / 4.1)
        for i in range(n):
            if theme == "beach" and rnd.random() < 0.55:
                continue   # a few rocks along the lagoon's sandy shore
            a = i / n * math.tau + rnd.uniform(-0.05, 0.05)
            ellipsoid(rim, (math.cos(a) * rx, math.sin(a) * ry, -0.06),
                      (rnd.uniform(0.22, 0.32), rnd.uniform(0.2, 0.28), rnd.uniform(0.08, 0.13)))
    if theme == "hero":   # a ring of marble blocks
        bpy.data.objects.remove(rim, do_unlink=True)
        rim_obj = decor_models().basin_rim(globals(), rx, ry, g2b(ox, 0, oz))
    else:
        rim_obj = to_mesh(rim)
        paint(rim_obj, lambda p, n: vary(THEME["rim"], p, 0.12, 2.0) + (1.0,))
        material(rim_obj, "Scenery")
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=64, radius=1.0)
    for v in bm.verts:
        v.co.x *= rx
        v.co.y *= ry
        v.co.z = LAYOUT["water_y"]
    water = bm_object("Water", bm, location=g2b(ox, 0, oz), smooth=False)
    paint(water, solid((0.45, 0.75, 0.95)))
    material(water, "Water")
    return [rim_obj, water]


# ---- Garden props (fixed, built into each garden's land) ----
# Each returns (objects, radius dinos keep away from; 0 = walk over).

def prop_object(name, meta_fn, color_fn, x, z, res=0.03):
    m = meta_object(name, location=g2b(x, 0, z), resolution=res)
    meta_fn(m)
    o = to_mesh(m)
    paint(o, color_fn)
    material(o, "Scenery")
    return o


def palm_base(x, z, k):   # (the neon palm's, prop_neon_palm)
    rnd = random.Random(int(x * 10 + z))
    lean = Vector((rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.1), 0))
    H = 4.2 * k
    pts = [Vector((0, 0, 0)) + lean * (H * t * t) + Vector((0, 0, H * t)) for t in (0, 0.25, 0.5, 0.75, 1.0)]

    def trunk(m):
        chain(m, [(tuple(p), (0.24 - 0.08 * i / 4) * k) for i, p in enumerate(pts)])
        for i in range(12):   # rings
            t = (i + 0.5) / 12
            p = Vector((0, 0, 0)) + lean * (H * t * t) + Vector((0, 0, H * t))
            ellipsoid(m, tuple(p), ((0.24 - 0.08 * t) * k * 1.12,) * 2 + (0.06 * k,), stiffness=2.4)
        for a in range(3):   # coconuts
            ang = a * 2.1
            ball(m, tuple(pts[-1] + Vector((math.cos(ang) * 0.2, math.sin(ang) * 0.2, -0.22)) * k), 0.13 * k, stiffness=2.6)
    top = pts[-1]
    o = prop_object("Prop_Palm", trunk, lambda p, n: (vary((0.62, 0.46, 0.30), p, 0.1, 2.0) if p.z - 0 < H - 0.15 * k
                                                     else (0.45, 0.33, 0.20)) + (1.0,), x, z)
    # Fronds: long leaves arching out and drooping.
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    base = Vector(g2b(x, 0, z)) + top
    for i in range(8):
        a = i / 8 * math.tau + rnd.uniform(-0.15, 0.15)
        out = Vector((math.cos(a), math.sin(a), 0))
        before = set(bm.verts)
        feather_bm(bm, base, (out + Vector((0, 0, 0.35))).normalized(), 2.1 * k, 0.34 * k, 0.06 * k, Vector((0, 0, -1)))
        shade = rnd.uniform(0.9, 1.08)
        for v in bm.verts:
            if v not in before:
                # droop: the further out, the lower
                q = v.co - base
                v.co.z -= 0.28 * (q.x * q.x + q.y * q.y) / k
                v[col] = (0.30 * shade, 0.66 * shade, 0.28 * shade, 1.0)
    fr = bm_object("Prop_Fronds", bm)
    fr.data.color_attributes.active_color = fr.data.color_attributes["Col"]
    fr.data.color_attributes.render_color_index = fr.data.color_attributes.find("Col")
    material(fr, "Scenery")
    return [o, fr], 0.55 * k


# The Beach's, Frosty Field's and Temple Terrace's own things are in
# tools/decor_models.py; these put them where the layouts say.

def prop_palm(x, z, k):
    rnd = random.Random(int(x * 10 + z))
    lean = Vector((rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.1), 0))
    return decor_models().palm(globals(), g2b(x, 0, z), k, lean, int(x * 10 + z))


def prop_umbrella(x, z, k):
    return decor_models().umbrella(globals(), g2b(x, 0, z), k)


def prop_castle(x, z, k):
    return decor_models().sandcastle(globals(), g2b(x, 0, z), k)


def prop_starfish(x, z, k):
    return decor_models().starfish(globals(), g2b(x, 0, z), k, x * 7)


def prop_shell(x, z, k):
    return decor_models().shell(globals(), g2b(x, 0, z), k, math.sin(x * 3 + z) * 0.9)


def prop_snow_pine(x, z, k, caps=False):
    # (Only marks the spot: the game draws the owner's own pines there, Tune.DECOR "scn_snow_pine".)
    def build(m):
        chain(m, [((0, 0, 0), 0.16 * k), ((0, 0, 1.0 * k), 0.13 * k)])
    trunk = prop_object("Prop_PineTrunk", build, lambda p, n: (0.45, 0.32, 0.22, 1.0), x, z)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    base = Vector(g2b(x, 0, z))
    for i, (r, h, zz) in enumerate(((1.35, 1.4, 0.7), (1.05, 1.25, 1.55), (0.75, 1.1, 2.35), (0.42, 0.9, 3.05))):
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=r * k, radius2=0.02, depth=h * k)
        for v in res["verts"]:
            v.co = v.co + base + Vector((0, 0, zz * k + h * k / 2))
            up = v.co.z - base.z - zz * k
            snow = up > h * k * 0.55 or (not caps and (v.co - base).xy.length > r * k * 0.95)
            v[col] = (0.95, 0.97, 1.0, 1.0) if snow else (0.22, 0.48, 0.36, 1.0)
    o = bm_object("Prop_SnowPine", bm, smooth=False)
    o.data.color_attributes.active_color = o.data.color_attributes["Col"]
    o.data.color_attributes.render_color_index = o.data.color_attributes.find("Col")
    material(o, "Scenery")
    return [trunk, o], 0.8 * k


def prop_snowman(x, z, k):
    return decor_models().snowman(globals(), g2b(x, 0, z), k)


def prop_ice(x, z, k):
    return decor_models().ice(globals(), g2b(x, 0, z), k, int(x * 13 + z))


def column_bm(bm, col, base, H, r, broken=False):
    """A Greek column: a square base, a fluted shaft, a square capital."""
    marble = (0.97, 0.95, 0.90, 1.0)

    def block(c, sx, sz):
        res = bmesh.ops.create_cube(bm, size=1.0)
        for v in res["verts"]:
            v.co = Vector((v.co.x * sx, v.co.y * sx, v.co.z * sz)) + c
            v[col] = marble
    block(base + Vector((0, 0, 0.12)), r * 2.6, 0.24)
    shaft_h = H * (0.55 if broken else 1.0)
    segs = 24
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r * 0.9, depth=shaft_h)
    for v in res["verts"]:
        a = math.atan2(v.co.y, v.co.x)
        flute = 1.0 - 0.06 * (0.5 + 0.5 * math.cos(a * 12))   # the grooves
        top = v.co.z > 0
        jag = (0.12 * math.sin(a * 3.0) if (broken and top) else 0.0)
        v.co = Vector((v.co.x * flute, v.co.y * flute, v.co.z + jag)) + base + Vector((0, 0, 0.24 + shaft_h / 2))
        v[col] = marble
    if not broken:
        block(base + Vector((0, 0, 0.24 + shaft_h + 0.1)), r * 2.5, 0.2)


def prop_pillar(x, z, k, broken=False):
    make = decor_models().broken_pillar if broken else decor_models().pillar
    return make(globals(), g2b(x, 0, z), k, int(x * 2 + z))


def prop_bell(x, z, k):
    return decor_models().bell_shrine(globals(), g2b(x, 0, z), k)


def recolor(obj, fn):
    """Repaints an object's "Col" colors: fn(world position, normal)."""
    attr = obj.data.color_attributes["Col"]
    mw = obj.matrix_world
    for v in obj.data.vertices:
        attr.data[v.index].color = fn(mw @ v.co, v.normal)


def bm_mesh(name, bm, smooth=True):
    o = bm_object(name, bm, smooth=smooth)
    use_colors(o)
    material(o, "Scenery")
    return o


def palm_point(x, z, k, t):
    """A point up the trunk of the palm prop_palm makes at (x, z) (t 0 foot, 1 top), in Blender space."""
    rnd = random.Random(int(x * 10 + z))
    lean = Vector((rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.1), 0))
    H = 4.2 * k
    return Vector(g2b(x, 0, z)) + lean * (H * t * t) + Vector((0, 0, H * t))


def _ring_bm(bm, col, center, axis, R, r, color, segs=24, tube=6):
    """A torus (a glowing band) round `axis` at center."""
    axis = axis.normalized()
    side = axis.cross(Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))).normalized()
    up2 = axis.cross(side)
    rows = []
    for i in range(segs):
        a = i / segs * math.tau
        out = side * math.cos(a) + up2 * math.sin(a)
        row = []
        for j in range(tube):
            b = j / tube * math.tau
            v = bm.verts.new(center + out * (R + r * math.cos(b)) + axis * r * math.sin(b))
            v[col] = color + (1.0,)
            row.append(v)
        rows.append(row)
    for i in range(segs):
        for j in range(tube):
            a, b = rows[i], rows[(i + 1) % segs]
            bm.faces.new((a[j], b[j], b[(j + 1) % tube], a[(j + 1) % tube]))


def prop_neon_palm(x, z, k):
    """A palm in silhouette (dark violet trunk, teal fronds) with glowing
    bands of neon round its trunk, pink and cyan (the owner's concept)."""
    objs, r = palm_base(x, z, k)
    trunk, fronds = objs
    recolor(trunk, lambda p, n: vary((0.24, 0.16, 0.36), p, 0.08, 2.0) + (1.0,))
    recolor(fronds, lambda p, n: vary((0.12, 0.34, 0.44), p, 0.1, 2.0) + (1.0,))
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for t, c in ((0.22, (1.0, 0.42, 0.85)), (0.36, (0.40, 0.92, 1.0)), (0.5, (1.0, 0.42, 0.85))):
        at = palm_point(x, z, k, t)
        axis = palm_point(x, z, k, t + 0.02) - palm_point(x, z, k, t - 0.02)
        _ring_bm(bm, col, at, axis, (0.24 - 0.08 * t) * k * 1.2, 0.075 * k, c)
    bands = bm_mesh("Neon_PalmBands", bm, smooth=True)
    return [trunk, fronds, bands], r


def _shard(bm, col, base, axis, h, r, c_low, c_tip):
    """A six-sided crystal: a prism with a pointed tip, along axis from base."""
    axis = axis.normalized()
    side = axis.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))
    up2 = axis.cross(side)
    low, mid = [], []
    for i in range(6):
        a = i / 6 * math.tau
        d = side * math.cos(a) * r + up2 * math.sin(a) * r
        low.append(bm.verts.new(base + d - axis * 0.15))
        mid.append(bm.verts.new(base + d + axis * h * 0.72))
    tip = bm.verts.new(base + axis * h)
    for v in low:
        v[col] = c_low + (1.0,)
    for v in mid:
        v[col] = tuple(a + (b - a) * 0.6 for a, b in zip(c_low, c_tip)) + (1.0,)
    tip[col] = c_tip + (1.0,)
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((low[i], low[j], mid[j], mid[i]))
        bm.faces.new((mid[i], mid[j], tip))


NEON_COLORS = {"cyan": ((0.25, 0.80, 0.95), (0.85, 1.0, 1.0)), "pink": ((0.95, 0.35, 0.75), (1.0, 0.85, 0.95)),
               "lavender": ((0.60, 0.45, 0.95), (0.92, 0.85, 1.0)), "peach": ((1.0, 0.60, 0.45), (1.0, 0.92, 0.80))}


def prop_crystal(x, z, k):
    """A cluster of glowing crystals, pink and blue together, growing out of
    a purple rock."""
    rnd = random.Random(int(x * 13 + z * 7))
    pair = rnd.choice([("pink", "cyan"), ("lavender", "cyan"), ("pink", "lavender")])
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    boulder(bm, col, Vector(g2b(x, -0.05, z)), 0.5 * k, rnd, THEME.get("boulder", (0.42, 0.31, 0.66)))
    rock = bm_mesh("Prop_CrystalRock", bm)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    center = Vector(g2b(x, 0.22 * k, z))
    for i in range(rnd.randint(5, 7)):
        c_low, c_tip = NEON_COLORS[pair[i % 2]]
        a = rnd.uniform(0, math.tau)
        lean = 0.0 if i == 0 else rnd.uniform(0.25, 0.6)
        axis = Vector((math.cos(a) * lean, math.sin(a) * lean, 1.0))
        h = (1.4 if i == 0 else rnd.uniform(0.6, 1.05)) * k
        r = (0.19 if i == 0 else rnd.uniform(0.09, 0.14)) * k
        off = Vector((math.cos(a), math.sin(a), 0)) * (0 if i == 0 else rnd.uniform(0.1, 0.28)) * k
        _shard(bm, col, center + off, axis, h, r, c_low, c_tip)
    return [rock, bm_mesh("Neon_Crystal", bm, smooth=False)], 0.6 * k


def prop_mushroom(x, z, k):
    """Three or four glowing mushrooms: pale stems, glowing spotted caps."""
    rnd = random.Random(int(x * 11 + z * 3))
    tone = rnd.choice(["cyan", "pink", "lavender"])
    c_cap, c_spot = NEON_COLORS[tone]
    stems = meta_object("Prop_MushStems", location=g2b(x, 0, z), resolution=0.03)
    caps = meta_object("Neon_MushCaps", location=g2b(x, 0, z), resolution=0.03)
    spots = []
    for i in range(rnd.randint(3, 4)):
        a = rnd.uniform(0, math.tau)
        d = 0 if i == 0 else rnd.uniform(0.25, 0.45) * k
        bx, by = math.cos(a) * d, math.sin(a) * d
        h = (0.75 if i == 0 else rnd.uniform(0.35, 0.55)) * k
        cr = (0.38 if i == 0 else rnd.uniform(0.18, 0.26)) * k
        chain(stems, [((bx, by, 0), 0.09 * k * (cr / 0.3)), ((bx * 1.05, by * 1.05, h), 0.07 * k * (cr / 0.3))])
        ellipsoid(caps, (bx * 1.05, by * 1.05, h + cr * 0.15), (cr, cr, cr * 0.55))
        spots.append((Vector(g2b(x, 0, z)) + Vector((bx * 1.05, by * 1.05, h + cr * 0.15)), cr))
    st = to_mesh(stems)
    paint(st, lambda p, n: vary((0.86, 0.82, 0.96), p, 0.05, 2.0) + (1.0,))
    material(st, "Scenery")
    cp = to_mesh(caps)
    paint(cp, lambda p, n: (c_spot if noise2(p.x * 9, p.y * 9 + p.z * 9, 3.0) > 0.35 else c_cap) + (1.0,))
    material(cp, "Scenery")
    return [st, cp], 0.45 * k


def _box(bm, col, center, size, color, bevel=0.0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    for v in vs:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + center
        v[col] = color + (1.0,)
    if bevel > 0:
        edges = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges + vs, offset=bevel, segments=3, affect="EDGES")
        for v in bm.verts:
            if v[col][3] == 0.0:
                v[col] = color + (1.0,)


def _disc(bm, col, center, normal, r, color, segs=24):
    """A flat disc facing `normal` (both sides, a hair apart)."""
    normal = normal.normalized()
    side = normal.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))
    up2 = normal.cross(side)
    for off, flip in ((0.012, False), (-0.012, True)):
        mid = bm.verts.new(center + normal * off)
        mid[col] = color + (1.0,)
        ring = []
        for i in range(segs):
            a = i / segs * math.tau
            v = bm.verts.new(center + normal * off + (side * math.cos(a) + up2 * math.sin(a)) * r)
            v[col] = color + (1.0,)
            ring.append(v)
        for i in range(segs):
            f = (mid, ring[i], ring[(i + 1) % segs])
            bm.faces.new(f[::-1] if flip else f)


def prop_boombox(x, z, k):
    """A big retro boombox (the music the dinos dance to) on a stone slab:
    a lavender case with a handle, two glowing speakers and a little screen
    of equalizer bars, facing the camera."""
    front = Vector(g2b(0, 0, 1)) - Vector(g2b(0, 0, 0))   # toward the camera (+z in the game)
    rnd = random.Random(5)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    _box(bm, col, Vector(g2b(x, 0.12 * k, z)), (1.9 * k, 0.95 * k, 0.32 * k), (0.40, 0.30, 0.62), bevel=0.08 * k)
    slab = bm_mesh("Prop_BoomSlab", bm)
    c = Vector(g2b(x, 0.66 * k, z))
    W, H, D = 1.3 * k, 0.72 * k, 0.42 * k
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    _box(bm, col, c, (W, D, H), (0.62, 0.52, 0.86), bevel=0.06 * k)
    win = c + Vector((0, 0, 0.02 * k)) + front * (D * 0.5 + 0.01)
    _box(bm, col, win, (W * 0.3, 0.02, H * 0.42), (0.14, 0.10, 0.26))
    case = bm_mesh("Prop_Boombox", bm)
    m = meta_object("Prop_BoomHandle", location=(0, 0, 0), resolution=0.025)
    hz = c.z + H * 0.5
    chain(m, [((c.x - W * 0.38, c.y, hz - 0.02), 0.035 * k), ((c.x - W * 0.34, c.y, hz + 0.22 * k), 0.035 * k),
              ((c.x + W * 0.34, c.y, hz + 0.22 * k), 0.035 * k), ((c.x + W * 0.38, c.y, hz - 0.02), 0.035 * k)])
    handle = to_mesh(m)
    paint(handle, lambda p, n: (0.30, 0.24, 0.45, 1.0))
    material(handle, "Scenery")
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for sx in (-1, 1):
        at = c + Vector((sx * W * 0.33, 0, -0.02 * k)) + front * (D * 0.5 + 0.015)
        _ring_bm(bm, col, at, front, 0.2 * k, 0.03 * k, (0.40, 0.92, 1.0))
        _disc(bm, col, at + front * 0.005, front, 0.08 * k, (1.0, 0.45, 0.85))
    # equalizer bars, cyan to pink
    for i in range(7):
        h = rnd.uniform(0.25, 1.0) * H * 0.36
        u = (i - 3) / 3
        cc = tuple(a + (b - a) * (i / 6) for a, b in zip((0.40, 0.92, 1.0), (1.0, 0.45, 0.85)))
        _box(bm, col, win + front * 0.02 + Vector((u * W * 0.12, 0, -H * 0.18 + h / 2)), (W * 0.025, 0.02, h), cc)
    glow = bm_mesh("Neon_BoomFront", bm, smooth=False)
    return [slab, case, handle, glow], 1.0 * k


def _tube(m, pts, r):
    chain(m, [(tuple(q), r) for q in pts] + [(tuple(pts[0]), r)])


def prop_neon_sign(x, z, k):
    """A dark sign board on two posts with a glowing pink heart and a cyan
    frame of neon tube, facing the camera."""
    c = Vector(g2b(x, 1.55 * k, z))
    front = Vector(g2b(0, 0, 1)) - Vector(g2b(0, 0, 0))
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    _box(bm, col, c, (1.7 * k, 0.12 * k, 1.1 * k), (0.16, 0.12, 0.30), bevel=0.04 * k)
    for sx in (-1, 1):
        _box(bm, col, Vector(g2b(x + sx * 0.6 * k, 0.5 * k, z)) - front * 0.05, (0.1 * k, 0.1 * k, 1.0 * k), (0.22, 0.18, 0.36))
    board = bm_mesh("Prop_SignBoard", bm)
    f = c + front * 0.09 * k
    heart = meta_object("Neon_SignHeart", resolution=0.02)
    pts = []
    for i in range(48):
        t = i / 48 * math.tau
        hx = 16 * math.sin(t) ** 3
        hy = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append(f + Vector((hx * 0.021 * k, 0, hy * 0.021 * k + 0.02 * k)))
    _tube(heart, pts, 0.03 * k)
    h = to_mesh(heart)
    paint(h, lambda p, n: (1.0, 0.42, 0.82, 1.0))
    material(h, "Scenery")
    frame = meta_object("Neon_SignFrame", resolution=0.02)
    hw, hh = 0.74 * k, 0.46 * k
    corners = [f + Vector((-hw, 0, -hh)), f + Vector((hw, 0, -hh)), f + Vector((hw, 0, hh)), f + Vector((-hw, 0, hh))]
    _tube(frame, corners, 0.025 * k)
    fr = to_mesh(frame)
    paint(fr, lambda p, n: (0.45, 0.95, 1.0, 1.0))
    material(fr, "Scenery")
    return [board, h, fr], 0.7 * k


def _star_bm(bm, col, c, front, R, depth, color_mid, color_tip):
    """A chunky five-pointed star facing `front` (front and back faces and sides)."""
    side = front.cross(Vector((0, 0, 1))).normalized()
    up = Vector((0, 0, 1))
    faces = []
    for off in (depth, -depth):
        mid = bm.verts.new(c + front * off * 1.5)
        mid[col] = color_mid + (1.0,)
        ring = []
        for i in range(10):
            a = math.pi / 2 + i / 10 * math.tau
            r = R if i % 2 == 0 else R * 0.45
            v = bm.verts.new(c + front * off + side * math.cos(a) * r + up * math.sin(a) * r)
            v[col] = color_tip + (1.0,)
            ring.append(v)
        faces.append((mid, ring))
    (m1, r1), (m2, r2) = faces
    for i in range(10):
        j = (i + 1) % 10
        bm.faces.new((m1, r1[i], r1[j]))
        bm.faces.new((m2, r2[j], r2[i]))
        bm.faces.new((r1[i], r2[i], r2[j], r1[j]))


def prop_star_lamp(x, z, k):
    """A glowing star on a round stone pedestal ringed with neon."""
    front = Vector(g2b(0, 0, 1)) - Vector(g2b(0, 0, 0))
    m = meta_object("Prop_StarPedestal", location=g2b(x, 0, z), resolution=0.03)
    for i in range(7):
        t = i / 6
        ellipsoid(m, (0, 0, 0.06 * k + t * 0.42 * k), (0.55 * k * (1 - 0.15 * t),) * 2 + (0.1 * k,), stiffness=2.6)
    ped = to_mesh(m)
    paint(ped, lambda p, n: vary((0.42, 0.33, 0.66), p, 0.06, 2.0) + (1.0,))
    material(ped, "Scenery")
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    _ring_bm(bm, col, Vector(g2b(x, 0.5 * k, z)), Vector((0, 0, 1)), 0.48 * k, 0.035 * k, (0.80, 0.55, 1.0))
    _star_bm(bm, col, Vector(g2b(x, 1.05 * k, z)), front, 0.42 * k, 0.07 * k, (1.0, 0.96, 1.0), (0.90, 0.62, 1.0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    star = bm_mesh("Neon_Star", bm, smooth=False)
    return [ped, star], 0.6 * k


def prop_portal(x, z, k):
    """A decorative portal: an upright ring glowing pink to cyan round its
    edge, on a dark stone base, with a swirling disc inside (the game's
    portal shader)."""
    R = 1.15 * k
    c = Vector(g2b(x, R + 0.35 * k, z))
    front = Vector(g2b(0, 0, 1)) - Vector(g2b(0, 0, 0))
    m = meta_object("Neon_Portal", resolution=0.03)
    for i in range(64):
        a = i / 64 * math.tau
        ball(m, tuple(c + Vector((math.cos(a) * R, 0, math.sin(a) * R))), 0.13 * k)
    ring = to_mesh(m)
    paint(ring, lambda p, n: tuple(a + (b - a) * (0.5 + 0.5 * (p.z - c.z) / R)
                                   for a, b in zip((0.45, 0.95, 1.0), (1.0, 0.42, 0.85))) + (1.0,))
    material(ring, "Scenery")
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    _box(bm, col, Vector(g2b(x, 0.18 * k, z)), (1.4 * k, 0.6 * k, 0.36 * k), (0.26, 0.21, 0.42), bevel=0.05 * k)
    base = bm_mesh("Prop_PortalBase", bm)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    mid = bm.verts.new(c)
    rim_v = [bm.verts.new(c + Vector((math.cos(i / 40 * math.tau) * R * 0.95, 0, math.sin(i / 40 * math.tau) * R * 0.95))) for i in range(40)]
    for i in range(40):
        f = bm.faces.new((mid, rim_v[i], rim_v[(i + 1) % 40]))
        for loop in f.loops:
            q = (loop.vert.co - c) / (R * 0.95)
            loop[uv].uv = (0.5 + 0.5 * q.x, 0.5 + 0.5 * q.z)
    disc = bm_object("PortalDisc", bm, smooth=False)
    material(disc, "Scenery")
    bm = bmesh.new()   # a glowing star in the middle (the concept's)
    col = bm.verts.layers.float_color.new("Col")
    _star_bm(bm, col, c + front * 0.05, front, R * 0.45, 0.05 * k, (1.0, 0.92, 1.0), (0.82, 0.55, 1.0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    star = bm_mesh("Neon_PortalStar", bm, smooth=False)
    return [ring, base, disc, star], 0.9 * k


def build_steps():
    """Glowing neon tiles on the lawn along LAYOUT["steps"]: triangle and
    square outlines with a faint glow inside, lying flat (each its own mesh
    so the game can light them up one after another)."""
    out = []
    rnd = random.Random(31)
    for i, (x, z) in enumerate(LAYOUT.get("steps", [])):
        bm = bmesh.new()
        col = bm.verts.layers.float_color.new("Col")
        sides = 3 if i % 3 != 2 else 4
        R = rnd.uniform(0.42, 0.55)
        turn = rnd.uniform(0, math.tau)
        y = ground_height(x, z) + 0.03
        c = (0.45, 0.88, 1.0) if i % 2 == 0 else (0.85, 0.55, 1.0)
        outer, inner = [], []
        for k in range(sides):
            a = turn + k / sides * math.tau
            for ring, rr in ((outer, R), (inner, R * 0.78)):
                v = bm.verts.new(g2b(x + math.cos(a) * rr, y, z + math.sin(a) * rr))
                v[col] = c + (1.0,)
                ring.append(v)
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((outer[k], outer[j], inner[j], inner[k])[::-1])
        fill = [bm.verts.new(v.co - Vector((0, 0, 0.005))) for v in inner]
        for v in fill:
            v[col] = c + (0.22,)   # (a faint glow inside)
        bm.faces.new(fill[::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            if f.normal.z < 0:
                f.normal_flip()
        out.append(bm_mesh("NeonPlain_Step_%d" % i, bm, smooth=False))
    return out


def build_string_lights():
    """Strings of round glowing bulbs (peach, pink, lavender, cyan) hanging
    between palms (LAYOUT["lights"]), on a thin dark wire."""
    if not LAYOUT.get("lights"):
        return []
    wire = meta_object("Plain_Wire", resolution=0.02)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    colors = [(1.0, 0.72, 0.55), (1.0, 0.45, 0.85), (0.80, 0.60, 1.0), (0.45, 0.90, 1.0)]
    n_bulb = 0
    for x1, h1, z1, x2, h2, z2 in LAYOUT["lights"]:
        a, b = Vector(g2b(x1, h1, z1)), Vector(g2b(x2, h2, z2))
        L = (b - a).length
        sag = 0.12 * L
        pts = []
        steps = max(8, int(L / 0.03))
        for i in range(steps + 1):
            t = i / steps
            pts.append(a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))))
        for p0 in pts:
            ball(wire, p0, 0.022)
        for i in range(1, int(L / 0.75)):
            t = i / int(L / 0.75)
            q = a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t) + 0.09))
            ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.12)
            c = colors[n_bulb % 4]
            n_bulb += 1
            for v in ret["verts"]:
                v.co += q
                v[col] = c + (1.0,)
    w = to_mesh(wire)
    paint(w, lambda p, n: (0.12, 0.09, 0.20, 1.0))
    material(w, "Scenery")
    return [w, bm_mesh("NeonPlain_Bulbs", bm)]


def prop_terrarium(x, z, k):
    """A little glass dome over a sprout, on a round pedestal with a glowing
    band (the concept's)."""
    m = meta_object("Prop_TerraPedestal", location=g2b(x, 0, z), resolution=0.03)
    for i in range(6):
        t = i / 5
        ellipsoid(m, (0, 0, 0.06 * k + t * 0.4 * k), (0.6 * k * (1 - 0.1 * t),) * 2 + (0.1 * k,), stiffness=2.6)
    ellipsoid(m, (0, 0, 0.5 * k), (0.45 * k, 0.45 * k, 0.1 * k), stiffness=2.0)
    ped = to_mesh(m)
    paint(ped, lambda p, n: ((0.24, 0.15, 0.22) if p.z > 0.52 * k else vary((0.40, 0.31, 0.64), p, 0.06, 2.0)) + (1.0,))
    material(ped, "Scenery")
    sp = meta_object("Prop_Sprout", location=g2b(x, 0, z), resolution=0.02)
    chain(sp, [((0, 0, 0.5 * k), 0.025 * k), ((0, 0, 0.78 * k), 0.022 * k)])
    for sx in (-1, 1):
        ellipsoid(sp, (sx * 0.1 * k, 0, 0.82 * k), (0.11 * k, 0.05 * k, 0.04 * k))
    sprout = to_mesh(sp)
    paint(sprout, lambda p, n: (0.30, 0.78, 0.55, 1.0))
    material(sprout, "Scenery")
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    _ring_bm(bm, col, Vector(g2b(x, 0.44 * k, z)), Vector((0, 0, 1)), 0.6 * k, 0.035 * k, (1.0, 0.45, 0.85))
    band = bm_mesh("Neon_TerraBand", bm)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=0.42 * k)
    for v in list(bm.verts):
        if v.co.z < -0.01:
            bm.verts.remove(v)
    for v in bm.verts:
        v.co += Vector(g2b(x, 0.56 * k, z))
    dome = bm_object("Glass_Dome", bm)
    material(dome, "Scenery")
    return [ped, sprout, band, dome], 0.65 * k


PROPS = {"terrarium": prop_terrarium, "neon_palm": prop_neon_palm, "crystal": prop_crystal, "mushroom": prop_mushroom, "boombox": prop_boombox,
         "neon_sign": prop_neon_sign, "star_lamp": prop_star_lamp, "portal": prop_portal,
         "palm": prop_palm, "umbrella": prop_umbrella, "castle": prop_castle, "starfish": prop_starfish,
         "shell": prop_shell, "snow_pine": prop_snow_pine, "snowman": prop_snowman, "ice": prop_ice,
         "pillar": prop_pillar, "broken_pillar": lambda x, z, k: prop_pillar(x, z, k, True), "bell": prop_bell}


def build_stone_bridge():
    """The temple's marble bridge (decor_models.py), along its z (the game
    turns it), its deck matching GardenMap.ground_height's arch."""
    clear_scene()
    root = empty("Bridge", (0, 0, 0))
    b = HERO["bridges"][0]
    parent_keep(decor_models().stone_bridge(globals(), b["half_length"], b["rise"]), root)
    export(root, "stone_bridge.glb")


def pond_k(x, z):
    """< 1 inside the pond's bowl (its oval, shrunk to leave a gentle bank,
    swelling and dipping by pond_wobble round it)."""
    ox, oz, rx, rz = LAYOUT["pond"]
    rx, rz = rx - BANK * 1.3, rz - BANK * 1.0
    u, v = (x - ox) / rx, (z - oz) / rz
    a = math.atan2(v, u * LAYOUT.get("pond_sx", 1))
    f = 1.0 + sum(amp * math.sin(n * a + ph) for amp, n, ph in LAYOUT.get("pond_wobble", []))
    return math.sqrt(u * u + v * v) / f


def natural_water():
    """Gardens whose pond is part of the one water sheet, edged with little
    stones along every shore (not the temple's marble basin)."""
    return bool(THEME.get("stones"))


def creek_water_y(x, z):
    """The creek's surface: from just under the lawn at the little waterfall
    down to the pond's level where it runs in."""
    creek = [Vector(c) for c in LAYOUT["creek"]]
    total = sum((b - a).length for a, b in zip(creek, creek[1:]))
    s = along(Vector((x, z)), creek)
    wy = LAYOUT["water_y"]
    return -0.06 + (wy + 0.06) * min(1.0, max(0.0, s / total))


def along(p, pts):
    """How far along the path `pts` the point nearest `p` is (metres)."""
    best, best_s, s = 1e9, 0.0, 0.0
    for a, b in zip(pts, pts[1:]):
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
        d = (p - (a + ab * t)).length
        if d < best:
            best, best_s = d, s + ab.length * t
        s += ab.length
    return best_s


def build_water_sheet():
    """The plunge pool, the river and the creek as one sheet of water, so
    the pool runs smoothly into the river. Each point knows:
    UV: how far along the flow it is (metres) and across it, for ripples
    drifting downstream; UV2.x: how near the shore (0 open water, 1 right
    at the waterline, from the real depth of the bed below), for foam."""
    L = LAYOUT
    wy = L["water_y"]
    river = [Vector(c) for c in L["river"]]
    creek = [Vector(c) for c in L["creek"]]
    ox, oz, orx, orz = L["pond"] or (0.0, -999.0, 0.1, 0.1)
    step = 0.2
    pool = L["pool"] or [0.0, 0.0, -99.0]
    pts = river + creek + ([Vector((pool[0], pool[1]))] if L["pool"] else [])
    with_pond = bool(L["pond"]) and natural_water()
    if with_pond:
        pts += [Vector((ox - orx * 1.4, oz - orz * 1.4)), Vector((ox + orx * 1.4, oz + orz * 1.4))]
    if not pts:
        return None
    x0 = min(q.x for q in pts) - 3.0
    x1 = max(q.x for q in pts) + 3.0
    z0 = min(q.y for q in pts) - 3.0
    z1 = max(q.y for q in pts) + 3.0
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    uv2 = bm.loops.layers.uv.new("UV2")
    nx, nz = int((x1 - x0) / step) + 1, int((z1 - z0) / step) + 1
    grid, info = [], {}
    for j in range(nz):
        row = []
        for i in range(nx):
            x, z = x0 + i * step, z0 + j * step
            if water_dist(x, z) > BANK - 0.02 or not in_disk(x, z, 0.5):
                row.append(None)
                continue
            # (A pond with its own water: leave the bit of creek inside it out.)
            if L["pond"] and not with_pond and ((x - ox) / (orx - 0.3)) ** 2 + ((z - oz) / (orz - 0.3)) ** 2 < 1.0:
                row.append(None)
                continue
            p = Vector((x, z))
            pond_d = (pond_k(x, z) - 1.0) * (orz - BANK) if with_pond else 1e9
            in_creek = len(creek) > 1 and path_dist(p, creek) - L["creek_half"] < min(
                path_dist(p, river) - L["river_half"] if len(river) > 1 else 1e9,
                (p - Vector((pool[0], pool[1]))).length - pool[2], pond_d)
            y = creek_water_y(x, z) if in_creek else wy
            depth = y - ground_height(x, z)
            shore = 1.0 - max(0.0, min(1.0, depth / 0.32))
            shore = shore * shore * (3 - 2 * shore)
            in_pond = with_pond and pond_d < (path_dist(p, river) - L["river_half"] if len(river) > 1 else 1e9)
            flow = creek if (in_creek or (in_pond and len(creek) > 1)) else river   # (the pond's ripples drift on from the creek)
            s = along(p, flow) if len(flow) > 1 else 0.0
            across = path_dist(p, flow) if len(flow) > 1 else 0.0
            if in_pond and len(creek) > 1 and not in_creek:
                # In the pond: carry on the creek's flow past its end (along()
                # stops there, which drew long streaks across the pond).
                d = (creek[-1] - creek[-2]).normalized()
                q = p - creek[-1]
                s = sum((b - a).length for a, b in zip(creek, creek[1:])) + q.dot(d)
                across = abs(q.x * d.y - q.y * d.x)
            across = abs(((across + 1.5) % 3.0) - 1.5)   # (kept small, folded back and forth: big UVs came out white in the game)
            v = bm.verts.new(g2b(x, y, z))
            info[v] = ((s, across), (shore, 0.0))
            row.append(v)
        grid.append(row)
    for j in range(nz - 1):
        for i in range(nx - 1):
            q = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
            if all(q):
                f = bm.faces.new(q)
                for loop in f.loops:
                    a, b = info[loop.vert]
                    loop[uv].uv = a
                    loop[uv2].uv = b
    bm.normal_update()
    for f in bm.faces:   # (all facing up)
        if f.normal.z < 0:
            f.normal_flip()
    obj = bm_object("Water_Flow", bm, smooth=False)
    paint(obj, solid((0.45, 0.75, 0.95)))
    material(obj, "Water")
    return obj


def build_sea():
    """The beach's sea: open water from the shore out to the disk's edge
    (foam where it's shallow, ripples rolling in toward the sand), and a
    curtain of water spilling over the edge into space."""
    S = LAYOUT["sea"]
    cx, cz, R = LAYOUT["disk"]
    wy = LAYOUT["water_y"]
    nx_, nz_ = S["n"]
    tx, tz = -nz_, nx_   # along the shore
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    uv2 = bm.loops.layers.uv.new("UV2")
    # The grid runs along the shore (rows parallel to it), so the foam line is smooth.
    step = 0.3
    base_u = cx * tx + cz * tz
    u0, u1 = base_u - R - 1, base_u + R + 1
    v0, v1 = S["d"] + S["wet"] - 0.8, cx * nx_ + cz * nz_ + R + 1
    nu, nv = int((u1 - u0) / step) + 2, int((v1 - v0) / step) + 2
    grid, info = [], {}
    for j in range(nv):
        row = []
        for i in range(nu):
            u, w = u0 + i * step, v0 + j * step
            x, z = tx * u + nx_ * w, tz * u + nz_ * w
            s = sea_s(x, z)
            if not in_disk(x, z, -step * 1.5):
                row.append(None)
                continue
            x, z = onto_disk(x, z, 0.02)
            depth = wy - ground_height(x, z)
            shore = 1.0 - max(0.0, min(1.0, depth / 0.32))
            shore = shore * shore * (3 - 2 * shore)
            v = bm.verts.new(g2b(x, wy, z))
            info[v] = ((-s, x * tx + z * tz), (shore, 0.0))   # (u runs toward the shore: the ripples roll in)
            row.append(v)
        grid.append(row)
    for j in range(nv - 1):
        for i in range(nu - 1):
            q = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
            if all(q) and len({v.co.to_tuple(4) for v in q}) == 4:
                f = bm.faces.new(q)
                for loop in f.loops:
                    a, b = info[loop.vert]
                    loop[uv].uv = a
                    loop[uv2].uv = b
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    sea = bm_object("Water_Flow_Sea", bm, smooth=False)
    paint(sea, solid((0.45, 0.75, 0.95)))
    material(sea, "Water")
    # The spill: where the sea meets the disk's edge it pours over, flaring
    # out a little as it falls.
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = 400
    cols, arc = [], 0.0
    prev = None
    for i in range(n + 1):
        a = math.tau * i / n
        x, z = cx + math.cos(a) * R, cz + math.sin(a) * R
        if sea_s(x, z) < S["wet"] + 0.2:
            if cols and cols[-1]:
                cols.append(None)
            continue
        if prev is not None:
            arc += math.hypot(x - prev[0], z - prev[1])
        prev = (x, z)
        col = []
        for k, (out, y) in enumerate(((0.06, wy), (0.25, wy - 0.25), (0.55, wy - 1.2), (0.9, wy - 2.6), (1.2, wy - 4.2))):
            v = bm.verts.new(g2b(cx + math.cos(a) * (R + out), y, cz + math.sin(a) * (R + out)))
            col.append((v, arc / 2.2, 1.0 - k / 4))
        cols.append(col)
    for a_, b_ in zip(cols, cols[1:]):
        if not a_ or not b_:
            continue
        for k in range(4):
            f = bm.faces.new((a_[k][0], b_[k][0], b_[k + 1][0], a_[k + 1][0]))
            for loop, (c, kk) in zip(f.loops, ((a_, k), (b_, k), (b_, k + 1), (a_, k + 1))):
                loop[uv].uv = (c[kk][1], c[kk][2])
    spill = bm_object("Waterfall_Spill", bm)
    paint(spill, solid((0.8, 0.9, 1.0)))
    material(spill, "Water")
    return [sea, spill]


def build_disk_side(land):
    """Under the garden disk: a grassy lip, a band of soil and then rock
    tapering down to a point, lumpy, like a floating island."""
    cx, cz, R = LAYOUT["disk"]
    dg = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(o, dg) for o in land]
    rnd = random.Random(33)
    n = 160
    # (radius share, depth below the rim) down to the point at the bottom.
    shape = [(1.0, 0.0), (1.0, 0.25), (0.995, 0.9), (0.97, 1.6), (0.92, 2.6), (0.82, 3.8),
             (0.68, 5.0), (0.50, 6.3), (0.32, 7.6), (0.16, 8.8), (0.05, 9.8)]
    bm = bmesh.new()
    rings = []
    for k, (share, down) in enumerate(shape):
        ring = []
        for i in range(n):
            a = math.tau * i / n
            x, z = cx + math.cos(a) * R, cz + math.sin(a) * R
            top = 0.0
            o = g2b(x - math.cos(a) * 0.05, 40.0, z - math.sin(a) * 0.05)
            hits = [tr.ray_cast(o, Vector((0, 0, -1)))[0] for tr in trees]
            hits = [h for h in hits if h is not None]
            if hits:
                top = max(h.z for h in hits)
            lump = 0.0 if k < 2 else 0.35 * noise2(a * 4.0, k * 0.7, 7.0) + rnd.uniform(-0.08, 0.08)
            rr = R * share + lump * (1.0 if k < len(shape) - 1 else 0.2)
            y = (top - down) if k < 2 else min(top, 0.0) - down - 0.25 * noise2(a * 3.0, k, 2.0)
            ring.append(bm.verts.new(g2b(cx + math.cos(a) * rr, y, cz + math.sin(a) * rr)))
        rings.append(ring)
    tip = bm.verts.new(g2b(cx, -11.0, cz))
    for ra, rb in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((ra[j], ra[i], rb[i], rb[j]))
    for i in range(n):
        bm.faces.new((rings[-1][(i + 1) % n], rings[-1][i], tip))
    # Every face points outward, away from the disk's middle line.
    bm.normal_update()
    for f in bm.faces:
        c = f.calc_center_median()
        out = Vector((c.x - cx, c.y + cz, 0.0))
        if out.length < 0.01:
            out = Vector((0, 0, -1))
        if f.normal.dot(out) < 0:
            f.normal_flip()
    side = bm_object("DiskSide", bm)

    def color(p, nn):
        x, z, y = p.x, -p.y, p.z
        ang = math.atan2(z - cz, x - cx)
        rim = max(0.0, 0.0)
        # The rim's own top (grass lip), then soil, then banded rock.
        d = -y
        if y > 0.05:   # the plateau's outer side, above the lawn: rock like the cliffs
            c = THEME["rock"][int(y / LAYERS["band"]) % len(THEME["rock"])]
            return vary(c, p, 0.06, 1.0) + (1.0,)
        if d < 0.3 and nn.z > -0.2:
            return vary(THEME["lip"], p, 0.06, 3.0) + (1.0,)
        if d < 1.4:
            return vary((0.55, 0.38, 0.27), p, 0.08, 4.0) + (1.0,)
        band = int((d - 1.4 + 0.3 * noise2(ang * 5, 0, 1.0)) / 1.1)
        c = ((0.62, 0.52, 0.46), (0.54, 0.45, 0.42), (0.66, 0.56, 0.48), (0.48, 0.41, 0.40))[band % 4]
        return vary(c, p, 0.06, 5.0) + (1.0,)
    paint(side, color)
    material(side, "Scenery")
    return side


# ---- Decor ----

def build_flowers():
    """A little clump of white daisies with yellow middles."""
    clear_scene()
    rnd = random.Random(4)
    root = empty("Decor", (0, 0, 0))
    leaves = meta_object("Leaves", resolution=0.03)
    for i in range(7):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0.05, 0.28)
        ellipsoid(leaves, (math.cos(a) * r, math.sin(a) * r, 0.05), (0.16, 0.07, 0.05))
    lv = to_mesh(leaves)
    paint(lv, lambda p, n: vary((0.36, 0.70, 0.36), p, 0.1) + (1.0,))
    material(lv, "Scenery")
    parent_keep(lv, root)
    for i in range(5):
        a = i / 5 * math.tau + rnd.uniform(-0.3, 0.3)
        r = rnd.uniform(0.08, 0.3)
        base = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        top = base + Vector((rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), rnd.uniform(0.28, 0.45)))
        st = meta_object("Stem%d" % i, resolution=0.015)
        chain(st, [(tuple(base), 0.018), (tuple(top), 0.015)])
        stem = to_mesh(st)
        paint(stem, solid((0.32, 0.62, 0.32)))
        material(stem, "Scenery")
        parent_keep(stem, root)
        fl = meta_object("Flower%d" % i, resolution=0.012)
        for k in range(7):
            b = k / 7 * math.tau
            ellipsoid(fl, tuple(top + Vector((math.cos(b) * 0.06, math.sin(b) * 0.06, 0))), (0.045, 0.045, 0.012))
        ball(fl, tuple(top + Vector((0, 0, 0.012))), 0.03)
        flower = to_mesh(fl)
        paint(flower, lambda p, n, c=top: ((1.0, 0.85, 0.3) if (p - c).length < 0.036 else (0.98, 0.98, 0.95)) + (1.0,))
        material(flower, "Scenery")
        parent_keep(flower, root)
    export(root, "flowers.glb")


def build_rock():
    clear_scene()
    root = empty("Decor", (0, 0, 0))
    m = meta_object("Rock", resolution=0.05)
    ellipsoid(m, (0, 0, 0.3), (0.65, 0.5, 0.42))
    ellipsoid(m, (0.35, 0.1, 0.18), (0.35, 0.35, 0.25))
    ellipsoid(m, (-0.3, -0.15, 0.15), (0.3, 0.3, 0.2))
    rock = to_mesh(m)

    def color(p, n):
        c = vary((0.70, 0.70, 0.72), p, 0.12, 4.0)
        if n.z > 0.55 and p.z > 0.35:   # moss on top
            c = vary((0.42, 0.68, 0.36), p, 0.12, 2.0)
        return c + (1.0,)

    paint(rock, color)
    material(rock, "Scenery")
    parent_keep(rock, root)
    export(root, "rock.glb")


# The cozy nest (the owner's reference picture): a low golden hay bed with
# a jagged straw edge, darker straw strokes, loose straws on top and little
# clover leaves poking out round the rim.
NEST = {
    "size": (0.95, 0.80, 0.28),       # the hay mound's half width, depth and height
    "hay": (0.98, 0.80, 0.33),
    "hay_dark": (0.86, 0.58, 0.16),   # the straw strokes
    "edge_straws": 44,                # poking out round the rim
    "top_straws": 16,                 # lying loose on top
    "leaf": (0.26, 0.58, 0.24),
    "leaf_spots": (0.35, 1.5, 2.6, 3.7, 5.0),   # where round the rim leaves poke out (angles)
}


def build_nest():
    clear_scene()
    root = empty("Decor", (0, 0, 0))
    N = NEST
    sx, sy, sz = N["size"]
    rnd = random.Random(7)
    m = meta_object("Nest", resolution=0.03)
    ellipsoid(m, (0, 0, 0.0), (sx, sy, sz))
    for i in range(12):   # lumpy, not a perfect dome
        a = i / 12 * math.tau + rnd.uniform(-0.2, 0.2)
        ball(m, (math.cos(a) * sx * 0.68, math.sin(a) * sy * 0.68, 0.02), rnd.uniform(0.24, 0.32))
    for i in range(20):   # a soft, uneven skirt of hay round the bottom
        a = i / 20 * math.tau + rnd.uniform(-0.1, 0.1)
        ball(m, (math.cos(a) * sx * 0.92, math.sin(a) * sy * 0.92, 0.0), rnd.uniform(0.13, 0.19), stiffness=1.6)
    hay = to_mesh(m)

    def hay_color(p, n):
        a = math.atan2(p.y, p.x)
        r = math.hypot(p.x / sx, p.y / sy)
        stroke = math.sin(a * 23.0 + r * 9.0 + math.sin(a * 5.0) * 2.0) * math.sin(a * 11.0 - r * 6.0)
        dark = smoothstep(0.55, 0.8, stroke)
        c = [h + (d - h) * dark for h, d in zip(N["hay"], N["hay_dark"])]
        return vary(c, p, 0.08, 3.0) + (1.0,)
    paint(hay, hay_color)
    material(hay, "Scenery")
    parent_keep(hay, root)

    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")

    def colored(fn, rgb):
        before = set(bm.verts)
        f0 = len(bm.faces)
        fn()
        for v in bm.verts:   # (new verts aren't always at the end)
            if v not in before:
                v[col] = tuple(rgb) + (1.0,)
        return f0

    def surface_z(x, y):
        q = 1.0 - (x / sx) ** 2 - (y / sy) ** 2
        return sz * math.sqrt(max(0.0, q)) - 0.01

    spike_faces = []
    gold = lambda: [h + (d - h) * rnd.uniform(0.0, 0.7) for h, d in zip(N["hay"], N["hay_dark"])]
    for i in range(N["edge_straws"]):
        a = i / N["edge_straws"] * math.tau + rnd.uniform(-0.05, 0.05)
        out = Vector((math.cos(a), math.sin(a), 0))
        # Soft rounded tufts drooping out onto the grass (no sharp points).
        k = rnd.uniform(0.86, 0.96)
        base = Vector((math.cos(a) * sx * k, math.sin(a) * sy * k, rnd.uniform(0.06, 0.12)))
        d = (out + Vector((0, 0, 0)) + Vector((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), 0)) * 1.0).normalized()
        d = (d + Vector((0, 0, -0.18))).normalized()
        side = Vector((0, 0, 1)).cross(d)
        colored(lambda: feather_bm(bm, base, d, rnd.uniform(0.20, 0.30), rnd.uniform(0.08, 0.11), 0.03,
                                   Vector((0, 0, 1)) if rnd.random() < 0.5 else side), gold())
    for i in range(N["top_straws"]):
        a, r = rnd.uniform(0, math.tau), math.sqrt(rnd.uniform(0.0, 0.7))
        x, y = math.cos(a) * sx * r, math.sin(a) * sy * r
        d = rnd.uniform(0, math.tau)
        up = Vector((math.cos(d), math.sin(d), 0.12)).normalized()
        base = Vector((x, y, surface_z(x, y) - 0.01))
        f0 = colored(lambda: spike_bm(bm, base, up, Vector((0, 0, 1)), rnd.uniform(0.20, 0.30), 0.06), gold())
        spike_faces.append(f0)
    nf = len(bm.faces)
    bm.faces.ensure_lookup_table()
    if spike_faces:
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces[spike_faces[0]:nf]))
    # Clover leaves poking out from under the rim (built facing out).
    for a in N["leaf_spots"]:
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((0, 0, 1)).cross(out)
        base = Vector((math.cos(a) * sx * 0.95, math.sin(a) * sy * 0.95, 0.10))
        for k, turn in enumerate((-0.6, 0.0, 0.6)):
            d = (out * math.cos(turn) + side * math.sin(turn) + Vector((0, 0, 0.2))).normalized()
            L = 0.28 if k == 1 else 0.23
            shade = 1.0 + rnd.uniform(-0.08, 0.06)
            colored(lambda: feather_bm(bm, base, d, L, 0.16, 0.05, Vector((0, 0, 1)).cross(d)),
                    [c * shade for c in N["leaf"]])
    bits = bm_object("Straw", bm)
    bits.data.color_attributes.active_color = bits.data.color_attributes["Col"]
    bits.data.color_attributes.render_color_index = bits.data.color_attributes.find("Col")
    material(bits, "Scenery")
    parent_keep(bits, root)
    export(root, "nest.glb")


def build_egg():
    """An egg: the egg color with speckles in the tummy color (red mask),
    shaded by the dino shader so it can be two-tone, shiny or jewel."""
    clear_scene()
    root = empty("Egg", (0, 0, 0))
    m = meta_object("Shell", resolution=0.012)
    ellipsoid(m, (0, 0, 0.30), (0.24, 0.24, 0.30))
    ball(m, (0, 0, 0.22), 0.215)
    shell = to_mesh(m)
    rnd = random.Random(7)
    spots = []
    for i in range(16):
        a = rnd.uniform(0, math.tau)
        z = rnd.uniform(0.12, 0.55)
        hit, _ = surface_point(shell, (math.cos(a) * 1.0, math.sin(a) * 1.0, z), (0, 0, z))
        if hit:
            spots.append((hit, rnd.uniform(0.035, 0.06)))
    paint(shell, lambda p, n: (1.0 if any((p - c).length < r for c, r in spots) else 0.0, 0.0, 0.0, 1.0))
    material(shell, "Skin")
    parent_keep(shell, root)
    export(root, "egg.glb")


# ---- Garden-themed decorations for the shop (Tune.DECOR "garden") ----
# Most reuse the gardens' own scenery props (PROPS), built at the middle and
# saved as their own models; the deck chair, sled, igloo, amphora and stone
# bench are in decor_models.py too.

def boxes_object(name, parts):
    """A blocky prop from boxes: [(center, size, color, tilt_x)] in meters."""
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for c, s, rgb, tilt in parts:
        res = bmesh.ops.create_cube(bm, size=1.0)
        rot = Matrix.Rotation(tilt, 3, "X")
        for v in res["verts"]:
            v.co = rot @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
            v[col] = tuple(rgb) + (1.0,)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm, smooth=False)
    o.data.color_attributes.active_color = o.data.color_attributes["Col"]
    o.data.color_attributes.render_color_index = o.data.color_attributes.find("Col")
    material(o, "Scenery")
    return o


def deco_hay_bale():
    def build(m):
        ellipsoid(m, (0, 0, 0.62), (0.95, 0.72, 0.62), stiffness=1.0)
    o = prop_object("Hay", build, lambda p, n: (vary((0.93, 0.80, 0.42), p, 0.14, 6.0) if abs(p.x) % 0.5 > 0.06
                                                  else (0.62, 0.42, 0.22)) + (1.0,), 0, 0, 0.03)
    return [o]


def deco_birdhouse():
    wood, roof, post = (0.86, 0.62, 0.38), (0.80, 0.30, 0.28), (0.55, 0.40, 0.28)
    parts = [((0, 0, 0.8), (0.1, 0.1, 1.6), post, 0.0),
             ((0, 0, 1.78), (0.42, 0.42, 0.44), wood, 0.0),
             ((0, -0.14, 2.06), (0.52, 0.34, 0.05), roof, 0.75),
             ((0, 0.14, 2.06), (0.52, 0.34, 0.05), roof, -0.75)]
    o = boxes_object("Birdhouse", parts)
    hole = prop_object("Hole", lambda m: ellipsoid(m, (0, -0.215, 1.82), (0.08, 0.02, 0.08)), solid((0.18, 0.12, 0.10)), 0, 0, 0.01)
    return [o, hole]


# ---- Everyday decor dressed for each garden ----
# The lantern, fence and nest have a version per garden
# (<id>_<garden>.glb; the Orchard keeps the plain ones). Fences are grid
# pieces: a post in the middle of a 1 m cell and a "Rail" half-span from it
# to the cell's edge, which the game copies toward each neighboring fence so
# a row of them joins up.

FENCE_CELL = 1.0          # one fence piece's cell (Tune.FENCE.CELL)
FENCE_REACH = 0.56        # how far a half rail runs (a little past the cell's edge, so neighbors overlap)
MARBLE = (0.97, 0.95, 0.90)
NEON_PINK, NEON_CYAN = (1.0, 0.42, 0.85), (0.40, 0.92, 1.0)


def _colored(bm, col, rgb, fn):
    """Runs fn (adding geometry to bm), painting what it added rgb (or rgb(p))."""
    before = set(bm.verts)
    fn()
    for v in bm.verts:
        if v not in before:
            c = rgb(v.co) if callable(rgb) else rgb
            v[col] = tuple(c) + (1.0,)


def _dbox(bm, col, c, size, rgb, rot=(0, 0, 0)):
    def make():
        res = bmesh.ops.create_cube(bm, size=1.0)
        m = Euler(rot).to_matrix()
        for v in res["verts"]:
            v.co = m @ Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(c)
    _colored(bm, col, rgb, make)


def _dtube(bm, col, pts, r, rgb, sides=8):
    """A round tube along a line of points, closed at both ends."""
    def make():
        pts_v = [Vector(q) for q in pts]
        rings = []
        for i, q in enumerate(pts_v):
            d = (pts_v[min(i + 1, len(pts_v) - 1)] - pts_v[max(i - 1, 0)]).normalized()
            a, e1, e2 = perp_basis(d, Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0)))
            rings.append([bm.verts.new(q + (e1 * math.cos(math.tau * k / sides) + e2 * math.sin(math.tau * k / sides)) * r) for k in range(sides)])
        for i in range(len(rings) - 1):
            for k in range(sides):
                bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    _colored(bm, col, rgb, make)


def _lathe(bm, col, center, profile, rgb, segs=20):
    """A closed round shape spun round the up axis from (height, radius) pairs."""
    prof = [(profile[0][0], 1e-4)] + list(profile) + [(profile[-1][0], 1e-4)]
    _colored(bm, col, rgb, lambda: add_lathe(bm, center, Vector((0, 0, 1)), prof, segs))


def _bm_part(name, build, smooth=True):
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    build(bm, col)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm_mesh(name, bm, smooth=smooth)


def _rail_x(t):
    """Points along a half rail, 0 → FENCE_REACH."""
    return [FENCE_REACH * i / t for i in range(t + 1)]


def fence_parts(theme):
    """(post objects, rail objects) for one garden's fence piece."""
    R = FENCE_REACH
    if theme == "orchard":   # a white picket fence
        wood = lambda p: vary((0.95, 0.90, 0.80), p, 0.06, 3.0)
        def post(bm, col):
            _dbox(bm, col, (0, 0, 0.42), (0.12, 0.12, 0.84), wood)
            _dbox(bm, col, (0, 0, 0.86), (0.16, 0.16, 0.05), wood)
        def rail(bm, col):
            for z in (0.30, 0.60):
                _dbox(bm, col, ((0.04 + R) / 2, 0.03, z), (R - 0.04, 0.035, 0.07), wood)
            for x in (0.25,):   # a picket with a pointed top
                _dbox(bm, col, (x, -0.02, 0.38), (0.09, 0.03, 0.62), wood)
                _dbox(bm, col, (x, -0.02, 0.69), (0.064, 0.03, 0.064), wood, rot=(0, math.pi / 4, 0))
        return [_bm_part("Post", post, False)], [_bm_part("Rail", rail, False)]
    if theme == "beach":   # driftwood posts and sagging rope
        drift = lambda p: vary((0.80, 0.74, 0.64), p, 0.1, 5.0)
        rope = (0.86, 0.72, 0.48)
        def post(bm, col):
            _lathe(bm, col, (0, 0, 0), [(0.0, 0.08), (0.45, 0.07), (0.86, 0.06), (0.9, 0.035)], drift, segs=10)
            for z in (0.68, 0.38):
                _colored(bm, col, rope, lambda z=z: add_torus(bm, Vector((0, 0, z)), Vector((0, 0, 1)), 0.068, 0.022, 14, 6))
        def rail(bm, col):
            for top, sag in ((0.70, 0.13), (0.40, 0.09)):   # sags lowest at the cell's edge, where it meets the next rope
                _dtube(bm, col, [(x, 0, top - sag * 4 * x * (1 - x)) for x in _rail_x(10)], 0.024, rope, 7)
        return [_bm_part("Post", post)], [_bm_part("Rail", rail)]
    if theme == "frost":   # round logs with snow on top
        log = lambda p: vary((0.58, 0.40, 0.26), p, 0.1, 4.0)
        snow = (0.97, 0.98, 1.0)
        def post(bm, col):
            _lathe(bm, col, (0, 0, 0), [(0.0, 0.09), (0.86, 0.085)], log, segs=12)
            _lathe(bm, col, (0, 0, 0.84), [(0.0, 0.10), (0.05, 0.105), (0.10, 0.08), (0.14, 0.03)], snow, segs=12)
        def rail(bm, col):
            for z in (0.34, 0.64):
                _dtube(bm, col, [(x, 0, z) for x in _rail_x(2)], 0.058, log, 10)
            _dtube(bm, col, [(x, 0, 0.695) for x in _rail_x(2)], 0.04, snow, 8)   # a strip of snow along the top log
        return [_bm_part("Post", post)], [_bm_part("Rail", rail)]
    if theme == "hero":   # a marble balustrade
        def post(bm, col):
            _dbox(bm, col, (0, 0, 0.06), (0.24, 0.24, 0.12), MARBLE)
            _dbox(bm, col, (0, 0, 0.44), (0.17, 0.17, 0.66), MARBLE)
            _dbox(bm, col, (0, 0, 0.81), (0.25, 0.25, 0.08), MARBLE)
        def rail(bm, col):
            _dbox(bm, col, ((0.08 + R) / 2, 0, 0.73), (R - 0.08, 0.13, 0.07), MARBLE)
            _dbox(bm, col, ((0.08 + R) / 2, 0, 0.05), (R - 0.08, 0.15, 0.10), MARBLE)
            for x in (0.2, 0.4):   # vase-shaped balusters (0.2, 0.4 | 0.6, 0.8 with the neighbor's)
                _lathe(bm, col, (x, 0, 0.10), [(0.0, 0.04), (0.06, 0.055), (0.18, 0.068), (0.30, 0.045), (0.44, 0.032), (0.54, 0.042), (0.6, 0.045)], MARBLE, 14)
        return [_bm_part("Post", post, False)], [_bm_part("Rail", rail)]
    if theme == "neon":   # dark posts, glowing tubes
        dark = lambda p: vary((0.20, 0.15, 0.34), p, 0.05, 2.0)
        def post(bm, col):
            _dbox(bm, col, (0, 0, 0.42), (0.10, 0.10, 0.84), dark)
            _dbox(bm, col, (0, 0, 0.04), (0.18, 0.18, 0.08), dark)
        def cap(bm, col):
            _colored(bm, col, NEON_PINK, lambda: add_ball(bm, Vector((0, 0, 0.92)), Vector((0, 0, 1)), 0.075))
        def rail(bm, col):
            _dtube(bm, col, [(x, 0, 0.66) for x in _rail_x(2)], 0.032, NEON_CYAN, 10)
            _dtube(bm, col, [(x, 0, 0.36) for x in _rail_x(2)], 0.032, NEON_PINK, 10)
        return [_bm_part("Post", post, False), _bm_part("Neon_PostCap", cap)], [_bm_part("Neon_Rail", rail)]


def build_fence(theme="orchard"):
    clear_scene()
    root = empty("Fence", (0, 0, 0))
    posts, rails = fence_parts(theme)
    for o in posts:
        parent_keep(o, root)
    rail_root = empty("Rails", (0, 0, 0), root)   # (the game copies this toward each neighbor)
    for o in rails:
        parent_keep(o, rail_root)
    export(root, "fence.glb" if theme == "orchard" else "fence_%s.glb" % theme)


def _flame(bm, col, base, size):
    """A little fire: three tongues of flame, yellow at the heart, orange at the tips."""
    for dx, dy, h, r in ((0.0, 0.0, 1.0, 1.0), (0.45, 0.2, 0.68, 0.7), (-0.4, -0.25, 0.75, 0.72)):
        z0 = base[2]
        top = size * 2.2 * h
        c = (base[0] + dx * size * 0.6, base[1] + dy * size * 0.6, z0)
        _lathe(bm, col, c, [(0.0, size * 0.55 * r), (top * 0.25, size * 0.6 * r), (top * 0.6, size * 0.32 * r), (top, 0.01)],
               lambda p, z0=z0, top=top: (1.0, 0.92 - 0.42 * max(0.0, min(1.0, (p.z - z0) / top)), 0.45 - 0.25 * max(0.0, min(1.0, (p.z - z0) / top))), 12)


def build_lantern(theme="orchard"):
    """A garden's lantern (tools/lantern_models.py); "Glow_…" is what shines (Tune.LANTERN.THEMES: its light)."""
    decor_models()   # (finds the tools folder)
    import lantern_models
    clear_scene()
    root = empty("Decor", (0, 0, 0))
    for o in lantern_models.ALL[theme](globals()):
        parent_keep(o, root)
    export(root, "lantern.glb" if theme == "orchard" else "lantern_%s.glb" % theme)


def nest_parts(theme):
    """The cozy nest for each garden (as wide and low as the hay one, so dinos curl up in it the same)."""
    sx, sy, sz = NEST["size"]
    rnd = random.Random(11)
    if theme == "beach":   # a woven rattan basket bed lined with palm leaves, shells round the rim
        m = meta_object("Nest", resolution=0.03)
        ellipsoid(m, (0, 0, 0), (sx, sy, sz * 0.8))
        for i in range(14):
            a = i / 14 * math.tau
            ball(m, (math.cos(a) * sx * 0.8, math.sin(a) * sy * 0.8, 0.06), 0.24)
        sand = to_mesh(m)

        def weave(p, n):   # a basket weave: crossing bands, light and dark
            a = math.atan2(p.y, p.x) * 14.0
            h = p.z * 40.0
            over = (math.sin(a) > 0) != (math.sin(h) > 0)
            c = (0.86, 0.66, 0.40) if over else (0.70, 0.50, 0.28)
            return vary(c, p, 0.06, 6.0) + (1.0,)
        paint(sand, weave)
        material(sand, "Scenery")
        def leaves(bm, col):
            for i in range(7):   # broad leaves lying over the rim
                a = i / 7 * math.tau + 0.3
                d = Vector((math.cos(a), math.sin(a), 0))
                base = Vector((d.x * sx * 0.45, d.y * sy * 0.45, sz * 0.62))
                _colored(bm, col, lambda p: vary((0.36, 0.66, 0.34), p, 0.12, 3.0),
                         lambda base=base, d=d: add_ball(bm, base + d * 0.32, d, 0.36, 10, 6, squash=1.0))
            for v in bm.verts:   # flatten them into leaves
                v.co.z = sz * 0.55 + (v.co.z - sz * 0.55) * 0.14
        def shells(bm, col):
            for a, c in ((0.6, (1.0, 0.62, 0.70)), (2.4, (1.0, 0.95, 0.86)), (4.3, (0.98, 0.62, 0.48)), (5.5, (0.55, 0.80, 0.95))):
                q = Vector((math.cos(a) * sx * 0.95, math.sin(a) * sy * 0.95, 0.2))
                _colored(bm, col, c, lambda q=q: add_ball(bm, q, Vector((0, 0, 1)), 0.13, 10, 6, squash=0.55))
        return [sand, _bm_part("Leaves", leaves), _bm_part("Shells", shells)]
    if theme == "frost":   # a round knitted cushion, red with white stripes, and a pompom
        m = meta_object("Nest", resolution=0.03)
        ellipsoid(m, (0, 0, 0.02), (sx * 0.9, sy * 0.9, sz * 0.75))
        for i in range(16):
            a = i / 16 * math.tau
            ball(m, (math.cos(a) * sx * 0.78, math.sin(a) * sy * 0.78, 0.1), 0.25)
        cushion = to_mesh(m)
        def knit(p, n):
            r = math.hypot(p.x / sx, p.y / sy)
            stripe = math.sin(r * 26.0) > 0.55
            rib = 0.92 + 0.08 * math.sin(math.atan2(p.y, p.x) * 60.0)
            c = (0.97, 0.95, 0.92) if stripe else (0.84, 0.24, 0.26)
            return tuple(x * rib for x in c) + (1.0,)
        paint(cushion, knit)
        material(cushion, "Scenery")
        def pom(bm, col):
            _colored(bm, col, (0.98, 0.97, 0.95), lambda: add_ball(bm, Vector((sx * 0.86, -sy * 0.5, 0.3)), Vector((0, 0, 1)), 0.13))
        return [cushion, _bm_part("Pompom", pom)]
    if theme == "hero":   # a plump purple cushion with gold trim on a low marble disc
        def plinth(bm, col):
            _lathe(bm, col, (0, 0, 0), [(0.0, 1.0), (0.06, 1.0), (0.08, 0.96)], MARBLE, 32)
            for v in bm.verts:
                v.co.y *= sy / sx
        m = meta_object("Nest", resolution=0.03)
        ellipsoid(m, (0, 0, 0.12), (sx * 0.85, sy * 0.85, sz * 0.6))
        for i in range(12):
            a = i / 12 * math.tau
            ball(m, (math.cos(a) * sx * 0.66, math.sin(a) * sy * 0.66, 0.16), 0.22)
        cushion = to_mesh(m)
        paint(cushion, lambda p, n: vary((0.58, 0.36, 0.72), p, 0.08, 2.0) + (1.0,))
        material(cushion, "Scenery")
        def trim(bm, col):
            _colored(bm, col, (0.97, 0.80, 0.36), lambda: add_torus(bm, Vector((0, 0, 0.12)), Vector((0, 0, 1)), 0.9, 0.035, 40, 6))
            for v in bm.verts:
                v.co.y *= sy / sx
        return [_bm_part("Plinth", plinth, False), cushion, _bm_part("Trim", trim)]
    if theme == "neon":   # a dark velvet beanbag with glowing piping
        m = meta_object("Nest", resolution=0.03)
        ellipsoid(m, (0, 0, 0.02), (sx * 0.92, sy * 0.92, sz * 0.8))
        for i in range(10):
            a = i / 10 * math.tau + rnd.uniform(-0.2, 0.2)
            ball(m, (math.cos(a) * sx * 0.7, math.sin(a) * sy * 0.7, 0.1), rnd.uniform(0.24, 0.3))
        bag = to_mesh(m)
        paint(bag, lambda p, n: vary((0.30, 0.20, 0.48), p, 0.1, 2.0) + (1.0,))
        material(bag, "Scenery")
        def piping(bm, col):
            _ring_bm(bm, col, Vector((0, 0, 0.09)), Vector((0, 0, 1)), sx * 1.05, 0.045, NEON_PINK, segs=40)
            _ring_bm(bm, col, Vector((0, 0, 0.30)), Vector((0, 0, 1)), sx * 0.62, 0.03, NEON_CYAN, segs=32)   # and round the top
            for v in bm.verts:
                v.co.y *= sy / sx
        return [bag, _bm_part("Neon_Piping", piping)]


def build_themed_nest(theme):
    clear_scene()
    root = empty("Decor", (0, 0, 0))
    for o in nest_parts(theme):
        parent_keep(o, root)
    export(root, "nest_%s.glb" % theme)


THEMED_DECOR = ("beach", "frost", "hero", "neon")


def build_themed_decor():
    build_fence()
    for th in THEMED_DECOR:
        build_fence(th)
        build_lantern(th)
        build_themed_nest(th)


# ---- Toys (Tune.TOYS) ----

TOY_BALL_R = 0.32   # the beach ball's radius (Tune.TOYS.BALL.RADIUS)
TOY_MAT_Z = 0.42    # the trampoline's mat height (Tune.TOYS.TRAMPOLINE.MAT)
TOY_BELT_Z = 0.25   # the treadmill's belt height (Tune.TOYS.TREADMILL.BELT)


# Dreamy colors for the toys: a night-sky pastel swirl.
DREAM_PINK, DREAM_LILAC, DREAM_BLUE, DREAM_MINT = (1.0, 0.74, 0.86), (0.78, 0.68, 0.98), (0.62, 0.80, 1.0), (0.70, 0.95, 0.90)
DREAM_CREAM, DREAM_GOLD, DREAM_NIGHT = (1.0, 0.96, 0.84), (1.0, 0.85, 0.42), (0.40, 0.36, 0.72)


def blend(cols, t):
    """A color along a row of them (t from 0 to 1)."""
    t = max(0.0, min(1.0, t)) * (len(cols) - 1)
    i = min(int(t), len(cols) - 2)
    return tuple(a + (b - a) * (t - i) for a, b in zip(cols[i], cols[i + 1]))


def soft_star(bm, col, c, out, R, thick, mid, tip, up=Vector((0, 0, 1))):
    """A plump rounded five-pointed star facing `out`."""
    out = out.normalized()
    side = up.cross(out)
    side = (side if side.length > 0.1 else Vector((1, 0, 0))).normalized()
    top = out.cross(side).normalized()
    n, rings = 60, 6
    def edge(a):   # a star with its points and dips rounded off
        x = (a - math.pi / 2) % (math.tau / 5)
        x = min(x, math.tau / 5 - x)
        q, dip = math.pi / 5, 0.55
        r = dip * math.sin(q) / (math.sin(x) + dip * math.sin(q - x))
        k = 0.5 + 0.5 * math.cos(5 * x)
        return R * (0.72 * r + 0.28 * (0.60 + 0.30 * k))
    grid = []
    for face_side in (1, -1):
        rows = []
        for j in range(rings):
            f = 1.0 - j / rings
            h = thick * math.sqrt(max(0.0, 1 - f * f)) * face_side
            row = []
            for i in range(n):
                a = i / n * math.tau
                r = edge(a) * f
                v = bm.verts.new(c + side * math.cos(a) * r + top * math.sin(a) * r + out * h)
                v[col] = blend((mid, tip), f) + (1.0,)
                row.append(v)
            rows.append(row)
        pole = bm.verts.new(c + out * thick * face_side)
        pole[col] = mid + (1.0,)
        grid.append((rows, pole))
    for k, (rows, pole) in enumerate(grid):
        for a, b in zip(rows, rows[1:]):
            for i in range(n):
                q = (a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])
                bm.faces.new(q if k == 0 else q[::-1])
        for i in range(n):
            q = (rows[-1][i], rows[-1][(i + 1) % n], pole)
            bm.faces.new(q if k == 0 else q[::-1])
    bmesh.ops.remove_doubles(bm, verts=grid[0][0][0] + grid[1][0][0], dist=1e-5)   # (front and back share their rim, so the ink line stays whole)


def deco_dream_ball():
    """A pearly ball swirled in pastels with little gold stars set all over
    it, for every garden but the Beach (which keeps the beach ball). Its
    pivot is its middle, so the game can roll it ("Ball")."""
    R = TOY_BALL_R
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    res = bmesh.ops.create_icosphere(bm, subdivisions=5, radius=R)
    swirl = (DREAM_PINK, DREAM_CREAM, DREAM_BLUE, DREAM_LILAC, DREAM_PINK)
    for v in res["verts"]:
        d = v.co.normalized()
        a = math.atan2(d.y, d.x) / math.tau + 0.42 * d.z + 0.05 * math.sin(d.z * 7)   # (stripes twisting from pole to pole)
        t = (a * 2) % 1.0
        v[col] = blend(swirl, t) + (1.0,)
    o = bm_object("Ball", bm, location=(0, 0, R))
    use_colors(o)
    material(o, "Scenery")
    bm = bmesh.new()   # (no ink line round the little stars)
    col = bm.verts.layers.float_color.new("Col")
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(11):
        z = 1 - 2 * (i + 0.5) / 11
        r = math.sqrt(1 - z * z)
        d = Vector((math.cos(i * golden) * r, math.sin(i * golden) * r, z))
        soft_star(bm, col, d * R * 0.985, d, R * (0.32 if i % 2 else 0.23), R * 0.07, DREAM_CREAM, DREAM_GOLD,
                  Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0)))
    for v in bm.verts:   # (hugging the ball's curve)
        k = v.co.length
        flat = v.co.normalized() * (R * 0.99)
        v.co = flat + v.co.normalized() * max(0.0, min(R * 0.05, k - R * 0.93))
    stars = bm_object("Plain_BallStars", bm, location=(0, 0, R))
    use_colors(stars)
    material(stars, "Scenery")
    bpy.context.view_layer.update()
    parent_keep(stars, o)
    return [o]


def deco_ball():
    """The Beach's ball, a classic beach ball: six colored panels and white caps. Its pivot is its
    middle, so the game can roll it ("Ball")."""
    R = TOY_BALL_R
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    panels = [(0.93, 0.25, 0.25), (0.99, 0.97, 0.94), (0.99, 0.80, 0.20), (0.99, 0.97, 0.94), (0.25, 0.55, 0.95), (0.99, 0.97, 0.94)]
    rings, sub = 12, 5

    def pt(i, a):
        t = math.pi * i / rings
        return Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), -math.cos(t))) * R

    for w, c in enumerate(panels):   # each panel its own patch, so the colors stay crisp
        grid = []
        for i in range(2, rings - 1):
            grid.append([bm.verts.new(pt(i, (w + k / sub) / 6 * math.tau)) for k in range(sub + 1)])
        for row in grid:
            for v in row:
                v[col] = c + (1.0,)
        for i in range(len(grid) - 1):
            for k in range(sub):
                bm.faces.new((grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]))
    for sign, i0 in ((-1, 2), (1, rings - 2)):   # the white caps
        segs = 6 * sub
        ring = [bm.verts.new(pt(i0, k / segs * math.tau)) for k in range(segs)]
        tip = bm.verts.new(Vector((0, 0, sign * R)))
        for v in ring + [tip]:
            v[col] = (0.99, 0.97, 0.94, 1.0)
        for k in range(segs):
            bm.faces.new((ring[k], ring[(k + 1) % segs], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object("Ball", bm, location=(0, 0, R))
    use_colors(o)
    material(o, "Scenery")
    return [o]


def deco_trampoline_plain():
    """The classic round trampoline: a blue padded ring on six legs round a
    dark mat ("Mat", which dips)."""
    Z = TOY_MAT_Z
    def frame(bm, col):
        _colored(bm, col, (0.30, 0.62, 0.98), lambda: add_torus(bm, Vector((0, 0, Z)), Vector((0, 0, 1)), 0.92, 0.085, 40, 8))
        for i in range(6):
            a = i / 6 * math.tau + 0.3
            top = Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, Z - 0.04))
            foot = Vector((math.cos(a) * 1.0, math.sin(a) * 1.0, 0.0))
            _dtube(bm, col, [foot, top], 0.035, (0.62, 0.64, 0.70), 8)
    def mat(bm, col):
        _lathe(bm, col, (0, 0, Z - 0.02), [(0.0, 0.84), (0.03, 0.84)],
               (0.16, 0.16, 0.22), 40)
    return [_bm_part("Frame", frame), _bm_part("Mat", mat, False)]


def deco_trampoline():
    """A cloud to bounce on: a ring of puffs, white on top and pink and
    lilac underneath, round a soft mat like a dawn sky with a crescent moon
    ("Mat", which dips), and little stars drifting round it ("Glow_Orbit",
    turned by the game)."""
    Z = TOY_MAT_Z
    rnd = random.Random(12)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for count, ring, z, size, turn in ((13, 0.90, Z - 0.03, 0.185, 0.0), (11, 0.93, 0.17, 0.215, 0.3)):   # the rim, and the cloud under it
        for i in range(count):
            a = (i + turn) / count * math.tau
            r = size * rnd.uniform(0.86, 1.16)
            c = Vector((math.cos(a) * ring, math.sin(a) * ring, max(z + rnd.uniform(-0.02, 0.03), r * 0.80)))
            before = set(bm.verts)
            res = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
            for v in res["verts"]:
                n = v.co.copy()
                v.co = Vector((c.x + n.x * r * 1.08, c.y + n.y * r * 1.08, c.z + n.z * r * 0.92))
                t = 0.62 * (v.co.z / (Z + 0.16)) + 0.38 * (0.5 + 0.5 * n.z)
                v[col] = blend(((0.70, 0.62, 0.96), (0.86, 0.76, 1.0), (1.0, 0.86, 0.94), (1.0, 0.97, 0.98), (1.0, 1.0, 1.0)), t) + (1.0,)
    cloud = bm_mesh("Frame", bm)

    def mat(bm, col):
        segs, rings = 72, 14
        rows = []
        for j in range(rings + 1):
            f = j / rings
            row = []
            for i in range(segs if j else 1):
                a = i / segs * math.tau
                v = bm.verts.new(Vector((math.cos(a) * 0.86 * f, math.sin(a) * 0.86 * f, Z + 0.012 - 0.035 * (1 - f * f))))
                swirl = 0.05 * math.sin(a * 3 + f * 6)
                v[col] = blend(((0.52, 0.46, 0.86), (0.66, 0.56, 0.94), (0.88, 0.68, 0.95), (1.0, 0.78, 0.86), (1.0, 0.90, 0.80)), f + swirl) + (1.0,)
                row.append(v)
            rows.append(row)
        for i in range(segs):
            bm.faces.new((rows[0][0], rows[1][i], rows[1][(i + 1) % segs]))
        for a, b in zip(rows[1:], rows[2:]):
            for i in range(segs):
                bm.faces.new((a[i], b[i], b[(i + 1) % segs], a[(i + 1) % segs]))

    def sky(bm, col):
        # The crescent moon, and stars round it, a little raised.
        moon, n = [], 40
        R, c0 = 0.36, Vector((-0.02, -0.04))
        out = [(math.radians(52 + 256 * i / n), 1) for i in range(n + 1)]
        for a, _k in out:
            moon.append(c0 + Vector((math.cos(a), math.sin(a))) * R)
        p0, p1 = moon[-1], moon[0]
        inner = c0 + Vector((0.165, 0.0))
        a0 = math.atan2((p0 - inner).y, (p0 - inner).x) % math.tau
        a1 = math.atan2((p1 - inner).y, (p1 - inner).x) % math.tau
        r0 = (p0 - inner).length
        for i in range(1, n):
            a = a0 + (a1 - a0) * i / n
            moon.append(inner + Vector((math.cos(a), math.sin(a))) * r0)
        half = n
        top = []
        for q in moon:
            v = bm.verts.new((q.x, q.y, Z + 0.018))
            v[col] = DREAM_CREAM + (1.0,)
            top.append(v)
        m = len(top)
        for i in range(half):   # strips across the crescent, tip to tip
            o0, o1 = top[i], top[i + 1]
            i0, i1 = top[(m - i) % m], top[(m - i - 1) % m]
            q = [o0, o1, i1, i0]
            q = [v for k, v in enumerate(q) if v not in q[:k]]
            if len(q) > 2:
                bm.faces.new(q)
        for x, y, r in ((0.24, 0.16, 0.11), (0.36, -0.16, 0.075), (0.12, -0.12, 0.06), (-0.50, 0.40, 0.07), (0.02, 0.56, 0.085), (-0.42, -0.48, 0.08), (0.50, 0.36, 0.055), (0.28, -0.52, 0.06)):
            soft_star(bm, col, Vector((x, y, Z + 0.014)), Vector((0, 0, 1)), r, 0.012, DREAM_CREAM, DREAM_GOLD, Vector((0, 1, 0)))
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    mat(bm, col)
    for f in bm.faces:
        f.normal_update()
        if f.normal.z < 0 and f.calc_center_median().z > Z - 0.03 and abs(f.normal.z) > 0.9 and len(f.verts) == 4:
            f.normal_flip()
    pad = bm_mesh("Mat", bm)
    bm = bmesh.new()   # (the moon and stars have no ink line: it would swallow them)
    col = bm.verts.layers.float_color.new("Col")
    sky(bm, col)
    moon = bm_mesh("Plain_Sky", bm)
    parent_keep(moon, pad)
    # Stars drifting round the cloud.
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for i, (r, z, tint) in enumerate(((0.16, 0.74, (1.0, 0.78, 0.25)), (0.12, 0.95, (1.0, 0.60, 0.78)), (0.145, 0.68, (0.45, 0.72, 1.0)), (0.13, 0.90, (1.0, 0.78, 0.25)), (0.15, 0.72, (0.68, 0.52, 0.98)), (0.115, 1.00, (1.0, 0.78, 0.25)))):
        a = i / 6 * math.tau + 0.4
        d = Vector((math.cos(a), math.sin(a), 0))
        soft_star(bm, col, d * 1.22 + Vector((0, 0, z)), d * 0.55 + Vector((0, 0, 1)), r, r * 0.42, DREAM_CREAM, tint)
    stars = bm_mesh("Glow_Orbit", bm)
    return [cloud, pad, stars]


def deco_treadmill():
    """Neon Night's wide treadmill: a dark deck with glowing edges, a
    handlebar with a little screen, and glowing stripes on the belt
    ("Neon_Belt", scrolled by the game while a dino runs)."""
    Z = TOY_BELT_Z
    dark = lambda p: vary((0.20, 0.15, 0.34), p, 0.05, 2.0)
    def deck(bm, col):
        _dbox(bm, col, (0, 0, Z / 2 - 0.01), (2.5, 1.15, Z - 0.02), dark)
        _dbox(bm, col, (0, 0, Z - 0.005), (2.25, 0.86, 0.02), (0.10, 0.08, 0.18))
        for sx in (-1, 1):   # the handlebar at the front end (+x)
            _dbox(bm, col, (1.12, sx * 0.5, Z + 0.45), (0.07, 0.07, 0.9), dark)
        _dbox(bm, col, (1.12, 0, Z + 0.88), (0.09, 1.08, 0.07), dark)
        _dbox(bm, col, (1.16, 0, Z + 0.72), (0.06, 0.42, 0.26), dark)
    def edges(bm, col):
        for sy, c in ((-1, NEON_PINK), (1, NEON_PINK)):
            _dtube(bm, col, [(-1.24, sy * 0.56, Z), (1.24, sy * 0.56, Z)], 0.03, c, 8)
        _dbox(bm, col, (1.125, 0, Z + 0.72), (0.04, 0.36, 0.2), NEON_CYAN)   # the screen
    def belt(bm, col):
        n = 8
        for i in range(n):   # stripes from -1.05 to 1.05 - spacing (the game slides them one spacing at most)
            x = -1.05 + i * 0.26
            _dbox(bm, col, (x, 0, Z + 0.012), (0.05, 0.74, 0.012), NEON_CYAN if i % 2 else (0.70, 0.55, 1.0))
    # A crescent moon and a star over the handlebar.
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    c = Vector((1.12, 0.10, Z + 1.14))
    n, R = 28, 0.19
    rows = []
    for i in range(n + 1):   # a plump crescent: a tube, fat in the middle and thin at its tips
        a = math.radians(-40 + 260 * i / n) + math.pi / 2
        u = math.sin(math.pi * i / n)
        w = 0.004 + 0.052 * u ** 0.8
        q = c + Vector((0, math.cos(a), math.sin(a))) * (R - w * 0.6)
        o = Vector((0, math.cos(a), math.sin(a)))
        rows.append([bm.verts.new(q + o * math.cos(t) * w + Vector((1, 0, 0)) * math.sin(t) * w * 0.75) for t in [j / 8 * math.tau for j in range(8)]])
        for v in rows[-1]:
            v[col] = (0.80, 0.62, 1.0, 1.0)
    for a, b in zip(rows, rows[1:]):
        for j in range(8):
            bm.faces.new((a[j], a[(j + 1) % 8], b[(j + 1) % 8], b[j]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    soft_star(bm, col, c + Vector((0, -0.03, 0.0)), Vector((1, 0, 0)), 0.085, 0.035, (1.0, 0.92, 0.70), (1.0, 0.72, 0.42))
    crest = bm_mesh("NeonPlain_Crest", bm)
    return [_bm_part("Deck", deck, False), _bm_part("Neon_Edges", edges), _bm_part("Neon_Belt", belt, False), crest]


DECO_PROPS = {
    "palm_tree": lambda: prop_palm(0.0, 0.3, 1.0)[0],
    "beach_umbrella": lambda: prop_umbrella(0, 0, 1.0)[0],
    "sandcastle": lambda: prop_castle(0, 0, 1.0)[0],
    "starfish": lambda: prop_starfish(0, 0, 1.4)[0],
    "seashell": lambda: prop_shell(0, 0, 1.7)[0],
    "deck_chair": lambda: decor_models().deck_chair(globals())[0],
    "snowman": lambda: prop_snowman(0, 0, 1.0)[0],
    "ice_crystals": lambda: prop_ice(0, 0, 1.2)[0],
    "sled": lambda: decor_models().sled(globals())[0],
    "igloo": lambda: decor_models().igloo(globals())[0],
    "pillar": lambda: prop_pillar(0, 0, 0.8)[0],
    "broken_pillar": lambda: prop_pillar(0, 0, 0.8, True)[0],
    "amphora": lambda: decor_models().amphora(globals())[0],
    "stone_bench": lambda: decor_models().bench(globals())[0],
    "hay_bale": deco_hay_bale,
    "birdhouse": deco_birdhouse,
    "ball": deco_dream_ball,
    "ball_beach": deco_ball,
    "trampoline": deco_trampoline,
    "trampoline_plain": deco_trampoline_plain,
    "treadmill": deco_treadmill,
    "neon_palm": lambda: prop_neon_palm(0.0, 0.3, 1.0)[0],
}


def build_deco_prop(name):
    clear_scene()
    root = empty("Decor", (0, 0, 0))
    for o in DECO_PROPS[name]():
        parent_keep(o, root)
    export(root, name + ".glb")


def main():
    os.makedirs(OUT, exist_ok=True)
    only = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--only=")]
    if only:   # just these dinos, e.g. --only=run_dino,swim_dino
        pieces = {"nest": build_nest, "pond": build_pond, "terrain": build_terrain,
                  "beach": lambda: build_terrain("beach"), "frost": lambda: build_terrain("frost"),
                  "hero": lambda: build_terrain("hero"), "neon": lambda: build_terrain("neon"), "stone_bridge": build_stone_bridge, "fence": build_fence, "egg": build_egg, "themed": build_themed_decor, "minigame": build_minigame,
                  "lantern": build_lantern, "apple_tree": lambda: build_tree("apple_tree", 3), "peach_tree": lambda: build_tree("peach_tree", 11),
                  "blueberry_bush": lambda: build_bush("blueberry_bush", 5),
                  "raspberry_bush": lambda: build_bush("raspberry_bush", 9)}
        for k in DECO_PROPS:
            pieces[k] = (lambda n: lambda: build_deco_prop(n))(k)
        if only[0] == "deco":
            only[0] = ",".join(DECO_PROPS)
        for sp in only[0].split(","):
            if sp in pieces:
                pieces[sp]()
            else:
                build_dino(sp)
        return
    build_dino("blob")          # babies and grown blobs
    build_dino("triceratops")
    build_dino("flyno")
    build_dino("run_dino")
    build_dino("swim_dino")
    build_egg()
    build_fruit("heart", "heart")
    if "--dinos-only" in sys.argv:
        return
    for gid in LAYOUTS:
        build_terrain(gid)
    build_stone_bridge()
    build_flowers()
    build_rock()
    build_lantern()
    build_nest()
    if "--land-only" in sys.argv:
        return
    build_tree("apple_tree", 3)
    build_tree("peach_tree", 11)
    build_bush("blueberry_bush", 5)
    build_bush("raspberry_bush", 9)
    for kind in ("blueberry", "raspberry"):   # apples and peaches: the owner's models (import_models.py)
        build_fruit(kind, kind)
    build_pond()
    build_themed_decor()
    build_minigame()
    for k in DECO_PROPS:
        build_deco_prop(k)


main()
