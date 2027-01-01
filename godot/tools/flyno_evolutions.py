"""The flyno's second evolutions: it leans toward Swim, Fly, Run and Power as it trains (scripts/evolved.gd,
Tune.LEANING). The looks are the owner's picks, concepts/flyno_evolutions (12_final_four.png), all with its round
feathered wings, and each with a mane of its own on its chest:
Swim a sea dragon, Fly a sky dragon (without horns: dragonfruit gives those), Run a feathered runner, Power a
shaggy one with plates down its back.
Used by make_models.py while it builds the flyno. It works just like run_evolutions.py, and borrows most of it:
this has its own copy of that, with the flyno's numbers and body put in. What's different:
- its wings have a shape for each (they're the flyno's own, longer, taller or swept back);
- its crest (part of its skin) and its chest ("Ruff") make way for the new ones; only Fly keeps the crest;
- a new mane has a "flat" shape too, for lying under a bandana, like the chest has.
Everything here stands as if its legs were no longer than today's: the game lifts it (lift)."""
import copy
import importlib.util
import json
import math
import os
import sys
from contextlib import contextmanager

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swim_evolutions as F
import trike_evolutions as T
from swim_evolutions import ease, line_through, temp

_own = importlib.util.spec_from_file_location("flyno_evolutions_run", os.path.join(os.path.dirname(os.path.abspath(__file__)), "run_evolutions.py"))
R = importlib.util.module_from_spec(_own)
_own.loader.exec_module(R)
KEYS, AT, SKIN, Part, joined = R.KEYS, R.AT, R.SKIN, R.Part, R.joined
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

# In m, z up, facing -y. move: how far the head goes (back, up) on its neck. lift: how much longer its legs are. nap: how
# far the sleeping head goes from where it would lie. wing: how long (back) and tall its wings are, next to today's.
# The rest replaces the flyno's own numbers (make_models.py's FLY).
KINDS = {
    # Low and long, a wavy fin from its brow to its hips, webbed ears and feet, whiskers, and fins on its chest opened out like an umbrella.
    "swim": {"move": (0.0, 0.0), "lift": -0.055, "nap": (0.0, 0.0, 0.0), "wing": (0.86, 0.90),
             "frame": {"torso": ((0, -0.01, 0.550), (0.205, 0.31, 0.200)), "more": (((0, 0.21, 0.580), (0.165, 0.25, 0.135)), ((0, 0.38, 0.565), (0.185, 0.21, 0.165))), "leg_r": 0.080},
             "tail_base": (0, 0.50, 0.590), "tail_tip": (0, 1.46, 0.760), "tail_bend": (0, 0.03, -0.17), "tail_r": (0.165, 0.128, 0.094, 0.066, 0.046), "tail_ball": 0.125,
             "dots": ((-0.02, 0.575, 0.036), (0.11, 0.560, 0.044), (0.24, 0.560, 0.036))},   # along its sides: y, z, how big
    # Big wings with colored tips, its crest as it is, a kite of a fin before its puffball, a collar of cloud.
    "fly": {"move": (0.0, 0.01), "lift": 0.02, "nap": (0.0, 0.0, 0.0), "wing": (1.16, 1.24), "wing_up": (0.40, 0.12, 0.90),
            "frame": {"torso": ((0, -0.02, 0.560), (0.200, 0.27, 0.200)), "chest": ((0, -0.26, 0.57), (0.175, 0.20, 0.235)), "leg_r": 0.074},
            "tail_tip": (0, 1.42, 0.86), "tail_bend": (0, 0.03, -0.17)},
    # Long legs with little feathers at the heels, wings swept back, a crest swept back from its brow to its tail, a ringed
    # tail (accents.py's RINGS), and its chest in frills of two colors that melt into each other.
    "run": {"move": (-0.055, -0.035), "lift": 0.085, "nap": (0.0, 0.0, 0.0), "wing": (1.06, 0.80), "wing_up": (0.36, 0.52, 0.78), "shoulder": (0.00, 0.70),
            "frame": {"torso": ((0, -0.03, 0.560), (0.190, 0.28, 0.190)), "more": (((0, 0.20, 0.605), (0.130, 0.24, 0.110)), ((0, 0.37, 0.580), (0.175, 0.19, 0.165))), "chest": ((0, -0.29, 0.56), (0.165, 0.20, 0.215)),
                      "legs": {"FL": (-0.165, -0.20), "FR": (0.165, -0.20), "BL": (-0.170, 0.39), "BR": (0.170, 0.39)}, "thigh": (0.112, 0.180, 0.205), "leg_r": 0.070, "foot": (0.088, 0.128, 0.076)},
            "tail_base": (0, 0.50, 0.600), "tail_tip": (0, 1.42, 0.860), "tail_bend": (0, 0.03, -0.12), "tail_r": (0.150, 0.118, 0.092, 0.068, 0.046)},
    # Broad, with a great shaggy mane, a crown of a crest, feather boots, and plates down its back and tail.
    "power": {"move": (-0.03, 0.025), "lift": 0.0, "nap": (0.0, 0.0, 0.0), "wing": (1.0, 0.98), "wing_up": (0.42, 0.22, 0.88), "shoulder": (0.12, 0.74),
              "frame": {"torso": ((0, -0.02, 0.555), (0.270, 0.31, 0.240)), "more": (((0, 0.20, 0.575), (0.215, 0.25, 0.180)), ((0, 0.37, 0.560), (0.230, 0.21, 0.200))), "chest": ((0, -0.26, 0.56), (0.240, 0.23, 0.260)),
                        "shoulders": ((0, -0.10, 0.68), (0.215, 0.22, 0.185)), "legs": {"FL": (-0.225, -0.18), "FR": (0.225, -0.18), "BL": (-0.225, 0.37), "BR": (0.225, 0.37)},
                        "haunch": (0.130, 0.150, 0.17), "thigh": (0.145, 0.190, 0.205), "leg_r": 0.108, "foot": (0.130, 0.165, 0.092)},
              "tail_base": (0, 0.52, 0.590), "tail_tip": (0, 1.24, 0.930), "tail_bend": (0, 0.05, -0.15), "tail_r": (0.190, 0.145, 0.100, 0.070, 0.050), "tail_ball": 0.150},
}
HEAD = ("skull", "dome", "nape", "jaw", "snout", "nose")
CROWNED = ("fly",)            # these keep today's crest
WING_K = 0.96                 # all their wings are this much of today's size to begin with
NAPE = -0.15                  # m (y): what's in front of here on its back is on its head: a hat goes over that
FLAT = ("Mane", "Bands", "Cloud", "Brolly")   # these lie flat under a bandana
G = None


