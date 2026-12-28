"""The grown blob's second evolutions (README "Second evolutions"): four dinosaurs it leans toward as
it trains. Swim: a spinosaur with an axolotl's gills. Fly: a pteranodon. Run: a parasaurolophus.
Power: an ankylosaur. make_models.py calls this while it builds the blob; the triceratops's are in
trike_evolutions.py, which this borrows its way of laying skin onto a shape from.

KINDS says what each looks like (the owner's picks, concepts/blob_evolutions, 8_final_four.png), in m as
it stands in the end, like make_models.py's GROWN. Everything here goes on top of the "grown" shape:

- The skin, legs, tail, tail ball and clothes carry each kind as a shape key, "lean_<stat>" (with
  "…_curl" and "…_swing" for what it changes about curling up and swinging the head).
- What today's blob hasn't got at all (crests, gills, sail, armor, webbed toes) are parts of their own,
  "Evo_<stat>_<what>", tucked away inside it. The game shows them once it leans that way
  (scripts/evolved.gd), and they grow out as it does.
- Where everything that isn't skin goes is written to models/blob_evolutions.json.
- The colors that only come with a kind (Swim's dots, Run's streaks, Fly's wing tips and kite) are painted as
  minus numbers in the UVs: toon_dino.gdshader's "later" brings them in."""
import json, math, os
from contextlib import contextmanager
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree
import accents
import trike_evolutions as T

KEYS = T.KEYS
LEAST = T.LEAST
TODAY = {"wing": 1.0, "lean": 0.0, "lift": 0.0, "dots": (), "streaks": ()}
KINDS = {
    # A spinosaur's low striped sail, an axolotl's frilly gills, a paddle of a tail, webbed feet; low and round.
    "swim": {"body": [((0, 0.115, 0.50), (0.305, 0.39, 0.238)), ((0, 0.25, 0.55), (0.262, 0.26, 0.218)), ((0, -0.14, 0.60), (0.212, 0.23, 0.21)), ((0, -0.31, 0.52), (0.20, 0.213, 0.25)),
                      ((0, -0.365, 0.72), (0.174, 0.205, 0.17)), ((0, -0.40, 0.88), (0.162, 0.205, 0.165))],
             "tail": ((0, 0.42, 0.53), (0, 1.07, 0.70), (0, 0.02, -0.075), (0.195, 0.145, 0.10, 0.064, 0.040)), "ball": 0.100, "web": 0.075,
             "sail": (0.36, 0.17, 6), "gills": 0.82,   # sail: how tall, how tall the paddle on the tail, how many spines
             "dots": ((0.00, 0.640, 0.030, 0.030), (0.105, 0.655, 0.040, 0.040), (0.225, 0.650, 0.035, 0.035), (0.330, 0.635, 0.027, 0.027))},   # along its sides: y, z, how long, how high
    # A pteranodon: a long crest off the back of its head, long wings with colored tips, a kite for a tail ball; light.
    "fly": {"body": [((0, 0.095, 0.525), (0.250, 0.325, 0.215)), ((0, 0.215, 0.57), (0.222, 0.215, 0.205)), ((0, -0.14, 0.61), (0.197, 0.225, 0.205)), ((0, -0.31, 0.53), (0.197, 0.213, 0.245)),
                     ((0, -0.365, 0.72), (0.170, 0.205, 0.17)), ((0, -0.40, 0.88), (0.162, 0.205, 0.165))], "lift": 0.03,
            "leg": (0.130, 0.098, 0.116), "haunch": ((0.120, 0.14, 0.165), (0.135, 0.17, 0.185)), "legs": ((0.190, -0.205), (0.20, 0.285)),
            "tail": ((0, 0.36, 0.57), (0, 0.86, 0.80), (0, 0.04, -0.08), (0.155, 0.108, 0.072, 0.050, 0.036)), "ball": 0.125, "kite": True,
            "wing": 1.76, "lean": -6.0,
            # crest: where its middle goes, how tall it is along the way, how thin
            "crest": (((0, -0.44, 1.27), (0, -0.22, 1.46), (0, 0.05, 1.62), (0, 0.32, 1.72), (0, 0.50, 1.755)), (0.150, 0.125, 0.092, 0.058, 0.030), 0.050)},
    # A parasaurolophus: a ringed crest curling down behind its head; lean, long-legged, streaked.
    "run": {"body": [((0, 0.10, 0.550), (0.205, 0.385, 0.172)), ((0, 0.26, 0.575), (0.215, 0.215, 0.205)), ((0, -0.15, 0.60), (0.198, 0.23, 0.215)), ((0, -0.31, 0.53), (0.190, 0.210, 0.245)),
                     ((0, -0.365, 0.72), (0.168, 0.205, 0.17)), ((0, -0.40, 0.88), (0.160, 0.205, 0.165))], "lift": 0.105,
            "leg": (0.124, 0.078, 0.108), "haunch": ((0.116, 0.145, 0.185), (0.155, 0.225, 0.225)), "legs": ((0.180, -0.215), (0.205, 0.315)),
            "tail": ((0, 0.40, 0.57), (0, 1.00, 0.80), (0, 0.02, -0.07), (0.160, 0.112, 0.076, 0.052, 0.040)), "ball": 0.105, "stream": 1.75,
            "crest": (((0, -0.48, 1.27), (0, -0.25, 1.44), (0, 0.04, 1.48), (0, 0.26, 1.35), (0, 0.30, 1.13)), (0.105, 0.108, 0.102, 0.098, 0.100), 0.092), "rings": (0.42, 0.56, 0.70),
            "streaks": ((0.175, 0.655, 0.150, 0.026), (0.235, 0.575, 0.165, 0.028), (0.215, 0.490, 0.125, 0.025))},
    # An ankylosaur: rounded armor down its back, blunt horns at the corners of its head, a club for a tail ball; broad.
    "power": {"body": [((0, 0.105, 0.515), (0.355, 0.385, 0.275)), ((0, 0.245, 0.565), (0.305, 0.26, 0.255)), ((0, -0.14, 0.61), (0.262, 0.245, 0.225)), ((0, -0.31, 0.51), (0.255, 0.230, 0.265)),
                       ((0, -0.365, 0.72), (0.198, 0.215, 0.175)), ((0, -0.40, 0.88), (0.170, 0.205, 0.165))],
              "leg": (0.172, 0.146, 0.160), "haunch": ((0.160, 0.170, 0.18), (0.180, 0.20, 0.20)), "legs": ((0.255, -0.215), (0.265, 0.315)),
              "tail": ((0, 0.42, 0.55), (0, 0.99, 0.70), (0, 0.04, -0.10), (0.215, 0.155, 0.112, 0.082, 0.066)), "ball": 0.155, "club": True, "shoulder": (-0.07, 0.755),
              "horns": (((0.235, -0.25, 1.150), (0.425, -0.130, 1.205), 0.104), ((0.215, -0.33, 0.975), (0.385, -0.225, 0.905), 0.088)),   # from, to, how thick
              # armor: round from straight up (degrees), y, radius, how high
              "armor": ((0, 0.055, 0.135, 0.135), (0, 0.290, 0.145, 0.150), (43, 0.170, 0.118, 0.140), (-43, 0.170, 0.118, 0.140), (43, 0.395, 0.100, 0.120), (-43, 0.395, 0.100, 0.120),
                        (80, 0.030, 0.092, 0.165), (-80, 0.030, 0.092, 0.165), (80, 0.255, 0.098, 0.175), (-80, 0.255, 0.098, 0.175)),
              "tail_armor": ((0.25, 0.110), (0.51, 0.092), (0.75, 0.070))},   # how far along the tail, radius
}
SAIL_END = 0.60       # along the row from its shoulders to its tail ball: where the sail ends and the paddle starts
COLUMNS = 110         # points along that row
# What it wears up on its head tips out of the way of a crest (degrees forward, round the middle of the head).
TIP = {"party_hat": {"fly": 30, "run": 26}}

