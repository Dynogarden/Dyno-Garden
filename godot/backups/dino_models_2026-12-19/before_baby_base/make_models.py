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

import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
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
    print("wrote", path)


def near(p, center, r):
    return (Vector(p) - Vector(center)).length < r


# ---- Dinos ----
#
# Styled after the owner's 3D concept sheet: a soft vinyl-toy dino with a
# big round head, a cream chest, a long low body, four chunky column legs, a
# straight tapering tail with a ball on its tip, and little pale blue petal
# wings. Mask colors (vertex colors, recolored by the game's dino shader):
#   R = cream chest and belly (and the trike's horns): the tummy color
#   G = darker speckles (cheeks and back)
#   B = the pale blue parts (wings, tail ball, tail heart): the accent color
#
# Evolution hints: the blob's body carries four shape keys ("power", "run",
# "swim", "fly"), each the blob nudged toward what that stat evolves it into.
# A baby shows a mix of them by how it's being trained; an evolved stand-in
# shows its one key at full strength. The head stays put in every key so
# the eyes still sit right.

HINTS = ("power", "run", "swim", "fly")
HEAD = Vector((0, -0.42, 1.05))      # center of the head (eyes and horns aim from here)
TAIL_BASE = (0, 0.40, 0.50)          # where the tail joins the hips (its wag pivot)
TAIL_TIP = (0, 0.74, 0.86)           # the tail's tip, where the ball (and heart) sits
TAIL_BALL = 0.082                    # tail ball radius (bigger than the sheet's: it's meant to be expressive)
ACCENT = (0.0, 0.0, 1.0)             # mask color for the pale blue parts


def body_elements(m, species, hint=None):
    torso, chest = (0.28, 0.46, 0.25), 0.25
    if hint == "run":
        torso, chest = (0.24, 0.50, 0.22), 0.22         # sleek
    elif hint == "swim":
        torso = (0.33, 0.48, 0.22)                      # wide and low
    elif hint == "power":
        torso, chest = (0.31, 0.46, 0.27), 0.29         # chunky
    elif hint == "fly":
        torso = (0.27, 0.43, 0.245)                     # light
    ellipsoid(m, (0, 0.10, 0.46), torso)                # long, low body
    ball(m, (0, -0.24, 0.50), chest * 0.9)              # chest
    chain(m, [((0, -0.27, 0.64), 0.165), ((0, -0.36, 0.86), 0.15)])   # neck (slim)
    if species == "blob":
        # The owner's paintover: an upright chest under the jaw, its front
        # dropping nearly straight down to the front legs.
        ellipsoid(m, (0, -0.40, 0.60), (0.17, 0.15, 0.24))
    if species == "triceratops":
        ellipsoid(m, HEAD, (0.30, 0.30, 0.28))                   # big head
        ellipsoid(m, (0, -0.68, 0.94), (0.18, 0.18, 0.16))       # beak
        # The frill: a big rounded shield behind the head with bumps round
        # its top (between the first, spiky version and the later small one).
        ellipsoid(m, (0, -0.24, 1.13), (0.37, 0.07, 0.31), stiffness=1.6)
        for i in range(7):
            a = math.radians(-10 + i * 33.3)
            ball(m, (0.36 * math.cos(a), -0.23, 1.13 + 0.30 * math.sin(a)), 0.095, stiffness=1.6)
        return
    ellipsoid(m, HEAD, (0.31, 0.33, 0.30))                       # big round head
    ball(m, (0, -0.32, 1.15), 0.25)                              # domed back of the skull
    if hint == "run":
        ellipsoid(m, (0, -0.72, 0.95), (0.17, 0.22, 0.155))      # longer snout
    else:
        ellipsoid(m, (0, -0.70, 0.97), (0.21, 0.19, 0.18))       # round snout
    if hint == "power":
        # A little frill ridge on the back of the head and two brow nubs.
        ellipsoid(m, (0, -0.20, 1.17), (0.24, 0.06, 0.18), stiffness=1.4)
        for i in range(3):
            a = math.radians(40 + i * 50)
            ball(m, (0.21 * math.cos(a), -0.19, 1.17 + 0.17 * math.sin(a)), 0.065, stiffness=1.4)
        for sx in (-1, 1):
            ball(m, (sx * 0.12, -0.58, 1.20), 0.06)
    elif hint == "fly":
        # A soft crest tuft on top of the head.
        for co, r in (((0, -0.40, 1.32), 0.085), ((0, -0.29, 1.31), 0.075), ((0, -0.18, 1.25), 0.06)):
            ball(m, co, r)
    elif hint == "swim":
        # A fin ridge down the back.
        for i in range(6):
            ball(m, (0, -0.04 + i * 0.09, 0.73 - i * 0.012), 0.068 - i * 0.006)


def add_hint_keys(body, species, elements=None, resolution=RESOLUTION, smooth=0):
    """Shape keys: the body's vertices moved onto each hint's surface.
    (elements, resolution: the baby's own body_elements and mesh detail;
    smooth: passes that even out the moves, so no stray specks show.)"""
    body.shape_key_add(name="Basis", from_mix=False)
    nbrs = [[] for _ in body.data.vertices]
    for e in body.data.edges:
        a, b = e.vertices
        nbrs[a].append(b)
        nbrs[b].append(a)
    for hint in HINTS:
        m = meta_object("Hint", resolution=resolution)
        if elements:
            elements(m, hint)
        else:
            body_elements(m, species, hint)
        target = to_mesh(m, "HintMesh")
        tree = BVHTree.FromObject(target, bpy.context.evaluated_depsgraph_get())
        key = body.shape_key_add(name=hint, from_mix=False)
        for v in body.data.vertices:
            p, n = v.co.copy(), v.normal.copy()
            if smooth:
                # The nearest surface along the normal line, out or in (a ray
                # from outside can catch a longer snout first and fold the skin).
                hits = [h for h in (tree.ray_cast(p, n, 0.32)[0], tree.ray_cast(p, -n, 0.32)[0]) if h is not None]
                hit = min(hits, key=lambda h: (h - p).length) if hits else None
            else:
                hit = tree.ray_cast(p + n * 0.3, -n, 0.6)[0]
            if hit is None or (hit - p).length > 0.32:
                hit = tree.find_nearest(p)[0]
            key.data[v.index].co = hit
        if smooth:
            base = [v.co.copy() for v in body.data.vertices]
            delta = [key.data[i].co - base[i] for i in range(len(base))]
            for _ in range(smooth):
                delta = [d * 0.5 + sum((delta[j] for j in nb), Vector()) / len(nb) * 0.5 if nb else d
                         for d, nb in zip(delta, nbrs)]
            for i, d in enumerate(delta):
                # ...then back onto the hint's surface, so thin triangles don't fold.
                key.data[i].co = tree.find_nearest(base[i] + d)[0]
        bpy.data.objects.remove(target, do_unlink=True)


