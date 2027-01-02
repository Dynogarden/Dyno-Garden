"""Concept only (not in the game): the sheepy girl after the owner's sketch sheet (neutral, curious, walking, happy).
  f: extra round (two heads tall), made of parts that can be posed:
     Girl > Torso, HeadJ (head, hair, horns, ears), ArmL / ArmR (shape key "Bend": hand to her chin),
     LegL / LegR ("Bend": her knee), HairBack ("Stream": blown back as she walks).
Uses make_chibi.py's helpers. Run: blender -b --factory-startup --python concepts/sheepy_girl/make_sketch_girl.py
show_sketch_girl.gd poses and photographs her."""
import os, sys
_c = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_chibi.py")
_p = open(_c, encoding="utf-8").read()
__file__ = _c
exec(compile(_p[:_p.index('\nALL = {\n    "d"')], _c, "exec"))

# softer, a bit greyer, as in the sketches
SKIN, BLUSH = rgb("#e9d9cd"), rgb("#dfaea2")
HAIR, SHADE, SHINE, INNER = rgb("#d4b5a0"), rgb("#b99580"), rgb("#e8d2c0"), rgb("#a08073")
HORN, HORN2, HORN3 = rgb("#65534a"), rgb("#43362f"), rgb("#7c685d")
KNIT, KNIT2 = rgb("#dfd4c6"), rgb("#c4b5a2")
RIBBON, RIBBON2 = rgb("#e6ddd2"), rgb("#c0afa2")
ROSE, ROSE2 = rgb("#bb898a"), rgb("#94646a")
SOCK, SOCK2, SHOE, SHOE2 = rgb("#d5c9ba"), rgb("#ad9c89"), rgb("#5d4a41"), rgb("#3f322c")
PEN = rgb("#8d6a59")
DARK, LINE = rgb("#271d1f"), rgb("#8a6a5c")
K, NECK = 1.36, 0.765          # how big her head is, and how high it sits
HIP = 0.400
UP = 0.075                     # (her torso and arms are measured from a little lower)
LEG_X = 0.098


def up_there(p):   # from the head's own measures to where it sits on her
    return V((p.x * K, p.y * K, NECK + (p.z - 1.205) * K))


def keyed(name, build, key, arg, mat="Scenery"):
    """A part with a shape key: build(bm, col, 0) and build(bm, col, arg) make the same points in two places."""
    o = part(name, lambda bm, col: build(bm, col, 0), mat)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    build(bm, col, arg)
    bm.verts.ensure_lookup_table()
    assert len(bm.verts) == len(o.data.vertices)
    o.shape_key_add(name="Basis")
    k = o.shape_key_add(name=key)
    for i, v in enumerate(bm.verts):
        k.data[i].co = v.co
    bm.free()
    return o


def moved(o, f):   # every point (and its shape keys) through f
    for v in o.data.vertices:
        v.co = f(v.co.copy())
    if o.data.shape_keys:
        for k in o.data.shape_keys.key_blocks:
            for d in k.data:
                d.co = f(d.co.copy())


# ---- Her head ----

