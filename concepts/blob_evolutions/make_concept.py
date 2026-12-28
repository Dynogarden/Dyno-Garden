"""Concept only: second evolutions for the grown blob. Each is today's grown blob ("Big kid", draft I
of concepts/blob_first_design) with some of its numbers changed: the same round face, petal wings and
tail ball. Each gets one soft new thing on its head, and its freckles and tail ball change to go with it.
blender -b --factory-startup --python-exit-code 1 --python concepts/blob_evolutions/make_concept.py -- [today swim fly run power swim_spino ...]
The second round (names with a _) leans on prehistoric creatures instead, two takes for each stat but Power.
Models go in models/ (not in git); show_concept.gd takes the pictures."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_base = os.path.join(HERE, "..", "blob_growing_up", "make_concept.py")
_text = open(_base, encoding="utf-8").read()
__file__ = os.path.abspath(_base)
exec(compile(_text[:_text.index("\nDRAFTS = {")] + _text[_text.index("\nHEAD0 = "):_text.index("\ndef build(key)")], _base, "exec"))
OUT = os.path.join(HERE, "models")
os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, os.path.dirname(_tool))
import accents
import numpy as np

# In m, Blender's way up (z up, facing -y), like the other blob drafts.
TODAY = {
    "head": ((-0.03, 0.055), 1.08),
    "body": [((0, 0.105, 0.515), (0.285, 0.36, 0.243)), ((0, 0.235, 0.565), (0.247, 0.24, 0.225)), ((0, -0.14, 0.61), (0.205, 0.23, 0.21)), ((0, -0.31, 0.52), (0.197, 0.213, 0.25)),
             ((0, -0.365, 0.72), (0.172, 0.205, 0.17)), ((0, -0.40, 0.88), (0.162, 0.205, 0.165))],
    "legs": ((0.205, -0.205), (0.22, 0.305)), "hip": 0.315, "leg": (0.146, 0.114, 0.128), "haunch": ((0.133, 0.153, 0.17), (0.15, 0.19, 0.195)),
    "tail": ((0, 0.395, 0.55), (0, 0.885, 0.81), (0, 0.05, -0.11), (0.185, 0.135, 0.093, 0.060, 0.038)), "ball": 0.113,
    "chest": (0.475, 0.41, 0.150), "shoulder": (-0.06, 0.74), "lift": 0.0,   # lift: everything but the legs this much higher
    # freckles on its back: x, y, how wide, how long
    "freckles": ((0.000, 0.05, 0.056, 0.056), (0.135, 0.12, 0.048, 0.048), (-0.125, 0.16, 0.054, 0.054), (0.020, 0.25, 0.046, 0.046),
                 (-0.240, 0.06, 0.034, 0.034), (0.245, 0.03, 0.036, 0.036), (0.170, 0.25, 0.032, 0.032)),
    "sides": (),   # the same on its flanks, in the accent color: y, z, how long, how high
    "wing": 1.0, "lean": 0.0,
}
KINDS = {
    "today": {},
    # An axolotl: frilly gills, a tall fin along its tail, webbed feet; low and round.
    "swim": {"body": [((0, 0.115, 0.50), (0.305, 0.39, 0.238)), ((0, 0.25, 0.55), (0.262, 0.26, 0.218)), ((0, -0.14, 0.60), (0.212, 0.23, 0.21)), ((0, -0.31, 0.52), (0.20, 0.213, 0.25)),
                      ((0, -0.365, 0.72), (0.174, 0.205, 0.17)), ((0, -0.40, 0.88), (0.162, 0.205, 0.165))],
             "tail": ((0, 0.42, 0.53), (0, 1.07, 0.70), (0, 0.02, -0.075), (0.195, 0.145, 0.10, 0.064, 0.040)), "ball": 0.100, "web": 0.075,
             "freckles": (), "sides": ((0.00, 0.640, 0.030, 0.030), (0.105, 0.655, 0.040, 0.040), (0.225, 0.650, 0.035, 0.035), (0.330, 0.635, 0.027, 0.027))},
    # A moth: feathery antennae, two pairs of wings, a cloud for a tail ball; small and light.
    "fly": {"body": [((0, 0.095, 0.525), (0.250, 0.325, 0.215)), ((0, 0.215, 0.57), (0.222, 0.215, 0.205)), ((0, -0.14, 0.61), (0.197, 0.225, 0.205)), ((0, -0.31, 0.53), (0.197, 0.213, 0.245)),
                     ((0, -0.365, 0.72), (0.170, 0.205, 0.17)), ((0, -0.40, 0.88), (0.162, 0.205, 0.165))], "lift": 0.03,
            "leg": (0.130, 0.098, 0.116), "haunch": ((0.120, 0.14, 0.165), (0.135, 0.17, 0.185)), "legs": ((0.190, -0.205), (0.20, 0.285)),
            "tail": ((0, 0.36, 0.57), (0, 0.76, 0.93), (0, 0.06, -0.09), (0.160, 0.112, 0.074, 0.050, 0.036)), "ball": 0.135, "puff": True,
            "wing": 1.75, "lean": -6.0, "hind": (0.075, 0.70, 1.35, 44.0),
            "freckles": ((0.000, 0.10, 0.045, 0.045), (0.105, 0.17, 0.034, 0.034), (-0.105, 0.17, 0.034, 0.034), (0.000, 0.25, 0.036, 0.036))},
    # A hare: long ears blown back, lean with strong haunches, streaks for freckles.
    "run": {"body": [((0, 0.10, 0.550), (0.205, 0.385, 0.172)), ((0, 0.26, 0.575), (0.215, 0.215, 0.205)), ((0, -0.15, 0.60), (0.198, 0.23, 0.215)), ((0, -0.31, 0.53), (0.190, 0.210, 0.245)),
                     ((0, -0.365, 0.72), (0.168, 0.205, 0.17)), ((0, -0.40, 0.88), (0.160, 0.205, 0.165))], "lift": 0.105,
            "leg": (0.124, 0.078, 0.108), "haunch": ((0.116, 0.145, 0.185), (0.155, 0.225, 0.225)), "legs": ((0.180, -0.215), (0.205, 0.315)),
            "tail": ((0, 0.40, 0.57), (0, 1.00, 0.80), (0, 0.02, -0.07), (0.160, 0.112, 0.076, 0.052, 0.040)), "ball": 0.105, "stream": 1.75,
            "ears": True,
            "freckles": (), "sides": ((0.175, 0.655, 0.150, 0.026), (0.235, 0.575, 0.165, 0.028), (0.215, 0.490, 0.125, 0.025))},
    # An ankylosaur: rounded armor down its back, blunt horns at the corners of its head, a club for a tail.
    "power": {"body": [((0, 0.105, 0.515), (0.355, 0.385, 0.275)), ((0, 0.245, 0.565), (0.305, 0.26, 0.255)), ((0, -0.14, 0.61), (0.262, 0.245, 0.225)), ((0, -0.31, 0.51), (0.255, 0.230, 0.265)),
                       ((0, -0.365, 0.72), (0.198, 0.215, 0.175)), ((0, -0.40, 0.88), (0.170, 0.205, 0.165))],
              "leg": (0.172, 0.146, 0.160), "haunch": ((0.160, 0.170, 0.18), (0.180, 0.20, 0.20)), "legs": ((0.255, -0.215), (0.265, 0.315)),
              "tail": ((0, 0.42, 0.55), (0, 0.99, 0.70), (0, 0.04, -0.10), (0.215, 0.155, 0.112, 0.082, 0.066)), "ball": 0.155, "club": True,
              "chest": (0.475, 0.41, 0.185), "corners": True, "freckles": (), "shoulder": (-0.07, 0.755),
              # armor: (round from straight up in degrees, y, radius, how high)
              "armor": ((0, 0.055, 0.135, 0.135), (0, 0.290, 0.145, 0.150), (43, 0.170, 0.118, 0.140), (-43, 0.170, 0.118, 0.140), (43, 0.395, 0.100, 0.120), (-43, 0.395, 0.100, 0.120),
                        (80, 0.030, 0.092, 0.165), (-80, 0.030, 0.092, 0.165), (80, 0.255, 0.098, 0.175), (-80, 0.255, 0.098, 0.175)),
              "tail_armor": ((0.25, 0.110), (0.51, 0.092), (0.75, 0.070))},
}
KINDS.update({
    # A spinosaur: one big round sail on its back, a paddle of a tail, webbed feet.
    "swim_spino": dict(KINDS["swim"], sail=(0.56, 0.17, 6)),
    # The same with a lower sail and the axolotl's gills.
    "swim_gills": dict(KINDS["swim"], sail=(0.36, 0.17, 6), gills=0.82),
    # A pteranodon: a long crest off the back of its head, long wings with colored tips, a kite for a tail ball.
    "fly_ptera": dict(KINDS["fly"], hind=None, puff=False, wing=1.9, kite=True, ball=0.125, tail=((0, 0.36, 0.57), (0, 0.86, 0.80), (0, 0.04, -0.08), (0.155, 0.108, 0.072, 0.050, 0.036)), wing_tips=True,
                      crest=[(((0, -0.44, 1.27), (0, -0.22, 1.46), (0, 0.05, 1.62), (0, 0.32, 1.72), (0, 0.50, 1.755)), (0.150, 0.125, 0.092, 0.058, 0.030), 0.050)]),
    # A microraptor: four wings, two slim plumes, a fan of feathers for a tail ball.
    "fly_raptor": dict(KINDS["fly"], puff=False, wing=1.6, fan=True, ball=0.10, wing_tips=True, tail=((0, 0.38, 0.57), (0, 0.80, 0.80), (0, 0.04, -0.08), (0.165, 0.115, 0.076, 0.052, 0.040)),
                       plumes=((0.075, -0.30, 1.345), (0.120, -0.10, 1.440), (0.190, 0.12, 1.455), (0.285, 0.34, 1.400))),
    # A corythosaur: one round, thin crest like a helmet's.
    "run_cory": dict(KINDS["run"], ears=False, helmet=((0, -0.205, 1.400), (0.285, 0.300, 0.058), 20.0)),
    # A parasaurolophus: one long hollow crest curving back.
    "run_para": dict(KINDS["run"], ears=False,
                     crest=[(((0, -0.50, 1.28), (0, -0.28, 1.46), (0, -0.02, 1.575), (0, 0.24, 1.60), (0, 0.44, 1.56)), (0.105, 0.100, 0.092, 0.088, 0.090), 0.082)]),
})
# Crests for Fly and Run that can't be mixed up: Fly's can stand up as a sail, Run's curls down behind its head.
KINDS.update({
    "fly_sail": dict(KINDS["fly_ptera"], crest=None, head_sail=True),
    "run_low": dict(KINDS["run_para"], bands=True,
                    crest=[(((0, -0.48, 1.27), (0, -0.25, 1.44), (0, 0.04, 1.48), (0, 0.26, 1.35), (0, 0.30, 1.13)), (0.105, 0.108, 0.102, 0.098, 0.100), 0.092)]),
})


def ease(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def line_through(points, n=8):
    """A smooth curve through the points."""
    P = [Vector(p) for p in points]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [P[-2]]


def plume(name, line, face_to, stalk, lobes, wide, size, start=0.2):
    """A soft frond (gills, antennae): a curved stalk with round lobes down both sides, lying flat
    toward `face_to`. wide: how far out the lobes reach; size: their radius."""
    L = line_through(line)
    m = meta_object(name, location=L[0], resolution=0.011)
    n = len(L) - 1
    at = lambda t: L[min(n, int(t * n))].lerp(L[min(n, int(t * n) + 1)], t * n - int(t * n)) - L[0]
    for i in range(41):
        t = i / 40
        ball(m, at(t), stalk[0] + (stalk[1] - stalk[0]) * t)
    for i in range(lobes):
        t = start + (1 - start) * i / (lobes - 1)
        go = (at(min(1.0, t + 0.04)) - at(max(0.0, t - 0.04))).normalized()
        side = go.cross(Vector(face_to)).normalized()
        k = math.sin(math.pi * (0.18 + 0.72 * (i / (lobes - 1)))) ** 0.7
        if i == lobes - 1:
            ball(m, at(1.0) + go * size * 0.4, size * 0.85)
            continue
        for s in (-1, 1):
            for f in (0.55, 1.0):
                ball(m, at(t) + (side * s + go * 0.55).normalized() * wide * k * f, size * (0.55 + 0.45 * k) * (0.85 + 0.15 * f))
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Skin")
    end = (L[-1] - L[0]).length
    SHOW[name] = lambda p, a=L[0].copy(), e=end: ease((p - a).length / e, 0.08, 0.75)
    return o


def ears(m):
    """Long ears blown back, part of the head."""
    for s in (-1, 1):
        L = line_through([(s * x, y, z) for x, y, z in ((0.120, -0.33, 1.32), (0.165, -0.19, 1.475), (0.225, 0.00, 1.60), (0.285, 0.20, 1.685), (0.330, 0.39, 1.715))], 10)
        n = len(L) - 1
        for i, p in enumerate(L):
            t = i / n
            go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
            thin = Vector((s * 0.86, -0.22, 0.40))
            thin = (thin - go * thin.dot(go)).normalized()
            side = go.cross(thin).normalized()
            w = 0.052 + 0.118 * math.sin(math.pi * t ** 0.95) ** 1.1 - 0.030 * t
            oriented(m, p, (0.045, w, 0.040), (go, side, thin), stiffness=1.8)
            EARS.append((p.copy(), t, side, thin, w))


def crests(m, them):
    """Crests growing out of its head: a line of flattened balls (points, how tall at each, how thin)."""
    for points, tall, thin_ in them:
        L = line_through(points, 12)
        n = len(L) - 1
        out = Vector((points[-1][0] - points[0][0], 0, 0))
        for i, p in enumerate(L):
            t = i / n
            go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
            k = t * (len(tall) - 1)
            j = min(len(tall) - 2, int(k))
            w = tall[j] + (tall[j + 1] - tall[j]) * ease(k - j, 0, 1)
            thin = Vector((1, 0, 0))
            thin = (thin - go * thin.dot(go)).normalized()
            oriented(m, p, (0.045, w, min(w, thin_)), (go, go.cross(thin).normalized(), thin), stiffness=1.8)
            CREST.append((p.copy(), t, w))


def feather(bm, line, wide, thick, up):
    """One smooth leaf-shaped feather along a line."""
    L = line_through(line, 10)
    n, rings = len(L) - 1, []
    for i, p in enumerate(L):
        t = i / n
        go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
        side = go.cross(Vector(up)).normalized()
        k = max(0.02, math.sin(math.pi * (0.10 + 0.90 * t) ** 1.25) ** 0.62)
        rings.append([bm.verts.new(p + side * math.cos(a) * wide * k + side.cross(go) * math.sin(a) * thick * k) for a in (2 * math.pi * j / 14 for j in range(14))])
    made = [bm.faces.new((a[j], a[(j + 1) % 14], b[(j + 1) % 14], b[j])) for a, b in zip(rings, rings[1:]) for j in range(14)]
    made += [bm.faces.new(rings[0]), bm.faces.new(rings[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=made)


def corners(m):
    """Blunt horns at the back corners of its head."""
    for s in (-1, 1):
        for base, tip, r in (((0.235, -0.25, 1.150), (0.425, -0.130, 1.205), 0.104), ((0.215, -0.33, 0.975), (0.385, -0.225, 0.905), 0.088)):
            a, b = (Vector((s * q[0], q[1], q[2])) for q in (base, tip))
            for i in range(13):
                t = i / 12
                ball(m, a.lerp(b, t), r * (1 - 0.30 * t ** 1.6), stiffness=1.7)
            HORNS.append((a, b))


def fin(edge, base, side, thick):
    """A soft sheet between two rows of points: `base` in the skin, `edge` out in the open."""
    bm = bmesh.new()
    rows = []
    for a, b in zip(base, edge):
        ring = []
        for u in [i / 6 for i in range(7)] + [i / 6 for i in range(5, 0, -1)]:
            s = 1 if len(ring) < 7 else -1
            w = 0.0 if u in (0.0, 1.0) and False else thick * (1 - 0.72 * u ** 1.5) * (0.35 if u == 1.0 else 1.0)
            ring.append(bm.verts.new(a.lerp(b, u) + side * s * w * (0.0 if len(ring) == 6 else 1.0)))
        rows.append(ring)
    for a, b in zip(rows, rows[1:]):
        for k in range(12):
            bm.faces.new((a[k], a[(k + 1) % 12], b[(k + 1) % 12], b[k]))
    bm.faces.new(rows[0]), bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def join(obj, bm, color):
    """Adds loose pieces to a part's own mesh (they wag with it)."""
    extra = bpy.data.meshes.new("extra")
    lay = bm.verts.layers.float_color.new("Col")
    for v in bm.verts:
        v[lay] = color(v.co) if callable(color) else color
    bm.to_mesh(extra)
    bm.free()
    both = bmesh.new()
    both.from_mesh(obj.data)
    both.from_mesh(extra)
    both.to_mesh(obj.data)
    both.free()
    for f in obj.data.polygons:
        f.use_smooth = True


