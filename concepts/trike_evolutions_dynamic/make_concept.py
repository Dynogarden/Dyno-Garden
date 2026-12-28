"""Concept only: livelier second evolutions for the triceratops, each with horns
of its own (the quiet ones: concepts/trike_evolutions_subtle). Each is today's
triceratops (tools/make_models.py) with some of its numbers changed: the same
face and toes, and always a frill, three horns and the tail with its ball.
blender -b --factory-startup --python concepts/trike_evolutions_dynamic/make_concept.py -- [today swim fly run power]
Models go in models/ (not in git); show_concept.gd takes the pictures."""
import os, sys
MINE = os.path.dirname(os.path.abspath(__file__))
_tool = os.path.join(MINE, "..", "..", "godot", "tools", "make_models.py")
_src = open(_tool, encoding="utf-8").read()
_line = 'torso, chest = (0.30, 0.39, 0.24), (0.25, 0.24, 0.26)   # chunky'
assert _src.count(_line) == 1
_src = _src.replace(_line, 'torso, chest = V["torso"], V["chest"]')
__file__ = os.path.abspath(_tool)
exec(compile(_src[:_src.rindex("\nmain()")], _tool, "exec"))
OUT = os.path.join(MINE, "models")
os.makedirs(OUT, exist_ok=True)

