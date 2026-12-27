"""Concept only (not in the game): two ideas each for a new Power rival (Briar,
Holly) and a new Fly rival (Edelweiss, Dandelion): the game's own triceratops
and flyno, dressed up. show_concept.gd photographs them. Uses make_rivals.py's
helpers.
Run: blender -b --factory-startup --python concepts/fly_power_rivals/make_concept.py
     (-- --only=briar,holly)
Parts ending in __a / __b / __c show in only one of a rival's looks."""
import os, random, sys
MINE = os.path.dirname(os.path.abspath(__file__))
_r = os.path.join(MINE, "..", "..", "godot", "tools", "make_rivals.py")
_s = open(_r, encoding="utf-8").read()
__file__ = os.path.abspath(_r)
exec(compile(_s[:_s.index('ALL = {"burr"')], _r, "exec"))
OUT = os.path.join(MINE, "models")

LEAF, LEAF2 = (0.24, 0.50, 0.33), (0.40, 0.66, 0.42)
BERRY, PEARL = (0.88, 0.16, 0.20), (0.99, 0.96, 0.93)
LEATHER, LEATHER2, BRASS = (0.50, 0.31, 0.20), (0.66, 0.45, 0.30), (0.90, 0.68, 0.30)
BLACK2 = (0.13, 0.10, 0.17)


def slab(bm, col, f, nu, nv, thick, color):
    """A closed sheet: f(u -1 … 1, v 0 … 1) -> a point; color(u, v)."""
    lay = []
    e = 0.01
    for off in (thick / 2, -thick / 2):
        g = []
        for j in range(nv + 1):
            row = []
            for i in range(nu + 1):
                u, v = i / nu * 2 - 1, j / nv
                p = Vector(f(u, v))
                n = (Vector(f(u + e, v)) - Vector(f(u - e, v))).cross(Vector(f(u, v + e)) - Vector(f(u, v - e)))
                n = n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))
                q = bm.verts.new(p + n * off)
                q[col] = tuple(color(u, v)) + (1.0,)
                row.append(q)
            g.append(row)
        lay.append(g)
    a, b = lay
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((a[j][i], a[j][i + 1], a[j + 1][i + 1], a[j + 1][i]))
            bm.faces.new((b[j][i], b[j + 1][i], b[j + 1][i + 1], b[j][i + 1]))
    ring = [(0, i) for i in range(nu + 1)] + [(j, nu) for j in range(1, nv + 1)] + [(nv, i) for i in range(nu - 1, -1, -1)] + [(j, 0) for j in range(nv - 1, 0, -1)]
    for (j, i), (k, m) in zip(ring, ring[1:] + ring[:1]):
        bm.faces.new((a[j][i], b[j][i], b[k][m], a[k][m]))


def mix(a, b, t):
    return tuple(x + (y - x) * max(0.0, min(1.0, t)) for x, y in zip(a, b))


def basis(n, up=(0, 0, 1)):
    n = Vector(n).normalized()
    u = Vector(up) - n * Vector(up).dot(n)
    u = u.normalized() if u.length > 1e-3 else n.orthogonal().normalized()
    return n, u, u.cross(n)


def rose(bm, col, c, n, r, deep, pale, turn=0.0):
    """A plump rose: rings of round petals cupped round a bud."""
    n, e1, e2 = basis(n)
    c = Vector(c)
    for ring, (cnt, R, H, flare, lift) in enumerate(((5, 1.0, 0.62, 0.42, -0.10), (5, 0.74, 0.74, 0.22, 0.02), (3, 0.46, 0.80, 0.08, 0.10))):
        for i in range(cnt):
            mid = math.tau * (i + 0.5 * ring) / cnt + turn
            half = math.pi / cnt * 1.28

            def f(u, v):
                a = mid + u * half
                rr = r * R * (0.30 + 0.70 * max(0.0, v) ** 0.55 + flare * max(0.0, v - 0.55) ** 1.4 + 0.05 * u)
                h = r * (lift + H * v * (1 - 0.30 * abs(u) ** 3) - 0.35 * flare * max(0.0, v - 0.7))
                return c + (e1 * math.cos(a) + e2 * math.sin(a)) * rr + n * h
            slab(bm, col, f, 6, 5, r * 0.085, lambda u, v: mix(deep, pale, 0.15 + 0.95 * v ** 1.6 - 0.14 * ring))
    _colored(bm, col, deep, lambda: add_ball(bm, c + n * r * 0.55, n, r * 0.30, 10, 7, 1.1))


def leaf(bm, col, root, d, n, L, W, color, edge, spiny=False, bend=0.25, thick=0.014):
    """A leaf from root along d, its face to n; spiny: a holly leaf's points."""
    d = Vector(d).normalized()
    n = Vector(n)
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)

    def f(u, v):
        t = max(0.0, min(1.0, v))
        w = W * (math.sin(math.pi * min(0.985, 0.03 + t * 0.95) ** 0.85)) ** 0.7
        if spiny:
            x = (t * 3.5) % 1.0
            w *= 0.62 + 0.48 * x ** 1.5 if t < 0.97 else 0.6
        return Vector(root) + d * L * v + s * u * w + n * (abs(u) * w * 0.38 + L * bend * (v * (1 - v)) * 1.2 - L * bend * 0.5 * v * v)
    slab(bm, col, f, 4, 21 if spiny else 9, thick, lambda u, v: edge if abs(u) > 0.9 or abs(u) < 0.1 else color)


class Kind(Base):
    """The game's triceratops or flyno, ready to dress."""

    def __init__(self, species, eyes=1.0, bald=False):
        global HEAD, CURL, FRILL
        clear_scene()
        FRILL = None
        self.species = species
        trike = species == "triceratops"
        self.spec = dict(TRIKE_FACE if trike else FLY)
        self.spec["eye_size"] = self.spec["eye_size"] * eyes
        HEAD = Vector((0, -0.42, 1.05)) if trike else Vector(FLY["head"])
        CURL = CURLS.get(species, CURL_BABY)
        F = frame_of(species)
        self.body = dino_body(species)
        self.legs = {k: dino_leg("Leg" + k, (x, y, F["hip_z"]), species) for k, (x, y) in F["legs"].items()}
        self.tail = dino_tail(None if trike else self.spec)
        self.eyes = dino_eyes(self.body, self.spec)
        self.horns = dino_horns(self.body) if trike else []
        self.bare = self.body
        if trike:
            m = meta_object("Bare", resolution=BABY["res"])
            body_elements(m, species=species, bare=True)
            self.bare = to_mesh(m)
        bpy.context.view_layer.update()
        self.face = FaceCurve(self.body, species)
        self.on_body = []

    def save(self, name):
        wings = []
        for side in ("L", "R"):
            wings += dino_wings(side, self.body, dict(BABY, **TRIKE["wings"]) if self.species == "triceratops" else self.spec)
        if self.bare is not self.body:
            bpy.data.objects.remove(self.bare, do_unlink=True)
        root = empty("Dino", (0, 0, 0))
        for p in [self.body, self.tail] + list(self.legs.values()) + self.eyes + self.horns + wings + self.on_body:
            if p is not None and p.parent is None:
                parent_keep(p, root)
        export(root, name + ".glb")