def dino_body(species):
    """Body + neck + head as one smooth piece, returns the mesh object."""
    m = meta_object("Body")
    body_elements(m, species)
    body = to_mesh(m)

    # Speckles: two on each cheek (behind and below the eye) and a little
    # cluster on each side of the back, found on the surface by raycast.
    spots = []
    for s in (-1, 1):
        cheeks = (((0.6, 0.05, -0.12), 0.06),) if species == "blob" else (((0.6, -0.08, -0.16), 0.042), ((0.6, 0.06, -0.12), 0.034))
        for aim, r in cheeks:
            hit, _ = surface_point(body, HEAD + Vector((s * aim[0], aim[1] - 0.3, aim[2])) * 1.0 + Vector((0, 0.3, 0)), HEAD)
            if hit:
                spots.append((hit, r))
        for y, z, r in ((0.10, 0.66, 0.042), (0.24, 0.63, 0.036), (0.34, 0.58, 0.03)):
            hit, _ = surface_point(body, (s * 0.8, y, z + 0.1), (0, y, z - 0.1))
            if hit:
                spots.append((hit, r))

    def mask(p, n):
        pale = 0.0
        # The cream chest, from under the chin down between the front legs.
        if p.y < 0.02 and 0.14 < p.z < 0.88 and abs(p.x) < 0.2 and n.y < -0.3:
            pale = 1.0
        # ...and the tummy, seen between the legs.
        if -0.1 < p.y < 0.3 and p.z < 0.3 and abs(p.x) < 0.17 and n.z < -0.55:
            pale = 1.0
        speck = 1.0 if any((p - c).length < r for c, r in spots) else 0.0
        return (pale, speck, 0.0, 1.0)

    paint(body, mask)
    material(body, "Skin")
    if species == "blob":
        add_hint_keys(body, species)
    return body


# Curling up to sleep, like a cat: the head and neck swing round to one side
# and lie down beside the body. The game moves the eyes, horns and wings the
# same way (dino.gd's _curled, same numbers: keep them in step).
CURL = {"turn": 1.3, "out": 0.40, "drop": 0.44, "pivot_y": -0.25,
        "z": (0.55, 0.80), "y": (0.05, -0.15)}
# The baby's big head sits right on its shoulders, so its head and neck tip
# down and to the side as one piece, chin on the ground: they're told apart
# from the body by a slanted line through the neck ("plane": a point on it
# (y, z), its direction (y, z), and how soft the bend is), not by height.
# Same numbers in Tune.CURL_BY_MODEL.baby.
BABY_CURL = {"turn": 0.9, "out": 0.22, "drop": 0.40, "pivot_y": -0.25,
             "plane": (-0.10, 0.82, -0.406, 0.914, -0.05, 0.12)}


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def curled(p, cu=CURL):
    if "plane" in cu:
        y0, z0, ny, nz, lo, hi = cu["plane"]
        w = smoothstep(lo, hi, (p.y - y0) * ny + (p.z - z0) * nz)
    else:
        w = smoothstep(*cu["z"], p.z) * smoothstep(*cu["y"], p.y)
    a = cu["turn"] * w
    c, s_ = math.cos(a), math.sin(a)
    y = p.y - cu["pivot_y"]
    return Vector((p.x * c - y * s_ + cu["out"] * w, p.x * s_ + y * c + cu["pivot_y"], p.z - cu["drop"] * w))


def add_curl_key(body, cu=CURL):
    if not body.data.shape_keys:
        body.shape_key_add(name="Basis", from_mix=False)
    key = body.shape_key_add(name="curl", from_mix=False)
    for v in body.data.vertices:
        key.data[v.index].co = curled(v.co, cu)


def dino_leg(name, hip):
    """A chunky column with a rounded bottom (no separate feet)."""
    m = meta_object(name, location=hip)
    h = hip[2]
    chain(m, [((0, 0, 0), 0.13), ((0, -0.005, -h + 0.12), 0.125)])
    ellipsoid(m, (0, -0.01, -h + 0.10), (0.135, 0.14, 0.10))
    leg = to_mesh(m)
    paint(leg, solid((0, 0, 0)))
    material(leg, "Skin")
    return leg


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


def dino_tail(base):
    m = meta_object("Tail", location=base)
    tip = Vector(TAIL_TIP) - Vector(base)
    # A long smooth taper, running back and a little up.
    chain(m, [((0, -0.04, -0.02), 0.21), ((0, tip.y * 0.35, tip.z * 0.30), 0.15),
              ((0, tip.y * 0.65, tip.z * 0.62), 0.10), ((0, tip.y * 0.88, tip.z * 0.86), 0.065),
              (tuple(tip), 0.045)])
    tail = to_mesh(m)
    paint(tail, solid((0, 0, 0)))
    material(tail, "Skin")
    # The tail ball (pale blue): its own object so it can bounce, and swap
    # for the heart when the dino is happy.
    tb = meta_object("TailBall", location=Vector(TAIL_TIP) + Vector((0, 0.05, 0.03)), resolution=0.015)
    ball(tb, (0, 0, 0), TAIL_BALL)
    tball = to_mesh(tb)
    paint(tball, solid(ACCENT))
    material(tball, "Skin")
    parent_keep(tball, tail)
    heart = heart_object("TailHeart", tball.location, TAIL_BALL * 1.45)
    parent_keep(heart, tail)
    return tail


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


# Wings, one shape per wing stage, all pale blue petals: a round nub,
# then two petals (like the concept sheet), then three, then a fan of five.
# (stage: (core center along the wing, radii), (petal angles, start, radii))
WING_STAGES = {
    "nub":    ((0.07, (0.11, 0.085, 0.04)), ((), 0, None)),
    "small":  ((0.06, (0.10, 0.085, 0.04)), ((-0.15, 0.75), 0.10, (0.20, 0.12, 0.045))),
    "medium": ((0.07, (0.12, 0.10, 0.04)), ((-0.3, 0.3, 0.9), 0.12, (0.22, 0.11, 0.042))),
    "big":    ((0.09, (0.14, 0.12, 0.04)), ((-0.6, -0.15, 0.3, 0.75, 1.15), 0.15, (0.25, 0.095, 0.036))),
}