def face():
    from mathutils.bvhtree import BVHTree
    o = part("Head", lambda bm, col: grid(bm, col, lambda u, v: skin_at(toward(u * 360, 0.5 + v * 179)), 48, 30, lambda u, v: SKIN))
    HEAD_TREE[0] = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
    N = []
    for v in o.data.vertices:
        d = (v.co - HC).normalized()
        N.append(v.normal.lerp(V((0, -0.75, 0.66)), 0.85 * smoothstep(0.05, 0.55, -d.y)).normalized())
    o.data.normals_split_custom_set_from_vertices(N)
    ex, ez = 0.108, 1.372

    def eyes(bm, col):
        for s in (-1, 1):
            flip = lambda pts: [(s * (ex + x), ez + z) for x, z in pts]
            decal(bm, col, oval(s * 0.166, 1.302, 0.028, 0.015), 0.0025, lambda h: mix(SKIN, BLUSH, 0.75))
            # tall simple dark eyes, a little lighter at the bottom
            decal(bm, col, flip(oval(0.0, 0.0, 0.0285, 0.0530, 2.5)), 0.005, lambda h: mix(rgb("#4a3733"), rgb("#1f171a"), h * 2.2))
            decal(bm, col, oval(s * ex - 0.008, ez + 0.026, 0.0080, 0.0105), 0.008, lambda h: EYEW)
            # the lid: a soft line a bit wider than the eye, drooping outside, with a lash or two
            line_on(bm, col, flip([(-0.032, 0.040), (-0.014, 0.056), (0.012, 0.057), (0.033, 0.042), (0.045, 0.021)]), [0.002, 0.0080, 0.0100, 0.0095, 0.002], 0.0070, DARK, 20)
            line_on(bm, col, flip([(0.034, 0.029), (0.045, 0.012), (0.052, 0.003)]), [0.0065, 0.0045, 0.001], 0.0072, DARK, 8)
            line_on(bm, col, flip([(0.018, -0.0575), (0.032, -0.049), (0.039, -0.040)]), [0.001, 0.0035, 0.001], 0.0065, LINE, 8)
            # a small worried, gentle brow
            line_on(bm, col, flip([(-0.030, 0.088), (-0.010, 0.085), (0.014, 0.073)]), [0.002, 0.0070, 0.002], 0.0075, LINE, 12)

    def mouth(bm, col):
        line_on(bm, col, [(-0.017, 1.2850), (-0.007, 1.2805), (0.006, 1.2805), (0.017, 1.2860)], [0.002, 0.0062, 0.0062, 0.002], 0.004, rgb("#74463e"), 14)

    def open_(bm, col):   # a happy open smile
        decal(bm, col, [(-0.034, 1.300), (-0.018, 1.2965), (0.0, 1.2955), (0.018, 1.2965), (0.034, 1.300), (0.031, 1.281), (0.020, 1.266), (0.0, 1.260), (-0.020, 1.266), (-0.031, 1.281)], 0.004, lambda h: mix(rgb("#cf7f78"), rgb("#7c3f3c"), (h - 0.22) * 2.6))
        line_on(bm, col, [(-0.041, 1.3045), (-0.030, 1.299), (0.0, 1.2955), (0.030, 1.299), (0.041, 1.3045)], [0.002, 0.0055, 0.0050, 0.0055, 0.002], 0.006, rgb("#5d332e"), 18)
    return [o, face_out(part("Plain_Eyes", eyes)), face_out(part("Plain_Mouth", mouth)), face_out(part("Plain_MouthOpen", open_))]


BACK_Q = (0.56, 0.90, 1.10, 1.20, 1.25, 1.28, 1.33, 1.41, 1.51, 1.58, 1.58, 1.48)
BACK_Z = (1.655, 1.605, 1.530, 1.440, 1.350, 1.270, 1.200, 1.140, 1.095, 1.065, 1.045, 1.040)


def q_at(z):   # how far out her hair is at this height
    for i in range(11):
        if BACK_Z[i + 1] <= z:
            return BACK_Q[i + 1] + (BACK_Q[i] - BACK_Q[i + 1]) * (z - BACK_Z[i + 1]) / (BACK_Z[i] - BACK_Z[i + 1])
    return BACK_Q[-1]


def spot(az, z, q=1.0):
    d = toward(az, 90)
    r = q_at(z) * q
    low = smoothstep(1.30, 1.06, z)
    return V((d.x * HR.x * r, d.y * HR.y * r * (1 - 0.10 * low) + 0.030 * low, z))


def pen(bm, col, tree, pts, w=0.0028):
    """A fine line drawn on her hair through these spots (az, height)."""
    P = []
    for p in spline([V((a, z, 0)) for a, z in pts], 24):
        d = toward(p.x, 90)
        hit = tree.ray_cast(V((d.x * 2, d.y * 2, p.y)), V((-d.x, -d.y, 0)))[0]
        if hit:
            P.append(hit + V((d.x, d.y, 0)) * 0.0010)
    if len(P) > 6:
        n = len(P)
        W = [w * (0.25 + 0.75 * math.sin(math.pi * i / (n - 1))) for i in range(n)]
        tube(bm, col, P, W, W, lambda t, q: PEN, lambda p: (p.x, p.y, 0), n - 1, 6)


SOFT = taper(0.45, 0.28, 0.34, 0.95)     # a lock with a long soft point
STRAND = taper(0.5, 0.30, 0.42, 0.85)


def strand(bm, col, P, w, th, deep=0.55, W=SOFT, n=36, wave=0.0, ph=0.0, out=None):
    tube(bm, col, P, [w * q for q in W], [th * q for q in W], lambda t, s: hair_color(t, s, deep), out or hair_out, n, 16, wave=wave, ph=ph)


