"""Concept only (not in the game): 3D drafts of the owner's sheepy girl, measured off the drawing.
  a: as drawn. b: shorter and rounder, little hands, for playing in the garden. c: woolly cloud hair and the dinos' eyes.
Run: blender -b --factory-startup --python concepts/sheepy_girl/make_sheepy.py   (-- --only=a)
show_sheepy.gd photographs them in the game's own look."""
import os, sys
MINE = os.path.dirname(os.path.abspath(__file__))
_r = os.path.join(MINE, "..", "..", "godot", "tools", "make_rivals.py")
_s = open(_r, encoding="utf-8").read()
__file__ = os.path.abspath(_r)
exec(compile(_s[:_s.index('ALL = {"burr"')], _r, "exec"))
OUT = os.path.join(MINE, "models")


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


SKIN, BLUSH = rgb("#f0e2d5"), rgb("#eab5a8")
HAIR, SHADE, SHINE = rgb("#d8b9a2"), rgb("#bd967d"), rgb("#fff0cf")
HORN, HORN2, HORN3 = rgb("#8f7062"), rgb("#6b5147"), rgb("#ab8a7a")
KNIT, KNIT2 = rgb("#ece0ce"), rgb("#d6c3a6")
ROSE, ROSE2 = rgb("#d08c90"), rgb("#ad6873")
SOCK, SHOE, SHOE2 = rgb("#c9bab4"), rgb("#846a5d"), rgb("#5f4a41")
DARK, BROWN, BROWN2, EYEW = rgb("#2a1917"), rgb("#4d2f2b"), rgb("#9c6e60"), rgb("#fffdf8")
HC = Vector((0, 0.0, 1.43))          # the middle of her head
HR = Vector((0.236, 0.200, 0.222))   # …and how far out her skin is
V = Vector


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def spline(P, n):
    """n + 1 points along a smooth curve through P."""
    P = [V(p) for p in P]
    Q = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(n + 1):
        t = i / n * (len(P) - 1)
        k = min(int(t), len(P) - 2)
        t -= k
        a, b, c, d = Q[k:k + 4]
        out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def along(vals, t):
    """A smooth value from a list spread evenly over 0 … 1."""
    x = t * (len(vals) - 1)
    k = min(int(x), len(vals) - 2)
    s = x - k
    s = s * s * (3 - 2 * s)
    return vals[k] + (vals[k + 1] - vals[k]) * s


def tube(bm, col, P, wide, thick, color, out=None, n=16, seg=14, ribs=0, rib=0.0, wave=0.0, ph=0.0):
    """A closed tube along P, as wide and thick as the lists say; out(p): which way its flat side faces.
    color(t, side): t along it, side -1 (under) to 1 (on top)."""
    C = spline(P, n)
    if wave:
        W = []
        for i, p in enumerate(C):
            t = i / n
            d = (C[min(i + 1, n)] - C[max(i - 1, 0)]).normalized()
            o = V(out(p)).normalized()
            q = math.tau * 1.5 * t + ph
            W.append(p + (d.cross(o) * math.sin(q) + o * 0.5 * math.cos(q)) * wave * smoothstep(0.2, 0.7, t))
        C = W
    rings = []
    last = None
    for i, p in enumerate(C):
        t = i / n
        d = (C[min(i + 1, n)] - C[max(i - 1, 0)]).normalized()
        o = V(out(p)) if out else (last if last else d.orthogonal())
        o = (o - d * o.dot(d)).normalized()
        last = o
        s = d.cross(o)
        w, h = along(wide, t), along(thick, t)
        ring = []
        for k in range(seg):
            a = math.tau * k / seg
            r = 1 + (rib * math.cos(a * ribs) if ribs else 0)
            v = bm.verts.new(p + (s * math.cos(a) * w + o * math.sin(a) * h) * r)
            v[col] = tuple(color(t, math.sin(a))) + (1.0,)
            ring.append(v)
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])


def grid(bm, col, f, nu, nv, color, loop=True):
    """An open sheet from f(u, v), u going all the way round when loop."""
    g = []
    for j in range(nv + 1):
        row = []
        for i in range(nu + (0 if loop else 1)):
            v = bm.verts.new(f(i / nu, j / nv))
            v[col] = tuple(color(i / nu, j / nv)) + (1.0,)
            row.append(v)
        g.append(row)
    m = len(g[0])
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((g[j][i], g[j][(i + 1) % m], g[j + 1][(i + 1) % m], g[j + 1][i]))
    return g


# ---- Her head ----

def toward(az, pol):   # (degrees: round from the front, toward her left; and down from the top)
    a, p = math.radians(az), math.radians(pol)
    return V((math.sin(p) * math.sin(a), -math.sin(p) * math.cos(a), math.cos(p)))