def dino_wings(side, shoulder):
    s = 1 if side == "R" else -1
    u = Vector((s * 0.55, 0.35, 0.75)).normalized()          # up, out, a bit back
    back = Vector((0, 1, 0.1))
    b = (back - u * back.dot(u)).normalized()
    n = u.cross(b)
    wings = []
    for stage, (core, petals) in WING_STAGES.items():
        m = meta_object("Wing%s_%s" % (side, stage), location=shoulder, resolution=0.015)
        oriented(m, u * core[0], core[1], (u, b, n))
        if stage == "nub":
            ball(m, u * 0.15, 0.065)
        angles, start, radii = petals
        for i, a in enumerate(angles):
            d = (u * math.cos(a) + b * math.sin(a)).normalized()
            # Petals are teardrops: fat at the tip, thin where they join.
            grow = 1.0 + 0.25 * (i % 2)
            oriented(m, u * start * 0.6 + d * (radii[0] * grow), tuple(r * (grow if k == 0 else 1.0) for k, r in enumerate(radii)), (d, n.cross(d), n))
            ball(m, u * start * 0.6 + d * (radii[0] * 1.6 * grow), radii[1] * 1.15)
        wing = to_mesh(m)
        paint(wing, solid(ACCENT))
        material(wing, "Skin")
        wings.append(wing)
    return wings


def dino_eyes(body, species):
    """Two black teardrop eyes (point up) on the sides of the head."""
    eyes = []
    for side, s in (("L", -1), ("R", 1)):
        aim = HEAD + Vector((s * 0.7, -0.22, 0.13) if species == "blob" else (s * 0.7, -0.32, 0.04))
        hit, normal = surface_point(body, aim, HEAD)
        m = meta_object("Eye" + side, location=hit, resolution=0.01)
        ellipsoid(m, (0, 0, -0.015), (0.035, 0.05, 0.068))
        ball(m, (0, 0, 0.05), 0.024)
        eye = to_mesh(m)
        eye.rotation_mode = "QUATERNION"
        eye.rotation_quaternion = Vector((s, 0, 0)).rotation_difference(normal)
        eye.location = hit - normal * 0.012
        paint(eye, solid((0, 0, 0)))
        material(eye, "Eye")
        eyes.append(eye)
    return eyes


def dino_horns(body):
    horns = []
    for name, aim, tip, r in (
        ("HornL", (-0.13, -1.0, 1.25), (-0.03, -0.20, 0.17), 0.065),
        ("HornR", (0.13, -1.0, 1.25), (0.03, -0.20, 0.17), 0.065),
        ("HornNose", (0, -1.3, 1.02), (0, -0.08, 0.10), 0.05),
    ):
        hit, normal = surface_point(body, aim, HEAD + Vector((aim[0], 0, 0)))
        horn = cone(name, (0, 0, 0), tip, r, location=hit - normal * 0.03)
        paint(horn, solid((1, 0, 0)))
        material(horn, "Skin")
        horns.append(horn)
    return horns


def build_dino(species):
    clear_scene()
    root = empty("Dino", (0, 0, 0))
    body = dino_body(species)
    parts = [body]
    hip_z = 0.32
    for name, x, y in (("LegFL", -0.16, -0.16), ("LegFR", 0.16, -0.16),
                       ("LegBL", -0.16, 0.32), ("LegBR", 0.16, 0.32)):
        parts.append(dino_leg(name, (x, y, hip_z)))
    parts.append(dino_tail(TAIL_BASE))
    parts += dino_eyes(body, species)
    if species == "triceratops":
        parts += dino_horns(body)
    for side, s in (("L", -1), ("R", 1)):
        parts += dino_wings(side, (s * 0.17, -0.02, 0.76))
    gear = build_accessories(body, species)
    parts += gear
    add_curl_key(body)   # last: raycasts onto the body see the evaluated mesh
    for g in gear:
        follow_body_keys(g, body)
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, species + ".glb")


# ---- The baby ----
#
# Babies have a model of their own, from the owner's baby paintover and 3D
# mock-up (paintover_refs/Baby_paintover.png): a big
# round head with a wide rounded snout, a thick neck flowing down from the
# back of the skull, a short loaf of a body on four fat stubby legs, a cream
# shield down the chest, a short tail tilted up to a ball, two plump petal
# wings on the shoulders, a rosy cheek and three speckles on each hip.
# Same part names and pivots as the grown dinos, so the game animates,
# dresses and curls it up the same way. It grows up into the blob.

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
    "leg_r": 0.13,                                    # fat stubby legs...
    "foot": (0.135, 0.165, 0.105),                    # ...with round bottoms (radii x, y, z)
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

# Wing stages: (angle from "up and out" toward the back, length, width,
# thickness) per petal. A new baby has the two plump petals of the drawing.
BABY_WINGS = {
    "nub":    ((0.22, 0.46, 0.235, 0.13), (1.20, 0.45, 0.235, 0.13)),
    "small":  ((0.30, 0.49, 0.25, 0.13), (1.20, 0.51, 0.25, 0.13)),
    "medium": ((-0.15, 0.50, 0.22, 0.12), (0.55, 0.55, 0.23, 0.12), (1.25, 0.52, 0.22, 0.12)),
    "big":    ((-0.45, 0.50, 0.19, 0.11), (0.05, 0.57, 0.20, 0.11), (0.55, 0.60, 0.20, 0.11),
               (1.05, 0.58, 0.20, 0.11), (1.50, 0.50, 0.19, 0.11)),
}
EDGE = 12.0   # how sharp painted edges are: the mask is a smooth ramp, so edges come out round, not stair-stepped


def baby_elements(m, hint=None):
    torso, chest = BABY["torso"][1], BABY["chest"][1]
    if hint == "run":
        torso = (0.25, 0.42, 0.20)                       # sleek
    elif hint == "swim":
        torso = (0.32, 0.40, 0.20)                       # wide and low
    elif hint == "power":
        torso, chest = (0.30, 0.39, 0.24), (0.25, 0.24, 0.26)   # chunky
    elif hint == "fly":
        torso = (0.27, 0.36, 0.215)                      # light
    ellipsoid(m, BABY["torso"][0], torso)
    ellipsoid(m, *BABY["shoulders"])
    ellipsoid(m, BABY["chest"][0], chest)
    ellipsoid(m, *BABY["chest_low"])
    ellipsoid(m, *BABY["rump_low"])
    for co, radii in BABY["neck"]:
        ellipsoid(m, co, radii)
    ellipsoid(m, *BABY["skull"])
    ellipsoid(m, *BABY["cheeks"])
    ellipsoid(m, *BABY["dome"])
    if hint == "run":
        ellipsoid(m, (0, -0.79, 0.94), (0.25, 0.24, 0.18))     # longer snout
    else:
        ellipsoid(m, *BABY["snout"])
    if hint == "power":
        # A little frill ridge on the back of the head and two brow nubs.
        ellipsoid(m, (0, -0.22, 1.16), (0.23, 0.06, 0.17), stiffness=1.4)
        for i in range(3):
            a = math.radians(40 + i * 50)
            ball(m, (0.20 * math.cos(a), -0.21, 1.16 + 0.16 * math.sin(a)), 0.06, stiffness=1.4)
        for sx in (-1, 1):
            ball(m, (sx * 0.12, -0.60, 1.20), 0.055)
    elif hint == "fly":
        # A soft crest tuft on top of the head.
        for co, r in (((0, -0.42, 1.33), 0.08), ((0, -0.31, 1.32), 0.07), ((0, -0.20, 1.26), 0.055)):
            ball(m, co, r)
    elif hint == "swim":
        # A fin ridge down the back.
        for i in range(5):
            ball(m, (0, -0.02 + i * 0.09, 0.71 - i * 0.012), 0.062 - i * 0.006)


