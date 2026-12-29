"""Concept only: second evolutions for the run dino, each like a real two-legged dinosaur. Each is today's run
dino (make_models.py's RUN) with some of its numbers changed: the same face, little arms, wings and tail ball.
blender -b --factory-startup --python-exit-code 1 --python concepts/run_evolutions/make_concept.py -- [today swim fly run power]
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
from mathutils.kdtree import KDTree

BASE = copy.deepcopy(RUN)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

# In m, Blender's way up (z up, facing -y). move: how far the head goes (back, up); the rest replaces RUN's own numbers.
KINDS = {
    "today": {},
    # A baryonyx, who caught fish: a longer, slimmer snout, one soft fin from its head to its tail (tall there, like
    # a newt's), a big hook of a claw on each hand, webbed feet.
    "swim": {"move": (-0.030, -0.050),
             "snout": ((0, -0.870, 1.070), (0.210, 0.300, 0.160)), "jaw": ((0, -0.690, 0.980), (0.225, 0.290, 0.125)),
             "belly": ((0, -0.07, 0.50), (0.285, 0.32, 0.255)), "hips": ((0, 0.18, 0.50), (0.255, 0.30, 0.22)),
             "tail_base": (0, 0.400, 0.500), "tail_tip": (0, 1.230, 0.830), "tail_bend": (0, 0.02, -0.120), "tail_r": (0.200, 0.135, 0.090, 0.058, 0.040),
             "foot": (0.175, 0.250, 0.075), "spikes": (), "tail_spikes": (), "speckles": (),
             "claws": True, "fin": True, "web": True, "dots": [(0.09, 0.735, 0.040), (0.21, 0.700, 0.046), (0.33, 0.650, 0.036)]},
    # A microraptor, who glided on four wings: feathers down its arms, its legs and its tail, a tuft on its head.
    "fly": {"move": (0.000, 0.030),
            "chest": ((0, -0.20, 0.745), (0.225, 0.20, 0.25)), "belly": ((0, -0.06, 0.575), (0.240, 0.25, 0.235)), "hips": ((0, 0.14, 0.575), (0.220, 0.24, 0.200)), "back": ((0, 0.05, 0.780), (0.195, 0.23, 0.180)),
            "neck": (((0, -0.24, 0.92), 0.185), ((0, -0.30, 1.10), 0.190)),
            "legs": {"BL": (-0.175, 0.11, 0.50), "BR": (0.175, 0.11, 0.50)}, "thigh": (0.125, 0.175, 0.185), "leg_r": 0.092, "foot": (0.120, 0.185, 0.090),
            "arms": {"FL": (-0.195, -0.30, 0.790), "FR": (0.195, -0.30, 0.790)},
            "tail_base": (0, 0.330, 0.580), "tail_tip": (0, 1.140, 0.960), "tail_bend": (0, 0.03, -0.130), "tail_r": (0.170, 0.110, 0.072, 0.050, 0.036),
            "spikes": (), "tail_spikes": (), "speckles": (), "shoulder": (0.02, 0.89), "wing_size": 1.25, "feathers": True},
    # A dilophosaurus: two tall crests swept back from its brow, long legs, racing stripes. Its head stands over its
    # toes and its tail sweeps up, so it looks steady on its feet (it leans forward only when it runs).
    "run": {"move": (0.000, 0.065),
            "chest": ((0, -0.200, 0.815), (0.230, 0.210, 0.245)), "belly": ((0, -0.060, 0.665), (0.245, 0.255, 0.225)), "hips": ((0, 0.115, 0.655), (0.240, 0.240, 0.205)), "back": ((0, 0.040, 0.835), (0.195, 0.230, 0.180)),
            "neck": (((0, -0.235, 0.960), 0.190), ((0, -0.300, 1.140), 0.195)),
            "legs": {"BL": (-0.190, 0.040, 0.580), "BR": (0.190, 0.040, 0.580)}, "thigh": (0.142, 0.210, 0.205), "leg_r": 0.105, "foot": (0.134, 0.240, 0.095),
            "arms": {"FL": (-0.200, -0.330, 0.830), "FR": (0.200, -0.330, 0.830)},
            "tail_base": (0, 0.310, 0.660), "tail_tip": (0, 1.010, 1.080), "tail_bend": (0, 0.05, -0.130), "tail_r": (0.175, 0.112, 0.076, 0.052, 0.038),
            "spikes": (), "tail_spikes": (), "speckles": (), "shoulder": (0.020, 0.920), "wing_size": 0.95, "crests": True,
            "stripes": [(-0.015, 0.036), (0.105, 0.036), (0.215, 0.030)]},
    # A pachycephalosaurus, who bonked heads: a thick round dome with a crown of knobs, a broad chest, stout legs.
    # (The dome is the top of its own head, so the forehead runs up into it in one curve.)
    "power": {"move": (0.010, -0.030), "dome": ((0, -0.325, 1.345), (0.335, 0.300, 0.300)),
              "neck": (((0, -0.22, 0.88), 0.265), ((0, -0.29, 1.04), 0.250)), "chest": ((0, -0.20, 0.720), (0.320, 0.26, 0.285)), "belly": ((0, -0.06, 0.510), (0.340, 0.31, 0.280)), "hips": ((0, 0.15, 0.510), (0.310, 0.28, 0.240)), "back": ((0, 0.06, 0.770), (0.275, 0.26, 0.215)),
              "legs": {"BL": (-0.235, 0.09, 0.42), "BR": (0.235, 0.09, 0.42)}, "thigh": (0.175, 0.215, 0.215), "leg_r": 0.145, "foot": (0.165, 0.225, 0.110),
              "arms": {"FL": (-0.285, -0.33, 0.750), "FR": (0.285, -0.33, 0.750)}, "arm": 1.30,
              "tail_base": (0, 0.380, 0.510), "tail_tip": (0, 1.030, 0.810), "tail_bend": (0, 0.03, -0.110), "tail_r": (0.225, 0.165, 0.118, 0.080, 0.055), "tail_ball": 0.118,
              "spikes": (), "tail_spikes": (), "speckles": (), "shoulder": (0.030, 0.890), "wing_size": 0.95, "dome_top": True},
}
# Two more ways to shape its dome: one big bump swelling toward the back of its head, like a helmet with a soft, pointed
# edge. a: a row of round knobs in the gap at the back; b: just the bump; helmet: a solid shell of its own with a
# thick rim, points over the brow and behind the eyes, bordered with knobs (as only color, a and b looked like a buzz cut).
# fade and soft: less like an eggshell, as their color fades from its own at the rim to its accent on top, like its legs; soft has a gently curved edge.
for _k in ("a", "b", "helmet", "fade", "soft"):
    KINDS["power_" + _k] = dict(KINDS["power"], dome=((0, -0.285, 1.375), (0.345, 0.335, 0.315)), cap=_k)
SHOW, NAIL = {}, {}   # how much accent color (and horn color) each part shows, by where


def ease(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def line_through(points, n=10, count=34):
    """A smooth curve through the points, evened out."""
    P = [Vector(p) for p in points]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return even_points(out + [P[-2]], count)


def loft(name, rings, at):
    bm = bmesh.new()
    rows = [[bm.verts.new(p - at) for p in r] for r in rings]
    n = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for j in range(n):
            bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
    bm.faces.new(rows[0]), bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:   # (a thin one can come out inside out)
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    o = bm_object(name, bm, at)
    paint(o, solid((0, 0, 0)))
    material(o, "Skin")
    return o


def blade(name, line, wide, thick, shape, face_to, back=0.0, at=None):
    """A flat, soft leaf along a line. wide: half its width; face_to: which way its flat side looks;
    back: how much its wide part leans over to the back edge."""
    L = line_through(line)
    n, rings = len(L) - 1, []
    for i, p in enumerate(L):
        t = i / n
        go = (L[min(n, i + 1)] - L[max(0, i - 1)]).normalized()
        side = Vector(face_to).cross(go).normalized()
        flat = go.cross(side).normalized()
        k = max(0.03, shape(t))
        c = p + side * wide * back * (k - shape(0))
        th = thick * (0.45 + 0.55 * k) * (1 - 0.45 * t) if k > 0.031 else thick * 0.03
        rings.append([c + side * math.cos(a) * wide * k + flat * math.copysign(abs(math.sin(a)) ** 1.15, math.sin(a)) * min(th, wide * k) for a in (math.tau * j / 20 for j in range(20))])
    return loft(name, rings, Vector(at) if at is not None else L[0])


def feather(name, a, way, long, wide, face_to, droop=0.0, at=None, thick=0.020):
    """One soft, round-tipped feather."""
    way = Vector(way).normalized()
    a = Vector(a)
    pts = [a + way * long * t + Vector((0, 0, -droop * t * t)) for t in (0, 0.33, 0.67, 1.0)]
    return blade(name, pts, wide, thick, lambda t: (0.45 + 0.55 * ease(t, 0.0, 0.5)) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.55) / 0.45) ** 2.4)), face_to, at=at)


def ridge(name, stations, thick, at, waves=0):
    """A soft fin standing on a line of (foot, way up, how high)."""
    F, U = line_through([s[0] for s in stations], count=60), [s[1] for s in stations]
    n, rings = len(F) - 1, []
    for i, p in enumerate(F):
        q = i / n * (len(stations) - 1)
        j, f = min(int(q), len(stations) - 2), q - min(int(q), len(stations) - 2)
        f = f * f * (3 - 2 * f)
        up = U[j].lerp(U[j + 1], f).normalized()
        h = max(0.004, stations[j][2] * (1 - f) + stations[j + 1][2] * f) * (1 - (0.17 * (1 - abs(math.sin(math.pi * waves * i / n)) ** 0.7) if waves else 0))
        c = p + up * (h * 0.5 - 0.02)
        rings.append([c + up * math.cos(a) * (h * 0.5 + 0.02) + X * math.sin(a) * thick * (0.62 - 0.38 * math.cos(a)) * min(1.0, h / 0.06) for a in (math.tau * k / 24 for k in range(24))])
    return loft(name, rings, Vector(at))


def fan(name, inner, outer, lobes, thick, at=None, deep=0.24, moon=7):
    """Feathers side by side as one soft leaf with a scalloped edge. inner: the line it grows from;
    outer: where its tips reach, end by end."""
    N, M = 64, 12
    A, B = line_through(inner, count=N + 1), line_through(outer, count=N + 1)
    rings = []
    for i in range(N + 1):
        u = i / N
        n = (A[min(N, i + 1)] - A[max(0, i - 1)]).cross(B[i] - A[i]).normalized()
        far = (1 - deep + deep * abs(math.sin(math.pi * lobes * u)) ** 0.62) * max(0.02, 1 - abs(2 * u - 1) ** moon) ** 0.5
        side = lambda v, k: A[i].lerp(B[i], v * far) + n * k * thick * math.sqrt(max(0.0, 1 - v ** 3)) * max(0.05, 1 - abs(2 * u - 1) ** 5) ** 0.5
        vs = [math.sin(j / M * math.pi / 2) for j in range(M + 1)]
        rings.append([side(v, 1) for v in vs[:-1]] + [side(1.0, 0)] + [side(v, -1) for v in reversed(vs[:-1])])
    return loft(name, rings, Vector(at) if at is not None else A[N // 2])


def lump(name, at, radii, axes=(X, Y, Z)):
    """A smooth, round bump."""
    bm = bmesh.new()
    turn = Matrix(axes).transposed()
    for v in bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)["verts"]:
        v.co = turn @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    o = bm_object(name, bm, Vector(at))
    paint(o, solid((0, 0, 0)))
    material(o, "Skin")
    return o


def big_arm(name, shoulder, k):
    m = meta_object(name, location=shoulder, resolution=0.016)
    chain(m, [((0, 0, 0), 0.07 * k), ((0, -0.07 * k, -0.10 * k), 0.058 * k), ((0, -0.12 * k, -0.16 * k), 0.052 * k)])
    ball(m, (0, -0.13 * k, -0.18 * k), 0.058 * k)
    arm = to_mesh(m)
    paint(arm, solid((0, 0, 0)))
    material(arm, "Skin")
    return arm


def build(kind):
    global HEAD
    d = KINDS[kind]
    SHOW.clear(), NAIL.clear()
    clear_scene()
    go = Vector((0, *d.get("move", (0, 0))))
    RUN.clear()
    RUN.update(copy.deepcopy(BASE))
    for k in ("skull", "dome", "snout", "jaw"):
        RUN[k] = (tuple(Vector(BASE[k][0]) + go), BASE[k][1])
    RUN["head"] = tuple(Vector(BASE["head"]) + go)
    RUN.update({k: v for k, v in d.items() if k in BASE})
    S = RUN
    HEAD = Vector(S["head"])
    root = empty("Dino", (0, 0, 0))
    body = run_body()
    parts = [body]
    kids = []   # (part, what it moves with)
    legs = {}
    for k, hip in S["legs"].items():
        legs[k] = run_leg("Leg" + k, hip)
    for k, sh in S["arms"].items():
        legs[k] = big_arm("Leg" + k, sh, d["arm"]) if "arm" in d else run_arm("Leg" + k, sh)
    parts += legs.values()
    tail = dino_tail(S)
    parts.append(tail)
    a, tip, bend = Vector(S["tail_base"]), Vector(S["tail_tip"]) - Vector(S["tail_base"]), Vector(S["tail_bend"])
    mid = lambda t: a + tip * t + bend * math.sin(math.pi * t)
    along = lambda t: (mid(min(1.0, t + 0.02)) - mid(max(0.0, t - 0.02))).normalized()
    over = lambda t: X.cross(along(t)).normalized() * (1 if X.cross(along(t)).z > 0 else -1)
    bpy.context.view_layer.update()
    run_spikes(body, tail)
    bpy.context.view_layer.update()
    top = lambda y: surface_point(body, (0, y, 2.2), (0, y, 0.2))
    ends = lambda p0, far, near=0.06: (lambda p: ease((p - Vector(p0)).length, near, far))

    lit = []
    for y, z, r in d.get("dots", []):
        for s in (-1, 1):
            hit, _ = surface_point(body, (s * 0.9, y, z), (0, y, z))
            if hit:
                lit.append((hit, (0.10, r, r)))
    if lit:
        SHOW["Body"] = lambda p: max(ease(math.sqrt(sum(((p[i] - c[i]) / r[i]) ** 2 for i in range(3))), 1.22, 0.78) for c, r in lit)
    if d.get("stripes"):   # leaning back like speed lines, over its back and down its sides
        def striped(p):
            out = 0.0
            for i, (y0, w) in enumerate(d["stripes"]):
                low = 0.66 - 0.01 * i
                lean = p.y + (p.z - 0.90) * 0.55
                k = ease(p.z, low, low + 0.20)
                out = max(out, ease(abs(lean - y0), w * k + 0.012, w * k - 0.012) if k > 0.05 else 0.0)
            return out if p.y > -0.16 and p.z < 1.02 else 0.0
        SHOW["Body"] = striped

    if d.get("fin"):
        ys = (-0.62, -0.50, -0.36, -0.20, -0.06, 0.04, 0.16, 0.30, 0.42)
        hs = (0.0, 0.035, 0.060, 0.085, 0.130, 0.180, 0.225, 0.235, 0.215)
        st = []
        for y, h in zip(ys, hs):
            p, n = top(y)
            st.append((p, (n + Vector((0, 0.25, 0.45))).normalized(), h))
        parts.append(ridge("BackFin", st, 0.030, st[0][0], 6))
        SHOW["BackFin"] = lambda p, L=[s[0] for s in st]: ease(min((p - q).length for q in line_through(L)), -0.06, 0.13)
        for n, sign, hh in (("TailFinTop", 1, (0.130, 0.215, 0.270, 0.285, 0.230, 0.120, 0.0)), ("TailFinLow", -1, (0.0, 0.060, 0.150, 0.205, 0.180, 0.095, 0.0))):
            st = []
            for t, h in zip((0.02, 0.18, 0.36, 0.54, 0.70, 0.84, 0.94), hh):
                r = np.interp(t, (0, 0.33, 0.62, 0.86, 1), S["tail_r"]) * 0.80
                st.append((mid(t) + over(t) * r * sign, (over(t) * sign + along(t) * 0.35).normalized(), h))
            o = ridge(n, st, 0.028, a, 4)
            kids.append((o, tail))
            SHOW[n] = lambda p, L=[s[0] for s in st]: ease(min((p - q).length for q in line_through(L)), -0.12, 0.17)
    if d.get("claws"):
        for k, s in (("FL", -1), ("FR", 1)):
            h = Vector(S["arms"][k]) + Vector((0, -0.150, -0.205))
            o = blade("Claw" + k, [h + Vector((0, 0.02, 0.03)), h + Vector((0, -0.055, -0.010)), h + Vector((0, -0.085, -0.070)), h + Vector((0, -0.075, -0.130))], 0.036, 0.032, lambda t: 1 - 0.80 * t ** 1.3, X)
            NAIL[o.name] = lambda p: 1.0
            kids.append((o, legs[k]))
    if d.get("web"):   # the webs between its toes
        for k in ("BL", "BR"):
            x, y, z = S["legs"][k]
            o = lump("Web" + k, (x, y - 0.235, 0.028), (0.165, 0.115, 0.024))
            SHOW[o.name] = lambda p: 0.55
            kids.append((o, legs[k]))

    if d.get("feathers"):
        for s, n in ((-1, "L"), (1, "R")):
            sh = Vector(S["arms"]["F" + n])
            V = lambda *c: Vector((s * c[0], c[1], c[2]))
            line = [sh + V(0.030, 0.035, 0.000), sh + V(0.040, -0.050, -0.090), sh + V(0.035, -0.125, -0.190)]
            o = fan("ArmWing" + n, line, [sh + V(0.215, 0.300, 0.060), sh + V(0.330, 0.225, -0.170), sh + V(0.300, 0.030, -0.375)], 3, 0.022)
            SHOW[o.name] = lambda p, L=line_through(line): ease(min((p - q).length for q in L), 0.10, 0.36)
            kids.append((o, legs["F" + n]))
            hip = Vector(S["legs"]["B" + n])
            line = [hip + V(0.075, 0.100, -0.030), hip + V(0.055, 0.080, -0.170), hip + V(0.050, 0.060, -0.330)]
            o = fan("CalfWing" + n, line, [hip + V(0.215, 0.350, 0.080), hip + V(0.245, 0.395, -0.130), hip + V(0.190, 0.300, -0.330)], 3, 0.022)
            SHOW[o.name] = lambda p, L=line_through(line): ease(min((p - q).length for q in L), 0.08, 0.32)
            kids.append((o, legs["B" + n]))
            line = [mid(t) + Vector((s * 0.02, 0, 0)) for t in (0.30, 0.55, 0.80)]   # a fan down each side of its tail
            o = fan("TailFan" + n, line, [mid(0.42) + V(0.250, 0, 0.02), mid(0.80) + V(0.330, 0, 0.03), mid(1.04) + V(0.235, 0, 0.01)], 3, 0.022)
            SHOW[o.name] = lambda p, L=line_through(line): ease(min((p - q).length for q in L), 0.08, 0.31)
            kids.append((o, tail))
        line = [top(y)[0] - Vector((0, 0, 0.03)) for y in (-0.60, -0.42, -0.24)]   # the tuft on its head
        parts.append(fan("Tuft", line, [Vector((0, -0.470, 1.735)), Vector((0, -0.170, 1.800)), Vector((0, 0.030, 1.570))], 3, 0.028, deep=0.30))
        SHOW["Tuft"] = lambda p, L=line_through(line): ease(min((p - q).length for q in L), 0.06, 0.28)

    if d.get("crests"):
        for s, n in ((-1, "L"), (1, "R")):
            y0, z0 = go.y, go.z
            put = lambda *q: [Vector((s * x, y + y0, z + z0)) for x, y, z in q]
            # (two half moons standing all along its head, from its nose to the back, a little apart at the top)
            o = fan("Crest" + n, put((0.070, -0.800, 1.210), (0.105, -0.560, 1.420), (0.115, -0.300, 1.480), (0.105, -0.060, 1.380)),
                    put((0.085, -0.830, 1.420), (0.150, -0.560, 1.690), (0.175, -0.170, 1.750), (0.150, 0.170, 1.520)), 5, 0.032, deep=0.13, moon=2.2)
            SHOW[o.name] = lambda p, z0=z0: ease((p - Vector((p.x, -0.36, 1.18 + z0))).length, 0.30, 0.52)
            parts.append(o)
        for i, t in enumerate((0.10, 0.30, 0.48)):   # low, swept fins down its tail
            p, k = mid(t) + over(t) * np.interp(t, (0, 0.33, 0.62, 0.86, 1), S["tail_r"]) * 0.7, 1.0 - 0.17 * i
            o = feather("TailSpine%d" % i, p, along(t) * 0.93 + over(t) * 0.50, 0.240 * k, 0.066 * k, X, thick=0.024)
            SHOW[o.name] = ends(p, 0.22 * k, 0.07)
            kids.append((o, tail))

    if d.get("cap") in ("a", "b"):
        up, c = Vector((0, 0.30, 0.954)), Vector((0, -0.330, 1.435))
        def around(p):   # where round the head: 0 in front, half a turn at the back
            q = p - c
            return math.atan2(q.x, -q.y)

        def edge(g):   # its edge: five points, a small one over the brow, bigger ones behind the eyes and
            # further back, then (for the knobs) a wide gap at the back of its head
            wave = 1 - 2 / math.pi * math.acos(0.975 * math.cos(math.pi * float(np.interp(math.degrees(abs(g)), (0, 33, 66, 94, 122, 180) if d["cap"] != "b" else (0, 36, 72, 108, 144, 180), (0, 1, 2, 3, 4, 5)))))
            back = 0.5 - 0.5 * math.cos(g)
            return -0.015 * back - wave * (0.042 + 0.034 * back)
        over_edge = lambda p: (p - c).dot(up) - edge(around(p))
        bm = bmesh.new()
        bm.from_mesh(body.data)
        for _ in range(2):   # (finer there, so its edge comes out clean)
            near = [e for e in bm.edges if all((body.matrix_world @ v.co).z > 1.20 and abs(over_edge(body.matrix_world @ v.co)) < 0.07 for v in e.verts)]
            bmesh.ops.subdivide_edges(bm, edges=near, cuts=1, use_grid_fill=True, smooth=0.0)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.normal_update()
        were = {}
        for v in bm.verts:   # it stands a little proud of the skin, but not over its forehead
            q = body.matrix_world @ v.co
            if q.z > 1.20:
                k = over_edge(q)
                v.co += v.normal * 0.016 * ease(k, -0.010, 0.022) * ease(q.y, -0.62, -0.28)
                were[v] = k
        were = [(body.matrix_world @ v.co, k) for v, k in were.items()]
        bm.to_mesh(body.data)
        bm.free()
        bpy.context.view_layer.update()
        find = KDTree(len(were))   # (colored by where each spot was before it was raised, so the rim's side is the bump's color too)
        for i, (q, _) in enumerate(were):
            find.insert(q, i)
        find.balance()
        NAIL["Body"] = lambda p: ease(were[find.find(p)[1]][1], -0.004, 0.010) if p.z > 1.21 else 0.0
        for i, g in enumerate((149, 180, 211) if d["cap"] != "b" else ()):
            g = math.radians(g)
            out = Vector((math.sin(g), -math.cos(g), 0))
            out = (out - up * out.dot(up)).normalized()
            q = c + up * (edge(math.pi) - (0.060 if i == 1 else 0.075))
            hit, n = surface_point(body, q + out * 0.9, q)
            r = (0.090 if i == 1 else 0.074)
            side = n.cross(up).normalized()
            o = lump("Knob%d" % i, hit + n * r * 0.10, (r, r * 1.15, r), (side, n, side.cross(n)))
            SHOW[o.name] = lambda p, h=hit, w=n, r=r: ease((p - h).dot(w) / r, -0.10, 0.75)
            parts.append(o)
    if d.get("cap") in ("helmet", "fade", "soft"):
        soft = d["cap"] == "soft"
        up, c = Vector((0, 0.30, 0.954)), Vector((0, -0.330, 1.435))
        fwd = Vector((0, -0.954, 0.30))
        phase = lambda g: math.cos(math.pi * float(np.interp(math.degrees(abs(g)), (0, 33, 68, 104, 180), (0, 1, 2, 3, 3))))
        rim = lambda g: -0.10 - 0.16 * ease(abs(g), 0.8, 2.6) - ((0.055 + 0.070 * ease(abs(g), 0.4, 1.2)) * phase(g) if soft else   # how low its edge comes, as an angle
                                                                 (0.125 + 0.065 * ease(abs(g), 0.4, 1.2)) * (1 - 2 / math.pi * math.acos(0.985 * phase(g))))
        thick = lambda g: 0.030 + 0.034 * ease(abs(g), 0.95, 1.85)   # thin over the brow: the forehead still runs up into it
        N, rows = 120, []
        def spot(g, tall, out):
            way = (fwd * math.cos(g) + X * math.sin(g)) * math.cos(tall) + up * math.sin(tall)
            hit, _ = surface_point(body, c + way * 0.95, c)
            return c + way * ((hit - c).length + out)
        gs = [math.tau * (j / N) - math.pi for j in range(N)]
        lip = [(0.200, -0.040, 0), (0.080, -0.004, 0), (0.045, 0.40, 1), (0.012, 0.50, 1), (0.0, 0.66, 1), (0.012, 0.90, 1), (0.040, 1.00, 1), (0.110, 1.03, 1), (0.190, 1.02, 1), (0.260, 1.0, 1)]   # (further up, how far out, in its thickness?) No dip above its rim: the ink line folds over itself in one
        for t, o, k in lip:   # (hollow under its rim, so its ink line shows all the way round)
            rows.append([spot(g, rim(g) + t, o * thick(g) if k else o) for g in gs])
        for i in range(1, 15):
            f = i / 15
            rows.append([spot(g, (rim(g) + 0.26) * (1 - f) + math.pi / 2 * f, thick(g) * (1 - f) + 0.052 * f) for g in gs])
        rows = [[c + (p - c) * k for p in rows[0]] for k in (0.02, 0.4, 0.75)] + rows   # (closed inside the head)
        o = loft("Helmet", rows, c)
        if d["cap"] == "helmet":
            NAIL[o.name] = lambda p: 1.0
        else:
            SHOW[o.name] = lambda p: ease((p - c).dot(up), -0.04, 0.33)
        parts.append(o)
        # its knobs border it, evenly spaced along its edge from behind one eye to behind the other, bigger toward the back
        walk = [math.radians(92 + 176 * k / 200) for k in range(201)]
        far = [0.0]
        line = [spot(g, rim(g), 0.0) for g in walk]
        for a_, b_ in zip(line, line[1:]):
            far.append(far[-1] + (b_ - a_).length)
        for i in range(9):   # (none further forward: they'd peek out past its forehead)
            g = float(np.interp(far[-1] * i / 8, far, walk))
            g = g - math.tau if g > math.pi else g
            r = 0.050 + 0.020 * ease(abs(g), 1.5, 2.6)
            tall = rim(g) - (r + 0.016) / 0.36
            way = (fwd * math.cos(g) + X * math.sin(g)) * math.cos(tall) + up * math.sin(tall)
            hit, n = surface_point(body, c + way * 0.95, c)
            side = n.cross(up).normalized()
            o = lump("Knob%d" % i, hit + n * thick(g) * 0.25, (r, r, r), (side, n, side.cross(n)))
            (SHOW if d["cap"] == "helmet" else NAIL)[o.name] = lambda p: 1.0
            parts.append(o)
    if d.get("dome_top"):
        tilt, mark = Vector((0, 0.26, 0.966)), Vector((0, -0.350, 1.425))   # the dome's edge: higher in front, lower behind
        if not d.get("cap"):
            NAIL["Body"] = lambda p, up=tilt, c=mark: ease((p - c).dot(up), -0.012, 0.022) if p.z > 1.2 else 0.0
        for i in range(0 if d.get("cap") else 9):   # its crown of knobs, half sunk in just under that edge: smaller and flatter toward the brow
            g = math.radians(-96 + 24 * i)
            out = Vector((math.sin(g), math.cos(g), 0))
            out = (out - tilt * out.dot(tilt)).normalized()
            hit, n = surface_point(body, mark - tilt * 0.050 + out * 0.9, mark - tilt * 0.050)
            f = (abs(g) / math.radians(96)) ** 1.6
            r = 0.080 - 0.034 * f
            side = n.cross(tilt).normalized()
            o = lump("Knob%d" % i, hit - n * r * (0.05 + 0.38 * f), (r, r, r), (side, n, side.cross(n)))
            SHOW[o.name] = lambda p, h=hit, w=n, r=r: ease((p - h).dot(w) / r, -0.10, 0.60)
            parts.append(o)
        rows = [(surface_point(body, (0, y, 1.6 if y > 0.2 else 1.15), (0, y, 0.2)), body, r) for y, r in ((0.120, 0.100), (0.262, 0.112), (0.405, 0.104))]   # round bumps down its back and tail
        rows += [(surface_point(tail, mid(t) + over(t) * 0.6, mid(t)), tail, r) for t, r in ((0.30, 0.092), (0.50, 0.080), (0.67, 0.066))]
        for i, ((hit, n), on, r) in enumerate(rows):
            if not hit:
                continue
            n = n if n.z > 0 else -n
            o = lump("Bump%d" % i, hit + n * r * 0.22, (r * 0.95, r * 1.05, r * 0.95), (X, n.cross(X).normalized(), n))
            SHOW[o.name] = lambda p, h=hit, n=n, r=r: ease((p - h).dot(n) / r, 0.05, 0.80)
            if on is tail:
                kids.append((o, tail))
            else:
                parts.append(o)

    for e in dino_eyes(body, S):
        if e.name.startswith("Squint"):
            bpy.data.objects.remove(e, do_unlink=True)
        else:
            parts.append(e)
    for side in ("L", "R"):
        parts += dino_wings(side, body, S)
    bpy.context.view_layer.update()
    for o, on in kids:
        parent_keep(o, on)
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, kind + ".glb")
    path = os.path.join(OUT, kind + ".glb")
    accents.add(path, "run_dino")
    g = accents.Glb(path)
    at = accents.places(g.j["nodes"])
    for i, n in enumerate(g.j["nodes"]):
        if (n["name"] in SHOW or n["name"] in NAIL) and "mesh" in n:
            for prim in g.j["meshes"][n["mesh"]]["primitives"]:
                W = g.read(prim["attributes"]["POSITION"]).astype(float) + at[i]
                P = [Vector((x, -z, y)) for x, y, z in W]
                show, nail = (np.array([f[n["name"]](p) if n["name"] in f else 0.0 for p in P], float) for f in (SHOW, NAIL))
                g.put(prim, np.stack([show, nail], 1))
    g.write(path)
    print("MADE", kind)


for kind in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ("today", "swim", "fly", "run", "power_helmet"):
    build(kind)