G = None
K = 1.08              # how much bigger the whole model is drawn (GROWN["head"])
AT = {}               # kind (None: the grown blob as it is today) -> where everything is
BODY = {}             # the body: how its points lie, and how far each goes along as the head curls up and swings


def ease(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


@contextmanager
def numbers(kind):
    """make_models.py's GROWN, changed to a kind's for a while."""
    R, d = G["GROWN"], KINDS.get(kind, {})
    was = dict(R)
    if kind:
        b = d["body"]
        R["lumps"] = tuple((base, new) for (base, _), new in zip(R["lumps"], (b[0], b[2], b[3], b[4], b[5])))
        R["more"] = (b[1],)
        for k in ("tail", "ball", "leg", "shoulder"):
            R[k] = d.get(k, R[k])
        if "legs" in d:
            R["legs"] = {"F": d["legs"][0], "B": d["legs"][1]}
        if "haunch" in d:
            R["haunch"] = {k: (R["haunch"][k][0], r) for k, r in zip("FB", d["haunch"])}
    try:
        yield d
    finally:
        R.clear()
        R.update(was)


def lift_of(kind):
    """How much longer its legs are. (The game stands the whole dino that much higher: nothing else here knows.)"""
    return KINDS.get(kind, {}).get("lift", 0.0)


def sculpt(more=lambda m: None):
    """The body of the kind whose numbers are on, in m as it stands in the end; `more` adds to it."""
    m = G["meta_object"]("KindBody", resolution=0.022)
    R = G["GROWN"]
    for _a, (c, r) in G["grown_lumps"]()[:len(R["lumps"])]:
        G["ellipsoid"](m, tuple(c), tuple(r))
    for c, r in R["more"]:
        G["ellipsoid"](m, c, r)
    rest = G["grown_lumps"]()[len(R["lumps"]) + len(R["under"]):]
    for i, (_a, (c, r)) in enumerate(rest):
        k = (None,) * 4 + ("skull", "dome", "nape", "snout", "jaw")
        G["ellipsoid"](m, tuple(c), tuple(r), stiffness=1.7 if i < 4 else G["HEAD_BLEND"].get(k[i], 2.0))
    more(m)
    return G["to_mesh"](m)


def gone(*objs):
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)


def temp(name, pts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in pts], [], faces)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    return o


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


def evenly(points, n):
    """The same line, with n + 1 points evenly along it."""
    P = [Vector(p) for p in points]
    far = [0.0]
    for a, b in zip(P, P[1:]):
        far.append(far[-1] + (b - a).length)
    out, j = [], 0
    for i in range(n + 1):
        want = far[-1] * i / n
        while j < len(P) - 2 and far[j + 1] < want:
            j += 1
        out.append(P[j].lerp(P[j + 1], (want - far[j]) / max(1e-9, far[j + 1] - far[j])))
    return out


# ---- The body, legs, tail and tail ball ----

def head_part(p):
    """How much of a point of the baby's body belongs to the head, which only moves (like grown_skin's)."""
    up, fwd = p.z, -p.y
    s = G["smoothstep"]
    return max(s(0.82, 0.96, up), s(0.42, 0.58, fwd) * s(0.66, 0.76, up))


def body_of(kind, body, now):
    """Where the body's points go (from `now`, on the grown blob), on the model."""
    with numbers(None):
        a = [(c / K, r / K) for _b, (c, r) in G["grown_lumps"]()]
    with numbers(kind):
        b = [(c / K, r / K) for _b, (c, r) in G["grown_lumps"]()]
        whole = sculpt()
    for v in whole.data.vertices:
        v.co = v.co / K
    pack = lambda q: (np.array([c[:] for c, _ in q]), np.array([r[:] for _, r in q]))
    P = np.array([p[:] for p in now])
    skin = temp("Skin", now, [tuple(f.vertices) for f in body.data.polygons])
    Q = T.lay(skin.data, T.carried(P, pack(a), pack(b)), whole, "blob " + kind)
    gone(skin, whole)
    return [Vector(q).lerp(p, head_part(v.co)) for p, q, v in zip(now, Q, body.data.vertices)]


def hip_of(kind, n):
    """Where a leg joins, on the model."""
    with numbers(kind):
        x, y = G["GROWN"]["legs"][n[0]]
        return Vector((math.copysign(x, G["BABY"]["legs"][n][0]), y, G["GROWN"]["hip"])) / K


