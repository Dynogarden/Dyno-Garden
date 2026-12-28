"""Concept only: second evolutions for the swim dino, each like a real sea reptile. Each is today's swim
dino (make_models.py's SWIM) with some of its numbers changed: the same face, fin ears, wings and tail ball.
blender -b --factory-startup --python-exit-code 1 --python concepts/swim_evolutions/make_concept.py -- [today swim fly run power run_side run_row run_two]
Models go in models/ (not in git); show_concept.gd takes the pictures."""
import copy, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.abspath(os.path.join(HERE, "..", "..", "godot", "tools", "make_models.py"))
_text = open(TOOL, encoding="utf-8").read().rstrip()
assert _text.endswith("main()")
__file__ = TOOL
exec(compile(_text[:-len("main()")], TOOL, "exec"))
OUT = os.path.join(HERE, "models")
os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, os.path.dirname(TOOL))
import accents
import numpy as np

BASE = copy.deepcopy(SWIM)
X, Z = Vector((1, 0, 0)), Vector((0, 0, 1))

# In m, Blender's way up (z up, facing -y). move: how far the head goes (back, up); the rest replaces SWIM's
# own numbers. fins: (where it joins, on its way, its tip; how wide, how thick, how wide where it joins)
KINDS = {
    "today": {},
    # An elasmosaurus: a long swan's neck with a row of dots up it, big paddles, a diamond fin on its tail.
    "swim": {"move": (-0.060, 0.365),
             "neck": (((0, -0.215, 0.49), 0.205), ((0, -0.345, 0.62), 0.160), ((0, -0.372, 0.75), 0.128), ((0, -0.318, 0.89), 0.110), ((0, -0.272, 1.03), 0.106), ((0, -0.290, 1.15), 0.114), ((0, -0.370, 1.235), 0.145)),
             "torso": ((0, 0.133, 0.389), (0.37, 0.50, 0.275)),
             "fins": {"F": (((0.235, -0.120, 0.300), (0.430, -0.060, 0.215), (0.690, 0.130, 0.055)), 0.185, 0.050, 0.62),
                      "B": (((0.215, 0.430, 0.285), (0.390, 0.510, 0.200), (0.590, 0.720, 0.055)), 0.165, 0.048, 0.62)},
             "tail_base": (0, 0.589, 0.399), "tail_tip": (0, 1.290, 0.640), "tail_bend": (0, 0.03, -0.085), "tail_r": (0.185, 0.110, 0.070, 0.046, 0.034),
             "diamond": (0.30, 1.02, 0.285), "speckles": (),
             "dots": [(-0.225, 0.560, 0.036), (-0.318, 0.680, 0.034), (-0.335, 0.805, 0.031), (-0.292, 0.920, 0.028), (-0.262, 1.030, 0.025)]},
    # How plesiosaurs "flew" under water: four long fins like wings, ears swept back, light and slim.
    "fly": {"move": (-0.045, 0.045),
            "torso": ((0, 0.133, 0.415), (0.315, 0.50, 0.235)), "chest": ((0, -0.19, 0.440), (0.235, 0.21, 0.235)), "back": ((0, 0.038, 0.525), (0.215, 0.285, 0.150)), "rump": ((0, 0.494, 0.405), (0.190, 0.215, 0.165)),
            "neck": (((0, -0.215, 0.545), 0.175), ((0, -0.315, 0.665), 0.152), ((0, -0.375, 0.785), 0.144), ((0, -0.410, 0.890), 0.170)),
            "ears": ((0.175, -0.255, 1.225), (0.55, 0.98, 0.72), (0.300, 0.110, 0.040)),
            "fins": {"F": (((0.180, -0.090, 0.400), (0.410, -0.075, 0.430), (0.690, 0.050, 0.385), (0.925, 0.290, 0.250)), 0.252, 0.050, 0.76),
                     "B": (((0.140, 0.470, 0.385), (0.310, 0.510, 0.395), (0.505, 0.635, 0.345), (0.675, 0.830, 0.230)), 0.190, 0.046, 0.76)},
            "tail_base": (0, 0.580, 0.415), "tail_tip": (0, 1.080, 0.800), "tail_bend": (0, 0.08, -0.120), "tail_r": (0.155, 0.100, 0.066, 0.046, 0.032),
            "wing_size": 1.30, "drop": True},
    # An ichthyosaur: sleek, one fin on its back, a crescent of a tail, racing streaks.
    "run": {"move": (-0.150, -0.075),
            "torso": ((0, 0.120, 0.400), (0.305, 0.560, 0.255)), "chest": ((0, -0.230, 0.430), (0.255, 0.260, 0.250)), "back": ((0, 0.020, 0.510), (0.215, 0.360, 0.165)), "rump": ((0, 0.560, 0.430), (0.170, 0.270, 0.165)),
            "neck": (((0, -0.280, 0.520), 0.205), ((0, -0.400, 0.630), 0.195), ((0, -0.480, 0.730), 0.185), ((0, -0.530, 0.800), 0.185)),
            "ears": ((0.155, -0.380, 1.120), (0.42, 0.95, 0.85), (0.225, 0.090, 0.034)),
            "fins": {"F": (((0.215, -0.200, 0.300), (0.380, -0.110, 0.195), (0.520, 0.120, 0.050)), 0.115, 0.044, 0.75),
                     "B": (((0.140, 0.480, 0.320), (0.270, 0.560, 0.220), (0.375, 0.740, 0.110)), 0.090, 0.038, 0.75)},
            "tail_base": (0, 0.700, 0.445), "tail_tip": (0, 1.375, 0.600), "tail_bend": (0, 0.02, -0.020), "tail_r": (0.150, 0.092, 0.060, 0.044, 0.036), "tail_ball": 0.118,
            "dorsal": True, "crescent": True, "speckles": (), "shoulder": (-0.060, 0.575), "wing_size": 0.90,
            "streaks": [(0.265, 0.500, 0.165, 0.017), (0.330, 0.435, 0.150, 0.017), (0.285, 0.370, 0.120, 0.017)]},
    # A henodus: a broad, low shell with soft bumps round its rim, a wide chest, chunky flippers.
    "power": {"move": (-0.055, 0.0),
              "torso": ((0, 0.160, 0.355), (0.430, 0.480, 0.255)), "chest": ((0, -0.200, 0.400), (0.330, 0.245, 0.270)), "back": ((0, 0.060, 0.440), (0.300, 0.300, 0.170)), "rump": ((0, 0.500, 0.375), (0.270, 0.210, 0.200)),
              "neck": (((0, -0.240, 0.530), 0.215), ((0, -0.340, 0.655), 0.200), ((0, -0.400, 0.760), 0.188), ((0, -0.430, 0.850), 0.195)),
              "ears": ((0.170, -0.420, 1.215), (0.66, 0.25, 1.0), (0.205, 0.108, 0.044)),
              "fins": {"F": (((0.330, -0.170, 0.270), (0.480, -0.130, 0.195), (0.640, 0.020, 0.075)), 0.190, 0.100, 0.78),
                       "B": (((0.300, 0.430, 0.260), (0.430, 0.520, 0.190), (0.550, 0.690, 0.075)), 0.172, 0.094, 0.78)},
              "tail_base": (0, 0.600, 0.375), "tail_tip": (0, 1.020, 0.735), "tail_bend": (0, 0.13, -0.130), "tail_r": (0.200, 0.140, 0.100, 0.070, 0.048), "tail_ball": 0.115,
              "shell": {"mid": 0.190, "wide": 0.600, "long": 0.525, "rim": 0.425, "high": 0.590}, "speckles": (), "shoulder": (0.020, 0.880), "wing_size": 0.92},
}
_up = dict(KINDS["run"], crescent=None, tail_ball=0.105, tail_r=(0.150, 0.098, 0.066, 0.046, 0.034))
KINDS.update({   # tails for Run that curve up and end in the ball, like the others'
    # The tail is the crescent's upper half, with the ball at its point; one fin sweeps down as the lower half.
    # (The owner's pick.)
    "run": dict(_up, tail_base=(0, 0.700, 0.445), tail_tip=(0, 1.290, 0.930), tail_bend=(0, 0.080, -0.125), half=True),
    # A pair of small fins out to the sides, like a dolphin's.
    "run_side": dict(_up, tail_base=(0, 0.700, 0.445), tail_tip=(0, 1.190, 0.900), tail_bend=(0, 0.120, -0.140), flukes=True),
    # Little fins in a row behind the one on its back, smaller and smaller.
    "run_row": dict(_up, tail_base=(0, 0.700, 0.445), tail_tip=(0, 1.190, 0.900), tail_bend=(0, 0.110, -0.130), row=(0.530, 0.735, 0.925)),
    # A whole crescent, the ball trailing out between its points (the second draft).
    "run_two": KINDS["run"],
})
SHOW = {}