def dome(bm, at, out, r, high):
    """A rounded bump of armor standing on the skin."""
    turn = Vector((0, 0, 1)).rotation_difference(out).to_matrix()
    for v in bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0)["verts"]:
        x, y, z = v.co
        k = 1.0 - 0.42 * max(0.0, z)   # (a soft point)
        v.co = at + turn @ Vector((x * r * k, y * r * k, z * high))


def webbed(leg, foot, h, more):
    """Skin between the toes, which spread and move forward (like the triceratops's Swim)."""
    fx, fy = foot, foot * 1.20
    bm = bmesh.new()
    bm.from_mesh(leg.data)
    col = bm.verts.layers.float_color.get("Col")
    A, N, rows = 0.62 + more * 1.9, 48, []
    for i in range(N + 1):
        a = -A * 1.12 + 2 * A * 1.12 * i / N
        near_ = min(abs(a - q) for q in (-A, 0, A)) / (A / 2)
        d = Vector((math.sin(a), -math.cos(a), 0))
        base = Vector((d.x * fx, -0.014 + d.y * fy, 0))
        far = more + 0.028 - 0.034 * min(1.0, near_) ** 2 * (3 - 2 * min(1.0, near_))
        row = []
        for t, z in ((-0.5, 0.105), (0.0, 0.082), (0.5, 0.054), (0.88, 0.036), (1.0, 0.020), (0.9, 0.004), (-0.5, 0.002)):
            p = base + d * (far * t if t > 0 else 0.05 * t)
            v = bm.verts.new((p.x, p.y, -h + z))
            v[col] = (0, 1.0 if 0.5 <= t and near_ > 0.3 else 0, 0, 1)
            row.append(v)
        rows.append(row)
    made = [bm.faces.new((a[k], b[k], b[k + 1], a[k + 1])) for a, b in zip(rows, rows[1:]) for k in range(6)]
    made += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=made)
    for a in (-A, 0.0, A):
        d = Vector((math.sin(a), -math.cos(a), 0))
        c = Vector((d.x * (fx + more), -0.014 + d.y * (fy + more), -h + 0.036))
        turn = Matrix.Rotation(-a * 0.8, 3, "Z")
        for v in bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=7, radius=1.0)["verts"]:
            v.co = c + turn @ Vector((v.co.x * 0.033, v.co.y * 0.040, v.co.z * 0.028))
            v[col] = (1, 0, 0, 1)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(leg.data)
    bm.free()


