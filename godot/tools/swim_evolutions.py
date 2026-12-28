"""The swim dino's second evolutions (README "Second evolutions"): four sea reptiles it leans toward as
it trains. Swim: an elasmosaurus, a swan's neck. Fly: a plesiosaur "flying" on four broad fins. Run: an
ichthyosaur. Power: a henodus with a tall, broad shell. make_models.py calls this while it builds the swim
dino; it borrows its way of laying skin onto a shape from trike_evolutions.py.

KINDS says what each looks like (the owner's picks, concepts/swim_evolutions, 6_final_four.png): numbers
that take the place of make_models.py's SWIM. The tail ball always ends the tail (the owner's wish).
- The skin, flippers, tail, tail ball and clothes carry each as a shape key, "lean_<stat>", with "…_curl",
  "…_swing" and "…_swingb" for what it changes about curling up and about swinging the head.
- The head keeps its shape and only moves ("move"), so the face, hats and glasses need no keys: the game
  moves them along (scripts/evolved.gd).
- What today's swim dino hasn't got at all (a shell, fins) are parts of their own, "Evo_<stat>_<what>",
  tucked away inside it until it leans that way.
- Dots (Swim) and streaks (Run) are minus numbers in the UVs: toon_dino.gdshader's "later" brings them in.
- Where everything that isn't skin goes is written to models/swim_evolutions.json."""
import copy, json, math, os
from contextlib import contextmanager
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree
import trike_evolutions as T

KEYS, LEAST = T.KEYS, T.LEAST
X, Z = Vector((1, 0, 0)), Vector((0, 0, 1))
# In m, z up, facing -y. move: how far the head goes (back, up). fins: (the line it follows; half its width,
# how thick, how wide where it joins). fronds: the fins on its head, one of a kind
# for each like the triceratops's horns (the owner's idea): the line they follow (on today's head), half their
# width along it, how thick, and soft waves along the edges (how many, how much). lift: how much higher the whole of it stands. nap: how far the sleeping
# head goes from where today's lies (to its side, back, up).
KINDS = {
    "swim": {"move": (-0.060, 0.365), "nap": (0.14, 0.14, -0.26),
             "neck": (((0, -0.215, 0.49), 0.205), ((0, -0.345, 0.62), 0.160), ((0, -0.372, 0.75), 0.128), ((0, -0.318, 0.89), 0.110), ((0, -0.272, 1.03), 0.106), ((0, -0.290, 1.15), 0.114), ((0, -0.370, 1.235), 0.145)),
             "torso": ((0, 0.133, 0.389), (0.37, 0.50, 0.275)),
             "fins": {"F": (((0.235, -0.120, 0.300), (0.430, -0.060, 0.215), (0.690, 0.130, 0.055)), 0.185, 0.050, 0.62),
                      "B": (((0.215, 0.430, 0.285), (0.390, 0.510, 0.200), (0.590, 0.720, 0.055)), 0.165, 0.048, 0.62)},
             "fronds": (((0.050, -0.420, 1.040), (0.190, -0.375, 1.220), (0.225, -0.335, 1.400), (0.350, -0.280, 1.560)), (0.070, 0.112, 0.105, 0.080), 0.040, (2.5, 0.14)),
             "tail_base": (0, 0.589, 0.399), "tail_tip": (0, 1.290, 0.640), "tail_bend": (0, 0.03, -0.085), "tail_r": (0.185, 0.110, 0.070, 0.046, 0.034),
             "diamond": (0.30, 1.02, 0.285),   # the fin round its tail: from, to (along it), half its height
             "dots": ((-0.225, 0.560, 0.036), (-0.318, 0.680, 0.034), (-0.335, 0.805, 0.031), (-0.292, 0.920, 0.028), (-0.262, 1.030, 0.025))},   # up its neck: y, z, how big
    "fly": {"move": (-0.045, 0.045), "nap": (0.0, 0.0, 0.0), "lift": -0.14,
            "torso": ((0, 0.133, 0.415), (0.315, 0.50, 0.235)), "chest": ((0, -0.19, 0.440), (0.235, 0.21, 0.235)), "back": ((0, 0.038, 0.525), (0.215, 0.285, 0.150)), "rump": ((0, 0.494, 0.405), (0.190, 0.215, 0.165)),
            "neck": (((0, -0.215, 0.545), 0.175), ((0, -0.315, 0.665), 0.152), ((0, -0.375, 0.785), 0.144), ((0, -0.410, 0.890), 0.170)),
            "fronds": (((0.060, -0.400, 1.060), (0.195, -0.270, 1.220), (0.300, -0.120, 1.350), (0.390, 0.060, 1.470)), (0.080, 0.120, 0.092, 0.040), 0.036, (0.0, 0.0)),
            "fins": {"F": (((0.180, -0.090, 0.400), (0.410, -0.075, 0.430), (0.690, 0.050, 0.385), (0.925, 0.290, 0.250)), 0.252, 0.050, 0.76),
                     "B": (((0.140, 0.470, 0.385), (0.310, 0.510, 0.395), (0.505, 0.635, 0.345), (0.675, 0.830, 0.230)), 0.190, 0.046, 0.76)},
            "winged": True, "tail_base": (0, 0.580, 0.415), "tail_tip": (0, 1.080, 0.800), "tail_bend": (0, 0.08, -0.120), "tail_r": (0.155, 0.100, 0.066, 0.046, 0.032),
            "wing_size": 1.30, "drop": True},
    "run": {"move": (-0.150, -0.075), "nap": (0.0, 0.0, 0.154),
            "torso": ((0, 0.120, 0.400), (0.305, 0.560, 0.255)), "chest": ((0, -0.230, 0.430), (0.255, 0.260, 0.250)), "back": ((0, 0.020, 0.510), (0.215, 0.360, 0.165)), "rump": ((0, 0.560, 0.430), (0.170, 0.270, 0.165)),
            "neck": (((0, -0.280, 0.520), 0.205), ((0, -0.400, 0.630), 0.195), ((0, -0.480, 0.730), 0.185), ((0, -0.530, 0.800), 0.185)),
            "fronds": (((0.060, -0.370, 1.080), (0.150, -0.200, 1.215), (0.205, 0.010, 1.275), (0.235, 0.235, 1.290)), (0.070, 0.078, 0.060, 0.026), 0.034, (0.0, 0.0)),
            "fins": {"F": (((0.215, -0.200, 0.300), (0.380, -0.110, 0.195), (0.520, 0.120, 0.050)), 0.115, 0.044, 0.75),
                     "B": (((0.140, 0.480, 0.320), (0.270, 0.560, 0.220), (0.375, 0.740, 0.110)), 0.090, 0.038, 0.75)},
            "tail_base": (0, 0.700, 0.445), "tail_tip": (0, 1.290, 0.930), "tail_bend": (0, 0.080, -0.125), "tail_r": (0.150, 0.098, 0.066, 0.046, 0.034), "tail_ball": 0.105,
            "dorsal": ((0, 0.155, 0.560), (0, 0.250, 0.760), (0, 0.400, 0.930), (0, 0.520, 0.990)),                    # the fin on its back
            "half": (0.44, ((0, -0.04, 0.04), (0, 0.070, -0.110), (0, 0.205, -0.235), (0, 0.385, -0.300))),            # the lower half of its crescent: where on the tail, and its line from there
            "shoulder": (-0.060, 0.575), "wing_size": 0.90,
            "streaks": ((0.265, 0.500, 0.165, 0.017), (0.330, 0.435, 0.150, 0.017), (0.285, 0.370, 0.120, 0.017))},   # on its sides: y, z, how long, how high
    "power": {"move": (-0.055, 0.0), "nap": (0.0, 0.0, 0.035),
              "torso": ((0, 0.160, 0.355), (0.430, 0.480, 0.255)), "chest": ((0, -0.200, 0.400), (0.330, 0.245, 0.270)), "back": ((0, 0.060, 0.440), (0.300, 0.300, 0.170)), "rump": ((0, 0.500, 0.375), (0.270, 0.210, 0.200)),
              "neck": (((0, -0.240, 0.530), 0.215), ((0, -0.340, 0.655), 0.200), ((0, -0.400, 0.760), 0.188), ((0, -0.430, 0.850), 0.195)),
              "fronds": (((0.080, -0.430, 1.060), (0.235, -0.415, 1.170), (0.370, -0.405, 1.225), (0.440, -0.395, 1.350)), (0.095, 0.108, 0.104, 0.080), 0.062, (0.0, 0.0)),
              "fins": {"F": (((0.330, -0.170, 0.270), (0.480, -0.130, 0.195), (0.640, 0.020, 0.075)), 0.190, 0.100, 0.78),
                       "B": (((0.300, 0.430, 0.260), (0.430, 0.520, 0.190), (0.550, 0.690, 0.075)), 0.172, 0.094, 0.78)},
              "tail_base": (0, 0.600, 0.375), "tail_tip": (0, 1.020, 0.735), "tail_bend": (0, 0.13, -0.130), "tail_r": (0.200, 0.140, 0.100, 0.070, 0.048), "tail_ball": 0.115,
              "shell": {"mid": 0.190, "wide": 0.600, "long": 0.525, "rim": 0.425, "high": 0.590},
              "shoulder": (0.020, 0.880), "wing_size": 0.92},
}
EVEN = (0, 0.52, 1), (0, 0.05, 1)    # how far up the neck -> how much of its stretch is below there: little, so collars and bandanas keep their shape
LIE = 0.02, (0.30, -0.62, 0.42)   # Swim's neck asleep: from this far up it, setting off this way
ON = 0.3               # …it does so all the way from this share of its neck up
NECKWEAR = 0.12        # m: …and a scarf or bandana goes along with the skin this much lower than it is
SMOOTH = 0.022         # m: steps are evened out about this far around
NECK_FINE = 0.030      # m: the long neck's skin has a point at least this often (its dots need them)