def ease(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def line_through(points, n=10):
    """A smooth curve through the points, evened out."""
    P = [Vector(p) for p in points]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return even_points(out + [P[-2]], 34)


def paddle(root):
    """How wide a fin is along the way: narrower where it joins, rounded off at its tip."""
    return lambda t: (root + (1 - root) * ease(t, 0.0, 0.45)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.50) / 0.50) ** 2.4))


def wing_fin(root):
    """The same, tapering all the way out like a wing."""
    return lambda t: (root + (1 - root) * ease(t, 0.0, 0.25)) * (1 - 0.54 * ease(t, 0.22, 1.0)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.70) / 0.30) ** 2.2))


def blade(name, line, wide, thick, shape, face_to, back=0.0):
    """A flat, soft fin along a line. wide: half its width; face_to: which way its flat side looks;
    back: how much its wide part leans over to the back edge."""
    L = line_through(line)
    n, rings = len(L) - 1, []
    bm = bmesh.new()
    for i, p in enumerate(L):
        t = i / n
        go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
        side = Vector(face_to).cross(go).normalized()
        flat = go.cross(side).normalized()
        k = max(0.03, shape(t))
        c = p + side * wide * back * (k - shape(0))
        th = thick * (0.45 + 0.55 * k) * (1 - 0.45 * t) if k > 0.031 else thick * 0.03
        rings.append([bm.verts.new(c + side * math.cos(a) * wide * k + flat * math.copysign(abs(math.sin(a)) ** 1.15, math.sin(a)) * min(th, wide * k) - L[0]) for a in (math.tau * j / 20 for j in range(20))])
    for a, b in zip(rings, rings[1:]):
        for j in range(20):
            bm.faces.new((a[j], a[(j + 1) % 20], b[(j + 1) % 20], b[j]))
    bm.faces.new(rings[0]), bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm, L[0])
    paint(o, solid((0, 0, 0)))
    material(o, "Skin")
    return o