# ---- The flyno's own numbers and shapes, where run_evolutions.py has the run dino's ----

@contextmanager
def numbers(kind):
    """make_models.py's FLY, changed to a kind's for a while."""
    S, H = G["FLY"], G["FLY_HEAD"]
    was, head = copy.deepcopy(S), list(H)
    if kind:
        d, go = KINDS[kind], Vector((0, *KINDS[kind]["move"]))
        S["frame"].update(copy.deepcopy(d["frame"]))
        S["frame"]["neck"] = tuple((tuple(Vector(c) + go * 0.7 - Z * 0.3 * d["lift"]), r) for c, r in S["frame"].get("neck", G["BABY"]["neck"]))
        for k in HEAD:
            S[k] = (tuple(Vector(was[k][0]) + go), was[k][1])
        S["head"] = tuple(Vector(was["head"]) + go)
        S.update({k: v for k, v in d.items() if k in was and k != "frame"})
        H[:] = [S[k] for k in HEAD]
    try:
        yield S
    finally:
        S.clear()
        S.update(was)
        H[:] = head


def lift_of(kind):
    return KINDS[kind]["lift"] if kind else 0.0


def head_goes(kind):
    return Vector((0, *KINDS[kind]["move"])) if kind else Vector()


def lumps(kind):
    """The lumps its body's made of, its head's first."""
    with numbers(kind) as S:
        B = G["frame_of"]("flyno")
        all_ = [G["face"](S[k], "run_dino") for k in HEAD] + [B["torso"], *B["more"], B["shoulders"], B["chest"], B["chest_low"], B["rump_low"], *B["neck"]]
        all_ += [((x * 0.93, y, B["hip_z"] + 0.07), B["thigh"] if k[0] == "B" else B["haunch"]) for k, (x, y) in B["legs"].items()]
    return np.array([tuple(c) for c, _ in all_], float), np.array([r for _, r in all_], float)


def look_over(body):
    """What of today's skin is head: that keeps its shape, and only moves."""
    P = T.points_of(body.data)
    E = np.array([e.vertices[:] for e in body.data.edges])
    many = np.maximum(np.bincount(E.ravel(), minlength=len(P)), 1)
    around = lambda v: (np.bincount(E[:, 0], v[E[:, 1]], len(P)) + np.bincount(E[:, 1], v[E[:, 0]], len(P))) / many
    c, r = lumps(None)
    near = lambda a, b: np.min([(np.linalg.norm((P - c[i]) / r[i], axis=1) - 1) * min(r[i]) for i in range(a, b)], 0)
    head = ((near(0, 6) < near(6, len(c))) & (P[:, 2] > 0.74)).astype(float)
    for _ in range(16):
        head = around(head)
    SKIN["head"] = head
    SKIN["out"] = np.array([v.normal[:] for v in body.data.vertices])


def body_of(kind, body, P):
    """Where the skin goes: laid onto the kind's own body."""
    with numbers(kind):
        whole = G["dino_body"]("flyno")
    bpy.context.view_layer.update()
    Q = T.lay(body.data, T.carried(P, lumps(None), lumps(kind)), whole, "flyno " + kind)
    R.gone(whole)
    hold = SKIN["head"][:, None]
    d = Q * (1 - hold) + (P + np.array(head_goes(kind)[:])) * hold - P
    calm = 1 - F.eases(hold, 0.8, 1.0)
    d = d * (1 - calm) + F.evened(P, d, R.SMOOTH, SKIN["out"]) * calm
    return [Vector(q) for q in P + d]


def hip_of(kind, n):
    with numbers(kind):
        B = G["frame_of"]("flyno")
        return Vector((*B["legs"][n], B["hip_z"]))


def leg_of(kind, leg):
    """Where a leg's points go, from its hip."""
    n, now = leg.name[3:], [v.co.copy() for v in leg.data.vertices]

    def parts(k):
        with numbers(k):
            B = G["frame_of"]("flyno")
            h, r, (fx, fy, fz) = B["hip_z"] + lift_of(k), B["leg_r"], B["foot"]
        c = [((0, 0, 0.05), (r * 1.18,) * 3), ((0, -0.003, -h * 0.4), (r * 1.02,) * 3), ((0, -0.005, -h + fz + 0.02), (r * 0.96,) * 3), ((0, -0.008, -h + fz), (fx, fy, fz))]
        return np.array([q for q, _ in c], float), np.array([q for _, q in c], float)
    with numbers(kind):
        target = G["dino_leg"]("Target", tuple(hip_of(kind, n) + Z * lift_of(kind)), "flyno")
    red = lambda o: [i for i, c in enumerate(o.data.color_attributes["Col"].data) if c.color[0] > 0.5]
    toes, to = red(leg), [target.data.vertices[i].co.copy() for i in red(target)]
    R.no_toes(target, red(target))
    out = [Vector(q) for q in T.carried(np.array([p[:] for p in now]), parts(None), parts(kind))]
    for i, q in G["settle"](leg.data, list(out), target, sorted(set(range(len(now))) - set(toes))).items():
        out[i] = q
    for i, q in zip(toes, to, strict=True):
        out[i] = q
    R.gone(target)
    return out


