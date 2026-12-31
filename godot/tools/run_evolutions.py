"""The run dino's second evolutions (README "Second evolutions"): four two-legged dinosaurs it leans toward as
it trains. Swim: a baryonyx, who caught fish. Fly: a microraptor, who glided on four wings. Run: a dilophosaurus with
two tall crests. Power: a pachycephalosaurus, who bonked heads, in a helmet bordered with knobs. make_models.py calls
this while it builds the run dino; it borrows its way of laying skin onto a shape from trike_evolutions.py, and
its fins and helpers from swim_evolutions.py.

KINDS says what each looks like (the owner's picks, concepts/run_evolutions), in m as it stands in the end: numbers
that take the place of make_models.py's RUN. The tail ball always ends the tail (the owner's wish).
- The skin, legs, arms, tail, tail ball and clothes carry each as a shape key, "lean_<stat>", with "…_curl" and
  "…_swing" for what it changes about curling up and about swinging the head.
- The head moves ("move"), and the game moves the face, hats and glasses with it (scripts/evolved.gd). Right round the
  eyes it keeps its shape, so they sit just so; what's worn on it has a shape key for the rest (a longer snout, a helmet).
- What today's run dino hasn't got at all (a fin, feathers, crests, a helmet) are parts of their own,
  "Evo_<stat>_<what>", tucked away inside it until it leans that way. Today's spikes tuck themselves in to make way.
- Dots (Swim) and stripes (Run) are minus numbers in the UVs: toon_dino.gdshader's "later" brings them in.
- Where everything that isn't skin goes is written to models/run_evolutions.json."""
import copy, json, math, os
from contextlib import contextmanager
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree
import trike_evolutions as T
import swim_evolutions as F
from swim_evolutions import ease, eases, evened, gone, line_through, paint_uvs, temp, turned_out

KEYS, LEAST = T.KEYS, T.LEAST
X, Z = Vector((1, 0, 0)), Vector((0, 0, 1))
# In m, z up, facing -y. move: how far the head goes (back, up). lift: how much higher the whole of it stands (longer
# legs). nap: how far the sleeping head goes from where it would lie (to its side, back, up). fold: how far its arms (left,
# right) fold in then, next to today's: its head lies on the right one, and feathers stay down along its sides.
KINDS = {
    # A longer, slimmer snout, one soft fin from its head to its tail (tall there, like a newt's), a big hook of a
    # claw on each hand, webbed feet.
    "swim": {"move": (-0.030, -0.050), "lift": 0.0, "nap": (0.0, 0.0, 0.055), "fold": (1.0, -0.5),
             "snout": ((0, -0.870, 1.070), (0.210, 0.300, 0.160)), "jaw": ((0, -0.690, 0.980), (0.225, 0.290, 0.125)),
             "belly": ((0, -0.07, 0.50), (0.285, 0.32, 0.255)), "hips": ((0, 0.18, 0.50), (0.255, 0.30, 0.22)),
             "tail_base": (0, 0.400, 0.500), "tail_tip": (0, 1.230, 0.830), "tail_bend": (0, 0.02, -0.120), "tail_r": (0.200, 0.135, 0.090, 0.058, 0.040),
             "foot": (0.175, 0.250, 0.075),
             "dots": ((0.09, 0.735, 0.040), (0.21, 0.700, 0.046), (0.33, 0.650, 0.036))},   # along its sides: y, z, how big
    # Feathers down its arms, its legs and its tail, a tuft on its head.
    "fly": {"move": (0.000, 0.030), "lift": 0.06, "nap": (0.0, 0.0, 0.030), "fold": (0.0, 0.0),
            "chest": ((0, -0.20, 0.745), (0.225, 0.20, 0.25)), "belly": ((0, -0.06, 0.575), (0.240, 0.25, 0.235)), "hips": ((0, 0.14, 0.575), (0.220, 0.24, 0.200)), "back": ((0, 0.05, 0.780), (0.195, 0.23, 0.180)),
            "neck": (((0, -0.24, 0.92), 0.185), ((0, -0.30, 1.10), 0.190)),
            "legs": {"BL": (-0.175, 0.11, 0.50), "BR": (0.175, 0.11, 0.50)}, "thigh": (0.125, 0.175, 0.185), "leg_r": 0.092, "foot": (0.120, 0.185, 0.090),
            "arms": {"FL": (-0.195, -0.30, 0.790), "FR": (0.195, -0.30, 0.790)},
            "tail_base": (0, 0.330, 0.580), "tail_tip": (0, 1.140, 0.960), "tail_bend": (0, 0.03, -0.130), "tail_r": (0.170, 0.110, 0.072, 0.050, 0.036),
            "shoulder": (0.02, 0.89), "wing_size": 1.25},
    # Two tall crests swept back from its brow, long legs, racing stripes. Its head stands over its toes and its tail
    # sweeps up, so it's steady on its feet: a longer body looked about to topple over (the owner).
    "run": {"move": (0.000, 0.065), "lift": 0.14, "nap": (0.0, 0.0, 0.075), "fold": (1.0, 0.6),
            "chest": ((0, -0.200, 0.815), (0.230, 0.210, 0.245)), "belly": ((0, -0.060, 0.665), (0.245, 0.255, 0.225)), "hips": ((0, 0.115, 0.655), (0.240, 0.240, 0.205)), "back": ((0, 0.040, 0.835), (0.195, 0.230, 0.180)),
            "neck": (((0, -0.235, 0.960), 0.190), ((0, -0.300, 1.140), 0.195)),
            "legs": {"BL": (-0.190, 0.040, 0.580), "BR": (0.190, 0.040, 0.580)}, "thigh": (0.142, 0.210, 0.205), "leg_r": 0.105, "foot": (0.134, 0.240, 0.095),
            "arms": {"FL": (-0.200, -0.330, 0.830), "FR": (0.200, -0.330, 0.830)},
            "tail_base": (0, 0.310, 0.660), "tail_tip": (0, 1.010, 1.080), "tail_bend": (0, 0.05, -0.130), "tail_r": (0.175, 0.112, 0.076, 0.052, 0.038),
            "shoulder": (0.020, 0.920), "wing_size": 0.95,
            "stripes": ((-0.015, 0.036), (0.105, 0.036), (0.215, 0.030))},   # over its back and down its sides: y, half as wide
    # A thick, round helmet with a soft edge and a row of knobs along it, a broad chest, stout legs, bumps down its back.
    "power": {"move": (0.010, -0.030), "lift": -0.02, "nap": (0.0, 0.0, 0.010), "fold": (1.0, 0.1), "dome": ((0, -0.285, 1.375), (0.345, 0.335, 0.315)),
              "neck": (((0, -0.22, 0.88), 0.265), ((0, -0.29, 1.04), 0.250)), "chest": ((0, -0.20, 0.720), (0.320, 0.26, 0.285)), "belly": ((0, -0.06, 0.510), (0.340, 0.31, 0.280)), "hips": ((0, 0.15, 0.510), (0.310, 0.28, 0.240)), "back": ((0, 0.06, 0.770), (0.275, 0.26, 0.215)),
              "legs": {"BL": (-0.235, 0.09, 0.42), "BR": (0.235, 0.09, 0.42)}, "thigh": (0.175, 0.215, 0.215), "leg_r": 0.145, "foot": (0.165, 0.225, 0.110),
              "arms": {"FL": (-0.285, -0.33, 0.750), "FR": (0.285, -0.33, 0.750)}, "arm": 1.30,
              "tail_base": (0, 0.380, 0.510), "tail_tip": (0, 1.030, 0.810), "tail_bend": (0, 0.03, -0.110), "tail_r": (0.225, 0.165, 0.118, 0.080, 0.055), "tail_ball": 0.118,
              "shoulder": (0.030, 0.890), "wing_size": 0.95},
}
HEAD = ("skull", "dome", "snout", "jaw")
FACE = {"swim": (0.06, 0.15), "power": (0.12, 0.25)}   # m from the eyes: the head keeps its shape to here, and has the kind's own from there
                             # (Swim's closer in: its brow dips down to its long snout)