def frill_at(body, deg, r):
    """A spot on the front of the frill."""
    q = math.radians(deg)
    x, z = r * math.cos(q), 1.02 + r * math.sin(q)
    return surface_point(body, (x, -2.0, z), (x, 0.4, z))


def lashes(D, tag=""):
    for nm, s in (("L", -1), ("R", 1)):
        for i, (d0, h0, dd, dh) in enumerate(((57, 0.075, 12, 0.036), (61, 0.040, 13, 0.018))):
            D.add(stroke("Ink_Lash%s%d%s" % (nm, i, tag), D.body, D.face, along_u(lambda t: (s * (d0 + dd * t), h0 + dh * t), 0, 1, 8), 0.0125))


def open_smile(D, w, top, deep, tag="", teeth=False, tongue=True, h=-0.165, deg=0):
    """A happy open mouth, short and low."""
    body, face = D.body, D.face
    hit, nn = on_face(body, face, deg, h)
    fwd = Vector((1, 0, 0))
    fwd = (fwd - nn * fwd.dot(nn)).normalized()
    up = nn.cross(fwd)
    up = up if up.z > 0 else -up
    shape = [(-w, top, 1), (-w * 0.5, top * 0.35), (0, top * 0.15), (w * 0.5, top * 0.35), (w, top, 1), (w * 0.78, -deep * 0.35), (w * 0.4, -deep * 0.9), (0, -deep), (-w * 0.4, -deep * 0.9), (-w * 0.78, -deep * 0.35)]
    D.add(patch("Plain_Mouth" + tag, body, hit, nn, fwd, up, shape, (0.36, 0.09, 0.16), 0.007, 0.012))
    if tongue:
        D.add(patch("Plain_Tongue" + tag, body, hit, nn, fwd, up, [(w * 0.42 * math.cos(q), -deep * 0.62 + deep * 0.26 * math.sin(q)) for q in [i / 12 * math.tau for i in range(12)]], (0.96, 0.48, 0.56), 0.011, 0.010))
    if teeth:
        D.add(patch("Plain_Teeth" + tag, body, hit, nn, fwd, up, [(-w * 0.72, top * 0.50, 1), (0, top * 0.10), (w * 0.72, top * 0.50, 1), (w * 0.62, -deep * 0.02), (0, -deep * 0.26), (-w * 0.62, -deep * 0.02)], WHITE, 0.011, 0.010))
    m = meta_object("Ink_MouthLine" + tag, resolution=0.008)
    G = curve(shape, 5)
    pts = []
    for p in G + G[:1]:
        o = hit + fwd * p.x + up * p.y
        q, qn = surface_point(body, o + nn * 0.25, o - nn * 0.05)
        pts.append((tuple(q + qn * 0.004), 0.0085))
    chain(m, pts)
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    D.add(o)


def brows(D, f, r=0.016, a=28, b=56, tag=""):
    for nm, s in (("L", -1), ("R", 1)):
        D.add(stroke("Ink_Brow" + nm + tag, D.body, D.face, along_u(lambda d: (s * d, f((d - a) / (b - a), s)), a, b, 14), r))


def tail_flower(D, build):
    at = D.tail_at()
    D.tail_top(part("Paint_TailTop", lambda bm, col: build(bm, col, at)))


# ---- Briar: the champion, and doesn't everyone know it ----

