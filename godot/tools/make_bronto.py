"""Builds the enormous bronto under Dino Storage (models/bronto.glb), who lifts
dinos back up to the garden with a square of the garage floor taped to its
head (scripts/bronto.gd, Tune.LIFT). After the owner's 2D bronto (the reference
dino in the accessories PSD): round head, long soft snout, a row of darker
bumps down the back, a pale throat and speckles. Only ever a big head and a
ridiculously long neck (the owner: the body is never shown). The lid's top is
at z = 0 (the lid itself is made in the game). With Blender:

    blender -b --factory-startup --python godot/tools/make_bronto.py

then `godot --headless --path godot --import`. Uses make_models.py's helpers."""
import os, sys
TOOL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_models.py")
src = open(TOOL, encoding="utf-8").read().rstrip()
assert src.endswith("main()")
__file__ = TOOL
exec(compile(src[:-len("main()")], TOOL, "exec"))

LID = 2.9          # the square of floor
UNDER = 0.172      # how thick it is (bronto.gd)
LONG = 19.0        # how far down the neck goes
NECK = 0.56        # how thick to build it (it comes out about 0.75)
HEAD_Z, BEND_Z = -2.5, -4.7   # it bows by bending between these, everything above going along stiffly…
BOWS = {"bow1": 0.45, "bow2": 0.9}   # …this far (radians), as shape keys. All in Tune.LIFT too
clear_scene()
root = empty("Bronto", (0, 0, 0))

# Head and neck.
m = meta_object("Body", resolution=0.08)
ellipsoid(m, (0, -0.04, -1.12), (1.06, 1.03, 1.0))
ellipsoid(m, (0, -0.52, -1.38), (0.95, 0.82, 0.76))
ellipsoid(m, (0, -0.94, -1.56), (0.78, 0.62, 0.58))    # the snout, sloping down
ellipsoid(m, (0, 0.02, -1.85), (0.76, 0.76, 0.7))
z = -2.1
while z > -LONG:   # straight down from the middle of the lid, so it always comes up the middle of a hole
    ellipsoid(m, (0, 0, z), (NECK * 1.1, NECK * 1.1, 0.6))
    z -= 0.3
body = to_mesh(m)
bpy.context.view_layer.update()

spots = []
marks = [(-0.22, -1.55, 0.13), (-0.04, -1.36, 0.075), (0.1, -2.75, 0.14), (-0.15, -3.05, 0.08), (0.28, -3.3, 0.09)]
rnd = random.Random(4)
q = -4.3
while q > -LONG + 1:
    marks.append((rnd.uniform(-0.25, 0.4), q, rnd.uniform(0.07, 0.15)))
    q -= rnd.uniform(0.35, 0.95)
for y, zz, r in marks:
    for s in (-1, 1):
        zq = zz + (0.17 if s > 0 else 0)
        hit, _n = surface_point(body, (s * 3, y, zq), (0, y, zq))
        if hit:
            spots.append((hit, r))


def skin(p, n):
    pale = 0.0
    if p.z < -1.85 and n.y < -0.1:   # a pale throat, widening down the neck
        pale = max(0.0, min(1.0, 0.5 + 5.0 * min(0.27 + 0.05 * min(3.0, -1.85 - p.z) - abs(p.x), -1.9 - p.z)))
    speck = max(max(0.0, min(1.0, 0.5 + 6.0 * (r - (p - c).length))) for c, r in spots)
    return (pale, speck, 0.0, 1.0)


paint(body, skin)
material(body, "Skin")
parts = [body]

# Eyes: the same teardrops as every dino's, set wide.
for side, s in (("L", -1), ("R", 1)):
    hit, normal = surface_point(body, (s * 2.4, -1.9, -1.10), (0, -0.32, -1.30))
    e = meta_object("Eye" + side, location=hit, resolution=0.03)
    ellipsoid(e, (0, 0, -0.03), (0.075, 0.125, 0.18))
    ball(e, (0, 0, 0.15), 0.065)
    eye = to_mesh(e)
    eye.rotation_mode = "QUATERNION"
    eye.rotation_quaternion = Vector((s, 0, 0)).rotation_difference(normal)
    eye.location = hit - normal * 0.02
    paint(eye, solid((0, 0, 0)))
    material(eye, "Eye")
    parts.append(eye)

