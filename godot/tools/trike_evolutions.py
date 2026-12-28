"""The triceratops's second evolutions (README "Second evolutions"): four shapes it leans toward as
it trains, Swim, Fly, Run and Power, on the one model. make_models.py calls this while it builds
the triceratops.

NUMBERS says what each looks like (the owner's picks, concepts/trike_evolutions_dynamic). Each is
sculpted on its own from them, and today's skin is laid onto it point by point: its shape key,
"lean_<stat>". They add up, so a dino can be any amount of each. Two more go with every one:
"lean_<stat>_curl" and "lean_<stat>_swing", what leaning changes about curling up asleep and about
swinging the head (a frill swept back has to turn with it). Everything it wears gets them too.

Where the parts go that aren't skin (legs, wings, the tail ball) and how much taller it stands is
written to models/trike_evolutions.json, for the game (scripts/evolved.gd)."""
import json, math, os
from contextlib import contextmanager
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

KEYS = ("swim", "fly", "run", "power")
TODAY = {
    "torso": (0.30, 0.39, 0.24), "chest": (0.25, 0.24, 0.26),   # the body's radii
    "body": {},           # changes to BABY
    "lobes": None,        # its own frill lobes, or TRIKE["lobes"]
    "lift": 0.0,          # longer legs: this much taller
    "swept": 0.0,         # how far back the frill's points stream
    "wing": 1.0, "wing_at": (0.14, 0.66), "lean": 8,
    "even": 0.0,          # the frill: how far the dips between its three lobes are filled in
    "thick": (0.066, 0.058),
    "points": (),                 # little points along its edge: (angle, how far out, half its width)
    "wave": (0, 0.0, 0.0),        # soft puffs along its edge: how many, how far out, how far to and fro
    "spines": (),         # a webbed frill: raised spines (angle, how far out), with skin stretched between
    "dip": 0.0,           # ...how far in the skin's edge dips between two spines
    "studs": (),          # chunky pointed scales round the frill's edge (angle, size)
    "web": 0.0,           # webbed feet: how much further the toes spread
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
NUMBERS = {
    "swim": {"torso": (0.32, 0.44, 0.235), "chest": (0.255, 0.24, 0.255), "even": 1.0, "thick": (0.064, 0.036), "web": 0.082,
             "lobes": ((90, 47, 0.50, 0.03), (0, 45, 0.46, 0.09), (180, 45, 0.46, 0.09)), "dip": 0.095,
             "spines": ((90, 0.64), (57, 0.61), (123, 0.61), (25, 0.58), (155, 0.58), (-6, 0.54), (186, 0.54), (-36, 0.44), (216, 0.44)),
             "body": {"tail_tip": (0, 0.90, 0.74), "tail_r": (0.19, 0.14, 0.09, 0.055, 0.035)}},
    "fly": {"torso": (0.268, 0.375, 0.222), "chest": (0.25, 0.255, 0.265), "lift": 0.03,
            "lobes": ((90, 47, 0.53, -0.05), (12, 48, 0.53, 0.05), (168, 48, 0.53, 0.05)),
            "even": 0.35, "thick": (0.060, 0.040), "wave": (9, 0.062, 0.055), "wing": 1.38, "wing_at": (0.185, 0.665), "lean": 18,
            "body": {"leg_r": 0.097, "foot": (0.108, 0.140, 0.096), "tail_tip": (0, 0.78, 0.86), "tail_r": (0.165, 0.11, 0.065, 0.04, 0.028)}},
    "run": {"torso": (0.236, 0.41, 0.198), "chest": (0.215, 0.235, 0.25), "lift": 0.085, "even": 0.5, "thick": (0.062, 0.034), "swept": 0.075,
            "points": ((90, 0.17, 13), (58, 0.145, 12), (122, 0.145, 12), (26, 0.14, 12), (154, 0.14, 12), (-6, 0.12, 12), (186, 0.12, 12)),
            "body": {"leg_r": 0.088, "foot": (0.104, 0.142, 0.092), "haunch": (0.112, 0.145, 0.14), "thigh": (0.130, 0.185, 0.175), "shoulders": ((0, -0.10, 0.64), (0.172, 0.20, 0.16)),
                     "tail_tip": (0, 0.98, 0.70), "tail_r": (0.165, 0.11, 0.07, 0.042, 0.03)}},
    "power": {"torso": (0.40, 0.425, 0.30), "chest": (0.345, 0.27, 0.30), "thick": (0.084, 0.082), "even": 0.35,
              "studs": ((90, 1.2), (61, 1.0), (119, 1.0), (31, 0.95), (149, 0.95), (3, 1.1), (177, 1.1), (-25, 0.85), (205, 0.85)),
              "lobes": ((90, 47, 0.53, -0.05), (0, 45, 0.50, 0.08), (180, 45, 0.50, 0.08)), "wing_at": (0.17, 0.72),
              "body": {"leg_r": 0.142, "foot": (0.155, 0.178, 0.112), "haunch": (0.178, 0.18, 0.175), "shoulders": ((0, -0.08, 0.66), (0.25, 0.22, 0.185)),
                       "legs": {"FL": (-0.285, -0.20), "FR": (0.285, -0.20), "BL": (-0.28, 0.31), "BR": (0.28, 0.31)},
                       "tail_r": (0.21, 0.15, 0.10, 0.062, 0.04)}},
}
HORN_ROWS, HORN_ROUND = 20, 14   # points along a horn, and round it
FAN = 28                         # steps across the skin between a foot's toes
LEAST = {"lean": 0.002, "curl": 0.004, "swing": 0.006}   # m: what moves nothing further than this is left out (a smaller download)

G = None        # make_models.py's own things
V = dict(TODAY)
AT = {}         # kind (None: today's) -> where everything is
TODAY_TOES = {}
SKIN = []       # …and all of it
BARE = ()       # the body under the frill: its points, and how they lie


@contextmanager
def numbers(kind):
    """make_models.py's numbers, changed to a kind's for a while."""
    global V
    mine = NUMBERS.get(kind, {})
    keep = [(d, dict(d)) for d in (G["BABY"], G["TRIKE"], G["TOES"])]
    old_frill, old_v = G["frill"], V
    V = dict(TODAY, **mine)
    G["BABY"].update(V["body"])
    G["TRIKE"]["lumps"] = (V["torso"], V["chest"])
    if V["lobes"]:
        G["TRIKE"]["lobes"] = V["lobes"]
    if kind:
        G["frill"] = frill
    try:
        yield
    finally:
        for d, was in keep:
            d.clear()
            d.update(was)
        G["frill"], V = old_frill, old_v


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


# ---- The frill ----

def edge_of(deg):
    """The frill's edge at this angle: how far out, and y."""
    T = G["TRIKE"]
    r0, y0 = T["rim"][1:]
    out, y = r0, y0
    for a, w, far, back in T["lobes"]:
        k = math.sqrt(max(0.0, 1.0 - ((deg - a) / w) ** 2))
        if k > 0.0:
            out, y = r0 + (far - r0) * k, y0 + (back - y0) * k
    # One smooth fan through the tips of the lobes.
    top, side = T["lobes"][0], T["lobes"][1]
    up = smooth(1 - abs(deg - 90) / 90)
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
    T = G["TRIKE"]
    (fx, fy, fz), (frx, frz) = T["face"]
    cx, cz = T["rim"][0]
    out, y = edge_of(deg)
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    a, b = Vector((fx + frx * c, fy, fz + frz * s)), Vector((cx + out * c, y, cz + out * s))
    return a.lerp(b, t) + Vector((c, 0, s)) * (T["bulge"][0] + (T["bulge"][1] - T["bulge"][0]) * max(0.0, s) ** 2) * math.sin(math.pi * min(1.0, t) ** 0.8)


def frill(m):
    n = 150
    for i in range(n + 1):
        deg = -45 + 270 * i / n
        for j in range(11):
            t = j / 10
            G["ball"](m, on_frill(deg, t), V["thick"][0] + (V["thick"][1] - V["thick"][0]) * t, stiffness=1.0)
    for deg, _ in V["spines"]:
        for j in range(26):
            t = 0.30 + 0.72 * j / 25
            G["ball"](m, on_frill(deg, t), 0.066 - 0.016 * t, stiffness=1.6)


DEGS, TS = np.linspace(-45, 225, 541), np.linspace(0, 1, 41)


def sheet():
    """The middle of the frill as a grid (angle by how far out): each spot, and its own directions there
    (out along the frill, round its edge, and off its face), with how thick it is."""
    P = np.array([[on_frill(d, t)[:] for t in TS] for d in DEGS])
    unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
    u = unit(np.gradient(P, axis=1))
    # (round it: the way it goes on the whole, not up and down each little point)
    a = np.radians(DEGS)
    v = np.stack([-np.sin(a), np.zeros_like(a), np.cos(a)], 1)[:, None, :]
    v = unit(v - u * (v * u).sum(-1, keepdims=True))
    return P, u, v, np.cross(u, v), V["thick"][0] + (V["thick"][1] - V["thick"][0]) * TS


# ---- Laying today's skin onto each kind ----

def body_mesh(bare=False):
    m = G["meta_object"]("Kind", resolution=G["BABY"]["res"])
    G["body_elements"](m, species="triceratops", bare=bare)
    return G["to_mesh"](m)


def lumps():
    """The lumps the body is made of (no frill): their middles and radii."""
    m = G["meta_object"]("Lumps")
    G["body_elements"](m, species="triceratops", bare=True)
    out = [(e.co[:], [r * e.radius * G["SURFACE"] for r in (e.size_x, e.size_y, e.size_z)]) for e in m.data.elements]
    bpy.data.objects.remove(m, do_unlink=True)
    return np.array([a for a, _ in out]), np.array([b for _, b in out])


def points_of(mesh, what="co"):
    a = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get(what, a)
    return a.reshape(-1, 3)


def tree_of(mesh):
    return BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons])