R.KINDS, R.HEAD, R.up = KINDS, HEAD, lambda kind: Vector()
R.numbers, R.lift_of, R.head_goes, R.lumps, R.look_over, R.body_of, R.hip_of, R.leg_of = numbers, lift_of, head_goes, lumps, look_over, body_of, hip_of, leg_of
R.swing_ = lambda: G["SWING"]


# ---- What's new on each: parts of their own, as in the draft ----

WING = lambda p: 1.0    # (in its wings' color)
ENDS = (0.0, 0.14, 0.30, 0.47, 0.63, 0.77, 0.88, 0.955, 1.0)   # where along a feather its rings are: closer together at its round end


def soft_tip(t):
    """A feather, fuller toward its end, which is round."""
    return (0.60 + 0.40 * ease(t, 0.0, 0.55)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.56) / 0.44) ** 2.2))


def leaf(name, on, pts, wide, thick, face_to, show, shape=soft_tip, segs=12, **more):
    """One soft feather or plate along a line; all of it grows from where that starts."""
    L, rings = line_through(pts, many=30), []
    for t in ENDS:
        c, side, flat, w, th = F.blade_at(L, t, wide, thick, shape, face_to, 0.0)
        rings.append([c + side * math.cos(a) * w + flat * math.copysign(abs(math.sin(a)) ** 1.15, math.sin(a)) * th for a in (math.tau * j / segs for j in range(segs))])
    P, faces = R.loft(rings)
    return Part(name, on, P, faces, [Vector(pts[0])] * len(P), show, **more)


def quill(name, on, pts, wide, thick, face_to, show, **more):
    return leaf(name, on, pts, wide * 0.92, thick * 1.25, face_to, show, **more)


def rod(name, on, pts, r0, r1, show, segs=8, many=13, **more):
    """A round, tapering rod with a round end."""
    L, rings, up = line_through(pts, many=60), [], None
    for t in [i / (many - 3) * 0.86 for i in range(many - 2)] + [0.95, 1.0]:
        i = min(59, int(t * 60))
        p, go = L[i].lerp(L[i + 1], t * 60 - i), (L[min(60, i + 2)] - L[max(0, i - 1)]).normalized()
        up = X if up is None and abs(go.x) < 0.8 else (up or Z)
        up = (up - go * up.dot(go)).normalized()
        k = (r0 + (r1 - r0) * t) * math.sqrt(max(0.004, 1 - max(0.0, (t - 0.84) / 0.16) ** 2))
        rings.append([p + (up * math.cos(a) + go.cross(up) * math.sin(a)) * k for a in (math.tau * j / segs for j in range(segs))])
    P, faces = R.loft(rings)
    return Part(name, on, P, faces, [Vector(pts[0])] * len(P), show, **more)


def fan(inner, outer, lobes, thick, deep=0.24, moon=7, each=9, M=7, dome=None):
    """Feathers side by side as one soft leaf with a scalloped edge. inner: the line it grows from; outer: where its tips
    reach; each: points along each feather; dome: how far its middle stands out. (R.fan, with as many points as it needs.)"""
    N = lobes * each if lobes > 1 else 24
    A, B, D = line_through(inner, many=N), line_through(outer, many=N), line_through(dome, many=N) if dome else None
    rings = []
    for i in range(N + 1):
        u = i / N
        n = (A[min(N, i + 1)] - A[max(0, i - 1)]).cross(B[i] - A[i]).normalized()
        far = (1 - deep + deep * abs(math.sin(math.pi * lobes * u)) ** 0.62) * max(0.02, 1 - abs(2 * u - 1) ** moon) ** 0.5
        side = lambda v, k: A[i].lerp(B[i], v * far) + (D[i] * 4 * v * far * (1 - v * far) if D else Vector()) + n * k * thick * math.sqrt(max(0.0, 1 - v ** 3)) * max(0.05, 1 - abs(2 * u - 1) ** 5) ** 0.5
        vs = [math.sin(j / M * math.pi / 2) for j in range(M + 1)]
        rings.append([side(v, 1) for v in vs[:-1]] + [side(1.0, 0)] + [side(v, -1) for v in reversed(vs[:-1])])
    return *R.loft(rings), [A[i] for i in range(N + 1) for _ in range(len(rings[0]))]


