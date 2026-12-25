"""Concept only (not in the game yet): ideas for things to wear on the body,
modeled over the blob. show_concept.gd takes the pictures.
Run: blender -b --factory-startup --python concepts/body_wear/make_concept.py"""
import os
MINE = os.path.dirname(os.path.abspath(__file__))
_tool = os.path.join(MINE, "..", "..", "godot", "tools", "make_models.py")
_src = open(_tool, encoding="utf-8").read()
__file__ = os.path.abspath(_tool)
exec(compile(_src[:_src.rindex("\nmain()")], _tool, "exec"))
OUT = os.path.join(MINE, "models")
os.makedirs(OUT, exist_ok=True)

clear_scene()
root = empty("Dino", (0, 0, 0))
body = dino_body("blob")
LEGS = {k: dino_leg("L" + k, (x, y, BABY["hip_z"])) for k, (x, y) in BABY["legs"].items()}
bpy.context.view_layer.update()
TREE = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
NU, NT = 240, 130        # how finely clothes are drawn: round, and along


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


class Fit:
    """The body from collar to hem as a grid: at(t, a, off) is a point t of
    the way along, a degrees round (0 = the chest and tummy, 180 = the back,
    90 and -90 = the sides), `off` metres off the skin."""

    def __init__(self, collar=((-0.33, 0.665), (-0.23, 0.97)), hem=((0.09, 0.40), (-0.95, 0.31)), inside=False):
        self.inside = inside   # (look for the skin from the middle outward: past the neck, the other way finds the head)
        ends = []
        for (y, z), n in (collar, hem):
            n = Vector((0, n[0], n[1])).normalized()
            ends.append((n, n.dot(Vector((0, y, z))), Vector((0, y, z))))
        X = Vector((1, 0, 0))
        self.c, self.dirs, self.n = [], [], []
        rad = []
        for j in range(NT + 1):
            t = j / NT
            n = ends[0][0] * (1 - t) + ends[1][0] * t
            d = ends[0][1] * (1 - t) + ends[1][1] * t
            size = n.length
            n, d = n / size, d / size
            e = n.cross(X).normalized()
            c = ends[0][2].lerp(ends[1][2], t)
            c = c - n * (n.dot(c) - d)
            c = c + e * ((self.skin(c, e) or 0.2) - (self.skin(c, -e) or 0.2)) * 0.5
            dirs = [(X * math.sin(math.tau * i / NU) - e * math.cos(math.tau * i / NU)) for i in range(NU)]
            r = [self.skin(c, q) or 0.2 for q in dirs]
            self.c.append(c), self.dirs.append(dirs), self.n.append(n), rad.append(r)
        raw = [list(r) for r in rad]
        for _ in range(26):
            rad = [[max(raw[j][i], 0.4 * rad[j][i] + 0.2 * (rad[j][i - 1] + rad[j][(i + 1) % NU]) + 0.1 * (rad[max(0, j - 1)][i] + rad[min(NT, j + 1)][i]))
                    for i in range(NU)] for j in range(NT + 1)]
        self.rad = rad

    def skin(self, c, d):
        hit = TREE.ray_cast(c, d)[0] if self.inside else TREE.ray_cast(c + d * 1.6, -d)[0]
        return None if hit is None else (hit - c).dot(d)

    def at(self, t, a, off=0.0):
        t = max(0.0, min(1.0, t)) * NT
        u = (a % 360) / 360 * NU
        j, i = min(int(t), NT - 1), int(u) % NU
        ft, fu = t - j, u - int(u)

        def p(jj, ii):
            return self.c[jj] + self.dirs[jj][ii % NU] * (self.rad[jj][ii % NU] + off)
        return (p(j, i) * (1 - fu) + p(j, i + 1) * fu) * (1 - ft) + (p(j + 1, i) * (1 - fu) + p(j + 1, i + 1) * fu) * ft

    def out(self, t, a):
        du = self.at(t, a + 4) - self.at(t, a - 4)
        dt = self.at(min(1, t + 0.04), a) - self.at(max(0, t - 0.04), a)
        n = du.cross(dt).normalized()
        d = self.at(t, a, 0.1) - self.at(t, a)
        return n if n.dot(d) > 0 else -n