def carried(P, a, b):
    """Points moved along with the lumps they belong to."""
    (ca, ra), (cb, rb) = a, b
    out = np.zeros_like(P)
    for i in range(0, len(P), 2000):
        d = P[i:i + 2000, None, :] - ca[None]
        w = np.exp(-2.6 * ((d / ra[None]) ** 2).sum(2)) + 1e-12
        w /= w.sum(1, keepdims=True)
        out[i:i + 2000] = (w[:, :, None] * (cb[None] + d * (rb / ra)[None])).sum(1)
    return out


def evened(D, E, many, times, keep=0.5):
    for _ in range(times):
        S = np.zeros_like(D)
        np.add.at(S, E[:, 0], D[E[:, 1]])
        np.add.at(S, E[:, 1], D[E[:, 0]])
        D = D * keep + S / many * (1 - keep)
    return D


def normals(P, tris):
    n = np.cross(P[tris[:, 1]] - P[tris[:, 0]], P[tris[:, 2]] - P[tris[:, 0]])
    out = np.zeros_like(P)
    for k in range(3):
        np.add.at(out, tris[:, k], n)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def lay(mesh, guess, target, name):
    """Lays a mesh, near `guess` already, onto a kind's own sculpture."""
    P = points_of(mesh)
    mesh.calc_loop_triangles()
    tris = np.array([t.vertices[:] for t in mesh.loop_triangles])
    E = np.array([e.vertices[:] for e in mesh.edges])
    many = np.bincount(E.ravel(), minlength=len(P))[:, None]
    tree = tree_of(target.data)

    def gap(Q, reach):
        N, D = normals(Q, tris), np.zeros_like(Q)
        for i, q in enumerate(Q):
            q, n, best = Vector(q), Vector(N[i]), None
            for co, no, _f, dist in tree.find_nearest_range(q, reach):
                if no.dot(n) > 0.1 and (best is None or dist < best[1]):
                    best = (co, dist)
            D[i] = np.array((best[0] if best else tree.find_nearest(q)[0])[:]) - Q[i]
        return D
    Q = evened(guess - P, E, many, 2) + P
    for times in (5, 2, 1):
        Q = Q + evened(gap(Q, 0.10), E, many, times)
    Q = Q + gap(Q, 0.05) * 0.9
    face = np.linalg.norm(Q - P, axis=1) < 0.004   # (what doesn't change isn't touched: the eyes sit just so in the face)
    for go in range(40):   # (where it's folded over itself, it's pulled straight, bit by bit)
        n, a = normals(Q, tris), np.cross(Q[tris[:, 1]] - Q[tris[:, 0]], Q[tris[:, 2]] - Q[tris[:, 0]])
        a /= np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-12)
        fold = np.zeros(len(Q), bool)
        fold[tris[(np.einsum("ij,ikj->ik", a, n[tris]).min(axis=1) < 0.1)]] = True
        if not (fold & ~face).any():
            break
        for _ in range(1 + go // 15):
            fold[E[fold[E].any(axis=1)]] = True
        fold &= ~face
        Q = np.where(fold[:, None], evened(Q, E, many, 1, 0.3), Q)
        if go % 8 == 7:
            Q = np.where(fold[:, None], Q + gap(Q, 0.05) * 0.6, Q)
    # How well it fits: how far the sculpture's own points are from it, and faces that came out inside out.
    mine = BVHTree.FromPolygons([Vector(q) for q in Q], [tuple(map(int, t)) for t in tris])
    far = np.array([mine.find_nearest(v.co)[3] for v in target.data.vertices])
    a = np.cross(Q[tris[:, 1]] - Q[tris[:, 0]], Q[tris[:, 2]] - Q[tris[:, 0]])
    n = normals(Q, tris)
    bad = int(((a * n[tris[:, 0]]).sum(1) < 0).sum())
    print("LAID %s: off by %.1f mm on the whole, %.1f mm at the worst 1%%, %.1f mm at most; %d faces turned over" % (name, far.mean() * 1000, np.percentile(far, 99) * 1000, far.max() * 1000, bad))
    return Q


def finer(body, longest=0.0165):
    """More points on the outer half of the frill, for the points and spines it may grow."""
    P0 = sheet()[0]
    rim = KDTree(P0.shape[0] * 16)
    for k, p in enumerate(P0[:, 25:].reshape(-1, 3)):
        rim.insert(p, k)
    rim.balance()
    bm = bmesh.new()
    bm.from_mesh(body.data)
    on = lambda v: G["frill_weight"](v.co) > 0.9 and rim.find(v.co)[2] < 0.075
    want = {v for v in bm.verts if on(v)}
    edges = [e for e in bm.edges if e.verts[0] in want and e.verts[1] in want and e.calc_length() > longest]
    bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, smooth=0.0)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    for f in bm.faces:
        f.smooth = True
    was = len(body.data.vertices)
    bm.to_mesh(body.data)
    bm.free()
    print("FINER frill: %d points, was %d" % (len(body.data.vertices), was))


