"""Concept only (not in the game yet): the triceratops's second evolution. One
triceratops whose body, frill, horns, legs, tail and wings each have four shape
keys (swim, fly, run, power), so it can lean any amount toward any of them, or
a bit of two at once. show_concept.gd takes the pictures.
Run: blender -b --factory-startup --python concepts/trike_evolutions/make_concept.py"""
import os
import numpy as np
MINE = os.path.dirname(os.path.abspath(__file__))
_tool = os.path.join(MINE, "..", "..", "godot", "tools", "make_models.py")
_src = open(_tool, encoding="utf-8").read()
__file__ = os.path.abspath(_tool)
exec(compile(_src[:_src.rindex("\nmain()")], _tool, "exec"))
OUT = os.path.join(MINE, "models")
os.makedirs(OUT, exist_ok=True)
KEYS = ("swim", "fly", "run", "power")

# ---- What each one changes ----
# The body's lumps, in the order body_elements makes them: moved by (x, y, z)
# and scaled by (x, y, z). The head never moves, so the face is always hers.
PARTS = ["torso", "FL", "FR", "BL", "BR", "shoulders", "chest", "chest_low", "rump_low", "neck1", "neck2", "skull", "dome", "nape", "snout", "jaw"]
O = (0, 0, 0)
BODY = {
    "swim": {"torso": ((0, 0.03, -0.01), (1.16, 1.12, 0.88)), "chest": (O, (1.14, 1.0, 0.96)), "shoulders": (O, (1.1, 1.1, 0.95)),
             "rump_low": ((0, 0.03, 0), (1.1, 1.2, 0.9)), "FL": (O, (1.0, 1.05, 0.9)), "FR": (O, (1.0, 1.05, 0.9)), "BL": (O, (0.95, 1.1, 0.88)), "BR": (O, (0.95, 1.1, 0.88))},
    "fly": {"torso": ((0, 0, 0.025), (0.88, 0.96, 0.86)), "chest": ((0, -0.03, 0.03), (1.0, 1.06, 1.04)), "chest_low": ((0, 0, 0.03), (0.85, 0.85, 0.85)),
            "rump_low": ((0, 0, 0.04), (0.8, 0.8, 0.8)), "FL": (O, (0.86, 0.86, 0.92)), "FR": (O, (0.86, 0.86, 0.92)), "BL": (O, (0.86, 0.88, 0.95)), "BR": (O, (0.86, 0.88, 0.95))},
    "run": {"torso": ((0, 0.01, 0.045), (0.84, 1.08, 0.80)), "chest": ((0, -0.02, 0.0), (0.92, 1.04, 1.02)), "chest_low": ((0, 0, 0.02), (0.85, 0.9, 0.9)),
            "rump_low": ((0, 0, 0.05), (0.8, 0.85, 0.8)), "FL": (O, (0.84, 0.95, 1.0)), "FR": (O, (0.84, 0.95, 1.0)), "BL": ((0, 0, 0.02), (0.98, 1.2, 1.18)), "BR": ((0, 0, 0.02), (0.98, 1.2, 1.18))},
    "power": {"torso": ((0, 0, 0.0), (1.14, 1.02, 1.08)), "chest": ((0, -0.02, 0.0), (1.28, 1.14, 1.1)), "shoulders": ((0, 0, 0.03), (1.42, 1.2, 1.22)),
              "neck1": (O, (1.3, 1.1, 1.0)), "FL": (O, (1.3, 1.22, 1.25)), "FR": (O, (1.3, 1.22, 1.25)), "BL": (O, (1.14, 1.1, 1.12)), "BR": (O, (1.14, 1.1, 1.12))},
}
# Horns: the tip from the root, a bend, how thick, how blunt.
HORNS = {
    None: {"brow": ((0.03, -0.05, 0.28), O, 0.078, 0.12), "nose": ((0, -0.09, 0.14), O, 0.052, 0.12)},
    "swim": {"brow": ((0.07, 0.11, 0.21), (0.01, -0.03, 0.03), 0.084, 0.62), "nose": ((0, -0.05, 0.115), O, 0.060, 0.75)},
    "fly": {"brow": ((0.13, -0.02, 0.42), (0.055, -0.02, -0.01), 0.064, 0.1), "nose": ((0, -0.08, 0.18), O, 0.044, 0.1)},
    "run": {"brow": ((0.06, 0.25, 0.31), (0.015, -0.085, 0.03), 0.066, 0.1), "nose": ((0, 0.01, 0.17), (0, -0.035, 0.0), 0.050, 0.1)},
    "power": {"brow": ((0.10, -0.34, 0.33), (0.07, -0.045, -0.055), 0.106, 0.12), "nose": ((0, -0.17, 0.20), (0, -0.045, -0.02), 0.088, 0.12)},
}
LIFT = {"swim": -0.05, "fly": 0.02, "run": 0.105, "power": 0.0}   # how much its legs raise the body (show_concept.gd has the same)