F = Fit()


def finish(name, bm, colors, inked):
    """colors: a color per vertex, in order."""
    col = bm.verts.layers.float_color.new("Col")
    for v, c in zip(bm.verts, colors):
        v[col] = (*c, 1.0)
    bm.normal_update()
    obj = bm_object(("Ink_" if inked else "Flat_") + name, bm)
    use_colors(obj)
    material(obj, "Gear")
    for p in obj.data.polygons:
        p.use_smooth = True
    parent_keep(obj, root)


def cloth(name, off, color, keep=lambda t, a: True, t0=0.0, t1=1.0, rows=NT, fit=F):
    """A garment: off(t, a) metres off the skin, color(t, a), only where keep(t, a)."""
    bm, cs, grid = bmesh.new(), [], []
    for j in range(rows + 1):
        t = t0 + (t1 - t0) * j / rows
        row = []
        for i in range(NU):
            a = i * 360 / NU
            a = a - 360 if a > 180 else a
            row.append(bm.verts.new(fit.at(t, a, off(t, a))))
            cs.append(color(t, a))
        grid.append(row)
    for j in range(rows):
        for i in range(NU):
            a = (i + 0.5) * 360 / NU
            if keep(t0 + (t1 - t0) * (j + 0.5) / rows, a - 360 if a > 180 else a):
                bm.faces.new((grid[j][i], grid[j + 1][i], grid[j + 1][(i + 1) % NU], grid[j][(i + 1) % NU]))
    bm.normal_update()
    if sum(f.normal.dot(f.calc_center_median() - Vector((0, -0.1, 0.5))) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    finish(name, bm, cs, False)


def rope(name, P, color, thick, closed=False, flat=1.0, outs=None, inked=True):
    """A round (or flattened) band along points; color(i) or one color."""
    bm = bmesh.new()
    outs = outs or [Vector((0, 0, 1))] * len(P)
    eyewear_tube(bm, P, outs, thick, thick * flat, 12, closed)
    bm.verts.ensure_lookup_table()
    finish(name, bm, [(color(i // 12) if callable(color) else color) for i in range(len(bm.verts))], inked)


def ball(name, c, r, color, squash=(1, 1, 1), turn=None, inked=True):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0)
    for v in bm.verts:
        q = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2])) * r
        v.co = c + (turn @ q if turn else q)
    finish(name, bm, [color] * len(bm.verts), inked)


def patch(name, t, a, shape, color, off=0.062, thick=0.012, side=0.0):
    """A flat shape sewn on: shape = points (along the body, up), metres."""
    c, n = F.at(t, a, 0.0), F.out(t, a)
    u = Vector((0, 1, 0)) - n * n.y
    u.normalize()
    w = n.cross(u) if n.cross(u).z > 0 else u.cross(n)
    bm = bmesh.new()
    top = [bm.verts.new(c + u * x + w * y + n * (off + thick)) for x, y in shape]
    low = [bm.verts.new(c + u * x + w * y + n * (off - 0.06)) for x, y in shape]
    bm.faces.new(top)
    for i in range(len(shape)):
        k = (i + 1) % len(shape)
        bm.faces.new((top[i], low[i], low[k], top[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(name, bm, [color] * len(bm.verts), True)


def star(r, n=5, k=0.46):
    return [((r if i % 2 == 0 else r * k) * math.sin(math.pi * i / n), (r if i % 2 == 0 else r * k) * math.cos(math.pi * i / n)) for i in range(n * 2)]


def box(w, h, r=0.02):
    pts = []
    for cx, cy, a0 in ((w - r, h - r, 0), (r - w, h - r, 90), (r - w, r - h, 180), (w - r, r - h, 270)):
        pts += [(cx + r * math.cos(math.radians(a0 + d)), cy + r * math.sin(math.radians(a0 + d))) for d in (0, 30, 60, 90)]
    return pts


def edge(t, wide=0.03, base=0.03, lip=0.016):
    """Off the skin: closing onto it at both ends, with a soft lip."""
    k = min(t, 1 - t)
    return -0.012 + (base + 0.012) * smoothstep(0, wide * 0.4, k) + lip * smoothstep(0, wide * 0.4, k) * (1 - smoothstep(wide * 0.8, wide * 1.5, k))


def ring(t, off, n=120, fit=F):
    return [fit.at(t, i * 360 / n, off) for i in range(n)], [(fit.at(t, i * 360 / n, 1) - fit.at(t, i * 360 / n)).normalized() for i in range(n)]


WHITE, CREAM = rgb("#fffaf0"), rgb("#f6efdf")

# ---- 1. Overalls ----
DENIM, DENIM2, STITCH, GOLD = rgb("#5b83c4"), rgb("#4a6dab"), rgb("#f3c969"), rgb("#f2b92f")
SEAT = Fit(hem=((0.40, 0.50), (-0.86, -0.50)), inside=True)   # (in front of the tail, down behind under it)
bib = lambda t, a: t > 0.40 or (abs(a) < 56 and t > 0.09)


def denim(t, a):
    if abs(t - 0.425) < 0.005 or (abs(abs(a) - 52) < 0.9 and t < 0.40) or 0.105 < t < 0.113:
        return STITCH
    return DENIM2 if 0.40 < t < 0.418 else DENIM


cloth("1_overalls", lambda t, a: 0.034 - 0.05 * smoothstep(0.985, 1.0, t), denim, bib, 0.07, 1.0, fit=SEAT)
for s in (1, -1):   # the trouser legs, turned up at the ends
    leg = LEGS["BR" if s > 0 else "BL"]
    ltree = BVHTree.FromObject(leg, bpy.context.evaluated_depsgraph_get())
    hx, hy = s * 0.235, 0.30
    bm, cs, grid = bmesh.new(), [], []
    prof = [(0.56, -0.02), (0.50, 0.020), (0.44, 0.030), (0.37, 0.032), (0.30, 0.032), (0.24, 0.034), (0.205, 0.036), (0.203, 0.052), (0.18, 0.056), (0.15, 0.056), (0.135, 0.050), (0.135, -0.01)]
    for z, o in prof:
        row = []
        for i in range(64):
            d = Vector((math.cos(math.tau * i / 64), math.sin(math.tau * i / 64), 0))
            c = Vector((hx, hy, min(z, 0.30)))
            r = 0.0
            for tr, m in ((ltree, leg.matrix_world.inverted()), (TREE, None)):
                q = m @ c if m else Vector((hx, hy, z))
                hit = tr.ray_cast(q + d * 0.21, -d)[0]
                if hit and (hit - q).dot(d) < 0.205:
                    r = max(r, (hit - q).dot(d) if m or z > 0.25 else 0.0)
            row.append(bm.verts.new(Vector((hx, hy, z)) + d * (max(r, 0.10) + o)))
            cs.append(DENIM2 if z < 0.204 else DENIM)
        grid.append(row)
    for r0, r1 in zip(grid, grid[1:]):
        for i in range(64):
            bm.faces.new((r0[i], r1[i], r1[(i + 1) % 64], r0[(i + 1) % 64]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish("1_leg%d" % s, bm, cs, False)
for s in (1, -1):
    L = [(0.12 + 0.32 * f, s * (44 + 108 * f)) for f in [i / 40 for i in range(41)]]
    rope("1_strap%d" % s, [SEAT.at(t, a, 0.045) for t, a in L], DENIM2, 0.034, flat=0.35, outs=[SEAT.out(t, a) for t, a in L])
    ball("1_button%d" % s, SEAT.at(0.14, s * 44, 0.060), 0.027, GOLD, inked=True)
c, n = SEAT.at(0.25, 0, 0), SEAT.out(0.25, 0)
u, w = Vector((1, 0, 0)), n.cross(Vector((1, 0, 0)))
w = w if w.z > 0 else -w
bm = bmesh.new()
top = [bm.verts.new(c + u * x + w * y + n * 0.052) for x, y in box(0.085, 0.07)]
low = [bm.verts.new(c + u * x + w * y + n * 0.01) for x, y in box(0.085, 0.07)]
bm.faces.new(top)
for i in range(len(top)):
    k = (i + 1) % len(top)
    bm.faces.new((top[i], low[i], low[k], top[k]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
finish("1_pocket", bm, [DENIM2] * len(bm.verts), True)
for i in range(6):
    q = c + n * 0.062 + w * 0.075
    ball("1_petal%d" % i, q + (u * math.cos(i * math.tau / 6) + w * math.sin(i * math.tau / 6)) * 0.033, 0.026, WHITE)
ball("1_middle", c + n * 0.080 + w * 0.075, 0.022, GOLD)

# ---- 2. Raincoat ----
RAIN, RAIN2 = rgb("#ffd23f"), rgb("#eeb42a")
cloth("2_coat", lambda t, a: edge(t, 0.04, 0.045, 0.0) + 0.075 * smoothstep(0.55, 1.0, t) * smoothstep(0.0, 0.03, 1 - t),
      lambda t, a: RAIN2 if abs(a) < 1.6 or t > 0.95 and t < 0.962 else RAIN)
for i in range(3):
    ball("2_button%d" % i, F.at(0.12 + 0.13 * i, 11, 0.046), 0.026, WHITE)
for s in (1, -1):
    patch("2_pocket%d" % s, 0.66, s * 100, box(0.085, 0.030, 0.014), RAIN2, 0.082, side=0)
P, O = ring(0.035, 0.05)
hood = []
for i in range(120):
    hood.append(P[i] + O[i] * 0.02)
rope("2_collar", hood, RAIN, 0.038, True, 1.0, O)
b = F.at(0.13, 180, 0.0)
ball("2_hood", b + Vector((0, 0.06, 0.10)), 0.19, RAIN, (1.22, 0.92, 0.56), Matrix.Rotation(math.radians(-38), 3, "X"))
ball("2_inside", b + Vector((0, -0.005, 0.165)), 0.145, RAIN2, (1.22, 0.92, 0.42), Matrix.Rotation(math.radians(-38), 3, "X"), False)

# ---- 3. Hero cape ----
RED, RED2 = rgb("#e5484d"), rgb("#c2353c")
P, O = ring(0.05, 0.028)
rope("3_collar", P, RED2, 0.036, True, 1.0, O)
bm, cs, grid = bmesh.new(), [], []
for j in range(61):
    v = j / 60
    row = []
    for i in range(81):
        u = i / 40 - 1
        p = F.at(0.05, 180 + u * 84, 0.045)
        fold = math.sin(u * 10.5 + v * 1.5)
        q = Vector((p.x * (1 + 0.35 * v) + u * 0.36 * v ** 0.8, 0, 0))
        q.y = p.y + 0.98 * v + 0.05 * v * math.cos(u * 6)
        q.z = p.z * (1 - v) + (b.z + 0.10) * v + 0.17 * math.sin(v * math.pi) + 0.045 * v - 0.46 * abs(u) ** 2.2 * v ** 1.3
        q += Vector((0, 0.1, 1)).normalized() * (0.040 * v * fold + 0.05 * v * math.sin(v * 7.0 + 0.6))
        row.append(bm.verts.new(q))
        cs.append(GOLD if v > 0.93 else RED)
    grid.append(row)
for r0, r1 in zip(grid, grid[1:]):
    for i in range(80):
        bm.faces.new((r0[i], r1[i], r1[i + 1], r0[i + 1]))
finish("3_cape", bm, cs, False)
c0, n0 = F.at(0.06, 0, 0.055), F.out(0.10, 0)
bm = bmesh.new()
u0 = Vector((1, 0, 0)); w0 = n0.cross(u0); w0 = w0 if w0.z > 0 else -w0
pts = star(0.085)
top = [bm.verts.new(c0 + u0 * x + w0 * y + n0 * 0.035) for x, y in pts]; low = [bm.verts.new(c0 + u0 * x + w0 * y - n0 * 0.01) for x, y in pts]
bm.faces.new(top)
for i in range(10):
    bm.faces.new((top[i], low[i], low[(i + 1) % 10], top[(i + 1) % 10]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
finish("3_star", bm, [GOLD] * 20, True)

# ---- 4. Tutu ----
PINKS = [rgb("#ff9ec4"), rgb("#ffc2da"), rgb("#ffe3ee")]
SATIN = rgb("#f27aa8")
cloth("4_bodice", lambda t, a: 0.026 - 0.04 * (1 - smoothstep(0.30, 0.325, t)), lambda t, a: WHITE if t < 0.36 else SATIN, t0=0.30, t1=0.80, rows=70)
for k in range(3):
    bm, cs, grid = bmesh.new(), [], []
    long = 0.30 - 0.045 * k
    for j in range(13):
        v = j / 12
        row = []
        for i in range(360):
            a = i
            t = 0.74 + 0.03 * k
            p, d = F.at(t, a, 0.02), (F.at(t, a, 1) - F.at(t, a)).normalized()
            ax = F.n[int(t * NT)]
            frill = 0.040 * v * math.sin(math.radians(a * 22 + 120 * k))
            row.append(bm.verts.new(p + d * long * v * (1 + 0.06 * math.sin(math.radians(a * 11))) - ax * (0.10 * (k - 1) * v + 0.07 * v * v - frill)))
            cs.append(WHITE if v > 0.95 else PINKS[k])
        grid.append(row)
    for r0, r1 in zip(grid, grid[1:]):
        for i in range(360):
            bm.faces.new((r0[i], r1[i], r1[(i + 1) % 360], r0[(i + 1) % 360]))
    finish("4_frill%d" % k, bm, cs, False)
P, O = ring(0.735, 0.035)
rope("4_ribbon", P, WHITE, 0.026, True, 0.7, O)
c = F.at(0.72, 180, 0.07)
for s in (1, -1):
    ball("4_bow%d" % s, c + Vector((s * 0.085, 0, 0.03)), 0.085, WHITE, (1.0, 0.62, 0.55), Matrix.Rotation(math.radians(-22 * s), 3, "Y"))
ball("4_knot", c + Vector((0, 0, 0.025)), 0.04, WHITE)

# ---- 5. Swim ring ----
CORAL = rgb("#ff6b5e")
P, O = ring(0.70, 0.118, 144)
rope("5_ring", P, lambda i: CORAL if (i // 18) % 2 == 0 else WHITE, 0.118, True, 1.0, O)
c, d = F.at(0.70, 128, 0.20), (F.at(0.70, 128, 1) - F.at(0.70, 128)).normalized()
rope("5_valve", [c + d * x for x in (0.0, 0.03, 0.065)], rgb("#ffd23f"), 0.022, outs=[Vector((0, 1, 0))] * 3)

# ---- 6. Champion's jacket ----
NAVY, NAVY2 = rgb("#3d4f9f"), rgb("#33438a")


def jacket(t, a):
    k = min(t, 1 - t)
    if k < 0.105:
        return CREAM if 0.030 < k < 0.048 or 0.062 < k < 0.080 else NAVY2
    if abs(a) < 2.0 and t < 0.6:
        return CREAM
    return NAVY


cloth("6_jacket", lambda t, a: edge(t, 0.10, 0.040, 0.016), jacket)
for i in range(3):
    ball("6_snap%d" % i, F.at(0.18 + 0.11 * i, 11, 0.040), 0.022, WHITE)
for s in (1, -1):
    patch("6_edge%d" % s, 0.55, s * 112, star(0.150), CREAM, 0.044, 0.010)
    patch("6_star%d" % s, 0.55, s * 112, star(0.112), GOLD, 0.056, 0.012)

# ---- 7. Puffer vest ----
PUFF, PUFF2, LINING = rgb("#ff9b54"), rgb("#ec8138"), rgb("#7ad1c9")
N = 4


def puff(t, a):
    k = abs(math.sin(math.pi * N * (t - 0.05) / 0.90)) if 0.05 < t < 0.95 else 0.0
    return -0.012 + smoothstep(0, 0.02, min(t, 1 - t)) * (0.040 + 0.058 * k ** 0.55)


cloth("7_vest", puff, lambda t, a: LINING if min(t, 1 - t) < 0.045 else (PUFF2 if abs(math.sin(math.pi * N * (t - 0.05) / 0.90)) < 0.16 or abs(a) < 2 else PUFF))
P, O = ring(0.03, 0.045)
rope("7_collar", P, LINING, 0.052, True, 1.0, O)

# ---- 8. Island shirt ----
TEAL, LEAF, HIB, HIB2 = rgb("#3fb8c4"), rgb("#2f8f86"), rgb("#ff7d9c"), rgb("#ffd76e")
rnd = random.Random(4)
spots = []
for _ in range(4000):
    t, a = rnd.uniform(0.10, 0.93), rnd.uniform(-180, 180)
    p = F.at(t, a, 0.03)
    if all((p - q).length > 0.225 for _t, _a, q, _w in spots):
        spots.append((t, a, p, rnd.uniform(0, 360)))


def shirt(t, a):
    k = min(t, 1 - t)
    if t < 0.05 or 1 - t < 0.035:
        return WHITE
    p = F.at(t, a, 0.03)
    for st, sa, q, w in spots:
        d = p - q
        r = d.length
        if r < 0.135:
            n = F.out(st, sa)
            u = Vector((0, 1, 0)) - n * n.y
            u.normalize()
            ang = math.degrees(math.atan2(d.dot(n.cross(u)), d.dot(u))) + w
            if r < 0.020:
                return HIB2
            if r < 0.052 + 0.024 * abs(math.cos(math.radians(ang * 2.5))):
                return HIB
            if abs(((ang + 90) % 180) - 90) < 20 * (1 - (r - 0.05) / 0.09):
                return LEAF
    return TEAL


cloth("8_shirt", lambda t, a: edge(t, 0.05, 0.034, 0.006) + 0.02 * smoothstep(0.7, 1.0, t) * smoothstep(0.0, 0.03, 1 - t), shirt)
for s in (1, -1):   # the open collar
    bm, cs = bmesh.new(), []
    grid = []
    for i in range(25):
        a = s * (8 + 150 * i / 24)
        wide = 0.115 * (1 - 0.35 * i / 24)
        row = []
        for v in (0.0, 0.5, 1.0):
            row.append(bm.verts.new(F.at(0.02 + wide * v * 1.1, a, 0.050 + 0.024 * math.sin(v * 2.2))))
            cs.append(WHITE)
        grid.append(row)
    for r0, r1 in zip(grid, grid[1:]):
        for k in range(2):
            bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
    finish("8_collar%d" % s, bm, cs, False)

for o in [body, *LEGS.values()]:
    bpy.data.objects.remove(o, do_unlink=True)
export(root, "body_wear.glb")
os.remove(os.path.join(OUT, "glows.json"))   # (written along with every model)