def toe_balls(leg, toes):
    """Its toes, from side to side: each one's points, and where each point is on a ball of radius 1."""
    nbrs = {i: [] for i in toes}
    for e in leg.data.edges:
        a, b = e.vertices
        if a in nbrs and b in nbrs:
            nbrs[a].append(b)
            nbrs[b].append(a)
    left, out = set(toes), []
    while left:
        ball = [left.pop()]
        for i in ball:
            new = [j for j in nbrs[i] if j in left]
            left.difference_update(new)
            ball += new
        co = [leg.data.vertices[i].co.copy() for i in ball]
        mid = (Vector([min(p[q] for p in co) for q in range(3)]) + Vector([max(p[q] for p in co) for q in range(3)])) / 2
        out.append((mid, ball, co))
    out.sort(key=lambda b: b[0].x)
    size, k = G["TOES"]["size"], G["BABY"]["foot"][0] / G["TOES"]["for"]
    balls = []
    for (mid, ball, co), a in zip(out, (-1, 0, 1), strict=True):   # (undoing make_models.py's add_toes)
        turn = Matrix.Rotation(a * G["TOES"]["around"] * 0.6, 3, "Z")
        at = [turn @ (p - mid) for p in co]
        balls.append((ball, [Vector((q.x / size[0], q.y / size[2], q.z / size[1])).normalized() for q in at]))
    return balls


def toe_way(a):
    return Vector((math.sin(a), -math.cos(a), 0))


def leg_of(kind, leg, now):
    """Where a leg's points go, from its hip."""
    back = leg.name[3] == "B"
    with numbers(None):
        h0, r0 = G["GROWN"]["hip"], G["GROWN"]["leg"]
    d = KINDS[kind]
    with numbers(kind):
        G["GROWN"]["hip"] += lift_of(kind)
        h, r = G["GROWN"]["hip"], G["GROWN"]["leg"]
        target = G["grown_leg"](back)
    red = lambda o: [i for i, c in enumerate(o.data.color_attributes["Col"].data) if c.color[0] > 0.5]
    toes, to = red(leg), [target.data.vertices[i].co.copy() for i in red(target)]
    if "web" in d:   # (its toes spread, out at the edge of the web)
        fx, fy, more = r[2], r[2] * 1.20, d["web"]
        A, at = T.TOE_SPREAD(more), {}
        for (ball, round_), a in zip(toe_balls(leg, toes), (-A, 0.0, A)):
            c, turn = Vector((math.sin(a) * (fx + more), -0.014 - math.cos(a) * (fy + more), -h + 0.036)), Matrix.Rotation(-a * 0.8, 3, "Z")
            at.update({i: (c + turn @ Vector((q.x * 0.033, q.y * 0.040, q.z * 0.028))) / K for i, q in zip(ball, round_)})
        to = [at[i] for i in toes]
    bm = bmesh.new()   # (the skin settles on the foot, not on its toes)
    bm.from_mesh(target.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in red(target)], context="VERTS")
    bm.to_mesh(target.data)
    bm.free()
    guess = []
    for p in now:
        low = ease(-p.z * K, h0 * 0.35, h0 * 0.75)
        wide = (r[0] / r0[0] * 0.5 + r[1] / r0[1] * 0.5) * (1 - low) + r[2] / r0[2] * low
        guess.append(Vector((p.x * wide, p.y * wide, p.z * (h / h0 if p.z < 0 else 1.0))))
    out = list(guess)
    for i, q in G["settle"](leg.data, guess, target, sorted(set(range(len(now))) - set(toes))).items():
        out[i] = q
    for i, q in zip(toes, to, strict=True):
        out[i] = q
    gone(target)
    return out


def tail_mid(kind):
    """The middle of the tail, from where it joins (in m as it stands in the end), and its radius along the way."""
    a, b, bend, rs = KINDS[kind]["tail"]
    to, bend = Vector(b) - Vector(a), Vector(bend)
    return Vector(a), lambda t: to * t + bend * math.sin(math.pi * t), lambda t: float(np.interp(t, G["TAIL_AT"], rs))


def ball_of(kind, pts, size):
    """The tail ball's points (on the ball as it is: the game draws it `size` as big)."""
    d, R0 = KINDS[kind], G["BABY"]["tail_ball"]
    R, k = d["ball"], 1.0 / (K * size)
    _a, mid, _r = tail_mid(kind)
    go = (mid(1.0) - mid(0.86)).normalized()
    if d.get("club"):   # heavy lobes to the sides
        big = G["meta_object"]("Club", resolution=0.018)
        G["ball"](big, (0, 0.01, 0), 0.150)
        for s in (-1, 1):
            G["ellipsoid"](big, (s * 0.135, 0.015, 0), (0.105, 0.125, 0.110))
        big = G["to_mesh"](big)
        tree, c = T.tree_of(big.data), Vector((0, 0.01, 0))
        out = [(tree.ray_cast(c, p.normalized())[0] or p) * k for p in pts]
        gone(big)
        return out
    out = []
    for p in pts:
        q = p / R0
        if d.get("kite"):   # a soft upright diamond
            way = (go + Vector((0, 0.80, 0))).normalized()
            hi = Vector((1, 0, 0)).cross(way).normalized()
            a, b = q.dot(way), q.dot(hi)
            flat = math.hypot(a, b)
            f = flat / max(0.001, abs(a) + abs(b)) * (1 + 0.12 * (2 * abs(a * b)) / max(0.001, flat * flat))
            q = way * (a * f * R * (2.75 if a > 0 else 1.35) + R * 0.85) + hi * (b * f * R * 1.30) + Vector((q.x * R * 0.42, 0, 0))
        else:
            q = q * R
            t = q.dot(go)
            if d.get("stream") and t > 0:   # drawn out behind it, like a comet
                f = t / R
                q = (q - go * t) * (1 - 0.42 * f ** 1.6) + go * t * d["stream"] + Vector((0, 0, 0.05 * f * f))
        out.append(q * k)
    return out


# ---- What's new on each: parts of their own ----
# Each is a list of points in m as the kind stands in the end: "to", where they go; "root", the spot of
# skin each grows from; "small", where it is before it has grown (from its root); and how it's painted.

class Part:
    def __init__(self, name, on="body"):
        self.name, self.on, self.joins = name, on, None   # (joins: its first row of points is the last one of that part)
        self.to, self.root, self.small, self.color, self.show, self.faces = [], [], [], [], [], []


def surface(o, a, b):
    hit, n = G["surface_point"](o, a, b)
    return hit, n