def sail(stations, thick, show):
    """The wavy fin, in two pieces that meet in a dip between two waves: the one on its head can go under a hat."""
    waves, each, segs = len(stations), 7, 18
    n = waves * each
    L, U, rings = line_through([s[0] for s in stations], many=n), [s[1] for s in stations], []
    for i, p in enumerate(L):
        q = i / n * (len(stations) - 1)
        j = min(int(q), len(stations) - 2)
        f = q - j
        f = f * f * (3 - 2 * f)
        way = U[j].lerp(U[j + 1], f).normalized()
        h = max(0.004, stations[j][2] * (1 - f) + stations[j + 1][2] * f) * (1 - 0.17 * (1 - abs(math.sin(math.pi * waves * i / n)) ** 0.7))
        c = p + way * (h * 0.5 - 0.02)
        rings.append([c + way * math.cos(a) * (h * 0.5 + 0.02) + X * math.sin(a) * thick * (0.62 - 0.38 * math.cos(a)) * min(1.0, h / 0.06) for a in (math.tau * k / segs for k in range(segs))])
    cut = min(range(1, waves), key=lambda m: abs(L[m * each].y - NAPE)) * each
    out = []
    for name, a, b in (("SailTop", 0, cut), ("Sail", cut, n)):
        P, faces = R.loft(rings[a:b + 1])
        roots = [L[i] for i in range(a, b + 1) for _ in range(segs)]
        end = 0 if name == "Sail" else len(P) - segs   # (where they meet, the end is a piece of its own: no crease shows)
        ring = tuple(range(end, end + segs))
        faces = [f if set(f) != set(ring) else tuple(len(P) + v - end for v in f) for f in faces]
        P, roots = P + [P[v] for v in ring], roots + [roots[v] for v in ring]
        out.append(Part(name, "body", P, faces, roots, show, tone=WING))
    return out