TODAY = {
    "torso": (0.30, 0.39, 0.24), "chest": (0.25, 0.24, 0.26),   # the body's radii
    "body": {},           # changes to BABY
    "horns": None,        # its own horns (HORNS), or today's
    "lobes": None,        # its own frill lobes (TRIKE["lobes"]), or today's
    "lift": 0.0,          # longer legs: this much taller
    "swept": 0.0,         # how far back the frill's points stream
    "wing": 1.0, "wing_at": (0.14, 0.66), "lean": 8,
    "even": 0.0,          # the frill: how far the dips between its three lobes are filled in
    "thick": (0.066, 0.058),
    "points": (), "point": 1.0,   # little points along its edge: (angle, how far out, half its width)
    "wave": (0, 0.0, 0.0),        # soft puffs along its edge: how many, how far out, how far to and fro
    "spines": (),         # a webbed frill: raised spines (angle, how far out), with skin stretched between
    "dip": 0.0,           # ...how far in the skin's edge dips between two spines
    "studs": (),          # chunky pointed scales round the frill's edge (angle, size)
    "web": 0.0,                   # webbed feet: how much further the toes spread
}
# Horns: where the middle of each goes (out to its side, back, up; from where it
# grows), how thick it is at the bottom and at the tip, and how it thins.
HORNS = {
    # Curling back over like the crest of a wave, thinning to a soft tip.
    "swim": {"brow": ([(0, 0, 0), (0.035, -0.065, 0.10), (0.075, -0.055, 0.24), (0.105, 0.045, 0.345), (0.125, 0.155, 0.345), (0.13, 0.205, 0.265)], 0.082, 0.013, 0.85),
             "nose": ([(0, 0, 0), (0, -0.055, 0.06), (0, -0.045, 0.15), (0, 0.025, 0.205), (0, 0.075, 0.18)], 0.056, 0.012, 0.85)},
    # Long and slender, opening like a harp.
    "fly": {"brow": ([(0, 0, 0), (0.05, -0.035, 0.11), (0.125, -0.03, 0.24), (0.145, -0.01, 0.37), (0.095, -0.01, 0.50)], 0.062, 0.010, 1.0),
            "nose": ([(0, 0, 0), (0, -0.055, 0.07), (0, -0.075, 0.15), (0, -0.055, 0.23)], 0.042, 0.009, 1.0)},
    # Sharp and streaming back, as if in the wind.
    "run": {"brow": ([(0, 0, 0), (0.012, -0.025, 0.09), (0.03, 0.05, 0.20), (0.055, 0.18, 0.29), (0.085, 0.34, 0.345)], 0.070, 0.008, 1.0),
            "nose": ([(0, 0, 0), (0, -0.055, 0.055), (0, -0.05, 0.14), (0, 0.01, 0.22)], 0.050, 0.008, 1.0)},
    # A bull's: heavy, out to the sides, then forward and up.
    "power": {"brow": ([(0, 0, 0), (0.085, -0.045, 0.06), (0.17, -0.13, 0.14), (0.185, -0.235, 0.255), (0.12, -0.30, 0.39)], 0.112, 0.018, 0.8),
              "nose": ([(0, 0, 0), (0, -0.075, 0.07), (0, -0.115, 0.17), (0, -0.085, 0.29)], 0.084, 0.014, 0.8)},
}
KINDS = {
    "today": {},
    "swim": {"horns": HORNS["swim"], "torso": (0.32, 0.44, 0.235), "chest": (0.255, 0.24, 0.255), "even": 1.0, "thick": (0.064, 0.036), "web": 0.082,
             "lobes": ((90, 47, 0.50, 0.03), (0, 45, 0.46, 0.09), (180, 45, 0.46, 0.09)), "dip": 0.095,
             "spines": ((90, 0.64), (57, 0.61), (123, 0.61), (25, 0.58), (155, 0.58), (-6, 0.54), (186, 0.54), (-36, 0.44), (216, 0.44)),
             "body": {"tail_tip": (0, 0.90, 0.74), "tail_r": (0.19, 0.14, 0.09, 0.055, 0.035)}},
    "fly": {"horns": HORNS["fly"], "torso": (0.268, 0.375, 0.222), "chest": (0.25, 0.255, 0.265), "lift": 0.03,
            "lobes": ((90, 47, 0.53, -0.05), (12, 48, 0.53, 0.05), (168, 48, 0.53, 0.05)),
            "even": 0.35, "thick": (0.060, 0.040), "wave": (9, 0.062, 0.055), "wing": 1.38, "wing_at": (0.185, 0.665), "lean": 18,
            "body": {"leg_r": 0.097, "foot": (0.108, 0.140, 0.096), "tail_tip": (0, 0.78, 0.86), "tail_r": (0.165, 0.11, 0.065, 0.04, 0.028)}},
    "run": {"horns": HORNS["run"], "torso": (0.236, 0.41, 0.198), "chest": (0.215, 0.235, 0.25), "lift": 0.085, "even": 0.5, "thick": (0.062, 0.034), "swept": 0.075,
            "points": ((90, 0.17, 13), (58, 0.145, 12), (122, 0.145, 12), (26, 0.14, 12), (154, 0.14, 12), (-6, 0.12, 12), (186, 0.12, 12)),
            "body": {"leg_r": 0.088, "foot": (0.104, 0.142, 0.092), "haunch": (0.112, 0.145, 0.14), "thigh": (0.130, 0.185, 0.175), "shoulders": ((0, -0.10, 0.64), (0.172, 0.20, 0.16)),
                     "tail_tip": (0, 0.98, 0.70), "tail_r": (0.165, 0.11, 0.07, 0.042, 0.03)}},
    "power": {"horns": HORNS["power"], "torso": (0.40, 0.425, 0.30), "chest": (0.345, 0.27, 0.30), "thick": (0.084, 0.082), "even": 0.35,
              "studs": ((90, 1.2), (61, 1.0), (119, 1.0), (31, 0.95), (149, 0.95), (3, 1.1), (177, 1.1), (-25, 0.85), (205, 0.85)),
              "lobes": ((90, 47, 0.53, -0.05), (0, 45, 0.50, 0.08), (180, 45, 0.50, 0.08)), "wing_at": (0.17, 0.72),
              "body": {"leg_r": 0.142, "foot": (0.155, 0.178, 0.112), "haunch": (0.178, 0.18, 0.175), "shoulders": ((0, -0.08, 0.66), (0.25, 0.22, 0.185)),
                       "legs": {"FL": (-0.285, -0.20), "FR": (0.285, -0.20), "BL": (-0.28, 0.31), "BR": (0.28, 0.31)},
                       "tail_r": (0.21, 0.15, 0.10, 0.062, 0.04)}},
}


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def edge_of(deg):
    """The frill's edge at this angle: how far out, and y."""
    T = TRIKE
    r0, y0 = T["rim"][1:]
    out, y = r0, y0
    for a, w, far, back in T["lobes"]:
        k = math.sqrt(max(0.0, 1.0 - ((deg - a) / w) ** 2))
        if k > 0.0:
            out, y = r0 + (far - r0) * k, y0 + (back - y0) * k
    # One smooth fan through the tips of the lobes.
    top, side = T["lobes"][0], T["lobes"][1]
    up = smooth(1 - abs(deg - 90) / 90)
    end = math.sqrt(max(0.0, 1 - max(0.0, abs(deg - 90) - 90) / side[1]) ** 1) if abs(deg - 90) > 90 else 1.0
    end = math.sqrt(max(0.0, 1 - (max(0.0, abs(deg - 90) - 90) / side[1]) ** 2))
    fan = r0 + (side[2] + (top[2] - side[2]) * up - r0) * end
    fan_y = y0 + (side[3] + (top[3] - side[3]) * up - y0) * end
    out, y = out + (fan - out) * V["even"], y + (fan_y - y) * V["even"]
    for a, far, w in V["points"]:
        k = max(0.0, 1 - abs(deg - a) / w) ** 1.25
        out, y = out + far * k, y + V["swept"] * k
    if V["spines"]:   # (the skin hangs in a curve from spine to spine)
        for (a, p), (b, q) in zip(sorted(V["spines"]), sorted(V["spines"])[1:]):
            if a <= deg <= b:
                f = (deg - a) / (b - a)
                out = p + (q - p) * f - V["dip"] * (b - a) / 32 * math.sin(math.pi * f) ** 0.75
    n, far, sway = V["wave"]
    if n:
        f = (deg - 90) / (270 / n)
        out += far * (abs(math.cos(math.pi * f)) - 0.35) * end
        y += sway * math.cos(math.tau * f) * end
    return out, y


