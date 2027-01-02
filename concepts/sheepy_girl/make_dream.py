"""Concept only (not in the game): the sheepy girl modeled after the owner's dream picture (front, side, back and a pose).
  Big petal locks with hooked tips, soft clay shading with no ink: the shade between things is worked out here
  (Cycles' ambient occlusion) and kept in the points' colors, so the game itself has nothing extra to do.
Measured in the picture's own sizes (1 = the picture's height of 1000 dots; she stands 1.2 tall), then sized by SIZE.
Parts and groups as in make_from_sketches.py, whose helpers it uses. Shape keys: "Bend" and "Knock" on each leg, "Stream" on
her hair (walking), "Look" on her irises (a glance to her left).
Run: blender -b --factory-startup --python concepts/sheepy_girl/make_dream.py
show_dream.gd poses and photographs her."""
import os, sys
_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_from_sketches.py")
_s = open(_f, encoding="utf-8").read()
__file__ = _f
exec(compile(_s[:_s.rindex("\nALL = {")], _f, "exec"))

SIZE = 1.18
CONSOLE = "--console" in sys.argv     # (made the way the dinos are: simple shapes, flat colors; girl_console.glb)
FAST = "--fast" in sys.argv or CONSOLE
SKIN, PEACH, LEGS = rgb("#ffe6d6"), rgb("#f4a68f"), rgb("#fbd3bd")
HAIR, DEEP = rgb("#fbd0b2"), rgb("#c98a72")
HORN, HORN2 = rgb("#846253"), rgb("#573c32")
KNIT, KNIT2 = rgb("#f9e1c9"), rgb("#e0c0a2")
ROSE, ROSE2 = rgb("#d88c87"), rgb("#b5666a")
SOCK, SHOE, SHOE2 = rgb("#f8dfcd"), rgb("#805c4e"), rgb("#5c4036")
LASH = rgb("#2b1c1b")
if CONSOLE:
    SKIN, PEACH, LEGS = rgb("#fddcc8"), rgb("#fb9a8c"), rgb("#fbcbb0")
    HAIR, DEEP = rgb("#ffc9a3"), rgb("#cf8268")
    HORN, HORN2 = rgb("#865c4b"), rgb("#4f3229")
    KNIT, KNIT2 = rgb("#f8dfbf"), rgb("#dbb388")
    ROSE, ROSE2 = rgb("#ec8690"), rgb("#b95b6d")
    SOCK, SHOE, SHOE2 = rgb("#f6e2d2"), rgb("#7f5142"), rgb("#54342b")
BAND, ENDS = rgb("#f8ae85"), rgb("#e9958f")
HC, HR = V((0, 0.0, 0.962)), V((0.151, 0.143, 0.150))     # her head
CC, CR = V((0, 0.020, 0.985)), V((0.205, 0.208, 0.220))   # the cap of hair round it


def Bk(x, z, off=0.0):   # the back of the cap, a little fuller
    q = max(0.0, 1 - (x / 0.205) ** 2 - ((z - CC.z) / 0.222) ** 2)
    return V((x, 0.020 + (0.216 + off) * math.sqrt(q), z))


LOCK, LATER = [0], []     # (which lock is being made; shape keys to add once the shade is worked out)


def lok(bm, col, P, W, T=0.55, n=40, seg=20, c=None, out=None, same=False):
    """A lock: W is its half width along it (evenly spread), T how thick against that (or a list)."""
    tip = 0.0045 if CONSOLE else 0.0010
    w = [max(tip, smooth(W, i / n)) for i in range(n + 1)]
    t = [max(0.0010, smooth(T, i / n)) for i in range(n + 1)] if isinstance(T, (list, tuple)) else [max(0.0010, q * T) for q in w]
    t = [max(tip, q) for q in t]
    c = c or HAIR
    LOCK[0] += 0 if same else 1      # (same: part of the lock before it, no line between them)
    c = (c[0] + LOCK[0] * 1e-4, c[1], c[2])
    tube(bm, col, P, w, t, lambda a, s: (c[0], c[1], c[2] + 1e-3 * a), out or (lambda p: (p.x, p.y - 0.03, max(0.0, p.z - 1.02) * 1.2)), n, seg)


def F(x, z, off=0.0):   # the front of the cap, at this spot of the picture
    r = CR + V((off, off, off))
    q = max(0.0, 1 - ((x - CC.x) / r.x) ** 2 - ((z - CC.z) / r.z) ** 2)
    return V((x, CC.y - r.y * math.sqrt(q), z))


def melt(name, build, voxel, soft, base, deep, groove=0.0, tone=None, calm=None):
    """fuse(), but the seams between its locks stay as soft grooves, drawn a little darker."""
    o = part(name, build)
    src = o.data
    from mathutils.bvhtree import BVHTree
    old = [tuple(c.color)[:3] for c in src.color_attributes["Col"].data]
    faces = [tuple(f.vertices) for f in src.polygons]
    tree = BVHTree.FromPolygons([v.co.copy() for v in src.vertices], faces)
    m = o.modifiers.new("r", "REMESH"); m.mode, m.voxel_size = "VOXEL", voxel
    m = o.modifiers.new("s", "SMOOTH"); m.factor, m.iterations = 0.5, soft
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
    deg = np.maximum(np.bincount(E.ravel(), minlength=n), 1)
    def blur(x, k):
        for _ in range(k):
            x = 0.5 * x + 0.5 * (np.bincount(E[:, 0], x[E[:, 1]], n) + np.bincount(E[:, 1], x[E[:, 0]], n)) / deg
        return x
    near = np.array([faces[tree.find_nearest(V(q))[2]][0] for q in P])
    C = np.array(old)[near]
    isdeep = np.abs(C[:, 1] - deep[1]) < 1e-4
    who = np.round((C[:, 0] - base[0]) * 1e4).astype(int)
    if calm:                                                   # (where it should be smooth, much smoother)
        q = calm(P)[:, None]
        for k in (30, 30):
            P += (np.stack([blur(P[:, a], k) for a in range(3)], 1) - P) * q
    hollow = blur(sum((np.stack([blur(P[:, a], 12) for a in range(3)], 1) - P).T * N.T) / voxel, 6)
    seam = np.zeros(n)
    d = (who[E[:, 0]] != who[E[:, 1]]) & ~isdeep[E[:, 0]] & ~isdeep[E[:, 1]]
    seam[E[d].ravel()] = 1.0
    seam *= np.clip((hollow + 0.25) / 0.45, 0, 1)              # (only where two really meet in a dip)
    line = np.clip(blur(seam, 10) * 2.4, 0, 1)
    wide = np.clip(blur(seam, 22) * 3.0, 0, 1)
    fade = tone[0](P) if tone else 1.0
    P -= N * (groove * np.clip(blur(seam, 7) * 2.0, 0, 1) * fade)[:, None]
    new.vertices.foreach_set("co", P.ravel())
    k = np.clip(0.40 * line * fade + 0.24 * wide * fade + (tone[1](P, N) if tone else 0.0), 0, 1)
    far = np.zeros(n)
    if tone:                                                   # the ends of her long locks, deeper
        st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
        far = blur(np.where(isdeep, 0.0, (C[:, 2] - base[2]) * 1e3), 10)
        far = np.clip(far * st(0.94, 0.80, P[:, 2]) * st(0.02, 0.10, P[:, 1]) + 0.55 * st(0.74, 0.54, P[:, 2]), 0, 1)
        if not CONSOLE:
            k = np.clip(k + 0.34 * st(0.45, 1.0, far), 0, 1)
    k = np.where(isdeep, np.maximum(k, 0.85), k)[:, None]
    col = np.ones((n, 4), np.float32)
    under = np.array(base)[None, :] * np.ones((n, 1))
    if tone and CONSOLE:
        k = k * np.where(isdeep, 1.0, 0.75)[:, None]
    if tone and CONSOLE:                                       # (as on the dinos: a soft band of richer color, then the accent color at the tips)
        b, e = st(0.30, 0.62, far)[:, None], st(0.58, 1.0, far)[:, None]
        under = under * (1 - b) + np.array(BAND) * b
        under = under * (1 - e) + np.array(ENDS) * e
    col[:, :3] = under * (1 - k) + np.array(deep) * k
    for a in list(new.color_attributes):
        new.color_attributes.remove(a)
    new.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", col.ravel())
    for f in new.polygons:
        f.use_smooth = True
    new.update()
    print(name, n, "points")
    return o