G = None
AT = {}      # kind (None: today's) -> where everything is
SKIN = {}    # the body today: how its points lie, and how far each goes along as the head curls up and swings


def ease(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def eases(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


@contextmanager
def numbers(kind):
    """make_models.py's SWIM, changed to a kind's for a while."""
    S = G["SWIM"]
    was = copy.deepcopy(S)
    if kind:
        d, go = KINDS[kind], head_goes(kind)
        for k in ("skull", "snout", "jaw", "ears"):
            S[k] = (tuple(Vector(was[k][0]) + go),) + tuple(was[k][1:])
        S["head"] = tuple(Vector(was["head"]) + go)
        S["ears"] = ((0.05, was["skull"][0][1] + go.y, was["skull"][0][2] + go.z), (0, 0, 1), (0.05, 0.05, 0.05))   # (none: its fronds take their place)
        S.update({k: v for k, v in d.items() if k in was})
    try:
        yield S
    finally:
        S.clear()
        S.update(was)


def head_goes(kind):
    return Vector((0, *KINDS[kind]["move"])) if kind else Vector()


def lift_of(kind):
    return KINDS[kind].get("lift", 0.0)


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


def line_through(points, n=10, many=34):
    """A smooth curve through the points, evened out."""
    P = [Vector(p) for p in points]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return G["even_points"](out + [P[-2]], many)


# ---- Fins and the shell, as in the draft ----

def paddle(root):
    """How wide a fin is along the way: narrower where it joins, rounded off at its tip."""
    return lambda t: (root + (1 - root) * ease(t, 0.0, 0.45)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.50) / 0.50) ** 2.4))


def wing_fin(root):
    """The same, tapering all the way out like a wing."""
    return lambda t: (root + (1 - root) * ease(t, 0.0, 0.25)) * (1 - 0.54 * ease(t, 0.22, 1.0)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.70) / 0.30) ** 2.2))


def swept(t):
    return (0.75 + 0.25 * ease(t, 0, 0.3)) * (1 - 0.55 * ease(t, 0.3, 1.0)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.72) / 0.28) ** 2.2))


ROUND = 20


def blade(line, wide, thick, shape, face_to, back=0.0):
    """A flat, soft fin along a line, ring by ring: its points, and the faces between. wide: half its width; face_to:
    which way its flat side looks; back: how much its wide part leans over to the back edge."""
    L = line_through(line)
    n, pts = len(L) - 1, []
    for i, p in enumerate(L):
        c, side, flat, w, th = blade_at(L, i / n, wide, thick, shape, face_to, back)
        pts += [c + side * math.cos(a) * w + flat * math.copysign(abs(math.sin(a)) ** 1.15, math.sin(a)) * th for a in (math.tau * j / ROUND for j in range(ROUND))]
    faces = [(i * ROUND + j, i * ROUND + (j + 1) % ROUND, (i + 1) * ROUND + (j + 1) % ROUND, (i + 1) * ROUND + j) for i in range(n) for j in range(ROUND)]
    faces += [tuple(range(ROUND))[::-1], tuple(range(n * ROUND, (n + 1) * ROUND))]
    return pts, turned_out(pts, faces)


def blade_at(L, t, wide, thick, shape, face_to, back):
    """That far along a fin: its middle, across, off its face, half its width and thickness."""
    n = len(L) - 1
    f = max(0.0, min(1.0, t)) * n
    i = min(n - 1, int(f))
    p = L[i].lerp(L[i + 1], f - i)
    go = (L[min(n, i + 2)] - L[max(0, i - 1)]).normalized()
    side = Vector(face_to).cross(go).normalized()
    flat = go.cross(side).normalized()
    k = max(0.03, shape(t))
    th = thick * (0.45 + 0.55 * k) * (1 - 0.45 * t) if k > 0.031 else thick * 0.03
    return p + side * wide * back * (k - shape(0)), side, flat, wide * k, min(th, wide * k)


def turned_out(pts, faces):
    room = sum(pts[f[0]].dot((pts[b] - pts[f[0]]).cross(pts[c] - pts[f[0]])) for f in faces for b, c in zip(f[1:], f[2:]))
    return faces if room > 0 else [f[::-1] for f in faces]