def skin_at(d):
    """Her face: round cheeks, a small soft chin, flatter in front."""
    low = max(0.0, -d.z)
    x = HR.x * (1 + 0.10 * math.exp(-((d.z + 0.38) / 0.30) ** 2) - 0.10 * low ** 3)
    return HC + V((d.x * x, d.y * HR.y * (1 - 0.05 * max(0.0, -d.y)), d.z * HR.z))


def on_face(x, z, off=0.0):
    """The spot on the front of her face at (x, z)."""
    lo, hi = -0.28, 0.0
    c = (z - HC.z) / HR.z
    low = max(0.0, -c)
    rx = HR.x * (1 + 0.10 * math.exp(-((c + 0.38) / 0.30) ** 2) - 0.10 * low ** 3)
    y = math.sqrt(max(0.0, 1 - c * c - (x / rx) ** 2))
    p = V((x, -y * HR.y * (1 - 0.05 * y), z))
    n = V((x / rx ** 2, -y / HR.y, (z - HC.z) / HR.z ** 2)).normalized()
    return p + n * off


def decal(bm, col, pts, off, color, rings=5):
    """A flat shape on her face (points round its edge), colored by height in it (0 low, 1 high)."""
    c = sum((V((x, 0, z)) for x, z in pts), V()) / len(pts)
    z0, z1 = min(z for _, z in pts), max(z for _, z in pts)
    def at(x, z):
        v = bm.verts.new(on_face(x, z, off))
        v[col] = tuple(color((z - z0) / max(1e-5, z1 - z0))) + (1.0,)
        return v
    mid = at(c.x, c.z)
    prev = None
    for r in range(1, rings + 1):
        k = r / rings
        ring = [at(c.x + (x - c.x) * k, c.z + (z - c.z) * k) for x, z in pts]
        for i in range(len(pts)):
            j = (i + 1) % len(pts)
            if prev:
                bm.faces.new((prev[i], ring[i], ring[j], prev[j]))
            else:
                bm.faces.new((mid, ring[i], ring[j]))
        prev = ring


def line_on(bm, col, pts, wide, off, color, n=20):
    """A brush stroke on her face."""
    C = spline([V((x, 0, z)) for x, z in pts], n)
    L = []
    for i, p in enumerate(C):
        d = (C[min(i + 1, n)] - C[max(i - 1, 0)]).normalized()
        s = V((-d.z, 0, d.x))
        w = along(wide, i / n) * 0.5
        row = []
        for k in (-1, 0, 1):
            q = p + s * w * k
            v = bm.verts.new(on_face(q.x, q.z, off))
            v[col] = tuple(color) + (1.0,)
            row.append(v)
        L.append(row)
    for a, b in zip(L, L[1:]):
        for k in (0, 1):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))


def oval(cx, cz, rx, rz, e=2.0, n=28):
    out = []
    for i in range(n):
        a = math.tau * i / n
        c, s = math.cos(a), math.sin(a)
        out.append((cx + rx * math.copysign(abs(c) ** (2 / e), c), cz + rz * math.copysign(abs(s) ** (2 / e), s)))
    return out