SMOOTH = 0.020               # m: steps are evened out about this far around
UNDER = 0.045                # m: how far under the skin what's tucked away sits
COVERS = ("winter_hat", "flying_cap")                 # hats that go right over a crest, tuft or helmet: the game puts those away
SITS = ("party_hat", "holly_sprig", "lily_pad")       # …and ones that only sit on it: they keep their shape
FACES = ("pilot_goggles", "swim_goggles", "sunglasses", "round_glasses", "slick_shades", "shutter_shades", "eyepatch")
HIGH = {"run": {"lily_pad": (0, 0.14, 0.30)}}          # a lily pad floats on top of its two crests
TINY = {"run": {"party_hat": 0.62}}                   # a party hat small enough to go between its crests

G = None
AT = {}      # kind (None: today's) -> where everything is, as the model has it (without the lift)
SKIN = {}    # the body today


@contextmanager
def numbers(kind):
    """make_models.py's RUN, changed to a kind's for a while."""
    S = G["RUN"]
    was = copy.deepcopy(S)
    if kind:
        d, go = KINDS[kind], Vector((0, *KINDS[kind]["move"]))
        for k in HEAD:
            S[k] = (tuple(Vector(was[k][0]) + go), was[k][1])
        S["head"] = tuple(Vector(was["head"]) + go)
        S["speckles"] = ()
        S.update({k: v for k, v in d.items() if k in was})
    try:
        yield S
    finally:
        S.clear()
        S.update(was)


def lift_of(kind):
    return KINDS[kind]["lift"] if kind else 0.0


def up(kind):
    return Z * lift_of(kind)


def head_goes(kind):
    return Vector((0, *KINDS[kind]["move"])) - up(kind) if kind else Vector()


# ---- The body ----

def lumps(kind):
    with numbers(kind) as S:
        all_ = [G["face"](S[k], "run_dino") for k in HEAD] + [S[k] for k in ("chest", "belly", "hips", "back")] + [(c, (r,) * 3) for c, r in S["neck"]]
    return np.array([c for c, _ in all_], float) - np.array(up(kind)[:]), np.array([r for _, r in all_], float)


def look_over(body):
    """What of today's skin is head, and what's right round the eyes."""
    P = T.points_of(body.data)
    E = np.array([e.vertices[:] for e in body.data.edges])
    many = np.maximum(np.bincount(E.ravel(), minlength=len(P)), 1)
    around = lambda v: (np.bincount(E[:, 0], v[E[:, 1]], len(P)) + np.bincount(E[:, 1], v[E[:, 0]], len(P))) / many
    c, r = lumps(None)
    near = lambda a, b: np.min([(np.linalg.norm((P - c[i]) / r[i], axis=1) - 1) * min(r[i]) for i in range(a, b)], 0)
    head = ((near(0, 4) < near(4, len(c))) & (P[:, 2] > 0.95)).astype(float)
    for _ in range(16):
        head = around(head)
    eyes = [np.array(bpy.data.objects["Eye" + s].matrix_world.translation[:]) for s in "LR"]
    SKIN["head"] = head
    SKIN["eyes"] = np.min([np.linalg.norm(P - e, axis=1) for e in eyes], 0)
    SKIN["out"] = np.array([v.normal[:] for v in body.data.vertices])


def body_of(kind, body, P):
    """Where the skin goes: laid onto the kind's own body."""
    with numbers(kind):
        whole = G["run_body"]()
    for v in whole.data.vertices:
        v.co -= up(kind)
    bpy.context.view_layer.update()
    Q = T.lay(body.data, T.carried(P, lumps(None), lumps(kind)), whole, "run dino " + kind)
    gone(whole)
    hold = (1 - eases(SKIN["eyes"], *FACE[kind]) if kind in FACE else SKIN["head"])[:, None]
    d = Q * (1 - hold) + (P + np.array(head_goes(kind)[:])) * hold - P
    calm = (1 - eases(hold, 0.8, 1.0))
    d = d * (1 - calm) + evened(P, d, SMOOTH, SKIN["out"]) * calm
    return [Vector(q) for q in P + d]


def normals(pts, faces):
    tris = np.array([(f[0], a, b) for f in faces for a, b in zip(f[1:], f[2:])])
    return [Vector(n) for n in T.normals(np.array([p[:] for p in pts]), tris)]


# ---- Legs, arms and tail ----

def hip_of(kind, n):
    with numbers(kind) as S:
        return Vector({**S["legs"], **S["arms"]}[n]) - up(kind)


def no_toes(target, toes):
    """(The skin settles on the foot, not on its toes.)"""
    bm = bmesh.new()
    bm.from_mesh(target.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in toes], context="VERTS")
    bm.to_mesh(target.data)
    bm.free()