def fin_of(kind, n):
    """A flipper's numbers for blade / blade_at."""
    d, s = KINDS[kind], -1 if n[1] == "L" else 1
    line, wide, thick, base = d["fins"][n[0]]
    fly = d.get("winged")
    return [(s * x, y, z) for x, y, z in line], wide, thick, (wing_fin if fly else paddle)(base), (s * 0.28, -0.26, 1) if fly else (0, 0, 1), (-0.30 if fly else -0.10) * s


def shell_of(q):
    """A tall, round shell: soft plates with darker grooves between them, and round bumps along its rim.
    Its points, faces, how much of the groove's shade and of the accent color each has."""
    seeds = [(0.0, -0.56), (0.0, 0.0), (0.0, 0.56)] + [(s * 0.62, y) for s in (-1, 1) for y in (-0.36, 0.20, 0.70)]
    N, M = 108, 30
    lift = lambda a: q["rim"] + 0.115 * max(0.0, math.cos(a)) ** 2 + 0.030 * max(0.0, -math.cos(a)) ** 2

    def top(a, t):
        """a: round from the front, t: 0 in the middle … 1 at the rim."""
        u, v = math.sin(a) * t, -math.cos(a) * t
        d = sorted(math.hypot(u - x, v - y) for x, y in seeds)
        gap = d[1] - d[0]
        plate = ease(gap, 0.0, 0.26) * ease(t, 1.0, 0.84)
        high = q["rim"] + (lift(a) - q["rim"]) * t * t + q["high"] * (1 - t ** 2.5) ** 0.72
        return Vector((u * q["wide"], q["mid"] + v * q["long"], high + 0.045 * plate)), ease(gap, 0.095, 0.035) * ease(t, 0.99, 0.92)
    pts, dark, faces = [], [], []
    for j in range(M + 1):
        for i in range(N):
            p, g = top(math.tau * i / N, max((j / M) ** 0.85, 0.012))
            pts.append(p)
            dark.append(g)
    for t, down in ((0.99, 0.035), (0.90, 0.050), (0.70, 0.010)):   # in under it
        for i in range(N):
            p, _ = top(math.tau * i / N, 1.0)
            c = Vector((0, q["mid"], p.z))
            pts.append(c + (p - c) * t - Z * down)
            dark.append(0.0)
    rows = M + 4
    faces += [(j * N + i, j * N + (i + 1) % N, (j + 1) * N + (i + 1) % N, (j + 1) * N + i) for j in range(rows - 1) for i in range(N)]
    faces = turned_out(pts, faces + [tuple(range(N))[::-1], tuple(range((rows - 1) * N, rows * N))])
    show = [0.0] * len(pts)
    for k in range(11):   # its bumps, evenly along the rim, fading to the accent color outward
        a = math.tau * (k + 0.5) / 11
        p, _ = top(a, 0.985)
        out = Vector((math.sin(a) / q["wide"], -math.cos(a) / q["long"], 0)).normalized()
        turn = Matrix((out.cross(Z) * -1, out, Z)).transposed()
        r, first = 0.150 - 0.025 * max(0.0, math.cos(a)) ** 2, len(pts)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
        ball = [p - Z * 0.012 + turn @ Vector((v.co.x * r, v.co.y * r * 0.86, v.co.z * r * 0.62)) for v in bm.verts]
        show += [ease((c - p).dot(out) / r, -0.55, 0.45) for c in ball]
        faces += [tuple(i + first for i in f) for f in turned_out(ball, [tuple(v.index for v in f.verts) for f in bm.faces])]
        pts += ball
        dark += [0.0] * len(ball)
        bm.free()
    return pts, faces, dark, show


# ---- The body ----

def lumps():
    S = G["SWIM"]
    all_ = [S[k] for k in ("torso", "chest", "back", "rump")] + [(S["neck"][0][0], (S["neck"][0][1],) * 3)]
    return np.array([c for c, _ in all_], float), np.array([r for _, r in all_], float)


def spine_of_neck():
    """The middle of the neck, from the chest to the middle of the head: its points, how far along each is, its
    radius there, and how far along the top of the neck is."""
    S = G["SWIM"]
    L = [Vector(c) for c, _ in S["neck"]]
    first = L[0] - (L[1] - L[0]).normalized() * 0.25
    P = line_through([first] + L + [S["skull"][0]], 24, 240)
    at = [0.0]
    for a, b in zip(P, P[1:]):
        at.append(at[-1] + (b - a).length)
    where = lambda q: at[min(range(len(P)), key=lambda i: (P[i] - q).length)]
    start = where(L[0])
    knots = [where(q) - start for q in L]
    rs = np.interp(np.array(at) - start, knots, [r for _, r in S["neck"]])
    return np.array([p[1:] for p in P]), np.array(at) - start, rs, knots[-1]


def along_neck(P, N):
    """For points: how far up the neck each is, how far in front of its middle (in the y-z plane), and its radius there."""
    pts, at, rs, _top = N
    go = np.gradient(pts, axis=0)
    go /= np.linalg.norm(go, axis=1, keepdims=True)
    i = np.concatenate([((P[a:a + 2000, None, 1:] - pts[None]) ** 2).sum(2).argmin(1) for a in range(0, len(P), 2000)])
    d = P[:, 1:] - pts[i]
    ahead = np.stack([-go[:, 1], go[:, 0]], 1)
    return at[i] + (d * go[i]).sum(1), (d * ahead[i]).sum(1), rs[i]


def on_neck(s, front, x, N):
    pts, at, _rs, _top = N
    go = np.gradient(pts, axis=0)
    go /= np.linalg.norm(go, axis=1, keepdims=True)
    mid = np.stack([np.interp(s, at, pts[:, k]) for k in (0, 1)], 1)
    g = np.stack([np.interp(s, at, go[:, k]) for k in (0, 1)], 1)
    g /= np.linalg.norm(g, axis=1, keepdims=True)
    mid += g * (np.minimum(s - at[0], 0) + np.maximum(s - at[-1], 0))[:, None]
    q = mid + np.stack([-g[:, 1], g[:, 0]], 1) * front[:, None]
    return np.column_stack([x, q])