def ramp(d):
    """A signed distance (+ inside) as a mask value, 0.5 right on the edge."""
    return max(0.0, min(1.0, 0.5 + EDGE * d))


def baby_body():
    m = meta_object("Body", resolution=BABY["res"])
    baby_elements(m)
    body = to_mesh(m)

    # The rosy cheek (an oval) and three speckles on each hip, on the skin.
    ovals, spots = [], []
    for s in (-1, 1):
        aim, radii = BABY["cheek"]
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
        if -0.12 < p.y < 0.28 and n.z < -0.55:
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
    add_hint_keys(body, "baby", baby_elements, BABY["res"], smooth=16)
    return body


def baby_leg(name, hip):
    """A fat stubby column with a round bottom."""
    m = meta_object(name, location=hip)
    h, r = hip[2], BABY["leg_r"]
    fx, fy, fz = BABY["foot"]
    chain(m, [((0, 0, 0), r), ((0, -0.005, -h + fz + 0.02), r)])
    ellipsoid(m, (0, -0.008, -h + fz), (fx, fy, fz))
    leg = to_mesh(m)
    paint(leg, solid((0, 0, 0)))
    material(leg, "Skin")
    return leg


def baby_tail():
    base = Vector(BABY["tail_base"])
    tip = Vector(BABY["tail_tip"]) - base
    m = meta_object("Tail", location=base)
    rs = BABY["tail_r"]
    chain(m, [((0, -0.04, -0.02), rs[0]), (tuple(tip * 0.33), rs[1]), (tuple(tip * 0.62), rs[2]),
              (tuple(tip * 0.86), rs[3]), (tuple(tip), rs[4])])
    tail = to_mesh(m)
    paint(tail, solid((0, 0, 0)))
    material(tail, "Skin")
    # The tail ball (pale): its own object so it can bounce and swap for the heart.
    r = BABY["tail_ball"]
    tb = meta_object("TailBall", location=base + tip + tip.normalized() * (r * 0.6), resolution=0.015)
    ball(tb, (0, 0, 0), r)
    tball = to_mesh(tb)
    paint(tball, solid(ACCENT))
    material(tball, "Skin")
    parent_keep(tball, tail)
    heart = heart_object("TailHeart", tball.location, r * 1.45)
    parent_keep(heart, tail)
    return tail


def baby_wings(side, body):
    """Plump teardrop petals (fat round tips, thin where they join) on the
    shoulder, one shape per wing stage."""
    s = 1 if side == "R" else -1
    sy, sz = BABY["shoulder"]
    hit, normal = surface_point(body, (s * 0.8, sy, sz), (0, sy, sz))
    root = hit - normal * 0.025
    ux, uy, uz = BABY["wing_up"]
    u = Vector((s * ux, uy, uz)).normalized()
    back = Vector((0, 1, 0.1))
    b = (back - u * back.dot(u)).normalized()
    n = u.cross(b)
    wings = []
    for stage, petals in BABY_WINGS.items():
        m = meta_object("Wing%s_%s" % (side, stage), location=root, resolution=0.012)
        ball(m, (0, 0, 0), 0.045)                              # where the petals join
        for a, length, width, thick in petals:
            d = (u * math.cos(a) + b * math.sin(a)).normalized()
            w = n.cross(d)
            stem = length * 0.38
            oriented(m, d * stem, (stem, width * 0.30, thick * 0.40), (d, w, n))
            oriented(m, d * (length - width * 0.5), (width * 0.5, width * 0.5, thick * 0.55), (d, w, n))
        wing = to_mesh(m)
        paint(wing, solid(ACCENT))
        material(wing, "Skin")
        wings.append(wing)
    return wings


def baby_eyes(body):
    """Two black teardrop eyes (point up) on the sides of the head."""
    radii, top_h, top_r = BABY["eye"]
    eyes = []
    for side, s in (("L", -1), ("R", 1)):
        ax, ay, az = BABY["eye_aim"]
        hit, normal = surface_point(body, HEAD + Vector((s * ax, ay, az)), HEAD)
        m = meta_object("Eye" + side, location=hit, resolution=0.01)
        ellipsoid(m, (0, 0, -0.015), radii)
        ball(m, (0, 0, top_h), top_r)
        eye = to_mesh(m)
        eye.rotation_mode = "QUATERNION"
        eye.rotation_quaternion = Vector((s, 0, 0)).rotation_difference(normal)
        eye.location = hit - normal * 0.012
        paint(eye, solid((0, 0, 0)))
        material(eye, "Eye")
        eyes.append(eye)
    return eyes


def build_baby():
    clear_scene()
    root = empty("Dino", (0, 0, 0))
    body = baby_body()
    parts = [body]
    for k, (x, y) in BABY["legs"].items():
        parts.append(baby_leg("Leg" + k, (x, y, BABY["hip_z"])))
    parts.append(baby_tail())
    parts += baby_eyes(body)
    for side in ("L", "R"):
        parts += baby_wings(side, body)
    gear = build_accessories(body, "baby")
    parts += gear
    add_curl_key(body, BABY_CURL)   # last: raycasts onto the body see the evaluated mesh
    for g in gear:
        follow_body_keys(g, body, BABY_CURL)
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, "baby.glb")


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
    "blob": {"neck": ((0, -0.29, 0.69), (0, -0.37, 0.89)), "muff_y": 0.06, "hat_y": -0.40,
             "eye_aim": (0.7, -0.22, 0.13), "strap_back": 9.0},   # all the way round
    "triceratops": {"neck": ((0, -0.29, 0.68), (0, -0.38, 0.88)), "muff_y": -0.05, "hat_y": -0.50,
                    "eye_aim": (0.7, -0.32, 0.04), "strap_back": 0.10},  # stops at the frill
    "baby": {"neck": ((0, -0.33, 0.67), (0, -0.38, 0.88)), "muff_y": 0.08, "hat_y": -0.42,
             "eye_aim": BABY["eye_aim"], "strap_back": 9.0},
}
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