def flick(bm, col, az, z0, z1, out, w, ph=0.0, lift=0.045, sway=False):
    """A wavy lock down the outside of her hair, its end curling out and a bit back."""
    d = toward(az, 90)
    if abs(d.x) < 0.75:
        g = (-1 if az < 180 else 1) * (-1 if sway else 1)   # (which way its tip hooks)
        h = z0 - z1
        P = [spot(az, z0 + 0.03, 0.84), spot(az + g * 5, z0 - h * 0.30, 1.005), spot(az - g * 1, z0 - h * 0.58, 1.02), spot(az - g * 3, z0 - h * 0.84, 1.03), spot(az + g * 4, z1, 1.05), spot(az + g * 10, z1 + 0.012, 1.06)]
        return strand(bm, col, P, w * 1.15, w * 0.66, 0.62, SOFT, 40)
    way = (1 if d.x > 0 else -1) * (-1 if sway else 1)
    t = smoothstep(0.45, 0.85, abs(d.x))
    side = (V((d.x, d.y, 0)).normalized() * (0.45 + 0.55 * t) + V((0, 0.90, 0)) * t + V((way * 1.1, 0, 0)) * (1 - t)).normalized()
    h = z0 - z1
    a = az + (8 if az < 180 else -8)
    P = [spot(az, z0 + 0.03, 0.84), spot(az, z0 - h * 0.35, 1.02), spot(a, z0 - h * 0.72, 0.99), spot(a, z1 + 0.012, 1.04) + side * out * 0.35,
         spot(a, z1, 1.04) + side * out * 0.78 + V((0, 0, lift * 0.25)), spot(a, z1, 1.04) + side * out + V((0, 0, lift))]
    strand(bm, col, P, w, w * 0.62, 0.45, SOFT, 40, 0.012, ph)