def on_frill(deg, t):
    """The middle of the frill: from the face (t = 0) to its edge (1)."""
    T = TRIKE
    (fx, fy, fz), (frx, frz) = T["face"]
    cx, cz = T["rim"][0]
    out, y = edge_of(deg)
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    a, b = Vector((fx + frx * c, fy, fz + frz * s)), Vector((cx + out * c, y, cz + out * s))
    return a.lerp(b, t) + Vector((c, 0, s)) * (T["bulge"][0] + (T["bulge"][1] - T["bulge"][0]) * max(0.0, s) ** 2) * math.sin(math.pi * min(1.0, t) ** 0.8)


def frill(m):
    T = TRIKE
    (fx, fy, fz), (frx, frz) = T["face"]
    cx, cz = T["rim"][0]
    n = 150
    for i in range(n + 1):
        deg = -45 + 270 * i / n
        out, y = edge_of(deg)
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        face_at, edge = Vector((fx + frx * c, fy, fz + frz * s)), Vector((cx + out * c, y, cz + out * s))
        RIM.append(edge)
        for j in range(11):
            t = j / 10
            ball(m, on_frill(deg, t), V["thick"][0] + (V["thick"][1] - V["thick"][0]) * t, stiffness=1.0)
    for deg, _ in V["spines"]:
        for j in range(26):
            t = 0.30 + 0.72 * j / 25
            ball(m, on_frill(deg, t), 0.066 - 0.016 * t, stiffness=1.6)


def curved_horn(name, base, line, side, r0, r1, bend):
    """A horn along a smooth curve through `line`, thinning to its tip."""
    P = [Vector((x * side, y, z)) for x, y, z in line]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    spine = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(6):
            t = k / 6
            spine.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    spine.append(P[-2])
    n, m = len(spine), 14
    bm = bmesh.new()
    x = Vector((1, 0, 0))
    rows = []
    for i, p in enumerate(spine + [None, None]):   # (two more rings round off the tip)
        if p is None:
            e = (0.62, 0.95)[i - n]
            p, r = spine[-1] + go * r1 * e, r1 * math.sqrt(1 - e * e)
        else:
            go = (spine[min(i + 1, n - 1)] - spine[max(i - 1, 0)]).normalized()
            r = r1 + (r0 - r1) * (1 - i / (n - 1)) ** bend
        x = (x - go * x.dot(go)).normalized()
        y = go.cross(x)
        rows.append([bm.verts.new(p + (x * math.cos(math.tau * k / m) + y * math.sin(math.tau * k / m)) * r) for k in range(m)])
    for a, b in zip(rows, rows[1:]):
        for k in range(m):
            bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
    bm.faces.new(rows[0]), bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    horn = bpy.data.objects.new(name, me)
    horn.location = base
    bpy.context.scene.collection.objects.link(horn)
    paint(horn, solid((1, 0, 0)))
    material(horn, "Skin")
    return horn


def own_horns(body):
    horns = []
    for name, start, toward, _, _ in TRIKE["horns"]:
        hit, normal = surface_point(body, start, toward)
        line, r0, r1, bend = V["horns"]["nose" if name == "HornNose" else "brow"]
        horns.append(curved_horn(name, hit - normal * 0.035, line, -1 if name == "HornL" else 1, r0, r1, bend))
    return horns