def leg_of(kind, leg):
    """Where a leg's (or arm's) points go, from its hip."""
    n, now = leg.name[3:], [v.co.copy() for v in leg.data.vertices]
    if n[0] == "F":
        return [p * KINDS[kind].get("arm", 1.0) for p in now]

    def parts(k):
        with numbers(k) as S:
            h, (fx, fy, fz), r = S["legs"][n][2], S["foot"], S["leg_r"]
            c = [((0, 0, -0.02), S["thigh"]), ((0, 0.02, -0.10), (r * 1.1,) * 3), ((0, 0.01, -h / 2), (r,) * 3), ((0, 0, -h + fz + 0.02), (r,) * 3), ((0, -0.05, -h + fz), (fx, fy, fz))]
            return np.array([q for q, _ in c], float), np.array([q for _, q in c], float), S["legs"][n]
    a, b = parts(None), parts(kind)
    with numbers(kind):
        target = G["run_leg"]("Target", b[2])
    red = lambda o: [i for i, c in enumerate(o.data.color_attributes["Col"].data) if c.color[0] > 0.5]
    toes, to = red(leg), [target.data.vertices[i].co.copy() for i in red(target)]
    no_toes(target, red(target))
    out = [Vector(q) for q in T.carried(np.array([p[:] for p in now]), a[:2], b[:2])]
    for i, q in G["settle"](leg.data, list(out), target, sorted(set(range(len(now))) - set(toes))).items():
        out[i] = q
    for i, q in zip(toes, to, strict=True):
        out[i] = q
    gone(target)
    return out


def tail_mid(kind):
    """The tail: where it joins, its middle and which way it goes (0 to 1 along it, from there), its radius, and the ball's place and size."""
    with numbers(kind) as S:
        a, b, bend, rs, r = Vector(S["tail_base"]), Vector(S["tail_tip"]), Vector(S["tail_bend"]), S["tail_r"], S["tail_ball"]
    to = b - a
    mid = lambda t: to * t + bend * math.sin(math.pi * t)
    way = lambda t: (to + bend * math.pi * math.cos(math.pi * max(0.0, min(1.0, t)))).normalized()

    def at(t):
        s = max(0.0, min(1.0, t))
        return mid(s) + way(s) * (t - s) * to.length
    return a - up(kind), at, way, lambda t: float(np.interp(t, G["TAIL_AT"], rs)), mid(1.0) + (mid(1.0) - mid(0.86)).normalized() * r * 0.6, r


def tail_points(P, kind):
    """Points on the tail (from where it joins), moved to the kind's: along the same way, as far off its middle."""
    _a, at0, way0, r0, *_ = tail_mid(None)
    _a, at1, way1, r1, *_ = tail_mid(kind)
    ts = np.linspace(-0.35, 1.25, 641)
    line = np.array([at0(t)[:] for t in ts])
    out = []
    for p in P:
        t = float(ts[((line - np.array(p[:])) ** 2).sum(1).argmin()])
        d, k = p - at0(t), r1(t) / r0(t)
        g0, g1 = way0(t), way1(t)
        out.append(at1(t) + X * d.x * k + Vector((0, -g1.z, g1.y)) * d.dot(Vector((0, -g0.z, g0.y))) * k + g1 * d.dot(g0) * k)
    return out


# ---- What's new on each: parts of their own, as in the draft ----

class Part:
    """One part of a kind, standing on it (z up from the ground it stands on). roots: where each point grows from.
    tone: how much of the wings' color each point has (0: the dino's own)."""
    def __init__(self, name, on, pts, faces, roots, show=lambda p: 0.0, nail=lambda p: 0.0, hard=False, under=UNDER, small=0.10, tone=lambda p: 0.0):
        self.name, self.on, self.pts, self.faces, self.roots, self.hard, self.under, self.small = name, on, [Vector(p) for p in pts], faces, roots, hard, under, small
        self.show, self.nail, self.tone = ([f(p) for p in self.pts] for f in (show, nail, tone))


def joined(name, parts):
    """Several of them as one (so they cost no more to draw than one does)."""
    a = parts[0]
    out = Part(name, a.on, [], [], [], hard=a.hard, under=a.under, small=a.small)
    for q in parts:
        n = len(out.pts)
        out.faces += [tuple(i + n for i in f) for f in q.faces]
        out.pts, out.roots, out.show, out.nail, out.tone = out.pts + q.pts, out.roots + q.roots, out.show + q.show, out.nail + q.nail, out.tone + q.tone
    return out


def loft(rings):
    n, pts = len(rings[0]), [p for r in rings for p in r]
    faces = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(rings) - 1) for j in range(n)]
    return pts, turned_out(pts, faces + [tuple(range(n))[::-1], tuple(range(len(pts) - n, len(pts)))])


def ridge(stations, thick, waves):
    """A soft fin standing on a line of (foot, way up, how high)."""
    L, U = line_through([s[0] for s in stations], many=60), [s[1] for s in stations]
    n, rings = len(L) - 1, []
    for i, p in enumerate(L):
        q = i / n * (len(stations) - 1)
        j = min(int(q), len(stations) - 2)
        f = q - j
        f = f * f * (3 - 2 * f)
        way = U[j].lerp(U[j + 1], f).normalized()
        h = max(0.004, stations[j][2] * (1 - f) + stations[j + 1][2] * f) * (1 - 0.17 * (1 - abs(math.sin(math.pi * waves * i / n)) ** 0.7))
        c = p + way * (h * 0.5 - 0.02)
        rings.append([c + way * math.cos(a) * (h * 0.5 + 0.02) + X * math.sin(a) * thick * (0.62 - 0.38 * math.cos(a)) * min(1.0, h / 0.06) for a in (math.tau * k / 24 for k in range(24))])
    return *loft(rings), [p for p in L for _ in range(24)]


def fan(inner, outer, lobes, thick, deep=0.24, moon=7):
    """Feathers side by side as one soft leaf with a scalloped edge. inner: the line it grows from; outer: where its tips reach."""
    N, M = 64, 12
    A, B = line_through(inner, many=N), line_through(outer, many=N)
    rings = []
    for i in range(N + 1):
        u = i / N
        n = (A[min(N, i + 1)] - A[max(0, i - 1)]).cross(B[i] - A[i]).normalized()
        far = (1 - deep + deep * abs(math.sin(math.pi * lobes * u)) ** 0.62) * max(0.02, 1 - abs(2 * u - 1) ** moon) ** 0.5
        side = lambda v, k: A[i].lerp(B[i], v * far) + n * k * thick * math.sqrt(max(0.0, 1 - v ** 3)) * max(0.05, 1 - abs(2 * u - 1) ** 5) ** 0.5
        vs = [math.sin(j / M * math.pi / 2) for j in range(M + 1)]
        rings.append([side(v, 1) for v in vs[:-1]] + [side(1.0, 0)] + [side(v, -1) for v in reversed(vs[:-1])])
    return *loft(rings), [A[i] for i in range(N + 1) for _ in range(len(rings[0]))]