def head(dino_eyes_, eye):
    made = []
    made.append(part("Head", lambda bm, col: grid(bm, col, lambda u, v: skin_at(toward(u * 360, 0.5 + v * 179)), 40, 26, lambda u, v: SKIN)))
    ex, ez, k = 0.100, 1.374, eye

    def draw(bm, col):
        for s in (-1, 1):
            X = lambda x: s * (ex + x * k)   # (x: outward)
            Z = lambda z: ez + z * k
            flip = lambda pts: [(X(x), Z(z)) for x, z in pts]
            decal(bm, col, oval(s * 0.140, 1.306, 0.032, 0.016), 0.0025, lambda h: BLUSH)
            if dino_eyes_:   # a tall dark bean with a glint, like the dinos'
                decal(bm, col, flip(oval(0, 0.0, 0.025, 0.041, 2.2)), 0.006, lambda h: mix(rgb("#4a302f"), rgb("#171019"), h * 1.8))
                decal(bm, col, oval(X(-0.004) - 0.005, Z(0.019), 0.0085 * k, 0.011 * k), 0.009, lambda h: EYEW)
                line_on(bm, col, flip([(0.018, 0.034), (0.032, 0.036), (0.045, 0.045)]), [0.010 * k, 0.007 * k, 0.001], 0.0075, DARK)
                continue
            decal(bm, col, flip([(-0.040, -0.024), (-0.046, 0.0), (-0.040, 0.028), (-0.018, 0.045), (0.012, 0.047), (0.036, 0.033), (0.045, 0.008), (0.040, -0.020), (0.022, -0.040), (-0.004, -0.045), (-0.026, -0.040)]), 0.003, lambda h: EYEW)
            decal(bm, col, flip(oval(-0.005, 0.0, 0.0310, 0.0435, 2.4)), 0.005, lambda h: mix(BROWN2, BROWN, (h - 0.15) * 2.2))
            decal(bm, col, flip(oval(-0.006, 0.012, 0.0155, 0.022)), 0.0065, lambda h: DARK)
            decal(bm, col, oval(X(-0.006) - 0.010, Z(0.022), 0.0085 * k, 0.010 * k), 0.008, lambda h: EYEW)
            decal(bm, col, oval(X(-0.006) + 0.010, Z(-0.020), 0.005 * k, 0.005 * k), 0.008, lambda h: SHINE)
            line_on(bm, col, flip([(-0.050, 0.014), (-0.040, 0.034), (-0.014, 0.050), (0.016, 0.050), (0.041, 0.034), (0.051, 0.010), (0.060, 0.002)]), [0.004 * k, 0.010 * k, 0.014 * k, 0.015 * k, 0.015 * k, 0.012 * k, 0.002], 0.007, DARK, 26)
            line_on(bm, col, flip([(0.043, 0.026), (0.057, 0.026), (0.067, 0.032)]), [0.008 * k, 0.006 * k, 0.001], 0.0072, DARK, 8)
            line_on(bm, col, flip([(0.016, -0.044), (0.034, -0.034), (0.046, -0.020)]), [0.002, 0.005 * k, 0.003], 0.0065, DARK, 8)
            line_on(bm, col, flip([(-0.022, 0.066), (0.006, 0.076), (0.034, 0.066)]), [0.001, 0.004, 0.001], 0.0045, mix(HAIR, HORN, 0.8), 10)   # (the fold over it)
        line_on(bm, col, [(-0.024, 1.2870), (-0.008, 1.2790), (0.010, 1.2800), (0.027, 1.2920)], [0.003, 0.0085, 0.0085, 0.003], 0.004, rgb("#6a3a35"), 14)
    o = part("Plain_Face", draw)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.normal_update()
    bmesh.ops.reverse_faces(bm, faces=[g for g in bm.faces if g.normal.y > 0])
    bm.to_mesh(o.data)
    bm.free()
    made.append(o)
    h = made[0].data
    N = []
    for v in h.vertices:
        d = (v.co - HC).normalized()
        N.append(v.normal.lerp(V((0, -0.75, 0.66)), 0.85 * smoothstep(0.05, 0.55, -d.y)).normalized())
    h.normals_split_custom_set_from_vertices(N)
    return made


def hair_out(p):
    return (V(p) - HC)


def hair_color(t, side, deep=0.55):
    return mix(mix(HAIR, SHADE, 0.55 if side < -0.35 else 0.0), SHADE, max(0.0, t - deep) * 1.3)


def lay(az, pol, up):   # a spot just off her head
    d = toward(az, pol)
    return HC + V((d.x * HR.x, d.y * HR.y, d.z * HR.z)) * (1 + up)