# The darker bumps, from the back of the head down the neck.
m = meta_object("Ridge", resolution=0.065)
down = -0.55
while down > -LONG + 1:
    hit, normal = surface_point(body, (0, 4.0, down), (0, 0, down))
    big = 0.32 if down < -1.5 else 0.25
    ellipsoid(m, tuple(hit + normal * 0.02), (0.11, 0.21, big))
    down -= big * 2.15
ridge = to_mesh(m)
paint(ridge, solid((0, 0, 0)))
material(ridge, "Skin")
parts.append(ridge)


# Packing tape from under the lid down onto the head.
def tape(name, path, half):
    bm = bmesh.new()
    rows = []
    P = [Vector(p) for p, _n in path]
    for i, (p, n) in enumerate(path):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        n = Vector(n).normalized()
        w = d.cross(n).normalized()
        jag = 0.05 if i in (0, len(path) - 1) else 0.0   # (torn ends)
        rows.append([[bm.verts.new(P[i] + w * half * u + d * jag * (1 if k % 2 else -1) + n * h) for k, u in enumerate((-1, -0.6, -0.2, 0.2, 0.6, 1))] for h in (0.012, 0.045)])
    for a, b in zip(rows, rows[1:]):
        for k in range(5):
            bm.faces.new((a[1][k], a[1][k + 1], b[1][k + 1], b[1][k]))
            bm.faces.new((a[0][k + 1], a[0][k], b[0][k], b[0][k + 1]))
        for k in (0, 5):
            bm.faces.new((a[0][k], a[1][k], b[1][k], b[0][k]))
    for r in (rows[0], rows[-1]):
        for k in range(5):
            bm.faces.new((r[0][k], r[0][k + 1], r[1][k + 1], r[1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm, smooth=False)
    paint(o, solid((0, 0, 0)))
    material(o, "Skin")
    parts.append(o)


def strip(name, side, across, low, half):
    """From the underside of the lid down onto the head, so none of it shows
    on the parking bay (the owner's wish). side: which way it's on (x, y);
    across: how far to the side of that."""
    out = Vector((side[0], side[1], 0))
    along = Vector((-side[1], side[0], 0))

    def on_head(z):
        start = out * 4 + along * across + Vector((0, 0, z))
        return surface_point(body, tuple(start), tuple(along * across * 0.8 + Vector((0, 0, z - 0.1))))

    under = -UNDER - 0.012
    r = on_head(-0.3)[0].dot(out)
    path = [(out * (r + d) + along * across + Vector((0, 0, under)), (0, 0, -1)) for d in (0.42, 0.24, 0.08)]
    for i in range(8):
        hit, n = on_head(-0.32 - (low - 0.32) * i / 7)
        if hit:
            path.append((hit + n * 0.01, n))
    tape(name, path, half)


strip("Tape1", (0, -1), 0.28, 1.02, 0.17)
strip("Tape2", (0, -1), -0.42, 0.92, 0.15)
strip("Tape3", (1, 0), -0.15, 1.15, 0.17)
strip("Tape4", (-1, 0), 0.10, 1.10, 0.17)
strip("Tape5", (0, 1), 0.1, 1.0, 0.17)
for p in parts:
    parent_keep(p, root)


def bowed(p, angle):
    """Where a point of the straight model goes when it bows forward (-y)."""
    if p.z <= BEND_Z:
        return p
    long = HEAD_Z - BEND_Z
    a = angle * min(1.0, (p.z - BEND_Z) / long)
    r = long / angle
    up = Vector((0, -math.sin(a), math.cos(a)))
    return Vector((p.x, -r * (1 - math.cos(a)), BEND_Z + r * math.sin(a))) + Vector((0, math.cos(a), math.sin(a))) * p.y + up * max(0.0, p.z - HEAD_Z)


for o in (body, ridge):
    o.shape_key_add(name="Basis", from_mix=False)
    M, back = o.matrix_world.copy(), o.matrix_world.inverted()
    for name, angle in BOWS.items():
        key = o.shape_key_add(name=name, from_mix=False)
        for i, v in enumerate(o.data.shape_keys.key_blocks["Basis"].data):
            key.data[i].co = back @ bowed(M @ v.co, angle)
    print(o.name, len(o.data.vertices), "points")
export(root, "bronto.glb")

