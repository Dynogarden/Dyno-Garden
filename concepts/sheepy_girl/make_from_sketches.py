"""Concept only (not in the game): the sheepy girl measured off the owner's sketch sheet.
  h: the sketches' own proportions (about four heads tall).  g: the same girl rounder: bigger head, shorter legs.
Her hair is one fused piece (fuse), so there are no cracks for stray ink, with its strands shaded into the hollows.
Parts and shape keys as in make_sketch_girl.py, whose helpers it uses; "Hair" has "Stream" (blown back as she walks).
Run: blender -b --factory-startup --python concepts/sheepy_girl/make_from_sketches.py (-- --only=h)
show_from_sketches.gd poses and photographs her."""
import os, sys
_k = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_sketch_girl.py")
_t = open(_k, encoding="utf-8").read()
__file__ = _k
exec(compile(_t[:_t.rindex("\nsketch_girl()")], _k, "exec"))
import numpy as np
from mathutils.kdtree import KDTree

SKIN, BLUSH = rgb("#eddccf"), rgb("#e3a99b")
HAIR, SHADE, SHINE, INNER = rgb("#d9c0ac"), rgb("#bd9f8d"), rgb("#ead8c8"), rgb("#a98b80")
HORN, HORN2, HORN3 = rgb("#65534a"), rgb("#43362f"), rgb("#7c685d")
KNIT, KNIT2 = rgb("#ddd0c0"), rgb("#c9b8a5")
RIBBON, RIBBON2 = rgb("#ede4da"), rgb("#cbbcae")
ROSE, ROSE2 = rgb("#bb9590"), rgb("#936b6b")
SOCK, SOCK2, SHOE, SHOE2 = rgb("#e0d2c0"), rgb("#bfab96"), rgb("#604d43"), rgb("#43352e")
INK = rgb("#241b1c")
HC = V((0, 0.0, 1.278))
HR = V((0.164, 0.148, 0.150))
NECK_Z, HIP_Z, LEG = 1.105, 0.50, 0.088