# ---- Her head ----

# Her profile, traced from the owner's picture (height, how far forward): a flat little jaw, a round chin and muzzle,
# a tiny nose just under her eyes, a soft dip above it and her forehead up against her fringe.
SIDE = [(0.8119, 0.0), (0.8125, 0.060), (0.8135, 0.090), (0.8160, 0.1085), (0.8205, 0.1210), (0.8270, 0.1315), (0.8350, 0.1395), (0.8450, 0.1448), (0.8560, 0.1462),
        (0.8660, 0.1442), (0.8770, 0.1395), (0.8880, 0.1362), (0.8980, 0.1366), (0.9150, 0.1395), (0.9350, 0.1440), (0.9600, 0.1465), (1.0000, 0.1440), (1.0500, 0.1200), (1.1120, 0.0)]


def side(z):
    Z, Y = [a for a, _ in SIDE], [b for _, b in SIDE]
    if not Z[0] < z < Z[-1]:
        return 0.0
    i = max(j for j in range(len(Z)) if Z[j] <= z)
    M = [(Y[min(j + 1, len(Y) - 1)] - Y[max(j - 1, 0)]) / (Z[min(j + 1, len(Y) - 1)] - Z[max(j - 1, 0)]) for j in (i, i + 1)]
    h, t = Z[i + 1] - Z[i], (z - Z[i]) / (Z[i + 1] - Z[i])
    return (2 * t ** 3 - 3 * t * t + 1) * Y[i] + (t ** 3 - 2 * t * t + t) * h * M[0] + (3 * t * t - 2 * t ** 3) * Y[i + 1] + (t ** 3 - t * t) * h * M[1]


def face():
    from mathutils.bvhtree import BVHTree
    def skin(d):   # full round cheeks, a wide soft jaw, a hint of a nose
        x = HR.x * (1 + 0.035 * math.exp(-((d.z + 0.55) / 0.30) ** 2))
        if -0.999 < d.z < 0:
            x *= (1 - (-d.z) ** 2.5) ** (1 / 2.5) / math.sqrt(1 - d.z * d.z)
        y = HR.y
        if d.y < 0 and -0.999 < d.z < 0:
            y *= (1 - (-d.z) ** 3.1) ** (1 / 3.1) / math.sqrt(1 - d.z * d.z)
        if d.y < 0:
            h = min(0.9995, abs(d.x) / math.hypot(d.x, d.y))
            y *= (1 - h ** 1.75) ** (1 / 1.75) / math.sqrt(1 - h * h)
        p = HC + V((d.x * x, d.y * y, d.z * HR.z))
        if d.y < 0:
            mid = HR.y * math.sqrt(max(1e-9, 1 - d.z * d.z))          # (how far forward she'd be in the middle, at this height…)
            if -0.999 < d.z < 0:
                mid *= (1 - (-d.z) ** 3.1) ** (1 / 3.1) / math.sqrt(1 - d.z * d.z)
            wide = smooth([0.070, 0.066, 0.058, 0.050, 0.060, 0.080, 0.090], min(1, max(0, (p.z - 0.812) / 0.20)))
            w = math.exp(-(p.x / wide) ** 2) * smoothstep(0.0, 0.05, mid)
            p.y += (p.y / max(mid, 1e-4) * side(p.z) - p.y) * w          # (…and how far the picture has her)
            p.y -= 0.0068 * math.exp(-(p.x / 0.019) ** 2 - ((p.z - 0.8655) / 0.0125) ** 2)   # her nose
            p.y += 0.0125 * math.exp(-((abs(p.x) - 0.060) / 0.030) ** 2 - ((p.z - 0.915) / 0.040) ** 2)   # her eyes sit in a little
        return p
    def tint(u, v):
        q = skin(toward(u * 360, 0.5 + v * 179))
        r = math.hypot((abs(q.x) - 0.104) / 0.036, (q.z - 0.866) / 0.021)
        return mix(SKIN, PEACH, 0.55 * smoothstep(1.35, 0.0, r)) if q.y < 0 else SKIN
    o = part("Head", lambda bm, col: grid(bm, col, lambda u, v: skin(toward(u * 360, 0.5 + v * 179)), 220, 150, tint))
    HEAD_TREE[0] = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
    N = []
    for v in o.data.vertices:
        d = (v.co - HC).normalized()
        N.append(v.normal.lerp(V((0, -0.80, 0.60)), 0.62 * smoothstep(0.05, 0.55, -d.y)).normalized())
    o.data.normals_split_custom_set_from_vertices(N)
    EW, EH, EX, EZ = 0.99, 0.91, 0.083, 0.915      # (her eyes: how wide and tall against the numbers below, round which spot)
    flip = lambda s, pts: [(s * (EX + (x - EX) * EW), EZ + (z - EZ) * EH) for x, z in pts]

    def whites(bm, col):
        for s in (-1, 1):
            pts = [(0.050, 0.926), (0.053, 0.944), (0.066, 0.957), (0.085, 0.960), (0.104, 0.954), (0.118, 0.940), (0.124, 0.920), (0.120, 0.900), (0.108, 0.885), (0.090, 0.878), (0.071, 0.880), (0.057, 0.893), (0.051, 0.909)]
            pts = [(p.x, p.y) for p in spline([V((x, z, 0)) for x, z in pts + pts[:1]], 48)][:-1]
            decal(bm, col, flip(s, pts), 0.0012, lambda h: mix(rgb("#fbeee5"), rgb("#cfac9f"), smoothstep(0.50, 1.0, h)))

    def irises(bm, col, look):
        for s in (-1, 1):
            cx = s * 0.0690 + 0.0120 * look
            warm, dark = rgb("#a5715d"), rgb("#3a2624")
            decal(bm, col, oval(cx, 0.915, 0.0243, 0.0388, 2.35, 48), 0.0026, lambda h: mix(dark, rgb("#4c332e"), h * 1.2), 14)
            # a warm glow at the bottom, its top edge a soft wave
            pts = [(-0.0205, -0.0150), (-0.010, -0.0125), (0.0, -0.0145), (0.010, -0.0125), (0.0205, -0.0150), (0.0190, -0.0265), (0.0120, -0.0365), (0.0, -0.0400), (-0.0120, -0.0365), (-0.0190, -0.0265)]
            pts = [(p.x, p.y) for p in spline([V((x, z, 0)) for x, z in pts + pts[:1]], 40)][:-1]
            decal(bm, col, [(cx + x * 1.0, 0.915 + z * EH * 0.99) for x, z in pts], 0.0034, lambda h: mix(warm, rgb("#6b4740"), smoothstep(0.35, 1.0, h)), 8)
            decal(bm, col, oval(cx + 0.0074, 0.9368, *((0.0064, 0.0080) if CONSOLE else (0.0042, 0.0050))), 0.0044, lambda h: rgb("#ffffff" if CONSOLE else "#a8989a"))

    def lids(bm, col):
        for s in (-1, 1):
            line_on(bm, col, flip(s, [(0.0455, 0.9405), (0.053, 0.9540), (0.069, 0.9655), (0.089, 0.9670), (0.109, 0.9580), (0.1225, 0.9400), (0.1300, 0.9170)]), [0.0012, 0.0075, 0.0108, 0.0126, 0.0134, 0.0118, 0.0015], 0.0050, LASH, 44)
            line_on(bm, col, flip(s, [(0.0570, 0.9780), (0.0730, 0.9840), (0.0900, 0.9830)]), [0.0004, 0.0022, 0.0004], 0.0022, rgb("#c48f7b"), 14)     # the fold of her lid
            line_on(bm, col, flip(s, [(0.0690, 0.8765), (0.0850, 0.8745), (0.1010, 0.8775)]), [0.0004, 0.0020, 0.0004], 0.0022, rgb("#cf9884"), 14)

    def shut(bm, col):   # eyes closed, content
        for s in (-1, 1):
            line_on(bm, col, flip(s, [(0.0480, 0.9080), (0.0620, 0.8930), (0.0840, 0.8865), (0.1060, 0.8930), (0.1240, 0.9120)]), [0.0012, 0.0070, 0.0100, 0.0105, 0.0016], 0.0030, LASH, 36)

    mouths = {"Neutral": ([(-0.0145, 0.8475), (-0.006, 0.8442), (0.006, 0.8442), (0.0145, 0.8475)], [0.0006, 0.0027, 0.0027, 0.0006]),
              "Smile": ([(-0.0190, 0.8500), (-0.008, 0.8450), (0.008, 0.8450), (0.0190, 0.8500)], [0.0006, 0.0032, 0.0032, 0.0006]),
              "Small": ([(-0.0085, 0.8440), (0.0, 0.8465), (0.0085, 0.8440)], [0.0006, 0.0030, 0.0006])}
    made = [o, face_out(part("Plain_Whites", whites)), face_out(keyed("Plain_Irises", irises, "Look", 1)), face_out(part("Plain_Lids", lids)), face_out(part("Plain_Shut", shut))]
    for n, (pts, w) in mouths.items():
        made.append(face_out(part("Plain_Mouth" + n, lambda bm, col: line_on(bm, col, pts, [q * (1.5 if CONSOLE else 1.0) for q in w], 0.0007, rgb("#9c5547" if CONSOLE else "#bb7d6c"), 20))))

    def open_(bm, col):
        pts = [(-0.0200, 0.8530), (-0.010, 0.8508), (0.0, 0.8500), (0.010, 0.8508), (0.0200, 0.8530), (0.0180, 0.8420), (0.0105, 0.8330), (0.0, 0.8300), (-0.0105, 0.8330), (-0.0180, 0.8420)]
        pts = [(p.x, p.y) for p in spline([V((x, z, 0)) for x, z in pts + pts[:1]], 40)][:-1]
        decal(bm, col, pts, 0.0016, lambda h: mix(rgb("#e88f87"), rgb("#96504b"), (h - 0.28) * 3.0), 8)
    return made + [face_out(part("Plain_MouthOpen", open_))]


