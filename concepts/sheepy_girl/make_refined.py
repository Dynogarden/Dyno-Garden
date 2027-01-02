"""Concept only (not in the game): the sheepy girl, draft G refined (the owner's pick, rounder than the sketches).
  g2: the lower half of her face is wider, with round cheeks that show under a short tuft of hair, as in the sketches;
      wavier hair from the side, a rounder curl on top, and knees that can tuck in ("Knock").
Everything else comes from make_from_sketches.py.
Run: blender -b --factory-startup --python concepts/sheepy_girl/make_refined.py
show_from_sketches.gd --who=g2 poses and photographs her."""
import os
_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_from_sketches.py")
_s = open(_f, encoding="utf-8").read()
__file__ = _f
exec(compile(_s[:_s.rindex("\nALL = {")], _f, "exec"))

CHEEK = 0.15          # how much wider her face is at the cheeks
PEACH = rgb("#e59a80")


def face():
    from mathutils.bvhtree import BVHTree
    def skin(d):   # wide soft cheeks, a low round chin
        x = HR.x * (1 + CHEEK * math.exp(-((d.z + 0.62) / 0.30) ** 2))   # (widest under her eyes)
        if -0.999 < d.z < 0:   # (and a full round jaw, not a pointed chin)
            x *= (1 - (-d.z) ** 2.7) ** (1 / 2.7) / math.sqrt(1 - d.z * d.z)
        return HC + V((d.x * x, d.y * HR.y, d.z * HR.z))
    def tint(u, v):   # a soft warm blush, blended into her skin
        q = skin(toward(u * 360, 0.5 + v * 179))
        r = math.hypot((abs(q.x) - 0.108) / 0.031, (q.z - 1.189) / 0.018)
        return mix(SKIN, PEACH, 0.50 * smoothstep(1.25, 0.15, r)) if q.y < 0 else SKIN
    o = part("Head", lambda bm, col: grid(bm, col, lambda u, v: skin(toward(u * 360, 0.5 + v * 179)), 150, 100, tint))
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
            # tall, plain and dark: a soft-cornered block, no glint
            decal(bm, col, flip(oval(0.0, 0.0, 0.0172, 0.0375, 3.2)), 0.0030, lambda h: mix(rgb("#3a2f30"), rgb("#1b1517"), h * 2.5))
            # the lid: one brush stroke, wider than the eye, drooping at its outer end
            line_on(bm, col, flip([(-0.026, 0.028), (-0.014, 0.0385), (0.004, 0.0420), (0.022, 0.0360), (0.036, 0.0215), (0.0425, 0.006)]), [0.0015, 0.0060, 0.0085, 0.0080, 0.0060, 0.001], 0.0042, INK, 24)
            line_on(bm, col, flip([(0.027, 0.0310), (0.038, 0.0300), (0.046, 0.0330)]), [0.0055, 0.0035, 0.0008], 0.0044, INK, 8)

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