def lump(at, radii, axes=(X, Vector((0, 1, 0)), Z)):
    bm, turn = bmesh.new(), Matrix(axes).transposed()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0)
    pts = [at + turn @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2])) for v in bm.verts]
    faces = turned_out(pts, [tuple(v.index for v in f.verts) for f in bm.faces])
    bm.free()
    return pts, faces, [at] * len(pts)


def off_line(line, a, b):
    """Fades in with how far from a line a point is."""
    return lambda p: ease(min((p - q).length for q in line), a, b)


def parts_of(kind, skin, tail):
    """skin, tail: the kind's own, as they stand."""
    d, out = KINDS[kind], []
    a, mid_, way, r_, *_ = tail_mid(kind)
    a = a + up(kind)
    mid = lambda t: a + mid_(t)
    over = lambda t: X.cross(way(t)).normalized() * (1 if X.cross(way(t)).z > 0 else -1)
    top = lambda y: G["surface_point"](skin, (0, y, 2.2), (0, y, 0.2))
    hip = lambda n: hip_of(kind, n) + up(kind)
    if kind == "swim":
        st = []
        for y, h in zip((-0.62, -0.50, -0.36, -0.20, -0.06, 0.04, 0.16, 0.30, 0.42), (0.0, 0.035, 0.060, 0.085, 0.130, 0.180, 0.225, 0.235, 0.215)):
            p, n = top(y)
            st.append((p, (n + Vector((0, 0.25, 0.45))).normalized(), h))
        out.append(Part("BackFin", "body", *ridge(st, 0.030, 6), off_line(line_through([s[0] for s in st]), -0.06, 0.13)))
        fins = []
        for sign, hh in ((1, (0.130, 0.215, 0.270, 0.285, 0.230, 0.120, 0.0)), (-1, (0.0, 0.060, 0.150, 0.205, 0.180, 0.095, 0.0))):
            st = [(mid(t) + over(t) * r_(t) * 0.80 * sign, (over(t) * sign + way(t) * 0.35).normalized(), h) for t, h in zip((0.02, 0.18, 0.36, 0.54, 0.70, 0.84, 0.94), hh)]
            fins.append(Part("", "tail", *ridge(st, 0.028, 4), off_line(line_through([s[0] for s in st]), -0.12, 0.17)))
        out.append(joined("TailFin", fins))
        for n in ("FL", "FR"):
            h = hip(n) + Vector((0, -0.150, -0.205))
            pts, f = F.blade([h + Vector((0, 0.02, 0.03)), h + Vector((0, -0.055, -0.010)), h + Vector((0, -0.085, -0.070)), h + Vector((0, -0.075, -0.130))], 0.036, 0.032, lambda t: 1 - 0.80 * t ** 1.3, X)
            out.append(Part("Claw" + n[1], "Leg" + n, pts, f, [h] * len(pts), nail=lambda p: 1.0))
        for n in ("BL", "BR"):   # the webs between its toes
            x, y, _z = hip(n)
            pts, f, _r = lump(Vector((x, y - 0.235, 0.028)), (0.165, 0.115, 0.024))
            out.append(Part("Web" + n[1], "Leg" + n, pts, f, [Vector((x, y - 0.15, 0.05))] * len(pts), show=lambda p: 0.55))
    if kind == "fly":
        for s, n in ((-1, "L"), (1, "R")):
            V = lambda *c: Vector((s * c[0], c[1], c[2]))
            sh, h = hip("F" + n), hip("B" + n)
            line = [sh + V(0.030, 0.035, 0.000), sh + V(0.040, -0.050, -0.090), sh + V(0.035, -0.125, -0.190)]
            out.append(Part("ArmWing" + n, "LegF" + n, *fan(line, [sh + V(0.215, 0.300, 0.060), sh + V(0.330, 0.225, -0.170), sh + V(0.300, 0.030, -0.375)], 3, 0.022), off_line(line_through(line), 0.10, 0.36)))
            line = [h + V(0.075, 0.100, -0.030), h + V(0.055, 0.080, -0.170), h + V(0.050, 0.060, -0.330)]
            out.append(Part("CalfWing" + n, "LegB" + n, *fan(line, [h + V(0.215, 0.350, 0.080), h + V(0.245, 0.395, -0.130), h + V(0.190, 0.300, -0.330)], 3, 0.022), off_line(line_through(line), 0.08, 0.32)))
        fans = []
        for s in (-1, 1):   # a fan down each side of its tail
            V = lambda *c: Vector((s * c[0], c[1], c[2]))
            line = [mid(t) + Vector((s * 0.02, 0, 0)) for t in (0.30, 0.55, 0.80)]
            fans.append(Part("", "tail", *fan(line, [mid(0.42) + V(0.250, 0, 0.02), mid(0.80) + V(0.330, 0, 0.03), mid(1.04) + V(0.235, 0, 0.01)], 3, 0.022), off_line(line_through(line), 0.08, 0.31)))
        out.append(joined("TailFan", fans))
        line = [top(y)[0] - Vector((0, 0, 0.03)) for y in (-0.60, -0.42, -0.24)]   # the tuft on its head
        out.append(Part("Tuft", "body", *fan(line, [Vector((0, -0.470, 1.735)), Vector((0, -0.170, 1.800)), Vector((0, 0.030, 1.570))], 3, 0.028, deep=0.30), off_line(line_through(line), 0.06, 0.28), hard=True))
    if kind == "run":
        y0, z0 = d["move"]
        both = []
        for s in (-1, 1):   # two half moons standing all along its head, from its nose to the back, a little apart at the top
            put = lambda *q: [Vector((s * x, y + y0, z + z0)) for x, y, z in q]
            both.append(Part("", "body", *fan(put((0.070, -0.800, 1.210), (0.105, -0.560, 1.420), (0.115, -0.300, 1.480), (0.105, -0.060, 1.380)),
                                              put((0.085, -0.830, 1.420), (0.150, -0.560, 1.690), (0.175, -0.170, 1.750), (0.150, 0.170, 1.520)), 5, 0.032, deep=0.13, moon=2.2),
                             lambda p: ease((p - Vector((p.x, -0.36, 1.18 + z0))).length, 0.30, 0.52), hard=True))
        out.append(joined("Crests", both))
        spines = []
        for i, t in enumerate((0.10, 0.30, 0.48)):   # low, swept fins down its tail
            p, k = mid(t) + over(t) * r_(t) * 0.7, 1.0 - 0.17 * i
            go = (way(t) * 0.93 + over(t) * 0.50).normalized()
            pts, f = F.blade([p + go * 0.240 * k * q for q in (0, 0.33, 0.67, 1.0)], 0.066 * k, 0.024, lambda t: (0.45 + 0.55 * ease(t, 0.0, 0.5)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.55) / 0.45) ** 2.4)), X)
            spines.append(Part("", "tail", pts, f, [p] * len(pts), lambda q, p=p, k=k: ease((q - p).length, 0.07, 0.22 * k)))
        out.append(joined("TailFins", spines))
    if kind == "power":
        out += helmet(skin)
        bumps = {"body": [], "tail": []}   # round bumps down its back and tail
        rows = [(G["surface_point"](skin, (0, y, 1.6 if y > 0.2 else 1.15), (0, y, 0.2)), "body", r) for y, r in ((0.120, 0.100), (0.262, 0.112), (0.405, 0.104))]
        rows += [(G["surface_point"](tail, mid(t) + over(t) * 0.6, mid(t)), "tail", r) for t, r in ((0.30, 0.092), (0.50, 0.080), (0.67, 0.066))]
        for (hit, n), on, r in rows:
            n = n if n.z > 0 else -n
            bumps[on].append(Part("", on, *lump(hit + n * r * 0.22, (r * 0.95, r * 1.05, r * 0.95), (X, n.cross(X).normalized(), n)), lambda p, h=hit, n=n, r=r: ease((p - h).dot(n) / r, 0.05, 0.80), under=0.06))
        out += [joined("Bumps", bumps["body"]), joined("TailBumps", bumps["tail"])]
    return out