def mix(a, b, t):
    return a + (b - a) * t


def frill_points(kind):
    """The frill's lumps, ray by ray, for a kind (None: today's)."""
    T = TRIKE
    (fx, fy, fz), (frx, frz) = T["face"]
    (cx, cz), r0, y0 = T["rim"]
    lo, hi, n = -45.0, 225.0, 72
    out_pts = []
    for i in range(n + 1):
        deg = lo + (hi - lo) * i / n
        side = min(deg, 180 - deg)               # 0 straight out to the side, 90 on top, -45 its lowest corner
        out, y = r0, y0
        for a, w, far, back in T["lobes"]:
            k = math.sqrt(max(0.0, 1.0 - ((deg - a) / w) ** 2))
            if k > 0.0:
                out, y = r0 + (far - r0) * k, y0 + (back - y0) * k
        up = smoothstep(20, 70, side)            # 1 on the top lobe
        th0, th1 = T["thick"]
        bulge, wide, d2, extra = 1.0, 1.0, deg, 0.0
        rib = lambda t: 0.0
        if kind == "power":                      # a big, thick, upright shield with studs along its edge
            out = mix(out, 0.47, 0.45) + 0.075
            y = y * 0.7 - 0.02
            th1 *= 1.3
            stud = max(0.0, math.cos(math.radians(deg - 90) * 11.0)) ** 1.5
            out += 0.03 * stud
            rib = lambda t: 0.042 * stud * smoothstep(0.75, 0.95, t)
            bulge = 1.0
        elif kind == "run":                      # swept back into a sleek crest
            k = (out - r0) / 0.23
            out = mix(r0 + 0.17 * k, r0 + 0.19 * k + 0.07 * math.exp(-((deg - 90) / 15.0) ** 2), up)
            y = y + mix(0.20, 0.38, up) * max(0.0, min(1.0, k * 1.1)) + 0.03
            wide = mix(1.0, 0.86, up)
            th1 *= 0.85
            bulge = 0.55
        elif kind == "fly":                      # the side lobes lift and spread like a pair of wings
            if side < 45:
                q = (side + 45) / 90.0           # 0 its lowest corner … 1 the notch by the top lobe
                s2 = mix(-20, 56, q)
                lobe = math.sin(math.pi * q ** 1.35) ** 0.6 if 0 < q < 1 else 0.0
                out = r0 + 0.02 + 0.47 * lobe
                feather = abs(math.sin(math.pi * 3.5 * q))
                out -= 0.085 * (1 - feather ** 0.7) * lobe
                y = y0 + 0.24 * lobe
            else:
                q = (side - 45) / 45.0
                s2 = mix(56, 90, q)
                out = r0 + 0.27 * math.sqrt(max(0.0, 1 - (1 - q) ** 2)) + 0.03 * q ** 4
            d2 = s2 if deg <= 90 else 180 - s2
            th1 *= 0.74
            th0 *= 0.92
        elif kind == "swim":                     # a webbed fan, like a fin held open
            ribk = 1.0 - abs(math.sin(math.radians(deg - 90) * 5.0))   # (ribs every 36 degrees, the web dipping between them)
            out = mix(out, 0.50, 0.75) + mix(0.10, 0.035, up)
            out -= 0.125 * (1 - ribk)
            y = mix(y, 0.10, 0.4) + 0.03 * (1 - ribk)
            s2 = side if side > 0 else side * 1.4
            d2 = s2 if deg <= 90 else 180 - s2
            th1 *= 0.72
            rib = lambda t: 0.024 * ribk ** 3 * smoothstep(0.25, 0.6, t)
            bulge = 0.8
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        c2, s2_ = math.cos(math.radians(d2)), math.sin(math.radians(d2))
        face_at = Vector((fx + frx * c, fy, fz + frz * s))
        edge = Vector((cx + out * c2 * wide, y, cz + out * s2_))
        for j in range(11):
            t = j / 10
            b = (T["bulge"][0] + (T["bulge"][1] - T["bulge"][0]) * max(0.0, s) ** 2) * bulge
            p = face_at.lerp(edge, t) + Vector((c2, 0, s2_)) * b * math.sin(math.pi * t ** 0.8)
            r = th0 + (th1 - th0) * t + rib(t)
            out_pts.append((p, Vector((r, r, r)), 1.0))
    return out_pts