def hair():
    def cap(bm, col):
        edge = lambda az: 54 + 72 * smoothstep(42, 92, abs((az + 180) % 360 - 180))
        grid(bm, col, lambda u, v: lay(u * 360, edge(u * 360) * min(1, v / 0.88), 0.115 if v < 0.88 else 0.115 - 0.13 * (v - 0.88) / 0.12), 56, 18, lambda u, v: HAIR)

    def fringe(bm, col):   # choppy: many soft strands of different lengths, parted near the middle
        for a0, a1, end, w, up in ((-35, -67, 106, 0.062, 0.135), (-29, -56, 92, 0.046, 0.142), (-23, -44, 83, 0.064, 0.150), (-15, -31, 77, 0.046, 0.158), (-10, -17, 82, 0.056, 0.163), (-3, -5, 93, 0.044, 0.172),
                                   (37, 69, 107, 0.062, 0.135), (31, 59, 95, 0.050, 0.142), (25, 48, 81, 0.060, 0.150), (18, 34, 79, 0.044, 0.157), (12, 21, 76, 0.058, 0.162), (5, 8, 87, 0.050, 0.168)):
            strand(bm, col, [lay(a0 * 0.6, 14, 0.07), lay(a0, 40, up - 0.01), lay(a0 + (a1 - a0) * 0.62, 66, up + 0.015), lay(a1, end, up - 0.02)], w, 0.032, 0.8, STRAND)

    def sides(bm, col):   # by her cheeks, ending above her sleeves
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            k = 0.012 * s
            strand(bm, col, [X(0.170, -0.10, 1.620), X(0.252, -0.125, 1.52), X(0.286, -0.125, 1.40), X(0.276, -0.145, 1.30), X(0.246, -0.172, 1.222 + k)], 0.056, 0.042, 0.5, STRAND)
            strand(bm, col, [X(0.190, -0.06, 1.610), X(0.276, -0.075, 1.50), X(0.312, -0.080, 1.37), X(0.314, -0.095, 1.26), X(0.296, -0.115, 1.190), X(0.330, -0.105, 1.146 - k)], 0.064, 0.048, 0.5, SOFT, 40, 0.010, 1.0)
            strand(bm, col, [X(0.240, -0.02, 1.52), X(0.312, -0.030, 1.38), X(0.338, -0.030, 1.26), X(0.352, -0.012, 1.19), X(0.392, 0.045, 1.150 + k), X(0.438, 0.105, 1.172 + k)], 0.060, 0.046, 0.5, SOFT, 40, 0.010, 2.0)

    def back(bm, col, stream):
        L, n = 9, 180
        def f(u, v, k):
            lean = 0.030 * math.sin(math.tau * (v * 1.5 + 0.1)) * smoothstep(0.22, 0.6, v)   # (its waves)
            x = (u + lean) * L
            p = abs(math.sin(math.pi * x)) ** 0.6
            z = smooth(BACK_Z, v)
            a0 = 64 + 26 * smoothstep(0.35, 0.75, v)   # (lower down it stays behind her arms)
            az = a0 + (360 - 2 * a0) * u
            q = smooth(BACK_Q, v) * (1 + 0.11 * (p - 0.75) * smoothstep(0.10, 0.55, v)) * k
            return spot(az, z, q / q_at(z)) + V((0, 0, (0.085 * smoothstep(0.14, 0.0, min(u, 1 - u)) - 0.040 * p) * smoothstep(0.55, 1.0, v)))
        def c(u, v):
            p = abs(math.sin(math.pi * (u + 0.030 * math.sin(math.tau * (v * 1.5 + 0.1)) * smoothstep(0.22, 0.6, v)) * L))
            return mix(HAIR, SHADE, max(0.75 * smoothstep(0.45, 1.0, v), 1.0 * smoothstep(0.28, 0.0, p) * smoothstep(0.15, 0.5, v)))
        a = grid(bm, col, lambda u, v: f(u, v, 1.0), n, 30, c, loop=False)
        b = grid(bm, col, lambda u, v: f(u, v, 0.84), n, 30, lambda u, v: INNER, loop=False)
        for i in range(n):
            bm.faces.new((a[-1][i], b[-1][i], b[-1][i + 1], a[-1][i + 1]))
        for j in range(30):
            bm.faces.new((a[j][0], b[j][0], b[j + 1][0], a[j + 1][0]))
            bm.faces.new((a[j][-1], a[j + 1][-1], b[j + 1][-1], b[j][-1]))
        for az, z0, z1, out, w, ph in ((92, 1.44, 1.225, 0.125, 0.056, 0.3), (106, 1.38, 1.110, 0.145, 0.068, 1.2), (122, 1.34, 1.015, 0.145, 0.074, 2.2),
                                       (138, 1.34, 1.040, 0, 0.072, 0), (153, 1.36, 0.985, 0, 0.074, 0), (170, 1.33, 1.030, 0, 0.070, 0),
                                       (268, 1.43, 1.205, 0.130, 0.056, 0.9), (254, 1.37, 1.095, 0.145, 0.068, 2.0), (238, 1.34, 1.005, 0.145, 0.074, 2.9),
                                       (221, 1.35, 1.030, 0, 0.072, 0), (205, 1.33, 0.975, 0, 0.074, 0), (188, 1.36, 1.000, 0, 0.072, 0)):
            flick(bm, col, az, z0, z1, out, w, ph)
        if stream:
            blow(bm)

    def blow(bm):   # blown back as she walks, more toward the ends, in a long wave
        for v in bm.verts:
            more = max(0.0, abs(v.co.x) - HR.x * q_at(v.co.z) * 1.05) * smoothstep(1.42, 1.30, v.co.z)   # (the curls at her sides swing back too)
            v.co += V((-0.80 * more * (1 if v.co.x > 0 else -1), 0.75 * more, 0))
            t = smoothstep(1.46, 1.02, v.co.z) * smoothstep(-0.06, 0.14, v.co.y)
            v.co += V((0, 0.130 * t + 0.030 * math.sin(v.co.z * 30) * t, 0.050 * t * smoothstep(0.02, 0.30, v.co.y)))

    def backlines(bm, col, stream):
        from mathutils.bvhtree import BVHTree
        o = bmesh.new()
        back(o, o.verts.layers.float_color.new("Col"), 0)
        tree = BVHTree.FromBMesh(o)
        for pts in ([(176, 1.60), (172, 1.48), (178, 1.34), (172, 1.20), (176, 1.10)], [(150, 1.55), (147, 1.42), (152, 1.30), (146, 1.18)], [(203, 1.57), (207, 1.44), (201, 1.32), (207, 1.21), (203, 1.12)],
                    [(232, 1.50), (236, 1.40), (230, 1.28), (235, 1.17)], [(125, 1.50), (121, 1.38), (126, 1.27), (121, 1.17)], [(190, 1.36), (194, 1.25), (188, 1.14), (192, 1.07)], [(160, 1.32), (164, 1.21), (158, 1.10)], [(218, 1.30), (214, 1.19), (219, 1.09)]):
            pen(bm, col, tree, pts, 0.0036)
        o.free()
        if stream:
            blow(bm)

    def curl(bm, col):   # the tuft on top, a thin ring of a curl
        P = [(-0.006, -0.01, 1.650), (-0.016, -0.02, 1.705), (-0.056, -0.03, 1.745), (-0.060, -0.035, 1.795), (-0.014, -0.035, 1.824), (0.034, -0.035, 1.806), (0.046, -0.035, 1.768)]
        W = [0.007 + 0.0105 * math.sin(math.pi * min(1, (i / 40) ** 0.9)) for i in range(40)] + [0.002]
        tube(bm, col, P, W, [w * 0.75 for w in W], lambda t, s: hair_color(t, s, 0.9), lambda p: (0, -1, 0), 44, 16)
    made = [part("Hair", lambda bm, col: (cap(bm, col), fringe(bm, col))), part("HairSides", sides)]
    def lines(bm, col):   # between the strands of her fringe
        from mathutils.bvhtree import BVHTree
        tree = BVHTree.FromObject(made[0], bpy.context.evaluated_depsgraph_get())
        for pts in ([(-9, 1.600), (-13, 1.545), (-15, 1.490)], [(3, 1.610), (4, 1.560), (1, 1.500)], [(13, 1.590), (18, 1.540), (20, 1.495)], [(-24, 1.580), (-31, 1.530), (-36, 1.475)], [(26, 1.590), (34, 1.530), (38, 1.480)], [(-40, 1.560), (-47, 1.515), (-51, 1.475)], [(41, 1.560), (48, 1.515), (52, 1.475)]):
            pen(bm, col, tree, pts, 0.0024)
    made.append(part("Plain_HairLines", lines))
    made += shine(made[:2], [(-0.150, 1.585, -0.176, 1.545, 0.014), (-0.118, 1.592, -0.136, 1.560, 0.011), (-0.070, 1.600, -0.078, 1.574, 0.010), (0.075, 1.600, 0.086, 1.572, 0.011), (0.122, 1.592, 0.144, 1.552, 0.014), (0.168, 1.575, 0.184, 1.548, 0.010)])
    return made + [keyed("HairBack", back, "Stream", 1), keyed("Plain_BackLines", backlines, "Stream", 1), part("Curl", curl)]