def hair():
    def build(bm, col):
        # the cap, cut away over her face
        edge = lambda az: 66 + 58 * smoothstep(38, 80, abs((az + 180) % 360 - 180))
        n, m = 72, 26
        def at(u, v, k):
            d = toward(u * 360, max(0.3, edge(u * 360) * v))
            k += 0.010 * math.exp(-(edge(u * 360) * v / 20) ** 2)      # (smooth at the crown, where the petals start)
            return CC + V((d.x * (CR.x + k), d.y * (CR.y + k + 0.010 * max(0, d.y)), d.z * (CR.z + k)))
        a = grid(bm, col, lambda u, v: at(u, v, -0.006), n, m, lambda u, v: HAIR)
        b = grid(bm, col, lambda u, v: at(u, v, -0.050), n, m, lambda u, v: DEEP)
        bm.faces.new(a[0]); bm.faces.new(b[0])
        for i in range(n):
            bm.faces.new((a[-1][i], a[-1][(i + 1) % n], b[-1][(i + 1) % n], b[-1][i]))
        # the middle petal of her fringe, coming to a point between her eyes, with a smaller point beside it
        lok(bm, col, [F(-0.018, 1.198, -0.030), F(-0.014, 1.135, -0.012), F(-0.010, 1.062, -0.010), F(-0.010, 1.000, -0.018), F(-0.008, 0.966, -0.029), F(-0.003, 0.940, -0.039)], [0.016, 0.047, 0.061, 0.048, 0.024, 0.0], [0.014, 0.024, 0.027, 0.021, 0.012, 0.0])
        lok(bm, col, [F(0.000, 1.192, -0.032), F(0.016, 1.125, -0.018), F(0.026, 1.055, -0.014), F(0.029, 1.000, -0.019), F(0.030, 0.974, -0.026), F(0.031, 0.943, -0.037)], [0.014, 0.030, 0.035, 0.032, 0.025, 0.0], [0.014, 0.022, 0.024, 0.018, 0.012, 0.0], same=True)
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            G = lambda x, z, off=0.0: (lambda p: V((s * p.x, p.y, p.z)))(F(x, z, off))
            k = 0.006 * s
            # the petals either side, swept out past her brows to the corner of her eye
            lok(bm, col, [G(0.030, 1.192, -0.032), G(0.078, 1.138, -0.018), G(0.110, 1.070, -0.018), X(0.142, -0.078, 1.000), X(0.151, -0.053, 0.960), X(0.150, -0.042, 0.928 + k)], [0.018, 0.053, 0.063, 0.042, 0.021, 0.0], [0.014, 0.026, 0.028, 0.020, 0.011, 0.0])
            lok(bm, col, [G(0.052, 1.180, -0.040), G(0.118, 1.118, -0.027), G(0.156, 1.040, -0.024), X(0.176, -0.010, 0.960), X(0.170, -0.016, 0.900)], [0.018, 0.046, 0.048, 0.034, 0.010], [0.014, 0.026, 0.030, 0.026, 0.008])
            # a crescent round her cheek, pointing in under her eye
            lok(bm, col, [X(0.160, -0.040, 1.040), X(0.181, -0.032, 0.965), X(0.185, -0.030, 0.905), X(0.170, -0.044, 0.868), X(0.148, -0.060, 0.853), X(0.121, -0.078, 0.857 + k)], [0.014, 0.032, 0.037, 0.027, 0.014, 0.0], [0.014, 0.026, 0.028, 0.020, 0.012, 0.0])
            # the full lock in front of her shoulder, its ends hooking out
            lok(bm, col, [X(0.156, 0.010, 1.030), X(0.170, 0.008, 0.940), X(0.164, 0.004, 0.862), X(0.151, 0.002, 0.808), X(0.159, 0.008, 0.772), X(0.180, 0.024, 0.755), X(0.200, 0.040, 0.760 + k)], [0.024, 0.043, 0.055, 0.045, 0.023, 0.012, 0.0], [0.024, 0.046, 0.056, 0.046, 0.024, 0.012, 0.0])
            lok(bm, col, [X(0.174, 0.018, 1.040), X(0.202, 0.020, 0.950), X(0.210, 0.020, 0.880), X(0.200, 0.016, 0.832), X(0.190, 0.004, 0.806), X(0.184, -0.014, 0.800)], [0.020, 0.040, 0.044, 0.030, 0.014, 0.0], [0.022, 0.036, 0.040, 0.028, 0.013, 0.0])
            lok(bm, col, [X(0.152, -0.014, 0.905), X(0.132, -0.016, 0.850), X(0.118, -0.018, 0.812), X(0.113, -0.016, 0.790), X(0.120, -0.010, 0.772 + k)], [0.014, 0.027, 0.023, 0.012, 0.0], [0.014, 0.026, 0.022, 0.012, 0.0])
            lok(bm, col, [X(0.135, 0.045, 1.060), X(0.138, 0.058, 0.940), X(0.138, 0.085, 0.840), X(0.136, 0.120, 0.740)], [0.030, 0.076, 0.072, 0.016], [0.030, 0.044, 0.042, 0.014])   # (behind it)
            # the little flick under her horn
            lok(bm, col, [X(0.174, 0.030, 1.060), X(0.202, 0.078, 1.020), X(0.218, 0.122, 0.986), X(0.230, 0.158, 0.970), X(0.246, 0.192, 0.980)], [0.018, 0.044, 0.043, 0.024, 0.0], 0.6)
            # the sides: a flick flying out, a great round lock with its tip hooked in, one under it hooked out
            lok(bm, col, [X(0.140, 0.070, 1.030), X(0.168, 0.108, 0.935), X(0.222, 0.148, 0.862), X(0.284, 0.184, 0.826), X(0.332, 0.216, 0.811), X(0.356, 0.243, 0.814), X(0.372, 0.265, 0.836 + k)], [0.020, 0.042, 0.048, 0.039, 0.023, 0.010, 0.0], [0.020, 0.034, 0.038, 0.031, 0.019, 0.009, 0.0], 50)
            lok(bm, col, [X(0.126, 0.096, 1.040), X(0.156, 0.130, 0.905), X(0.212, 0.176, 0.806), X(0.288, 0.222, 0.738), X(0.326, 0.228, 0.678), X(0.322, 0.202, 0.640), X(0.308, 0.168, 0.621), X(0.312, 0.140, 0.634)], [0.024, 0.044, 0.056, 0.064, 0.053, 0.032, 0.015, 0.0], [0.024, 0.046, 0.056, 0.060, 0.050, 0.029, 0.013, 0.0], 60)
            lok(bm, col, [X(0.125, 0.125, 1.030), X(0.156, 0.140, 0.875), X(0.206, 0.164, 0.745), X(0.230, 0.180, 0.655), X(0.227, 0.174, 0.594), X(0.238, 0.190, 0.553), X(0.262, 0.226, 0.540), X(0.286, 0.258, 0.562)], [0.024, 0.048, 0.068, 0.068, 0.046, 0.025, 0.013, 0.0], [0.024, 0.048, 0.062, 0.058, 0.040, 0.022, 0.012, 0.0], 60)
            lok(bm, col, [X(0.108, 0.150, 1.050), X(0.150, 0.200, 0.930), X(0.192, 0.242, 0.815), X(0.208, 0.262, 0.725), X(0.198, 0.246, 0.650)], [0.030, 0.060, 0.078, 0.062, 0.016], [0.026, 0.042, 0.046, 0.040, 0.014])   # (between them)
            # behind: round lobes with curled ends, and shorter petals over them
            lok(bm, col, [(lambda p: X(p.x, p.y, p.z))(Bk(0.062, 1.130, -0.062)), X(0.090, 0.196, 0.970), X(0.130, 0.258, 0.868), X(0.164, 0.318, 0.782), X(0.170, 0.328, 0.708), X(0.158, 0.302, 0.648), X(0.168, 0.290, 0.606), X(0.200, 0.308, 0.582), X(0.236, 0.338, 0.598)], [0.022, 0.048, 0.068, 0.078, 0.070, 0.046, 0.026, 0.014, 0.0], [0.020, 0.040, 0.052, 0.062, 0.060, 0.042, 0.025, 0.013, 0.0], 60)
            lok(bm, col, [(lambda p: X(p.x, p.y, p.z))(Bk(0.082, 1.120, -0.062)), X(0.122, 0.194, 0.995), X(0.148, 0.246, 0.928), X(0.176, 0.298, 0.880), X(0.208, 0.332, 0.862), X(0.234, 0.350, 0.868), X(0.254, 0.360, 0.892 + 2 * k)], [0.010, 0.050, 0.052, 0.041, 0.024, 0.011, 0.0], [0.009, 0.036, 0.041, 0.034, 0.021, 0.010, 0.0], 50)
        lok(bm, col, [Bk(0.004, 1.180, -0.062), Bk(0.0, 1.030, -0.032), (-0.004, 0.258, 0.892), (-0.006, 0.322, 0.802), (-0.005, 0.336, 0.728), (0.002, 0.314, 0.660), (0.014, 0.306, 0.614), (0.044, 0.326, 0.588), (0.078, 0.354, 0.602)], [0.012, 0.058, 0.074, 0.100, 0.110, 0.080, 0.040, 0.018, 0.0], [0.010, 0.040, 0.048, 0.058, 0.062, 0.046, 0.027, 0.014, 0.0], 64, 28)
        lok(bm, col, [(-0.024, 0.300, 0.800), (-0.040, 0.334, 0.716), (-0.054, 0.312, 0.650), (-0.056, 0.306, 0.612), (-0.034, 0.318, 0.586)], [0.034, 0.052, 0.034, 0.016, 0.0], [0.030, 0.044, 0.030, 0.014, 0.0], same=True)
        lok(bm, col, [Bk(-0.046, 1.172, -0.062), Bk(-0.082, 1.020, -0.026), (-0.106, 0.286, 0.890), (-0.132, 0.350, 0.832), (-0.168, 0.378, 0.812), (-0.208, 0.396, 0.834)], [0.010, 0.050, 0.056, 0.038, 0.019, 0.0], [0.009, 0.036, 0.040, 0.030, 0.016, 0.0])
        lok(bm, col, [Bk(0.044, 1.168, -0.062), Bk(0.068, 1.010, -0.026), (0.076, 0.294, 0.874), (0.096, 0.368, 0.806), (0.130, 0.400, 0.774), (0.172, 0.418, 0.788)], [0.010, 0.050, 0.056, 0.038, 0.019, 0.0], [0.009, 0.036, 0.042, 0.030, 0.016, 0.0])
        # inside: a plain round mass, so nothing shows through
        lok(bm, col, [(0, 0.100, 1.060), (0, 0.140, 0.900), (0, 0.205, 0.770), (0, 0.240, 0.680), (0, 0.250, 0.640)], [0.130, 0.170, 0.205, 0.185, 0.100], [0.070, 0.080, 0.062, 0.045, 0.020], 40, 32, DEEP, lambda p: (0, 1, 0.3))

    ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    temple = lambda P: np.maximum(ss(0.120, 0.145, np.abs(P[:, 0])) * ss(0.945, 0.985, P[:, 2]) * ss(1.10, 1.06, P[:, 2]) * ss(-0.125, -0.095, P[:, 1]) * ss(0.13, 0.08, P[:, 1]), ss(0.125, 0.150, np.abs(P[:, 0])) * ss(0.865, 0.935, P[:, 2]) * ss(1.10, 1.06, P[:, 2]) * ss(-0.085, -0.055, P[:, 1]) * ss(0.13, 0.08, P[:, 1]))
    fade = lambda P: (1 - 0.95 * temple(P)) * (1 - 0.72 * ss(1.06, 1.17, P[:, 2])) * (1 - 0.90 * ss(0.00, 0.10, P[:, 1]) * ss(0.84, 0.94, P[:, 2]))
    def tone(P, N):   # darker toward her back, and a little toward the ends
        back = ss(-0.10, 0.85, -N[:, 1]) * ss(0.07, 0.13, P[:, 1]) * ss(0.92, 0.82, P[:, 2])
        hollow = ss(0.215, 0.165, np.abs(P[:, 0])) * ss(0.88, 0.78, P[:, 2]) * ss(0.035, 0.070, P[:, 1]) * ss(0.30, 0.20, P[:, 1])
        return 0.45 * hollow + 0.50 * back * (1 - hollow) + 0.20 * ss(0.95, 0.62, P[:, 2]) * ss(0.02, 0.10, P[:, 1])
    o = melt("Hair", build, 0.0044 if FAST else 0.0031, 4, HAIR, DEEP, 0.0030, (fade, tone),
             lambda P: np.maximum(np.maximum(ss(0.02, 0.07, P[:, 1]) * ss(0.96, 1.06, P[:, 2]), ss(0.13, 0.18, P[:, 1]) * ss(0.89, 0.97, P[:, 2])), np.maximum(ss(1.13, 1.18, P[:, 2]), temple(P))))

    def stream():   # a walk: her long hair lifts and floats out behind her, the ends highest
        o.shape_key_add(name="Basis")
        k = o.shape_key_add(name="Stream")
        for d in k.data:
            x, y, z = d.co
            t = smoothstep(1.02, 0.66, z) * smoothstep(0.04, 0.16, y)
            f = smoothstep(0.92, 0.76, z) * (1 - smoothstep(0.04, 0.16, y))
            far = smoothstep(0.08, 0.34, y)
            d.co = V((x * (1 - 0.10 * t), y + t * (0.070 + 0.085 * far + 0.018 * math.sin(z * 26 + x * 7)) + 0.022 * f, z + t * (0.050 + 0.060 * far)))
    LATER.append(stream)

    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
    def brows(bm, col):   # thin and gentle, drawn over her hair
        for s in (-1, 1):
            runs = [[]]
            for p in spline([V((s * x, 0, z)) for x, z in ((0.060, 1.0250), (0.076, 1.0300), (0.094, 1.0240), (0.110, 1.0090))], 44):
                h = tree.ray_cast(V((p.x, -1, p.z)), V((0, 1, 0)))
                q = h[0] + h[1] * 0.0004
                if h[0].y > -0.100 or (runs[-1] and abs(q.y - runs[-1][-1].y) > 0.005):
                    runs.append([])
                if h[0].y <= -0.100:
                    runs[-1].append(q)
            P = max(runs, key=len)
            W = [0.0019 * math.sin(math.pi * (i + 0.5) / len(P)) ** 0.7 + 0.0002 for i in range(len(P))]
            tube(bm, col, P, W, [w * 0.6 for w in W], lambda t, q: rgb("#c4907a"), lambda p: (0, -1, 0.2), len(P) - 1, 8)

    def curl(bm, col):   # the crescent on top: fat at its foot, hooking over from the front and from the side
        u = V((0.74, 0.67, 0))
        at = lambda a, z: V((-0.022, 0.000, 0)) + u * (a * 0.92) + V((0, 0, 1.176 + (z - 1.176) * 0.90))
        P = [at(0.024, 1.176), at(-0.002, 1.200), at(-0.032, 1.232), at(-0.026, 1.274), at(0.020, 1.296), at(0.066, 1.294), at(0.112, 1.276)]
        lok(bm, col, P, [0.0110, 0.0215, 0.0390, 0.0410, 0.0275, 0.0145, 0.0], [0.0105, 0.0190, 0.0280, 0.0280, 0.0200, 0.0110, 0.0], 70, 32, HAIR, lambda p: (0.67, -0.74, 0))
    return [o, part("Plain_Brows", brows), melt("Curl", curl, 0.0038, 26, HAIR, DEEP)]