def parts_of(kind, skin, tail):
    """skin, tail: the kind's own, as they stand."""
    out, go, lift = [], head_goes(kind), lift_of(kind)
    a, mid_, way, r_, *_ = R.tail_mid(kind)
    mid = lambda t: a + mid_(t)
    over = lambda t: X.cross(way(t)).normalized() * (1 if X.cross(way(t)).z > 0 else -1)
    top = lambda x, y: G["surface_point"](skin, (x, y, 2.4), (x, y, 0.4 if y < -0.1 else 0.2))
    hip = lambda n: hip_of(kind, n)
    tips = lambda p0, a_, b_, much=1.0: (lambda v, q=Vector(p0): much * ease((v - q).length, min(a_, b_), max(a_, b_)))   # (the accent color is at the tips, never where it grows from)
    line4, line5 = (0, 0.33, 0.67, 1.0), (0, 0.25, 0.5, 0.75, 1.0)

    # Round its neck: g is 0 up the back of it, pi under the chin, + on its left.
    neck = Vector((0, -0.62, 0.785)).normalized()
    back = neck.cross(X).normalized()
    back = back if back.y > 0 else -back
    c0 = Vector((0, -0.235, 0.845)) + go * 0.6 - Z * 0.4 * lift

    def spot(step, g):
        way_, c = X * math.sin(g) + back * math.cos(g), c0 + neck * step
        return G["surface_point"](skin, c + way_ * 0.9, c)[0], way_

    def tiers(name, rows, color, dome=0.0, fade=None):
        """Soft scalloped sheets draped one over another, low to high: (how far up its neck, how far round each way, how
        long, how far it stands out, scallops). color(tier, how far down it): accent. fade(tier, how far down it): the wings' color."""
        all_ = []
        for tier, (step, half, long, open_, lobes) in enumerate(rows):
            A, B, D = [], [], []
            for g in np.linspace(-half, half, 25):
                p, o = spot(step, math.pi + float(g))
                A.append(p - o * 0.03)
                B.append(p + (o * open_ - neck).normalized() * long)
                D.append((o + neck * 0.5).normalized() * dome)
            near = line_through(A, many=132)
            down = lambda v, near=near, f=long: min((v - q).length for q in near) / f
            blend = lambda w: 0.4 + 0.2 * (0.5 - math.sin(math.asin(1 - 2 * w) / 3))   # (undoes the dino shader's crisp edge between two colors)
            all_.append(Part(name, "body", *fan(A, B, lobes, 0.036, deep=0.26, moon=9, dome=D if dome else None), lambda v, t=tier, d=down: color(t, d(v)), tone=(lambda v, t=tier, d=down: blend(fade(t, d(v)))) if fade else WING))
        return joined(name, all_)

    if kind == "swim":
        spots = []
        for y, h in ((-0.56, 0.02), (-0.46, 0.13), (-0.32, 0.185), (-0.20, 0.175), (-0.09, 0.15), (0.06, 0.155), (0.22, 0.155), (0.36, 0.12), (0.46, 0.05)):
            p, n = top(0, y)
            spots.append((p, (n + Y * 0.35).normalized(), h))
        near = line_through([q[0] for q in spots], many=40)
        out += sail(spots, 0.036, lambda v: 0.95 * ease(min((v - q).length for q in near), 0.05, 0.17))
        ears, whiskers = [], []
        for s in (-1, 1):
            foot = [G["surface_point"](skin, (s * 0.9, y + go.y, z + go.z), (0, y + go.y, z + go.z))[0] - X * s * 0.03 for y, z in ((-0.36, 1.145), (-0.27, 1.06), (-0.24, 0.965))]
            far = [foot[0] + Vector((s * 0.170, 0.12, 0.170)), foot[1] + Vector((s * 0.245, 0.24, 0.055)), foot[2] + Vector((s * 0.160, 0.21, -0.055))]
            ears.append(Part("Ears", "body", *fan(foot, far, 3, 0.030, deep=0.17), tips(foot[1], 0.10, 0.31, 0.95), hard=True, tone=WING))
            y, z = -0.855 + go.y, 0.880 + go.z
            p, n = G["surface_point"](skin, (s * 0.9, y, z), (0, y, z))
            line = [p - n * 0.03] + [p + Vector((s * q[0], q[1], q[2])) * 1.25 for q in ((0.050, -0.020, -0.030), (0.095, 0.000, -0.100), (0.140, 0.050, -0.145), (0.190, 0.105, -0.120))]
            whiskers.append(rod("Whiskers", "body", line, 0.019, 0.014, tips(p, 0.105, 0.294, 0.95), hard=True))
        out += [joined("Ears", ears), joined("Whiskers", whiskers)]
        # (its own color at the neck, then one between, then the pale of its wings)
        out.append(tiers("Brolly", ((-0.150, 1.60, 0.34, 1.05, 7), (-0.020, 2.10, 0.36, 1.90, 8)), lambda t, d: 0.0, 0.050, lambda t, d: 0.5 * ease(d, 0.16, 0.50) + 0.5 * ease(d, 0.62, 0.97)))
        for n in ("FL", "FR", "BL", "BR"):   # the webs between its toes
            x, y, _z = hip(n)
            pts, f, _r = R.lump(Vector((x, y - 0.095, 0.024 - lift)), (0.150, 0.135, 0.022))
            out.append(Part("Web" + n, "Leg" + n, pts, f, [Vector((x, y - 0.05, 0.05 - lift))] * len(pts), lambda p: 0.55))
    if kind == "fly":
        kites = []
        for s in (-1, 1):
            kites.append(Part("Kite", "tail", *fan([mid(t) for t in (0.52, 0.70, 0.93)], [mid(0.60) + X * s * 0.16, mid(0.76) + X * s * 0.265, mid(0.97) + X * s * 0.120], 1, 0.032, deep=0.0, moon=3), lambda v: 0.95 * ease(abs(v.x), 0.03, 0.13), tone=WING))
        out.append(joined("Kite", kites))
        puffs = []
        for row, (step, count, size) in enumerate(((-0.200, 10, 0.150), (-0.075, 11, 0.150), (0.045, 10, 0.138))):
            for i in range(count):
                g = math.tau * (i + 0.5 * (row % 2)) / count
                p, o = spot(step, g)
                if p is None or (row == 2 and abs(math.remainder(g, math.tau)) > 2.2):   # (not under its chin)
                    continue
                k = size * (1.0 + 0.13 * math.sin(i * 2.7 + row * 2))
                c = p + o * k * 0.30
                pts, f, _r = puff(c, (k, k, k * 0.95))
                puffs.append(Part("Cloud", "body", pts, f, [p] * len(pts), lambda v, c=c, m=(o * 0.5 - neck).normalized(), q=k: 0.60 * ease((v - c).dot(m), q * 0.15, q * 1.05), tone=WING))
        out.append(joined("Cloud", puffs))
    if kind == "run":
        fuzz = {"MohawkTop": [], "Mohawk": []}   # standing in a crest from its brow to its hips, swept back
        for i, y in enumerate(np.linspace(-0.60, 0.42, 15)):
            f = i / 14
            y = float(y) + go.y * (1 - f)
            p, n = top(0, y)
            n, k = (n + Z).normalized(), float(np.interp(f, (0, 0.16, 0.36, 0.52, 1), (0.60, 1.0, 1.05, 0.85, 0.55)))
            w, q = (n * 0.62 + Y * (0.80 + 0.25 * f)).normalized(), p - n * 0.05
            name = "MohawkTop" if y < NAPE else "Mohawk"
            fuzz[name].append(quill(name, "body", [q + w * 0.42 * k * t + (Y * 0.10 - n * 0.02) * k * t * t for t in line4], 0.080 * k, 0.036, X, tips(p, 0.36 * k, 0.10), hard=name == "MohawkTop"))
        out += [joined(k, v) for k, v in fuzz.items()]
        more = []
        for i, t in enumerate((0.08, 0.22, 0.36, 0.50, 0.64)):
            p, k = mid(t) + over(t) * r_(t) * 0.6, 0.62 - 0.05 * i
            w = (way(t) + over(t) * 0.45).normalized()
            more.append(quill("TailFuzz", "tail", [p + w * 0.36 * k * u for u in line4], 0.078 * k, 0.032, X, tips(p, 0.22 * k, 0.05)))
        out.append(joined("TailFuzz", more))
        for n in ("FL", "FR", "BL", "BR"):   # little wings at its heels
            x, y, _z = hip(n)
            s, heel = (-1 if x < 0 else 1), []
            for i, (dz, long) in enumerate(((0.225, 0.150), (0.175, 0.175), (0.130, 0.140))):
                p, w = Vector((x + s * 0.050, y + 0.035, dz - lift)), Vector((s * 0.30, 0.86, 0.78 - 0.40 * i)).normalized()
                heel.append(quill("Heel", "Leg" + n, [p + w * long * 1.25 * u for u in line4], 0.046, 0.026, (s * 0.95, -0.3, 0.0), tips(p, long * 0.9, 0.03)))
            out.append(joined("Heel" + n, heel))
        # (two colors in turn: each frill starts in the one above's and melts into its own, the top one out of its neck)
        own = lambda t: 0.90 if t % 2 == 0 else 0.0
        out.append(tiers("Bands", ((-0.285, 1.10, 0.19, 0.42, 6), (-0.215, 1.35, 0.19, 0.50, 7), (-0.140, 1.60, 0.19, 0.60, 8), (-0.065, 1.80, 0.18, 0.72, 8), (0.000, 1.95, 0.15, 0.86, 9)),
                         lambda t, d: own(t) * ease(d, 0.10, 0.62) if t == 4 else own(t + 1) + (own(t) - own(t + 1)) * ease(d, 0.58, 0.92),
                         fade=lambda t, d: ease(d, 0.10, 0.62) if t == 4 else 1.0))
    if kind == "power":
        rows = {"Mane": [], "ManeTop": []}   # (the row that stands up behind its head stays when a sweater or a bandana goes over the rest)
        for row, (step, count, long, wide, open_) in enumerate(((-0.190, 13, 0.340, 0.124, 0.75), (-0.080, 13, 0.350, 0.128, 1.05), (0.030, 12, 0.340, 0.124, 1.50), (0.130, 11, 0.300, 0.118, 2.60))):
            for i in range(count):
                g = math.tau * (i + 0.5 * (row % 2)) / count
                p, o = spot(step, g)
                if p is None or (row == 3 and abs(math.remainder(g, math.tau)) > 1.75):   # (not under its chin)
                    continue
                front = 0.5 - 0.5 * math.cos(g)
                k = (1.0 - 0.26 * front) * (1.0 + 0.10 * math.sin(i * 2.4 + row))   # (shorter under its chin; no two the same)
                w = (o * open_ * (1.0 + 1.1 * (1 - front) ** 2) - neck).normalized()   # (standing up behind its head, lying down its chest)
                p, name = p - o * 0.06, "ManeTop" if row == 3 else "Mane"
                rows[name].append(quill(name, "body", [p + w * long * k * t - neck * 0.10 * long * t * t for t in line4], wide * k, 0.060, (neck * 0.9 + o * (0.2 + front)) if front < 0.6 else o, tips(p, long * k * 1.02, long * k * 0.50)))
        out += [joined(k, v) for k, v in rows.items()]
        crown = []
        for x, y, w, long in ((0.0, -0.53, (0, 0.10, 1.0), 0.24), (0.0, -0.42, (0, 0.45, 0.90), 0.33), (0.0, -0.29, (0, 0.80, 0.60), 0.34), (-0.12, -0.42, (-0.50, 0.40, 0.80), 0.26), (0.12, -0.42, (0.50, 0.40, 0.80), 0.26)):
            p, n = top(x, y + go.y)
            w = Vector(w).normalized()
            crown.append(quill("Crown", "body", [p - n * 0.05 + w * long * t + Y * 0.06 * t * t for t in line4], 0.098, 0.052, X if abs(x) < 0.01 else Vector((x, 0, 0)).cross(Y).normalized() + X, tips(p, long * 0.95, long * 0.40), hard=True))
        out.append(joined("Crown", crown))
        for n in ("FL", "FR", "BL", "BR"):   # feather boots
            x, y, _z = hip(n)
            boot = []
            for i in range(9):
                o = Vector((math.sin(math.tau * i / 9), math.cos(math.tau * i / 9), 0))
                p = Vector((x, y - 0.005, 0.255 - lift)) + o * KINDS[kind]["frame"]["leg_r"] * 0.80
                boot.append(quill("Boot", "Leg" + n, [p + (o * 0.40 - Z).normalized() * 0.175 * t for t in line4], 0.062, 0.036, o, tips(p, 0.15, 0.05)))
            out.append(joined("Boot" + n, boot))
        plate = lambda t: (0.45 + 0.55 * ease(t, 0.0, 0.5)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.44) / 0.56) ** 2.0))
        plates = []
        for y, h in ((0.09, 0.430), (0.37, 0.440)):
            p, n = top(0, y)
            n = (n + Z * 0.5 + Y * 0.25).normalized()
            plates.append(leaf("Plates", "body", [p - n * 0.06 + n * (h + 0.06) * t for t in line4], h * 0.32, 0.052, X, tips(p, h * 0.30, h * 0.72, 0.95), plate, 16))
        out.append(joined("Plates", plates))
        plates = []
        for t, h in ((0.13, 0.360), (0.41, 0.290), (0.66, 0.220)):
            spots = [G["surface_point"](o, mid(t) + over(t) * 0.6, mid(t))[0] for o in (tail, skin)]   # (the top of its tail, or of its rump where the tail starts inside it)
            p = max((q for q in spots if q is not None), key=lambda q: (q - mid(t)).dot(over(t)))
            n = (over(t) + way(t) * 0.25).normalized()
            plates.append(leaf("TailPlates", "tail", [p - n * 0.05 + n * (h + 0.05) * u for u in line4], h * 0.34, 0.042, X, tips(p, h * 0.30, h * 0.72, 0.95), plate, 16))
        out.append(joined("TailPlates", plates))
    return out