def fuse(name, build, voxel=0.005, soft=5, paint=None):
    """Everything in build melted into one smooth skin. paint(co, normal, hollow, its old color) -> color."""
    o = part(name, build)
    src = o.data
    kd = KDTree(len(src.vertices))
    cols = [tuple(c.color) for c in src.color_attributes["Col"].data]
    for i, v in enumerate(src.vertices):
        kd.insert(v.co, i)
    kd.balance()
    m = o.modifiers.new("r", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    m = o.modifiers.new("s", "SMOOTH")
    m.factor, m.iterations = 0.5, soft
    new = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    mats = list(src.materials)
    o.data = new
    new.materials.clear()
    for x in mats:
        new.materials.append(x)
    n = len(new.vertices)
    P = np.empty(n * 3); new.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    N = np.empty(n * 3); new.vertices.foreach_get("normal", N); N = N.reshape(-1, 3)
    E = np.empty(len(new.edges) * 2, int); new.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
    deg = np.bincount(E.ravel(), minlength=n).astype(float)[:, None]
    def blur(X, k):
        for _ in range(k):
            S = np.zeros_like(X)
            np.add.at(S, E[:, 0], X[E[:, 1]]); np.add.at(S, E[:, 1], X[E[:, 0]])
            X = 0.5 * X + 0.5 * S / np.maximum(deg, 1)
        return X
    hollow = ((blur(P.copy(), 14) - P) * N).sum(1) / voxel      # (how deep in a groove)
    for a in list(new.color_attributes):
        new.color_attributes.remove(a)
    c = new.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i in range(n):
        p = V(P[i])
        c.data[i].color = tuple(paint(p, V(N[i]), float(hollow[i]), cols[kd.find(p)[1]][:3])) + (1.0,)
    for f in new.polygons:
        f.use_smooth = True
    print(name, n, "points")
    return o


# ---- Her head ----

def face():
    from mathutils.bvhtree import BVHTree
    def skin(d):   # wide soft cheeks, a low round chin
        x = HR.x * (1 + 0.06 * math.exp(-((d.z + 0.45) / 0.34) ** 2))
        return HC + V((d.x * x, d.y * HR.y, d.z * HR.z))
    o = part("Head", lambda bm, col: grid(bm, col, lambda u, v: skin(toward(u * 360, 0.5 + v * 179)), 64, 40, lambda u, v: SKIN))
    HEAD_TREE[0] = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
    N = []
    for v in o.data.vertices:
        d = (v.co - HC).normalized()
        N.append(v.normal.lerp(V((0, -0.75, 0.66)), 0.9 * smoothstep(0.05, 0.55, -d.y)).normalized())
    o.data.normals_split_custom_set_from_vertices(N)
    ex, ez = 0.068, 1.238

    def eyes(bm, col):
        for s in (-1, 1):
            flip = lambda pts: [(s * (ex + x), ez + z) for x, z in pts]
            decal(bm, col, oval(s * 0.098, 1.186, 0.021, 0.0105), 0.0015, lambda h: mix(SKIN, BLUSH, 0.32))
            # tall, plain and dark: a soft-cornered block, no glint
            decal(bm, col, flip(oval(0.0, 0.0, 0.0172, 0.0375, 3.2)), 0.0030, lambda h: mix(rgb("#3a2f30"), rgb("#1b1517"), h * 2.5))
            # the lid: one brush stroke, wider than the eye, drooping at its outer end
            line_on(bm, col, flip([(-0.026, 0.028), (-0.014, 0.0385), (0.004, 0.0420), (0.022, 0.0360), (0.036, 0.0215), (0.0425, 0.006)]), [0.0015, 0.0060, 0.0085, 0.0080, 0.0060, 0.001], 0.0042, INK, 24)
            line_on(bm, col, flip([(0.027, 0.0310), (0.038, 0.0300), (0.046, 0.0330)]), [0.0055, 0.0035, 0.0008], 0.0044, INK, 8)
            # a small worried brow
            line_on(bm, col, flip([(-0.026, 0.076), (-0.012, 0.0765), (0.006, 0.066)]), [0.001, 0.0050, 0.001], 0.0050, LINE, 12)

    mouths = {"Neutral": ([(-0.0130, 1.1660), (0.0, 1.1664), (0.0130, 1.1660)], [0.0012, 0.0030, 0.0012]),
              "Smile": ([(-0.0190, 1.1715), (-0.008, 1.1660), (0.006, 1.1660), (0.0180, 1.1720)], [0.001, 0.0045, 0.0045, 0.001]),
              "Small": ([(-0.0085, 1.1625), (0.0, 1.1665), (0.0085, 1.1625)], [0.001, 0.0045, 0.001])}
    made = [o, face_out(part("Plain_Eyes", eyes))]
    for n, (pts, w) in mouths.items():
        made.append(face_out(part("Plain_Mouth" + n, lambda bm, col: line_on(bm, col, pts, w, 0.0030, rgb("#6f4640"), 12))))

    def open_(bm, col):
        decal(bm, col, [(-0.0230, 1.1790), (-0.012, 1.1765), (0.0, 1.1758), (0.012, 1.1765), (0.0230, 1.1790), (0.0205, 1.1660), (0.0125, 1.1560), (0.0, 1.1525), (-0.0125, 1.1560), (-0.0205, 1.1660)], 0.0028, lambda h: mix(rgb("#dd8f86"), rgb("#8b4743"), (h - 0.28) * 3.0))
        line_on(bm, col, [(-0.0275, 1.1820), (-0.019, 1.1780), (0.0, 1.1757), (0.019, 1.1780), (0.0275, 1.1820)], [0.001, 0.0040, 0.0034, 0.0040, 0.001], 0.0038, rgb("#5d332e"), 18)
    return made + [face_out(part("Plain_MouthOpen", open_))]


B_Z = (1.470, 1.400, 1.300, 1.200, 1.100, 1.000, 0.920, 0.850)     # the mass behind: how wide and deep, going down
B_X = (0.120, 0.190, 0.230, 0.276, 0.322, 0.342, 0.326, 0.272)
B_Y = (0.105, 0.172, 0.192, 0.205, 0.214, 0.214, 0.200, 0.170)


def at_z(vals, z):
    for i in range(len(B_Z) - 1):
        if z >= B_Z[i + 1] or i == len(B_Z) - 2:
            t = max(0.0, min(1.0, (B_Z[i] - z) / (B_Z[i] - B_Z[i + 1])))
            return vals[i] + (vals[i + 1] - vals[i]) * t


def hb(az, z, q=1.0):
    a = math.radians(az)
    low = smoothstep(1.16, 1.00, z)
    return V((math.sin(a) * at_z(B_X, z) * q, 0.025 + 0.045 * low - math.cos(a) * at_z(B_Y, z) * q, z))


def hair():
    LOCK = taper(0.55, 0.25, 0.42, 0.80)
    WISP = taper(0.55, 0.22, 0.30, 1.00)

    def lk(bm, col, P, w, th, W=LOCK, n=34, c=HAIR):
        tube(bm, col, P, [w * q for q in W], [th * q for q in W], lambda t, s: c, hair_out, n, 14)

    def build(bm, col):
        # the cap: a thick shell, cut away over her face
        edge = lambda az: 58 + 66 * smoothstep(40, 88, abs((az + 180) % 360 - 180))
        n, m = 60, 22
        top = lambda u, v: lay(u * 360, max(0.3, edge(u * 360) * v), 0.235 - 0.03 * v + 0.105 * math.cos(math.radians(min(90, edge(u * 360) * v * 1.25))) ** 2)
        under = lambda u, v: lay(u * 360, max(0.3, edge(u * 360) * v), 0.02)
        a = grid(bm, col, top, n, m, lambda u, v: HAIR)
        b = grid(bm, col, under, n, m, lambda u, v: INNER)
        bm.faces.new(a[0]); bm.faces.new(b[0])
        for i in range(n):
            bm.faces.new((a[-1][i], a[-1][(i + 1) % n], b[-1][(i + 1) % n], b[-1][i]))
        # the fringe: a middle clump reaching between her eyes, parted over each eye
        for az, pol, w in (((-3, -8, -11, -11), 96, 0.034), ((0, 1, 2, 2), 101, 0.030), ((3, 9, 13, 12), 97, 0.034)):
            lk(bm, col, [lay(az[0], 10, 0.22), lay(az[1], 38, 0.262), lay(az[2], 68, 0.235), lay(az[3], pol, 0.13)], w, 0.022)
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            Y = lambda az, pol, up: lay(s * az, pol, up)
            lk(bm, col, [Y(8, 12, 0.22), Y(22, 36, 0.270), Y(42, 60, 0.245), Y(60, 84, 0.16), Y(66, 104, 0.12)], 0.036, 0.024, WISP)
            # the long locks by her cheeks, clumped, each ending at its own height
            lk(bm, col, [Y(14, 14, 0.23), Y(36, 38, 0.270), Y(58, 62, 0.24), X(0.154, -0.066, 1.215), X(0.158, -0.076, 1.140), X(0.140, -0.096, 1.085), X(0.116, -0.112, 1.066)], 0.040, 0.032)
            lk(bm, col, [Y(24, 16, 0.23), Y(54, 42, 0.262), X(0.184, -0.045, 1.290), X(0.178, -0.050, 1.180), X(0.190, -0.062, 1.095), X(0.168, -0.084, 1.035), X(0.140, -0.098, 1.022)], 0.044, 0.034)
            lk(bm, col, [Y(44, 24, 0.23), Y(70, 50, 0.255), X(0.190, -0.018, 1.270), X(0.186, -0.024, 1.160), X(0.206, -0.034, 1.090), X(0.212, -0.044, 1.050), X(0.236, -0.050, 1.040)], 0.036, 0.032)
            lk(bm, col, [Y(64, 56, 0.20), X(0.212, -0.010, 1.330), X(0.224, -0.008, 1.285), X(0.252, -0.006, 1.262), X(0.284, -0.004, 1.274)], 0.027, 0.020, WISP)   # the flick under her horn
        # behind: one mass of long wavy strands, scalloped along its hem
        L, n, m = 8, 240, 64
        A = lambda z: 74 + 30 * smoothstep(1.34, 1.02, z)
        def strand_(u, v):   # where across its strand this is (-0.5 … 0.5), and which one
            x = u * L + 0.34 * math.sin(math.tau * (v * 1.55 + 0.05)) * smoothstep(0.02, 0.30, v)
            i = math.floor(x)
            return x - i - 0.5, i
        def outer(u, v):
            d, i = strand_(u, v)
            p_ = max(0.0, 1 - (2 * abs(d)) ** 2.2)
            wave_ = math.sin(math.tau * (v * 2.3 + 0.37 * i + 0.25 * d))
            hem = 0.868 + 0.105 * (2 * abs(d + 0.14 * (1 if i % 2 else -1))) ** 1.05 + 0.018 * math.sin(i * 2.4)
            z = 1.452 - (1.452 - hem) * v
            a0 = A(z)
            k = smoothstep(0.05, 0.35, v)
            return hb(a0 + (360 - 2 * a0) * u, z, (0.72 + 0.23 * smoothstep(0.0, 0.16, v)) + k * (0.085 * (p_ - 0.6) + 0.040 * wave_ * p_) - 0.16 * smoothstep(0.84, 1.0, v))
        def inner(u, v):
            z = 1.452 - (1.452 - 0.965) * v
            a0 = A(z) + 2
            return hb(a0 + (360 - 2 * a0) * u, z, 0.52 + 0.12 * smoothstep(0.0, 0.16, v))
        a = grid(bm, col, outer, n, m, lambda u, v: HAIR, loop=False)
        b = grid(bm, col, inner, n, m, lambda u, v: INNER, loop=False)
        for i in range(n):
            bm.faces.new((a[-1][i], b[-1][i], b[-1][i + 1], a[-1][i + 1]))
            bm.faces.new((a[0][i], a[0][i + 1], b[0][i + 1], b[0][i]))
        for j in range(m):
            bm.faces.new((a[j][0], b[j][0], b[j + 1][0], a[j + 1][0]))
            bm.faces.new((a[j][-1], a[j + 1][-1], b[j + 1][-1], b[j][-1]))
        # curls that leave the mass and turn out and up, ending in a point
        HOOK = taper(0.35, 0.40, 0.45, 1.05)
        for s in (-1, 1):
            for az, z0, z1, w, out, up, g in ((88, 1.345, 1.185, 0.040, 0.070, 0.040, 0), (96, 1.255, 1.070, 0.050, 0.078, 0.044, 0), (104, 1.145, 0.965, 0.054, 0.066, 0.040, 0), (112, 1.035, 0.895, 0.050, 0.040, 0.030, 0),
                                              (122, 1.180, 0.985, 0.052, 0.050, 0.030, -4), (140, 1.080, 0.885, 0.054, 0.042, 0.026, 6), (163, 1.060, 0.868, 0.052, 0.040, 0.022, -6)):
                h = z0 - z1
                d = V((s * math.sin(math.radians(az)), -math.cos(math.radians(az)), 0))
                p = lambda da, t, q: hb(s * (az + da), z0 - h * t, q)
                end = hb(s * (az + g), z1, 1.00)
                lk(bm, col, [p(0, 0.0, 0.88), p(2, 0.35, 0.985), p(-1 + g * 0.3, 0.75, 0.995), end + d * out * 0.30, end + d * out * 0.78 + V((0, 0, up * 0.25)), end + d * out * 1.05 + V((0, 0, up))], w, w * 0.62, HOOK, 40)

    def paint(p, n, hollow, old):
        inside = smoothstep(0.02, -0.35, n.dot(V((p.x, (p.y - 0.03) * 1.2, 0)).normalized())) if p.z < 1.20 else 0.0
        c = mix(HAIR, SHADE, 0.55 * smoothstep(1.16, 0.88, p.z) * smoothstep(-0.02, 0.06, p.y))
        c = mix(c, SHADE, smoothstep(0.10, 0.55, hollow))
        c = mix(c, LINE, 0.55 * smoothstep(0.62, 1.10, hollow))
        c = mix(c, SHINE, 0.9 * smoothstep(0.10, 0.45, -hollow) * smoothstep(1.16, 1.40, p.z))
        if p.y < 0.02:   # a soft broken band of light round her fringe
            az = math.degrees(math.atan2(p.x, -p.y + 0.02))
            c = mix(c, rgb("#f0e3d6"), 0.85 * math.exp(-((p.z - 1.412 + 0.010 * math.sin(az * 0.5)) / 0.0085) ** 2) * smoothstep(0.1, 0.6, math.sin(math.radians(az * 21))) * smoothstep(72, 55, abs(az)))
        return mix(c, INNER, max(inside, 0.9 if old == INNER else 0.0) * smoothstep(1.24, 1.16, p.z))
    o = fuse("Hair", build, 0.0048, 4, paint)
    o.shape_key_add(name="Basis")
    k = o.shape_key_add(name="Stream")
    for d in k.data:   # blown back as she walks, lifting, in one long wave
        x, y, z = d.co
        t = smoothstep(1.37, 0.98, z) * smoothstep(-0.02, 0.12, y)
        f = smoothstep(1.22, 1.04, z) * (1 - smoothstep(-0.02, 0.12, y))
        far = smoothstep(0.02, 0.26, y)
        q = math.hypot(x / max(0.01, at_z(B_X, z)), (y - 0.025 - 0.045 * smoothstep(1.16, 1.00, z)) / max(0.01, at_z(B_Y, z)))
        wisp = t * max(0.0, q - 1.06)
        d.co = V((0, 0.55 * wisp, 0.25 * wisp)) + V((x * (1 - 0.26 * t), y + (0.170 - 0.030 * smoothstep(1.02, 0.88, z)) * t * (0.45 + 0.55 * far) + 0.022 * f, z + t * (0.045 * far + 0.020 * math.sin(y * 24))))

    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())

    def strokes(bm, col):
        for s in (-1, 1):
            for pts, w in (([(0.006, 1.478), (0.020, 1.455), (0.045, 1.418)], 0.0030), ([(0.030, 1.440), (0.058, 1.395), (0.068, 1.355)], 0.0034), ([(0.100, 1.425), (0.128, 1.370), (0.142, 1.310)], 0.0028),
                           ([(0.145, 1.235), (0.154, 1.180), (0.150, 1.125)], 0.0028), ([(0.172, 1.290), (0.176, 1.225), (0.184, 1.160)], 0.0026), ([(-0.004 if s > 0 else 0.012, 1.400), (0.004, 1.350), (0.006, 1.305)], 0.0026)):
                P = []
                for p in spline([V((s * x, 0, z)) for x, z in pts], 22):
                    hit = tree.ray_cast(V((p.x, -1, p.z)), V((0, 1, 0)))
                    if hit[0] and hit[0].y < 0.02:
                        P.append(hit[0] + hit[1] * 0.0006)
                if len(P) > 8:
                    W = [w * 0.5 * (0.15 + 0.85 * math.sin(math.pi * i / (len(P) - 1))) for i in range(len(P))]
                    tube(bm, col, P, W, W, lambda t, q: PEN, lambda p: (0, -1, 0), len(P) - 1, 6)
    lines = part("Plain_HairLines", strokes)

    def curl(bm, col):   # the tuft: a plump crescent
        P = [(0.004, -0.02, 1.455), (-0.014, -0.02, 1.498), (-0.033, -0.02, 1.540), (-0.022, -0.02, 1.582), (0.012, -0.02, 1.596), (0.036, -0.02, 1.574), (0.033, -0.02, 1.556)]
        W = [0.0075 + 0.0125 * math.sin(math.pi * min(1, (i / 40) ** 1.05)) ** 1.2 for i in range(41)]
        W = [w * (1 if i < 26 else max(0.03, 1 - ((i - 26) / 14) ** 1.6)) for i, w in enumerate(W)]
        tube(bm, col, P, W, [w * 0.75 for w in W], lambda t, s: mix(HAIR, SHADE, 0.5 if s < -0.4 else 0), lambda p: (0, -1, 0), 44, 16)
    return [o, lines, part("Curl", curl)]