def ears():
    def f(bm, col):
        W = taper(0.45, 0.35, 0.40, 0.80)
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            tube(bm, col, [X(0.285, -0.055, 1.440), X(0.350, -0.075, 1.425), X(0.402, -0.085, 1.375), X(0.424, -0.088, 1.305)], [0.050 * w for w in W], [0.024 * w for w in W],
                 lambda t, q: mix(mix(HAIR, SKIN, 0.55), BLUSH, 0.7 if q > 0.45 and 0.12 < t < 0.85 else 0.0), lambda p: (0.25 * s, -1, 0.30), 32, 18)
    return [part("Ears", f)]


# ---- Her body (already at its real size) ----

PROF = [(0.700, 0.050, 0.048), (0.682, 0.092, 0.080), (0.640, 0.140, 0.116), (0.575, 0.168, 0.146), (0.500, 0.190, 0.172), (0.430, 0.212, 0.196), (0.375, 0.222, 0.204), (0.342, 0.208, 0.188), (0.326, 0.184, 0.164)]


def on_sweater(a, t, off=0.0):
    z, rx, ry = (smooth([p[k] for p in PROF], t) for k in range(3))
    fold = 1 + 0.016 * math.sin(a * 6 + 0.8) * smoothstep(0.55, 0.80, t) * smoothstep(1.0, 0.90, t)
    return V((math.sin(a) * (rx * fold + off), -math.cos(a) * (ry * fold + off), z + off * 0.5))


