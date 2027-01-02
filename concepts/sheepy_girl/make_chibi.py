"""Concept only (not in the game): the sheepy girl again, rounder and more chibi (the owner's wish).
  d: soft chibi, a bit over two heads tall. e: extra round, under two heads tall.
Uses make_sheepy.py's helpers. Run: blender -b --factory-startup --python concepts/sheepy_girl/make_chibi.py (-- --only=d)"""
import os, sys
_m = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_sheepy.py")
_q = open(_m, encoding="utf-8").read().replace("w = 0.052 * big", "w = 0.064 * big")
__file__ = _m
exec(compile(_q[:_q.index('\nALL = {\n    "a"')], _m, "exec"))

HR = Vector((0.258, 0.226, 0.226))
BODY = 0.80          # how high her neck is, before sizing
HEAD_TREE = [None]


def taper(root, full, tip, p=0.62):
    """Widths along a lock: from root, full by `full`, rounding off to its end from `tip` on."""
    out = []
    for i in range(41):
        t = i / 40
        w = root + (1 - root) * smoothstep(0.0, full, t)
        if t > tip:
            w *= max(0.0, 1 - ((t - tip) / (1 - tip)) ** 2) ** p
        out.append(max(w, 0.02))
    return out


def smooth(vals, t):
    """A smooth curve through evenly spread values."""
    n = len(vals) - 1
    k = min(int(t * n), n - 1)
    x = t * n - k
    a, b, c, d = (vals[max(0, min(n, k + j))] for j in (-1, 0, 1, 2))
    if k == 0:
        a = 2 * b - c
    if k == n - 1:
        d = 2 * c - b
    return 0.5 * (2 * b + (c - a) * x + (2 * a - 5 * b + 4 * c - d) * x * x + (3 * b - a - 3 * c + d) * x ** 3)


def skin_at(d):
    """A round head, widest at the cheeks, with a soft little chin."""
    x = HR.x * (1 + 0.075 * math.exp(-((d.z + 0.30) / 0.36) ** 2))
    return HC + V((d.x * x, d.y * HR.y, d.z * HR.z * (0.93 if d.z < 0 else 1.0)))


def on_face(x, z, off=0.0):
    p, n, _, _ = HEAD_TREE[0].ray_cast(V((x, -2, z)), V((0, 1, 0)))
    if p is None:
        return V((x, 0, z))
    return p + n * off


def face_out(o):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.normal_update()
    bmesh.ops.reverse_faces(bm, faces=[g for g in bm.faces if g.normal.y > 0])
    bm.to_mesh(o.data)
    bm.free()
    return o


def head(k):
    from mathutils.bvhtree import BVHTree
    o = part("Head", lambda bm, col: grid(bm, col, lambda u, v: skin_at(toward(u * 360, 0.5 + v * 179)), 48, 30, lambda u, v: SKIN))
    HEAD_TREE[0] = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
    N = []
    for v in o.data.vertices:
        d = (v.co - HC).normalized()
        N.append(v.normal.lerp(V((0, -0.75, 0.66)), 0.85 * smoothstep(0.05, 0.55, -d.y)).normalized())
    o.data.normals_split_custom_set_from_vertices(N)
    ex, ez = 0.112, 1.384

    def draw(bm, col):
        for s in (-1, 1):
            X = lambda x: s * (ex + x * k)   # (x: outward)
            Z = lambda z: ez + z * k
            flip = lambda pts: [(X(x), Z(z)) for x, z in pts]
            decal(bm, col, oval(s * 0.162, 1.303, 0.032, 0.020), 0.0025, lambda h: BLUSH)
            decal(bm, col, flip(oval(0.0, 0.0, 0.0430, 0.0530, 2.3)), 0.003, lambda h: EYEW)
            decal(bm, col, flip(oval(-0.004, 0.001, 0.0345, 0.0500, 2.3)), 0.005, lambda h: mix(BROWN2, BROWN, (h - 0.12) * 1.9))
            decal(bm, col, flip(oval(-0.004, 0.012, 0.0185, 0.0270)), 0.0065, lambda h: DARK)
            decal(bm, col, oval(X(-0.004) - 0.012 * k, Z(0.024), 0.0115 * k, 0.0135 * k), 0.008, lambda h: EYEW)
            decal(bm, col, oval(X(-0.004) + 0.013 * k, Z(-0.022), 0.0062 * k, 0.0066 * k), 0.008, lambda h: SHINE)
            # a soft round lid, its outer end drooping a little: gentle, never stern
            line_on(bm, col, flip([(-0.037, 0.038), (-0.024, 0.051), (-0.002, 0.058), (0.022, 0.053), (0.041, 0.031), (0.050, 0.004), (0.057, -0.012)]),
                    [0.001, 0.006 * k, 0.0105 * k, 0.0130 * k, 0.0135 * k, 0.011 * k, 0.002], 0.007, DARK, 28)
            line_on(bm, col, flip([(0.047, 0.022), (0.059, 0.018), (0.067, 0.020)]), [0.007 * k, 0.005 * k, 0.001], 0.0072, DARK, 8)
            line_on(bm, col, flip([(0.012, -0.0535), (0.028, -0.046), (0.039, -0.033)]), [0.001, 0.004 * k, 0.001], 0.0065, mix(DARK, BROWN2, 0.4), 8)
        line_on(bm, col, [(-0.026, 1.3010), (-0.010, 1.2915), (0.010, 1.2915), (0.027, 1.3030)], [0.004, 0.0085, 0.0085, 0.004], 0.004, rgb("#6a3a35"), 16)
    return [o, face_out(part("Plain_Face", draw))]