def lumps(kind):
    """All of the body's lumps: (center, radii, stiffness), always as many."""
    m = meta_object("Tmp")
    body_elements(m, species="triceratops", bare=True)
    L = []
    for e, name in zip(m.data.elements, PARTS, strict=True):
        c, r = Vector(e.co), Vector((e.size_x, e.size_y, e.size_z)) * e.radius * SURFACE
        move, k = BODY.get(kind, {}).get(name, (O, (1, 1, 1)))
        L.append((c + Vector(move), Vector((r.x * k[0], r.y * k[1], r.z * k[2])), e.stiffness))
    bpy.data.objects.remove(m, do_unlink=True)
    return L + frill_points(kind)


def body_of(L, name):
    m = meta_object(name, resolution=BABY["res"])
    for c, r, st in L:
        ellipsoid(m, c, tuple(r), stiffness=st)
    return to_mesh(m)


def body_keys(body):
    """Each kind's shape key: every point is carried along by the lumps it
    belongs to, then settles on the new surface."""
    A = lumps(None)
    P = np.array([v.co[:] for v in body.data.vertices])
    N = np.array([v.normal[:] for v in body.data.vertices])
    ca, ra = np.array([a[0][:] for a in A]), np.array([a[1][:] for a in A])
    E = np.array([e.vertices[:] for e in body.data.edges])
    deg = np.bincount(E.ravel(), minlength=len(P))[:, None]
    body.shape_key_add(name="Basis", from_mix=False)
    for kind in KEYS:
        B = lumps(kind)
        cb, rb = np.array([b[0][:] for b in B]), np.array([b[1][:] for b in B])
        Q = np.zeros_like(P)
        for i in range(0, len(P), 1500):
            d = P[i:i + 1500, None, :] - ca[None]
            w = np.exp(-2.6 * ((d / ra[None]) ** 2).sum(2)) + 1e-12
            w /= w.sum(1, keepdims=True)
            Q[i:i + 1500] = (w[:, :, None] * (cb[None] + d * (rb / ra)[None])).sum(1)
        target = body_of(B, "Target")
        tree = BVHTree.FromObject(target, bpy.context.evaluated_depsgraph_get())

        def settle(Q, reach):
            D = np.zeros_like(Q)
            miss = 0
            for i, q in enumerate(Q):
                q, n = Vector(q), Vector(N[i])
                best = None
                for co, no, _f, dist in tree.find_nearest_range(q, reach):
                    if no.dot(n) > -0.1 and (best is None or dist < best[1]):
                        best = (co, dist)
                if best is None:
                    miss += 1
                    best = (tree.find_nearest(q)[0], 0)
                D[i] = np.array(best[0][:]) - q[:]
            return D, miss
        D, miss = settle(Q, 0.10)
        M = Q + D - P
        for step in range(10):   # evened out, so no stray points show…
            S = np.zeros_like(M)
            np.add.at(S, E[:, 0], M[E[:, 1]])
            np.add.at(S, E[:, 1], M[E[:, 0]])
            M = M * 0.5 + S / deg * 0.5
        D, miss2 = settle(P + M, 0.05)   # …and back onto it
        M = M + D * 0.9
        for step in range(3):
            S = np.zeros_like(M)
            np.add.at(S, E[:, 0], M[E[:, 1]])
            np.add.at(S, E[:, 1], M[E[:, 0]])
            M = M * 0.5 + S / deg * 0.5
        key = body.shape_key_add(name=kind, from_mix=False)
        key.data.foreach_set("co", (P + M).ravel())
        print("KEY", kind, "of", len(P), "lost", miss, miss2)
        bpy.data.objects.remove(target, do_unlink=True)