# The helmet: which way is up out of it, its middle, and which way is ahead.
CROWN = (Vector((0, 0.30, 0.954)), Vector((0, -0.330, 1.435)), Vector((0, -0.954, 0.30)))


def helmet(skin):
    """A solid shell standing off its head: a thick rim with a soft, wavy edge, bordered with knobs. Its color fades
    from its own at the rim to the accent on top, like its legs (all one color, it looked like an eggshell; only
    painted on, like a buzz cut)."""
    high, c, fwd = CROWN
    wave = lambda g: math.cos(math.pi * float(np.interp(math.degrees(abs(g)), (0, 33, 68, 104, 180), (0, 1, 2, 3, 3))))
    rim = lambda g: -0.10 - 0.16 * ease(abs(g), 0.8, 2.6) - (0.055 + 0.070 * ease(abs(g), 0.4, 1.2)) * wave(g)   # how low its edge comes, as an angle
    thick = lambda g: 0.030 + 0.034 * ease(abs(g), 0.95, 1.85)   # thin over the brow: the forehead still runs up into it
    out_from = lambda g, tall: (fwd * math.cos(g) + X * math.sin(g)) * math.cos(tall) + high * math.sin(tall)

    def spot(g, tall, off):
        way = out_from(g, tall)
        return c + way * ((G["surface_point"](skin, c + way * 0.95, c)[0] - c).length + off)
    N = 96
    gs = [math.tau * j / N - math.pi for j in range(N)]
    # (further up, how far out, in its thickness?) Hollow under its rim, so its ink line shows all the way round;
    # no dip above the rim: the line folds over itself in one.
    lip = ((0.200, -0.040, 0), (0.080, -0.004, 0), (0.045, 0.40, 1), (0.012, 0.50, 1), (0.0, 0.66, 1), (0.012, 0.90, 1), (0.040, 1.00, 1), (0.110, 1.03, 1), (0.190, 1.02, 1), (0.260, 1.0, 1))
    rows = [[spot(g, rim(g) + t, o * thick(g) if k else o) for g in gs] for t, o, k in lip]
    for i in range(1, 15):
        f = i / 15
        rows.append([spot(g, (rim(g) + 0.26) * (1 - f) + math.pi / 2 * f, thick(g) * (1 - f) + 0.052 * f) for g in gs])
    rows = [[c + (p - c) * k for p in rows[0]] for k in (0.02, 0.4, 0.75)] + rows   # (closed inside the head)
    pts, faces = loft(rows)
    out = [Part("Helmet", "body", pts, faces, pts, lambda p: ease((p - c).dot(high), -0.04, 0.33), hard=True, under=0.012, small=0.0)]
    # Its knobs, evenly spaced along its edge from behind one eye to behind the other, bigger toward the back (none
    # further forward: they'd peek out past its forehead).
    walk = [math.radians(92 + 176 * k / 200) for k in range(201)]
    line, far = [spot(g, rim(g), 0.0) for g in walk], [0.0]
    for p, q in zip(line, line[1:]):
        far.append(far[-1] + (q - p).length)
    knobs = []
    for i in range(9):
        g = float(np.interp(far[-1] * i / 8, far, walk))
        g = g - math.tau if g > math.pi else g
        r = 0.050 + 0.020 * ease(abs(g), 1.5, 2.6)
        hit, n = G["surface_point"](skin, c + out_from(g, rim(g) - (r + 0.016) / 0.36) * 0.95, c)
        side = n.cross(high).normalized()
        knobs.append(Part("", "body", *lump(hit + n * thick(g) * 0.25, (r, r, r), (side, n, side.cross(n))), nail=lambda p: 1.0, hard=True, under=0.08))
    return out + [joined("Knobs", knobs)]


def make(kind, part, legs, tail):
    """The part itself: tucked away inside today's dino, with its shape for each kind."""
    def of(k):   # what it's on: its points and which way they face
        A = AT[k]
        return (A["body"], A["out"]) if part.on == "body" else (A["tail"], A["tail_out"]) if part.on == "tail" else (A["legs"][part.on], A["legs_out"][part.on])
    zero = -up(kind) if part.on == "body" else -(tail_mid(kind)[0] + up(kind)) if part.on == "tail" else -(AT[kind]["hips"][part.on] + up(kind))
    to, roots = [p + zero for p in part.pts], [r + zero for r in part.roots]
    mine, _n = of(kind)
    kd = KDTree(len(mine))
    for i, q in enumerate(mine):
        kd.insert(q, i)
    kd.balance()
    known = {}
    for r in roots:
        key = tuple(round(v, 5) for v in r)
        if key in known:
            continue
        near = kd.find_n(r, 6)
        w = [1 / (0.004 + q) ** 2 for _c, _i, q in near]
        mean = lambda v: sum((v[i] * q for (_c, i, _d), q in zip(near, w)), v[0] * 0.0) / sum(w)
        known[key] = {k: mean(of(k)[0]) - mean(of(k)[1]).normalized() * part.under for k in (None, *KEYS)}
        known[key]["turn"], known[key]["sway"] = (1.0, 1.0) if part.hard else (mean(SKIN["turns"]), mean(SKIN["sways"])) if part.on == "body" else (0.0, 0.0)
    spots = [known[tuple(round(v, 5) for v in r)] for r in roots]
    by = {k: [s[k] + (p - r) * part.small for s, p, r in zip(spots, to, roots)] for k in (None, *KEYS)}
    by[kind] = to
    me = bpy.data.meshes.new("Evo")
    me.from_pydata([tuple(p) for p in to], [], part.faces)
    for f in me.polygons:
        f.use_smooth = True
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for c, k in zip(col.data, part.tone, strict=True):
        c.color = (0, 0, k, 1)
    paint_uvs(me, list(zip(part.show, part.nail)))
    o = bpy.data.objects.new("Evo_%s_%s" % (kind, part.name), me)
    bpy.context.scene.collection.objects.link(o)
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = 0
    G["material"](o, "Skin")
    now = by[None]
    for v, p in zip(me.vertices, now):
        v.co = p
    turns, sway = ([s[k] for s in spots] for k in ("turn", "sway"))
    if part.on == "body":
        o.shape_key_add(name="Basis", from_mix=False)
        for name, move, w in (("curl", lambda q, w: G["curled"](q, 0.0, w), turns), ("swing_a", swinging(None, "a"), sway), ("swing_b", swinging(None, "b"), sway)):
            key = o.shape_key_add(name=name, from_mix=False)
            for i, p in enumerate(now):
                key.data[i].co = move(p, w[i])
    for k in KEYS:
        add_keys(o, now, k, by[k], turns, sway)
    if part.on != "body":
        o.parent = tail if part.on == "tail" else next(leg for leg in legs if leg.name == part.on)
    return o