def add_sheet(bm, P, N, gap, th, closed=False):
    """A thick strip lying over the skin: P/N are rows (along it) of points
    (across it) and their outward normals."""
    rows, cols = len(P), len(P[0])
    out = [[bm.verts.new(P[i][j] + N[i][j] * (gap + th)) for j in range(cols)] for i in range(rows)]
    inn = [[bm.verts.new(P[i][j] + N[i][j] * gap) for j in range(cols)] for i in range(rows)]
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


def follow_body_keys(obj, body, cu=CURL):
    """Copies the body's shape keys onto an accessory: each of its points
    moves like the nearest bit of skin (the curl is worked out exactly)."""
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
    for kb in keys.key_blocks:
        if kb.name == "Basis":
            continue
        k = obj.shape_key_add(name=kb.name, from_mix=False)
        for v in obj.data.vertices:
            w = v.co + loc
            if kb.name == "curl":
                k.data[v.index].co = curled(w, cu) - loc
            else:
                _, i, _ = kd.find(w)
                k.data[v.index].co = v.co + (kb.data[i].co - basis.data[i].co)


def eye_spots(body, species):
    spots = []
    ax, ay, az = ACC[species]["eye_aim"]
    for s in (-1, 1):
        hit, n = surface_point(body, HEAD + Vector((s * ax, ay, az)), HEAD)
        spots.append((hit, n))
    return spots


def acc_bandana(body, species):
    """A kerchief: a band round the neck and a dotted triangle on the chest."""
    bm = bmesh.new()
    c, e = ACC[species]["neck"]
    P, N = ring_grid(body, c, e, (-0.03, 0.0, 0.03))
    add_sheet(bm, P, N, 0.012, 0.018, closed=True)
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
    add_sheet(bm, rowsP, rowsN, 0.016, 0.016)

    def mask(p, n):
        gx, gz = (p.x + 0.3) / 0.055, (p.z - 0.2) / 0.055
        fx, fz = gx - round(gx), gz - round(gz)
        return TRIM if fx * fx + fz * fz < 0.07 else MAIN
    return acc_object("Acc_bandana", bm, mask)


def acc_scarf(body, species):
    """A chunky striped winter scarf with one end hanging down the front."""
    bm = bmesh.new()
    c, e = ACC[species]["neck"]
    c = Vector(c) + Vector((0, 0, 0.015))
    P, N = ring_grid(body, c, e, (-0.055, -0.02, 0.02, 0.055))
    add_sheet(bm, P, N, 0.022, 0.05, closed=True)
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
            if hit is None:
                hit, n = Vector((x, front.y, z)), Vector((0, -1, 0))
            row.append(hit + Vector((0, -0.03 * (1 - v), 0)))
            nrow.append(n)
        rowsP.append(row)
        rowsN.append(nrow)
    add_sheet(bm, rowsP, rowsN, 0.03, 0.04)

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


def acc_earmuffs(body, species):
    """Two fluffy muffs where ears would be, joined by a band over the head."""
    bm = bmesh.new()
    my = ACC[species]["muff_y"]
    c = HEAD + Vector((0, my, 0.04))
    muffs = []
    for s in (-1, 1):
        hit, n = cast_out(body, c, (s, 0, 0.05))
        muffs.append((hit, n))
        add_ball(bm, hit + n * 0.035, n, 0.095, segs=20, rings=10, squash=0.55)
    a = Vector((0, -1, 0))
    P, N = ring_grid(body, c, c + a, (-0.022, 0.0, 0.022), n=48,
                     keep=lambda p: p.z > c.z + 0.02)
    for rp, rn, closed in split_runs(P, N):
        add_sheet(bm, rp, rn, 0.035, 0.026, closed=closed)

    def mask(p, n):
        return MAIN if min((p - h).length for h, _ in muffs) < 0.13 else TRIM
    return acc_object("Acc_earmuffs", bm, mask)


def acc_eyewear(body, species, kind):
    """Aviator goggles (glass lenses in rims, a strap round the head) or
    sunglasses (dark lenses, a thin bridge and arms)."""
    bm = bmesh.new()
    eyes = eye_spots(body, species)
    goggles = kind == "aviator_goggles"
    R = 0.098 if goggles else 0.092
    lenses = []
    for hit, n in eyes:
        cen = hit + n * (0.045 if goggles else 0.03)
        lenses.append(cen)
        add_lathe(bm, cen, n, [(-0.012, 0.0), (-0.012, R * 0.93), (0.012, R * 0.93), (0.012, 0.0)], 24)
        add_torus(bm, cen, n, R, 0.022 if goggles else 0.016)
    # The strap / bridge and arms: a band through both lenses round the head.
    mid = (lenses[0] + lenses[1]) / 2
    back = HEAD + Vector((0, 0.30, (mid.z - HEAD.z)))
    axis = (lenses[1] - lenses[0]).cross(back - lenses[0]).normalized()
    if axis.z < 0:
        axis = -axis
    c = HEAD + Vector((0, 0, mid.z - HEAD.z))
    limit = ACC[species]["strap_back"] if goggles else 0.08   # glasses' arms reach back to about here (from HEAD)
    hw = 0.03 if goggles else 0.011
    P, N = ring_grid(body, c, c + axis, (-hw, 0.0, hw), n=56,
                     keep=lambda p: p.y < HEAD.y + limit and min((p - L).length for L in lenses) > R * 0.6)
    for rp, rn, closed in split_runs(P, N):
        add_sheet(bm, rp, rn, 0.014, 0.02 if goggles else 0.016, closed=closed)

    def mask(p, n):
        d = min((p - L).length for L in lenses)
        if d < R * 0.95:
            return PART
        if d < R + 0.04:
            return TRIM if goggles else MAIN
        return MAIN
    return acc_object("Acc_" + kind, bm, mask)


def acc_sweater(body, species):
    """A cozy knit sweater over the body, with cream cuffs and a zigzag band."""
    dg = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    bm.from_object(body, dg)
    bm.transform(body.matrix_world)
    bm.normal_update()

    def inside(p):
        return 0.2 < p.z < 0.80 and -0.62 < p.y < 0.40 and (p.z < 0.62 or p.y > -0.12)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not inside(f.calc_center_median())], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # One layer floating off the skin, turned to face outward (checked
    # against the body's middle line, since the skin's own facing can't be
    # trusted on this open piece).
    for v in bm.verts:
        v.co += v.normal * 0.045
    for f in bm.faces:
        c = f.calc_center_median()
        if f.normal.dot(c - Vector((0, c.y, 0.48))) < 0:
            f.normal_flip()
    bm2 = bm
    def mask(p, n):
        if p.y > 0.33 or (p.y < -0.12 and p.z > 0.56) or (p.y >= -0.12 and p.z > 0.74):
            return TRIM                                   # ribbed cuffs and collar
        a = math.atan2(p.z - 0.46, p.x)
        zig = 0.035 * abs(((a * 6 / math.pi) % 2) - 1)
        if abs(p.y - (0.05 + zig)) < 0.022:
            return TRIM                                   # a zigzag band round the middle
        return KNIT if math.sin(p.y * 90) > 0.82 else MAIN
    return acc_object("Acc_sweater", bm2, mask, recalc=False)