def reshape(o, moves):
    """Shape keys for a small part: moves = {kind: function of a point}."""
    if not o.data.shape_keys:
        o.shape_key_add(name="Basis", from_mix=False)
    base = [Vector(d.co) for d in o.data.shape_keys.key_blocks["Basis"].data]
    for kind, fn in moves.items():
        key = o.shape_key_add(name=kind, from_mix=False)
        for i, p in enumerate(base):
            key.data[i].co = fn(p)


def finer(o):
    """Twice the points, so its shapes come out round."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=0.0)
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(o.data)
    bm.free()
    o.data.shade_smooth()


def scaled(p, x, y=None, z=None):
    return Vector((p.x * x, p.y * (y if y is not None else x), p.z * (z if z is not None else x)))


def leg_moves(name, hip):
    out = -1.0 if hip[0] < 0 else 1.0
    h = hip[2]

    def paddle(p):   # a broad webbed foot, turned out and back a little
        low = smoothstep(0.22, 0.66, -p.z / h)
        a = math.atan2(p.x * out, -p.y)
        web = 1.0 + 0.055 * math.cos(3.0 * (a - 0.35)) * low
        q = Vector((p.x * mix(0.98, 1.42, low) * web, p.y * mix(0.98, 1.42, low) * web, p.z * 0.83))
        q.x += out * 0.04 * low
        q.y += -0.03 * low
        return q

    def runner(p):
        low = smoothstep(0.5, 1.0, -p.z / h)
        k = mix(0.98 if name[0] == "B" else 0.88, 0.80, smoothstep(0.0, 0.7, -p.z / h))
        return Vector((p.x * mix(k, 0.92, low), p.y * mix(k, 1.06, low), p.z * (1.0 + (LIFT["run"]) / h)))

    def stomper(p):
        low = smoothstep(0.4, 0.95, -p.z / h)
        k = 1.26 if name[0] == "F" else 1.16
        return Vector((p.x * mix(k, k * 1.08, low), p.y * mix(k, k * 1.05, low), p.z))
    return {"swim": paddle, "run": runner, "power": stomper,
            "fly": lambda p: Vector((p.x * 0.82, p.y * 0.84, p.z * (1.0 + LIFT["fly"] / h)))}


def tail_moves(ax, L, where=O, is_ball=False):
    """The tail (and its ball, which rides on the end): p is from the tail's root."""
    side = Vector((1, 0, 0))
    up = side.cross(ax).normalized()
    up = up if up.z > 0 else -up
    where = Vector(where)

    def split(p):
        return p.dot(ax), p.dot(side), p.dot(up)

    def join(a, x, u, tip=0.0):
        bent = (ax * math.cos(tip) + up * math.sin(tip)), (up * math.cos(tip) - ax * math.sin(tip))
        return bent[0] * a + side * x + bent[1] * u

    def fin(p):
        a, x, u = split(p)
        if is_ball:
            c = split(where)
            return join(c[0] * 1.12 + (a - c[0]) * 0.95, x * 0.95, c[2] + (u - c[2]) * 0.95, -0.24)
        t = a / L
        stops = list(zip((0.0, 0.33, 0.62, 0.86, 1.0), BABY["tail_r"]))
        r = stops[-1][1]
        for (t0, r0), (t1, r1) in zip(stops, stops[1:]):   # how thick the tail is here
            if t < t1:
                r = mix(r0, r1, max(0.0, (t - t0) / (t1 - t0)))
                break
        fan = 0.215 * math.sqrt(max(0.0, 1.0 - ((t - 0.64) / 0.40) ** 2))   # an oval paddle, tall and thin
        k = smoothstep(0.9, 1.9, fan / r)
        return join(a * 1.12, x * mix(1.05, 0.6, k), u * max(1.0, fan / r), -0.24)

    def dash(p):
        a, x, u = split(p)
        if is_ball:
            c = split(where)
            back = max(0.0, (a - c[0]) / 0.105)
            return join(c[0] * 1.42 + (a - c[0]) * (1.0 + 0.75 * back), x * 0.88 * (1 - 0.25 * back), c[2] + (u - c[2]) * 0.88 * (1 - 0.25 * back), -0.32)
        return join(a * 1.42, x * 0.9, u * 0.9, -0.32)

    def club(p):
        a, x, u = split(p)
        if is_ball:
            c = split(where)
            q = Vector((x, a - c[0], u - c[2]))
            r = q.length or 1.0
            knob = 1.42 + 0.0 * r
            return join(c[0] * 1.0 + 0.03 + (a - c[0]) * knob, x * knob, c[2] + (u - c[2]) * knob)
        return join(a, x * 1.34, u * 1.34)

    def kite(p):
        a, x, u = split(p)
        if is_ball:
            c = split(where)
            back = max(0.0, (a - c[0]) / 0.105)
            return join(c[0] * 1.1 + (a - c[0]) * (1.0 + 1.25 * back), x * (1.02 - 0.45 * back * back), c[2] + (u - c[2]) * (1.02 - 0.45 * back * back) + 0.05 * back * back, 0.10)
        return join(a * 1.1, x * 0.8, u * 0.8, 0.10)
    return {"swim": fin, "run": dash, "power": club, "fly": kite}