# ---- Legs, horns, scales ----

def fan(h):
    """The skin between a swim one's toes: a small fan with a dip between toe and toe, its points
    row by row (from the foot's middle, h above the ground) and which are the shaded skin itself."""
    more, (fx, fy, _fz) = V["web"], G["BABY"]["foot"]
    A = TOE_SPREAD(more)
    pts, shade = [], []
    for i in range(FAN + 1):
        a = -A * 1.12 + 2 * A * 1.12 * i / FAN
        near = min(abs(a - q) for q in (-A, 0, A)) / (A / 2)   # 0 at a toe, 1 halfway between two
        d = Vector((math.sin(a), -math.cos(a), 0))
        base = Vector((d.x * fx, -0.008 + d.y * fy, 0))
        far = more + 0.028 - 0.034 * min(1.0, near) ** 2 * (3 - 2 * min(1.0, near))
        for t, z in ((-0.5, 0.105), (0.0, 0.082), (0.5, 0.054), (0.88, 0.036), (1.0, 0.020), (0.9, 0.004), (-0.5, 0.002)):
            p = base + d * (far * t if t > 0 else 0.05 * t)
            pts.append(Vector((p.x, p.y, -h + z)))
            shade.append(0.5 <= t and near > 0.3)
    return pts, shade


def TOES_TODAY():
    return G["TOES"]["around"]