def horns():
    def f(bm, col):
        for s in (-1, 1):
            N, K = 190, 40                                     # out of her hair, over, down behind, and round to a point in front of it
            P = spline([V((s * x, y, z)) for x, y, z in ((0.095, 0.034, 1.098), (0.143, 0.042, 1.142), (0.192, 0.064, 1.142), (0.224, 0.078, 1.100), (0.230, 0.054, 1.056),
                                                         (0.213, 0.010, 1.038), (0.184, -0.034, 1.048), (0.153, -0.076, 1.084), (0.131, -0.098, 1.138))], N)
            C = V((s * 0.198, 0.010, 1.094))
            last = V((0, 0, 1))
            rings = []
            for i, p in enumerate(P):
                t = i / N
                d = (P[min(i + 1, N)] - P[max(i - 1, 0)]).normalized()
                o = (last - d * last.dot(d)).normalized()
                last = o
                q = d.cross(o)
                w = smooth([0.049, 0.053, 0.057, 0.060, 0.060, 0.058, 0.050, 0.032, 0.0], t)
                x = (t * 6.2 + 0.30) % 1.0                          # soft segments, a thin line between them
                g = abs(x - 0.5) * 2
                seam = math.exp(-((1 - g) / 0.085) ** 2) if t < 0.74 else 0.0
                w = max(0.0012, w * (1 - 0.050 * seam))
                ring = []
                out = p - C
                out.normalize()
                for k in range(K):
                    b = math.tau * k / K
                    way = o * math.cos(b) + q * math.sin(b)
                    v = bm.verts.new(p + way * w)
                    v[col] = mix(HORN, HORN2, 0.65 * seam * smoothstep(-0.9, 0.0, way.dot(out))) + (1.0,)
                    ring.append(v)
                rings.append(ring)
            for a, b in zip(rings, rings[1:]):
                for k in range(K):
                    bm.faces.new((a[k], a[(k + 1) % K], b[(k + 1) % K], b[k]))
            bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    return [part("Horns", f)]