def briar():
    D = Kind("triceratops")
    body, face, bare = D.body, D.face, D.bare
    DEEP, PALE = (0.72, 0.10, 0.28), (1.0, 0.60, 0.68)

    def garland(bm, col):   # roses in the dips of her frill
        for deg, r, size, turn in ((121, 0.455, 0.128, 0.3), (146, 0.415, 0.084, 1.0), (97, 0.475, 0.078, 0.0), (55, 0.430, 0.102, 0.7), (30, 0.410, 0.066, 0.2)):
            p, n = frill_at(body, deg, r)
            n = (n + Vector((0, -0.8, 0.15))).normalized()
            _n, u, s = basis(n)
            for k in range(3):
                a = math.radians(deg - 90) + (k - 1) * 1.25 + 0.4 * (k % 2)
                d = u * math.cos(a) - s * math.sin(a)
                leaf(bm, col, p + d * size * 0.45 + n * 0.012, d + n * 0.10, n, size * 1.15, size * 0.36, LEAF, LEAF2)
            rose(bm, col, p + n * size * 0.12, n, size, DEEP, PALE, turn)
    D.add(part("Paint_Roses", garland))

    def vines(bm, col):   # a thorny stem twining up each big horn
        for h, s in zip(D.horns[:2], (-1, 1)):
            base = h.location.copy()
            tip = Vector((0.03 * s, -0.05, 0.28))
            ax, e1, e2 = basis(tip, (0, -1, 0))
            pts = []
            for i in range(34):
                t = 0.10 + 0.72 * i / 33
                a = s * (t * 14.0)
                pts.append(base + tip * t + (e1 * math.cos(a) + e2 * math.sin(a)) * (0.078 * (1 - t) + 0.010))
            _dtube(bm, col, pts, 0.0125, LEAF, 6)
            for i in (5, 12, 19, 26):
                o = (pts[i] - (base + tip * (0.10 + 0.72 * i / 33))).normalized()
                spine(bm, col, pts[i], o + Vector((0, 0, 0.3)), 0.040, 0.013, LEAF2, (0.80, 0.90, 0.55))
            _colored(bm, col, GOLD, lambda: add_lathe(bm, base + tip * 0.80, tip, [(0, 0.0165), (0.002, 0.026), (0.020, 0.022), (0.062, 0.004), (0.066, 1e-4)], 14))
    D.add(part("Paint_Vines", vines))

    # The champion's belt, worn round her neck: it never fitted anywhere else.
    z_of = lambda a: 0.845 - 0.235 * ((1 + math.cos(a)) / 2) ** 1.3
    loop = smooth_loop(body_loop(bare, (0, -0.20), z_of, 0.020, n=64), 3)
    mid = sum(loop, Vector()) / len(loop)
    front = min(loop, key=lambda q: q.y)
    hit, n = surface_point(bare, (0, -1.6, front.z - 0.045), (0, 0, front.z - 0.045))
    n = (n + Vector((0, -0.8, 0.10))).normalized()
    c = hit + n * 0.026
    _n, up, side = basis(n)

    def belt(bm, col):
        _colored(bm, col, BLACK2, lambda: eyewear_tube(bm, loop, [((p - mid) * Vector((1, 1, 0))).normalized() for p in loop], 0.052, 0.018, 10))

        def plate(cc, nn, r, kx, tone, deep):
            _colored(bm, col, tone, lambda: add_lathe(bm, cc - nn * 0.020, nn, [(0, 1e-4), (0, r * 0.94), (0.010, r), (deep, r), (deep + 0.010, r * 0.93), (deep + 0.010, r * 0.80), (deep + 0.003, r * 0.77), (deep + 0.003, 1e-4)], 26))
        plate(c, n, 0.150, 1.0, GOLD, 0.030)
        for i in range(10):       # a scalloped edge
            a = math.tau * i / 10
            ball_at(bm, col, c + (up * math.cos(a) + side * math.sin(a)) * 0.148, 0.026, (1.0, 0.82, 0.38), 1.0, 10, 6)
        rose(bm, col, c + n * 0.016, n, 0.076, DEEP, PALE, 0.4)
        for s in (-1, 1):
            q = min(loop, key=lambda p: (p - (front + Vector((s * 0.235, 0.11, 0.03)))).length)
            nn = ((q - mid) * Vector((1, 1, 0))).normalized()
            plate(q + nn * 0.020, nn, 0.054, 1.0, GOLD, 0.014)
    D.add(part("Paint_Belt__a", belt))
    tail_flower(D, lambda bm, col, at: ([leaf(bm, col, at + Vector((0, 0.02, -0.02)), Vector((math.sin(a), 0.1, math.cos(a))), Vector((0, 1, 0.4)), 0.17, 0.05, LEAF, LEAF2) for a in (1.3, -1.3, 3.14)],
                                        rose(bm, col, at - Vector((0, 0.01, 0)), Vector((0, 0.75, 0.62)), 0.135, DEEP, PALE)))
    # The face of someone who has never once been nervous.
    open_smile(D, 0.105, 0.030, 0.088, "__a", teeth=True)
    brows(D, lambda t, s: 0.100 + 0.030 * t + (0.028 if s > 0 else 0.0) * math.sin(math.pi * t) + (0.018 if s > 0 else 0), 0.0165, tag="__a")
    lashes(D)
    # …and once you've beaten her: soft brows, a small wobbly smile, shiny eyes.
    brows(D, lambda t, s: 0.135 - 0.034 * t, 0.0145, tag="__b")
    D.add(stroke("Ink_Mouth__b", body, face, along_u(lambda d: (d, -0.190 + 0.034 * abs(d / 16) ** 1.9), -16, 16, 20)))
    for s, nm in ((-1, "L"), (1, "R")):
        hit, nn = on_face(body, face, s * 47, -0.082)
        D.add(part("Plain_Tear%s__b" % nm, lambda bm, col: _colored(bm, col, (0.62, 0.88, 1.0), lambda: add_lathe(bm, hit + nn * 0.004 - Vector((0, 0, 0.02)), Vector((0, 0, 1)), [(-0.022, 1e-4), (-0.016, 0.017), (0.0, 0.023), (0.016, 0.015), (0.042, 1e-4)], 12))))
    D.save("briar")


# ---- Holly: such lovely manners. Mind the wall ----