def hair_long():
    """As drawn: a parted fringe, long side locks, and a big soft mass behind with flicked-out ends."""
    def cap(bm, col):
        def edge(az):   # how far down it comes (degrees)
            a = abs((az + 180) % 360 - 180)
            return 52 + 78 * smoothstep(38, 92, a)
        def f(u, v):
            az = u * 360
            e = edge(az)
            if v < 0.86:
                return lay(az, e * v / 0.86, 0.13)
            return lay(az, e, 0.13 - 0.15 * (v - 0.86) / 0.14)
        grid(bm, col, f, 48, 16, lambda u, v: HAIR)
        # A soft shell behind, filling in under the locks.
        def g(u, v):
            a = math.radians(-98 + 196 * u)   # (round the back)
            z = 1.50 - 0.52 * v
            r = 0.215 + 0.05 * math.sin(math.pi * min(1, v * 1.2)) + 0.03 * v
            return V((math.sin(a) * r * 1.18, 0.03 + math.cos(a) * r * 0.90, z))
        def h(u, v):
            return V((0, 0.02, 0)) + (g(u, v) - V((0, 0.02, 0))) * 1.0
        a = grid(bm, col, g, 28, 12, lambda u, v: mix(SHADE, HORN3, 0.15 + 0.3 * v), loop=False)
        b = grid(bm, col, lambda u, v: V((g(u, v).x * 0.86, g(u, v).y * 0.84, g(u, v).z)), 28, 12, lambda u, v: HORN3, loop=False)
        for j in range(12):
            bm.faces.new((a[j][0], b[j][0], b[j + 1][0], a[j + 1][0]))
            bm.faces.new((a[j][-1], a[j + 1][-1], b[j + 1][-1], b[j][-1]))
        for i in range(28):
            bm.faces.new((a[-1][i], b[-1][i], b[-1][i + 1], a[-1][i + 1]))
    def lock(bm, col, P, w, th, deep=0.55, n=20, wave=0.0, ph=0.0):
        tube(bm, col, P, [w * k for k in (0.40, 0.85, 1.0, 1.0, 0.72, 0.03)], [th * k for k in (0.5, 0.9, 1.0, 1.0, 0.7, 0.05)], lambda t, s: hair_color(t, s, deep), hair_out, n, wave=wave, ph=ph)
    def fringe(bm, col):   # parted, with one lock in the middle, sweeping out to the sides
        for az, pol, w, up in (([-4, -8, -10, -4], (12, 42, 68, 93), 0.066, 0.17), ([8, 16, 22, 20], (12, 42, 66, 90), 0.068, 0.165),
                ([-18, -30, -42, -50], (12, 42, 68, 99), 0.074, 0.16), ([24, 38, 50, 58], (12, 42, 68, 99), 0.074, 0.16)):
            lock(bm, col, [lay(az[0], pol[0], 0.10), lay(az[1], pol[1], up - 0.02), lay(az[2], pol[2], up + 0.02), lay(az[3], pol[3], up - 0.03)], w, 0.030, 0.75)
    def sides(bm, col):
        for s in (-1, 1):
            X = lambda x, y, z: V((s * x, y, z))
            lock(bm, col, [X(0.150, -0.09, 1.62), X(0.232, -0.120, 1.52), X(0.262, -0.120, 1.40), X(0.252, -0.135, 1.29), X(0.215, -0.170, 1.20), X(0.222, -0.190, 1.12)], 0.056, 0.038, 0.5, 22, 0.016, 0.5)
            lock(bm, col, [X(0.190, -0.04, 1.60), X(0.262, -0.060, 1.48), X(0.285, -0.060, 1.34), X(0.318, -0.075, 1.22), X(0.322, -0.105, 1.10), X(0.268, -0.125, 1.02)], 0.076, 0.052, 0.45, 22, 0.020, 2.2)
            lock(bm, col, [X(0.235, -0.01, 1.42), X(0.285, -0.020, 1.30), X(0.360, -0.035, 1.215), X(0.450, -0.060, 1.205), X(0.540, -0.070, 1.262)], 0.064, 0.042, 0.5, 18)   # a flick
            lock(bm, col, [X(0.235, 0.05, 1.38), X(0.300, 0.045, 1.22), X(0.365, 0.030, 1.08), X(0.425, 0.010, 0.985), X(0.510, 0.0, 0.985)], 0.080, 0.052, 0.35, 18)   # and a lower one
    def back(bm, col):
        for i, az in enumerate((84, 108, 132, 156, 180, 204, 228, 252, 276)):
            d = toward(az, 90)
            side = abs(d.x)
            low = 0.935 + 0.06 * (i % 2)
            r = lambda q: V((d.x * 0.262 * q * (1 + 0.10 * side), 0.02 + (d.y * 0.215 * q), 0))
            P = [lay(az, 30, 0.04), lay(az, 62, 0.11), r(1.10) + V((0, 0, 1.40)), r(1.22) + V((0, 0, 1.24)), r(1.36) + V((0, 0, 1.10)), r(1.42) + V((0, 0, low + 0.06)), r(1.58) + V((0, 0, low - 0.03))]
            lock(bm, col, P, 0.092, 0.064, 0.45, 24, 0.020, i * 1.9)
    made = [part("Hair", lambda bm, col: (cap(bm, col), fringe(bm, col))), part("HairSides", sides), part("HairBack", back)]
    return made + shine(made[:2], [(-0.150, 1.600, -0.182, 1.545, 0.020), (-0.118, 1.604, -0.140, 1.566, 0.013), (-0.030, 1.622, -0.040, 1.580, 0.014), (0.100, 1.612, 0.126, 1.562, 0.020), (0.150, 1.590, 0.166, 1.556, 0.013),
                                   (-0.262, 1.330, -0.270, 1.270, 0.018), (0.262, 1.335, 0.272, 1.270, 0.018), (0.235, 1.300, 0.240, 1.262, 0.012)])


def shine(hair, spots):
    """Soft strokes of light painted on the hair, wherever it's nearest the front."""
    from mathutils.bvhtree import BVHTree
    trees = [BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get()) for o in hair]
    def on(x, z):
        best = None
        for t in trees:
            p, n, _, _ = t.ray_cast(V((x, -2, z)), V((0, 1, 0)))
            if p and (best is None or p.y < best.y):
                best = p
        return best + V((0, -0.004, 0)) if best else None
    def f(bm, col):
        for x0, z0, x1, z1, w in spots:
            a, b = V((x0, 0, z0)), V((x1, 0, z1))
            q = V((-(b - a).z, 0, (b - a).x)).normalized()
            rows = []
            for i in range(13):
                t = i / 12
                h = w * 0.5 * math.sin(math.pi * t) ** 0.7
                p = a.lerp(b, t) + q * 0.010 * math.sin(math.pi * t)
                row = [on((p + q * h * k).x, (p + q * h * k).z) for k in (-1, 0, 1)]
                rows.append([bm.verts.new(r) for r in row] if all(row) else None)
            for r0, r1 in zip(rows, rows[1:]):
                if r0 and r1:
                    for k in (0, 1):
                        bm.faces.new((r0[k], r1[k], r1[k + 1], r0[k + 1]))
        for v in bm.verts:
            v[col] = tuple(rgb("#f6e4c2")) + (1.0,)
    o = part("Plain_Shine", f)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.normal_update()
    bmesh.ops.reverse_faces(bm, faces=[g for g in bm.faces if g.normal.y > 0])
    bm.to_mesh(o.data)
    bm.free()
    return [o]