def TOE_SPREAD(more):
    return 0.62 + more * 1.9


def toe_points(h, leg, toes):
    """Where a swim one's toes go: each of today's (make_models.py's add_toes), pressed a little
    flatter and moved out to the edge of the web. Point by point, as `toes` lists them."""
    more, (fx, fy, _fz) = V["web"], G["BABY"]["foot"]
    nbrs = {i: [] for i in toes}
    for e in leg.data.edges:
        a, b = e.vertices
        if a in nbrs and b in nbrs:
            nbrs[a].append(b)
            nbrs[b].append(a)
    left, balls = set(toes), []
    while left:
        ball = [left.pop()]
        for i in ball:
            new = [j for j in nbrs[i] if j in left]
            left.difference_update(new)
            ball += new
        balls.append(ball)
    co = lambda i: leg.data.vertices[i].co
    mids = [sum((co(i) for i in b), Vector()) / len(b) for b in balls]
    out = {}
    for (b, mid), a0, a in zip(sorted(zip(balls, mids), key=lambda q: q[1].x), (-1, 0, 1), (-TOE_SPREAD(more), 0.0, TOE_SPREAD(more)), strict=True):
        d = Vector((math.sin(a), -math.cos(a), 0))
        c = Vector((d.x * (fx + more), -0.008 + d.y * (fy + more), -h + 0.036))
        back, turn = Matrix.Rotation(a0 * TODAY_TOES["around"] * 0.6, 3, "Z"), Matrix.Rotation(-a * 0.8, 3, "Z")
        for i in b:
            q = back @ (co(i) - mid)
            q = Vector((q.x / TODAY_TOES["size"][0], q.y / TODAY_TOES["size"][2], q.z / TODAY_TOES["size"][1])).normalized()
            out[i] = c + turn @ Vector((q.x * 0.033, q.y * 0.040, q.z * 0.028))
    return [out[i] for i in toes]


def reds(o):
    return [i for i, c in enumerate(o.data.color_attributes["Col"].data) if c.color[0] > 0.5]


def web_leg(leg, hip):
    """Tucks the skin between its toes inside a leg's foot, for when it leans toward Swim."""
    with numbers("swim"):
        pts, shade = fan(hip[2])
    fx, fy, fz = G["BABY"]["foot"]
    spread = TOES_TODAY() / TOE_SPREAD(NUMBERS["swim"]["web"])

    def tucked(p):   # (just under the skin of the foot, so it grows out along with the toes)
        z = p.z + hip[2]
        a = math.atan2(p.x / fx, -(p.y + 0.008) / fy) * spread
        r = min(math.hypot(p.x / fx, (p.y + 0.008) / fy), 0.90 * math.sqrt(max(0.05, 1 - ((z - fz) / fz) ** 2)))
        return Vector((math.sin(a) * r * fx, -0.008 - math.cos(a) * r * fy, max(z, 0.006) - hip[2]))
    n = len(leg.data.vertices)
    bm = bmesh.new()
    bm.from_mesh(leg.data)
    col = bm.verts.layers.float_color.get("Col")
    vs = []
    for p, dark in zip(pts, shade):
        v = bm.verts.new(tucked(p))
        v[col] = (0, 0, 0, 0.0 if dark else 1.0)   # (alpha: shaded only as it leans that way, toon_dino.gdshader's "grown")
        vs.append(v)
    rows = [vs[i:i + 7] for i in range(0, len(vs), 7)]
    made = [bm.faces.new((a[k], b[k], b[k + 1], a[k + 1])) for a, b in zip(rows, rows[1:]) for k in range(6)]
    made += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=made)
    for f in made:
        f.smooth = True
    bm.to_mesh(leg.data)
    bm.free()
    return n   # (where the fan's points start)