def shell_of(q):
    """A low, round shell: soft plates with darker grooves between them, and round bumps along its rim."""
    seeds = [(0.0, -0.56), (0.0, 0.0), (0.0, 0.56)] + [(s * 0.62, y) for s in (-1, 1) for y in (-0.36, 0.20, 0.70)]
    N, M = 120, 34
    bm = bmesh.new()
    lift = lambda a: q["rim"] + 0.115 * max(0.0, math.cos(a)) ** 2 + 0.030 * max(0.0, -math.cos(a)) ** 2
    def top(a, t):
        """a: round from the front, t: 0 in the middle … 1 at the rim."""
        u, v = math.sin(a) * t, -math.cos(a) * t
        d = sorted(math.hypot(u - x, v - y) for x, y in seeds)
        gap = d[1] - d[0]
        plate = ease(gap, 0.0, 0.26) * ease(t, 1.0, 0.84)
        high = q["rim"] + (lift(a) - q["rim"]) * t * t + q["high"] * (1 - t ** 2.5) ** 0.72
        return Vector((u * q["wide"], q["mid"] + v * q["long"], high + 0.045 * plate)), ease(gap, 0.095, 0.035) * ease(t, 0.99, 0.92)
    rows, paint_ = [], []
    for j in range(M + 1):
        rows.append([])
        for i in range(N):
            p, g = top(math.tau * i / N, max((j / M) ** 0.85, 0.012))
            rows[-1].append(bm.verts.new(p))
            paint_.append(g)
    for t, down in ((0.99, 0.035), (0.90, 0.050), (0.70, 0.010)):   # in under it
        rows.append([])
        for i in range(N):
            p, g = top(math.tau * i / N, 1.0)
            c = Vector((0, q["mid"], p.z))
            rows[-1].append(bm.verts.new(c + (p - c) * t - Z * down))
            paint_.append(0.0)
    for a, b in zip(rows, rows[1:]):
        for i in range(N):
            bm.faces.new((a[i], a[(i + 1) % N], b[(i + 1) % N], b[i]))
    bm.faces.new(rows[0]), bm.faces.new(rows[-1])
    first, count, bumps = len(bm.verts), 11, []
    for k in range(count):   # its bumps, evenly along the rim
        a = math.tau * (k + 0.5) / count
        p, _ = top(a, 0.985)
        out = Vector((math.sin(a) / q["wide"], -math.cos(a) / q["long"], 0)).normalized()
        turn = Matrix((out.cross(Z) * -1, out, Z)).transposed()
        r = 0.150 - 0.025 * max(0.0, math.cos(a)) ** 2
        for v in bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=12, radius=1.0)["verts"]:
            v.co = p - Z * 0.012 + turn @ Vector((v.co.x * r, v.co.y * r * 0.86, v.co.z * r * 0.62))
        bumps.append((p - Z * 0.012, out, r))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    col = bm.verts.layers.float_color.new("Col")
    bm.verts.ensure_lookup_table()
    for i, v in enumerate(bm.verts):
        v[col] = (0, paint_[i] if i < first else 0.0, 0, 1)
    o = bm_object("Shell", bm)
    use_colors(o)
    material(o, "Skin")
    def lit(p):   # (the bumps fade to the accent color outward)
        on = [ease((p - c).dot(out) / r, -0.55, 0.45) for c, out, r in bumps if (p - c).length < r * 1.02]
        inside = math.hypot(p.x / q["wide"], (p.y - q["mid"]) / q["long"])
        return max(on or [0.0]) if inside > 0.86 else 0.0
    SHOW["Shell"] = lit
    return o