def ears():   # the color of her hair, a soft leaf with its tip turned up
    def f(bm, col):
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            lok(bm, col, [X(0.150, 0.022, 0.936), X(0.204, 0.048, 0.926), X(0.254, 0.082, 0.908), X(0.298, 0.118, 0.895), X(0.336, 0.150, 0.904)], [0.036, 0.050, 0.044, 0.025, 0.0], [0.016, 0.022, 0.020, 0.013, 0.0], 60, 32, HAIR, lambda p: (0.66 * s, -0.95, 0.25))
    return [part("Ears", f)]


# ---- Her clothes ----

PROF = [(0.768, 0.038, 0.038), (0.760, 0.062, 0.058), (0.735, 0.084, 0.080), (0.685, 0.099, 0.096), (0.620, 0.116, 0.112), (0.545, 0.141, 0.133), (0.505, 0.162, 0.150), (0.478, 0.166, 0.152), (0.458, 0.140, 0.126)]


def on_sweater(a, t, off=0.0):
    z, rx, ry = (smooth([p[k] for p in PROF], t) for k in range(3))
    fold = 1 + 0.022 * math.sin(a * 4 + 0.9) * smoothstep(0.50, 0.78, t) * smoothstep(1.0, 0.86, t)
    return V((math.sin(a) * (rx * fold + off), -math.cos(a) * (ry * fold + off), z + off * 0.4))