def torso():
    made = []

    def sweater(bm, col):
        grid(bm, col, lambda u, v: on_sweater(math.tau * u, v), 60, 34, lambda u, v: mix(KNIT, KNIT2, 0.35 * smoothstep(0.86, 1.0, v)))
        knit_ring(bm, col, lambda a, r, z: V((math.sin(a) * r, -math.cos(a) * r * 0.868, z)), 0.206, 0.206, 0.345, 0.286, 22)
        tube(bm, col, [V((0, 0, 0.775)), V((0, 0, 0.72)), V((0, 0, 0.66))], [0.052, 0.050, 0.054], [0.050, 0.048, 0.052], lambda t, q: SKIN, lambda p: (0, -1, 0), 6, 18)   # her neck
    made.append(part("Sweater", sweater))

    def collar(bm, col):   # two flat flaps with soft points, lying on the sweater
        for s in (-1, 1):
            n, m = 60, 9
            def f(u, v, off):
                a = s * (math.radians(5) + math.radians(175.5) * u)
                deg = abs(math.degrees(a))
                long = 0.245 + 0.145 * math.exp(-((deg - 27) / 15) ** 2) - 0.10 * smoothstep(13, 5, deg)
                return on_sweater(a, 0.02 + long * v, off)
            a = grid(bm, col, lambda u, v: f(u, v, 0.015 - 0.004 * v), n, m, lambda u, v: rgb("#e2d9cb"), loop=False)
            b = grid(bm, col, lambda u, v: f(u, v, 0.001), n, m, lambda u, v: KNIT2, loop=False)
            for i in range(n):
                bm.faces.new((a[-1][i], a[-1][i + 1], b[-1][i + 1], b[-1][i]))
                bm.faces.new((a[0][i], b[0][i], b[0][i + 1], a[0][i + 1]))
            for j in range(m):
                for e in (0, -1):
                    bm.faces.new((a[j][e], a[j + 1][e], b[j + 1][e], b[j][e]))
    made.append(part("Collar", collar))

    def bow(bm, col):   # a thin ribbon: two small loops and two long tails
        c = on_sweater(0, 0.235, 0.030)
        ink = lambda t, q: mix(RIBBON2, RIBBON, 0.35 + 0.65 * (q > -0.3))
        at = lambda x, z, y=0.0: V((c.x + x, c.y + y - 0.55 * max(0.0, c.z - (c.z + z)), c.z + z))
        for s in (-1, 1):
            tube(bm, col, [at(0, 0), at(s * 0.030, 0.021, -0.004), at(s * 0.058, 0.016, -0.004), at(s * 0.056, -0.008, -0.002), at(s * 0.026, -0.008, 0.0), at(0, -0.002)], [0.0085] * 7, [0.0070] * 7, ink, lambda p: (0, -1, 0.3), 30, 10)
            tube(bm, col, [at(0, 0), at(s * 0.014, -0.045, -0.004), at(s * 0.030, -0.090, -0.004), at(s * 0.032, -0.150, 0.004)], [0.0075, 0.0085, 0.0095, 0.0100], [0.0050] * 4, ink, lambda p: (0, -1, 0.3), 22, 10)
        ball_at(bm, col, c + V((0, -0.006, 0)), 0.0135, RIBBON, 1.0, 12, 8)
    made.append(part("Bow", bow))

    def skirt(bm, col):   # short, in soft pleats, with a ruffled hem
        n = 180
        def f(u, v, k):
            a = math.tau * u
            w = smoothstep(0.1, 1.0, v)
            r = 0.190 + 0.118 * math.sin(v * math.pi / 2) ** 0.9 + 0.0165 * math.sin(a * 15 + 0.5 * math.sin(a * 2)) * w + 0.008 * smoothstep(0.80, 1.0, v)
            return V((math.sin(a) * r * k, -math.cos(a) * r * 0.90 * k, 0.335 - 0.118 * v - 0.009 * math.sin(a * 15 + 1.2) * w))
        a = grid(bm, col, lambda u, v: f(u, v, 1.0), n, 14, lambda u, v: mix(ROSE2, ROSE, 0.55 + 0.75 * (0.5 + 0.5 * math.sin(math.tau * u * 15 + 0.5 * math.sin(math.tau * u * 2)))))
        b = grid(bm, col, lambda u, v: f(u, v, 0.94), n, 14, lambda u, v: ROSE2)
        for i in range(n):
            bm.faces.new((a[-1][i], a[-1][(i + 1) % n], b[-1][(i + 1) % n], b[-1][i]))
    made.append(part("Skirt", skirt))

    def tail(bm, col):   # a woolly little puff
        c = V((0, 0.335, 0.262))
        def f(u, v):
            d = toward(u * 360, 1 + v * 178)
            r = 0.060 * (1 + 0.16 * abs(math.sin(u * math.tau * 2.5 + 2 * v)) * math.sin(v * math.pi) + 0.10 * abs(math.sin(v * math.pi * 3)))
            return c + V((d.x * r, d.y * r, d.z * r * 0.92))
        g = grid(bm, col, f, 50, 24, lambda u, v: mix(HAIR, SKIN, 0.55 * (1 - v)))
        bm.faces.new(g[0])
        bm.faces.new(g[-1])
    made.append(part("Tail", tail))
    return made