def hair():
    LOCK = taper(0.55, 0.25, 0.42, 0.80)
    WISP = taper(0.55, 0.22, 0.30, 1.00)
    TUFT = taper(0.55, 0.25, 0.66, 0.62)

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
        for az, pol, w in (((-4, -11, -17, -16), 95, 0.032), ((-1, -4, -6, -5), 101, 0.032), ((1, 4, 6, 6), 99, 0.032), ((4, 11, 17, 16), 94, 0.032)):
            lk(bm, col, [lay(az[0], 10, 0.22), lay(az[1], 38, 0.262), lay(az[2], 68, 0.235), lay(az[3], pol, 0.13)], w, 0.022, TUFT)
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            Y = lambda az, pol, up: lay(s * az, pol, up)
            lk(bm, col, [Y(8, 12, 0.22), Y(24, 36, 0.270), Y(44, 60, 0.240), Y(56, 78, 0.16), Y(59, 94, 0.13)], 0.034, 0.024, WISP)
            # a tuft framing each eye, stopping at her cheek, so the cheek shows under it
            lk(bm, col, [Y(14, 14, 0.23), Y(36, 38, 0.270), Y(60, 62, 0.24), X(0.157, -0.070, 1.268), X(0.160, -0.078, 1.222), X(0.166, -0.086, 1.186), X(0.158, -0.100, 1.164)], 0.037, 0.028, WISP)
            lk(bm, col, [Y(20, 15, 0.23), Y(46, 40, 0.266), X(0.176, -0.052, 1.290), X(0.180, -0.056, 1.230), X(0.188, -0.062, 1.176), X(0.182, -0.078, 1.146)], 0.036, 0.028, WISP)
            # behind them the long locks, clear of her cheeks, drawn in again under her jaw
            lk(bm, col, [Y(24, 16, 0.23), Y(54, 42, 0.262), X(0.190, -0.038, 1.290), X(0.196, -0.040, 1.190), X(0.186, -0.056, 1.105), X(0.162, -0.084, 1.045), X(0.136, -0.100, 1.030)], 0.044, 0.034)
            lk(bm, col, [Y(44, 24, 0.23), Y(70, 50, 0.255), X(0.196, -0.014, 1.270), X(0.208, -0.020, 1.160), X(0.214, -0.036, 1.080), X(0.206, -0.056, 1.024), X(0.186, -0.072, 1.006)], 0.040, 0.032)
            lk(bm, col, [Y(54, 30, 0.23), X(0.200, 0.000, 1.290), X(0.222, -0.006, 1.160), X(0.240, -0.020, 1.082), X(0.256, -0.034, 1.050), X(0.282, -0.040, 1.056)], 0.032, 0.026, WISP)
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
            hem = 0.858 + 0.120 * (2 * abs(d + 0.14 * (1 if i % 2 else -1))) ** 0.78 + 0.018 * math.sin(i * 2.4)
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
        # waves that leave the mass: out, back and up, each thinning to a point
        HOOK = taper(0.35, 0.38, 0.34, 0.95)
        for s in (-1, 1):
            for az, z0, z1, w, out, up, rad, side in ((84, 1.350, 1.205, 0.034, 0.070, 0.036, 0.9, 0.7), (93, 1.310, 1.095, 0.042, 0.094, 0.040, 0.8, 0.9), (102, 1.190, 0.985, 0.046, 0.088, 0.042, 0.8, 0.9), (110, 1.060, 0.885, 0.044, 0.064, 0.036, 0.7, 0.8),
                                                      (124, 1.240, 1.040, 0.044, 0.060, 0.026, 0.30, 1.0), (134, 1.080, 0.895, 0.046, 0.056, 0.022, 0.25, -1.0), (150, 1.200, 1.000, 0.044, 0.052, 0.022, 0.25, 1.0), (160, 1.030, 0.872, 0.044, 0.046, 0.018, 0.20, -1.0)):
                h = z0 - z1
                a_ = math.radians(az)
                d = (V((s * math.sin(a_), -math.cos(a_), 0)) * rad + V((s * math.cos(a_), math.sin(a_), 0)) * side).normalized()
                p = lambda da, t, q: hb(s * (az + da), z0 - h * t, q)
                end = p(3, 1.0, 1.00)
                lk(bm, col, [p(-5, 0.0, 0.90), p(-1, 0.35, 0.985), p(1, 0.72, 1.000), end + d * out * 0.30, end + d * out * 0.80 + V((0, 0, up * 0.22)), end + d * out * 1.15 + V((0, 0, up))], w, w * 0.60, HOOK, 40)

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
    for d in k.data:   # a walk makes it billow: lifted away from her back, its ends floating up
        x, y, z = d.co
        behind = smoothstep(-0.03, 0.10, y)
        t = smoothstep(1.40, 1.10, z) * behind
        f = smoothstep(1.20, 1.03, z) * (1 - behind)
        far = smoothstep(0.02, 0.26, y)
        q = math.hypot(x / max(0.01, at_z(B_X, z)), (y - 0.025 - 0.045 * smoothstep(1.16, 1.00, z)) / max(0.01, at_z(B_Y, z)))
        wisp = t * max(0.0, q - 1.02)
        ripple = math.sin((z - 0.85) * 21 + x * 6)
        d.co = V((x * (1 - 0.20 * t), y + t * (0.060 + 0.135 * far + 0.030 * ripple) + 0.13 * wisp + 0.020 * f, z + t * (0.030 * far + 0.10 * far * smoothstep(1.02, 0.86, z)) + 0.11 * wisp))

    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())

    def strokes(bm, col):
        for s in (-1, 1):
            for pts, w in (([(0.006, 1.478), (0.020, 1.455), (0.045, 1.418)], 0.0030), ([(0.030, 1.440), (0.058, 1.395), (0.068, 1.355)], 0.0034), ([(0.100, 1.425), (0.128, 1.370), (0.142, 1.310)], 0.0028),
                           ([(0.172, 1.130), (0.174, 1.095), (0.160, 1.060)], 0.0028), ([(0.178, 1.300), (0.182, 1.250), (0.190, 1.205)], 0.0026), ([(-0.004 if s > 0 else 0.012, 1.400), (0.004, 1.350), (0.006, 1.305)], 0.0026)):
                P = []
                for p in spline([V((s * x, 0, z)) for x, z in pts], 22):
                    hit = tree.ray_cast(V((p.x, -1, p.z)), V((0, 1, 0)))
                    if hit[0] and hit[0].y < 0.02:
                        P.append(hit[0] + hit[1] * 0.0006)
                if len(P) > 8:
                    W = [w * 0.5 * (0.15 + 0.85 * math.sin(math.pi * i / (len(P) - 1))) for i in range(len(P))]
                    tube(bm, col, P, W, W, lambda t, q: PEN, lambda p: (0, -1, 0), len(P) - 1, 6)
            P = []   # a small worried brow, drawn over her hair as in the sketches
            for p in spline([V((s * x, 0, z)) for x, z in ((0.036, 1.320), (0.048, 1.327), (0.064, 1.320), (0.080, 1.306))], 26):
                hit = [h for h in (q_.ray_cast(V((p.x, -1, p.z)), V((0, 1, 0))) for q_ in (tree, HEAD_TREE[0])) if h[0]]
                h = min(hit, key=lambda h: h[0].y)
                if P and abs(h[0].y - P[-1].y) > 0.008:   # (off the edge of her fringe: stop there)
                    break
                P.append(h[0] + V((0, -0.0015, 0)))
            tube(bm, col, P, [0.0026 * math.sin(math.pi * min(1, i / (len(P) - 1) * 0.9 + 0.1)) ** 0.7 + 0.0002 for i in range(len(P))], [0.0016] * len(P), lambda t, q: LINE, lambda p: (0, -1, 0), len(P) - 1, 8)
    lines = part("Plain_HairLines", strokes)

    def curl(bm, col):   # the tuft: a plump crescent, winding round a little so it hooks over from every side
        P = [(0.004, -0.020, 1.455), (-0.018, -0.010, 1.494), (-0.039, -0.022, 1.538), (-0.025, -0.052, 1.582), (0.010, -0.064, 1.599), (0.042, -0.042, 1.579), (0.044, -0.018, 1.554)]
        W = [0.0085 + 0.0135 * math.sin(math.pi * min(1, (i / 40) ** 1.05)) ** 1.2 for i in range(41)]
        W = [w * (1 if i < 26 else max(0.03, 1 - ((i - 26) / 14) ** 1.6)) for i, w in enumerate(W)]
        tube(bm, col, P, W, [w * 0.95 for w in W], lambda t, s: mix(HAIR, SHADE, 0.5 if s < -0.4 else 0), lambda p: (0.3, -1, 0.2), 44, 18)
    return [o, lines, part("Curl", curl)]