def build_accessories(body, species):
    parts = [acc_bandana(body, species), acc_scarf(body, species), acc_party_hat(body, species),
             acc_earmuffs(body, species), acc_eyewear(body, species, "aviator_goggles"),
             acc_eyewear(body, species, "sunglasses"), acc_sweater(body, species)]
    return parts


# ---- Garden pieces ----

def vary(rgb, p, amount=0.06, seed=0.0):
    """A soft painted wobble in a color, so big shapes aren't flat."""
    w = (math.sin(p.x * 3.1 + seed) * math.cos(p.y * 2.7 - seed) + math.sin(p.z * 3.7)) * 0.5
    return tuple(max(0.0, min(1.0, c * (1 + amount * w))) for c in rgb)


def canopy_color(top, bottom, z0, z1):
    def fn(p, n):
        t = max(0.0, min(1.0, (p.z - z0) / (z1 - z0)))
        # Light where the leaves face up, darker underneath.
        t = max(0.0, min(1.0, t * 0.7 + max(0.0, n.z) * 0.4))
        c = tuple(b + (a - b) * t for a, b in zip(top, bottom))
        return vary(c, p) + (1.0,)
    return fn


def fruit_spots(target, root, count, center, radius, seed, front_only=True):
    """Empties on the canopy's surface where fruit hang."""
    rnd = random.Random(seed)
    made = 0
    tries = 0
    while made < count and tries < 500:
        tries += 1
        a = rnd.uniform(0, math.tau)
        el = rnd.uniform(-0.5, 0.9)
        d = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el)))
        if front_only and d.y > 0.25:  # keep fruit on the side facing the camera
            continue
        c = Vector(center)
        hit, normal = surface_point(target, c + d * radius * 3, c)
        if hit is None:
            continue
        spot = empty("Spot_%02d" % made, hit + normal * 0.06)
        parent_keep(spot, root)
        made += 1


def build_tree(name, seed):
    clear_scene()
    rnd = random.Random(seed)
    root = empty("Tree", (0, 0, 0))
    m = meta_object("Trunk", resolution=0.06)
    chain(m, [((0, 0, 0.0), 0.30), ((0, 0, 0.5), 0.24), ((0.05, 0, 1.2), 0.21), ((0, 0, 1.9), 0.2)])
    for a in (0.3, 2.3, 4.2):  # root flares
        chain(m, [((0, 0, 0.25), 0.2), ((math.cos(a) * 0.45, math.sin(a) * 0.45, 0.03), 0.1)])
    trunk = to_mesh(m)
    paint(trunk, lambda p, n: vary((0.63, 0.45, 0.33), p, 0.12, 1.0) + (1.0,))
    material(trunk, "Scenery")
    parent_keep(trunk, root)

    c = meta_object("Canopy", resolution=0.09)
    center = Vector((0, 0, 2.55))
    ellipsoid(c, center, (1.15, 1.0, 0.95))
    for i in range(16):
        a = rnd.uniform(0, math.tau)
        el = rnd.uniform(-0.4, 0.9)
        d = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el) * 0.85, math.sin(el) * 0.85))
        ball(c, center + d * rnd.uniform(0.75, 0.95), rnd.uniform(0.38, 0.55))
    canopy = to_mesh(c)
    paint(canopy, canopy_color((0.40, 0.80, 0.46), (0.20, 0.55, 0.33), 1.6, 3.6))
    material(canopy, "Scenery")
    parent_keep(canopy, root)
    fruit_spots(canopy, root, 5, center, 1.4, seed)
    export(root, name + ".glb")


def build_bush(name, seed, leaf_top, leaf_bottom):
    clear_scene()
    rnd = random.Random(seed)
    root = empty("Bush", (0, 0, 0))
    c = meta_object("Leaves", resolution=0.06)
    center = Vector((0, 0, 0.45))
    ellipsoid(c, center, (0.85, 0.6, 0.45))
    for i in range(10):
        a = rnd.uniform(0, math.tau)
        el = rnd.uniform(0.0, 0.9)
        d = Vector((math.cos(a) * math.cos(el) * 0.9, math.sin(a) * math.cos(el) * 0.6, math.sin(el) * 0.55))
        ball(c, center + d, rnd.uniform(0.24, 0.36))
    leaves = to_mesh(c)
    paint(leaves, canopy_color(leaf_top, leaf_bottom, 0.0, 1.0))
    material(leaves, "Scenery")
    parent_keep(leaves, root)
    fruit_spots(leaves, root, 3, center + Vector((0, 0, 0.15)), 0.9, seed)
    export(root, name + ".glb")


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
        ellipsoid(rim, (math.cos(a) * rx, math.sin(a) * ry, 0.02),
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
        v.co.z = 0.04
    water = bm_object("Water", bm, smooth=False)
    paint(water, solid((0.45, 0.75, 0.95)))
    material(water, "Water")
    parent_keep(water, root)
    export(root, "pond.glb")


def build_fence():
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
    # The foot of the cliffs, from the front left round the back to the front right.
    "cliff": [(-16, 14), (-16, -3), (-14.8, -9.5), (-11, -12.8), (-5, -13.6), (1, -13.2),
              (5.5, -13.8), (9, -13.4), (13, -12), (15.6, -8), (16.4, -2), (16.4, 14)],
    "cliff_height": 9.5,
    # Where dinos may walk (a bit in from the cliffs; water is left out
    # separately). The strip in front of the river's bend is left out, so a
    # straight walk on the main lawn never has to cross the river.
    "roam": [(-14.6, 7.5), (-14.6, -3), (-13.6, -8.6), (-10.4, -11.4), (-5, -12.2), (1, -11.9),
             (5.5, -12.4), (12.2, -10.8), (14.4, -7.6), (15.1, -2), (15.1, 4.6), (11.0, 4.6),
             (8.6, 3.5), (6.5, 3.8), (6.5, 7.5)],
    "river": [(8.8, -12.6), (8.6, -9.8), (7.8, -6.5), (7.1, -3.0), (7.0, -0.5), (7.6, 2.4),
              (9.4, 4.6), (12.4, 5.7), (18.5, 6.0)],
    "river_half": 1.1,          # half the river's width
    "pool": [8.8, -11.0, 2.0],  # the plunge pool under the big waterfall: x, z, radius
    "creek": [(-5.6, -14.2), (-5.5, -11.4), (-5.4, -9.4)],
    "creek_half": 0.45,
    "falls": [{"x": 8.9, "width": 2.2, "into": [8.9, -11.4]},
              {"x": -5.6, "width": 1.0, "into": [-5.6, -12.6]}],
    "water_y": -0.28,           # the river's surface
    "bridge": {"x": 7.0, "z": -0.5, "half_length": 1.78, "rise": 0.2},
    "cave_z": 6.0,
}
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
    d = path_dist(p, L["river"]) - L["river_half"]
    px, pz, pr = L["pool"]
    d = min(d, (p - Vector((px, pz))).length - pr)
    d = min(d, path_dist(p, L["creek"]) - L["creek_half"])
    return d