def holly(simple=False):   # (simple: fewer things on her, to sit better beside Bramble)
    D = Kind("triceratops")
    body, face, bare = D.body, D.face, D.bare
    DARK, MIDRIB = (0.14, 0.38, 0.25), (0.42, 0.68, 0.44)
    CHINA, TEA = (1.0, 0.985, 0.96), (0.66, 0.36, 0.16)

    def sprigs(bm, col):   # holly pinned to her frill
        for deg, r, size in (((41, 0.385, 0.195),) if simple else ((139, 0.375, 0.185), (41, 0.375, 0.185))):
            p, n = frill_at(body, deg, r)
            n = (n + Vector((0, -0.8, 0.1))).normalized()
            _n, u, s = basis(n)
            for a in (-1.15, 0.0, 1.15):
                q = math.radians(deg - 90) + a
                d = u * math.cos(q) - s * math.sin(q)
                leaf(bm, col, p + d * 0.020 + n * 0.018, d + n * 0.12, n, size * (1.0 if a else 0.95), size * 0.36, DARK, MIDRIB, spiny=True)
            for k in range(3):
                a = math.tau * k / 3 + 0.5
                ball_at(bm, col, p + n * 0.045 + (u * math.cos(a) + s * math.sin(a)) * 0.032, 0.036, BERRY)
    D.add(part("Paint_Sprigs", sprigs))

    def corks(bm, col):   # a berry on every horn, so nobody gets poked
        for h, tip, r in zip(D.horns, ((-0.03, -0.05, 0.28), (0.03, -0.05, 0.28), (0, -0.09, 0.14)), (0.046, 0.046, 0.034)):
            ball_at(bm, col, h.location + Vector(tip) * 0.96, r, BERRY)
    D.add(part("Paint_Corks", corks))

    # The teacup. It has never spilled.
    top, _n = surface_point(body, (0, -0.375, 2.2), (0, -0.375, 0.9))

    def cup(tag, up, at, full):
        T = leaning(at, up)
        up = Vector(up).normalized()
        S = lambda p: Vector(T(p))
        grow = lambda bm: bmesh.ops.scale(bm, vec=(1.22,) * 3, space=Matrix.Translation(-Vector(at)), verts=bm.verts)

        def make(bm, col):
            band = lambda q: BERRY if 0.088 < (q - S((0, 0, 0))).dot(up) < 0.106 else CHINA
            _colored(bm, col, lambda q: BERRY if (q - S((0, 0, 0))).dot(up) > 0.0275 else CHINA, lambda: add_lathe(bm, S((0, 0, 0)), up, [(0.0, 0.055), (0.004, 0.075), (0.016, 0.140), (0.028, 0.170), (0.034, 0.168), (0.024, 0.138), (0.014, 0.070), (0.012, 1e-4)], 30))
            prof = [(0.012, 0.046), (0.022, 0.052), (0.034, 0.080), (0.060, 0.102), (0.087, 0.112), (0.089, 0.1125), (0.105, 0.117), (0.107, 0.1175), (0.128, 0.123), (0.134, 0.121), (0.132, 0.114), (0.112, 0.107), (0.110, 1e-4)]
            _colored(bm, col, band, lambda: add_lathe(bm, S((0, 0, 0)), up, prof, 30))
            ring = [S((0.108 + 0.052 * math.sin(math.pi * t), 0, 0.110 - 0.072 * t + 0.010 * math.sin(math.pi * t))) for t in [i / 10 for i in range(11)]]
            _dtube(bm, col, ring, 0.0115, CHINA, 8)
            grow(bm)
        D.add(part("Paint_Cup" + tag, make))
        if full:
            D.add(part("Plain_Tea" + tag, lambda bm, col: (_colored(bm, col, TEA, lambda: add_lathe(bm, S((0, 0, 0)), up, [(0.1145, 0.108), (0.1165, 0.107), (0.1165, 1e-4)], 26)), grow(bm))))
            for k, (x, y) in enumerate(((-0.035, 0.0), (0.030, 0.012))):
                D.add(part("Plain_Steam%d%s" % (k, tag), lambda bm, col: (_dtube(bm, col, [S((x + 0.020 * math.sin(6.0 * t + k * 2), y, 0.165 + 0.13 * t)) for t in [i / 14 for i in range(15)]], 0.0085, WHITE, 6), grow(bm))))
    cup("__a", (0.0, -0.03, 1), top + Vector((0, 0, 0.002)), True)
    cup("__b", (0.42, -0.30, 1), top + Vector((0.03, 0, 0.030)), False)

    def spill(bm, col):   # (oops)
        for x, y, z, r in ((0.17, -0.08, 0.17, 0.030), (0.235, -0.11, 0.10, 0.022), (0.265, -0.12, 0.20, 0.017)):
            ball_at(bm, col, top + Vector((x, y, z)), r, TEA, 1.2)
    D.add(part("Plain_Spill__b", spill))

    # A lace collar, a string of pearls and a red bow.
    N = leaning((0, -0.275, 0.735), (0, -0.20, 1))

    def ribbon(bm, col):   # (simple: just a ribbon and its bow, like Bramble's bandana)
        loop = smooth_loop(body_loop(bare, (0, -0.20), lambda a: 0.835 - 0.205 * ((1 + math.cos(a)) / 2) ** 1.3, 0.012, n=64), 3)
        mid = sum(loop, Vector()) / len(loop)
        _colored(bm, col, BERRY, lambda: eyewear_tube(bm, loop, [((p - mid) * Vector((1, 1, 0))).normalized() for p in loop], 0.030, 0.012, 8))
        c = min(loop, key=lambda q: q.y) + Vector((0, -0.022, -0.004))
        n, up, side = basis((0, -1, 0.15))
        for s in (-1, 1):
            leaf(bm, col, c + n * 0.012, side * s + up * 0.20, n, 0.165, 0.064, BERRY, (0.70, 0.08, 0.14), bend=0.5, thick=0.032)
            leaf(bm, col, c + n * 0.006, side * s * 0.42 - up, n, 0.165, 0.036, BERRY, (0.70, 0.08, 0.14), bend=0.15, thick=0.018)
        ball_at(bm, col, c + n * 0.024, 0.038, BERRY)

    def lace(bm, col):
        def make(a, t):
            r = 0.150 + (0.345 - 0.150) * t
            r *= 1 + 0.055 * t * abs(math.sin(9 * a))
            return N((math.sin(a) * r, -math.cos(a) * r * 1.02, -0.085 * t ** 1.4))

        def tone(v, a, t):
            hole = t > 0.60 and t < 0.80 and abs(math.sin(9 * a)) > 0.80
            v[col] = ((0.80, 0.62, 0.62) if hole else CHINA) + (1.0,)
        round_sheet(bm, make, 144, 10, 0.016, tone)
        strand = body_loop(bare, (0, -0.22), lambda a: 0.80 - 0.315 * (0.5 + 0.5 * math.cos(a)) ** 1.5, 0.020, n=240)
        q, run = strand[0], 0.0
        for a, b in zip(strand, strand[1:] + strand[:1]):   # evenly strung
            run += (b - a).length
            if run >= 0.052:
                run = 0.0
                ball_at(bm, col, b, 0.0255, PEARL, 1.0, 10, 6)
        c = Vector(N((0, -0.352, -0.060)))
        n, up, side = basis((0, -1, 0.15))
        for s in (-1, 1):
            leaf(bm, col, c + n * 0.012, side * s + up * 0.22, n, 0.135, 0.052, BERRY, (0.70, 0.08, 0.14), bend=0.5, thick=0.030)
            leaf(bm, col, c + n * 0.006, side * s * 0.45 - up, n, 0.125, 0.030, BERRY, (0.70, 0.08, 0.14), bend=0.15, thick=0.016)
        ball_at(bm, col, c + n * 0.022, 0.032, BERRY)
    D.add(part("Paint_Collar", ribbon if simple else lace))

    def berries(bm, col, at):
        for a in ((1.05,) if simple else (1.05, -1.05)):
            leaf(bm, col, at + Vector((0, 0.02, 0.0)), Vector((math.sin(a), 0.25, math.cos(a))), Vector((0, 1, 0.6)), 0.21, 0.075, DARK, MIDRIB, spiny=True)
        for x, y, z in ((0, 0.02, 0.0),) if simple else ((-0.050, 0.03, -0.02), (0.050, 0.03, -0.02), (0, 0.055, 0.050)):
            ball_at(bm, col, at + Vector((x, y, z)), 0.095 if simple else 0.062, BERRY)
    tail_flower(D, berries)
    # Eyes politely lowered, the smallest smile… and later, a real laugh.
    lashes(D)
    brows(D, lambda t, s: 0.128 + 0.016 * math.sin(math.pi * t), 0.0115, 33, 53, "__a")
    D.add(stroke("Ink_Mouth__a", body, face, along_u(lambda d: (d, -0.180 + 0.020 * (d / 10) ** 2), -10, 10, 16), 0.0125))
    brows(D, lambda t, s: 0.150 + 0.030 * math.sin(math.pi * t), 0.0125, 30, 54, "__b")
    open_smile(D, 0.085, 0.030, 0.092, "__b")
    D.add(*blushes(body, face, 60, -0.110, (0.95, 0.62, 0.58), 0.052, 0.032))
    D.save("holly_simple" if simple else "holly")