def wing_moves(s, i):
    turn, _g = WING_PERCH[WING_STAGE_NAMES[i]]
    up = Vector((s * 0.52, 0.0, 0.86)).normalized()
    back = Vector((s * 0.16, 1.0, 0.0))
    back = (back - up * back.dot(up)).normalized()
    out = up.cross(back)
    out = out if out.x * s > 0 else -out

    def frame(p):
        return p.dot(up), p.dot(back), p.dot(out)

    def put(u, b, o, lean=0.0, sweep=0.0):   # lean: tipped out from the body; sweep: turned back
        u, b = u * math.cos(sweep) - b * math.sin(sweep), u * math.sin(sweep) + b * math.cos(sweep)
        u, o = u * math.cos(lean) - o * math.sin(lean), u * math.sin(lean) + o * math.cos(lean)
        return up * u + back * b + out * o

    def fins(p):
        u, b, o = frame(p)
        return put(u * 0.88, b * 0.92, o * 1.15, 0.85, 0.42)

    def big(p):
        u, b, o = frame(p)
        return put(u * 1.34 + 0.02, b * 1.22, o * 1.05 + 0.10 * u * u, 0.16, -0.05)

    def swept(p):
        u, b, o = frame(p)
        return put(u * 1.05, b * 0.72, o * 0.95, 0.10, 0.72)

    def stub(p):
        u, b, o = frame(p)
        return put(u * 0.80, b * 1.02, o * 1.7, 0.22, 0.12)
    return {"swim": fins, "fly": big, "run": swept, "power": stub}