def hair():
    def lock(bm, col, P, w, th, deep=0.55, n=40, W=taper(0.5, 0.30, 0.55)):
        tube(bm, col, P, [w * q for q in W], [th * q for q in W], lambda t, s: hair_color(t, s, deep), hair_out, n, 20)

    def cap(bm, col):
        edge = lambda az: 54 + 72 * smoothstep(42, 92, abs((az + 180) % 360 - 180))
        grid(bm, col, lambda u, v: lay(u * 360, edge(u * 360) * min(1, v / 0.88), 0.115 if v < 0.88 else 0.115 - 0.13 * (v - 0.88) / 0.12), 56, 18, lambda u, v: HAIR)

    def fringe(bm, col):   # fat soft locks with round ends
        for az, end, w, up in (([-26, -42, -54, -60], 98, 0.086, 0.140), ([24, 42, 56, 62], 98, 0.086, 0.140),
                               ([-12, -22, -29, -31], 86, 0.088, 0.150), ([12, 24, 32, 35], 87, 0.088, 0.150), ([-2, -2, 2, 7], 90, 0.082, 0.165)):
            lock(bm, col, [lay(az[0], 14, 0.07), lay(az[1], 42, up - 0.01), lay(az[2], 68, up + 0.02), lay(az[3], end, up - 0.02)], w, 0.036, 0.8)

    def sides(bm, col):
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            lock(bm, col, [X(0.235, -0.03, 1.44), X(0.300, -0.035, 1.31), X(0.350, -0.030, 1.205), X(0.412, -0.020, 1.172), X(0.468, -0.010, 1.190), X(0.492, -0.005, 1.232)], 0.062, 0.050, 0.5, 40, taper(0.6, 0.15, 0.22, 0.85))   # the flick
            lock(bm, col, [X(0.165, -0.10, 1.625), X(0.258, -0.120, 1.52), X(0.302, -0.115, 1.39), X(0.300, -0.130, 1.26), X(0.262, -0.165, 1.16), X(0.268, -0.190, 1.06)], 0.074, 0.054, 0.5)

    def back(bm, col):
        L, n = 7, 168
        A0, A1 = 66, 294
        Q = (0.56, 0.90, 1.10, 1.20, 1.24, 1.23, 1.20, 1.21, 1.27, 1.33, 1.33, 1.24)
        Zs = (1.655, 1.605, 1.530, 1.440, 1.350, 1.265, 1.190, 1.130, 1.085, 1.055, 1.035, 1.030)
        def f(u, v, k):
            lean = 0.020 * math.sin(math.tau * (v * 1.15 + 0.1)) * smoothstep(0.25, 0.7, v)   # (its waves)
            x = (u * L + lean * L * 1.2)
            p = abs(math.sin(math.pi * x)) ** 0.55
            a = smoothstep(0.10, 0.55, v)
            q = smooth(Q, v) * (1 + 0.150 * (p - 0.75) * a) * k
            d = toward(A0 + (A1 - A0) * u, 90)
            deep = 1 - 0.20 * smoothstep(0.5, 1.0, v)   # (not too far behind her back)
            z = smooth(Zs, v) - 0.052 * p * smoothstep(0.55, 1.0, v)
            return V((d.x * HR.x * q, d.y * HR.y * q * deep, z))
        def c(u, v):
            p = abs(math.sin(math.pi * (u + 0.024 * math.sin(math.tau * (v * 1.15 + 0.1)) * smoothstep(0.25, 0.7, v)) * L))
            return mix(HAIR, SHADE, max(0.75 * smoothstep(0.45, 1.0, v), 1.1 * smoothstep(0.30, 0.0, p) * smoothstep(0.15, 0.5, v)))
        a = grid(bm, col, lambda u, v: f(u, v, 1.0), n, 30, c, loop=False)
        b = grid(bm, col, lambda u, v: f(u, v, 0.88), n, 30, lambda u, v: HORN3, loop=False)
        for i in range(n):
            bm.faces.new((a[-1][i], b[-1][i], b[-1][i + 1], a[-1][i + 1]))
        for j in range(30):
            bm.faces.new((a[j][0], b[j][0], b[j + 1][0], a[j + 1][0]))
            bm.faces.new((a[j][-1], a[j + 1][-1], b[j + 1][-1], b[j][-1]))

    def curl(bm, col):   # the tuft on top: plump, with a soft tip
        P = [(-0.022, -0.01, 1.650), (-0.040, -0.02, 1.700), (-0.078, -0.03, 1.745), (-0.066, -0.035, 1.790), (-0.018, -0.035, 1.806), (0.028, -0.035, 1.792)]
        W = [0.016 + 0.026 * math.sin(math.pi * min(1, (i / 40) ** 1.1)) for i in range(40)] + [0.004]
        W = [w * (1 if i < 30 else max(0.06, 1 - ((i - 30) / 10) ** 2) ** 0.6) for i, w in enumerate(W)]
        tube(bm, col, P, W, [w * 0.72 for w in W], lambda t, s: hair_color(t, s, 0.9), lambda p: (0, -1, 0), 40, 18)
    made = [part("Hair", lambda bm, col: (cap(bm, col), fringe(bm, col))), part("HairSides", sides), part("HairBack", back)]
    made += shine(made[:2], [(-0.165, 1.600, -0.205, 1.540, 0.026), (-0.125, 1.606, -0.150, 1.566, 0.016), (0.118, 1.610, 0.150, 1.556, 0.024), (0.170, 1.590, 0.192, 1.552, 0.015),
                             (-0.302, 1.330, -0.306, 1.265, 0.022), (0.302, 1.330, 0.306, 1.265, 0.022)])
    return made + [part("Curl", curl)]