# ---- Bramble, with a little something of his own plant ----

def blackberry(bm, col, c, n, r, ripe=1.0):
    n, e1, e2 = basis(n)
    ball_at(bm, col, c, r * 0.72, (0.16, 0.09, 0.22))
    for i in range(26):
        u = 1 - 2 * (i + 0.5) / 26
        a = i * 2.399963
        q = (e1 * math.cos(a) + e2 * math.sin(a)) * math.sqrt(1 - u * u) + n * u
        ball_at(bm, col, Vector(c) + q * r * 0.68, r * 0.36, mix((0.74, 0.20, 0.30), (0.30, 0.17, 0.42), ripe), 1.0, 8, 5)


def bramble_berries():
    D = Kind("triceratops")
    body = D.body

    def sprig(bm, col):   # tucked in his frill, where Holly wears hers
        deg = 139
        p, n = frill_at(body, deg, 0.385)
        n = (n + Vector((0, -0.8, 0.1))).normalized()
        _n, u, s = basis(n)
        for a in (-1.0, 0.15, 1.3):
            q = math.radians(deg - 90) + a
            d = u * math.cos(q) - s * math.sin(q)
            leaf(bm, col, p + d * 0.02 + n * 0.016, d + n * 0.12, n, 0.165, 0.062, (0.34, 0.47, 0.30), (0.56, 0.68, 0.44))
        blackberry(bm, col, p + n * 0.055 + s * 0.030, n, 0.056)
        blackberry(bm, col, p + n * 0.045 - s * 0.045 - u * 0.030, n, 0.042, 0.0)
    D.add(part("Paint_Sprig", sprig), dino_frown(body))
    D.save("bramble_berries")


# ---- Edelweiss: the grand old ace ----