def arm(s):
    REST = [V((0.088, 0.002, 0.632)), V((0.196, -0.034, 0.566)), V((0.294, -0.058, 0.460)), V((0.350, -0.072, 0.346))]
    CHIN = [V((0.088, 0.002, 0.632)), V((0.246, -0.070, 0.550)), V((0.250, -0.240, 0.535)), V((0.142, -0.330, 0.660))]

    def f(bm, col, bend, hand=False):
        P = [V((s * p.x, p.y, p.z)) for p in (CHIN if bend else REST)]
        k = 0.90 if bend else 1.0
        if not hand:
            tube(bm, col, P, [0.050, 0.080, 0.104 * k, 0.126 * k, 0.118 * k, 0.062], [0.052, 0.078, 0.100 * k, 0.116 * k, 0.108 * k, 0.058], lambda t, q: mix(KNIT, KNIT2, 0.30 * smoothstep(0.90, 1.0, t)), lambda p: (0.35 * s, -0.5 if bend else -1, 0.8 if bend else 0), 30, 24)
        C = spline(P, 30)
        d = (C[-1] - C[-3]).normalized()
        e1 = V((0, -1, 0))
        e1 = (e1 - d * e1.dot(d)).normalized()
        e2 = d.cross(e1)
        e2 = e2 * s   # (toward her middle, seen from the back of her hand)
        b = P[-1] - d * 0.012
        if not hand:
            return knit_ring(bm, col, lambda a, r, z: b + (e1 * math.cos(a) - e2 * s * math.sin(a)) * r + d * z, 0.064, 0.058, 0.0, 0.040, 12)
        _colored(bm, col, SKIN, lambda: add_ball(bm, b + d * (0.042 if bend else 0.030), d, 0.058 if bend else 0.052, 16, 8, 0.9 if bend else 0.5))
        # chunky little fingers peeking out
        L = 0.034 if bend else 0.056
        for i in range(4):
            o = (i - 1.5)
            root = b + d * (0.066 if bend else 0.036) + e2 * (-o * 0.0240) + e1 * (0.030 if bend else 0.004)
            tip = (d + e2 * (-o * 0.10) + e1 * (0.25 if bend else 0.10)).normalized()
            l = L * (0.96 if i in (0, 3) else 1.0)
            tube(bm, col, [root, root + tip * l * 0.6, root + tip * l], [0.0150, 0.0160, 0.0145, 0.0060], [0.0215, 0.0220, 0.0190, 0.0075], lambda t, q: SKIN, lambda p: e1 + d * 0.01, 8, 10)
        root = b + d * 0.032 + e2 * 0.036 + e1 * 0.014
        tip = (d + e2 * 0.30 + e1 * 0.25).normalized()
        tube(bm, col, [root, root + tip * L * 0.5, root + tip * L * 0.8], [0.013, 0.0135, 0.012, 0.005], [0.013, 0.0135, 0.012, 0.005], lambda t, q: SKIN, lambda p: e1 + d * 0.01, 8, 10)
    return [keyed("Sleeve", f, "Bend", 1), keyed("Hand", lambda bm, col, bend: f(bm, col, bend, True), "Bend", 1)]