def band(bm, col, at, r, h, th, ribs, flare=0.0, n=240, m=24):
    """A chunky knitted band: at(angle, how far out, how far along) says where; a thin line between its wide ribs."""
    def f(u, v):
        a, b = math.tau * u, math.tau * v
        g = abs(((u * ribs) % 1.0) - 0.5) * 2
        seam = math.exp(-((1 - g) / 0.09) ** 2)
        c, s = math.cos(b), math.sin(b)
        c, s = abs(c) ** 0.6 * (1 if c > 0 else -1), abs(s) ** 0.6 * (1 if s > 0 else -1)
        return at(a, r + th * c - (0.0030 * seam if c > 0 else 0) + flare * s + 0.0015 * math.sin(a * 5), h * s * (1 + 0.05 * (1 - seam)))
    def c(u, v):
        g = abs(((u * ribs) % 1.0) - 0.5) * 2
        return mix(KNIT, KNIT2, 0.70 * math.exp(-((1 - g) / 0.07) ** 2) * (math.cos(math.tau * v) > -0.2))
    g = grid(bm, col, f, n, m, c)
    for i in range(n):
        bm.faces.new((g[-1][i], g[-1][(i + 1) % n], g[0][(i + 1) % n], g[0][i])) if False else None


def torso():
    made = []
    def sweater(bm, col):
        g = grid(bm, col, lambda u, v: on_sweater(math.tau * u, v), 130, 90, lambda u, v: KNIT)
        bm.faces.new(g[-1])
        band(bm, col, lambda a, r, z: V((math.sin(a) * r, -math.cos(a) * r * 0.905, 0.447 + z)), 0.154, 0.0240, 0.0100, 19, 0.001)
    made.append(part("Sweater", sweater))
    made.append(part("Neck", lambda bm, col: tube(bm, col, [V((0, 0.006, 0.860)), V((0, 0.006, 0.800)), V((0, 0.006, 0.755))], [0.031, 0.030, 0.036], [0.030, 0.029, 0.034], lambda t, q: LEGS, lambda p: (0, -1, 0), 24, 30)))

    def collar(bm, col):   # big soft scallops, parted in front
        n, m = 300, 16
        def f(u, v, off):
            a = math.tau * u
            lobe = abs(math.sin(a * 5)) ** 0.60
            k = lobe * v ** 3
            R = 0.044 + 0.068 * v + 0.013 * k
            z = 0.789 - 0.020 * max(0, math.cos(a)) ** 1.5 - 0.046 * v ** 1.7 - 0.009 * k + 0.010 * v * abs(math.sin(a)) ** 2
            p = V((math.sin(a) * R * 1.03, -math.cos(a) * R * 0.97, z))
            return p + V((math.sin(a) * 0.55, -math.cos(a) * 0.55, 0.85)).normalized() * off * (0.75 + 0.45 * v)
        a = grid(bm, col, lambda u, v: f(u, v, 0.0160), n, m, lambda u, v: KNIT)
        b = grid(bm, col, lambda u, v: f(u, v, 0.0), n, m, lambda u, v: KNIT)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[-1][i], a[-1][j], b[-1][j], b[-1][i]))
            bm.faces.new((a[0][i], b[0][i], b[0][j], a[0][j]))
    made.append(fuse("Collar", collar, 0.0026, 9, lambda p, n, h, old: mix(KNIT, KNIT2, 0.5 * smoothstep(0.3, 1.0, h))))

    def bow(bm, col):   # two plump drooping loops, two flat tails
        c = V((0, -0.101, 0.722))
        at = lambda x, z, y=0.0: c + V((x, y + 0.20 * z, z))
        for s in (-1, 1):
            lok(bm, col, [at(0, 0), at(s * 0.018, -0.006, -0.005), at(s * 0.038, -0.026, -0.006), at(s * 0.053, -0.046, -0.002), at(s * 0.060, -0.056, 0.000)], [0.009, 0.017, 0.0275, 0.0285, 0.013], [0.009, 0.016, 0.020, 0.018, 0.008], 36, 20, ROSE, lambda p: (0, -1, 0.1))
            lok(bm, col, [at(s * 0.004, -0.008, 0.004), at(s * 0.016, -0.050, 0.006), at(s * 0.030, -0.100, 0.004), at(s * 0.033, -0.112, 0.004)], [0.008, 0.0120, 0.0175, 0.0170], [0.005, 0.0055, 0.0055, 0.005], 30, 20, ROSE, lambda p: (0, -1, 0.1))
        ball_at(bm, col, c + V((0, -0.008, 0.000)), 0.0150, ROSE, 1.0, 20, 14)
    made.append(melt("Bow", bow, 0.0022, 2, ROSE, ROSE2, 0.0012))

    def skirt(bm, col):   # wide soft pleats, each puffed like a petal, tucked under the next
        PL, n = 13, 13 * 28
        def f(u, v, k):
            x = u * PL + 0.5
            fr = x - math.floor(x)
            g = abs(fr - 0.5) * 2
            puff = (1 - g ** 4.0)
            a = math.tau * u
            w = smoothstep(0.0, 0.9, v)
            r = 0.144 + 0.055 * math.sin(v * math.pi / 2) ** 0.9 + 0.005 * smoothstep(0.72, 1.0, v) + (0.040 * (puff - 0.55) + 0.008 * (fr - 0.5)) * (0.25 + 0.75 * w) - k
            return V((math.sin(a) * r, -math.cos(a) * r * 0.90, 0.445 - 0.112 * v - 0.010 * puff * w))
        def c(u, v):
            return mix(ROSE, ROSE2, 0.0)
        a = grid(bm, col, lambda u, v: f(u, v, 0.0), n, 26, c)
        b = grid(bm, col, lambda u, v: f(u, v, 0.0120), n, 26, c)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[-1][i], a[-1][j], b[-1][j], b[-1][i]))
            bm.faces.new((a[0][i], b[0][i], b[0][j], a[0][j]))
    made.append(fuse("Skirt", skirt, 0.0030, 3, lambda p, n, h, old: mix(ROSE, ROSE2, 0.9 * smoothstep(0.15, 0.9, h))))
    return made


# Her arms bend: each shape key lays the sleeve and hand along another path (left side; her front is -y).
HOLDS = {
    "Reach": [(0.062, 0.006, 0.738), (0.112, -0.058, 0.680), (0.134, -0.150, 0.622), (0.118, -0.240, 0.574), (0.104, -0.288, 0.552)],   # both hands out to someone small
    "Under": [(0.062, 0.006, 0.738), (0.138, -0.026, 0.652), (0.172, -0.134, 0.592), (0.126, -0.252, 0.572), (0.066, -0.292, 0.580)],   # a seat
    "Round": [(0.062, 0.006, 0.738), (0.140, -0.030, 0.662), (0.174, -0.140, 0.632), (0.128, -0.256, 0.655), (0.074, -0.296, 0.690)],   # a hand on its back
}