def edelweiss():
    D = Kind("flyno")
    body, face = D.body, D.face
    WOOL, WOOL2, BUD = (0.985, 0.98, 0.95), (0.80, 0.86, 0.80), (0.98, 0.80, 0.30)

    # A leather flying cap: the shape of his own head, a little bigger.
    co, no = Vector((0, -0.62, face.z + 0.150)), Vector((0, 0.36, 1.0)).normalized()

    def cap():
        bm = bmesh.new()
        bm.from_mesh(body.data)
        bm.transform(body.matrix_world)
        for lay in list(bm.verts.layers.float_color.values()):
            bm.verts.layers.float_color.remove(lay)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        geom = lambda: list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(bm, geom=geom(), plane_co=co, plane_no=no, clear_inner=True)
        bmesh.ops.bisect_plane(bm, geom=geom(), plane_co=co + no * 0.030, plane_no=no)
        for x in (0.016, -0.016):
            bmesh.ops.bisect_plane(bm, geom=geom(), plane_co=(x, 0, 0), plane_no=(1, 0, 0))
        bm.normal_update()
        rim = [e for e in bm.edges if len(e.link_faces) == 1]
        way = {v: v.normal.copy() for v in bm.verts}
        ext = bmesh.ops.extrude_edge_only(bm, edges=rim)
        new = {v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)}
        for v, w in way.items():
            low = (v.co - co).dot(no) < 0.031
            v.co += w * (0.032 if low else 0.022)
        lay = bm.loops.layers.float_color.new("Col")
        for f in bm.faces:
            m = f.calc_center_median()
            tone = LEATHER2 if (m - co).dot(no) < 0.036 or abs(m.x) < 0.0155 else LEATHER
            for l in f.loops:
                l[lay] = tuple(tone) + (1.0,)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = bm_object("Paint_Cap", bm)
        use_colors(o)
        material(o, "Scenery")
        return o
    D.add(cap())

    def flaps(bm, col):   # ear flaps, a brass button on each
        for s in (-1, 1):
            def f(u, v):
                d = 97 + u * 21 * max(0.0, 1 - 0.80 * v ** 3.0) ** 0.6
                h = 0.115 - 0.300 * v
                return at_skin(face, s * d, h, 0.026)
            slab(bm, col, f, 6, 8, 0.024, lambda u, v: LEATHER2 if abs(u) > 0.8 or v > 0.9 else LEATHER)
            p = at_skin(face, s * 97, -0.130, 0.040)
            _colored(bm, col, BRASS, lambda: add_ball(bm, p, face.way(s * 97), 0.024, 12, 7, 0.6))
    D.add(part("Paint_Flaps", flaps))

    def goggles(tag, deg, h, r, tip):   # up on his forehead… or down over his eyes
        def make(bm, col):
            for s in (-1, 1):
                p, n = on_face(body, face, s * deg, h)
                n = (n * (1 - tip) + face.way(s * deg) * tip).normalized()
                c = p + n * 0.022
                _colored(bm, col, LEATHER, lambda: add_lathe(bm, c - n * 0.045, n, [(0, r * 0.98), (0.030, r * 1.14), (0.050, r * 1.10)], 26))
                _colored(bm, col, BRASS, lambda: add_lathe(bm, c - n * 0.002, n, [(0, r * 0.80), (0, r * 1.16), (0.022, r * 1.16), (0.034, r * 1.04), (0.034, r * 0.86), (0.018, r * 0.82)], 28))
            top = h + (0.075 if tip else 0.01)
            line = [on_face(body, face, d, top) for d in range(-int(deg * 0.62), int(deg * 0.62) + 1, 2)]
            _dtube(bm, col, [q + nn * 0.020 for q, nn in line], 0.015, BRASS, 8)
        D.add(part("Paint_Goggles" + tag, make))

        def lens(bm, col):
            for s in (-1, 1):
                p, n = on_face(body, face, s * deg, h)
                n = (n * (1 - tip) + face.way(s * deg) * tip).normalized()
                c = p + n * 0.022
                if tip:        # (clear, so his eyes show: just a glint)
                    _n, u, sd = basis(n)
                    for x, w in ((0.040, 0.0095), (0.064, 0.0055)):
                        _dtube(bm, col, [c + n * 0.030 + sd * (x + 0.02 * k) * -s + u * (0.055 - 0.050 * k) for k in (0, 0.5, 1)], w, WHITE, 6)
                else:
                    _colored(bm, col, lambda q: mix((0.35, 0.62, 0.80), (0.74, 0.92, 1.0), 0.5 + (q - c).z * 7), lambda: add_lathe(bm, c + n * 0.004, n, [(0, r * 0.84), (0.012, r * 0.80), (0.020, r * 0.45), (0.022, 1e-4)], 26))
        D.add(part("Plain_Lens" + tag, lens))
    goggles("__a", 27, 0.228, 0.088, 0.0)
    goggles("__b", 50, 0.012, 0.112, 0.55)

    def puff(name, rows, res=0.012):   # soft white hair: a plump line over the skin
        m = meta_object(name, resolution=res)
        for f, r in rows:
            pts = []
            for i in range(25):
                u = i / 24
                deg, h, out = f(u)
                p, n = on_face(body, face, deg, h)
                pts.append((tuple(p + n * out), r(u)))
            chain(m, pts)
        o = to_mesh(m)
        paint(o, solid(WOOL))
        material(o, "Scenery")
        return o
    # The moustache: three soft tufts a side, turned up at the ends (each its
    # own piece, so there's a line between them).
    for s, nm in ((-1, "L"), (1, "R")):
        for k, (far, h0, dip, curl, r) in enumerate(((25, -0.118, 0.048, 0.044, 0.043), (20, -0.150, 0.042, 0.026, 0.038), (13, -0.178, 0.028, 0.008, 0.031))):
            D.add(puff("Paint_Moustache%s%d" % (nm, k), [(
                lambda u: (s * (4.5 + far * u), h0 - dip * math.sin(math.pi * min(1, u * 1.15)) + curl * max(0, u - 0.55) / 0.45, 0.020 - 0.004 * k + 0.012 * u),
                lambda u: r * (0.62 + 0.38 * math.sin(math.pi * min(1, 0.15 + u * 0.9))) * (1 - 0.72 * u ** 3))], 0.009))
    for tag, h0, dh in (("__a", 0.118, -0.050), ("__b", 0.150, -0.075)):   # bushy eyebrows to match
        for s, nm in ((-1, "L"), (1, "R")):
            D.add(puff("Paint_Brow%s%s" % (nm, tag), [(lambda u: (s * (26 + 34 * u), h0 + (dh * u if tag == "__b" else 0.020 * math.sin(math.pi * u) + dh * 0.4 * u), 0.012), lambda u: 0.030 * (1 - 0.55 * u))], 0.009))

    def bloom(bm, col):   # a flying jacket's woolly collar, in the shape of the flower
        ring = body_loop(body, (0, -0.24), lambda a: 0.765 - 0.10 * (0.5 + 0.5 * math.cos(a)), 0.0, n=132)
        for row, (cnt, L, W, drop, out) in enumerate(((11, 0.250, 0.066, 0.62, 0.0), (11, 0.185, 0.058, 0.20, 0.022))):
            for i in range(cnt):
                j = int((i + 0.5 * row) * 132 / cnt) % 132
                p = ring[j]
                a = math.tau * j / 132
                o = Vector((math.sin(a), -math.cos(a), 0))
                petal(bm, col, p + o * (out - 0.03) + Vector((0, 0, 0.018 * row)), o + Vector((0, 0, -drop)), L * (1.0 if i % 2 else 0.86), W, 0.028, Vector((0, 0, 1)).cross(o), WOOL2, WOOL, 0.0)
        c = min(ring, key=lambda q: q.y) + Vector((0, -0.070, 0.012))
        for k in range(6):
            a = math.tau * k / 5
            ball_at(bm, col, c + (Vector((math.cos(a) * 0.036, -0.004, math.sin(a) * 0.036)) if k < 5 else Vector((0, -0.016, 0))), 0.0225, BUD, 1.0, 10, 6)
    D.add(part("Paint_Collar", bloom))

    def tail(bm, col, at):
        n, u, s = basis((0, 0.80, 0.60))
        for row, (cnt, L, W) in enumerate(((8, 0.215, 0.052), (7, 0.145, 0.044))):
            for i in range(cnt):
                a = math.tau * (i + 0.5 * row) / cnt
                d = u * math.cos(a) + s * math.sin(a)
                petal(bm, col, at + n * (0.02 + 0.022 * row), d + n * 0.22, L, W, 0.022, n.cross(d), WOOL2, WOOL, 0.0)
        for k in range(6):
            a = math.tau * k / 5
            ball_at(bm, col, at + n * 0.072 + ((u * math.cos(a) + s * math.sin(a)) * 0.045 if k < 5 else n * 0.02), 0.029, BUD, 1.0, 10, 6)
    tail_flower(D, tail)
    # Laugh lines by his eyes; a wobbly mouth once he owns up.
    for nm, s in (("L", -1), ("R", 1)):
        for i, (h, dh) in enumerate(((0.030, 0.026), (-0.012, -0.012))):
            D.add(stroke("Ink_Crow%s%d__a" % (nm, i), body, face, along_u(lambda t: (s * (70 + 9 * t), h + dh * t), 0, 1, 8), 0.0095))
    def sweat(bm, col):
        for x, y, z, k in ((-0.50, -0.42, 1.34, 1.5), (-0.60, -0.36, 1.17, 1.1), (0.50, -0.42, 1.30, 1.3)):
            _colored(bm, col, (0.55, 0.85, 1.0), lambda: add_lathe(bm, Vector((x, y, z)), Vector((x * 0.8, 0, 1)), [(-0.028 * k, 1e-4), (-0.020 * k, 0.021 * k), (0.0, 0.028 * k), (0.020 * k, 0.018 * k), (0.056 * k, 1e-4)], 12))
    D.add(part("Paint_Sweat__b", sweat))
    D.save("edelweiss")


# ---- Dandelion: special delivery! ----

