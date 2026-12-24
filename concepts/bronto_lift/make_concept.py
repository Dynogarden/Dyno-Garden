"""Concept only (not in the game): the enormous bronto under Dino Storage who
lifts dinos back up to the garden, a square of the garage floor taped to its
head. After the owner's 2D bronto (the reference dino in the accessories PSD):
round head, long soft snout, a row of darker bumps down the back, a pale
throat and speckles. Only ever a big head and a ridiculously long neck (the
owner: the body is never shown). The lid's top is at z = 0.
Run: blender -b --factory-startup --python concepts/bronto_lift/make_concept.py"""
import os
MINE = os.path.dirname(os.path.abspath(__file__))
_tool = os.path.join(MINE, "..", "..", "godot", "tools", "make_models.py")
_src = open(_tool, encoding="utf-8").read()
__file__ = os.path.abspath(_tool)
exec(compile(_src[:_src.rindex("\nmain()")], _tool, "exec"))
OUT = os.path.join(MINE, "models")
os.makedirs(OUT, exist_ok=True)

LID = 2.9          # the square of floor
LONG = 27.0        # how far down the neck goes
clear_scene()
root = empty("Bronto", (0, 0, 0))

# Head and neck.
m = meta_object("Body", resolution=0.08)
ellipsoid(m, (0, 0.22, -1.12), (1.06, 1.05, 1.0))
ellipsoid(m, (0, -0.35, -1.38), (0.96, 0.85, 0.78))
ellipsoid(m, (0, -0.86, -1.58), (0.80, 0.68, 0.62))    # the snout, sloping down
ellipsoid(m, (0, 0.42, -1.75), (0.80, 0.78, 0.8))
z = -1.9
while z > -LONG:
    t = min(1.0, (-1.9 - z) / 5.0)
    r = 0.80 + 0.26 * t
    ellipsoid(m, (0, 0.50, z), (r, r * 0.96, 0.6))
    z -= 0.3
body = to_mesh(m)
bpy.context.view_layer.update()

spots = []
marks = [(-0.02, -1.55, 0.13), (0.16, -1.36, 0.075), (0.45, -2.75, 0.16), (0.20, -3.05, 0.085), (0.75, -3.25, 0.10)]
rnd = random.Random(4)
q = -4.3
while q > -LONG + 1:
    marks.append((rnd.uniform(0.1, 0.9), q, rnd.uniform(0.08, 0.18)))
    q -= rnd.uniform(0.35, 0.95)
for y, zz, r in marks:
    for s in (-1, 1):
        zq = zz + (0.17 if s > 0 else 0)
        hit, _n = surface_point(body, (s * 3, y, zq), (0, y, zq))
        if hit:
            spots.append((hit, r))


def skin(p, n):
    pale = 0.0
    if p.z < -1.95 and n.y < -0.1:   # a pale throat, widening down the neck
        pale = max(0.0, min(1.0, 0.5 + 5.0 * min(0.30 + 0.08 * min(3.0, -1.95 - p.z) - abs(p.x), -1.98 - p.z)))
    speck = max(max(0.0, min(1.0, 0.5 + 6.0 * (r - (p - c).length))) for c, r in spots)
    return (pale, speck, 0.0, 1.0)


paint(body, skin)
material(body, "Skin")
parts = [body]

# Eyes: the same teardrops as every dino's, set wide.
for side, s in (("L", -1), ("R", 1)):
    hit, normal = surface_point(body, (s * 2.4, -1.75, -1.10), (0, -0.15, -1.30))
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
    hit, normal = surface_point(body, (0, 4.0, down), (0, 0.3, down))
    big = 0.32 if down < -1.5 else 0.25
    ellipsoid(m, tuple(hit + normal * 0.02), (0.13, 0.26, big))
    down -= big * 2.15
ridge = to_mesh(m)
paint(ridge, solid((0, 0, 0)))
material(ridge, "Skin")
parts.append(ridge)


# Packing tape from the lid down onto the head.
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
    """side: which edge of the lid (x, y); across: where along that edge."""
    out = Vector((side[0], side[1], 0))
    along = Vector((-side[1], side[0], 0))
    e = LID / 2
    edge = out * e + along * across
    path = [(edge - out * 0.62, (0, 0, 1)), (edge - out * 0.3, (0, 0, 1)), (edge - out * 0.02, (0, 0, 1)),
            (edge + out * 0.03 + Vector((0, 0, -0.04)), out), (edge + out * 0.03 + Vector((0, 0, -0.15)), out)]
    for i in range(7):
        zz = -0.42 - (low - 0.42) * i / 6
        start = Vector((edge.x, edge.y, zz)) + out * 2
        hit, n = surface_point(body, tuple(start), (along.x * across * 0.8, along.y * across * 0.8 + 0.1, zz - 0.15))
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
export(root, "bronto_lift.glb")