def ears():   # pointed, swept back a little so they look like ears from the side too
    def f(bm, col):
        W = taper(0.75, 0.25, 0.30, 0.95)
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            tube(bm, col, [X(0.184, -0.040, 1.240), X(0.226, -0.046, 1.236), X(0.260, -0.030, 1.218), X(0.290, 0.004, 1.194)], [0.031 * w for w in W], [0.015 * w for w in W],
                 lambda t, q: mix(SKIN, PEACH, 0.34 if q > 0.50 and 0.15 < t < 0.80 else 0.0), lambda p: (0.60 * s, -1, 0.10), 30, 18)
    return [part("Ears", f)]


_leg = leg


def leg(s, squash):   # as before, plus "Knock": her knee tucks in, her foot stands out to the side with its toes turned in
    ps = _leg(s, squash)
    low = lambda z: z if z < 0.07 else 0.07 + (z - 0.07) * squash
    knee, hip = low(0.315), low(0.56)
    for o in ps:
        k = o.shape_key_add(name="Knock", from_mix=False)
        for d in k.data:
            x, y, z = d.co
            t = smoothstep(hip, knee, z) if z > knee else smoothstep(0.02, 1.0, (z - 0.05) / (knee - 0.05))
            out = smoothstep(knee, 0.08, z)
            a = s * math.radians(-24) * smoothstep(knee * 0.8, 0.08, z)
            px, py = x - s * LEG, y
            d.co = V((s * LEG + px * math.cos(a) - py * math.sin(a) + s * (0.034 * out - 0.040 * t), px * math.sin(a) + py * math.cos(a) - 0.030 * t, z))
    return ps


girl("g2", big=1.30, squash=0.66, wide=1.06)