# ---- All of it ----

def get_ready(g, body):
    """Before anything's fitted onto the body."""
    global G
    G = T.G = F.G = g
    AT.clear()
    SKIN.clear()


def learn(body, legs, tail):
    """Works out where everything goes for each kind, and makes the new parts."""
    look_over(body)
    P = T.points_of(body.data)
    ball = next(c for c in tail.children if c.name == "TailBall")
    faces = lambda o: [tuple(f.vertices) for f in o.data.polygons]
    points = lambda o: [v.co.copy() for v in o.data.vertices]
    P0 = [Vector(p) for p in P]
    SKIN.update({"at": P0, "faces": faces(body), "tail_faces": faces(tail), "turns": [T.head_turns(p) for p in P0], "sways": [sways(p) for p in P0]})
    AT[None] = {"body": P0, "legs": {leg.name: points(leg) for leg in legs}, "tail": points(tail), "ball": points(ball)}
    for kind in KEYS:
        k = tail_mid(kind)[5] / tail_mid(None)[5]
        AT[kind] = {"body": body_of(kind, body, P), "legs": {leg.name: leg_of(kind, leg) for leg in legs}, "tail": tail_points(AT[None]["tail"], kind), "ball": [p * k for p in AT[None]["ball"]]}
    for kind, A in AT.items():
        A["hips"] = {leg.name: hip_of(kind, leg.name[3:]) for leg in legs}
        A["out"], A["tail_out"] = normals(A["body"], SKIN["faces"]), normals(A["tail"], SKIN["tail_faces"])
        A["legs_out"] = {leg.name: normals(A["legs"][leg.name], faces(leg)) for leg in legs}
    out = []
    for kind in KEYS:
        A = AT[kind]
        skin = temp("KindSkin", [p + up(kind) for p in A["body"]], SKIN["faces"])
        end = temp("KindTail", [p + tail_mid(kind)[0] + up(kind) for p in A["tail"]], SKIN["tail_faces"])
        for part in parts_of(kind, skin, end):
            out.append(make(kind, part, legs, tail))
            if part.name == "Helmet":
                A["helmet"] = G["tree_of"]([p - up(kind) for p in part.pts], part.faces)
        gone(skin, end)
    return out


def swing_():
    return G["SWINGS"]["run_dino"]


def sways(p):
    y0, z0, ny, nz, lo, hi = swing_()["plane"]
    return G["smoothstep"](lo, hi, (p.y - y0) * ny + (p.z - z0) * nz)


def turn_of_head(v):
    """Which way a step on the head goes once it's curled up asleep."""
    return G["curled"](v, 0.0, 1.0) - G["curled"](Vector(), 0.0, 1.0)


def nap_of(kind):
    return turn_of_head(head_goes(kind)) + Vector(KINDS[kind]["nap"])


def asleep(kind):
    more = Vector(KINDS[kind]["nap"])
    return lambda q, w: G["curled"](q, 0.0, w) + more * w


def swinging(kind, part):
    """How its head swings: round a spot that goes along with it."""
    s, m = swing_(), head_goes(kind)

    def go(q, w):
        y, z = q.y - m.y - s["pivot"][0], q.z - m.z - s["pivot"][1]
        if part == "a":
            a = G["SWING_A"] * w
            return Vector((q.x, q.y - a * z, q.z + a * y))
        b = G["SWING_B"] * w
        return Vector((q.x, q.y - b * y, q.z - b * z))
    return go


def add_keys(obj, P, kind, to, turns=None, sway=None, turns_to=None):
    """One kind's shape keys for something: P: its points today; to: where they go; turns, sway: how much each goes
    along as the head curls up and swings (turns_to: …once it's leaning that way, if that's different)."""
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)
    moves = {"": [q - p for p, q in zip(P, to)]}
    if max(d.length for d in moves[""]) < LEAST["lean"]:
        return
    if turns:
        new, old = asleep(kind), lambda a, b: G["curled"](a, 0.0, b)
        moves["_curl"] = [(new(q, v) - q) - (old(p, w) - p) for p, q, w, v in zip(P, to, turns, turns_to or turns)]
    if sway:
        new, old = swinging(kind, "a"), swinging(None, "a")
        moves["_swing"] = [(new(q, w) - q) - (old(p, w) - p) for p, q, w in zip(P, to, sway)]
    least = {"": "lean", "_curl": "curl", "_swing": "swing"}
    for end, by in moves.items():
        if max(d.length for d in by) < LEAST[least[end]]:
            continue
        key = obj.shape_key_add(name="lean_" + kind + end, from_mix=False)
        for i, d in enumerate(by):
            key.data[i].co = obj.data.vertices[i].co + d


# (accents.py, which runs after this, makes each spike shrink where it stands instead: Glb.shrink_spikes.)
def spikes_in(P, n, at, out, kind):
    """Where today's spikes (the points after the first n) go: in under the skin they stand on. Gives each one's spot on the skin too."""
    kd = KDTree(n)
    for i, p in enumerate(at[None]):
        kd.insert(p, i)
    kd.balance()
    to, on = [], []
    for p in P[n:]:
        _c, i, _d = kd.find(p)
        to.append(at[kind][i] - out[kind][i] * UNDER + (p - at[None][i]) * 0.10)
        on.append(i)
    return to, on