def web_shade(body):
    """The skin between the spines in the speckles' darker shade, like the skin
    between the toes: starting in a curve partway out, front and back."""
    spines = sorted(a for a, _ in V["spines"])
    spots = []
    for i in range(181):
        deg = spines[0] + (spines[-1] - spines[0]) * i / 180
        a = max(q for q in spines if q <= deg + 1e-6)
        b = min([q for q in spines if q > a] or [a + 1])
        f = (deg - a) / (b - a)
        for j in range(31):
            t = 0.35 + 0.65 * j / 30
            wide = math.radians(b - a) * (0.25 + 0.30 * t)   # (about how far apart the two spines are here)
            aside = min(f, 1 - f) * wide - 0.036             # (outside the spine)
            start = (t - (0.50 + 0.16 * (2 * f - 1) ** 2)) * 0.4
            spots.append((on_frill(deg, t), min(aside, start)))
    tree = KDTree(len(spots))
    for i, (p, _) in enumerate(spots):
        tree.insert(p, i)
    tree.balance()
    col = body.data.color_attributes["Col"].data
    for v in body.data.vertices:
        if v.co.y < -0.42 or v.co.z < 0.62:
            continue
        near = tree.find_n(v.co, 3)
        if near[0][2] > 0.075:
            continue
        w = sum(1 / (d + 0.004) for _, _, d in near)
        c = col[v.index].color
        col[v.index].color = (c[0], max(c[1], ramp(sum(spots[i][1] / (d + 0.004) for _, i, d in near) / w)), c[2], c[3])


def studs():
    """Thick pointed scales sitting on the frill's edge, in the dino's main color."""
    bm = bmesh.new()
    for deg, size in V["studs"]:
        tip = on_frill(deg, 1.0)
        go = Vector((math.cos(math.radians(deg)), 0.22, math.sin(math.radians(deg)))).normalized()   # (fanned out, so they show from the front)
        along = (on_frill(deg + 2, 1.0) - on_frill(deg - 2, 1.0)).normalized()
        along = (along - go * along.dot(go)).normalized()
        thick = go.cross(along)
        base = tip + go * 0.018
        rows = []
        for up, wide in ((0.0, 1.0), (0.22, 1.0), (0.42, 0.86), (0.62, 0.64), (0.82, 0.38), (0.94, 0.20), (1.0, 0.07)):
            ring = []
            for k in range(20):
                a = math.tau * k / 20
                ring.append(bm.verts.new(base + go * up * 0.215 * size + along * math.cos(a) * 0.112 * size * wide + thick * math.sin(a) * 0.088 * size * wide))
            rows.append(ring)
        for a, b in zip(rows, rows[1:]):
            for k in range(20):
                bm.faces.new((a[k], a[(k + 1) % 20], b[(k + 1) % 20], b[k]))
        bm.faces.new(rows[0]), bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new("Studs")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Studs", me)
    bpy.context.scene.collection.objects.link(obj)
    paint(obj, solid((0, 0, 0)))
    material(obj, "Skin")
    return obj


def webbed(name, hip, more):
    """Today's leg with its toes a little further apart and forward, and skin
    stretched between them: a small fan with a dip between toe and toe."""
    B = frame_of("triceratops")
    TOES["around"] = 0.62 + more * 1.9
    leg = dino_leg(name, hip, "triceratops", toes=False)
    h, (fx, fy, fz) = hip[2], B["foot"]
    bm = bmesh.new()
    bm.from_mesh(leg.data)
    col = bm.verts.layers.float_color.get("Col")
    A = TOES["around"]
    tips, rows = [], []
    N = 48
    for i in range(N + 1):
        a = -A * 1.12 + 2 * A * 1.12 * i / N
        near = min(abs(a - q) for q in (-A, 0, A)) / (A / 2)   # 0 at a toe, 1 halfway between two
        d = Vector((math.sin(a), -math.cos(a), 0))
        base = Vector((d.x * fx, -0.008 + d.y * fy, 0))
        far = more + 0.028 - 0.034 * min(1.0, near) ** 2 * (3 - 2 * min(1.0, near))
        row = []
        for t, z in ((-0.5, 0.105), (0.0, 0.082), (0.5, 0.054), (0.88, 0.036), (1.0, 0.020), (0.9, 0.004), (-0.5, 0.002)):
            p = base + d * (far * t if t > 0 else 0.05 * t)
            v = bm.verts.new((p.x, p.y, -h + z))
            v[col] = (0, 1.0 if 0.5 <= t and near > 0.3 else 0, 0, 1)   # (the skin between the toes: the speckles' darker shade)
            row.append(v)
        rows.append(row)
    made = []
    for r0, r1 in zip(rows, rows[1:]):
        made += [bm.faces.new((r0[k], r1[k], r1[k + 1], r0[k + 1])) for k in range(6)]
    made += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=made)
    for a in (-A, 0.0, A):   # the toes themselves, at the tips
        d = Vector((math.sin(a), -math.cos(a), 0))
        c = Vector((d.x * (fx + more), -0.008 + d.y * (fy + more), -h + 0.036))
        turn = Matrix.Rotation(-a * 0.8, 3, "Z")
        for v in bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=7, radius=1.0)["verts"]:
            v.co = c + turn @ Vector((v.co.x * 0.033, v.co.y * 0.040, v.co.z * 0.028))
            v[col] = (1, 0, 0, 1)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(leg.data)
    bm.free()
    return leg