def horns():
    def f(bm, col):
        for s in (-1, 1):
            C = V((s * 0.214, 0.022, 1.394))
            n_ = V((s * 0.72, -0.68, 0.08)).normalized()                     # (they curl round this)
            b_ = V((0, 0, 1)) - n_ * n_.z; b_.normalize()
            f_ = b_.cross(n_) * (1 if s > 0 else -1)
            if f_.y > 0:
                f_ = -f_
            N = 72
            P = []
            for i in range(N + 1):
                t = i / N
                a = math.radians(66 + 322 * t)                               # up, back, down, round under, and up in front
                r = 0.063 + 0.003 * t
                P.append(C + (f_ * math.cos(a) + b_ * math.sin(a)) * r + n_ * (0.045 * t - 0.030))
            rings = []
            for i, p in enumerate(P):
                t = i / N
                d = (P[min(i + 1, N)] - P[max(i - 1, 0)]).normalized()
                o = (n_ - d * n_.dot(d)).normalized()
                q = d.cross(o)
                x = (t * 9) % 1.0
                groove = math.exp(-((x - 0.5) / 0.11) ** 2) if t < 0.86 else 0.0
                w = 0.0470 * (1 - 0.50 * t ** 1.3) * (1 - 0.055 * groove)
                if t > 0.90:
                    w *= math.sqrt(max(0.0, 1 - ((t - 0.90) / 0.10) ** 2)) * 0.97 + 0.03
                ring = []
                for k in range(20):
                    b = math.tau * k / 20
                    v = bm.verts.new(p + (o * math.cos(b) + q * math.sin(b)) * w)
                    v[col] = mix(mix(HORN, HORN3, 0.5 * max(0.0, math.cos(b))), HORN2, groove * 0.85) + (1.0,)
                    ring.append(v)
                rings.append(ring)
            for a, b in zip(rings, rings[1:]):
                for k in range(20):
                    bm.faces.new((a[k], a[(k + 1) % 20], b[(k + 1) % 20], b[k]))
            bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    return [part("Horns", f)]