def leg_points(leg, k, fan_from, kind):
    """Where a leg's points go, from its hip (which rises with the body)."""
    B0 = dict(G["BABY"])
    TODAY_TOES.update(G["TOES"])
    toes = [i for i in reds(leg) if i < fan_from]
    with numbers(kind):
        B = G["BABY"]
        h = B["hip_z"] + V["lift"]
        x, y = B["legs"][k]
        target = G["dino_leg"]("Kind", (x, y, h), "triceratops", toes=not V["web"])
        web = [toe_points(h, leg, toes), fan(h)[0]] if V["web"] else None
        r, foot, h0 = B["leg_r"] / B0["leg_r"], [a / b for a, b in zip(B["foot"], B0["foot"])], B0["hip_z"]
    P = [v.co.copy() for v in leg.data.vertices]
    guess = []
    for p in P:
        low = smooth((-p.z - h0 * 0.35) / (h0 * 0.4))
        guess.append(Vector((p.x * (r + (foot[0] - r) * low), p.y * (r + (foot[1] - r) * low), p.z * (h / h0 if p.z < 0 else 1.0))))
    skin = [i for i in range(fan_from) if i not in set(toes)]
    out = list(guess)
    red = set(reds(target)) if not web else set()
    if red:   # (the skin settles on the foot, not on its toes)
        bm = bmesh.new()
        bm.from_mesh(target.data)
        bm.verts.ensure_lookup_table()
        to = [target.data.vertices[i].co.copy() for i in sorted(red)]
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in red], context="VERTS")
        bm.to_mesh(target.data)
        bm.free()
    else:
        to = web[0]
    for i, q in G["settle"](leg.data, guess, target, skin).items():
        out[i] = q
    for i, q in zip(toes, to, strict=True):
        out[i] = q
    for i in range(fan_from, len(P)):
        out[i] = web[1][i - fan_from] if web else Vector((P[i].x * foot[0], P[i].y * foot[1], P[i].z + h0 - h))
    bpy.data.objects.remove(target, do_unlink=True)
    return out