def hair_wool():
    """Cloud hair: soft round puffs, each lighter on top, like the clouds of leaves on the trees."""
    def puff(bm, col, p, r):
        c = V(p)
        _colored(bm, col, lambda q: mix(SHADE, HAIR, smoothstep(-0.75, 0.15, (q.z - c.z) / r)), lambda: add_ball(bm, c, V((0, 0, 1)), r, 18, 11))
    def f(bm, col):
        grid(bm, col, lambda u, v: lay(u * 360, v * (48 + 82 * smoothstep(38, 92, abs((u * 360 + 180) % 360 - 180))), 0.10), 48, 14, lambda u, v: SHADE)
        puff(bm, col, lay(180, 8, 0.06), 0.125)
        for i in range(8):
            puff(bm, col, lay(22 + i * 45, 40, 0.10), 0.112 + 0.012 * (i % 2))
        for i in range(6):   # round the sides and back, never in rows
            az = 82 + i * 39.2
            puff(bm, col, lay(az, 68 + 9 * (i % 2), 0.15), 0.122 - 0.014 * (i % 2))
        for i in range(5):
            d = toward(102 + i * 39, 90)
            puff(bm, col, V((d.x * 0.248, 0.03 + d.y * 0.205, 1.335 - 0.050 * (i % 2))), 0.116 + 0.012 * (i % 2))
        for i in range(4):
            d = toward(121 + i * 39, 90)
            puff(bm, col, V((d.x * 0.215, 0.05 + d.y * 0.19, 1.185 + 0.045 * (i % 2))), 0.104 - 0.016 * (i % 2))
        for i, (x, z, r) in enumerate(((-0.178, 1.505, 0.062), (-0.098, 1.548, 0.066), (-0.008, 1.535, 0.070), (0.086, 1.552, 0.064), (0.170, 1.510, 0.064))):   # the fringe
            puff(bm, col, on_face(x, z, 0.012), r)
        for s in (-1, 1):   # a bunch over each shoulder
            for x, y, z, r in ((0.262, -0.050, 1.405, 0.078), (0.300, -0.070, 1.300, 0.092), (0.325, -0.060, 1.180, 0.098), (0.270, -0.110, 1.190, 0.076), (0.300, -0.085, 1.070, 0.080), (0.290, -0.090, 0.985, 0.052)):
                puff(bm, col, (s * x, y, z), r)
    return [part("HairWool", f)]


def ahoge(wool):
    def f(bm, col):
        if wool:   # a little curl of wool
            P = [(0.0, 0.0, 1.74), (0.012, -0.01, 1.84), (-0.045, -0.02, 1.905), (-0.110, -0.02, 1.870), (-0.100, -0.02, 1.805), (-0.055, -0.02, 1.820)]
            tube(bm, col, P, [0.026, 0.026, 0.026, 0.024, 0.020, 0.010], [0.024, 0.024, 0.024, 0.022, 0.018, 0.010], lambda t, s: HAIR, lambda p: (0, -1, 0), 22)
            return
        P = [(-0.045, -0.02, 1.665), (-0.070, -0.03, 1.720), (-0.125, -0.04, 1.755), (-0.120, -0.045, 1.800), (-0.075, -0.045, 1.825), (-0.018, -0.045, 1.832)]
        tube(bm, col, P, [0.012, 0.020, 0.034, 0.040, 0.032, 0.002], [0.010, 0.014, 0.020, 0.022, 0.018, 0.002], lambda t, s: hair_color(t, s, 0.9), lambda p: (0, -1, 0), 20)
    return [part("Curl", f)]


def horns(big=1.0, out=0.0):
    def f(bm, col):
        for s in (-1, 1):
            C = V((s * (0.284 + out), -0.030 - out * 0.6, 1.560))
            turn = math.radians(52)   # (they curl round this)
            n, seg = 54, 16
            P = []
            for i in range(n + 1):
                t = i / n
                a = math.radians(128 - 385 * t)   # (up and over, back, down, and forward again)
                r = 0.088 * big * (1 - 0.34 * t)
                x, y = 0.170 * t - 0.045, math.cos(a) * r   # (out from its flat side, and toward the back)
                P.append(C + V((s * (x * math.cos(turn) + y * math.sin(turn)), y * math.cos(turn) - x * math.sin(turn), math.sin(a) * r)))
            rings = []
            for i, p in enumerate(P):
                t = i / n
                d = (P[min(i + 1, n)] - P[max(i - 1, 0)]).normalized()
                o = V((s * math.cos(turn), -math.sin(turn), 0))
                o = (o - d * o.dot(d)).normalized()
                q = d.cross(o)
                x = (t * 8.5) % 1.0
                groove = math.exp(-((x - 0.5) / 0.10) ** 2) if t < 0.93 else 0.0
                w = 0.052 * big * (1 - t) ** 0.55 * (1 - 0.10 * groove) + 0.002
                ring = []
                for k in range(seg):
                    b = math.tau * k / seg
                    v = bm.verts.new(p + (o * math.cos(b) + q * math.sin(b)) * w)
                    v[col] = mix(mix(HORN, HORN3, t * 0.7), HORN2, groove) + (1.0,)
                    ring.append(v)
                rings.append(ring)
            for a, b in zip(rings, rings[1:]):
                for k in range(seg):
                    bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
            bm.faces.new(rings[0])
            bm.faces.new(rings[-1])
    return [part("Horns", f)]