def ears():
    def f(bm, col):
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            W = taper(0.5, 0.35, 0.50)
            tube(bm, col, [X(0.290, -0.045, 1.425), X(0.362, -0.060, 1.418), X(0.428, -0.070, 1.380), X(0.468, -0.072, 1.318)], [0.056 * w for w in W], [0.026 * w for w in W],
                 lambda t, q: mix(HAIR, BLUSH, 0.85 if q > 0.45 and 0.1 < t < 0.9 else 0.0), lambda p: (0.2 * s, -1, 0.35), 32, 18)
    return [part("Ears", f)]


def body(mitts):
    """Her body, from her neck at BODY down: a plump sweater, a puffy skirt, stubby legs, round shoes."""
    made = []
    PROF = [(0.805, 0.055, 0.052), (0.785, 0.105, 0.090), (0.735, 0.150, 0.126), (0.660, 0.186, 0.158), (0.570, 0.214, 0.184), (0.490, 0.226, 0.196), (0.430, 0.214, 0.186), (0.400, 0.188, 0.162)]

    def sweater(bm, col):
        grid(bm, col, lambda u, v: V((math.sin(math.tau * u) * along([p[1] for p in PROF], v), -math.cos(math.tau * u) * along([p[2] for p in PROF], v), along([p[0] for p in PROF], v))), 44, 26, lambda u, v: KNIT)
        knit_ring(bm, col, lambda a, r, z: V((math.sin(a) * r, -math.cos(a) * r * 0.865, z)), 0.206, 0.210, 0.428, 0.372, 22)
    made.append(part("Sweater", sweater))

    def sleeves(bm, col):
        for s in (-1, 1):
            P = [V((s * 0.095, 0, 0.745)), V((s * 0.185, -0.006, 0.680)), V((s * 0.262, -0.016, 0.590)), V((s * 0.305, -0.030, 0.495))]
            tube(bm, col, P, [0.052, 0.082, 0.114, 0.126, 0.066], [0.054, 0.082, 0.108, 0.116, 0.062], lambda t, q: KNIT, lambda p: (0, -1, 0), 24, 24)
            d = (P[-1] - P[-2]).normalized()
            e1 = V((0, -1, 0)); e1 = (e1 - d * e1.dot(d)).normalized(); e2 = d.cross(e1)
            base = P[-1] - d * 0.014
            knit_ring(bm, col, lambda a, r, z: base + (e1 * math.cos(a) + e2 * math.sin(a)) * r + d * z, 0.066, 0.060, 0.0, 0.050, 12)
            _colored(bm, col, rgb("#b9a488"), lambda: add_ball(bm, base + d * 0.036, d, 0.056, 16, 8, 0.35))
    made.append(part("Sleeves", sleeves))

    def hands(bm, col):   # little mittens of hands
        for s in (-1, 1):
            ball_at(bm, col, (s * 0.322, -0.038, 0.428), 0.046, SKIN, 1.0, 18, 12)
            ball_at(bm, col, (s * 0.296, -0.070, 0.436), 0.020, SKIN, 1.0, 12, 8)
    if mitts:
        made.append(part("Hands", hands))

    def collar(bm, col):   # a round collar with real scallops
        N, n = 12, 144
        def f(u, v, up):
            a = math.tau * u
            p = abs(math.sin(a * N / 2 + math.pi / 2)) ** 0.6
            r = 0.052 + (0.112 + 0.034 * p) * v
            front = math.exp(-((math.atan2(math.sin(a), math.cos(a))) / 0.20) ** 2)
            z = 0.818 - 0.040 * v ** 1.1 - (0.046 + 0.022 * p) * v ** 2.2 - 0.030 * front * (1 - v)
            return V((math.sin(a) * r * 1.08, -math.cos(a) * r * 0.98, z + up))
        a = grid(bm, col, lambda u, v: f(u, v, 0.010), n, 10, lambda u, v: mix(rgb("#fbf5ea"), KNIT2, 0.30 * smoothstep(0.75, 1.0, v)))
        b = grid(bm, col, lambda u, v: f(u, v, -0.012), n, 10, lambda u, v: KNIT2)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[-1][i], a[-1][j], b[-1][j], b[-1][i]))
            bm.faces.new((a[0][i], b[0][i], b[0][j], a[0][j]))
    made.append(part("Collar", collar))

    def bow(bm, col):
        c = V((0, -0.196, 0.668))
        face = lambda p: (0, -1, 0.15)
        for s in (-1, 1):
            tube(bm, col, [c, c + V((s * 0.036, -0.014, 0.012)), c + V((s * 0.072, -0.004, 0.000))], [0.012, 0.030, 0.037, 0.016], [0.012, 0.024, 0.022, 0.012], lambda t, q: mix(ROSE2, ROSE, 0.25 + t * 2), face, 14, 16)
            tube(bm, col, [c, c + V((s * 0.024, -0.016, -0.044)), c + V((s * 0.042, -0.024, -0.092))], [0.010, 0.018, 0.024, 0.016], [0.008, 0.010, 0.010, 0.008], lambda t, q: mix(ROSE2, ROSE, 0.4 + t * 2), face, 12, 12)
        ball_at(bm, col, c + V((0, -0.014, 0.0)), 0.021, ROSE, 1.0, 14, 9)
    made.append(part("Bow", bow))

    def skirt(bm, col):
        N, n = 9, 126
        def f(u, v, k):
            a = math.tau * u
            p = abs(math.sin(a * N / 2 + math.pi / 2)) ** 0.55
            r = 0.180 + 0.112 * math.sin(v * math.pi / 2) ** 0.8 + 0.022 * (p - 0.6) * v - 0.014 * smoothstep(0.85, 1.0, v)
            return V((math.sin(a) * r * k, -math.cos(a) * r * 0.88 * k, 0.402 - (0.132 + 0.030 * p) * v))
        a = grid(bm, col, lambda u, v: f(u, v, 1.0), n, 14, lambda u, v: mix(ROSE2, ROSE, 0.15 + abs(math.sin(math.tau * u * N / 2 + math.pi / 2)) * 3.5))
        b = grid(bm, col, lambda u, v: f(u, v, 0.92), n, 14, lambda u, v: ROSE2)
        for i in range(n):
            bm.faces.new((a[-1][i], a[-1][(i + 1) % n], b[-1][(i + 1) % n], b[-1][i]))
    made.append(part("Skirt", skirt))

    def legs_(bm, col):
        for s in (-1, 1):
            tube(bm, col, [V((s * 0.094, 0, 0.34)), V((s * 0.094, 0, 0.24)), V((s * 0.094, 0, 0.14))], [0.078, 0.070, 0.062], [0.078, 0.070, 0.062], lambda t, q: SKIN, lambda p: (0, -1, 0), 8, 20)
        tube(bm, col, [V((0, 0, 0.90)), V((0, 0, 0.84)), V((0, 0, 0.77))], [0.052, 0.050, 0.056], [0.050, 0.048, 0.054], lambda t, q: SKIN, lambda p: (0, -1, 0), 6, 18)
    made.append(part("Legs", legs_))

    def socks(bm, col):   # leg warmers, slouched into soft rolls
        R = ((0.200, 0.074), (0.190, 0.081), (0.170, 0.084), (0.150, 0.085), (0.130, 0.087), (0.110, 0.089), (0.090, 0.089), (0.070, 0.084))
        for s in (-1, 1):
            g = grid(bm, col, lambda u, v: V((s * 0.094 + math.sin(math.tau * u) * along([q[1] for q in R], v), -0.004 - math.cos(math.tau * u) * along([q[1] for q in R], v), along([q[0] for q in R], v))), 36, 36, lambda u, v: mix(SOCK, rgb("#a08d88"), 0.9 * max(0.0, math.cos(math.tau * (v * 3.2 + 0.05 * math.sin(math.tau * u * 2)) + 2.4)) ** 5))
            bm.faces.new(g[0])
            tube(bm, col, [V((s * 0.094, 0.0, 0.070)), V((s * 0.097, -0.060, 0.080)), V((s * 0.098, -0.105, 0.070))], [0.050, 0.062, 0.030], [0.024, 0.038, 0.024], lambda t, q: SOCK, lambda p: (0, 0, 1), 10, 16)
    made.append(part("Socks", socks))

    def shoes(bm, col):
        for s in (-1, 1):
            c = V((s * 0.100, -0.038, 0.0))
            def f(u, v):
                a = math.tau * u
                fy = -math.cos(a)
                top = along([0.0, 0.006, 0.030, 0.062, 0.088, 0.098, 0.098], v)
                out = along([0.80, 0.94, 1.03, 1.02, 0.90, 0.74, 0.60], v)
                return c + V((math.sin(a) * 0.098 * out, fy * (0.128 if fy < 0 else 0.104) * out, top + 0.012 * max(0.0, fy) * smoothstep(0.6, 1.0, v)))
            g = grid(bm, col, f, 40, 16, lambda u, v: SHOE2 if v < 0.16 else SHOE)
            bm.faces.new(g[0])
            bm.faces.new(g[-1])
            tube(bm, col, [c + V((-0.090, -0.006, 0.066)), c + V((-0.062, -0.060, 0.108)), c + V((0, -0.080, 0.128)), c + V((0.062, -0.060, 0.108)), c + V((0.090, -0.006, 0.066))], [0.019] * 5, [0.010] * 5, lambda t, q: SHOE, lambda p: V(p) - c, 18, 12)
            ball_at(bm, col, c + V((s * 0.078, -0.046, 0.098)), 0.016, rgb("#e7c58c"), 1.0, 12, 8)
    made.append(part("Shoes", shoes))
    return made


def chibi(name, head_k, tall, wide, eye, mitts=True, size=1.0):
    clear_scene()
    top = head(eye) + hair() + horns(1.12, 0.030) + ears()
    low = body(mitts)
    for o in top:
        for v in o.data.vertices:
            p = v.co
            v.co = V((p.x * head_k, p.y * head_k, BODY * tall + (p.z - 1.205) * head_k)) * size
    for o in low:
        for v in o.data.vertices:
            p = v.co
            v.co = V((p.x * wide, p.y * wide, p.z * tall)) * size
    root = empty("Girl", (0, 0, 0))
    for o in top + low:
        parent_keep(o, root)
    export(root, "girl_%s.glb" % name)


ALL = {
    "d": lambda: chibi("d", 1.24, 1.0, 1.0, 1.16),
    "e": lambda: chibi("e", 1.38, 0.80, 1.06, 1.24),
}
only = [a.split("=")[1].split(",") for a in sys.argv if a.startswith("--only=")]
for k in (only[0] if only else ALL):
    ALL[k]()