def bends(o, P, s):
    n = 240
    def path(Q):
        C = spline(Q, n)
        return C, [(C[min(i + 1, n)] - C[max(i - 1, 0)]).normalized() for i in range(n + 1)]
    C, D = path(P)
    o.shape_key_add(name="Basis")
    at = []
    for v in o.data.vertices:
        i = min(range(0, n + 1, 4), key=lambda i: (C[i] - v.co).length_squared)
        i = min(range(max(0, i - 4), min(n, i + 4) + 1), key=lambda i: (C[i] - v.co).length_squared)
        at.append((i, v.co - C[i]))
    for name, Q in HOLDS.items():
        C2, D2 = path([V((s * x, y, z)) for x, y, z in Q])
        R = [D[i].rotation_difference(D2[i]) for i in range(n + 1)]
        k = o.shape_key_add(name=name, from_mix=False)
        for d, (i, off) in zip(k.data, at):
            d.co = C2[i] + R[i] @ off


def arm(s):
    X = lambda x, y, z: V((s * x, y, z))
    P = [X(0.062, 0.006, 0.738), X(0.126, 0.020, 0.655), X(0.196, 0.034, 0.556), X(0.262, 0.044, 0.462), X(0.290, 0.047, 0.418)]
    C = spline(P, 60)
    d = (C[-1] - C[-6]).normalized()
    e1 = V((0, -1, 0)); e1 = (e1 - d * e1.dot(d)).normalized()
    e2 = d.cross(e1)
    b = P[-1]
    def sleeve(bm, col):
        lok(bm, col, P, [0.040, 0.057, 0.066, 0.079, 0.094, 0.100, 0.088, 0.050], [0.044, 0.055, 0.062, 0.076, 0.091, 0.096, 0.083, 0.046], 70, 44, KNIT, lambda p: (0, -1, 0))
        band(bm, col, lambda a, r, z: b + (e1 * math.cos(a) * 0.95 + e2 * math.sin(a)) * r + d * (z + 0.008), 0.053, 0.0225, 0.0100, 9, 0.003, 150)
    def hand(bm, col):
        lok(bm, col, [b - d * 0.01, b + d * 0.016, b + d * 0.032], [0.030, 0.034, 0.024], [0.020, 0.023, 0.017], 30, 28, LEGS, lambda p: e1)
        for i, far in enumerate((0.036, 0.041, 0.035)):   # three soft fingertips, all that shows
            r = b + e2 * (-(i - 1) * 0.0185)
            lok(bm, col, [r + d * 0.010, r + d * 0.026, r + d * far], [0.0120, 0.0122, 0.0085], [0.0150, 0.0145, 0.0095], 24, 24, LEGS, lambda p: e1)
    made = [part("Sleeve", sleeve), melt("Hand", hand, 0.0022, 6, LEGS, DEEP, 0.0008)]
    LATER.extend([(lambda o=o: bends(o, P, s)) for o in made])
    return made


AX, KNEE, HIP_ = 0.0735, 0.255, 0.395


def leg(s):
    X = lambda x, y, z: V((s * x, y, z))
    shin = part("Shin", lambda bm, col: lok(bm, col, [X(0.066, 0.004, 0.420), X(0.067, 0.010, 0.330), X(0.071, 0.028, 0.240), X(AX, 0.032, 0.150), X(AX, 0.034, 0.070)], [0.055, 0.053, 0.048, 0.045, 0.044], 1.0, 50, 36, LEGS, lambda p: (0, -1, 0)))

    def warmer(bm, col):   # thick and slouchy: a rolled top, then three loose folds
        R = [0.044, 0.052, 0.062, 0.0635, 0.062, 0.0625, 0.0655, 0.0665, 0.0690, 0.0720, 0.0735, 0.0690, 0.0560]
        Z = [0.206, 0.217, 0.217, 0.208, 0.192, 0.172, 0.152, 0.132, 0.112, 0.096, 0.083, 0.072, 0.066]
        def f(u, v):
            a = math.tau * u
            w = smoothstep(0.28, 0.50, v) * smoothstep(1.0, 0.88, v)
            r = smooth(R, v) + 0.0062 * w * math.sin(math.tau * (v * 4.0 + 0.16 * math.sin(a + 0.6 * s) + 0.10 * math.sin(a * 2 + 1.1) + 0.1))
            z = smooth(Z, v) + 0.004 * math.sin(a * 2 + s) * (1 - v)
            return X(AX, 0.034, 0) + V((math.sin(a) * r, -math.cos(a) * r, z))
        g = grid(bm, col, f, 110, 90, lambda u, v: SOCK)
        bm.faces.new(g[-1])
    sock = part("Warmer", warmer)

    c = X(AX + 0.001, -0.014, 0)
    def foot(a, k):   # the outline of her shoe: a round toe, a little narrower at the heel
        fy = -math.cos(a)
        sx, sy = math.sin(a), fy
        e = 2.35
        q = (abs(sx) ** e + abs(sy) ** e) ** (-1 / e)
        wide = 0.0715 - 0.006 * smoothstep(-0.2, 0.9, sy)
        return sx * q * wide * k, sy * q * 0.117 * k
    def shoe(bm, col):
        high = lambda y: 0.060 + 0.034 * smoothstep(-0.085, 0.020, y)
        def up(u, v):
            a = math.tau * u
            k = smooth([0.955, 1.0, 1.010, 0.990, 0.930, 0.800, 0.590, 0.310, 0.004], v)
            h = smooth([0.0, 0.16, 0.36, 0.57, 0.76, 0.89, 0.96, 0.99, 1.0], v)
            x, y = foot(a, k)
            z = 0.020 + h * (high(y) - 0.020)
            hole = smoothstep(1.06, 0.90, math.hypot(x / 0.045, (y + 0.058) / 0.0185)) if v > 0.45 else 0
            return c + V((x, y, z - 0.006 * hole))
        def paint_(u, v):
            p = up(u, v) - c
            return mix(SHOE, SOCK, smoothstep(1.04, 0.92, math.hypot(p.x / 0.045, (p.y + 0.058) / 0.0185))) if v > 0.45 else SHOE
        g = grid(bm, col, up, 260, 200, paint_)
        bm.faces.new(g[0])
        def sole(u, v):
            k = smooth([0.90, 0.985, 1.035, 1.045, 1.035, 0.985, 0.90], v)
            z = smooth([0.0, 0.0008, 0.005, 0.0115, 0.018, 0.0222, 0.023], v)
            x, y = foot(math.tau * u, k)
            return c + V((x, y, z))
        g = grid(bm, col, sole, 150, 18, lambda u, v: mix(SHOE, SHOE2, 0.35 if v < 0.85 else 0.9))
        bm.faces.new(g[0]); bm.faces.new(g[-1])
        lok(bm, col, [c + V((-0.073, 0.004, 0.048)), c + V((-0.060, -0.014, 0.078)), c + V((0, -0.028, 0.094)), c + V((0.060, -0.014, 0.078)), c + V((0.073, 0.004, 0.048))], [0.0125] * 5, [0.0060] * 5, 50, 20, SHOE, lambda p: V((p.x - c.x, 0, 0.055)))
        ball_at(bm, col, c + V((s * 0.0735, 0.000, 0.056)), 0.0145, SHOE, 1.0, 20, 14)
    ps = [shin, sock, part("Shoe", shoe)]
    def keys(o):
        o.shape_key_add(name="Basis")
        k = o.shape_key_add(name="Bend", from_mix=False)
        for q in k.data:   # everything under her knee swings back
            x, y, z = q.co
            a = math.radians(82) * smoothstep(KNEE + 0.045, KNEE - 0.045, z)
            y, z = y - 0.02, z - KNEE
            q.co = V((x, 0.02 + y * math.cos(a) - z * math.sin(a), KNEE + y * math.sin(a) + z * math.cos(a)))
        k = o.shape_key_add(name="Knock", from_mix=False)
        for q in k.data:   # the knee tucks in, the foot stands out to the side, tipped onto its inner edge
            x, y, z = q.co
            t = smoothstep(HIP_, KNEE, z) if z > KNEE else smoothstep(-0.10, KNEE, z)
            low = smoothstep(KNEE, 0.10, z)
            a = s * math.radians(-16) * low
            px, py = x - s * AX, y - 0.03
            px, py = px * math.cos(a) - py * math.sin(a), px * math.sin(a) + py * math.cos(a)
            r = -s * math.radians(19) * low                        # (the roll)
            ex = s * -0.066
            qx, qz = px - ex, z
            px, z = ex + qx * math.cos(r) + qz * math.sin(r), -qx * math.sin(r) + qz * math.cos(r)
            q.co = V((s * AX + px + s * (0.078 * low - 0.034 * t), 0.03 + py - 0.022 * t, z))
    LATER.extend([(lambda o=o: keys(o)) for o in ps])
    return ps