def shape_skin(body, legs, tail):
    """The keys of the dino itself (after its curl and swing ones), and its paint."""
    ball = next(c for c in tail.children if c.name == "TailBall")
    n, m = len(SKIN["at"]), len(AT[None]["tail"])   # (its spikes come after these)
    P, Pt = [v.co.copy() for v in body.data.vertices], [v.co.copy() for v in tail.data.vertices]
    skins, outs = {k: A["body"] for k, A in AT.items()}, {k: A["out"] for k, A in AT.items()}
    tails, touts = {k: A["tail"] for k, A in AT.items()}, {k: A["tail_out"] for k, A in AT.items()}
    for kind in KEYS:
        A = AT[kind]
        more, on = spikes_in(P, n, skins, outs, kind)
        turns = [T.head_turns(p) for p in P]
        add_keys(body, P, kind, A["body"] + more, turns, [sways(p) for p in P], turns[:n] + [turns[i] for i in on])
        add_keys(tail, Pt, kind, A["tail"] + spikes_in(Pt, m, tails, touts, kind)[0])
        add_keys(ball, AT[None]["ball"], kind, A["ball"])
        for leg in legs:
            add_keys(leg, AT[None]["legs"][leg.name], kind, A["legs"][leg.name])
    # Its speckles (not its cheeks) are marked in the skin's alpha: they make way for its second evolution.
    col = body.data.color_attributes["Col"]
    for i, p in enumerate(SKIN["at"]):
        c = col.data[i].color
        if p.z < 0.97 and c[1] > 0.0:
            col.data[i].color = (c[0], c[1], c[2], 1.0 - min(1.0, c[1] * 1.6))
    # Swim's dots along its sides, and Run's stripes over its back, leaning back like speed lines.
    out = [[0.0, 0.0] for _ in P]
    stand = [p + up("swim") for p in AT["swim"]["body"]]
    o = temp("KindSkin", stand, SKIN["faces"])
    marks = [(G["surface_point"](o, (s * 0.9, y, z), (0, y, z))[0], (0.10, r, r)) for y, z, r in KINDS["swim"]["dots"] for s in (-1, 1)]
    gone(o)
    for i, p in enumerate(stand):
        out[i][0] = -max(ease(math.sqrt(sum(((p[k] - c[k]) / r[k]) ** 2 for k in range(3))), 1.22, 0.78) for c, r in marks)
    for i, p in enumerate(AT["run"]["body"]):
        p = p + up("run")
        if p.y > -0.16 and p.z < 1.02:
            for j, (y0, w) in enumerate(KINDS["run"]["stripes"]):
                k = ease(p.z, 0.66 - 0.01 * j, 0.86 - 0.01 * j)
                if k > 0.05:
                    out[i][1] = min(out[i][1], -ease(abs(p.y + (p.z - 0.90) * 0.55 - y0), w * k + 0.012, w * k - 0.012))
    paint_uvs(body.data, out)


def outside(kind):
    """The skin with its helmet on: what's worn on its head goes over that."""
    A = AT[kind]
    if "helmet" not in A:
        return A["body"]
    c = CROWN[1] - up(kind)
    out = []
    for q in A["body"]:
        way = (q - c).normalized()
        hit = A["helmet"].ray_cast(c + way * 0.95, -way)[0]
        out.append(hit if hit and (hit - c).length > (q - c).length else q)
    return out


def off_thighs(g, P, to, skins):
    """Overalls: no thigh pokes through them, wherever none does today."""
    was, now = [G["tree_of"](a, f) for a, f, _b in skins[1:]], [G["tree_of"](b, f) for _a, f, b in skins[1:]]
    nbrs = [[] for _ in P]
    for e in g.data.edges:
        a, b = e.vertices
        nbrs[a].append(b)
        nbrs[b].append(a)
    for times in (8, 4, 2, 1, 0):
        push = []
        for p, q in zip(P, to):
            by = Vector()
            for t0, t1 in zip(was, now):
                far = min(G["way_out"]([t0], p)[0], 0.03)
                if far > -0.004:
                    d, n = G["way_out"]([t1], q)
                    by += n * max(0.0, min(max(far, 0.012) - d, 0.06))
            push.append(by)
        for _ in range(times):
            push = [d if not nb else max(d, d * 0.5 + sum((push[j] for j in nb), Vector()) * (0.5 / len(nb)), key=lambda v: v.length) for d, nb in zip(push, nbrs)]
        to = [q + d for q, d in zip(to, push)]
    return to


def eyewear(P, to, circles):
    """Glasses change shape evenly, so a glint on a lens or a buckle on a strap stays as it is. circles: true circles round
    the eyes, that don't change at all: only what goes over its nose does."""
    p, d = np.array([q[:] for q in P]), np.array([(b - a)[:] for a, b in zip(P, to)])
    if circles:
        eyes = [np.array(bpy.data.objects["Eye" + s].matrix_world.translation[:]) for s in "LR"]
        nose = eases(-np.abs(p[:, 0]), -abs(eyes[0][0]) * 0.80, -abs(eyes[0][0]) * 0.45)
        d = d * nose[:, None]
    out = np.zeros_like(d)
    for i in range(0, len(p), 500):
        w = np.exp(-((p[i:i + 500, None] - p[None]) ** 2).sum(2) / (2 * (0.02 if circles else 0.04) ** 2))
        out[i:i + 500] = w @ d / w.sum(1)[:, None]
    return [Vector(q) for q in p + out]


def lying_on(P, to, still):
    """A plaster lies on the skin just as it does today: as far off it all over."""
    was, now = G["tree_of"](AT[None]["body"], SKIN["faces"]), G["tree_of"](still, SKIN["faces"])
    out = []
    for p, q in zip(P, to):
        far, _n = G["way_out"]([was], p)
        for _ in range(3):
            d, n = G["way_out"]([now], q)
            q = q + n * (far - d)
        out.append(q)
    return out


