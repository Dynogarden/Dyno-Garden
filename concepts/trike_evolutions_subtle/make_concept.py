"""Concept only: subtle second evolutions for the triceratops. Each one is
today's triceratops (tools/make_models.py) with a few of its numbers changed:
the same face, horns, tail and toes, and always its frill.
blender -b --factory-startup --python concepts/trike_evolutions_subtle/make_concept.py -- [today swim fly run power]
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
    "horn": (1.0, 1.0),   # longer, thicker
    "wing": 1.0, "wing_at": (0.14, 0.66), "lean": 8,
    "even": 0.0,          # the frill: how far the dips between its three lobes are filled in
    "thick": (0.066, 0.058),
    "points": (), "point": 1.0,   # little points along its edge: (angle, how far out, half its width)
    "wave": (0, 0.0, 0.0),        # soft puffs along its edge: how many, how far out, how far to and fro
    "pale": 0.0,                  # a pale edge, this wide
    "web": 0.0,                   # webbed feet: how much further the toes spread
}
KINDS = {
    "today": {},
    "swim": {"even": 0.85, "web": 0.050},
    "fly": {"even": 0.45, "thick": (0.062, 0.043), "wave": (9, 0.036, 0.034), "pale": 0.052, "wing": 1.2, "wing_at": (0.165, 0.665), "lean": 13},
    "run": {"torso": (0.258, 0.395, 0.212), "chest": (0.214, 0.225, 0.245), "even": 0.45, "thick": (0.064, 0.042),
            "points": ((90, 0.085, 13), (59, 0.07, 12), (121, 0.07, 12), (27, 0.07, 12), (153, 0.07, 12), (-4, 0.065, 12), (184, 0.065, 12)),
            "body": {"leg_r": 0.096, "foot": (0.108, 0.140, 0.096), "haunch": (0.122, 0.150, 0.145), "shoulders": ((0, -0.10, 0.64), (0.178, 0.20, 0.165))}},
    "power": {"torso": (0.355, 0.41, 0.27), "chest": (0.30, 0.255, 0.275), "thick": (0.072, 0.068), "horn": (1.32, 1.28),
              "body": {"leg_r": 0.122, "foot": (0.132, 0.158, 0.105), "haunch": (0.155, 0.168, 0.16),
                       "legs": {"FL": (-0.25, -0.19), "FR": (0.25, -0.19), "BL": (-0.25, 0.30), "BR": (0.25, 0.30)}}},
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
        out += far * max(0.0, 1 - abs(deg - a) / w) ** 1.25
    n, far, sway = V["wave"]
    if n:
        f = (deg - 90) / (270 / n)
        out += far * (abs(math.cos(math.pi * f)) - 0.35) * end
        y += sway * math.cos(math.tau * f) * end
    return out, y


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
            p = face_at.lerp(edge, t) + Vector((c, 0, s)) * (T["bulge"][0] + (T["bulge"][1] - T["bulge"][0]) * max(0.0, s) ** 2) * math.sin(math.pi * t ** 0.8)
            ball(m, p, V["thick"][0] + (V["thick"][1] - V["thick"][0]) * t, stiffness=1.0)


def pale_edge(body, wide):
    tree = KDTree(len(RIM))
    for i, p in enumerate(RIM):
        tree.insert(p, i)
    tree.balance()
    col = body.data.color_attributes["Col"].data
    for v in body.data.vertices:
        d = tree.find(v.co)[2]
        r = ramp(V["thick"][1] + wide - 0.03 - d)
        if r > 0:
            c = col[v.index].color
            col[v.index].color = (c[0] * (1 - r), c[1] * (1 - r), r, c[3])   # (blue = the wings' color)


def webbed(name, hip, more):
    """Today's leg with its toes a little further apart and forward, and skin
    stretched between them: a small fan with a dip between toe and toe."""
    B = frame_of("triceratops")
    TOES["around"] = 0.62 + more * 2.2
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
    long, fat = V["horn"]
    TRIKE["horns"] = tuple((n, a, b, tuple(q * (1 + (long - 1) * (0.55 if n == "HornNose" else 1)) for q in tip), r * fat) for n, a, b, tip, r in TRIKE["horns"])
    clear_scene()
    HEAD = Vector((0, -0.42, 1.05))
    root = empty("Dino", (0, 0, 0))
    body = dino_body("triceratops")
    if V["pale"]:
        pale_edge(body, V["pale"])
    parts = [body]
    F = frame_of("triceratops")
    for k, (x, y) in F["legs"].items():
        hip = (x, y, F["hip_z"])
        parts.append(webbed("Leg" + k, hip, V["web"]) if V["web"] else dino_leg("Leg" + k, hip, "triceratops"))
    parts.append(dino_tail(None))
    parts += dino_eyes(body, TRIKE_FACE)
    parts += dino_horns(body)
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
        print("WINGS", kind, w.name, "faces touching the frill, flapped -0.6 to 0.6:", hits, "and the shoulder:", joined)
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, kind + ".glb")
    print("MADE", kind)