def build(kind):
    global HEAD
    d = KINDS[kind]
    SHOW.clear()
    clear_scene()
    by, up = d.get("move", (0, 0))
    go = Vector((0, by, up))
    SWIM.clear()
    SWIM.update(copy.deepcopy(BASE))
    for k in ("skull", "snout", "jaw"):
        SWIM[k] = (tuple(Vector(BASE[k][0]) + go), BASE[k][1])
    SWIM["head"] = tuple(Vector(BASE["head"]) + go)
    if "ears" not in d:
        SWIM["ears"] = (tuple(Vector(BASE["ears"][0]) + go),) + BASE["ears"][1:]
    SWIM.update({k: v for k, v in d.items() if k in BASE})
    S = SWIM
    HEAD = Vector(S["head"])
    root = empty("Dino", (0, 0, 0))
    body = swim_body()
    if kind.split("_")[0] in ("fly", "run"):   # (its swept ears come out a little bumpy)
        bm = bmesh.new()
        bm.from_mesh(body.data)
        (ex, ey, ez), way, (long, *_r) = S["ears"]
        for _ in range(16):
            bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if any((v.co - Vector((s * ex, ey, ez))).dot(Vector((s * way[0], way[1], way[2])).normalized()) > -0.25 * long for s in (-1, 1) if v.co.x * s > 0.02) and v.co.z > S["head"][2] + 0.08], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.to_mesh(body.data)
        bm.free()
    parts = [body]
    if "fins" in d:
        for k, (line, wide, thick, base) in d["fins"].items():
            for s, n in ((-1, "L"), (1, "R")):
                pts = [(s * x, y, z) for x, y, z in line]
                parts.append(blade("Leg" + k + n, pts, wide, thick, (wing_fin if kind == "fly" else paddle)(base), (s * 0.28, -0.26, 1) if kind == "fly" else (0, 0, 1), back=-0.30 * s if kind == "fly" else -0.10 * s))
    else:
        for k, (r0, r1) in S["flippers"].items():
            parts.append(swim_flipper("Leg" + k, r0, r1))
    tail = dino_tail(S)
    parts.append(tail)
    a, tip, bend = Vector(S["tail_base"]), Vector(S["tail_tip"]) - Vector(S["tail_base"]), Vector(S["tail_bend"])
    mid = lambda t: a + tip * t + bend * math.sin(math.pi * t)
    bpy.context.view_layer.update()
    # What's painted in the accent color on the body: the ears (as today) and each kind's dots or streaks.
    (ex, ey, ez), (ox, oy, oz), (long, *_r) = S["ears"]
    ears = [(Vector((s * ex, ey, ez)), Vector((s * ox, oy, oz)).normalized()) for s in (-1, 1)]
    lit = []
    for y, z, *r in d.get("dots", []) + d.get("streaks", []):
        for s in (-1, 1):
            hit, _ = surface_point(body, (s * 0.9, y, z), (0, y, z))
            if hit:
                lit.append((hit, (0.10, r[0], r[0] if len(r) == 1 else r[1])))
    def on_body(p):
        out = 0.0
        for c, w in ears:
            t = (p - c).dot(w)
            out = max(out, ease(t, -0.85 * long, 0.69 * long) * ease((p - c - w * max(-long, min(long, t))).length, 0.26, 0.14))
        for c, r in lit:
            out = max(out, ease(math.sqrt(sum(((p[i] - c[i]) / r[i]) ** 2 for i in range(3))), 1.22, 0.78))
        return out
    if kind != "today":
        SHOW["Body"] = on_body
    if kind == "fly":   # (like its wings: colored toward the tips)
        bpy.context.view_layer.update()
        for p in parts:
            if p.name.startswith("Leg"):
                SHOW[p.name] = lambda q, a=p.location.copy(), far=max(v.co.length for v in p.data.vertices): ease((q - a).length / far, 0.30, 0.95)
    if d.get("diamond"):   # an upright diamond round the end of its tail
        t0, t1, high = d["diamond"]
        line = [mid(t0).lerp(mid(t1), i / 8) for i in range(9)]
        tips = lambda t: (t / 0.56 if t < 0.56 else (1 - t) / 0.44) if 0 < t < 1 else 0.0
        soft = lambda t: sum(tips(t + k * 0.030) for k in range(-5, 6)) / 11
        f = blade("TailFin", line, high, 0.036, soft, X)
        parts.append(f)
        SHOW["TailFin"] = lambda p, L=line_through(line): ease(min((q - p).length for q in L), 0.03, 0.22)
    if d.get("dorsal"):   # one soft fin on its back
        line = [(0, 0.155, 0.560), (0, 0.250, 0.760), (0, 0.400, 0.930), (0, 0.520, 0.990)]
        parts.append(blade("BackFin", line, 0.185, 0.050, lambda t: (1 - 0.60 * ease(t, 0.0, 0.9)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.70) / 0.30) ** 2.2)), X))
        SHOW["BackFin"] = lambda p: ease(p.z, 0.66, 0.96)
    if d.get("crescent"):   # its tail ball stands clear, out past the hollow of a crescent
        for n, line in (("TailFinTop", [(0, 0.00, -0.02), (0, 0.030, 0.19), (0, 0.105, 0.37), (0, 0.235, 0.50)]), ("TailFinLow", [(0, 0.00, 0.02), (0, 0.045, -0.15), (0, 0.115, -0.27), (0, 0.210, -0.345)])):
            at = mid(0.54)
            f = blade(n, [at + Vector(q) for q in line], 0.105 if n.endswith("Top") else 0.092, 0.044, lambda t: (0.72 + 0.28 * ease(t, 0, 0.3)) * (1 - 0.55 * ease(t, 0.3, 1.0)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.72) / 0.28) ** 2.2)), X)
            parts.append(f)
            SHOW[n] = lambda p, at=at: ease((p - at).length, 0.10, 0.44)
    swept = lambda t: (0.75 + 0.25 * ease(t, 0, 0.3)) * (1 - 0.55 * ease(t, 0.3, 1.0)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.72) / 0.28) ** 2.2))
    if d.get("half"):
        at = mid(0.44)
        parts.append(blade("TailFinLow", [at + Vector(q) for q in ((0, -0.04, 0.04), (0, 0.070, -0.110), (0, 0.205, -0.235), (0, 0.385, -0.300))], 0.118, 0.046, swept, X))
        SHOW["TailFinLow"] = lambda p, at=at: ease((p - at).length, 0.10, 0.40)
    if d.get("flukes"):
        at = mid(0.50)
        for s, n in ((-1, "L"), (1, "R")):
            parts.append(blade("TailFin" + n, [at + Vector((s * x, y, z)) for x, y, z in ((0.0, -0.03, 0.0), (0.160, 0.020, 0.0), (0.310, 0.125, 0.015), (0.405, 0.275, 0.040))], 0.125, 0.042, swept, (0, -0.22, 1), back=-0.25 * s))
            SHOW["TailFin" + n] = lambda p, at=at: ease((p - at).length, 0.10, 0.38)
    for i, y in enumerate(d.get("row", ())):
        spots = [q for q in (surface_point(o, (0, y, 1.4), (0, y, 0.2))[0] for o in (body, tail)) if q]
        p, k = max(spots, key=lambda q: q.z), (1.20, 0.98, 0.76)[i]
        parts.append(blade("SmallFin%d" % i, [p + Vector((0, a_ * k, b_ * k)) for a_, b_ in ((-0.01, -0.035), (0.035, 0.070), (0.105, 0.145), (0.175, 0.180))], 0.082 * k, 0.034, swept, X))
        SHOW["SmallFin%d" % i] = lambda q, p=p, k=k: ease((q - p).length / k, 0.04, 0.17)
    on = body
    if d.get("shell"):
        on = shell_of(d["shell"])
        parts.append(on)
        bpy.context.view_layer.update()
    for e in dino_eyes(body, S):
        if e.name.startswith("Squint"):
            bpy.data.objects.remove(e, do_unlink=True)
        else:
            parts.append(e)
    for side in ("L", "R"):
        parts += dino_wings(side, on, S)
    if d.get("drop"):   # a tail ball drawn out into a soft drop
        tb = next(c for c in tail.children if c.name == "TailBall")
        w = (mid(1.0) - mid(0.86)).normalized()
        for v in tb.data.vertices:
            t = v.co.dot(w)
            if t > 0:
                f = t / S["tail_ball"]
                v.co = (v.co - w * t) * (1 - 0.40 * f ** 1.6) + w * t * 2.0
    bpy.context.view_layer.update()
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, kind + ".glb")
    path = os.path.join(OUT, kind + ".glb")
    accents.add(path, "swim_dino")
    g = accents.Glb(path)
    at = accents.places(g.j["nodes"])
    for i, n in enumerate(g.j["nodes"]):
        if n["name"] in SHOW and "mesh" in n:
            for prim in g.j["meshes"][n["mesh"]]["primitives"]:
                W = g.read(prim["attributes"]["POSITION"]).astype(float) + at[i]
                g.put(prim, np.stack([np.array([SHOW[n["name"]](Vector((x, -z, y))) for x, y, z in W], float), np.zeros(len(W))], 1))
    g.write(path)
    print("MADE", kind)


for kind in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else KINDS:
    build(kind)