def look_over(body):
    """What of today's skin is head (which only moves), and how far up the neck every point is: 0 at the chest to 1
    where the head begins, evenly along the skin, so nothing bunches up under the chin."""
    P = T.points_of(body.data)
    E = np.array([e.vertices[:] for e in body.data.edges])
    n = len(P)
    pull = 1 / np.maximum(np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1), 0.001)   # (points close together go together)
    many = np.bincount(E[:, 0], pull, n) + np.bincount(E[:, 1], pull, n)

    def around(v):
        return (np.bincount(E[:, 0], v[E[:, 1]] * pull, n) + np.bincount(E[:, 1], v[E[:, 0]] * pull, n)) / many
    with numbers(None) as S:
        near = lambda parts: np.min([(np.linalg.norm((P - np.array(c)) / np.array(r), axis=1) - 1) * min(r) for c, r in parts], 0)
        ours = near([S[k] for k in ("skull", "snout", "jaw")]) - near([(c, (r,) * 3) for c, r in S["neck"]])
        s, _f, _r = along_neck(P, SKIN["neck"])
    head = (ours < 0.0) & (P[:, 2] > 0.72) & (s > 0.1) | (P[:, 2] > 1.06)
    chest = ~head & ((s < 0.0) | (P[:, 1] > -0.02))
    up = np.where(head, 1.0, np.clip(s / 0.42, 0, 1))
    for _ in range(2500):
        up = np.where(head, 1.0, np.where(chest, 0.0, around(up)))
    soft = head.astype(float)
    for _ in range(14):
        soft = np.where(up > 0.62, around(soft), 0.0)
    SKIN["up"], SKIN["head"] = up, soft * eases(up, 0.60, 0.97)
    SKIN["out"] = np.array([v.normal[:] for v in body.data.vertices])
    seam = np.maximum(0, 4 * soft * (1 - soft)) * (P[:, 2] > 0.7)
    for _ in range(25):
        seam = around(seam)
    SKIN["seam"] = np.clip(seam / max(seam.max(), 1e-6) * 1.5, 0, 1)
    with numbers(None) as S:   # …and what of it is each head fin
        skull = near([S[k] for k in ("skull", "snout", "jaw")])
        SKIN["fins"] = []
        for side in (-1, 1):
            q = ear_of_today(P, side)
            fin = ((np.linalg.norm(q, axis=1) - 1) * S["ears"][2][2] < skull * 0.8) & (P[:, 0] * side > 0) & (P[:, 2] > 1.05) & (q[:, 0] > -0.6)
            on = fin.astype(float)
            for _ in range(10):
                on = np.where(fin & (q[:, 0] > 0.0), 1.0, around(on))
            SKIN["fins"].append(on * (P[:, 0] * side > 0))


def evened(P, d, far, N=None):
    """Values at points, each evened out with those about this far around it (N: which way each faces: only with its own side)."""
    out, far = np.empty_like(d), np.broadcast_to(far, len(P))
    for a in range(0, len(P), 1000):
        b = slice(a, a + 1000)
        w = np.exp(-((P[b, None] - P[None]) ** 2).sum(2) / far[b, None] ** 2)
        if N is not None:
            w = w * np.maximum(N[b] @ N.T, 0) ** 2
        w = w + 1e-12 * (np.arange(a, min(a + 1000, len(P)))[:, None] == np.arange(len(P)))
        out[b] = w @ d / w.sum(1).reshape((-1,) + (1,) * (d.ndim - 1))
    return out


def settled(P, Q, hold, guess):
    """The body's points where they go, with the head and its fins exactly where they should be, and every step evened out
    a little with the ones around it, so the skin is smooth halfway there too."""
    h = hold[:, None]
    d = Q * (1 - h) + guess * h - P
    fins = np.maximum(*SKIN["fins"])
    calm = (1 - eases(fins, 0.6, 1.0))[:, None]
    far = SMOOTH * (1 + 1.6 * SKIN["seam"] + 0.8 * np.minimum(1, 4 * fins * (1 - fins)))   # (more where the head or a fin joins on)
    out = evened(P, d, far, SKIN["out"])
    d = d * (1 - calm) + out * calm
    return P + d


def ear_of_today(P, side):
    """A point in an ear's own directions, as shares of its size (along it, across, off its flat side)."""
    (ex, ey, ez), (ox, oy, oz), radii = G["SWIM"]["ears"]
    d = Vector((side * ox, oy, oz)).normalized()
    across = Vector((0, -1, 0)).cross(d).normalized()
    M = np.array([d[:], across[:], d.cross(across).normalized()[:]])
    return (P - np.array((side * ex, ey, ez))) @ M.T / np.array(radii, float)


def frond(kind, side):
    """A kind's head fin: its line, and at t (0 to 1) its middle, which way it goes, across, off its flat side, half its width and thickness."""
    line, wide, thick, (waves, much) = KINDS[kind]["fronds"]
    go = head_goes(kind)
    L = line_through([Vector((side * x, y, z)) + go for x, y, z in line], many=48)

    def at(t):
        f = max(0.0, min(1.0, t)) * 48
        i = min(47, int(f))
        d = (L[min(48, i + 3)] - L[max(0, i - 2)]).normalized()
        across = Vector((0, -1, 0)).cross(d)
        lean = ease(abs(d.y), 0.35, 0.85)   # (one that streams back stands on its edge)
        across = across.normalized() * (1 - lean) + Vector((-0.35, 0, side * 0.94)) * lean
        across = (across - d * across.dot(d)).normalized()
        w = float(np.interp(t, (0, 0.33, 0.67, 1), wide)) * (1 + much * math.sin(math.tau * waves * t))
        w *= math.sqrt(max(0.0, 1 - max(0.0, (t - 0.72) / 0.28) ** 2.2))
        return L[i].lerp(L[i + 1], f - i), d, across, d.cross(across).normalized(), max(w, 0.012), min(thick, max(w, 0.012))
    return at


def sculpture(kind):
    """The kind's own body (its head fins are laid out on their own)."""
    with numbers(kind):
        body = G["swim_body"]()
    bpy.context.view_layer.update()
    return body


def guess_of(kind, P):
    """About where today's points go, and how much each is head or fin, which goes exactly."""
    with numbers(None):
        a, N0, E0 = lumps(), spine_of_neck(), [ear_of_today(P, s) for s in (-1, 1)]
    with numbers(kind):
        b, N1 = lumps(), spine_of_neck()
    out = T.carried(P, a, b)
    s, front, r = along_neck(P, N0)
    s1 = s + (N1[3] - N0[3]) * np.interp(SKIN["up"], *(EVEN if kind == "swim" else ((0, 1), (0, 1))))
    k = np.interp(s1, N1[1], N1[2]) / r
    tube = on_neck(s1, front * k, P[:, 0] * k, N1)
    round_ = np.hypot(front, P[:, 0]) / r
    w = (eases(s, -0.02, 0.12) * (1 - eases(round_, 1.35, 1.9)))[:, None]
    out = out * (1 - w) + tube * w
    head = SKIN["head"]
    out = out * (1 - head[:, None]) + (P + np.array(head_goes(kind)[:])) * head[:, None]
    ears = np.zeros(len(P))
    for q, side, on in zip(E0, (-1, 1), SKIN["fins"]):
        wide = np.sqrt(np.maximum(1 - np.clip(q[:, 0], -1, 0.97) ** 2, 0.05))   # (how wide it is there today)
        u, v = q[:, 1] / wide, q[:, 2] / wide
        round_ = np.hypot(u, v)
        ears = np.maximum(ears, on)
        at, t = frond(kind, side), np.clip((q[:, 0] + 1) / (q[on > 0, 0].max() + 1), 0, 1)
        for i in np.where(on > 0)[0]:
            c, _d, across, thin, w, th = at(float(t[i]))
            to = c + (across * float(u[i]) * w + thin * float(v[i]) * th) / max(float(round_[i]), 1e-4)
            out[i] = out[i] * (1 - on[i]) + np.array(to[:]) * on[i]
    return out, np.maximum(head, ears)