def shape_clothes(gear, legs):
    """What it wears goes along with the skin under it. What's on its head the game moves: only what changes besides that is here."""
    skins, was = G["SKINS"], list(G["SKINS"])
    P0, faces = AT[None]["body"], SKIN["faces"]
    kd = KDTree(len(P0))
    for i, p in enumerate(P0):
        kd.insert(p, i)
    kd.balance()
    legfaces = {leg.name: [tuple(p.vertices) for p in leg.data.polygons] for leg in legs}
    leg0 = [[q + AT[None]["hips"][leg.name] for q in AT[None]["legs"][leg.name]] for leg in legs]
    for kind in KEYS:
        A, go = AT[kind], head_goes(kind)
        on_top = outside(kind)
        with_legs = [(a, legfaces[leg.name], [q + A["hips"][leg.name] for q in A["legs"][leg.name]]) for a, leg in zip(leg0, legs)]
        for g in gear:
            n = g.name[4:] if g.name.startswith("Acc_") else ""
            loc = g.matrix_world.translation if g.parent else g.location
            P = [v.co + loc for v in g.data.vertices]
            skins[:] = [(P0, faces, A["body"])] + with_legs
            if F.on_head(g.name):
                still = [q - go for q in (A["body"] if n in COVERS else on_top)]
                if n in SITS or not n:   # (a hat that only sits on it, a dragon's horns: all of it goes as far as the spot it's on)
                    low = sorted(P, key=lambda p: kd.find(p)[2])[:max(8, len(P) // 12)]
                    seat = sum(low, Vector()) / len(low)
                    by = sum((still[i] - P0[i] for _c, i, _d in kd.find_n(seat, 24)), Vector()) / 24
                    k = TINY.get(kind, {}).get(n, 1.0)
                    by += Vector(HIGH.get(kind, {}).get(n, (0, 0, 0)))
                    to = [seat + (p - seat) * k + by for p in P]
                else:
                    skins[0] = (P0, faces, still)
                    to = G["grown_cloth"](g, loc, 0, P)
                    if kind == "swim" and n in FACES:
                        to = eyewear(P, to, n == "round_glasses")
                    elif kind == "swim" and n == "nose_bandage":
                        to = lying_on(P, to, still)
                add_keys(g, P, kind, to)   # (and as the head turns, along with its spot)
                turn_along(g, P, kind, to)
                continue
            if g.parent and g.parent.name.startswith("Leg"):   # (trouser legs: they ride on the leg)
                i = 1 + [leg.name for leg in legs].index(g.parent.name)
                hip0, hip = AT[None]["hips"][g.parent.name], A["hips"][g.parent.name]
                add_keys(g, P, kind, [q - hip + hip0 for q in off_thighs(g, P, G["grown_cloth"](g, loc, i, P), skins)])
                continue
            if n == "snail_shell":   # (a hard thing: the game moves it)
                seat = min(P, key=lambda p: (p - Vector((0, 0.10, 0.76))).length)
                A["shell"] = sum((A["body"][i] - P0[i] for _c, i, _d in kd.find_n(seat, 40)), Vector()) / 40
                continue
            if not n:   # (a dragon's spines stand on its helmet)
                skins[0] = (P0, faces, on_top)
            turns = [0.0] * len(P) if n in ("bandana", "scarf") else [T.head_turns(p) for p in P]
            to = G["grown_cloth"](g, loc, 0, P)
            add_keys(g, P, kind, off_thighs(g, P, to, skins) if n.startswith("overalls") else to, turns, [sways(p) for p in P])
    skins[:] = was


def shape_face(mouths):
    """Mouths lie on its snout, whatever shape that takes (the game moves them with its head)."""
    skins, was = G["SKINS"], list(G["SKINS"])
    bpy.context.view_layer.update()
    for o in mouths:
        M = o.matrix_world
        P = [M @ v.co for v in o.data.vertices]
        for kind in KEYS:
            go = head_goes(kind)
            skins[:] = [(AT[None]["body"], SKIN["faces"], [q - go for q in AT[kind]["body"]])]
            back = M.to_3x3().inverted()
            add_keys(o, [v.co.copy() for v in o.data.vertices], kind, [v.co + back @ (q - p) for v, p, q in zip(o.data.vertices, P, G["grown_cloth"](o, Vector(), 0, P))])
    skins[:] = was


def turn_along(g, P, kind, to):
    """What's on the head turns all together with it: what its shape changes by has to turn too."""
    keys = g.data.shape_keys.key_blocks if g.data.shape_keys else {}
    if "lean_" + kind not in keys:
        return
    zero = Vector()
    for end, move in (("_curl", lambda v: turn_of_head(v)), ("_swing", lambda v: Vector((v.x, v.y - G["SWING_A"] * v.z, v.z + G["SWING_A"] * v.y)))):
        by = [move(q - p) - (q - p) for p, q in zip(P, to)]
        if max(d.length for d in by) > LEAST["curl" if end == "_curl" else "swing"]:
            key = g.shape_key_add(name="lean_" + kind + end, from_mix=False)
            for i, d in enumerate(by):
                key.data[i].co = g.data.vertices[i].co + d


def shape_tail_bits(o):
    """A dragon's spines along its tail."""
    off = o.matrix_world.translation - Vector(G["RUN"]["tail_base"])
    P = [v.co + off for v in o.data.vertices]
    for kind in KEYS:
        add_keys(o, P, kind, tail_points(P, kind))


def write():
    """models/run_evolutions.json: how far the parts that aren't skin go, for the game (in the models' own axes)."""
    g = lambda q: [round(q[0], 4), round(q[2], 4), round(-q[1], 4)]

    def box(P):   # how far a body reaches: to the side, front, back, up
        P = np.array([p[:] for p in P])
        lo, hi = P.min(0), P.max(0)
        return [round(float(q), 4) for q in (max(-lo[0], hi[0]), -lo[1], -hi[1], hi[2])]

    def wing(kind):
        with numbers(kind) as S:
            sy, sz = S["shoulder"]
        o = temp("KindSkin", AT[kind]["body"], SKIN["faces"])
        z = sz - lift_of(kind)
        hit, n = G["surface_point"](o, (0.9, sy, z), (0, sy, z))
        gone(o)
        return hit - n * 0.025
    wing0, tail0, size0 = wing(None), tail_mid(None), G["RUN"]["wing_size"]
    out = {"box": box(AT[None]["body"])}
    for kind in KEYS:
        d, A = KINDS[kind], AT[kind]
        by, tail = wing(kind) - wing0, tail_mid(kind)
        k = out[kind] = {"lift": lift_of(kind), "head": g(head_goes(kind)), "nap": g(nap_of(kind)), "fold": list(d["fold"]), "lever": [0.0, 0.0, 0.0], "tail": g(tail[0] - tail0[0]), "ball": g(tail[4] - tail0[4]),
                         "box": box(outside(kind)), "shell": g(A.get("shell", Vector())), "wing_size": round(d.get("wing_size", size0) / size0, 4), "wing_lean": 0.0, "WingR": g(by), "WingL": g(Vector((-by.x, by.y, by.z)))}
        for leg, h in A["hips"].items():
            k[leg] = g(h - AT[None]["hips"][leg])
    json.dump(out, open(os.path.join(G["OUT"], "run_evolutions.json"), "w", newline="\n"), indent=1)