def noise2(x, z, seed=0.0):
    return (math.sin(x * 0.9 + seed) * math.cos(z * 0.7 - seed * 1.3) +
            0.5 * math.sin(x * 2.3 - z * 1.9 + seed * 2.1) +
            0.25 * math.sin(x * 5.1 + z * 4.7 + seed)) / 1.75


def g2b(x, y, z):
    return Vector((x, -z, y))


def ground_height(x, z):
    d = water_dist(x, z)
    if d >= BANK:
        return 0.0
    if d <= 0:
        return BED + 0.04 * noise2(x * 3, z * 3)
    t = d / BANK
    return BED * (1 - t * t * (3 - 2 * t))


def build_ground():
    bm = bmesh.new()
    x0, x1, z0, z1, step = -22.0, 22.0, -16.0, 30.0, 0.35
    nx, nz = int((x1 - x0) / step) + 1, int((z1 - z0) / step) + 1
    grid = []
    for j in range(nz):
        row = []
        for i in range(nx):
            x, z = x0 + i * step, z0 + j * step
            row.append(bm.verts.new(g2b(x, ground_height(x, z), z)))
        grid.append(row)
    for j in range(nz - 1):
        for i in range(nx - 1):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    ground = bm_object("Ground", bm)
    cliff = [Vector(c) for c in LAYOUT["cliff"]]

    def color(p, n):
        x, z = p.x, -p.y
        d = water_dist(x, z)
        grass = (0.56, 0.83, 0.49)
        # Gentle, broad shading only: darker or hard-edged patches read
        # as shadows that came loose from things.
        patch = noise2(x * 0.18, z * 0.18, 3.0)
        c = tuple(g * (1.0 + 0.035 * max(patch, 0.0)) for g in grass)
        # Darker, lusher grass at the foot of the cliffs.
        near = path_dist(Vector((x, z)), cliff)
        if near < 2.5:
            k = 1 - near / 2.5
            c = tuple(a * (1 - 0.25 * k) for a in c)
        if d < BANK * 0.95:
            sand = (0.86, 0.78, 0.60)
            if d < 0.05:
                sand = (0.55, 0.62, 0.66)   # pebbly river bed
            k = min(1.0, (BANK * 0.95 - d) / 0.25)
            c = tuple(a + (b - a) * k for a, b in zip(c, sand))
        return c + (1.0,)

    paint(ground, color)
    material(ground, "Scenery")
    return ground


def cliff_height(s, x, z):
    """The cliff's height along it: rolling, a dip where each waterfall pours."""
    h = LAYOUT["cliff_height"] + 1.2 * math.sin(s * 0.21) + 0.6 * math.sin(s * 0.57 + 1.0)
    for f in LAYOUT["falls"]:
        if z < -10 and abs(x - f["x"]) < f["width"] * 0.9:
            h -= 0.6
    return h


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


ROCK_BANDS = [(0.86, 0.72, 0.55), (0.80, 0.64, 0.49), (0.90, 0.78, 0.60), (0.76, 0.60, 0.47)]
BAND = 1.25      # strata height