def ears(out=0.0):
    """Soft sheep ears, hanging out from under the horns."""
    def f(bm, col):
        for s in (-1, 1):
            X = lambda x, y, z: V((s * (x + out), y, z))
            P = [X(0.205, -0.030, 1.435), X(0.262, -0.050, 1.425), X(0.318, -0.062, 1.392), X(0.352, -0.064, 1.345)]
            tube(bm, col, P, [0.024, 0.050, 0.054, 0.005], [0.016, 0.022, 0.018, 0.003], lambda t, q: mix(HAIR, BLUSH, 0.8 if q > 0.45 and 0.15 < t < 0.9 else 0.0), lambda p: (0.2 * s, -1, 0.35), 16)
    return [part("Ears", f)]


# ---- Her clothes ----

def knit_ring(bm, col, at, r0, r1, z0, z1, ribs=26):
    """A ribbed band, rounded over at both ends: at(angle, r, z) -> a point."""
    prof = [(-0.3, 0.86), (0.0, 0.97), (0.18, 1.04), (0.5, 1.05), (0.82, 1.03), (1.0, 0.95), (1.25, 0.80)]
    g = []
    n = ribs * 6
    for t, k in prof:
        row = []
        for i in range(n):
            q = math.cos(math.tau * i / 6)
            tt = max(0.0, min(1.0, t))
            v = bm.verts.new(at(math.tau * i / n, (r0 + (r1 - r0) * tt) * k * (1 + 0.022 * q), z0 + (z1 - z0) * tt))
            v[col] = mix(KNIT2, KNIT, 0.5 + 0.9 * q) + (1.0,)
            row.append(v)
        g.append(row)
    for a, b in zip(g, g[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))