def dandelion():
    D = Kind("flyno", eyes=1.08)
    body, face = D.body, D.face
    FLUFF, SEED, SUN, SUN2 = (1.0, 0.995, 0.97), (0.55, 0.40, 0.26), (1.0, 0.80, 0.18), (1.0, 0.92, 0.45)
    c = Vector((0, -0.335, 1.045))
    fwd = Vector((0, -1, -0.12)).normalized()

    def ways(n):
        for i in range(n):
            u = 1 - 2 * (i + 0.5) / n
            a = i * 2.399963
            yield Vector((math.cos(a) * math.sqrt(1 - u * u), math.sin(a) * math.sqrt(1 - u * u), u))

    def parasol(bm, col, p, d, r):   # one seed's little umbrella
        d, e1, e2 = basis(d, (0.1, 0.2, 1))
        rows = []
        for h, k in ((-0.014, 0.10), (0.006, 0.62), (0.036, 1.0), (0.044, 0.80), (0.022, 0.40), (0.016, 0.02)):
            row = []
            for i in range(16):
                a = math.tau * i / 16
                rr = r * k * (1.0 if i % 2 == 0 or k < 0.7 else 0.74)
                v = bm.verts.new(p + d * h + (e1 * math.cos(a) + e2 * math.sin(a)) * rr)
                v[col] = tuple(mix((0.86, 0.88, 0.84), FLUFF, k * 1.5)) + (1.0,)
                row.append(v)
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(16):
                bm.faces.new((a[i], a[(i + 1) % 16], b[(i + 1) % 16], b[i]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])

    def clock(bm, col):   # the whole dandelion clock, but for a hole to see out of
        for q in ways(120):
            if q.dot(fwd) > 0.10 or q.z < -0.52 or (q.y > 0.3 and q.z < -0.25):
                continue
            hit, _n = surface_point(body, c + q * 2, c)
            R = max(0.50, (hit - c).length + 0.10)
            p = c + q * R
            _dtube(bm, col, [hit - q * 0.02, p], 0.0065, (0.86, 0.88, 0.80), 5)
            _colored(bm, col, SEED, lambda: add_ball(bm, hit + q * 0.030, q, 0.013, 7, 5, 1.7))
            parasol(bm, col, p, q, 0.112)
    D.add(part("Paint_Clock__a", clock))

    def flower(bm, col):   # …which was a flower a few races ago
        for row, (cnt, tilt, L, W) in enumerate(((27, 0.05, 0.31, 0.052), (25, -0.30, 0.33, 0.052), (20, -0.75, 0.30, 0.050))):
            for i in range(cnt):
                a = math.tau * (i + 0.5 * row) / cnt
                o = Vector((math.sin(a), 0, math.cos(a)))
                if o.z < -0.80:
                    continue
                q = (o * 1.0 + Vector((0, 0.10 + 0.38 * row, 0))).normalized()
                hit, n = surface_point(body, c + q * 2, c)
                petal(bm, col, hit - q * 0.03, o + Vector((0, -tilt * 0.9, 0)), L, W, 0.020, Vector((0, 1, 0)).cross(o), SUN, SUN2, 0.0)
    D.add(part("Paint_Flower__c", flower))

    def bald(bm, col):   # …and after one good sneeze
        for x, y, L in ((0.0, -0.36, 0.20), (0.05, -0.30, 0.15), (-0.06, -0.31, 0.16)):
            hit, n = surface_point(body, (x, y, 2.0), (x, y, 0.6))
            d = Vector((x * 5, 0.2, 1)).normalized()
            _dtube(bm, col, [hit - d * 0.02, hit + d * L], 0.0075, (0.86, 0.88, 0.80), 5)
            parasol(bm, col, hit + d * L, d, 0.080)
        rnd = random.Random(5)
        for _ in range(46):   # the dimples where they were
            u, a = rnd.uniform(0.05, 1), rnd.uniform(0, math.tau)
            q = Vector((math.sin(a) * math.sqrt(1 - u * u), 0.55 * math.cos(a) * math.sqrt(1 - u * u) + 0.25, u)).normalized()
            hit, n = surface_point(body, c + q * 2, c)
            _colored(bm, col, (0.80, 0.58, 0.18), lambda: add_ball(bm, hit, n, 0.012, 7, 4, 0.4))
        for x, y, z in ((0.55, -0.30, 1.62), (0.78, -0.12, 1.36), (0.42, 0.10, 1.82), (0.92, 0.12, 1.72), (0.70, 0.30, 1.98)):   # off they go
            p, d = Vector((x, y, z)), Vector((0.5, 0.1, 1)).normalized()
            _dtube(bm, col, [p - d * 0.13, p], 0.0075, (0.86, 0.88, 0.80), 5)
            _colored(bm, col, SEED, lambda: add_ball(bm, p - d * 0.14, d, 0.017, 7, 5, 1.7))
            parasol(bm, col, p, d, 0.085)
    D.add(part("Paint_Sprouts__b", bald))

    def satchel(bm, col):   # the mailbag, stuffed
        pts = []
        for i in range(56):
            a = math.tau * i / 56
            y = 0.155
            o = Vector((math.sin(a), 0, math.cos(a)))
            m = Vector((0, y, 0.575))
            hit, n = surface_point(body, m + o, m)
            pts.append(hit + n * 0.014)
        pts = smooth_loop(pts, 3)
        mid = sum(pts, Vector()) / len(pts)
        _colored(bm, col, LEATHER2, lambda: eyewear_tube(bm, pts, [(p - mid).normalized() for p in pts], 0.026, 0.012, 8))
        side = min(pts, key=lambda p: p.x)
        o = side + Vector((-0.052, 0.01, -0.035))
        n, up, s = basis((-1, -0.10, 0.10))
        for x, y, h, tone in ((-0.055, 0.0, 0.200, WHITE), (0.050, -0.012, 0.175, (0.76, 0.88, 0.98)), (0.0, -0.022, 0.225, (1.0, 0.90, 0.80))):   # letters
            slab(bm, col, lambda u, v: o + s * (x + u * 0.062) + up * (-0.02 + h * v) + n * (y - 0.004), 2, 2, 0.010, lambda u, v: tone)
            _colored(bm, col, RED, lambda: add_ball(bm, o + s * x + up * (h - 0.055) + n * (y + 0.004), n, 0.017, 10, 6, 0.4))

        def box(u, v):   # the bag: a soft rounded pouch
            return o + s * u * 0.145 * (1 - 0.10 * v) + up * (-0.125 + 0.215 * v) + n * 0.034 * (1 - u ** 4) * (1 - (2 * v - 1) ** 4)
        slab(bm, col, box, 8, 8, 0.075, lambda u, v: LEATHER)
        flap = lambda u, v: o + s * u * 0.156 * (1 - 0.45 * v * v) + up * (0.105 - 0.150 * v) + n * (0.050 + 0.030 * (1 - u ** 4) + 0.016 * math.sin(math.pi * v))
        slab(bm, col, flap, 8, 6, 0.022, lambda u, v: LEATHER2)
        _colored(bm, col, BRASS, lambda: add_ball(bm, flap(0, 0.80) + n * 0.014, n, 0.024, 12, 7, 0.6))
    D.add(part("Paint_Satchel", satchel))
    open_smile(D, 0.080, 0.028, 0.070, "", h=-0.110)
    D.add(*blushes(body, face, 58, -0.115, (0.98, 0.62, 0.42), 0.055, 0.034))
    brows(D, lambda t, s: 0.125 + 0.024 * math.sin(math.pi * t), 0.0125, 30, 54)
    D.save("dandelion")