def leg(s):
    KNEE, TURN = 0.250, math.radians(78)

    def bent(p):   # the knee: everything under it swings back
        t = smoothstep(KNEE + 0.045, KNEE - 0.045, p.z)
        a = TURN * t
        y, z = p.y - 0.0, p.z - KNEE
        return V((p.x, y * math.cos(a) - z * math.sin(a), KNEE + y * math.sin(a) + z * math.cos(a)))

    def skin(bm, col, bend):
        tube(bm, col, [V((s * LEG_X, 0, 0.440)), V((s * LEG_X, 0, 0.27)), V((s * LEG_X, 0, 0.10))], [0.070, 0.066, 0.057, 0.050], [0.070, 0.066, 0.057, 0.050], lambda t, q: mix(SKIN, BLUSH, 0.25 * math.exp(-((t - 0.52) / 0.10) ** 2) * (q > 0.2)), lambda p: (0, -1, 0), 26, 22)
        if bend:
            for v in bm.verts:
                v.co = bent(v.co)

    def sock(bm, col, bend):   # slouchy leg warmers, flaring over her shoes
        R = (0.063, 0.069, 0.073, 0.076, 0.079, 0.082, 0.085, 0.088, 0.090, 0.083)
        m = 34
        def f(u, v):
            a = math.tau * u
            z = 0.186 - 0.132 * v + 0.005 * math.sin(a * 2 + s) * (1 - v)
            r = smooth(R, v)
            return V((s * LEG_X + math.sin(a) * r, -0.006 - math.cos(a) * r * 0.95, z))
        def c(u, v):
            w = 0.5 + 0.5 * math.cos(math.tau * (v * 3.3 + 0.06 * math.sin(math.tau * u * 2 + s)))
            ribs = 0.35 * (0.5 + 0.5 * math.cos(math.tau * u * 16)) * smoothstep(0.20, 0.10, v)
            return mix(SOCK, SOCK2, max(0.75 * w ** 6 * smoothstep(0.12, 0.25, v), ribs))
        g = grid(bm, col, f, 64, m, c)
        bm.faces.new(g[0])
        bm.faces.new(g[-1])
        if bend:
            for v in bm.verts:
                v.co = bent(v.co)

    def shoe(bm, col, bend):
        c = V((s * (LEG_X + 0.004), -0.040, 0.0))
        def f(u, v):
            a = math.tau * u
            fy = -math.cos(a)
            top = smooth([0.0, 0.002, 0.018, 0.045, 0.068, 0.080, 0.084, 0.085], v)
            out = smooth([0.70, 0.90, 1.02, 1.04, 0.96, 0.78, 0.45, 0.02], v)
            return c + V((math.sin(a) * 0.093 * out, fy * (0.148 if fy < 0 else 0.104) * out, top - 0.034 * max(0.0, -fy) * smoothstep(0.5, 0.9, v)))
        def paint_(u, v):   # open over her foot, between the strap and the toe
            p = f(u, v) - c
            inside = math.hypot(p.x / 0.054, (p.y + 0.108) / 0.046)
            shoe_ = SHOE2 if v < 0.20 else SHOE
            return mix(shoe_, SOCK, smoothstep(1.06, 0.90, inside)) if v > 0.5 else shoe_
        g = grid(bm, col, f, 72, 40, paint_)
        bm.faces.new(g[0])
        tube(bm, col, [c + V((-0.094, -0.022, 0.044)), c + V((-0.066, -0.064, 0.080)), c + V((0, -0.080, 0.092)), c + V((0.066, -0.064, 0.080)), c + V((0.094, -0.022, 0.044))], [0.0125] * 5, [0.0075] * 5, lambda t, q: SHOE, lambda p: V(p) - c, 24, 12)
        ball_at(bm, col, c + V((s * 0.084, -0.040, 0.064)), 0.0115, rgb("#b99a72"), 1.0, 12, 8)
        if bend:
            for v in bm.verts:
                v.co = bent(v.co)
    return [keyed("Shin", skin, "Bend", 1), keyed("Warmer", sock, "Bend", 1), keyed("Shoe", shoe, "Bend", 1)]


def sketch_girl():
    clear_scene()
    top = face() + hair() + horns(1.06, 0.020) + ears()
    for o in top:
        if o.name == "Horns":
            moved(o, lambda p: V((p.x, p.y + 0.010, p.z - 0.022)))
        moved(o, up_there)
    low = torso()
    for o in low:
        moved(o, lambda p: p + V((0, 0, UP)))
    groups = [("Torso", V((0, 0, HIP)), low), ("HeadJ", V((0, 0.02, NECK + 0.02)), top)]
    for s, side in ((1, "L"), (-1, "R")):
        a = arm(s)
        for o in a:
            o.name = o.name.split(".")[0] + side
            moved(o, lambda p: p + V((0, 0, UP)))
        groups.append(("Arm" + side, V((s * 0.110, 0, 0.618 + UP)), a))
        ps = leg(s)
        for o in ps:
            o.name = o.name.split(".")[0] + side
        groups.append(("Leg" + side, V((s * LEG_X, 0, HIP)), ps))
    root = empty("Girl", (0, 0, 0))
    for name, at, ps in groups:
        g = empty(name, at)
        g.parent = root
        for o in ps:
            moved(o, lambda p: p - at)
            o.location = (0, 0, 0)
            o.parent = g
    bpy.context.view_layer.update()
    export(root, "girl_f.glb")


sketch_girl()