def clothes(hands, puff):
    made = []
    PROF = [(1.175, 0.062, 0.058), (1.160, 0.100, 0.082), (1.130, 0.138, 0.104), (1.06, 0.160, 0.122), (0.95, 0.180, 0.138), (0.84, 0.198, 0.152), (0.765, 0.206, 0.158), (0.725, 0.196, 0.150), (0.700, 0.170, 0.130)]

    def body(bm, col):
        n = 40
        def f(u, v):
            a = math.tau * u
            z, rx, ry = (along([p[k] for p in PROF], v) for k in range(3))
            fold = 1 + 0.018 * math.sin(a * 5 + 1) * smoothstep(1.0, 0.78, z) * smoothstep(0.70, 0.76, z)
            return V((math.sin(a) * rx * fold, -math.cos(a) * ry * fold, z))
        grid(bm, col, f, n, 24, lambda u, v: KNIT)
        knit_ring(bm, col, lambda a, r, z: V((math.sin(a) * r, -math.cos(a) * r * 0.77, z)), 0.196, 0.202, 0.728, 0.668, 24)
    made.append(part("Sweater", body))

    def sleeves(bm, col):
        for s in (-1, 1):
            k = puff - 1
            P = [V((s * 0.100, 0.0, 1.110)), V((s * (0.190 + 0.03 * k), -0.004, 1.020)), V((s * (0.272 + 0.14 * k), -0.010, 0.915)), V((s * (0.338 + 0.24 * k), -0.022, 0.800)), V((s * (0.366 + 0.28 * k), -0.035, 0.705))]
            tube(bm, col, P, [0.050, 0.068, 0.090 * puff, 0.112 * puff, 0.066], [0.054, 0.068, 0.086 * puff, 0.102 * puff, 0.060], lambda t, q: mix(KNIT, KNIT2, 0.5 * smoothstep(0.90, 1.0, t)), lambda p: (0, -1, 0), 22, 22)
            d = (P[-1] - P[-2]).normalized()
            e1 = V((0, -1, 0)); e1 = (e1 - d * e1.dot(d)).normalized(); e2 = d.cross(e1)
            base = P[-1] - d * 0.012
            knit_ring(bm, col, lambda a, r, z: base + (e1 * math.cos(a) + e2 * math.sin(a)) * r + d * z, 0.064, 0.058, 0.0, 0.058, 13)
            _colored(bm, col, rgb("#b9a488"), lambda: add_ball(bm, base + d * 0.040, d, 0.056, 16, 8, 0.35))
    made.append(part("Sleeves", sleeves))
    if hands:
        def paws(bm, col):
            for s in (-1, 1):
                c = V((s * 0.378, -0.044, 0.612))
                tube(bm, col, [V((s * 0.372, -0.038, 0.66)), c, V((s * 0.380, -0.052, 0.560))], [0.030, 0.040, 0.014], [0.026, 0.032, 0.012], lambda t, q: SKIN, lambda p: (s, 0, 0), 10, 12)
                tube(bm, col, [V((s * 0.366, -0.055, 0.635)), V((s * 0.359, -0.083, 0.610)), V((s * 0.359, -0.092, 0.588))], [0.014, 0.014, 0.007], [0.014, 0.014, 0.007], lambda t, q: SKIN, None, 8, 10)
        made.append(part("Hands", paws))

    def collar(bm, col):
        n, N = 96, 12
        def f(u, v, up):
            a = math.tau * u
            r = 0.058 + (0.112 + 0.036 * (abs(math.sin(a * N / 2)) ** 0.7)) * v
            front = math.exp(-((math.atan2(math.sin(a), math.cos(a))) / 0.16) ** 2)
            z = 1.196 - 0.045 * v ** 1.1 - 0.052 * v ** 2.4 - 0.040 * front * (1 - v) ** 1.5
            return V((math.sin(a) * r * 1.06, -math.cos(a) * r * 0.92, z + up))
        a = grid(bm, col, lambda u, v: f(u, v, 0.008), n, 9, lambda u, v: mix(rgb("#fffaf0"), KNIT2, 0.35 * smoothstep(0.8, 1.0, v)))
        b = grid(bm, col, lambda u, v: f(u, v, -0.010), n, 9, lambda u, v: KNIT2)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[-1][i], a[-1][j], b[-1][j], b[-1][i]))
            bm.faces.new((a[0][i], b[0][i], b[0][j], a[0][j]))
    made.append(part("Collar", collar))

    def bow(bm, col):
        c = V((0, -0.176, 1.098))
        face = lambda p: (0, -1, 0.15)
        for s in (-1, 1):
            tube(bm, col, [c, c + V((s * 0.040, -0.012, 0.014)), c + V((s * 0.080, -0.006, -0.004)), c + V((s * 0.092, 0.004, -0.018))], [0.012, 0.030, 0.038, 0.016], [0.010, 0.016, 0.014, 0.008], lambda t, q: mix(ROSE2, ROSE, 0.25 + t * 2), face, 12, 12)
            tube(bm, col, [c, c + V((s * 0.022, -0.008, -0.050)), c + V((s * 0.040, -0.006, -0.105)), c + V((s * 0.050, -0.010, -0.145))], [0.008, 0.014, 0.019, 0.022], [0.006, 0.006, 0.006, 0.005], lambda t, q: mix(ROSE2, ROSE, 0.4 + t * 2), face, 10, 10)
        tube(bm, col, [c + V((0, -0.010, 0.020)), c + V((0, -0.018, 0)), c + V((0, -0.010, -0.022))], [0.012, 0.018, 0.012], [0.010, 0.014, 0.010], lambda t, q: ROSE, face, 8, 12)
    made.append(part("Bow", bow))

    def skirt(bm, col):
        N, n = 10, 120
        def f(u, v, k):
            a = math.tau * u
            p = abs(math.sin(a * N / 2 + math.pi / 2))   # (0 in the creases between its panels)
            puff = p ** 0.55
            r = 0.170 + 0.150 * math.sin(min(1.0, v) * math.pi / 2) ** 0.85 + 0.022 * (puff - 0.6) * v
            z = 0.712 - (0.222 + 0.030 * puff) * v
            return V((math.sin(a) * r * k, -math.cos(a) * r * 0.80 * k, z))
        def c(u, v):
            p = abs(math.sin(math.tau * u * N / 2 + math.pi / 2))
            return mix(ROSE2, ROSE, 0.15 + p * 3.5)
        a = grid(bm, col, lambda u, v: f(u, v, 1.0), n, 14, c)
        b = grid(bm, col, lambda u, v: f(u, v, 0.93), n, 14, lambda u, v: ROSE2)
        for i in range(n):
            bm.faces.new((a[-1][i], a[-1][(i + 1) % n], b[-1][(i + 1) % n], b[-1][i]))
    made.append(part("Skirt", skirt))
    return made