SAVED = (dict(BABY), dict(TRIKE), dict(TOES))
want = [a for a in sys.argv[sys.argv.index("--") + 1:]] if "--" in sys.argv else list(KINDS)
for kind in want or list(KINDS):
    V, RIM = dict(TODAY, **KINDS[kind]), []
    for old, now in zip(SAVED, (BABY, TRIKE, TOES)):
        now.clear()
        now.update(old)
    BABY.update(V["body"])
    if V["lobes"]:
        TRIKE["lobes"] = V["lobes"]
    clear_scene()
    HEAD = Vector((0, -0.42, 1.05))
    root = empty("Dino", (0, 0, 0))
    body = dino_body("triceratops")
    if V["spines"]:
        web_shade(body)
    parts = [body] + ([studs()] if V["studs"] else [])
    F = frame_of("triceratops")
    for k, (x, y) in F["legs"].items():
        hip = (x, y, F["hip_z"] + V["lift"])
        parts.append(webbed("Leg" + k, hip, V["web"]) if V["web"] else dino_leg("Leg" + k, hip, "triceratops"))
        parts[-1].location.z -= V["lift"]
    parts.append(dino_tail(None))
    parts += dino_eyes(body, TRIKE_FACE)
    parts += own_horns(body) if V["horns"] else dino_horns(body)
    for side in ("L", "R"):
        parts += dino_wings(side, body, dict(BABY, **dict(TRIKE["wings"], shoulder=V["wing_at"], lean=V["lean"]), wing_size=V["wing"]))
    # Do the wings (at the size they reach fully grown, and flapping) touch the frill?
    bpy.context.view_layer.update()
    skin = BVHTree.FromPolygons([v.co for v in body.data.vertices], [p.vertices for p in body.data.polygons])
    for w in (p for p in parts if p.name in ("WingL_small", "WingL_medium")):
        hits, joined = [], 0
        for flap in (-0.6, -0.3, 0.0, 0.3, 0.6):
            at = Matrix.Translation(w.location) @ Matrix.Rotation(flap, 4, "Y")
            pts = [at @ v.co for v in w.data.vertices]
            mine = BVHTree.FromPolygons(pts, [p.vertices for p in w.data.polygons])
            joined += len(mine.overlap(skin))   # (it always meets the shoulder it grows from)
            hits.append(sum(1 for i, j in mine.overlap(skin) if body.data.polygons[j].center.z > 0.80))
            if V["studs"]:
                spikes = parts[1].data
                hits[-1] += len(mine.overlap(BVHTree.FromPolygons([v.co for v in spikes.vertices], [p.vertices for p in spikes.polygons])))
        print("WINGS", kind, w.name, "faces touching the frill, flapped -0.6 to 0.6:", hits, "and the shoulder:", joined)
    for p in parts:   # (and nothing pokes through the horns)
        if p.name.startswith("Horn"):
            tree = BVHTree.FromPolygons([p.location + v.co for v in p.data.vertices], [q.vertices for q in p.data.polygons])
            print("HORN", kind, p.name, "touches the head up to", round(max([p.data.polygons[i].center.length for i, j in tree.overlap(skin)] or [0]), 3), "m from its foot")
    for p in parts:
        if p.parent is None:
            p.location.z += V["lift"]
    bpy.context.view_layer.update()
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, kind + ".glb")
    sys.path.insert(0, os.path.dirname(_tool))
    import accents
    accents.add(os.path.join(OUT, kind + ".glb"), "triceratops")   # (the accent color on its frill, tail and feet, and its nails)
    print("MADE", kind)