def grown_out(name, kind, plain, more, line_of, show, smooth=None):
    """Something that grows out of its head without a seam: the bit of a sculpture with it on that
    stands out from the plain one. line_of(p): the spot inside the head p shrinks back to."""
    with numbers(kind):
        whole = sculpt(more)
    if smooth:
        bm = bmesh.new()
        bm.from_mesh(whole.data)
        far = [v for v in bm.verts if smooth(v.co)]
        for _ in range(18):
            bmesh.ops.smooth_vert(bm, verts=far, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.to_mesh(whole.data)
        bm.free()
    tree = T.tree_of(plain.data)
    near = [tree.find_nearest(v.co) for v in whole.data.vertices]
    out = [(v.co - q[0]).dot(q[1]) for v, q in zip(whole.data.vertices, near)]
    keep = [f for f in whole.data.polygons if max(out[i] for i in f.vertices) > 0.0025 and min(whole.data.vertices[i].co.z for i in f.vertices) > 0.80]
    ids = {i: k for k, i in enumerate(sorted({i for f in keep for i in f.vertices}))}
    once = {}
    for f in keep:
        for e in f.edge_keys:
            once[e] = once.get(e, 0) + 1
    rim = {i for e, n in once.items() if n == 1 for i in e}
    P = Part(name)
    for i in ids:
        p, (q, n, _f, _d) = whole.data.vertices[i].co.copy(), near[i]
        if i in rim:   # (its edge goes in under the skin)
            p = q - n * 0.004
        root = line_of(p)
        w = ease(out[i], 0.0, 0.05)
        P.to.append(p)
        P.root.append(root)
        P.small.append((q - n * 0.006).lerp(root + (p - root) * 0.05, w) - root)
        P.color.append((0, 0, 0, 1))
        P.show.append(show(p))
    P.faces = [tuple(ids[i] for i in f.vertices) for f in keep]
    gone(whole)
    return P


def crest(kind, plain):
    points, tall, thin_ = KINDS[kind]["crest"]
    L = line_through(points, 12)
    n, line = len(L) - 1, []

    def add(m):
        for i, p in enumerate(L):
            t = i / n
            go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
            k = t * (len(tall) - 1)
            j = min(len(tall) - 2, int(k))
            w = tall[j] + (tall[j + 1] - tall[j]) * ease(k - j, 0, 1)
            thin = Vector((1, 0, 0))
            G["oriented"](m, p, (0.045, w, min(w, thin_)), (go, go.cross(thin).normalized(), thin), stiffness=1.8)
            line.append((p.copy(), t, w))

    def show(p):
        c, t, w = min(line, key=lambda e: (e[0] - p).length)
        by = ease((p - c).length, w * 1.9 + 0.03, w * 1.2 + 0.02)
        if "rings" in KINDS[kind]:   # rings round it, and a colored end
            return max(max(ease(abs(t - q), 0.050, 0.028) for q in KINDS[kind]["rings"]), ease(t, 0.80, 0.86)) * by
        return ease(t, 0.30, 0.90) * by
    root = L[int(n * 0.12)] - Vector((0, 0.0, 0.10))
    return grown_out("Evo_%s_Crest" % kind, kind, plain, add, lambda p: root, show, lambda p: any((p - c).length < w * 1.2 and t > 0.25 for c, t, w in line))


def horns(kind, plain):
    lines = [[Vector((s * q[0], q[1], q[2])) for q in (a, b)] + [r] for s in (-1, 1) for a, b, r in KINDS[kind]["horns"]]

    def add(m):
        for a, b, r in lines:
            for i in range(13):
                G["ball"](m, a.lerp(b, i / 12), r * (1 - 0.30 * (i / 12) ** 1.6), stiffness=1.7)

    def along(p, a, b):
        return (p - a).dot(b - a) / (b - a).length_squared

    def mine(p):
        a, b, _r = min(lines, key=lambda q: (p - q[0].lerp(q[1], max(0, min(1, along(p, q[0], q[1]))))).length)
        return a - (b - a).normalized() * 0.07
    show = lambda p: max(ease(along(p, a, b), 0.38, 0.92) * ease((p - a.lerp(b, max(0, min(1, along(p, a, b))))).length, 0.16, 0.11) for a, b, _r in lines)
    return grown_out("Evo_%s_Horns" % kind, kind, plain, add, mine, show)


def gills(kind):
    """An axolotl's: curved stalks with round lobes down both sides, three a side."""
    g, P = KINDS[kind]["gills"], Part("Evo_%s_Gills" % kind)
    for s in (-1, 1):
        for root, one, two, tip in (((0.215, -0.265, 1.245), (0.33, -0.19, 1.345), (0.43, -0.11, 1.475), (0.475, -0.06, 1.62)),
                                    ((0.255, -0.27, 1.135), (0.39, -0.17, 1.17), (0.515, -0.07, 1.225), (0.605, 0.0, 1.32)),
                                    ((0.225, -0.28, 1.02), (0.34, -0.18, 0.99), (0.455, -0.08, 0.985), (0.555, 0.01, 1.03))):
            r = Vector((s * root[0], *root[1:]))
            L = line_through([r.lerp(Vector((s * q[0], *q[1:])), g) for q in (root, one, two, tip)])
            m = G["meta_object"]("Gill", location=L[0], resolution=0.016)
            n = len(L) - 1
            at = lambda t: L[min(n, int(t * n))].lerp(L[min(n, int(t * n) + 1)], t * n - int(t * n)) - L[0]
            for i in range(41):
                G["ball"](m, at(i / 40), 0.048 - 0.020 * i / 40)
            wide, size, lobes = 0.070 * g, 0.036, 6
            for i in range(lobes):
                t = 0.28 + 0.72 * i / (lobes - 1)
                go = (at(min(1.0, t + 0.04)) - at(max(0.0, t - 0.04))).normalized()
                side = go.cross(Vector((s * 0.35, -0.9, 0.1))).normalized()
                k = math.sin(math.pi * (0.18 + 0.72 * (i / (lobes - 1)))) ** 0.7
                if i == lobes - 1:
                    G["ball"](m, at(1.0) + go * size * 0.4, size * 0.85)
                    continue
                for q in (-1, 1):
                    for f in (0.55, 1.0):
                        G["ball"](m, at(t) + (side * q + go * 0.55).normalized() * wide * k * f, size * (0.55 + 0.45 * k) * (0.85 + 0.15 * f))
            o = G["to_mesh"](m)
            end, first = (L[-1] - L[0]).length, len(P.to)
            seat = L[0] + (Vector((0, -0.36, 1.10)) - L[0]).normalized() * 0.07
            for v in o.data.vertices:
                p = v.co + L[0]
                P.to.append(p)
                P.root.append(seat)
                P.small.append((p - seat) * 0.05)
                P.color.append((0, 0, 0, 1))
                P.show.append(ease((p - L[0]).length / end, 0.08, 0.75))
            P.faces += [tuple(i + first for i in f.vertices) for f in o.data.polygons]
            gone(o)
    return P


def faces_out(P, faces):
    """Adds these faces to a part, turned to face outward (by the room they close in)."""
    room = sum(P.to[f[0]].dot((P.to[b] - P.to[f[0]]).cross(P.to[c] - P.to[f[0]])) for f in faces for b, c in zip(f[1:], f[2:]))
    P.faces += faces if room > 0 else [f[::-1] for f in faces]


def fin(P, base, tops, way, thick, show, off=Vector()):
    """A soft sheet: from a row of points on the skin up to its edge. off: to where the part it's on joins."""
    first, n = len(P.to), len(base)
    X = Vector((1, 0, 0))
    for q, top in zip(base, tops):
        for k in range(12):
            u, s = (k / 6, 1) if k < 7 else ((12 - k) / 6, -1)
            w = thick * (1 - 0.72 * u ** 1.5) * (0.0 if k == 6 else 1.0) * s
            low = q - way * 0.06
            p = low.lerp(top, u) + X * w
            P.to.append(p - off)
            P.root.append(q - off)
            P.small.append(-way * (0.07 - 0.03 * u) + X * w * 0.4)
            P.color.append((0, 0, 1, 1))
            P.show.append(show(p))
    faces = []
    for i in range(n - 1):
        a, b = first + i * 12, first + (i + 1) * 12
        faces += [(a + k, a + (k + 1) % 12, b + (k + 1) % 12, b + k) for k in range(12)]
    faces_out(P, faces + [tuple(range(first, first + 12))[::-1], tuple(range(first + (n - 1) * 12, first + n * 12))])


def sail(kind, plain):
    """From between its wings, over its back, dipping, then on as a paddle to the tail ball; and a small
    fin under the tail. Cut in two where the tail joins, so that it wags along."""
    tall, paddle, ribs = KINDS[kind]["sail"]
    base, mid, r_at = tail_mid(kind)
    up = lambda t: Vector((0, *(lambda g: (-g.z, g.y))((mid(min(1, t + 0.02)) - mid(max(0, t - 0.02))).normalized())))
    over = [surface(plain, (0, y, 0.95), (0, y, 0.4))[0] for y in (-0.02 + 0.42 * i / 40 for i in range(41))]
    over += [base + mid(t) + up(t) * r_at(t) for t in (0.20 + 0.79 * i / 40 for i in range(41))]
    for _ in range(30):   # (evened out where the back turns into the tail)
        over = [over[0]] + [q * 0.5 + (o + e) * 0.25 for o, q, e in zip(over, over[1:], over[2:])] + [over[-1]]
    over = evenly([Vector((0, q.y, q.z)) for q in over], COLUMNS)
    N = len(over) - 1
    way = Vector((0, 0.30, 1.0)).normalized()

    def high(t):
        on = tall * math.sin(math.pi * min(1.0, t / SAIL_END) ** 0.92) ** 0.50 * (1 - 0.055 * math.sin(math.pi * ribs * t / SAIL_END) ** 2) if t < SAIL_END else 0.0
        return on + paddle * math.sin(math.pi * max(0.0, min(1.0, (t - 0.50) / 0.56))) ** 0.8
    tops = [q + way * high(i / N) for i, q in enumerate(over)]

    def striped(p):   # a colored rim, and a soft stripe along each spine
        q = Vector((0, p.y, p.z))
        i = min(range(N + 1), key=lambda i: abs((q - over[i]).cross(way).x))
        t = i / N
        f = (ribs * t / SAIL_END) % 1.0
        above = (q - over[i]).dot(way) / max(0.02, (tops[i] - over[i]).length)
        stripe = 0.85 * ease(min(f, 1 - f), 0.24, 0.08) * ease(above, 0.10, 0.65) if t < SAIL_END * 0.98 else 0.0
        return max(stripe, ease((tops[i] - q).length, 0.11, 0.02))
    cut = min(range(N + 1), key=lambda i: abs(over[i].y - base.y))
    back, tail = Part("Evo_%s_Sail" % kind), Part("Evo_%s_TailSail" % kind, "tail")
    fin(back, over[:cut + 1], tops[:cut + 1], way, 0.030, striped)
    fin(tail, over[cut:], tops[cut:], way, 0.030, striped, base)
    low, down = [base + mid(t) - up(t) * r_at(t) for t in (0.34 + 0.62 * i / 40 for i in range(41))], Vector((0, 0.35, -1)).normalized()
    ends = [q + down * 0.135 * math.sin(math.pi * (0.04 + 0.84 * i / 40)) ** 0.8 for i, q in enumerate(low)]
    fin(tail, low, ends, down, 0.030, lambda p: ease(min((q - p).length for q in ends), 0.14, 0.02), base)
    tail.joins = back
    return [back, tail]


def dome(P, at, out, r, high, show):
    """A rounded bump of armor standing on the skin."""
    turn, first = Vector((0, 0, 1)).rotation_difference(out).to_matrix(), len(P.to)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        k = 1.0 - 0.42 * max(0.0, z)   # (a soft point)
        q = turn @ Vector((x * r * k, y * r * k, z * high))
        P.to.append(at + q)
        P.root.append(at)
        P.small.append(q * 0.12 - out * 0.05)
        P.color.append((0, G["ramp"]((0.34 - z) * 0.25), 0, 1) if P.on == "body" else (0, 0, 0, 1))   # (a darker ring where each sits in the skin)
        P.show.append(show(at + q, z))
    bm.verts.index_update()
    P.faces += [tuple(v.index + first for v in f.verts) for f in bm.faces]
    bm.free()


def armor(kind, plain, tail):
    d = KINDS[kind]
    front, back, on_tail = Part("Evo_%s_ArmorFront" % kind), Part("Evo_%s_Armor" % kind), Part("Evo_%s_TailArmor" % kind, "tail")
    for deg, y, r, high in d["armor"]:
        q = math.radians(deg)
        hit, n = surface(plain, (math.sin(q) * 1.0, y, 0.52 + math.cos(q) * 1.0), (0, y, 0.52))
        n = (n + Vector((0, 0.22, 0.05))).normalized()
        dome(front if y < 0.20 else back, hit - n * 0.012, n, r, high, lambda p, z: ease(z, 0.36, 0.80))
    _base, mid, _r = tail_mid(kind)
    end = mid(1.0) + (mid(1.0) - mid(0.86)).normalized() * d["ball"] * 0.6
    for t, r in d["tail_armor"]:
        hit, n = surface(tail, mid(t) + Vector((0, 0, 0.5)), mid(t))
        dome(on_tail, hit - n * 0.010, (n + Vector((0, 0.18, 0))).normalized(), r, r * 1.05,
             lambda p, z: max(ease(p.dot(end) / end.length_squared, 1.0 - accents.TAIL, 0.97), ease(z, *accents.TIPS)))
    return [front, back, on_tail]


def webs(kind):
    """The skin between its toes, a leg at a time (from the hip), like the triceratops's: tucked inside the foot."""
    more, h = KINDS[kind]["web"], G["GROWN"]["hip"]
    fx = G["GROWN"]["leg"][2]
    fy, fz = fx * 1.20, fx * 0.80
    A, out = T.TOE_SPREAD(more), []
    for n in G["BABY"]["legs"]:
        P = Part("Evo_%s_Web%s" % (kind, n), "Leg" + n)
        for i in range(T.FAN + 1):
            a = -A * 1.12 + 2 * A * 1.12 * i / T.FAN
            near = min(abs(a - q) for q in (-A, 0, A)) / (A / 2)   # 0 at a toe, 1 halfway between two
            d = toe_way(a)
            base = Vector((d.x * fx, -0.014 + d.y * fy, 0))
            far = more + 0.028 - 0.034 * min(1.0, near) ** 2 * (3 - 2 * min(1.0, near))
            for t, z in ((-0.5, 0.105), (0.0, 0.082), (0.5, 0.054), (0.88, 0.036), (1.0, 0.020), (0.9, 0.004), (-0.5, 0.002)):
                p = base + d * (far * t if t > 0 else 0.05 * t)
                p.z = z
                b = math.atan2(p.x / fx, -(p.y + 0.014) / fy) * 0.62 / A
                r = min(math.hypot(p.x / fx, (p.y + 0.014) / fy), 0.88 * math.sqrt(max(0.05, 1 - ((z - fz) / fz) ** 2)))
                small = Vector((math.sin(b) * r * fx, -0.014 - math.cos(b) * r * fy, max(z, 0.008) - h))
                P.to.append(Vector((p.x, p.y, z - h)))
                P.root.append(Vector((0, 0, -h)))
                P.small.append(small - P.root[-1])
                P.color.append((0, 1.0 if 0.5 <= t and near > 0.3 else 0.0, 0, 1))
                P.show.append(1.0 - ease(z, 0.03 * K, accents.FOOT[""] * K))
        rows = [list(range(i, i + 7)) for i in range(0, len(P.to), 7)]
        faces_out(P, [(a[k], b[k], b[(k + 1) % 7], a[(k + 1) % 7]) for a, b in zip(rows, rows[1:]) for k in range(7)] + [tuple(rows[0]), tuple(rows[-1][::-1])])
        out.append(P)
    return out


# ---- All of it ----

def learn(g, body, legs, tail):
    """Works out where everything goes for each kind (after make_models.py's learn_growing), and makes the new parts."""
    global G, K
    G = T.G = g
    K = G["GROWN"]["head"]
    AT.clear()
    skins = G["SKINS"]
    y0, z0, ny, nz, lo, hi = G["CURL"]["plane"]
    at = [v.co.copy() for v in body.data.vertices]
    BODY.update({"faces": skins[0][1], "turns": [T.head_turns(p) for p in at], "sways": [T.head_sways(p) for p in at]})
    ball = next(c for c in tail.children if c.name == "TailBall")
    tail_at = lambda: [G["grown_tail_at"](v.co) for v in tail.data.vertices]
    AT[None] = {"body": skins[0][2], "baby": skins[0][0], "legs": {leg.name: [q - hip_of(None, leg.name[3:]) for q in b] for leg, (_a, _f, b) in zip(legs, skins[1:])},
                "tail": tail_at(), "hips": {n: hip_of(None, n) for n in G["BABY"]["legs"]}}
    size = G["GROWN"]["ball"] / K / G["BABY"]["tail_ball"]
    parts = []
    for kind in KEYS:
        d = KINDS[kind]
        A = AT[kind] = {"body": body_of(kind, body, AT[None]["body"]), "legs": {leg.name: leg_of(kind, leg, AT[None]["legs"][leg.name]) for leg in legs},
                        "hips": {n: hip_of(kind, n) for n in G["BABY"]["legs"]}, "ball": ball_of(kind, [v.co.copy() for v in ball.data.vertices], size)}
        with numbers(kind):
            A["tail"] = tail_at()
            plain = sculpt()
        if "crest" in d:
            parts.append((kind, crest(kind, plain)))
        if "horns" in d:
            parts.append((kind, horns(kind, plain)))
        if "gills" in d:
            parts.append((kind, gills(kind)))
        if "sail" in d:
            parts += [(kind, p) for p in sail(kind, plain)]
        if "armor" in d:
            o = temp("KindTail", [q * K for q in A["tail"]], [tuple(f.vertices) for f in tail.data.polygons])
            parts += [(kind, p) for p in armor(kind, plain, o)]
            gone(o)
        if "web" in d:
            parts += [(kind, p) for p in webs(kind)]
        gone(plain)
    return [make(kind, P, tail, legs) for kind, P in parts]


def riders(kind, P):
    """For each of a part's points: how far its root is from there on the grown blob and on every other
    kind, and how far that spot goes along as the head curls up and swings."""
    pick = {"body": lambda A: A["body"], "tail": lambda A: A["tail"]}.get(P.on, lambda A: A["legs"][P.on])
    mine = pick(AT[kind])
    kd = KDTree(len(mine))
    for i, q in enumerate(mine):
        kd.insert(q, i)
    kd.balance()
    known, out = {}, []
    for r in P.root:
        key = tuple(round(c, 5) for c in r)
        if key not in known:
            near = kd.find_n(r / K, 12)
            w = [1.0 / (0.01 + dist) ** 2 for _c, _i, dist in near]
            mean = lambda v: sum((v[i] * q for (_c, i, _d), q in zip(near, w)), v[0] * 0.0) / sum(w)
            here = mean(mine)
            known[key] = ({k: mean(pick(AT[k])) - here for k in (None, *KEYS) if k != kind},
                          mean(BODY["turns"]) if P.on == "body" else 0.0, mean(BODY["sways"]) if P.on == "body" else 0.0)
        out.append(known[key])
    return out


def make(kind, P, tail, legs):
    """The part itself: as it's tucked away on the grown blob, with its shape for each kind."""
    ride = riders(kind, P)
    to = [q / K for q in P.to]
    if P.on.startswith("Leg"):   # (from the hip: the foot's as far down as the leg is long)
        ride = [({k: Vector((0, 0, (lift_of(kind) - lift_of(k)) / K)) for k in (None, *KEYS) if k != kind}, 0.0, 0.0)] * len(to)
    now = [(r + s) / K + by[None] for r, s, (by, _t, _s) in zip(P.root, P.small, ride)]
    if P.joins:   # (so that no crack shows in between while it's half grown)
        off, n = Vector(G["GROWN"]["tail"][0]) / K, 12
        by_ = [q - off - p for q, p in zip(P.joins.now[-n:], now[:n])]
        for i in range(n * 12):
            now[i] = now[i] + by_[i % n] * ease(12 - i // n, 0, 12)
    P.now = now
    me = bpy.data.meshes.new(P.name)
    me.from_pydata([tuple(p) for p in to], [], P.faces)
    for f in me.polygons:
        f.use_smooth = True
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(P.color):
        col.data[i].color = c
    paint_uvs(me, [(s, 0.0) for s in P.show])
    o = bpy.data.objects.new(P.name, me)
    bpy.context.scene.collection.objects.link(o)
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = 0
    G["material"](o, "Skin")
    for v, p in zip(me.vertices, now):
        v.co = p
    o["for"] = kind
    shapes = {k: [p + by[k] - by[None] for p, (by, _t, _s) in zip(now, ride)] for k in KEYS if k != kind}
    shapes[kind] = to
    turns, sways = [t for _b, t, _s in ride], [s for _b, _t, s in ride]
    if P.name.split("_")[2] in ("Crest", "Horns", "Gills"):   # (hard on the head)
        turns = sways = [1.0] * len(to)
    if P.on == "body":
        o.shape_key_add(name="Basis", from_mix=False)
        for name, move in (("curl", asleep), ("swing_a", swinging), ("swing_b", swinging_b)):
            key = o.shape_key_add(name=name, from_mix=False)
            for i, p in enumerate(now):
                key.data[i].co = move(p, (turns if name == "curl" else sways)[i])
    for k in KEYS:
        add_keys(o, now, k, shapes[k], turns, sways)
    if P.on != "body":
        o.parent = tail if P.on == "tail" else next(leg for leg in legs if leg.name == P.on)
    return o


def paint_uvs(me, uv):
    lay = me.uv_layers.get("Paint") or me.uv_layers.new(name="Paint")
    for loop in me.loops:
        x, y = uv[loop.vertex_index]
        lay.data[loop.index].uv = (x, 1.0 - y)   # (glTF counts from the other end)


def asleep(p, w):
    return G["grown_asleep"](p, w)


def swinging(p, w):
    m = G["grown_move"]()
    return T.swings(p - m, w) + m


def swinging_b(p, w):
    m = G["grown_move"]()
    s, b = G["SWING"], G["SWING_B"]
    q = p - m
    return Vector((q.x, q.y - w * b * (q.y - s["pivot"][0]), q.z - w * b * (q.z - s["pivot"][1]))) + m


def add_keys(obj, P, kind, to, turns, sways, curl=asleep, swing=swinging):
    """One kind's shape keys for something: P: its points on the grown blob; to: where they go."""
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)
    co = lambda i: obj.data.vertices[i].co
    moves = {"lean": [q - p for p, q in zip(P, to)], "curl": [T.affine(p, q, w, curl) if w else Vector() for p, q, w in zip(P, to, turns)],
             "swing": [T.affine(p, q, w, swing) if w else Vector() for p, q, w in zip(P, to, sways)]}
    if max(d.length for d in moves["lean"]) < LEAST["lean"]:
        return
    for what, by in moves.items():
        if max(d.length for d in by) < LEAST[what]:
            continue
        key = obj.shape_key_add(name="lean_" + kind + ("" if what == "lean" else "_" + what), from_mix=False)
        for i, d in enumerate(by):
            key.data[i].co = co(i) + d


def shape_skin(body, legs, tail, wings):
    """The keys of the dino itself (after its curl, swing and "grown" ones), and its paint."""
    ball = next(c for c in tail.children if c.name == "TailBall")
    for kind in KEYS:
        A = AT[kind]
        add_keys(body, AT[None]["body"], kind, A["body"], BODY["turns"], BODY["sways"])
        for o, a, b in [(leg, AT[None]["legs"][leg.name], A["legs"][leg.name]) for leg in legs] + [(tail, AT[None]["tail"], A["tail"]),
                        (ball, [v.co.copy() for v in ball.data.vertices], A["ball"])]:
            add_keys(o, a, kind, b, [0.0] * len(a), [0.0] * len(a))
    # Swim's dots and Run's streaks, on its sides.
    out = [(0.0, 0.0)] * len(body.data.vertices)
    for j, (kind, what) in enumerate((("swim", "dots"), ("run", "streaks"))):
        P = [q * K for q in AT[kind]["body"]]
        o = temp("KindSkin", P, BODY["faces"])
        spots = [(surface(o, (s * 0.9, y, z), (0, y, z))[0], (0.12, long, high)) for y, z, long, high in KINDS[kind][what] for s in (-1, 1)]
        gone(o)
        for i, p in enumerate(P):
            v = max(ease(math.sqrt(sum(((p[q] - c[q]) / r[q]) ** 2 for q in range(3))), 1.25, 0.75) for c, r in spots)
            if v > 0.0:
                out[i] = (-v, out[i][1]) if j == 0 else (out[i][0], -v)
    paint_uvs(body.data, out)
    # The kite's far end, and the tips of Fly's wings.
    reach = max(q.length for q in AT["fly"]["ball"])
    paint_uvs(ball.data, [(0.0, -0.85 * ease(q.length / reach, 0.55, 0.98)) for q in AT["fly"]["ball"]])
    for w in wings:
        far = max((v.co for v in w.data.vertices), key=lambda c: c.length)
        paint_uvs(w.data, [(-0.9 * ease(v.co.dot(far) / far.length_squared, 0.62, 0.98), 0.0) for v in w.data.vertices])


def shape_clothes(gear, legs, no_turn=()):
    """What it wears goes along with the skin under it. no_turn: what doesn't move as it curls up (neckwear)."""
    skins, was = G["SKINS"], list(G["SKINS"])
    grown = lambda g: [k.co.copy() for k in g.data.shape_keys.key_blocks["grown"].data]
    head = Vector((0, -0.42, 1.05))
    legfaces = {leg.name: [tuple(p.vertices) for p in leg.data.polygons] for leg in legs}
    base = [(AT[None]["body"], BODY["faces"])] + [([q + AT[None]["hips"][leg.name[3:]] for q in AT[None]["legs"][leg.name]], legfaces[leg.name]) for leg in legs]
    kd = KDTree(len(AT[None]["body"]))
    for i, p in enumerate(AT[None]["body"]):
        kd.insert(p, i)
    kd.balance()
    for kind in KEYS:
        A = AT[kind]
        skins[:] = [(*base[0], A["body"])] + [(*b, [q + A["hips"][leg.name[3:]] for q in A["legs"][leg.name]]) for b, leg in zip(base[1:], legs)]
        for g in gear:
            n = g.name[4:]
            if n in G["HEADWEAR"] and g.name.startswith("Acc_"):   # (the head doesn't change: the game moves these)
                deg = TIP.get(n, {}).get(kind)
                if deg:
                    P = [v.co + g.location for v in g.data.vertices]
                    turn = Matrix.Rotation(math.radians(deg), 3, "X")
                    add_keys(g, P, kind, [head + turn @ (p - head) for p in P], [1.0] * len(P), [1.0] * len(P), T.curls, T.swings)
                continue
            if g.parent and g.parent.name.startswith("Leg"):   # (trouser legs: they ride on the leg)
                i = 1 + [leg.name for leg in legs].index(g.parent.name)
                hip0, hip = G["BABY"]["legs"][g.parent.name[3:]], A["hips"][g.parent.name[3:]]
                off = g.matrix_world.translation - Vector((*hip0, G["BABY"]["hip_z"]))
                hip1 = AT[None]["hips"][g.parent.name[3:]]
                P = [q + off + hip1 for q in grown(g)]
                at = G["grown_cloth"](g, None, i, P)
                add_keys(g, P, kind, [q - hip + hip1 for q in at], [0.0] * len(P), [0.0] * len(P))
                continue
            loc = g.location
            P = [q + loc for q in grown(g)]
            stand = [v.co + loc for v in g.data.vertices]
            if n == "snail_shell":   # (a hard thing: all of it moves like the skin it sits on)
                seat = min(P, key=lambda p: (p - Vector((0, 0.10, 0.70))).length)
                by = sum((A["body"][i] - AT[None]["body"][i] for _c, i, _d in kd.find_n(seat, 40)), Vector()) / 40
                add_keys(g, P, kind, [p + by for p in P], [0.0] * len(P), [0.0] * len(P))
                continue
            turns = [0.0] * len(P) if n in no_turn else [T.head_turns(p) for p in stand]
            add_keys(g, P, kind, G["grown_cloth"](g, None, 0, P), turns, [T.head_sways(p) for p in stand])
    skins[:] = was


def shape_tail_bits(o):
    """A dragon's spines along its tail (points from where the tail joins; it has its "grown" shape already)."""
    off = o.matrix_world.translation - Vector(G["BABY"]["tail_base"])
    P = [G["grown_tail_at"](v.co + off) for v in o.data.vertices]
    for kind in KEYS:
        with numbers(kind):
            to = [G["grown_tail_at"](v.co + off) for v in o.data.vertices]
        add_keys(o, P, kind, to, [0.0] * len(P), [0.0] * len(P))


def write():
    """models/blob_evolutions.json: how far the parts that aren't skin go from where they are on the grown
    blob, for the game (in the models' own axes)."""
    g = lambda q: [round(q[0], 4), round(q[2], 4), round(-q[1], 4)]

    def box(P):   # how far a body reaches: to the side, front, back, up
        P = np.array([p[:] for p in P])
        lo, hi = P.min(0), P.max(0)
        return [round(float(q), 4) for q in (max(-lo[0], hi[0]), -lo[1], -hi[1], hi[2])]

    def ball(kind):
        with numbers(kind):
            a, b, bend, _r = G["GROWN"]["tail"]
            to, bend = Vector(b) - Vector(a), Vector(bend)
            t = G["TAIL_AT"][3]
            last = (to - (to * t + bend * math.sin(math.pi * t))).normalized()
            return Vector(a) / K, (to + last * G["GROWN"]["ball"] * 0.6) / K

    def wing(kind):
        with numbers(kind):
            y, z = G["GROWN"]["shoulder"]
        o = temp("KindSkin", AT[kind]["body"], BODY["faces"])
        hit, n = surface(o, (0.9, y / K, z / K), (0, y / K, z / K))
        gone(o)
        return hit - n * 0.025
    out = {"box": box(AT[None]["body"]), "baby": box(AT[None]["baby"])}
    (tail0, ball0), wing0 = ball(None), wing(None)
    for kind in KEYS:
        d, A = dict(TODAY, **KINDS[kind]), AT[kind]
        tail, end = ball(kind)
        by = wing(kind) - wing0
        out[kind] = {"lift": round(d["lift"] / K, 4), "tail": g(tail - tail0), "ball": g(end - ball0), "box": box(A["body"]), "shell": [0.0, 0.0, 0.0],
                     "wing_size": d["wing"], "wing_lean": round(math.radians(d["lean"]), 4), "WingR": g(by), "WingL": g(Vector((-by.x, by.y, by.z)))}
        for n in G["BABY"]["legs"]:
            out[kind]["Leg" + n] = g(A["hips"][n] - AT[None]["hips"][n])
    json.dump(out, open(os.path.join(G["OUT"], "blob_evolutions.json"), "w", newline="\n"), indent=1)