def legs():
    def skin(bm, col):
        for s in (-1, 1):
            tube(bm, col, [V((s * 0.082, 0, 0.60)), V((s * 0.080, -0.002, 0.45)), V((s * 0.078, -0.002, 0.30))], [0.070, 0.064, 0.060], [0.070, 0.064, 0.060], lambda t, q: SKIN, lambda p: (0, -1, 0), 8, 18)
        tube(bm, col, [V((0, 0, 1.24)), V((0, 0, 1.19)), V((0, 0, 1.13))], [0.052, 0.048, 0.056], [0.050, 0.046, 0.054], lambda t, q: SKIN, lambda p: (0, -1, 0), 6, 18)   # her neck
    def socks(bm, col):
        for s in (-1, 1):
            n = 40
            def f(u, v):
                a = math.tau * u
                wave = 0.006 * math.sin(a * 3 + s)
                z = 0.335 - 0.205 * v + wave * (1 - v) ** 2
                r = along([0.068, 0.074, 0.078, 0.082, 0.086, 0.090, 0.080], v)
                return V((s * 0.080 + math.sin(a) * r, -0.006 - math.cos(a) * r, z))
            g = grid(bm, col, f, n, 20, lambda u, v: mix(SOCK, rgb("#b3a19b"), 0.5 * smoothstep(0.86, 1.0, v)))
            bm.faces.new(g[0])
            tube(bm, col, [V((s * 0.082, 0.015, 0.11)), V((s * 0.084, -0.070, 0.112)), V((s * 0.085, -0.125, 0.085))], [0.060, 0.064, 0.030], [0.058, 0.040, 0.026], lambda t, q: SOCK, lambda p: (0, 0, 1), 10, 16)
    def shoes(bm, col):
        for s in (-1, 1):
            c = V((s * 0.086, -0.050, 0.0))
            m = 40
            def f(u, v):   # a round toe, open on top
                a = math.tau * u
                top = along([0.0, 0.012, 0.045, 0.085, 0.108, 0.112], v)
                out = along([0.90, 1.0, 1.04, 0.98, 0.82, 0.70], v)
                fy = -math.cos(a)
                ln = 0.142 if fy < 0 else 0.118
                lift = 0.022 * max(0.0, -fy) ** 2 * smoothstep(0.55, 1.0, v)
                return c + V((math.sin(a) * 0.094 * out, fy * ln * out, top - lift * 0.9 + (0.030 * max(0.0, fy) ** 2 * smoothstep(0.6, 1.0, v))))
            g = grid(bm, col, f, m, 12, lambda u, v: SHOE2 if v < 0.2 else SHOE)
            bm.faces.new(g[0])
            bm.faces.new(g[-1])
            tube(bm, col, [c + V((-0.084, 0.010, 0.088)), c + V((-0.050, -0.010, 0.142)), c + V((0.0, -0.018, 0.160)), c + V((0.050, -0.010, 0.142)), c + V((0.084, 0.010, 0.088))], [0.018] * 5, [0.008] * 5, lambda t, q: SHOE, lambda p: V(p) - c, 18, 10)
            _colored(bm, col, rgb("#e7c58c"), lambda: add_ball(bm, c + V((s * 0.074, -0.014, 0.122)), V((s, -0.4, 0.5)).normalized(), 0.015, 10, 6, 0.6))
    return [part("Legs", skin), part("Socks", socks), part("Shoes", shoes)]


# ---- The three of them ----

HEADS = ("Head", "Plain_Face", "Hair", "HairSides", "HairBack", "HairWool", "Plain_Shine", "Curl", "Horns", "Ears")


def girl(name, head_k=1.0, tall=1.0, wide=1.0, wool=False, dino=False, hands=False, eye=1.0, size=1.0, puff=1.0):
    clear_scene()
    parts = head(dino, eye) + (hair_wool() if wool else hair_long()) + ahoge(wool) + horns(1.28 if wool else 1.18, 0.062 if wool else 0.0) + ears(0.140 if wool else 0.110) + clothes(hands, puff) + legs()
    neck = 1.190
    for o in parts:
        for v in o.data.vertices:
            p = v.co
            if o.name in HEADS:
                v.co = V((p.x * head_k, p.y * head_k, neck * tall + (p.z - neck) * head_k)) * size
            else:
                feet = o.name in ("Shoes",)
                z = p.z * tall if not feet else p.z * (0.5 + 0.5 * tall) * 1.0
                if o.name in ("Socks",):
                    z = p.z * tall + 0.02 * (1 - tall)
                v.co = V((p.x * wide, p.y * wide, z)) * size
    root = empty("Girl", (0, 0, 0))
    for o in parts:
        parent_keep(o, root)
    export(root, "girl_%s.glb" % name)


ALL = {
    "a": lambda: girl("a", head_k=1.12, eye=1.12, puff=1.42),
    "b": lambda: girl("b", head_k=1.24, tall=0.74, wide=1.04, hands=True, eye=1.08),
    "c": lambda: girl("c", head_k=1.24, tall=0.74, wide=1.04, hands=True, wool=True, dino=True, eye=1.10),
}
only = [a.split("=")[1].split(",") for a in sys.argv if a.startswith("--only=")]
for k in (only[0] if only else ALL):
    ALL[k]()