def finer(body):
    """More points up the neck and on the fins of its head, for where they stretch most."""
    for _go in range(3):
        look_over(body)
        P = T.points_of(body.data)
        tos = [guess_of(k, P)[0] for k in KEYS]
        s, _f, _r = along_neck(P, SKIN["neck"])
        up = (s > 0.02) & (P[:, 2] < 1.02) | (P[:, 2] > 1.20) & (np.abs(P[:, 0]) > 0.07)
        bm = bmesh.new()
        bm.from_mesh(body.data)
        bm.verts.ensure_lookup_table()
        long = [e for e in bm.edges if up[e.verts[0].index] and up[e.verts[1].index] and max(np.linalg.norm(to[e.verts[0].index] - to[e.verts[1].index]) for to in tos) > NECK_FINE * 1.35]
        if not long:
            bm.free()
            break
        was = len(bm.verts)
        bmesh.ops.triangulate(bm, faces=list({f for e in long for f in e.link_faces}))
        bmesh.ops.subdivide_edges(bm, edges=[e for e in long if e.is_valid], cuts=1, smooth=0.0)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        for _tidy in range(4):   # (no slivers with no width: clothes couldn't hold on to those)
            thin = [f for f in bm.faces if len(f.verts) == 3 and f.calc_area() < 1e-7 + 0.02 * max(e.calc_length() for e in f.edges) ** 2]
            if not thin:
                break
            bmesh.ops.beautify_fill(bm, faces=list({g for f in thin for v in f.verts for g in v.link_faces if len(g.verts) == 3}), edges=list({max(f.edges, key=lambda e: e.calc_length()) for f in thin}))
        bmesh.ops.dissolve_degenerate(bm, dist=0.0002, edges=bm.edges[:])
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.normal_update()
        for f in bm.faces:
            f.smooth = True
        print("SLIVERS", sum(f.calc_area() < 1e-8 for f in bm.faces))
        print("FINER neck and head fins: %d points, was %d" % (len(bm.verts), was))
        bm.to_mesh(body.data)
        bm.free()


def get_ready(g, body):
    """Before anything's fitted onto the body."""
    global G
    G = T.G = g
    AT.clear()
    SKIN.clear()
    with numbers(None):
        SKIN["neck"] = spine_of_neck()
    finer(body)
    look_over(body)


# ---- Flippers and tail ----

def fin_points(leg, n, kind):
    """Where a flipper's points go, from where it joins the body."""
    r0, r1 = (Vector(q) for q in G["SWIM"]["flippers"][n])
    d = (r1 - r0)
    L = d.length
    d.normalize()
    side = Z.cross(d).normalized()
    flat = d.cross(side).normalized()
    P = T.points_of(leg.data)
    q = np.stack([P @ np.array(v[:]) for v in (d, side, flat)], 1)
    lo, hi = q[:, 0].min(), q[:, 0].max()
    t = (q[:, 0] - lo) / (hi - lo)
    bins = np.linspace(0, 1, 25)
    span = lambda k: np.array([max(np.abs(q[np.abs(t - b) < 0.035, k]).max(initial=0.004), 0.004) for b in bins])
    u, v = q[:, 1] / np.interp(t, bins, span(1)), q[:, 2] / np.interp(t, bins, span(2))
    far = np.maximum(1.0, np.hypot(u, v))
    u, v = u / far, v / far
    fin = fin_of(kind, n)
    line = line_through(fin[0])
    guess = []
    s = 1.0 if (Vector(fin[4]).cross(line[1] - line[0])).dot(side) > 0 else -1.0
    for a, b, c in zip(t, u, v):
        mid, across, off, w, th = blade_at(line, float(a), *fin[1:])
        up = 1.0 if off.dot(flat) > 0 else -1.0
        guess.append((mid + across * w * float(b) * s + off * th * float(c) * up - line[0])[:])
    pts, faces = blade(*fin)
    target = temp("Fin", [p - line[0] for p in pts], faces)
    Q = T.lay(leg.data, np.array(guess), target, "%s %s" % (kind, leg.name))
    gone(target)
    return [Vector(p) for p in Q], line[0]


def tail_mid(kind):
    """The middle of the tail from where it joins, and its radius along the way."""
    with numbers(kind) as S:
        a, b, bend, rs = Vector(S["tail_base"]), Vector(S["tail_tip"]), Vector(S["tail_bend"]), S["tail_r"]
        r = S["tail_ball"]
    to = b - a
    mid = lambda t: to * t + bend * math.sin(math.pi * t)
    end = mid(1.0) + (mid(1.0) - mid(0.86)).normalized() * r * 0.6
    way = lambda t: (to + bend * math.pi * math.cos(math.pi * max(0.0, min(1.0, t)))).normalized()

    def at(t):
        s = max(0.0, min(1.0, t))
        return mid(s) + way(s) * (t - s) * to.length
    return a, at, way, lambda t: float(np.interp(t, G["TAIL_AT"], rs)), end, r


def tail_points(P, kind):
    """Points on the tail (from where it joins), moved to the kind's: along the same way, as far off its middle."""
    _a, at0, way0, r0, _e, _r = tail_mid(None)
    _a, at1, way1, r1, _e, _r = tail_mid(kind)
    ts = np.linspace(-0.35, 1.25, 641)
    line = np.array([at0(t)[:] for t in ts])
    out = []
    for p in P:
        t = float(ts[((line - np.array(p[:])) ** 2).sum(1).argmin()])
        d, k = p - at0(t), r1(t) / r0(t)
        g0, g1 = way0(t), way1(t)
        out.append(at1(t) + X * d.x * k + Vector((0, -g1.z, g1.y)) * d.dot(Vector((0, -g0.z, g0.y))) * k + g1 * d.dot(g0) * k)
    return out


def ball_points(P, kind):
    """The tail ball's own points: its size, and Fly's drawn out into a soft drop."""
    _a, at, _w, _r, _e, r = tail_mid(kind)
    w, k = (at(1.0) - at(0.86)).normalized(), r / G["SWIM"]["tail_ball"]
    out = []
    for p in P:
        q = p * k
        t = q.dot(w)
        if KINDS[kind].get("drop") and t > 0:
            q = (q - w * t) * (1 - 0.40 * (t / r) ** 1.6) + w * t * 2.0
        out.append(q)
    return out


# ---- What's new on each: parts of their own ----