def ears():
    def f(bm, col):
        W = taper(0.75, 0.25, 0.30, 0.95)
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            tube(bm, col, [X(0.180, -0.040, 1.238), X(0.222, -0.050, 1.234), X(0.256, -0.050, 1.216), X(0.290, -0.040, 1.194)], [0.031 * w for w in W], [0.015 * w for w in W],
                 lambda t, q: mix(SKIN, BLUSH, 0.40 if q > 0.55 and 0.15 < t < 0.80 else 0.0), lambda p: (0.25 * s, -1, 0.10), 30, 18)
    return [part("Ears", f)]


# ---- Her clothes ----

PROF = [(1.112, 0.046, 0.044), (1.094, 0.082, 0.066), (1.060, 0.116, 0.088), (1.000, 0.140, 0.108), (0.920, 0.160, 0.126), (0.830, 0.180, 0.142), (0.750, 0.196, 0.154), (0.695, 0.204, 0.160), (0.664, 0.192, 0.150), (0.648, 0.170, 0.132)]


def on_sweater(a, t, off=0.0):
    z, rx, ry = (smooth([p[k] for p in PROF], t) for k in range(3))
    fold = 1 + 0.018 * math.sin(a * 5 + 0.8) * smoothstep(0.50, 0.80, t) * smoothstep(1.0, 0.88, t)
    return V((math.sin(a) * (rx * fold + off), -math.cos(a) * (ry * fold + off), z + off * 0.5))