KEEP = {"Hair": 15000, "Head": 2600, "Horns": 2200, "Ears": 700, "Curl": 700, "Sweater": 1500, "Sleeve": 1000, "Hand": 500, "Collar": 1500, "Bow": 1100,
        "Skirt": 2200, "Neck": 200, "Shin": 400, "Warmer": 1000, "Shoe": 1500}


def simple(o):
    """Down to about as many triangles as a dino's parts, its shading still as smooth as the full model's."""
    want = [n for k, n in KEEP.items() if o.name.startswith(k)]
    me = o.data
    tris = sum(len(f.vertices) - 2 for f in me.polygons)
    if not want or tris <= want[0]:
        return
    from mathutils.kdtree import KDTree
    n = len(me.vertices)
    P = np.empty(n * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    L = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", L)
    Q = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", Q); Q = Q.reshape(-1, 3)
    N = np.stack([np.bincount(L, Q[:, a], n) for a in range(3)], 1)
    E = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
    deg = np.maximum(np.bincount(E.ravel(), minlength=n), 1)[:, None]
    for _ in range(0 if o.name == "Head" else 14):
        N = 0.5 * N + 0.5 * np.stack([np.bincount(E[:, 0], N[E[:, 1], a], n) + np.bincount(E[:, 1], N[E[:, 0], a], n) for a in range(3)], 1) / deg
    N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    c = np.empty(n * 4, np.float32); me.color_attributes["Col"].data.foreach_get("color", c); c = c.reshape(-1, 4)
    tree = KDTree(n)
    for i, p in enumerate(P):
        tree.insert(p, i)
    tree.balance()
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = want[0] / tris
    new = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    o.data = new
    at = [[i for _, i, _ in tree.find_n(v.co, 5)] for v in new.vertices]
    for a in list(new.color_attributes):
        new.color_attributes.remove(a)
    new.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array([c[i].mean(0) for i in at], np.float32).ravel())
    new.color_attributes.active_color = new.color_attributes["Col"]
    for f in new.polygons:
        f.use_smooth = True
    new.normals_split_custom_set_from_vertices([V(N[i].mean(0)).normalized() for i in at])
    print(o.name, tris, "->", len(new.polygons), "triangles")


def shade(groups):
    """The soft shade in the corners, worked out with everything in place and blended warmly into the points' colors."""
    objs = [o for g in groups for o in g]
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48 if FAST else 96
    if not sc.world:
        sc.world = bpy.data.worlds.new("W")
    sc.world.light_settings.distance = 0.26
    bpy.ops.object.select_all(action="DESELECT")
    todo = [o for o in objs if not o.name.startswith("Plain")]
    for o in objs:
        o.hide_render = o not in todo
    for o in todo:
        a = o.data.color_attributes.new("AO", "FLOAT_COLOR", "POINT")
        o.data.color_attributes.active_color = a
        o.select_set(True)
    bpy.context.view_layer.objects.active = todo[0]
    def bake():
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        out = {}
        for o in todo:
            if o.select_get():
                q = np.empty(len(o.data.vertices) * 4, np.float32)
                o.data.color_attributes["AO"].data.foreach_get("color", q)
                out[o.name] = q.reshape(-1, 4)[:, 0].copy()
        return out
    whole, own = bake(), {}
    for g in groups:                                           # (so a lifted arm doesn't leave a dark patch behind)
        for o in todo:
            o.hide_render = o not in g
            o.select_set(o in g)
        bpy.context.view_layer.objects.active = [o for o in g if o in todo][0]
        own.update(bake())
    for o in todo:
        me = o.data
        n = len(me.vertices)
        ao = 0.5 * whole[o.name] + 0.5 * own[o.name]
        E = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
        deg = np.maximum(np.bincount(E.ravel(), minlength=n), 1)
        m = (np.bincount(E[:, 0], ao[E[:, 1]], n) + np.bincount(E[:, 1], ao[E[:, 0]], n)) / deg
        ao = np.maximum(ao, m - 0.06)
        for _ in range(3):   # (no speckles)
            S = np.bincount(E[:, 0], ao[E[:, 1]], n) + np.bincount(E[:, 1], ao[E[:, 0]], n)
            ao = 0.5 * ao + 0.5 * S / deg
        print(o.name, n, "shade %.2f to %.2f" % (ao.min(), ao.max()))
        t = np.clip((ao - 0.10) / 0.80, 0, 1)[:, None] ** (0.55 if o.name == "Head" else 0.72)
        c = np.empty(n * 4, np.float32); me.color_attributes["Col"].data.foreach_get("color", c); c = c.reshape(-1, 4)
        warm = np.array([[0.95, 0.82, 0.76]] if o.name == "Head" else [[0.66, 0.47, 0.43]], np.float32)   # (her face stays light)
        if CONSOLE:                                            # (mostly the sun's work there: just a hint in the corners)
            warm = 1 - 0.40 * (1 - warm)
        c[:, :3] *= warm + (1 - warm) * t
        me.color_attributes["Col"].data.foreach_set("color", c.ravel())
        me.color_attributes.remove(me.color_attributes["AO"])
        me.color_attributes.active_color = me.color_attributes["Col"]
    for o in objs:
        o.hide_render = False
    if CONSOLE:
        for o in objs:
            simple(o)
    for f in LATER:
        f()


def dream():
    clear_scene()
    groups = [("Torso", V((0, 0, 0.44)), torso()), ("HeadJ", V((0, 0.01, 0.815)), face() + hair() + horns() + ears())]
    for s, side in ((1, "L"), (-1, "R")):
        a = arm(s)
        for o in a:
            o.name = o.name.split(".")[0] + side
        groups.append(("Arm" + side, V((s * 0.080, 0.010, 0.720)), a))
        ps = leg(s)
        for o in ps:
            o.name = o.name.split(".")[0] + side
        groups.append(("Leg" + side, V((s * 0.066, 0.004, HIP_)), ps))
    shade([g[2] for g in groups])
    root = empty("Girl", (0, 0, 0))
    for n, at, ps in groups:
        g = empty(n, at * SIZE)
        g.parent = root
        for o in ps:
            moved(o, lambda p: (p - at) * SIZE)
            o.location = (0, 0, 0)
            o.parent = g
    bpy.context.view_layer.update()
    export(root, "girl_console.glb" if CONSOLE else "girl_dream.glb")


dream()