def tail_line(d):
    a, b, bend, r = d["tail"]
    a, to, bend = Vector(a), Vector(b) - Vector(a), Vector(bend)
    return lambda t: to * t + bend * math.sin(math.pi * t)   # (from where it joins)


def tail_top(tail, p):
    """The skin right above a spot in the middle of the tail."""
    hit, n = surface_point(tail, tail.location + p + Vector((0, 0, 0.5)), tail.location + p)
    return hit - tail.location, n


def build(kind):
    global HEAD
    d = dict(TODAY, **KINDS[kind])
    SHOW.clear(), EARS.clear(), HORNS.clear(), CREST.clear()
    clear_scene()
    (dy, dz), k = d["head"]
    HEAD = HEAD0 + Vector((0, dy, dz))
    root = empty("Dino", (0, 0, 0))
    m = meta_object("Body", resolution=0.022)
    for c, r in d["body"]:
        ellipsoid(m, c, r)
    for (x, y), hr, x_in in zip(d["legs"], d["haunch"], (0.80, 0.78)):
        for s in (-1, 1):
            ellipsoid(m, (s * x * x_in, y, d["hip"] + hr[2] * 0.42), hr, stiffness=1.7)
    for part in ("skull", "dome", "nape", "snout", "jaw"):
        c, r = face(CUTE_HEAD[part], "run_dino")
        ellipsoid(m, tuple(HEAD + (Vector(c) - HEAD0) * k), tuple(q * k for q in r), stiffness=HEAD_BLEND.get(part, 2.0))
    if d.get("ears"):
        ears(m)
    if d.get("corners"):
        corners(m)
    if d.get("crest"):
        crests(m, d["crest"])
    if d.get("helmet"):
        c, r, tilt = d["helmet"]
        q = math.radians(tilt)
        go, up_ = Vector((0, math.cos(q), math.sin(q))), Vector((0, -math.sin(q), math.cos(q)))
        oriented(m, c, r, (go, up_, Vector((1, 0, 0))), stiffness=2.2)
        HELMET = lambda p: math.hypot((p - Vector(c)).dot(go) / r[0], (p - Vector(c)).dot(up_) / r[1])
    body = to_mesh(m)
    if CREST:
        bm = bmesh.new()
        bm.from_mesh(body.data)
        far = [v for v in bm.verts if any((v.co - c).length < w * 1.2 and t > 0.25 for c, t, w in CREST)]
        for _ in range(18):
            bmesh.ops.smooth_vert(bm, verts=far, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.to_mesh(body.data)
        bm.free()
    if d.get("helmet"):
        bm = bmesh.new()
        bm.from_mesh(body.data)
        for _ in range(24):
            bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if HELMET(v.co) < 1.15 and abs(v.co.x) < 0.10 and (v.co.z > 1.43 or v.co.y > -0.08)], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.to_mesh(body.data)
        bm.free()
    if EARS:   # (their thin edges come out a little bumpy)
        bm = bmesh.new()
        bm.from_mesh(body.data)
        for _ in range(18):
            bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if v.co.z > 1.47], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.to_mesh(body.data)
        bm.free()
    ovals, spots = [], []
    aim, radii = CUTE_FACE["cheek"]
    by = d["legs"][1][1]
    for s in (-1, 1):
        hit, _ = surface_point(body, HEAD + Vector((s * aim[0], aim[1], aim[2])) * k, HEAD)
        if hit:
            ovals.append((hit, Vector(radii) * k))
        for y, z, r in ((0.02, 0.03, 0.032), (0.07, -0.05, 0.020), (-0.08, -0.02, 0.026)) if kind .split("_")[0] in ("today", "fly") else ():
            hit, _ = surface_point(body, (s * 0.9, by + y, d["hip"] + 0.37 + z), (0, by + y, d["hip"] + 0.17 + z))
            if hit:
                ovals.append((hit, Vector((r, r, r))))
    for x, y, wide, long in d["freckles"]:
        hit, _ = surface_point(body, (x, y, 1.05), (x, y, 0.4))
        if hit:
            ovals.append((hit, Vector((wide, long, max(wide, 0.05)))))
    lit = []
    for y, z, long, high in d["sides"]:
        for s in (-1, 1):
            hit, _ = surface_point(body, (s * 0.9, y, z), (0, y, z))
            lit.append((hit, Vector((0.12, long, high))))
    zc, zh, wide = d["chest"]
    jaw = HEAD.z + (0.725 - HEAD0.z) * k

    def mask(p, n):
        pale = 0.0
        if p.y < -0.10 and (n.y < -0.2 or (n.z < -0.5 and p.z < d["hip"] + 0.15)):
            half = wide * (math.sqrt(max(0.0, 1.0 - ((p.z - zc) / zh) ** 2)) if p.z > zc else max(0.0, (p.z - (zc - zh)) / zh) ** 0.75)
            pale = ramp(min(half - abs(p.x), jaw - p.z))
        if -0.16 < p.y < by - 0.02 and n.z < -0.5:
            pale = max(pale, ramp(min(d["hip"] + 0.06 - p.z, wide - abs(p.x))))
        if EARS and p.z > 1.42:   # inside its ears
            c, t, side, thin, w = min(EARS, key=lambda e: (e[0] - p).length)
            if n.dot(thin) > 0.35 and t > 0.12:
                pale = max(pale, ramp(w * 0.66 * math.sin(math.pi * min(1.0, 0.1 + t * 0.92)) ** 0.6 - abs((p - c).dot(side))))
        speck = 0.0
        for c, r in ovals:
            q = p - c
            speck = max(speck, ramp((1.0 - math.sqrt((q.x / r.x) ** 2 + (q.y / r.y) ** 2 + (q.z / r.z) ** 2)) * min(r)))
        return (pale, speck, 0.0, 1.0)
    paint(body, mask)
    material(body, "Skin")
    if lit:
        dots = lambda p: max(ease(math.sqrt(((p.x - c.x) / r.x) ** 2 + ((p.y - c.y) / r.y) ** 2 + ((p.z - c.z) / r.z) ** 2), 1.25, 0.75) for c, r in lit)
        SHOW["Body"] = dots
    if EARS:
        SHOW["Body"] = lambda p: dots(p) if p.z < 1.2 else ease(min(EARS, key=lambda e: (e[0] - p).length)[1], 0.40, 0.98) if p.z > 1.42 else 0.0
    if HORNS:
        SHOW["Body"] = lambda p: max(ease((p - a).dot(b - a) / (b - a).length_squared, 0.38, 0.92) * ease((p - a.lerp(b, max(0, min(1, (p - a).dot(b - a) / (b - a).length_squared)))).length, 0.16, 0.11) for a, b in HORNS)
    if d.get("helmet"):
        dotted = SHOW.get("Body", lambda p: 0.0)
        SHOW["Body"] = lambda p, was=dotted: max(was(p), ease(HELMET(p), 0.62, 0.97) * ease(abs(p.x), 0.13, 0.07) * ease(p.z, 1.24, 1.36) * ease(p.y, -0.50, -0.36))
    if CREST:
        dotted = SHOW.get("Body", lambda p: 0.0)
        def tipped(p):
            c, t, w = min(CREST, key=lambda e: (e[0] - p).length)
            if d.get("bands"):   # rings round it, and a colored end
                ring = max(ease(abs(t - q), 0.050, 0.028) for q in (0.42, 0.56, 0.70))
                return max(dotted(p), max(ring, ease(t, 0.80, 0.86)) * ease((p - c).length, w * 1.9 + 0.03, w * 1.2 + 0.02))
            return max(dotted(p), ease(t, 0.30, 0.90) * ease((p - c).length, w * 1.9 + 0.03, w * 1.2 + 0.02))
        SHOW["Body"] = tipped
    parts = [body]
    (fx, fy), (bx, by_) = d["legs"]
    hip = d["hip"] + d["lift"]
    for n, x, y, back in (("LegFL", -fx, fy, 0), ("LegFR", fx, fy, 0), ("LegBL", -bx, by_, 1), ("LegBR", bx, by_, 1)):
        parts.append(limb(n, dict(d, hip=hip), x, y, back) if not d.get("web") else bare_limb(n, dict(d, hip=hip), x, y, back))
        parts[-1].location.z -= d["lift"]
        if d.get("web"):
            webbed(parts[-1], d["leg"][2], hip, d["web"])
    a, b, bend, rs = d["tail"]
    tail = dino_tail(dict(BABY, tail_base=a, tail_tip=b, tail_bend=bend, tail_r=rs, tail_ball=d["ball"], tail_puff=d.get("puff")))
    parts.append(tail)
    mid = tail_line(d)
    tball = next(c for c in tail.children if c.name == "TailBall")
    bpy.context.view_layer.update()
    if kind.startswith("swim"):
        # One soft sail from the middle of its back to its tail ball, and a small paddle under the tail.
        X = Vector((1, 0, 0))
        r_at = lambda t: next(r0 + (r1 - r0) * (t - t0) / (t1 - t0) for (t0, r0), (t1, r1) in zip(zip(TAIL_AT, rs), list(zip(TAIL_AT, rs))[1:]) if t <= t1)
        up = lambda t: Vector((0, *(lambda g: (-g.z, g.y))((mid(min(1, t + 0.02)) - mid(max(0, t - 0.02))).normalized())))
        ys = [0.10 + 0.30 * i / 24 for i in range(25)]
        over = [surface_point(body, (0, y, 1.2), (0, y, 0.4))[0] for y in ys]
        over += [tail.location + mid(t) + up(t) * r_at(t) for t in (0.20 + 0.79 * i / 40 for i in range(41))]
        for _ in range(30):   # (evened out where the back turns into the tail)
            over = [over[0]] + [q * 0.5 + (o + e) * 0.25 for o, q, e in zip(over, over[1:], over[2:])] + [over[-1]]
        over = [Vector((0, q.x, q.y)) for q in even_points([Vector((q.y, q.z)) for q in over], 90)]
        sail = d.get("sail")
        if sail:   # from between its wings, over the back, dipping, then on as a paddle to the tail ball
            back = []
            for i in range(41):
                y = -0.02 + 0.42 * i / 40
                back.append(surface_point(body, (0, y, 0.95), (0, y, 0.4))[0])
            over = back + [tail.location + mid(t) + up(t) * r_at(t) for t in (0.20 + 0.79 * i / 40 for i in range(41))]
            for _ in range(30):
                over = [over[0]] + [q * 0.5 + (o + e) * 0.25 for o, q, e in zip(over, over[1:], over[2:])] + [over[-1]]
            over = [Vector((0, q.x, q.y)) for q in even_points([Vector((q.y, q.z)) for q in over], 150)]
        n = len(over) - 1
        lean = lambda t: Vector((0, 0.30, 1.0)).normalized()
        high = lambda t: 0.205 * math.sin(math.pi * (0.03 + 0.80 * t) ** 0.85) ** 0.75 * (1 - 0.13 * math.sin(math.pi * 3.5 * t) ** 2)
        if sail:
            tall_, paddle, ribs = sail
            END = 0.60   # (where the sail ends and the paddle starts)
            high = lambda t: (tall_ * math.sin(math.pi * min(1.0, t / END) ** 0.92) ** 0.50 * (1 - 0.055 * math.sin(math.pi * ribs * t / END) ** 2) if t < END else 0.0) + paddle * math.sin(math.pi * max(0.0, min(1.0, (t - 0.50) / 0.56))) ** 0.8
        under = [tail.location + mid(t) - up(t) * r_at(t) for t in (0.34 + 0.62 * i / 40 for i in range(41))]
        for name, skin, way, tall in (("TailFinTop", over, lean(0), high), ("TailFinLow", under, Vector((0, 0.35, -1)).normalized(), lambda t: 0.135 * math.sin(math.pi * (0.04 + 0.84 * t)) ** 0.8)):
            N = len(skin) - 1
            tops = [q + way * tall(i / N) for i, q in enumerate(skin)]
            f = bm_object(name, fin(tops, [q - way * 0.06 for q in skin], X, 0.030))
            paint(f, solid(ACCENT))
            material(f, "Skin")
            parts.append(f)
            SHOW[name] = lambda p, e=tops: ease(min((q - p).length for q in e), 0.14, 0.02)
            if sail and name == "TailFinTop":   # colored rim, and a soft stripe along each spine
                def striped(p, e=tops, b=skin, N=N, way=way):
                    q = Vector((0, p.y, p.z))
                    i = min(range(N + 1), key=lambda i: abs((q - b[i]).cross(way).x))
                    t = i / N
                    f = abs((ribs * t / END) % 1.0 - 0.0)
                    f = min(f, 1 - f)
                    up_ = (q - b[i]).dot(way) / max(0.02, (e[i] - b[i]).length)
                    stripe = 0.85 * ease(f, 0.24, 0.08) * ease(up_, 0.10, 0.65) if t < END * 0.98 else 0.0
                    return max(stripe, ease((e[i] - q).length, 0.11, 0.02))
                SHOW[name] = striped
        g = d.get("gills", 0 if sail else 1)
        for s, n in ((-1, "L"), (1, "R")) if g else ():
            for i, (root_, one, two, tip) in enumerate((((0.215, -0.265, 1.245), (0.33, -0.19, 1.345), (0.43, -0.11, 1.475), (0.475, -0.06, 1.62)),
                                                        ((0.255, -0.27, 1.135), (0.39, -0.17, 1.17), (0.515, -0.07, 1.225), (0.605, 0.0, 1.32)),
                                                        ((0.225, -0.28, 1.02), (0.34, -0.18, 0.99), (0.455, -0.08, 0.985), (0.555, 0.01, 1.03)))):
                parts.append(plume("Gill%s%d" % (n, i), [Vector((s * root_[0], *root_[1:])).lerp(Vector((s * q[0], *q[1:])), g) for q in (root_, one, two, tip)], (s * 0.35, -0.9, 0.1), (0.048, 0.028), 6, 0.070 * g, 0.036, 0.28))
    if kind == "fly":
        for s, n in ((-1, "L"), (1, "R")):
            parts.append(plume("Antenna" + n, [(s * x, y, z) for x, y, z in ((0.085, -0.50, 1.385), (0.120, -0.56, 1.495), (0.205, -0.585, 1.605), (0.325, -0.55, 1.675), (0.455, -0.47, 1.685))],
                               (0, -1, 0.25), (0.024, 0.018), 8, 0.092, 0.030, 0.30))
    if d.get("stream"):   # its ball drawn out behind it, like a comet
        go = (mid(1.0) - mid(0.86)).normalized()
        for v in tball.data.vertices:
            t = v.co.dot(go)
            if t > 0:
                f = t / d["ball"]
                v.co = (v.co - go * t) * (1 - 0.42 * f ** 1.6) + go * t * d["stream"] + Vector((0, 0, 0.05 * f * f))
    if d.get("head_sail"):   # a tapejara's: a tall soft sail standing on its head
        edge = [Vector((0, q.x, q.y)) for q in even_points([Vector((q.y, q.z)) for q in line_through([(0, y, z) for y, z in ((-0.58, 1.30), (-0.45, 1.54), (-0.24, 1.74), (0.04, 1.86), (0.25, 1.82), (0.25, 1.65), (0.10, 1.47), (-0.03, 1.27))])], 70)]
        base = [Vector((0, -0.54 + 0.42 * i / 70, 1.22)) for i in range(71)]
        f = bm_object("HeadSail", fin(edge, base, Vector((1, 0, 0)), 0.046))
        paint(f, solid((0, 0, 0)))
        material(f, "Skin")
        parts.append(f)
        SHOW["HeadSail"] = lambda p, e=edge[14:56]: ease(min((q - p).length for q in e), 0.24, 0.03)
    if d.get("plumes"):
        bm = bmesh.new()
        for s in (-1, 1):
            line = [Vector((s * x, y, z)) for x, y, z in d["plumes"]]
            feather(bm, line, 0.074, 0.030, (s * 0.5, 0, 0.85))
            feather(bm, [Vector((s * (0.055 + (x - 0.075) * 0.55), -0.31 + (y + 0.30) * 0.66, z + 0.018)) for x, y, z in d["plumes"]], 0.050, 0.024, (s * 0.35, 0, 0.9))
        f = bm_object("Plumes", bm)
        paint(f, solid((0, 0, 0)))
        material(f, "Skin")
        parts.append(f)
        SHOW["Plumes"] = lambda p: ease(p.y, -0.22, 0.24)
    if d.get("kite"):   # a soft upright diamond
        go = ((mid(1.0) - mid(0.86)).normalized() + Vector((0, 0.80, 0))).normalized()
        hi = Vector((1, 0, 0)).cross(go).normalized()
        R = d["ball"]
        for v in tball.data.vertices:
            q = v.co / R
            a_, b_, x_ = q.dot(go), q.dot(hi), q.x
            flat_ = math.hypot(a_, b_)
            f = flat_ / max(0.001, abs(a_) + abs(b_)) * (1 + 0.12 * (2 * abs(a_ * b_)) / max(0.001, flat_ * flat_))
            v.co = go * (a_ * f * R * (2.75 if a_ > 0 else 1.35) + R * 0.85) + hi * (b_ * f * R * 1.30) + Vector((x_ * R * 0.42, 0, 0))
        SHOW["TailBall"] = None
    if d.get("fan"):   # five soft feathers
        go = (mid(1.0) - mid(0.86)).normalized()
        go = (go + Vector((0, 0.35, 0))).normalized()
        flat = Vector((1, 0, 0)).cross(go).normalized()
        bm = bmesh.new()
        for v in bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.062)["verts"]:
            pass
        for i in (-2, 2, -1, 1, 0):
            q = i * 0.36
            way = go * math.cos(q) + Vector((1, 0, 0)) * math.sin(q)
            long = 0.44 - 0.030 * abs(i)
            feather(bm, [way * long * t - flat * (0.07 * t * t + 0.012 * abs(i)) for t in (0.0, 0.33, 0.67, 1.0)], 0.118, 0.030, flat)
        fan = bm_object("Fan", bm)
        paint(fan, solid(ACCENT))
        tball.data = fan.data
        bpy.data.objects.remove(fan, do_unlink=True)
        material(tball, "Skin")
        SHOW["TailBall"] = None
    if d.get("club"):
        c = bmesh.new()
        for s in (-1, 1):   # heavy lobes to the sides
            for v in bmesh.ops.create_uvsphere(c, u_segments=24, v_segments=16, radius=1.0)["verts"]:
                v.co = Vector((s * 0.115 + v.co.x * 0.118, 0.0 + v.co.y * 0.125, v.co.z * 0.108))
        big = meta_object("Club", resolution=0.018)
        ball(big, (0, 0.01, 0), 0.150)
        for s in (-1, 1):
            ellipsoid(big, (s * 0.135, 0.015, 0), (0.105, 0.125, 0.110))
        c.free()
        clubbed = to_mesh(big)
        paint(clubbed, solid(ACCENT))
        old, tball.data = tball.data, clubbed.data
        bpy.data.objects.remove(clubbed, do_unlink=True)
        material(tball, "Skin")
    if d.get("armor"):
        bm, tops = bmesh.new(), []
        for deg, y, r, high in d["armor"]:
            q = math.radians(deg)
            hit, n = surface_point(body, (math.sin(q) * 1.0, y, 0.52 + math.cos(q) * 1.0), (0, y, 0.52))
            n = (n + Vector((0, 0.22, 0.05))).normalized()
            dome(bm, hit - n * 0.012, n, r, high)
            tops.append((hit - n * 0.012, n, r, high))
        ar = bm_object("Armor", bm)
        def up_it(p):   # how far up its own bump a point is
            return max([(p - c).dot(n) / high for c, n, r, high in tops if ((p - c) - n * (p - c).dot(n)).length < r * 1.1 and -0.5 < (p - c).dot(n) / high < 1.2] or [0.0])
        paint(ar, lambda p, n: (0, ramp((0.34 - up_it(p)) * 0.25), 0, 1))   # (a darker ring where each sits in the skin)
        material(ar, "Skin")
        SHOW["Armor"] = lambda p: ease(up_it(p), 0.36, 0.80)
        parts.append(ar)
        bm = bmesh.new()
        for t, r in d["tail_armor"]:
            at, n = tail_top(tail, mid(t))
            dome(bm, at - n * 0.010, (n + Vector((0, 0.18, 0))).normalized(), r, r * 1.05)
        join(tail, bm, (0, 0, 0, 1))
    for e in dino_eyes(body, dict(CUTE_FACE, eye_aim=tuple(q * k for q in CUTE_FACE["eye_aim"]), eye_size=CUTE_FACE["eye_size"] * k)):
        if e.name.startswith("Squint"):
            bpy.data.objects.remove(e, do_unlink=True)
        else:
            parts.append(e)
    for side in ("L", "R"):
        if d.get("hind"):
            y, z, size, lean = d["hind"]
            for w in dino_wings(side, body, dict(BABY, shoulder=(y, z), wing_size=size, lean=lean)):
                if w.name.endswith("small"):
                    w.name = "Hind" + side
                    w.shape_key_clear()
                    parts.append(w)
                else:
                    bpy.data.objects.remove(w, do_unlink=True)
        parts += dino_wings(side, body, dict(BABY, shoulder=d["shoulder"], wing_size=d["wing"], lean=d["lean"]))
    if d.get("wing_tips"):
        bpy.context.view_layer.update()
        for w in parts:
            if w.name.startswith(("Wing", "Hind")):
                far = max((v.co for v in w.data.vertices), key=lambda c: c.length)
                SHOW[w.name] = lambda p, a=w.location.copy(), f=far.copy(): 0.9 * ease((p - a).dot(f) / f.length_squared, 0.62, 0.98)
    elif d.get("hind"):   # a round spot near the tip of each wing
        bpy.context.view_layer.update()
        for w in parts:
            if w.name.startswith(("Wing", "Hind")):
                far = max((v.co for v in w.data.vertices), key=lambda c: c.length)
                c, r = w.location + far * 0.66, far.length * 0.17
                SHOW[w.name] = lambda p, c=c, r=r: ease((p - c).length, r * 1.25, r * 0.75)
    if "TailBall" in SHOW:   # its far end takes the accent color
        a0 = tball.matrix_world.translation.copy()
        reach = max(v.co.length for v in tball.data.vertices)
        SHOW["TailBall"] = lambda p: 0.85 * ease((p - a0).length / reach, 0.55, 0.98)
    for p in parts:
        if p.parent is None:
            p.location.z += d["lift"]
    bpy.context.view_layer.update()
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, kind + ".glb")
    path = os.path.join(OUT, kind + ".glb")
    accents.add(path, "blob")
    # The accent color on what's new (the usual ones: accents.py).
    g = accents.Glb(path)
    at = accents.places(g.j["nodes"])
    for i, n in enumerate(g.j["nodes"]):
        if n["name"] in SHOW and "mesh" in n:
            for prim in g.j["meshes"][n["mesh"]]["primitives"]:
                W = g.read(prim["attributes"]["POSITION"]).astype(float) + at[i]
                show = [SHOW[n["name"]](Vector((x, -z, y - d["lift"]))) for x, y, z in W]
                g.put(prim, np.stack([np.array(show, float), np.zeros(len(W))], 1))
    g.write(path)
    print("MADE", kind)


def bare_limb(*a):
    """A leg without its toes (webbed adds its own)."""
    global add_toes
    was, add_toes = add_toes, lambda *q, **w: None
    leg = limb(*a)
    add_toes = was
    return leg


SHOW, EARS, HORNS, CREST = {}, [], [], []
for kind in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else KINDS:
    build(kind)