def rib(bm, col, at, r0, r1, z0, z1, ribs):
    knit_ring(bm, col, at, r0, r1, z0, z1, ribs)


def torso():
    made = []

    def sweater(bm, col):
        grid(bm, col, lambda u, v: on_sweater(math.tau * u, v), 64, 40, lambda u, v: mix(KNIT, KNIT2, 0.45 * smoothstep(0.84, 1.0, v)))
        rib(bm, col, lambda a, r, z: V((math.sin(a) * r, -math.cos(a) * r * 0.80, z)), 0.190, 0.196, 0.662, 0.612, 26)
        tube(bm, col, [V((0, 0, 1.16)), V((0, 0, 1.11)), V((0, 0, 1.07))], [0.040, 0.038, 0.042], [0.038, 0.036, 0.040], lambda t, q: mix(SKIN, BLUSH, 0.25), lambda p: (0, -1, 0), 6, 18)
    made.append(part("Sweater", sweater))

    def collar(bm, col):   # two soft flaps with a little frill along their edge
        for s in (-1, 1):
            n, m = 90, 9
            def f(u, v, off):
                a = s * (math.radians(4) + math.radians(176) * u)
                deg = abs(math.degrees(a))
                long = 0.135 + 0.095 * math.exp(-((deg - 34) / 20) ** 2) - 0.07 * smoothstep(13, 4, deg)
                return on_sweater(a, 0.015 + long * v, off + 0.0020 * v * math.sin(u * 62))
            a = grid(bm, col, lambda u, v: f(u, v, 0.019 - 0.002 * v), n, m, lambda u, v: mix(KNIT, RIBBON, 0.6), loop=False)
            b = grid(bm, col, lambda u, v: f(u, v, 0.001), n, m, lambda u, v: KNIT2, loop=False)
            for i in range(n):
                bm.faces.new((a[-1][i], a[-1][i + 1], b[-1][i + 1], b[-1][i]))
                bm.faces.new((a[0][i], b[0][i], b[0][i + 1], a[0][i + 1]))
            for j in range(m):
                for e in (0, -1):
                    bm.faces.new((a[j][e], a[j + 1][e], b[j + 1][e], b[j][e]))
    made.append(part("Collar", collar))

    def bow(bm, col):   # a long thin ribbon: two drooping loops, two tails
        c = V((0, -0.120, 1.040))
        ink = lambda t, q: mix(RIBBON2, RIBBON, 0.4 + 0.6 * (q > -0.3))
        at = lambda x, z, y=0.0: V((c.x + x, c.y + y + 0.34 * min(0.0, z), c.z + z))
        for s in (-1, 1):
            tube(bm, col, [at(0, 0), at(s * 0.026, 0.006, -0.006), at(s * 0.050, -0.014, -0.006), at(s * 0.056, -0.040, -0.004), at(s * 0.036, -0.044, -0.002), at(s * 0.012, -0.018)], [0.0062] * 6, [0.0045] * 6, ink, lambda p: (0, -1, 0.3), 30, 10)
            tube(bm, col, [at(0, 0), at(s * 0.006, -0.040, -0.008), at(s * 0.016, -0.084, -0.008), at(s * 0.024, -0.130, -0.004)], [0.0060, 0.0075, 0.0085, 0.0090], [0.0035] * 4, ink, lambda p: (0, -1, 0.3), 22, 10)
        ball_at(bm, col, c + V((0, -0.006, 0)), 0.0105, RIBBON, 1.0, 12, 8)
    made.append(part("Bow", bow))

    def skirt(bm, col):   # short, in wide flat pleats that swing out at the hem
        PL = 13
        def f(u, v, k):
            x = u * PL
            fr = x - math.floor(x)
            fold = smoothstep(0.0, 0.82, fr) * smoothstep(1.0, 0.86, fr)       # (each panel rises, then tucks under the next)
            a = math.tau * u
            w = smoothstep(0.05, 1.0, v)
            r = 0.176 + 0.084 * v ** 0.85 + 0.020 * (fold - 0.5) * (0.35 + 0.65 * w)
            return V((math.sin(a) * r * k, -math.cos(a) * r * 0.84 * k, 0.640 - 0.150 * v - 0.007 * math.sin(math.tau * fr) * w))
        def c(u, v):
            fr = (u * PL) % 1.0
            return mix(ROSE, ROSE2, max(0.95 * smoothstep(0.86, 0.95, fr), 0.5 * smoothstep(0.10, 0.0, fr), 0.45 * smoothstep(0.25, 0.0, v)))
        n = PL * 16
        a = grid(bm, col, lambda u, v: f(u, v, 1.0), n, 14, c)
        b = grid(bm, col, lambda u, v: f(u, v, 0.95), n, 14, lambda u, v: ROSE2)
        for i in range(n):
            bm.faces.new((a[-1][i], a[-1][(i + 1) % n], b[-1][(i + 1) % n], b[-1][i]))
    made.append(part("Skirt", skirt))

    def tail(bm, col):   # a woolly puff of curls
        c = V((0, 0.222, 0.618))
        for d, r in (((0, 0, 0), 0.036), ((0, 0.026, 0.018), 0.025), ((0.022, 0.012, -0.012), 0.025), ((-0.022, 0.012, -0.010), 0.025), ((0, 0.030, -0.014), 0.023), ((0, -0.006, 0.028), 0.023), ((0.016, -0.004, 0.020), 0.022), ((-0.017, 0.0, 0.020), 0.022), ((0, -0.004, -0.028), 0.022)):
            ball_at(bm, col, c + V(d), r, HAIR, 1.0, 16, 12)
        tube(bm, col, [V((0, 0.13, 0.625)), V((0, 0.17, 0.624)), V((0, 0.21, 0.618))], [0.012] * 3, [0.012] * 3, lambda t, q: HAIR, lambda p: (1, 0, 0), 8, 10)
    made.append(fuse("Tail", tail, 0.004, 2, lambda p, n, h, old: mix(HAIR, SHADE, smoothstep(0.15, 0.7, h))))
    return made