def parts_of(kind, P0, faces):
    """Each: name, what it's on, its points on every kind (None: tucked away today), faces, groove shade, accent."""
    d, out = KINDS[kind], []
    if "shell" in d:
        to, f, dark, show = shell_of(d["shell"])
        q = d["shell"]
        with numbers(None):
            a = lumps()
        now = [Vector((p.x / q["wide"] * 0.30, 0.13 + (p.y - q["mid"]) / q["long"] * 0.38, 0.34 + (p.z - q["rim"]) / q["high"] * 0.23)) for p in to]
        by = {None: now, kind: to}
        for k in KEYS:
            if k != kind:
                with numbers(k):
                    by[k] = [Vector(p) for p in T.carried(np.array([p[:] for p in now]), a, lumps())]
        out.append(("Shell", "body", by, f, dark, show))
    if "dorsal" in d:
        line = d["dorsal"]
        to, f = blade(line, 0.185, 0.050, lambda t: (1 - 0.60 * ease(t, 0.0, 0.9)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.70) / 0.30) ** 2.2)), X)
        root = Vector((0, 0.24, 0))
        spots = {}
        o = temp("KindSkin", AT[kind]["body"], faces)
        hit, _n = G["surface_point"](o, (0, root.y, 2.0), (0, root.y, 0.3))
        gone(o)
        kd = KDTree(len(P0))
        for i, p in enumerate(AT[kind]["body"]):
            kd.insert(p, i)
        kd.balance()
        near = [i for _c, i, _d in kd.find_n(hit, 12)]
        for k in (None, *KEYS):
            S = P0 if k is None else AT[k]["body"]
            spots[k] = sum((S[i] for i in near), Vector()) / 12
        by = {k: [spots[k] + Vector((0, 0, -0.10)) + (p - hit) * 0.16 for p in to] for k in (None, *KEYS)}
        by[kind] = to
        out.append(("BackFin", "body", by, f, [0.0] * len(to), [ease(p.z, 0.66, 0.96) for p in to]))
    mids = {k: tail_mid(k) for k in (None, *KEYS)}
    if "diamond" in d:   # an upright diamond round the end of its tail
        t0, t1, high = d["diamond"]
        _a, at, *_ = mids[kind]
        tips = lambda t: (t / 0.56 if t < 0.56 else (1 - t) / 0.44) if 0 < t < 1 else 0.0
        line = [at(t0).lerp(at(t1), i / 8) for i in range(9)]
        to, f = blade(line, high, 0.036, lambda t: sum(tips(t + k * 0.030) for k in range(-5, 6)) / 11, X)
        L = line_through(line)
        show = [ease(min((p - q).length for q in L), 0.03, 0.22) for p in to]
        out.append(("TailFin", "tail", tucked(to, kind, mids, [t0 + (t1 - t0) * (i // ROUND) / (len(L) - 1) for i in range(len(to))]), f, [0.0] * len(to), show))
    if "half" in d:   # the lower half of a crescent
        t, line = d["half"]
        at = mids[kind][1](t)
        to, f = blade([at + Vector(q) for q in line], 0.118, 0.046, swept, X)
        out.append(("TailFin", "tail", tucked(to, kind, mids, [t] * len(to)), f, [0.0] * len(to), [ease((p - at).length, 0.10, 0.40) for p in to]))
    return out


def tucked(to, kind, mids, ts):
    """A tail fin's points on every kind: inside the tail on the others."""
    by = {kind: to}
    _a, at, way, _r, *_ = mids[kind]
    for k in (None, *KEYS):
        if k != kind:
            _a, at1, way1, r1, *_ = mids[k]
            q = []
            for p, t in zip(to, ts):
                d, g0, g1 = p - at(t), way(t), way1(t)
                d = X * d.x + Vector((0, -g1.z, g1.y)) * d.dot(Vector((0, -g0.z, g0.y))) + g1 * d.dot(g0)
                q.append(at1(t) + d * min(0.25, 0.6 * r1(t) / max(d.length, 1e-6)))
            by[k] = q
    return by


def make(kind, part, tail):
    name, on, by, faces, dark, show = part
    me = bpy.data.meshes.new("Evo")
    me.from_pydata([tuple(p) for p in by[kind]], [], faces)
    for f in me.polygons:
        f.use_smooth = True
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, g in enumerate(dark):
        col.data[i].color = (0, g, 0, 1)
    paint_uvs(me, [(s, 0.0) for s in show])
    o = bpy.data.objects.new("Evo_%s_%s" % (kind, name), me)
    bpy.context.scene.collection.objects.link(o)
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = 0
    G["material"](o, "Skin")
    for v, p in zip(me.vertices, by[None]):
        v.co = p
    for k in KEYS:
        add_keys(o, by[None], k, by[k])
    if on == "tail":
        o.parent = tail
    return o


# ---- All of it ----

def learn(body, legs, tail):
    """Works out where everything goes for each kind, and makes the new parts."""
    P = T.points_of(body.data)
    P0 = [Vector(p) for p in P]
    faces = [tuple(f.vertices) for f in body.data.polygons]
    ball = next(c for c in tail.children if c.name == "TailBall")
    SKIN.update({"at": P0, "faces": faces, "turns": [T.head_turns(p) for p in P0], "sways": [sways(p) for p in P0]})
    AT[None] = {"body": P0, "legs": {leg.name: [v.co.copy() for v in leg.data.vertices] for leg in legs}, "tail": [v.co.copy() for v in tail.data.vertices],
                "hips": {leg.name: Vector(G["SWIM"]["flippers"][leg.name[3:]][0]) for leg in legs}}
    for kind in KEYS:
        whole = sculpture(kind)
        guess, head = guess_of(kind, P)
        Q = T.lay(body.data, guess, whole, "swim dino " + kind)
        gone(whole)
        Q = settled(P, Q, head, guess)
        A = AT[kind] = {"body": [Vector(q) for q in Q], "legs": {}, "hips": {}, "tail": tail_points(AT[None]["tail"], kind),
                        "ball": ball_points([v.co.copy() for v in ball.data.vertices], kind)}
        for leg in legs:
            A["legs"][leg.name], A["hips"][leg.name] = fin_points(leg, leg.name[3:], kind)
    out = []
    for kind in KEYS:
        for part in parts_of(kind, P0, faces):
            out.append(make(kind, part, tail))
    return out


def sways(p):
    y0, z0, ny, nz, lo, hi = swing_()["plane"]
    return G["smoothstep"](lo, hi, (p.y - y0) * ny + (p.z - z0) * nz)


def swing_():
    return G["SWINGS"]["swim_dino"]


def turn_of_head(v):
    """Which way a step on the head goes once it's curled up asleep."""
    return G["curled"](v, 0.0, 1.0) - G["curled"](Vector(), 0.0, 1.0)


def nap_of(kind):
    """How far the whole head goes from where today's lies asleep (KINDS "nap", on top of just going along)."""
    return AT[kind]["nap"] if "nap" in AT[kind] else turn_of_head(head_goes(kind)) + Vector(KINDS[kind]["nap"])


def asleep(kind):
    more = Vector(KINDS[kind]["nap"])
    return lambda q, w: G["curled"](q, 0.0, w) + more * w


def lying(kind, body, Q, up, head):
    """Where the skin goes asleep on a kind with a long neck: that pose is sculpted too, with the neck in one round curve
    from its chest to its sleeping head, and the skin is laid onto it. Q: where it is standing; up: how far up the neck
    each point is (0 to 1); head: how much each belongs to the head."""
    a_from, a_way = LIE
    whole = asleep(kind)
    turn = Matrix([turn_of_head(v) for v in (X, Vector((0, 1, 0)), Z)]).transposed()   # (how its head is turned)
    with numbers(kind) as K:
        pts, at, rs, top = spine_of_neck()
        go = np.gradient(pts, axis=0)
        go /= np.linalg.norm(go, axis=1, keepdims=True)
        spot = lambda s, of: Vector((0, *(float(np.interp(s, at, of[:, k])) for k in (0, 1))))
        A, B = spot(a_from, pts), whole(spot(top, pts), 1.0)
        Ta, Tb = Vector(a_way), (turn @ spot(top, go)).normalized() * 0.80
        first, last = Matrix.Identity(3).to_quaternion(), turn.to_quaternion()

        def curve(t):
            c = A * (2 * t ** 3 - 3 * t * t + 1) + Ta * (t ** 3 - 2 * t * t + t) + B * (3 * t * t - 2 * t ** 3) + Tb * (t ** 3 - t * t)
            return c, (A * (6 * t * t - 6 * t) + Ta * (3 * t * t - 4 * t + 1) + B * (6 * t - 6 * t * t) + Tb * (3 * t * t - 2 * t)).normalized()
        m = G["meta_object"]("Body", resolution=G["BABY"]["res"])
        for k in ("torso", "chest", "back", "rump"):
            G["ellipsoid"](m, *K[k])
        G["ball"](m, K["neck"][0][0], K["neck"][0][1])
        G["chain"](m, [(tuple(curve(t)[0]), float(np.interp(a_from + (top - a_from) * t, at, rs))) for t in (i / 12 for i in range(13))])
        for k in ("skull", "snout", "jaw"):
            c, radii = K[k]
            G["oriented"](m, tuple(whole(Vector(c), 1.0)), radii, [turn @ v for v in (X, Vector((0, 1, 0)), Z)])
        target = G["to_mesh"](m)
    P = np.array([q[:] for q in Q])
    S = evened(P, along_neck(P, (pts, at, rs, top))[0], 0.05, SKIN["out"])
    out = []
    for q, s, u in zip(Q, S, up):
        now = q.copy()
        on = ease(u, 0.0, ON)
        if on > 0.0:
            t = max(0.0, min(1.0, (s - a_from) / (top - a_from)))
            c, way = curve(t)
            f = first.slerp(last, ease(t, 0.0, 1.0))
            f = (f @ spot(a_from + (top - a_from) * t, go).normalized()).rotation_difference(way) @ f
            now = now * (1 - on) + (c + f @ (q - spot(a_from + (top - a_from) * t, pts))) * on
        out.append(now)
    h = np.asarray(head)[:, None]
    rigid = np.array([whole(q, 1.0)[:] for q in Q])
    guess = np.array([z[:] for z in out]) * (1 - h) + rigid * h
    L = T.lay(body.data, guess, target, "swim dino %s asleep" % kind)
    gone(target)
    d = L * (1 - h) + rigid * h - P
    calm = (1 - eases(np.asarray(head), 0.9, 1.0))[:, None]
    d = d * (1 - calm) + evened(P, d, 0.03, SKIN["out"]) * calm
    return [q + Vector(v) for q, v in zip(Q, d * eases(np.asarray(up), 0.0, 0.08)[:, None])]


def swinging(kind, part):
    """How a kind's neck goes as its head swings: round the same spot low down for Swim's long neck, else round one that goes along with the head."""
    s, m = swing_(), head_goes(kind) - lever(kind)

    def go(q, w):
        y, z = q.y - m.y - s["pivot"][0], q.z - m.z - s["pivot"][1]
        if part == "a":
            a = G["SWING_A"] * w
            return Vector((q.x, q.y - a * z, q.z + a * y))
        b = G["SWING_B"] * w
        return Vector((q.x, q.y - b * y, q.z - b * z))
    return go


def lever(kind):
    """How much further than today the head is from the spot it swings round."""
    return head_goes(kind) if kind == "swim" else Vector()


def change(p, q, w, new, old):
    return (new(q, w) - q) - (old(p, w) - p)


def add_keys(obj, P, kind, to, turns=None, sway=None, lies=None):
    """One kind's shape keys for something: P: its points today; to: where they go."""
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)
    co = lambda i: obj.data.vertices[i].co
    moves = {"": [q - p for p, q in zip(P, to)]}
    none = Vector()
    if turns:
        moves["_curl"] = [change(p, q, w, asleep(kind), lambda a, b: G["curled"](a, 0.0, b)) if w else none for p, q, w in zip(P, to, turns)]
        if lies:   # (its long neck: `lying`)
            own = obj.data.shape_keys.key_blocks.get("curl")   # (clothes are pinned to the skin asleep: not quite `curled`)
            moves["_curl"] = [(z - q) - (own.data[i].co - co(i) if own else G["curled"](p, 0.0, w) - p) for i, (p, q, w, z) in enumerate(zip(P, to, turns, lies))]
    if sway:
        for part, end in (("a", "_swing"), ("b", "_swingb")):
            if part == "a" or kind == "swim":
                new, old = swinging(kind, part), swinging(None, part)
                moves[end] = [change(p, q, w, new, old) if w else none for p, q, w in zip(P, to, sway)]
    least = {"": "lean", "_curl": "curl", "_swing": "swing", "_swingb": "swing"}
    if max(d.length for d in moves[""]) < LEAST["lean"]:
        return
    for end, by in moves.items():
        if max(d.length for d in by) < LEAST[least[end]]:
            continue
        key = obj.shape_key_add(name="lean_" + kind + end, from_mix=False)
        for i, d in enumerate(by):
            key.data[i].co = co(i) + d


def paint_uvs(me, uv):
    lay = me.uv_layers.get("Paint") or me.uv_layers.new(name="Paint")
    for loop in me.loops:
        x, y = uv[loop.vertex_index]
        lay.data[loop.index].uv = (x, 1.0 - y)   # (glTF counts from the other end)


def shape_skin(body, legs, tail):
    """The keys of the dino itself (after its curl and swing ones), and its paint."""
    ball = next(c for c in tail.children if c.name == "TailBall")
    for kind in KEYS:
        A = AT[kind]
        A["asleep"] = lying(kind, body, A["body"], SKIN["up"], SKIN["head"]) if kind == "swim" else None
        add_keys(body, SKIN["at"], kind, A["body"], SKIN["turns"], SKIN["sways"], A["asleep"])
        for o, a, b in [(leg, AT[None]["legs"][leg.name], A["legs"][leg.name]) for leg in legs] + [(tail, AT[None]["tail"], A["tail"]), (ball, [v.co.copy() for v in ball.data.vertices], A["ball"])]:
            add_keys(o, a, kind, b)
    # Its speckles (not its cheeks and ears) are marked in the skin's alpha: some kinds go without.
    col = body.data.color_attributes["Col"]
    for i, p in enumerate(SKIN["at"]):
        c = col.data[i].color
        if p.z < 0.75 and c[1] > 0.0:
            col.data[i].color = (c[0], c[1], c[2], 1.0 - min(1.0, c[1] * 1.6))
    # Swim's dots up its neck, and Run's streaks on its sides.
    out = [[0.0, 0.0] for _ in SKIN["at"]]
    for j, (kind, what) in enumerate((("swim", "dots"), ("run", "streaks"))):
        o = temp("KindSkin", AT[kind]["body"], SKIN["faces"])
        marks = []
        for y, z, *r in KINDS[kind][what]:
            for s in (-1, 1):
                hit, _n = G["surface_point"](o, (s * 0.9, y, z), (0, y, z))
                marks.append((hit, (0.10, r[0], r[-1])))
        gone(o)
        for i, p in enumerate(AT[kind]["body"]):
            v = max(ease(math.sqrt(sum(((p[k] - c[k]) / r[k]) ** 2 for k in range(3))), 1.22, 0.78) for c, r in marks)
            if v > 0.0:
                out[i][j] = -v
    paint_uvs(body.data, out)


def on_head(name):
    n = name[4:] if name.startswith("Acc_") else ""
    return n in G["HEADWEAR"] or name.startswith(("DgHorn", "DgBud", "DgWhisker", "DgFin"))


def shape_clothes(gear, legs):
    """What it wears goes along with the skin under it (what's on its head, the game moves)."""
    skins, was = G["SKINS"], list(G["SKINS"])
    P0, faces = AT[None]["body"], SKIN["faces"]
    kd = KDTree(len(P0))
    for i, p in enumerate(P0):
        kd.insert(p, i)
    kd.balance()
    legfaces = {leg.name: [tuple(p.vertices) for p in leg.data.polygons] for leg in legs}
    for kind in KEYS:
        A = AT[kind]
        skins[:] = [(P0, faces, A["body"])] + [([q + AT[None]["hips"][leg.name] for q in AT[None]["legs"][leg.name]], legfaces[leg.name], [q + A["hips"][leg.name] for q in A["legs"][leg.name]]) for leg in legs]
        shell = None
        if "shell" in KINDS[kind]:
            pts, f, _d, _s = shell_of(KINDS[kind]["shell"])
            shell = [G["tree_of"](pts, f), G["tree_of"](A["body"], faces)]
        for g in gear:
            if on_head(g.name):
                continue
            assert not (g.parent and g.parent.name.startswith("Leg")), g.name + " is on a flipper"
            loc = g.matrix_world.translation if g.parent else g.location
            P = [v.co + loc for v in g.data.vertices]
            if g.name == "Acc_snail_shell":   # (a hard thing: the game moves it)
                seat = min(P, key=lambda p: (p - Vector((0, 0.10, 0.70))).length)
                A["shell"] = sum((A["body"][i] - P0[i] for _c, i, _d in kd.find_n(seat, 40)), Vector()) / 40
                continue
            start = None
            if kind == "swim" and ("bandana" in g.name or "scarf" in g.name):   # (it sits where the neck doesn't stretch yet, and keeps its shape)
                start = [sum((A["body"][i] - P0[i] for _c, i, _d in kd.find_n(p - Vector((0, -0.03, NECKWEAR)), 24)), Vector()) / 24 for p in P]
            to = G["grown_cloth"](g, loc, 0, None, start)
            for i, p in enumerate(P):   # (what's on its head stays with the head, not its fins)
                _c, j, _d = kd.find(p)
                w = float(SKIN["head"][j])
                if w > 0.0:
                    to[i] = to[i].lerp(p + head_goes(kind), w)
            if shell and g.name.startswith("Dg"):   # (a dragon's spines stand on its shell)
                for i, q in enumerate(to):
                    a, b = (t.ray_cast(Vector((0, q.y, 2.0)), -Z)[0] for t in shell)
                    if a and b:
                        to[i] = q + Z * max(0.0, a.z - b.z)
            lies = None
            if A.get("asleep"):   # (…asleep too)
                skins.insert(0, (A["body"], faces, A["asleep"]))
                lies = G["grown_cloth"](g, loc, 0, to)
                skins.pop(0)
            add_keys(g, P, kind, to, [T.head_turns(p) for p in P], [sways(p) for p in P], lies)
    skins[:] = was


def shape_tail_bits(o):
    """A dragon's spines along its tail."""
    off = o.matrix_world.translation - Vector(G["SWIM"]["tail_base"])
    P = [v.co + off for v in o.data.vertices]
    for kind in KEYS:
        add_keys(o, P, kind, tail_points(P, kind))


def write():
    """models/swim_evolutions.json: how far the parts that aren't skin go, for the game (in the models' own axes)."""
    g = lambda q: [round(q[0], 4), round(q[2], 4), round(-q[1], 4)]

    def box(P):   # how far a body reaches: to the side, front, back, up
        P = np.array([p[:] for p in P])
        lo, hi = P.min(0), P.max(0)
        return [round(float(q), 4) for q in (max(-lo[0], hi[0]), -lo[1], -hi[1], hi[2])]

    def wing(kind, on):
        with numbers(kind) as S:
            sy, sz = S["shoulder"]
        hit, n = G["surface_point"](on, (0.9, sy, sz), (0, sy, sz))
        return hit - n * 0.025
    skin = lambda k: temp("KindSkin", AT[k]["body"], SKIN["faces"])
    o = skin(None)
    wing0, size0 = wing(None, o), G["SWIM"]["wing_size"]
    gone(o)
    tail0 = tail_mid(None)
    out = {"box": box(AT[None]["body"])}
    side = lambda q: Vector((-q.x, q.y, q.z))
    for kind in KEYS:
        d, A = KINDS[kind], AT[kind]
        o = skin(kind)
        bare = wing(None, o) if "shell" in d else None   # (with its shell put away for another one: back on its shoulders)
        if "shell" in d:
            gone(o)
            pts, f, *_ = shell_of(d["shell"])
            o = temp("KindShell", pts, f)
        by = wing(kind, o) - wing0
        gone(o)
        tail = tail_mid(kind)
        up = box(A["body"])
        k = out[kind] = {"lift": lift_of(kind), "head": g(head_goes(kind)), "nap": g(nap_of(kind)), "lever": g(lever(kind)), "tail": g(tail[0] - tail0[0]), "ball": g(tail[4] - tail0[4]),
                         "box": up, "shell": g(A.get("shell", Vector())), "wing_size": round(d.get("wing_size", size0) / size0, 4), "wing_lean": 0.0, "WingR": g(by), "WingL": g(side(by))}
        if bare:
            k["BareR"], k["BareL"] = g(bare - wing0), g(side(bare - wing0))
        for leg, h in A["hips"].items():
            k[leg] = g(h - AT[None]["hips"][leg])
    json.dump(out, open(os.path.join(G["OUT"], "swim_evolutions.json"), "w", newline="\n"), indent=1)