def build_cliffs():
    rnd = random.Random(21)
    band_push = [rnd.uniform(0.0, 0.55) for _ in range(20)]
    samples = cliff_samples()
    bm = bmesh.new()
    cave_layer_bm = bm.verts.layers.float.new("cave")
    cols = []
    tops = []
    cave_z = LAYOUT["cave_z"]
    half = LAYOUT["river_half"] + 0.4
    for s, p, n in samples:
        H = cliff_height(s, p.x, p.y)
        col = []
        rows = int((H + 0.6) / 0.25) + 1
        for r in range(rows + 1):
            y = -0.6 + (H + 0.6) * r / rows
            b = int(max(0.0, y) / BAND)
            f = (max(0.0, y) % BAND) / BAND
            # Each stratum sticks out its own amount, rounded at its top edge.
            push = band_push[b % 20] * (1 - max(0.0, f - 0.8) * 3) + 0.25 * noise2(s * 0.6, y * 0.8, 5.0)
            push += 0.35 * noise2(s * 0.25, 0.0, 9.0)
            # The river's cave: a dark round-topped hole pushed back into the wall.
            cave = 0.0
            if p.x > 15 and abs(p.y - cave_z) < half:
                arch = 1.9 * math.sqrt(max(0.0, 1 - ((p.y - cave_z) / half) ** 2))
                if y < arch:
                    cave = 1.0
            q = p + n * push - n * (1.6 * cave)
            v = bm.verts.new(g2b(q.x, y, q.y))
            v[cave_layer_bm] = cave
            col.append(v)
        cols.append(col)
        tops.append((col[-1], p, n, H))
    for a, b in zip(cols, cols[1:]):
        for r in range(min(len(a), len(b)) - 1):
            bm.faces.new((a[r], b[r], b[r + 1], a[r + 1]))
    cliffs = bm_object("Cliffs", bm)
    cave_layer = cliffs.data.attributes.get("cave")

    def color(p, nn):
        y = p.z
        b = int(max(0.0, y) / BAND)
        f = (max(0.0, y) % BAND) / BAND
        c = ROCK_BANDS[b % len(ROCK_BANDS)]
        if f < 0.1:            # a darker crease under each stratum
            c = tuple(x * 0.82 for x in c)
        c = vary(c, p, 0.06, 1.0)
        return c + (1.0,)

    paint(cliffs, color)
    # Darken the cave and grow grass on the topmost rows.
    col_attr = cliffs.data.color_attributes["Col"]
    for v in cliffs.data.vertices:
        if cave_layer and cave_layer.data[v.index].value > 0.5:
            col_attr.data[v.index].color = (0.10, 0.12, 0.16, 1.0)
    material(cliffs, "Scenery")

    # The grassy plateau on top, reaching far back.
    bm = bmesh.new()
    rings = []
    for top, p, n, H in tops:
        ring = []
        for d, lift in ((-0.25, -0.15), (0.0, 0.0), (0.8, 0.12), (3.0, 0.25), (9.0, 0.4), (30.0, 0.8)):
            q = p - n * d
            ring.append(bm.verts.new(g2b(q.x, H + lift + (0.3 * noise2(q.x * 0.3, q.y * 0.3) if d > 2 else 0), q.y)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for r in range(len(a) - 1):
            bm.faces.new((a[r], a[r + 1], b[r + 1], b[r]))
    top = bm_object("CliffTop", bm)
    paint(top, lambda p, n: vary((0.50, 0.78, 0.45), p, 0.08, 2.0) + (1.0,))
    material(top, "Scenery")
    return [cliffs, top]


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


def build_waterfall(name, f, H):
    """A curtain of water from the cliff's lip down into the water below."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    x, w = f["x"], f["width"]
    tz = f["into"][1]
    # Find the lip: the cliff's foot behind the landing spot.
    lip_z = min(LAYOUT["cliff"], key=lambda c: abs(c[0] - x) if c[1] < -10 else 99)[1] - 0.4
    lip_z = max(lip_z, tz - 2.6)
    rows = []
    n = 24
    for i in range(n + 1):
        t = i / n
        y = (H - 0.6) * (1 - t) + LAYOUT["water_y"] * t
        z = lip_z + 0.9 * math.sin(min(1.0, t * 3) * math.pi / 2) + (tz - lip_z - 0.9) * t * t
        spread = w * 0.5 * (1 + 0.25 * t)
        rows.append([bm.verts.new(g2b(x + k * spread, y, z)) for k in (-1, 1)])
    for i in range(n):
        f2 = bm.faces.new((rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]))
        for loop, (u, v) in zip(f2.loops, ((0, i / n), (1, i / n), (1, (i + 1) / n), (0, (i + 1) / n))):
            loop[uv].uv = (u, v)
    obj = bm_object(name, bm)
    paint(obj, solid((0.8, 0.9, 1.0)))
    material(obj, "Water")
    # The stream on the plateau that feeds it.
    stream = ribbon(name + "_Stream", [(x, lip_z - 9), (x, lip_z - 0.2)], [w * 0.45, w * 0.5], [H - 0.45, H - 0.55], uv_len=4.0)
    return [obj, stream]


def build_terrain():
    clear_scene()
    root = empty("Terrain", (0, 0, 0))
    parts = [build_ground()]
    parts += build_cliffs()
    L = LAYOUT
    wy = L["water_y"]
    river = resample(L["river"])
    parts.append(ribbon("Water_River", river, [L["river_half"] + 0.35] * len(river), [wy] * len(river), uv_len=4.0))
    creek = resample(L["creek"], 0.3)
    parts.append(ribbon("Water_Creek", creek, [L["creek_half"] + 0.25] * len(creek), [-0.06] * len(creek), uv_len=2.0))
    # The plunge pool: a round water disc.
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=40, radius=L["pool"][2] + 0.35)
    for v in bm.verts:
        v.co = g2b(v.co.x + L["pool"][0], wy + 0.005, -v.co.y + L["pool"][1])
    pool = bm_object("Water_Pool", bm, smooth=False)
    material(pool, "Water")
    parts.append(pool)
    samples = cliff_samples()
    for i, f in enumerate(L["falls"]):
        s, p, n = min(samples, key=lambda q: (q[1] - Vector((f["x"], -14))).length)
        parts += build_waterfall("Waterfall_%d" % i, f, cliff_height(s, p.x, p.y))
    for p in parts:
        parent_keep(p, root)
    export(root, "terrain.glb")
    with open(os.path.join(OUT, "garden_layout.json"), "w") as fh:
        json.dump(LAYOUT, fh, indent=1)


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


def build_lantern():
    clear_scene()
    root = empty("Decor", (0, 0, 0))
    m = meta_object("Post", resolution=0.02)
    chain(m, [((0, 0, 0), 0.06), ((0, 0, 1.25), 0.05)])
    chain(m, [((0, 0, 1.2), 0.035), ((0.3, 0, 1.25), 0.03)])
    post = to_mesh(m)
    paint(post, lambda p, n: vary((0.62, 0.44, 0.30), p, 0.1) + (1.0,))
    material(post, "Scenery")
    parent_keep(post, root)
    lm = meta_object("Glow_Lantern", resolution=0.015)
    ellipsoid(lm, (0.3, 0, 1.0), (0.13, 0.13, 0.16))
    lan = to_mesh(lm)
    paint(lan, solid((1.0, 0.86, 0.55)))
    material(lan, "Scenery")
    parent_keep(lan, root)
    export(root, "lantern.glb")


def build_nest():
    """A cozy straw nest with a soft cushion: sleepy dinos nap here."""
    clear_scene()
    root = empty("Decor", (0, 0, 0))
    m = meta_object("Nest", resolution=0.035)
    for i in range(22):
        a = i / 22 * math.tau
        ellipsoid(m, (math.cos(a) * 0.75, math.sin(a) * 0.62, 0.14), (0.22, 0.22, 0.15))
    nest = to_mesh(m)
    paint(nest, lambda p, n: vary((0.86, 0.72, 0.44), p, 0.15, 6.0) + (1.0,))
    material(nest, "Scenery")
    parent_keep(nest, root)
    c = meta_object("Cushion", resolution=0.03)
    ellipsoid(c, (0, 0, 0.1), (0.62, 0.5, 0.1))
    cushion = to_mesh(c)
    paint(cushion, lambda p, n: vary((0.97, 0.75, 0.80), p, 0.05) + (1.0,))
    material(cushion, "Scenery")
    parent_keep(cushion, root)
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


def main():
    os.makedirs(OUT, exist_ok=True)
    if "--baby-only" in sys.argv:
        build_baby()
        return
    build_dino("blob")
    build_dino("triceratops")
    build_baby()
    build_egg()
    build_fruit("heart", "heart")
    if "--dinos-only" in sys.argv:
        return
    build_terrain()
    build_flowers()
    build_rock()
    build_lantern()
    build_nest()
    if "--land-only" in sys.argv:
        return
    build_tree("apple_tree", 3)
    build_tree("peach_tree", 11)
    build_bush("blueberry_bush", 5, (0.33, 0.70, 0.42), (0.17, 0.47, 0.30))
    build_bush("raspberry_bush", 9, (0.38, 0.74, 0.40), (0.20, 0.50, 0.28))
    for kind in ("blueberry", "raspberry"):   # apples and peaches: the owner's models (import_models.py)
        build_fruit(kind, kind)
    build_pond()
    build_fence()


main()