def bramble_ideas():   # six very small touches, one at a time (__a … __f)
    D = Kind("triceratops")
    body, face, bare = D.body, D.face, D.bare
    GREEN, GREEN2, HORN = (0.34, 0.47, 0.30), (0.56, 0.68, 0.44), (0.90, 0.87, 0.78)
    D.add(dino_frown(body))
    at = D.tail_at()

    def tail(bm, col):   # a: a blackberry for a tail ball
        n = Vector((0, 0.75, 0.62)).normalized()
        blackberry(bm, col, at + n * 0.012, n, 0.118)
        for i in range(5):
            a = math.tau * i / 5
            _n, u, s = basis(n)
            d = u * math.cos(a) + s * math.sin(a)
            leaf(bm, col, at - n * 0.085, d + n * 0.45, n, 0.105, 0.030, GREEN, GREEN2, bend=0.1, thick=0.012)
    D.add(part("Paint_TailBerry__a", tail))

    def sprout(bm, col):   # b: one little shoot on top of his head
        hit, n = surface_point(body, (0.0, -0.34, 2.2), (0.0, -0.34, 0.8))
        pts = [hit + Vector((0.050 * math.sin(2.2 * t), 0.02 * t, 0.150 * t - 0.01)) for t in [i / 9 for i in range(10)]]
        _dtube(bm, col, pts, 0.011, GREEN, 7)
        leaf(bm, col, pts[-1], (0.85, -0.10, 0.55), (0, -0.6, 0.8), 0.125, 0.042, GREEN, GREEN2, thick=0.013)
        leaf(bm, col, pts[-2], (-0.85, -0.10, 0.60), (0, -0.6, 0.8), 0.100, 0.036, GREEN, GREEN2, thick=0.013)
    D.add(part("Paint_Sprout__b", sprout))

    cloth = acc_bandana(bare, "triceratops")   # c: his bandana has been mended
    bpy.context.view_layer.update()

    def on_cloth(x, z):
        return surface_point(cloth, (x, -1.6, z), (x, 0.0, z))
    zs = [(cloth.matrix_world @ v.co) for v in cloth.data.vertices]
    low = min(p.z for p in zs)
    cx, cz = -0.030, low + 0.165
    hit, n = on_cloth(cx, cz)
    _n, up, side = basis(n)
    q = 0.16
    up, side = up * math.cos(q) + side * math.sin(q), side * math.cos(q) - up * math.sin(q)
    r = 0.040
    D.add(patch("Plain_Mend__c", cloth, hit, n, side, up, [(-r, -r, 1), (r, -r, 1), (r, r, 1), (-r, r, 1)], (0.72, 0.52, 0.34), 0.006, 0.010))

    def stitches(bm, col):
        for k in range(4):
            for j in (-0.55, 0.0, 0.55):
                a, b = ((side, up), (up, side), (side * -1, up), (up * -1, side))[k]
                pts = []
                for t in (0.72, 1.0, 1.28):
                    w = hit + a * r * t + b * r * j
                    p, nn = surface_point(cloth, w + n * 0.2, w - n * 0.05)
                    if p is not None and (p - w).length < 0.03:   # (on the cloth, not the tummy behind it)
                        pts.append(p + nn * 0.010)
                if len(pts) < 2:
                    continue
                _dtube(bm, col, pts, 0.0048, (0.30, 0.20, 0.16), 5)
    D.add(part("Plain_Stitches__c", stitches))
    bpy.data.objects.remove(cloth, do_unlink=True)

    brows(D, lambda t, s: 0.150 - 0.040 * t, 0.0125, 32, 52, "__d")   # d: worried little brows

    T = TRIKE                                  # e: prickles round his frill, like a bramble's
    (px, pz), r0, y0 = T["rim"]
    for i, deg in enumerate((-22, 2, 26, 62, 90, 118, 154, 178, 202)):
        out, y = r0, y0
        for a, w, far, back in T["lobes"]:
            k = math.sqrt(max(0.0, 1.0 - ((((deg - a + 180) % 360) - 180) / w) ** 2))
            if k > 0.0 and r0 + (far - r0) * k > out:
                out, y = r0 + (far - r0) * k, y0 + (back - y0) * k
        o = Vector((math.cos(math.radians(deg)), 0, math.sin(math.radians(deg))))
        p = Vector((px, y, pz)) + o * (out + 0.030)
        D.add(part("Paint_Prickle%d__e" % i, lambda bm, col: _colored(bm, col, HORN, lambda: add_lathe(bm, p, o + Vector((0, 0.25, 0)), [(-0.01, 0.034), (0.022, 0.030), (0.050, 0.016), (0.074, 1e-4)], 12))))

    def plaster(bm, col):   # f: a plaster on one horn (he practises a lot)
        h = D.horns[0]
        tip = Vector((-0.03, -0.05, 0.28))
        R = lambda t: 0.078 * (1 - t)
        PLASTER, PAD = (0.95, 0.70, 0.52), (0.84, 0.56, 0.40)
        c = h.location + tip * 0.50
        ax, e1, e2 = basis(tip, (0, -1, 0))
        for half, wide, off, tone in ((2.6, 0.032, 0.007, PLASTER), (0.42, 0.019, 0.011, PAD)):
            def f(u, v):
                a = u * half
                z = (v - 0.5) * 2 * wide * (1 - 0.35 * abs(u) ** 6) + 0.012 * u
                t = 0.50 + z / tip.length
                return h.location + tip * t + (e1 * math.cos(a) + e2 * math.sin(a)) * (R(t) + off)
            slab(bm, col, f, 14, 3, 0.008, lambda u, v: tone)
    D.add(part("Paint_Plaster__f", plaster))
    D.save("bramble_ideas")


ALL = {"briar": briar, "holly": holly, "edelweiss": edelweiss, "dandelion": dandelion,
       "holly_simple": lambda: holly(True), "bramble_berries": bramble_berries, "bramble_ideas": bramble_ideas}
only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
for nm in (only[0] if only else ALL):
    ALL[nm]()