def puff(at, radii):
    """A round lump with few points (there are many of them)."""
    segs, rows = 14, 9
    pts = [at + Vector((0, 0, -radii[2]))] + [at + Vector((radii[0] * math.sin(b) * math.cos(a), radii[1] * math.sin(b) * math.sin(a), -radii[2] * math.cos(b))) for b in (math.pi * j / rows for j in range(1, rows)) for a in (math.tau * i / segs for i in range(segs))] + [at + Vector((0, 0, radii[2]))]
    row = lambda j, i: 1 + (j - 1) * segs + i % segs
    faces = [(0, row(1, i + 1), row(1, i)) for i in range(segs)] + [(row(j, i), row(j, i + 1), row(j + 1, i + 1), row(j + 1, i)) for j in range(1, rows - 1) for i in range(segs)] + [(row(rows - 1, i), row(rows - 1, i + 1), len(pts) - 1) for i in range(segs)]
    return pts, F.turned_out(pts, faces), [at] * len(pts)


R.parts_of = parts_of


# ---- All of it ----

def get_ready(g, body):
    """Before anything's fitted onto the body."""
    global G
    G = g
    R.get_ready(g, body)


def learn(body, legs, tail):
    """Works out where everything goes for each kind, and makes the new parts."""
    out = R.learn(body, legs, tail)
    for o in out:
        _evo, kind, name = o.name.split("_")
        if name == "Bands":
            stuck_on(o, kind)
        if name in ("Sail", "SailTop"):
            rounded_off(o, kind)
        if name not in FLAT:
            continue
        skin = BVHTree.FromPolygons(AT[kind]["body"], SKIN["faces"])   # lying flat, under a bandana
        full, now = o.data.shape_keys.key_blocks["lean_" + kind], o.data.shape_keys.key_blocks["Basis"]
        to = lying_flat(skin, [k.co.copy() for k in full.data], 0.035 if name == "Brolly" else 0.10)   # (its fins stand out the farthest)
        flat = o.shape_key_add(name="flat", from_mix=False)
        for i, q in enumerate(to):
            flat.data[i].co = now.data[i].co + q - full.data[i].co
    return out