def horn_points(kind, which, s, rings=18, segs=18):
    tip, bend, r, blunt = HORNS[kind][which]
    tip, bend = Vector((tip[0] * s, tip[1], tip[2])), Vector((bend[0] * s, bend[1], bend[2]))
    along = lambda t: tip * t + bend * math.sin(math.pi * t)
    P = []
    for j in range(rings):
        t = j / (rings - 1)
        d = (along(min(1, t + 0.02)) - along(max(0, t - 0.02))).normalized()
        x = Vector((1, 0, 0))
        x = (x - d * x.dot(d)).normalized()
        y = d.cross(x)
        w = r * mix(1.0, blunt, t ** (1.0 if blunt < 0.3 else 1.6))
        cap = 1.0 - max(0.14, min(0.75, r * blunt * 1.15 / tip.length))
        if t > cap:   # a round tip
            w *= math.sqrt(max(0.015, 1 - ((t - cap) / (1 - cap)) ** 2))
        for q in range(segs):
            a = math.tau * q / segs
            P.append(along(t) + (x * math.cos(a) + y * math.sin(a)) * w)
    P += [Vector(O), along(1.0)]
    return P


def horn(name, at, which, s, rings=18, segs=18):
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in horn_points(None, which, s)]
    for j in range(rings - 1):
        for q in range(segs):
            bm.faces.new((vs[j * segs + q], vs[j * segs + (q + 1) % segs], vs[(j + 1) * segs + (q + 1) % segs], vs[(j + 1) * segs + q]))
    for q in range(segs):
        bm.faces.new((vs[(q + 1) % segs], vs[q], vs[-2]))
        bm.faces.new((vs[(rings - 1) * segs + q], vs[(rings - 1) * segs + (q + 1) % segs], vs[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm, location=at)
    o.shape_key_add(name="Basis", from_mix=False)
    for kind in KEYS:
        key = o.shape_key_add(name=kind, from_mix=False)
        for i, p in enumerate(horn_points(kind, which, s)):
            key.data[i].co = p
    paint(o, solid((1, 0, 0)))
    material(o, "Skin")
    return o


def build():
    global HEAD
    clear_scene()
    HEAD = Vector((0, -0.42, 1.05))
    root = empty("Dino", O)
    body = dino_body("triceratops")
    parts = [body]
    eyes = dino_eyes(body, TRIKE_FACE)
    for e in eyes:
        if e.name.startswith("Squint"):
            bpy.data.objects.remove(e, do_unlink=True)
        else:
            parts.append(e)
    for name, start, toward, _tip, _r in TRIKE["horns"]:
        hit, normal = surface_point(body, start, toward)
        s = -1 if name == "HornL" else 1
        parts.append(horn(name, hit - normal * 0.03, "nose" if name == "HornNose" else "brow", s))
    for side in ("L", "R"):
        wings = dino_wings(side, body, dict(BABY, **TRIKE["wings"]))
        for i, w in enumerate(wings):
            reshape(w, wing_moves(1 if side == "R" else -1, i))
        parts += wings
    F = frame_of("triceratops")
    for k, (x, y) in F["legs"].items():
        leg = dino_leg("Leg" + k, (x, y, F["hip_z"]), "triceratops")
        finer(leg)
        reshape(leg, leg_moves(k, (x, y, F["hip_z"])))
        parts.append(leg)
    tail = dino_tail(None)
    ax = (Vector(BABY["tail_tip"]) - Vector(BABY["tail_base"]))
    L, ax = ax.length, ax.normalized()
    for c in list(tail.children):
        if c.name.startswith("TailHeart"):
            bpy.data.objects.remove(c, do_unlink=True)
        else:   # the ball: its points measured from the tail's root, so it rides along
            bpy.context.view_layer.update()
            at = c.matrix_world.translation - tail.matrix_world.translation
            c.parent = None
            c.data.transform(Matrix.Translation(at))
            c.matrix_world = tail.matrix_world.copy()
            bpy.context.view_layer.update()
            parent_keep(c, tail)
            reshape(c, tail_moves(ax, L, at, True))
    finer(tail)
    reshape(tail, tail_moves(ax, L))
    parts.append(tail)
    bpy.context.view_layer.update()
    body_keys(body)
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, "trike_evolutions.glb")


build()