def arm(s):
    REST = [V((0.098, 0.006, 1.030)), V((0.186, -0.006, 0.915)), V((0.268, -0.020, 0.785)), V((0.318, -0.032, 0.655))]
    CHIN = [V((0.098, 0.006, 1.030)), V((0.214, -0.046, 0.935)), V((0.212, -0.170, 0.905)), V((0.082, -0.200, 1.092))]

    def f(bm, col, bend, hand=False):
        P = [V((s * p.x, p.y, p.z)) for p in (CHIN if bend else REST)]
        k = 0.88 if bend else 1.0
        if not hand:
            tube(bm, col, P, [0.046, 0.058, 0.070 * k, 0.086 * k, 0.094 * k, 0.088 * k, 0.050], [0.050, 0.064, 0.072 * k, 0.080 * k, 0.086 * k, 0.080 * k, 0.046], lambda t, q: mix(KNIT, KNIT2, 0.45 * smoothstep(0.88, 1.0, t)), lambda p: (0.35 * s, -0.5 if bend else -1, 0.8 if bend else 0), 36, 26)
        C = spline(P, 30)
        d = (C[-1] - C[-3]).normalized()
        e1 = V((0, -1, 0))
        e1 = (e1 - d * e1.dot(d)).normalized()
        e2 = d.cross(e1) * s
        b = P[-1] - d * 0.012
        if not hand:
            return rib(bm, col, lambda a, r, z: b + (e1 * math.cos(a) * 0.85 - e2 * s * math.sin(a)) * r + d * z, 0.052, 0.054, 0.0, 0.046, 13)
        _colored(bm, col, SKIN, lambda: add_ball(bm, b + d * 0.034, d, 0.036, 16, 8, 0.8))
        for i in range(4):   # small fingertips, all that shows
            o = (i - 1.5)
            root = b + d * 0.048 + e2 * (-o * 0.0165) + e1 * (0.012 if bend else 0.002)
            tip = (d + e2 * (-o * 0.16) + e1 * (0.35 if bend else 0.06)).normalized()
            l = (0.022 if bend else 0.034) * (0.90 if i in (0, 3) else 1.0)
            tube(bm, col, [root, root + tip * l * 0.6, root + tip * l], [0.0088, 0.0090, 0.0080, 0.0030], [0.0115, 0.0115, 0.0100, 0.0040], lambda t, q: SKIN, lambda p: e1 + d * 0.01, 8, 10)
        root = b + d * 0.040 + e2 * 0.027 + e1 * 0.010
        tip = (d + e2 * 0.45 + e1 * 0.25).normalized()
        tube(bm, col, [root, root + tip * 0.014, root + tip * 0.024], [0.0085, 0.0085, 0.0075, 0.003], [0.0085, 0.0085, 0.0075, 0.003], lambda t, q: SKIN, lambda p: e1 + d * 0.01, 8, 10)
    return [keyed("Sleeve", f, "Bend", 1), keyed("Hand", lambda bm, col, bend: f(bm, col, bend, True), "Bend", 1)]