def sleep_at(o, kind, to):
    """Where a part's points are, asleep and all the way to a kind: to(those as they'd be): where they should be."""
    blocks = o.data.shape_keys.key_blocks
    name = "lean_%s_curl" % kind
    more = blocks.get(name) or o.shape_key_add(name=name, from_mix=False)
    P, curl, full = ([k.co.copy() for k in blocks[b].data] for b in ("Basis", "curl", "lean_" + kind))
    now = [m.co + c + f - p * 2 for m, c, f, p in zip(more.data, curl, full, P)]
    for m, c, f, p, t in zip(more.data, curl, full, P, to(now, full)):
        m.co = t - c - f + p * 2


def stuck_on(o, kind):
    """Asleep, soft bands that lie close go along with the skin right under them. (Turned as whole feathers they tore, where the neck bends.)"""
    A = AT[kind]
    lying = [R.asleep(kind)(p, w) for p, w in zip(A["body"], SKIN["turns"])]
    outs, skin = R.normals(lying, SKIN["faces"]), BVHTree.FromPolygons(A["body"], SKIN["faces"])

    def to(_now, full):
        out = []
        for p in full:
            q, n, f, _d = skin.find_nearest(p)
            near = [(1 / (0.002 + (A["body"][j] - q).length) ** 2, j) for j in SKIN["faces"][f]]
            all_ = sum(w for w, _j in near)
            out.append(sum((lying[j] * w for w, j in near), Vector()) / all_ + sum((outs[j] * w for w, j in near), Vector()).normalized() * (p - q).dot(n))
        return out
    sleep_at(o, kind, to)