def horn_points(line, r0, r1, bend, side):
    """A horn's points, ring by ring along a smooth curve through `line`, evenly."""
    P = [Vector((x * side, y, z)) for x, y, z in line]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    fine = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(24):
            t = k / 24
            fine.append(((i - 1 + t) / (len(P) - 3), 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    fine.append((1.0, P[-2]))
    long = [0.0]
    for (_, a), (_, b) in zip(fine, fine[1:]):
        long.append(long[-1] + (b - a).length)

    def at(f):   # (that far along it: how far through the line, and where)
        want = f * long[-1]
        i = max(1, next((i for i, q in enumerate(long) if q >= want), len(long) - 1))
        k = (want - long[i - 1]) / max(long[i] - long[i - 1], 1e-9)
        return fine[i - 1][0] + (fine[i][0] - fine[i - 1][0]) * k, fine[i - 1][1].lerp(fine[i][1], k)
    n = HORN_ROWS
    spine = [at(i / (n - 1)) for i in range(n)]
    x, out = Vector((1, 0, 0)), []
    for i in range(n + 2):   # (two more rings round off the tip)
        if i >= n:
            e = (0.62, 0.95)[i - n]
            p, r = spine[-1][1] + go * r1 * e, r1 * math.sqrt(1 - e * e)
        else:
            p = spine[i][1]
            go = (spine[min(i + 1, n - 1)][1] - spine[max(i - 1, 0)][1]).normalized()
            r = r1 + (r0 - r1) * (1 - spine[i][0]) ** bend
        x = (x - go * x.dot(go)).normalized()
        y = go.cross(x)
        out += [p + (x * math.cos(math.tau * k / HORN_ROUND) + y * math.sin(math.tau * k / HORN_ROUND)) * r for k in range(HORN_ROUND)]
    return out


def bend_horns(horns, body):
    """The same three horns, with enough points to bend, and each kind's shape for them."""
    for horn, (name, start, toward, tip, r) in zip(horns, G["TRIKE"]["horns"]):
        side = -1 if name == "HornL" else 1
        line = [(tip[0] * side * f, tip[1] * f, tip[2] * f) for f in (0, 0.5, 1)]
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in horn_points(line, r, r * 0.12, 1.0, side)]
        rows = [vs[i:i + HORN_ROUND] for i in range(0, len(vs), HORN_ROUND)]
        for a, b in zip(rows, rows[1:]):
            for k in range(HORN_ROUND):
                bm.faces.new((a[k], a[(k + 1) % HORN_ROUND], b[(k + 1) % HORN_ROUND], b[k]))
        bm.faces.new(rows[0]), bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = True
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        horn.data = me
        G["paint"](horn, G["solid"]((1, 0, 0)))
        G["material"](horn, "Skin")
        horn.shape_key_add(name="Basis", from_mix=False)
        for kind in KEYS:
            _hit, n = G["surface_point"](body, start, toward)
            sit = -n * 0.005   # (these are set a hair deeper)
            key = horn.shape_key_add(name="lean_" + kind, from_mix=False)
            for i, p in enumerate(horn_points(*HORNS[kind]["nose" if name == "HornNose" else "brow"], side)):
                key.data[i].co = p + sit


STUD_ROWS, STUD_ROUND = ((0.0, 1.0), (0.24, 0.99), (0.46, 0.83), (0.68, 0.56), (0.87, 0.31), (1.0, 0.07)), 14


def stud_points(kind):
    """Thick pointed scales sitting on the frill's edge: under Power, in full; else tucked away inside its rim."""
    out = []
    for deg, size in NUMBERS["power"]["studs"]:
        with numbers(kind):
            tip = on_frill(deg, 1.0)
            go = Vector((math.cos(math.radians(deg)), 0.22, math.sin(math.radians(deg)))).normalized()   # (fanned out, so they show from the front)
        with numbers("power"):
            along = (on_frill(deg + 2, 1.0) - on_frill(deg - 2, 1.0)).normalized()
        along = (along - go * along.dot(go)).normalized()
        thick = go.cross(along)
        if kind == "power":
            base = tip + go * 0.018
        else:
            base, size = tip - go * 0.035, size * 0.25
        for up, wide in STUD_ROWS:
            for k in range(STUD_ROUND):
                a = math.tau * k / STUD_ROUND
                out.append(base + go * up * 0.215 * size + along * math.cos(a) * 0.112 * size * wide + thick * math.sin(a) * 0.088 * size * wide)
    return out


def studs():
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in stud_points(None)]
    n = len(STUD_ROWS)
    for s in range(0, len(vs), n * STUD_ROUND):
        rows = [vs[s + i * STUD_ROUND:s + (i + 1) * STUD_ROUND] for i in range(n)]
        for a, b in zip(rows, rows[1:]):
            for k in range(STUD_ROUND):
                bm.faces.new((a[k], a[(k + 1) % STUD_ROUND], b[(k + 1) % STUD_ROUND], b[k]))
        bm.faces.new(rows[0]), bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new("Studs")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Studs", me)
    bpy.context.scene.collection.objects.link(obj)
    G["paint"](obj, G["solid"]((0, 0, 0)))
    for i, c in enumerate(obj.data.color_attributes["Col"].data):   # (alpha: how far up a scale: accents.py)
        c.color = (0, 0, 0, STUD_ROWS[(i // STUD_ROUND) % n][0])
    G["material"](obj, "Skin")
    return obj


# ---- The tail ----

def tail_points(tail, kind):
    B0 = dict(G["BABY"])
    ax = Vector(B0["tail_tip"]) - Vector(B0["tail_base"])
    L = ax.length
    ax.normalize()
    with numbers(kind):
        B = dict(G["BABY"])
    ax2 = Vector(B["tail_tip"]) - Vector(B["tail_base"])
    L2 = ax2.length
    ax2.normalize()
    up, up2 = Vector((0, -ax.z, ax.y)), Vector((0, -ax2.z, ax2.y))
    stops = (0.0, 0.33, 0.62, 0.86, 1.0)
    out = []
    for v in tail.data.vertices:
        p = v.co
        a = p.dot(ax)
        t = a / L
        k = float(np.interp(t, stops, B["tail_r"]) / np.interp(t, stops, B0["tail_r"]))
        along = a * k if t < 0 else (L2 + (a - L) * k if t > 1 else t * L2)
        out.append(ax2 * along + Vector((p.x, 0, 0)) * k + up2 * p.dot(up) * k)
    return out


# ---- All of it ----

def get_ready(g, body):
    """Before anything's fitted onto the body: a finer frill."""
    global G
    G = g
    AT.clear()
    finer(body)


def learn(body, bare, legs, tail, horns):
    """Works out where everything goes for each kind. Gives the new part it needs (the scales)."""
    global BARE
    body.data.calc_loop_triangles()
    P = points_of(body.data)
    f = np.array([G["frill_weight"](v.co) for v in body.data.vertices])[:, None]
    Q = points_of(bare.data)
    BARE = ([v.co.copy() for v in bare.data.vertices], [tuple(p.vertices) for p in bare.data.polygons])
    fan_from = {leg.name: web_leg(leg, (*G["BABY"]["legs"][leg.name[3:]], G["BABY"]["hip_z"])) for leg in legs}
    with numbers(None):
        base, S0 = lumps(), sheet()
    grid = S0[0].reshape(-1, 3)
    kd = KDTree(len(grid))
    for i, p in enumerate(grid):
        kd.insert(p, i)
    kd.balance()
    spot = np.array([kd.find(p)[1] for p in P])
    sd, st = np.unravel_index(spot, S0[0].shape[:2])
    off = P - S0[0][sd, st]
    own = [(off * S0[k][sd, st]).sum(1, keepdims=True) for k in (1, 2, 3)]   # (from the middle of the sheet: out, round, off its face)
    for kind in KEYS:
        with numbers(kind):
            to, S = lumps(), sheet()
            whole, plain = body_mesh(), body_mesh(True)
            k = (S[4] / S0[4])[st][:, None]
            on = S[0][sd, st] + own[0] * k * S[1][sd, st] + own[1] * k * S[2][sd, st] + own[2] * k * S[3][sd, st]
            legs_at = {n: Vector((*xy, G["BABY"]["hip_z"])) for n, xy in G["BABY"]["legs"].items()}
        guess = carried(P, base, to)
        A = {"body": lay(body.data, guess * (1 - f) + on * f, whole, kind), "bare": lay(bare.data, carried(Q, base, to), plain, kind + " under its frill"),
             "legs": {}, "lift": NUMBERS[kind].get("lift", 0.0), "hips": legs_at, "tail": tail_points(tail, kind)}
        for leg in legs:
            A["legs"][leg.name] = leg_points(leg, leg.name[3:], fan_from[leg.name], kind)
        A["wing"] = []
        with numbers(kind):
            sy, sz = V["wing_at"]
            hit, n = G["surface_point"](whole, (0.9, sy, sz), (0, sy, sz))
            A["wing"] = (hit - n * 0.025, V["wing"], V["lean"])
            ax = Vector(G["BABY"]["tail_tip"]) - Vector(G["BABY"]["tail_base"])
            A["ball"] = ax + ax.normalized() * G["BABY"]["tail_ball"] * 0.6
        if NUMBERS[kind].get("spines"):
            web_shade(body, A["body"])
        eyes = G["dino_eyes"](whole, G["TRIKE_FACE"])   # (a broader face: its eyes sit further out)
        A["eye"] = next(o for o in eyes if o.name.startswith("EyeR")).location.copy()
        for o in {q for e in eyes for q in (e, *e.children)}:
            bpy.data.objects.remove(o, do_unlink=True)
        lo, hi = A["body"].min(0), A["body"].max(0)
        A["box"] = (max(-lo[0], hi[0]), -lo[1], -hi[1])
        for o in (whole, plain):
            bpy.data.objects.remove(o, do_unlink=True)
        AT[kind] = A
    lo, hi = P.min(0), P.max(0)
    SKIN[:] = [body.data.vertices[i].co.copy() for i in range(len(P))], [tuple(p.vertices) for p in body.data.polygons]
    AT[None] = {"eye": bpy.data.objects["EyeR"].location.copy(), "box": (max(-lo[0], hi[0]), -lo[1], -hi[1])}
    bend_horns(horns, body)
    return studs()


def web_shade(body, Q):
    """The skin between a swim one's spines in the speckles' darker shade: starting in a curve
    partway out, front and back. Kept in the skin's alpha: it only shows as it leans that way."""
    with numbers("swim"):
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
    for i, q in enumerate(Q):
        if q[1] < -0.42 or q[2] < 0.62:
            continue
        near = tree.find_n(Vector(q), 3)
        if near[0][2] > 0.075:
            continue
        w = sum(1 / (d + 0.004) for _, _, d in near)
        c = col[i].color
        col[i].color = (c[0], c[1], c[2], 1.0 - G["ramp"](sum(spots[j][1] / (d + 0.004) for _, j, d in near) / w))


def affine(p, q, w, move):
    """What moving from p to q changes about a move that p makes (both going with the head by w)."""
    return (move(q, w) - q) - (move(p, w) - p)


def curls(p, w):
    return G["curled"](p, 0.0, w)


def swings(p, w):
    s, a = G["SWING"], G["SWING_A"]
    y, z = p.y - s["pivot"][0], p.z - s["pivot"][1]
    return Vector((p.x, p.y - w * a * z, p.z + w * a * y))


def add_keys(obj, P, to, turns, sways, off=Vector()):
    """A part's shape keys for one kind: P, `to`: its points standing, today's and that kind's (on the
    model); turns, sways: how much each goes along as the head curls up and as it swings."""
    kind, to = to
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)
    co = lambda i: obj.data.vertices[i].co
    moves = {"lean": [q - p for p, q in zip(P, to)], "curl": [affine(p, q, w, curls) if w else Vector() for p, q, w in zip(P, to, turns)],
             "swing": [affine(p, q, w, swings) if w else Vector() for p, q, w in zip(P, to, sways)]}
    if max(d.length for d in moves["lean"]) < LEAST["lean"]:
        return
    for what, by in moves.items():
        if max(d.length for d in by) < LEAST[what]:
            continue
        key = obj.shape_key_add(name="lean_" + kind + ("" if what == "lean" else "_" + what), from_mix=False)
        for i, d in enumerate(by):
            key.data[i].co = co(i) + d


def head_turns(p, extra=0.0):
    y0, z0, ny, nz, lo, hi = G["CURL"]["plane"]
    return max(extra, G["smoothstep"](lo, hi, (p.y - y0) * ny + (p.z - z0) * nz))


def head_sways(p, extra=0.0):
    y0, z0, ny, nz, lo, hi = G["SWING"]["plane"]
    return max(extra, G["smoothstep"](lo, hi, (p.y - y0) * ny + (p.z - z0) * nz))


def shape_skin(body, legs, tail, scales):
    """The keys of the dino itself (after its curl and swing keys)."""
    vecs = lambda a: [Vector(q) for q in a]
    P = [v.co.copy() for v in body.data.vertices]
    ex = [G["frill_weight"](p) for p in P]
    turns, sways = [head_turns(p, e) for p, e in zip(P, ex)], [head_sways(p, e) for p, e in zip(P, ex)]
    S = [v.co.copy() for v in scales.data.vertices]
    one = [1.0] * len(S)
    scales.shape_key_add(name="Basis", from_mix=False)
    for name, move in (("curl", curls), ("swing_a", swings), ("swing_b", lambda p, w: G["swung"](p, 0.0, G["SWING_B"], G["SWING"], 1.0))):
        key = scales.shape_key_add(name=name, from_mix=False)
        for i, p in enumerate(S):
            key.data[i].co = move(p, 1.0)
    for kind in KEYS:
        A = AT[kind]
        add_keys(body, P, (kind, vecs(A["body"])), turns, sways)
        add_keys(scales, S, (kind, stud_points(kind)), one, one)
        for o, to in [(leg, A["legs"][leg.name]) for leg in legs] + [(tail, A["tail"])]:
            if not o.data.shape_keys:
                o.shape_key_add(name="Basis", from_mix=False)
            key = o.shape_key_add(name="lean_" + kind, from_mix=False)
            for i, q in enumerate(to):
                key.data[i].co = q


def shape_clothes(gear, legs, no_turn=()):
    """What it wears goes along with the skin under it. no_turn: what doesn't move as it curls up (neckwear)."""
    skins, was = G["SKINS"], list(G["SKINS"])
    hips0 = {leg.name: Vector((*G["BABY"]["legs"][leg.name[3:]], G["BABY"]["hip_z"])) for leg in legs}
    leg_pts = {leg.name: [v.co.copy() for v in leg.data.vertices] for leg in legs}
    faces = {leg.name: [tuple(p.vertices) for p in leg.data.polygons] for leg in legs}
    kd = KDTree(len(BARE[0]))
    for i, p in enumerate(BARE[0]):
        kd.insert(p, i)
    kd.balance()
    for kind in KEYS:
        A = AT[kind]
        to = [Vector(q) for q in A["bare"]]
        skins[:] = [(BARE[0], BARE[1], to)]
        for leg in legs:
            h0, h = hips0[leg.name], A["hips"][leg.name[3:]]
            skins.append(([p + h0 for p in leg_pts[leg.name]], faces[leg.name], [q + h for q in A["legs"][leg.name]]))
        skins_of_legs = skins[1:]
        for g in gear:
            n = g.name[4:]
            if n in G["HEADWEAR"]:   # (only where its face gets broader: glasses and all)
                if (A["eye"] - AT[None]["eye"]).length > 0.01:
                    skins[:] = [(SKIN[0], SKIN[1], [Vector(q) for q in A["body"]])]
                    P = [v.co + g.location for v in g.data.vertices]
                    add_keys(g, P, (kind, G["grown_cloth"](g, g.location)), [head_turns(p) for p in P], [head_sways(p) for p in P])
                    skins[:] = [(BARE[0], BARE[1], to)] + skins_of_legs
                continue
            if g.parent and g.parent.name.startswith("Leg"):   # (trouser legs: they ride on the leg)
                i = 1 + [leg.name for leg in legs].index(g.parent.name)
                hip, hip2 = hips0[g.parent.name], A["hips"][g.parent.name[3:]]
                off = g.matrix_world.translation - hip
                at = G["grown_cloth"](g, off + hip, i)
                P = [v.co + off + hip for v in g.data.vertices]
                add_keys(g, P, (kind, [q - hip2 + hip for q in at]), [0.0] * len(P), [0.0] * len(P))
                continue
            loc = g.location
            P = [v.co + loc for v in g.data.vertices]
            if n == "snail_shell":   # (a hard thing: all of it moves like the skin it sits on. The game moves it)
                seat = min(P, key=lambda p: (p - Vector((0, 0.10, 0.70))).length)
                A["shell"] = sum((to[i] - BARE[0][i] for _c, i, _d in kd.find_n(seat, 40)), Vector()) / 40
                continue
            turns = [0.0] * len(P) if n in no_turn else [head_turns(p) for p in P]
            add_keys(g, P, (kind, G["grown_cloth"](g, loc)), turns, [head_sways(p) for p in P])
    skins[:] = was


def write():
    """models/trike_evolutions.json: how far the parts that aren't skin go, for the game (in the models' own axes)."""
    g = lambda q: [round(q[0], 4), round(q[2], 4), round(-q[1], 4)]
    B = G["BABY"]
    out = {"box": [round(float(q), 4) for q in AT[None]["box"]]}   # (how far its body reaches: to the side, front, back)
    root = AT[None]["wing"]
    for kind in KEYS:
        A = AT[kind]
        k = {"lift": A["lift"], "ball": g(A["ball"] - AT[None]["ball"]), "box": [round(float(q), 4) for q in A["box"]],
             "shell": g(A.get("shell", Vector())), "wing_size": A["wing"][1], "wing_lean": round(math.radians(A["wing"][2] - G["TRIKE"]["wings"]["lean"]), 4)}
        for n, (x, y) in B["legs"].items():
            k["Leg" + n] = g(A["hips"][n] - Vector((x, y, B["hip_z"])))
        d = A["wing"][0] - root
        e = A["eye"] - AT[None]["eye"]
        k["EyeR"], k["EyeL"] = g(e), g(Vector((-e.x, e.y, e.z)))
        k["WingR"], k["WingL"] = g(d), g(Vector((-d.x, d.y, d.z)))
        out[kind] = k
    json.dump(out, open(os.path.join(G["OUT"], "trike_evolutions.json"), "w", newline="\n"), indent=1)


def note_today(wing_root):
    B = G["BABY"]
    ax = Vector(B["tail_tip"]) - Vector(B["tail_base"])
    AT[None].update({"wing": Vector(wing_root), "ball": ax + ax.normalized() * B["tail_ball"] * 0.6})