def leg(s, squash):
    """squash: how tall everything above her ankles is, against the sketch's."""
    TURN = math.radians(82)
    low = lambda z: z if z < 0.07 else 0.07 + (z - 0.07) * squash
    KNEE = low(0.315)

    def done(bm, bend):
        for v in bm.verts:
            v.co.z = low(v.co.z)
            if bend:   # everything under her knee swings back
                t = smoothstep(KNEE + 0.045 * squash, KNEE - 0.040 * squash, v.co.z)
                a = TURN * t
                y, z = v.co.y, v.co.z - KNEE
                v.co = V((v.co.x, y * math.cos(a) - z * math.sin(a), KNEE + y * math.sin(a) + z * math.cos(a)))

    def skin(bm, col, bend):
        tube(bm, col, [V((s * LEG, 0, 0.560)), V((s * LEG, 0, 0.33)), V((s * LEG, 0, 0.10))], [0.060, 0.057, 0.051, 0.050, 0.043], [0.060, 0.057, 0.052, 0.050, 0.043], lambda t, q: mix(mix(SKIN, BLUSH, 0.25 * math.exp(-((t - 0.50) / 0.07) ** 2) * max(0.0, q)), rgb("#c9aba0"), 0.6 * smoothstep(0.26, 0.19, t)), lambda p: (0, -1, 0), 34, 24)
        done(bm, bend)

    def sock(bm, col, bend):   # slouchy leg warmers: a ribbed cuff, then loose folds, widest over her shoe
        R = (0.050, 0.064, 0.0645, 0.0625, 0.0660, 0.0700, 0.0720, 0.0760, 0.0790, 0.0740, 0.0560)
        m = 44
        def f(u, v):
            a = math.tau * u
            loose = smoothstep(0.24, 0.45, v)
            z = 0.272 - 0.212 * v + 0.007 * math.sin(a * 2 + s) * loose * (1 - v)
            r = smooth(R, v) * (1 + 0.045 * loose * math.sin(math.tau * (v * 3.2 + 0.10 * math.sin(a + s) + 0.05 * math.sin(a * 2)))) 
            return V((s * LEG + math.sin(a) * r, -0.008 - math.cos(a) * r * 0.97, z))
        def c(u, v):
            a = math.tau * u
            loose = smoothstep(0.24, 0.45, v)
            w = 0.5 - 0.5 * math.sin(math.tau * (v * 3.2 + 0.10 * math.sin(a + s) + 0.05 * math.sin(a * 2)))
            return mix(SOCK, SOCK2, max(0.75 * w ** 5 * loose, 0.40 * (0.5 - 0.5 * math.cos(a * 22)) * (1 - loose), 0.7 * math.exp(-((v - 0.25) / 0.025) ** 2)))
        g = grid(bm, col, f, 88, m, c)
        bm.faces.new(g[0]); bm.faces.new(g[-1])
        done(bm, bend)

    def shoe(bm, col, bend):   # round-toed, strapped, with a thin sole
        c = V((s * (LEG + 0.002), -0.034, 0.0))
        def f(u, v):
            a = math.tau * u
            fy = -math.cos(a)
            top = smooth([0.0, 0.001, 0.014, 0.018, 0.038, 0.062, 0.080, 0.088, 0.090], v)
            out = smooth([0.80, 1.00, 1.03, 0.985, 1.02, 0.97, 0.80, 0.46, 0.02], v)
            return c + V((math.sin(a) * 0.071 * out, fy * (0.122 if fy < 0 else 0.092) * out, top - 0.026 * max(0.0, -fy) * smoothstep(0.5, 0.9, v)))
        def paint_(u, v):
            p = f(u, v) - c
            inside = math.hypot(p.x / 0.043, (p.y + 0.072) / 0.030)
            shoe_ = SHOE2 if v < 0.30 else SHOE
            return mix(shoe_, SOCK, smoothstep(1.06, 0.92, inside)) if v > 0.5 else shoe_
        g = grid(bm, col, f, 80, 48, paint_)
        bm.faces.new(g[0])
        tube(bm, col, [c + V((-0.070, -0.008, 0.050)), c + V((-0.050, -0.034, 0.088)), c + V((0, -0.044, 0.100)), c + V((0.050, -0.034, 0.088)), c + V((0.070, -0.008, 0.050))], [0.0100] * 5, [0.0055] * 5, lambda t, q: SHOE, lambda p: V(p) - c, 24, 12)
        ball_at(bm, col, c + V((s * 0.064, -0.022, 0.070)), 0.0070, rgb("#b99a72"), 1.0, 12, 8)
        done(bm, bend)
    return [keyed("Shin", skin, "Bend", 1), keyed("Warmer", sock, "Bend", 1), keyed("Shoe", shoe, "Bend", 1)]