def rounded_off(o, kind, segs=18):
    """Asleep, its neck bends sharply to the side: right there the fin lies down, and rises again softly on both sides."""
    def to(now, full):
        out, rings = list(now), range(0, len(now), segs)
        bends = [i for i in rings if 0.01 < T.head_turns(full[i + segs // 2]) < 0.97]
        for i in rings:
            low, k = now[i + segs // 2], max(0.08, ease(min((abs(i - b) / segs for b in bends), default=9), 0.0, 6.0))
            for j in range(i, i + segs):
                out[j] = low + (now[j] - low) * k
        return out
    sleep_at(o, kind, to)


def lying_flat(skin, P, much):
    out = []
    for p in P:
        q, n, _i, _d = skin.find_nearest(p)
        high = (p - q).dot(n)
        out.append(q + n * (0.005 + much * max(0.0, high) if high > 0 else max(high, -0.02)))
    return out


def shape_skin(body, legs, tail, wings):
    """The keys of the dino itself (after its curl and swing ones), and its paint."""
    ball = next(c for c in tail.children if c.name == "TailBall")
    n = len(SKIN["at"])   # (its crest comes after these)
    P = [v.co.copy() for v in body.data.vertices]
    skins, outs = {k: A["body"] for k, A in AT.items()}, {k: A["out"] for k, A in AT.items()}
    turns = [T.head_turns(p) for p in P]
    for kind in KEYS:
        A = AT[kind]
        crest, on = R.spikes_in(P, n, skins, outs, kind)
        if kind in CROWNED:
            crest, on = [p + head_goes(kind) for p in P[n:]], range(n, len(P))
        R.add_keys(body, P, kind, A["body"] + crest, turns, [R.sways(p) for p in P], turns[:n] + [turns[i] for i in on])
        R.add_keys(tail, AT[None]["tail"], kind, A["tail"])
        R.add_keys(ball, AT[None]["ball"], kind, A["ball"])
        for leg in legs:
            R.add_keys(leg, AT[None]["legs"][leg.name], kind, A["legs"][leg.name])
        for w in wings:
            R.add_keys(w, [v.co.copy() for v in w.data.vertices], kind, wing_points(w, kind))
    # Its speckles (not its cheeks) are marked in the skin's alpha: they make way for its second evolution.
    col = body.data.color_attributes["Col"]
    for i, p in enumerate(SKIN["at"]):
        c = col.data[i].color
        if p.z < 0.75 and c[1] > 0.0:
            col.data[i].color = (c[0], c[1], c[2], 1.0 - min(1.0, c[1] * 1.6))
    # Swim's dots along its sides.
    o = temp("KindSkin", AT["swim"]["body"], SKIN["faces"])
    marks = [(G["surface_point"](o, (s * 0.9, y, z), (0, y, z))[0], (0.10, r, r)) for y, z, r in KINDS["swim"]["dots"] for s in (-1, 1)]
    R.gone(o)
    F.paint_uvs(body.data, [(-max(ease(math.sqrt(sum(((p[k] - c[k]) / r[k]) ** 2 for k in range(3))), 1.22, 0.78) for c, r in marks), 0.0) for p in AT["swim"]["body"]] + [(0.0, 0.0)] * (len(P) - n))


def wing_ways(kind, s):
    """Which way a wing stands: up along it, back, and out (make_models.py's dino_wings)."""
    with numbers(kind) as S:
        ux, uy, uz = S["wing_up"]
    u = Vector((s * ux, uy, uz)).normalized()
    b = Vector((s * 0.10, 1, 0.1))
    b = (b - u * b.dot(u)).normalized()
    out = u.cross(b)
    return u, b, out if out.x * s > 0 else -out


def wing_points(wing, kind):
    """Where a wing's points go, from where it joins."""
    s = -1 if wing.name.startswith("WingL") else 1
    (u, b, o), (u1, b1, o1), (long, tall) = wing_ways(None, s), wing_ways(kind, s), KINDS[kind]["wing"]
    return [u1 * v.co.dot(u) * tall * WING_K + b1 * v.co.dot(b) * long * WING_K + o1 * v.co.dot(o) * WING_K for v in wing.data.vertices]


def shape_ruff(ruff, seats):
    """Today's fluffy chest makes way for the new ones: each tuft shrinks in under the skin, where it grows."""
    P, each = [v.co.copy() for v in ruff.data.vertices], len(ruff.data.vertices) // len(seats)
    base = AT[None]["body"]
    skin = BVHTree.FromPolygons(base, SKIN["faces"])
    for kind in KEYS:
        A, to, turns, sways = AT[kind], [], [], []
        for i, at in enumerate(seats):
            q, _n, f, _d = skin.find_nearest(at[0])
            near = SKIN["faces"][f]
            root = sum((A["body"][j] - A["out"][j] * R.UNDER for j in near), Vector()) / len(near)
            to += [root + (p - at[0]) * 0.10 for p in P[i * each:(i + 1) * each]]
            turns += [sum(SKIN["turns"][j] for j in near) / len(near)] * each
            sways += [sum(SKIN["sways"][j] for j in near) / len(near)] * each
        blocks = ruff.data.shape_keys.key_blocks
        for end, own in (("", None), ("_curl", "curl"), ("_swing", "swing_a")):   # (…and goes wherever that spot does)
            key = ruff.shape_key_add(name="lean_" + kind + end, from_mix=False)
            for j, (p, q) in enumerate(zip(P, to)):
                if not own:
                    key.data[j].co = q
                else:
                    moved = R.asleep(kind)(q, turns[j]) if own == "curl" else R.swinging(kind, "a")(q, sways[j])
                    key.data[j].co = p + (moved - q) - (blocks[own].data[j].co - p)


R.COVERS, R.SITS, R.HIGH, R.TINY = (), ("party_hat", "holly_sprig", "lily_pad"), {}, {}
shape_clothes = R.shape_clothes
off_thighs = R.off_thighs


def trousers(g, P, to, skins):
    """Trouser legs on thicker legs (Power's) are wider all the way round. (Fitted to the skin, they crumpled over its feet.)"""
    kind = next(k for k in KEYS if AT[k]["body"] is skins[0][2])
    thick = []
    for k in (None, kind):
        with numbers(k):
            B = G["frame_of"]("flyno")
            thick.append((B["leg_r"], B["hip_z"]))
    much = thick[1][0] / thick[0][0]
    if not (g.parent and g.parent.name.startswith("Leg")) or much < 1.1:
        return off_thighs(g, P, to, skins)
    hip0, hip, z = AT[None]["hips"][g.parent.name], AT[kind]["hips"][g.parent.name], thick[0][1]
    wide = lambda p: hip + Vector(((p.x - hip0.x) * much, (p.y - hip0.y) * much, p.z - hip0.z))
    return [q.lerp(wide(p), 1 - ease(p.z, z - 0.02, z + 0.14)) for p, q in zip(P, to)]


R.off_thighs = trousers


def shape_tail_bits(o):
    """A dragon's spines along its tail."""
    off = o.matrix_world.translation - Vector(G["FLY"]["tail_base"])
    P = [v.co + off for v in o.data.vertices]
    for kind in KEYS:
        R.add_keys(o, P, kind, R.tail_points(P, kind))


def write():
    """models/flyno_evolutions.json: how far the parts that aren't skin go, for the game (in the models' own axes)."""
    g = lambda q: [round(q[0], 4), round(q[2], 4), round(-q[1], 4)]

    def box(P):   # how far a body reaches: to the side, front, back, up
        P = np.array([p[:] for p in P])
        lo, hi = P.min(0), P.max(0)
        return [round(float(q), 4) for q in (max(-lo[0], hi[0]), -lo[1], -hi[1], hi[2])]

    def wing(kind):
        with numbers(kind) as S:
            sy, sz = S["shoulder"]
        o = temp("KindSkin", AT[kind]["body"], SKIN["faces"])
        hit, n = G["surface_point"](o, (0.9, sy, sz), (0, sy, sz))
        R.gone(o)
        return hit - n * 0.03
    wing0, tail0 = wing(None), R.tail_mid(None)
    out = {"box": box(AT[None]["body"])}
    for kind in KEYS:
        A, tail, by = AT[kind], R.tail_mid(kind), wing(kind) - wing0
        long, tall = KINDS[kind]["wing"]
        k = out[kind] = {"lift": lift_of(kind), "head": g(head_goes(kind)), "nap": g(R.nap_of(kind)), "lever": [0.0, 0.0, 0.0], "tail": g(tail[0] - tail0[0]), "ball": g(tail[4] - tail0[4]),
                         "box": box(A["body"]), "shell": g(A.get("shell", Vector())), "wing_size": round(math.sqrt(long * tall) * WING_K, 4), "wing_lean": 0.0, "WingR": g(by), "WingL": g(Vector((-by.x, by.y, by.z)))}
        for leg, h in A["hips"].items():
            k[leg] = g(h - AT[None]["hips"][leg])
    json.dump(out, open(os.path.join(G["OUT"], "flyno_evolutions.json"), "w", newline="\n"), indent=1)