def girl(name, big=1.0, squash=1.0, wide=1.0):
    clear_scene()
    drop = (HIP_Z - 0.07) * (1 - squash)
    neck = V((0, 0, NECK_Z))
    top = face() + hair() + horns() + ears()
    for o in top:
        moved(o, lambda p: neck + (p - neck) * big - V((0, 0, drop)))
    low = torso()
    body = lambda p: V((p.x * wide, p.y * wide, p.z - drop))
    for o in low:
        moved(o, body)
    hip = HIP_Z - drop
    groups = [("Torso", V((0, 0, hip)), low), ("HeadJ", V((0, 0.01, NECK_Z - drop)), top)]
    for s, side in ((1, "L"), (-1, "R")):
        a = arm(s)
        for o in a:
            o.name = o.name.split(".")[0] + side
            moved(o, body)
        groups.append(("Arm" + side, body(V((s * 0.105, 0.005, 1.020))), a))
        ps = leg(s, squash)
        for o in ps:
            o.name = o.name.split(".")[0] + side
            moved(o, lambda p: V((p.x + s * LEG * (wide - 1), p.y, p.z)))
        groups.append(("Leg" + side, V((s * LEG * wide, 0, hip)), ps))
    root = empty("Girl", (0, 0, 0))
    for n, at, ps in groups:
        g = empty(n, at)
        g.parent = root
        for o in ps:
            moved(o, lambda p: p - at)
            o.location = (0, 0, 0)
            o.parent = g
    bpy.context.view_layer.update()
    export(root, "girl_%s.glb" % name)


ALL = {"h": dict(), "g": dict(big=1.30, squash=0.66, wide=1.06)}
_only = [a.split("=")[1] for a in sys.argv if a.startswith("--only=")]
for n, kw in ALL.items():
    if not _only or n in _only[0].split(","):
        girl(n, **kw)
