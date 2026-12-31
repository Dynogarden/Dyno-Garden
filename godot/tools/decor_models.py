"""The Beach's, Frosty Field's and Temple Terrace's props, bridges and shrine.
Part of make_models.py (its prop_… and deco_… functions call these through
decor_models()), low poly with crisp edges: every face is flat, and the detail
is in the shapes and the painted edges, not in lots of tiny triangles.

Everything's built round the middle in Blender's axes (z up, -y = toward the
camera in the garden, which is the way things and dinos face). Each function
returns (objects, the radius dinos keep away from). Parts the game moves are
their own objects, turning round where they join on (decor.gd finds them by
name): Flag, Castle; SnowHead, ArmL, ArmR; Bell. An empty "Stand" marks where
a dino's feet go when it gets up on something (pastimes.gd)."""
import math
import random
from mathutils import Euler, Matrix, Vector

TAU = math.tau
MARBLE, MARBLE_2, GROOVE = (0.93, 0.89, 0.81), (0.86, 0.81, 0.73), (0.67, 0.62, 0.60)
GOLD, TERRA, BLUE = (0.94, 0.72, 0.28), (0.82, 0.45, 0.31), (0.30, 0.52, 0.74)
IVY = [(0.35, 0.62, 0.28), (0.28, 0.54, 0.26), (0.44, 0.70, 0.32)]
SNOW, SNOW_2, SNOW_LOW = (0.97, 0.98, 1.0), (0.88, 0.93, 1.0), (0.68, 0.79, 0.94)
SAND, SAND_LIGHT, SAND_WET = (0.92, 0.75, 0.48), (0.98, 0.85, 0.60), (0.77, 0.59, 0.38)
WOOD, WOOD_2, WOOD_DARK = (0.72, 0.50, 0.31), (0.80, 0.59, 0.38), (0.50, 0.33, 0.21)
THICK = 0.014     # cloth and leaves that show both sides
CORAL, CREAM, TEAL = (0.95, 0.42, 0.38), (0.99, 0.95, 0.86), (0.25, 0.66, 0.70)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def lit(c, k):
    return tuple(max(0.0, min(1.0, x * k)) for x in c)


class Kit:
    """Flat colored faces, gathered up and made into one object."""

    def __init__(self, M):
        self.M, self.polys, self.move = M, [], Matrix()

    def poly(self, pts, rgb, both=False, tone=True):
        """A face (counterclockwise seen from outside). rgb: a color, or one for each corner."""
        pts = [self.move @ Vector(p) for p in pts]
        n = Vector((0, 0, 0))
        for i in range(1, len(pts) - 1):
            n += (pts[i] - pts[0]).cross(pts[i + 1] - pts[0])
        if n.length < 1e-9:
            return
        k = 0.95 + 0.07 * n.normalized().z if tone else 1.0   # (a touch lighter facing up, darker underneath)
        cols = list(rgb) if isinstance(rgb[0], (tuple, list)) else [rgb] * len(pts)
        cols = [lit(c, k) for c in cols]
        self.polys.append((pts, cols))
        if both:   # the other side, a finger's width behind (so the ink line knows which way is out)
            self.polys.append(([p - n.normalized() * THICK for p in pts[::-1]], [lit(c, 0.86) for c in cols[::-1]]))

    def box(self, c, size, rgb, rot=(0, 0, 0), edge=0.03, light=1.07):
        """A block with its edges cut off, and the cuts painted lighter."""
        m = Matrix.Translation(Vector(c)) @ Euler(rot).to_matrix().to_4x4()
        h = [s / 2 for s in size]
        e = min(edge, min(h) * 0.8)
        pt = lambda *q: m @ Vector(q)
        hi = lit(rgb, light)
        for ax in range(3):
            u, v = (ax + 1) % 3, (ax + 2) % 3
            for s in (-1, 1):
                q = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = [0, 0, 0]
                    p[ax], p[u], p[v] = s * h[ax], a * (h[u] - e), b * (h[v] - e)
                    q.append(pt(*p))
                self.poly(q if s > 0 else q[::-1], rgb)
            for a in (-1, 1):      # the cut edges running along ax
                for b in (-1, 1):
                    q = []
                    for along, first in ((-1, True), (1, True), (1, False), (-1, False)):
                        p = [0, 0, 0]
                        p[ax] = along * (h[ax] - e)
                        p[u] = a * (h[u] if first else h[u] - e)
                        p[v] = b * (h[v] - e if first else h[v])
                        q.append(pt(*p))
                    self.poly(q[::-1] if a * b > 0 else q, hi)
        for a in (-1, 1):          # and the corners
            for b in (-1, 1):
                for d in (-1, 1):
                    q = [pt(a * h[0], b * (h[1] - e), d * (h[2] - e)), pt(a * (h[0] - e), b * h[1], d * (h[2] - e)),
                         pt(a * (h[0] - e), b * (h[1] - e), d * h[2])]
                    self.poly(q if a * b * d > 0 else q[::-1], hi)

    def rings(self, rings, rgb, caps=(True, True)):
        """Skin over rings of points, bottom to top (each counterclockwise from
        above). rgb: a color, or rgb(ring, k) for each corner."""
        col = rgb if callable(rgb) else (lambda i, k: rgb)
        n = len(rings[0])
        for i in range(len(rings) - 1):
            for k in range(n):
                j = (k + 1) % n
                self.poly([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]],
                          [col(i, k), col(i, j), col(i + 1, j), col(i + 1, k)])
        if caps[0]:
            self.poly(rings[0][::-1], [col(0, k) for k in range(n)][::-1])
        if caps[1]:
            self.poly(rings[-1], [col(len(rings) - 1, k) for k in range(n)])

    def lathe(self, c, profile, rgb, segs=12, turn=0.0, squash=1.0, caps=(True, True)):
        """A round shape from (height, radius) pairs."""
        c = Vector(c)
        self.rings([[c + Vector((math.cos(turn + TAU * k / segs) * r, math.sin(turn + TAU * k / segs) * r * squash, h)) for k in range(segs)]
                    for h, r in profile], rgb, caps)

    def tube(self, pts, r, rgb, sides=6):
        """A stick or rope along points; r: a radius, or one for each."""
        pts = [Vector(p) for p in pts]
        rs = r if isinstance(r, (list, tuple)) else [r] * len(pts)
        side = None
        rings = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if side is None:
                side = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0)))
            side = (side - d * side.dot(d)).normalized()
            up = d.cross(side)
            rings.append([p + (side * math.cos(TAU * k / sides) + up * math.sin(TAU * k / sides)) * rs[i] for k in range(sides)])
        self.rings(rings, rgb)

    def ball(self, c, r, rgb, segs=10, rows=6):
        """r: a radius or (x, y, z). rgb may be rgb(point on a unit ball)."""
        r = r if isinstance(r, (list, tuple)) else (r, r, r)
        c = Vector(c)
        unit = [[Vector((math.cos(TAU * k / segs) * math.sin(math.pi * i / rows), math.sin(TAU * k / segs) * math.sin(math.pi * i / rows), -math.cos(math.pi * i / rows)))
                 for k in range(segs)] for i in range(rows + 1)]
        col = rgb if callable(rgb) else (lambda p: rgb)
        at = lambda u: c + Vector((u.x * r[0], u.y * r[1], u.z * r[2]))
        for i in range(rows):
            for k in range(segs):
                q = [unit[i][k], unit[i][(k + 1) % segs], unit[i + 1][(k + 1) % segs], unit[i + 1][k]]
                if i == 0:
                    q = q[1:]
                elif i == rows - 1:
                    q = q[:3]
                self.poly([at(u) for u in q], [col(u) for u in q])

    def slab(self, outline, z0, z1, rgb, top=None):
        """A flat shape (counterclockwise x, y points) with thickness."""
        n = len(outline)
        self.poly([(x, y, z1) for x, y in outline], top or rgb)
        self.poly([(x, y, z0) for x, y in outline[::-1]], rgb)
        for i in range(n):
            a, b = outline[i], outline[(i + 1) % n]
            self.poly([(a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1), (a[0], a[1], z1)], rgb)

    def leaf(self, p, n, up, size, rgb):
        """One ivy leaf lying on a surface that faces n."""
        n, up = Vector(n).normalized(), Vector(up)
        up = (up - n * up.dot(n)).normalized()
        s = up.cross(n)
        p = Vector(p) + n * 0.012
        tip, base = p + up * size, p - up * size * 0.7
        mid = p + n * size * 0.22
        self.poly([base, p + s * size * 0.75, tip, mid], rgb, tone=False)
        self.poly([base, mid, tip, p - s * size * 0.75], lit(rgb, 0.88), tone=False)

    def object(self, name, at=(0, 0, 0), pivot=(0, 0, 0), k=1.0, smooth=False):
        """All of it as one object standing at `at`, turning round `pivot`."""
        M, pivot = self.M, Vector(pivot)
        bm = M["bmesh"].new()
        col = bm.verts.layers.float_color.new("Col")
        for pts, cols in self.polys:
            vs = []
            for p, c in zip(pts, cols):
                v = bm.verts.new((p - pivot) * k)
                v[col] = tuple(c) + (1.0,)
                vs.append(v)
            bm.faces.new(vs)
        if smooth:
            M["bmesh"].ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        o = M["bm_object"](name, bm, location=Vector(at) + pivot * k, smooth=smooth)
        M["use_colors"](o)
        M["material"](o, "Scenery")
        return o


# ---- Temple Terrace ----

def marble(p, seed=0.0):
    """Marble with a slow drift of warmer and cooler patches."""
    w = 0.5 + 0.5 * math.sin(p[0] * 5.1 + seed) * math.cos(p[2] * 3.7 + p[1] * 4.3 + seed)
    return mix(MARBLE, MARBLE_2, 0.45 * w)


def fluted(kit, c, H, r, flutes=12, top=0.84, joints=(0.36, 0.70), end=None):
    """A column's shaft: hollow grooves painted darker, a slight belly, and the
    joints between its drums. end(angle): how much of the top edge has gone."""
    c = Vector(c)
    n = flutes * 2
    ts = [0.0, 0.03]
    for j in joints:
        ts += [j - 0.007, j, j + 0.007]
    ts += [0.97, 1.0]
    rings = []
    for t in ts:
        belly = r * (1.0 + (top - 1.0) * t + 0.035 * math.sin(t * math.pi))
        dent = 0.95 if t in joints else 1.0
        flat = t in (0.0, 1.0) and end is None      # (the grooves stop just short of the ends)
        ring = []
        for k in range(n):
            a = TAU * k / n
            q = belly * dent * (1.0 if k % 2 == 0 or flat else 0.87)
            ring.append(c + Vector((math.cos(a) * q, math.sin(a) * q, H * t - (end(a) if end and t == 1.0 else 0.0))))
        rings.append(ring)

    def col(i, k):
        if ts[i] in joints:
            return lit(GROOVE, 0.95)
        base = marble(rings[i][k], 1.0)
        return base if k % 2 == 0 else mix(base, GROOVE, 0.72)
    kit.rings(rings, col, caps=(False, end is None))
    return rings[-1]


def column(kit, c, H, r, segs=16):
    """A whole Ionic column: a square foot, two round rolls, the shaft, a
    capital with scrolls. Its top is at c.z + H."""
    c = Vector(c)
    kit.box(c + Vector((0, 0, 0.07)), (r * 2.9, r * 2.9, 0.14), MARBLE_2)
    kit.lathe(c + Vector((0, 0, 0.14)), [(0, r * 1.32), (0.05, r * 1.40), (0.10, r * 1.30), (0.12, r * 1.10), (0.17, r * 1.16), (0.21, r * 1.04)],
              lambda i, k: MARBLE if i in (1, 4) else mix(MARBLE_2, GROOVE, 0.3), segs)
    shaft = H - 0.35 - r * 1.15
    fluted(kit, c + Vector((0, 0, 0.35)), shaft, r)
    z = c.z + 0.35 + shaft
    rt = r * 0.84
    kit.lathe((c.x, c.y, z - 0.10), [(0, rt * 1.02), (0.03, rt * 1.12), (0.06, rt * 1.02)], GOLD, segs)
    kit.lathe((c.x, c.y, z), [(0, rt), (r * 0.35, rt * 1.35), (r * 0.5, rt * 1.3)], MARBLE_2, segs)
    # The scrolls: a rolled-up end at each side, front to back.
    v = r * 0.42
    zc = z + r * 0.42
    for sx in (-1, 1):
        cx = c.x + sx * r * 1.08
        for (rr, half, tone) in ((v, r * 1.02, MARBLE), (v * 0.66, r * 1.07, GROOVE), (v * 0.48, r * 1.11, MARBLE), (v * 0.20, r * 1.16, GOLD)):
            ring = lambda y: [Vector((cx + math.cos(-TAU * k / 10) * rr, y, zc + math.sin(-TAU * k / 10) * rr)) for k in range(10)]
            kit.rings([ring(c.y + half)[::-1], ring(c.y - half)[::-1]], tone)
    kit.box((c.x, c.y, z + r * 0.74), (r * 2.1, r * 1.9, r * 0.26), MARBLE)
    kit.box((c.x, c.y, c.z + H - r * 0.14), (r * 2.75, r * 2.5, r * 0.28), MARBLE)


def ivy(kit, c, r, z0, z1, turns, rnd, start=0.0, leaves=26):
    """A vine winding up something round."""
    c = Vector(c)
    pts = []
    for i in range(19):
        t = i / 18
        a = start + turns * TAU * t + 0.25 * math.sin(t * 9)
        pts.append(c + Vector((math.cos(a) * r(t), math.sin(a) * r(t), z0 + (z1 - z0) * t)))
    kit.tube(pts, [0.026 - 0.014 * i / 18 for i in range(19)], (0.40, 0.42, 0.24), 5)
    for i in range(leaves):
        t = (i + rnd.uniform(0, 0.8)) / leaves
        p = pts[min(17, int(t * 18))].lerp(pts[min(18, int(t * 18) + 1)], t * 18 % 1)
        out = Vector((p.x - c.x, p.y - c.y, 0)).normalized()
        off = Vector((-out.y, out.x, 0)) * rnd.uniform(-0.09, 0.09) + Vector((0, 0, rnd.uniform(-0.09, 0.09)))
        kit.leaf(p + off + out * 0.02, out + Vector((0, 0, 0.35)), Vector((rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), rnd.choice((-1, 1, 1)))),
                 rnd.uniform(0.07, 0.11) * (1.15 - 0.4 * t), rnd.choice(IVY))


def pillar(M, at, k, seed=0, vine=None):
    rnd = random.Random(seed)
    kit = Kit(M)
    r = 0.30
    column(kit, (0, 0, 0), 4.0, r)
    if vine if vine is not None else seed % 2 == 0:
        ivy(kit, (0, 0, 0), lambda t: r * (1.12 - 0.12 * t), 0.30, 2.4, 1.6, rnd, rnd.uniform(0, 6))
        for i in range(9):   # and some at its foot
            a = rnd.uniform(0, TAU)
            kit.leaf((math.cos(a) * 0.47, math.sin(a) * 0.47, 0.04), (math.cos(a), math.sin(a), 0.9), (math.cos(a), math.sin(a), 0), rnd.uniform(0.09, 0.13), rnd.choice(IVY))
    return [kit.object("Prop_Pillar", at, k=k)], 0.55 * k


STUMP = 0.92   # how high the broken pillar's top is


def broken_pillar(M, at, k, seed=0):
    """The foot of a great old column, worn flat enough for a dino to stand
    on, with one of its drums lying beside it."""
    rnd = random.Random(seed + 3)
    kit = Kit(M)
    r = 0.50
    kit.box((0, 0, 0.08), (1.24, 1.24, 0.16), MARBLE_2, edge=0.04)
    kit.lathe((0, 0, 0.16), [(0, r * 1.16), (0.05, r * 1.22), (0.10, r * 1.12), (0.12, r * 1.02)], lambda i, _k: MARBLE if i == 1 else MARBLE_2, 18)
    chips = [(1.1, 0.16), (2.7, 0.07), (4.0, 0.24), (5.6, 0.10)]   # (where bits have broken off its edge)

    def gone(a):
        return sum(d * max(0.0, 1.0 - abs((a - c0 + math.pi) % TAU - math.pi) / 0.42) for c0, d in chips)
    edge = fluted(kit, (0, 0, 0.28), STUMP - 0.28, r, 12, 0.98, (0.52,), gone)
    n = len(edge)
    inner = [Vector((p.x * 0.80, p.y * 0.80, STUMP - 0.004 * (i % 3))) for i, p in enumerate(edge)]
    fresh = lit(MARBLE, 1.04)
    for i in range(n):
        j = (i + 1) % n
        kit.poly([edge[i], edge[j], inner[j], inner[i]], [mix(fresh, GROOVE, 0.25), mix(fresh, GROOVE, 0.25), fresh, fresh])
    kit.poly(inner, fresh)
    # The fallen drum, sunk a little into the grass.
    turn = Matrix.Translation(Vector((0.72, -0.44, 0.235))) @ Euler((math.pi / 2, 0.0, 0.85)).to_matrix().to_4x4()
    kit.move = turn
    end = fluted(kit, (0, 0, -0.24), 0.48, 0.29, 10, 1.0, (0.5,))
    kit.poly([p for p in [Vector((math.cos(-TAU * i / 20) * 0.29, math.sin(-TAU * i / 20) * 0.29, -0.24)) for i in range(20)]], MARBLE)
    for z, s in ((-0.243, -1), (0.243, 1)):   # (the peg hole in each end)
        q = [Vector((math.cos(s * TAU * i / 8) * 0.06, math.sin(s * TAU * i / 8) * 0.06, z)) for i in range(8)]
        kit.poly(q, GROOVE)
    kit.move = Matrix()
    for p, s in (((-0.70, -0.42, 0.06), 0.20), ((-0.52, -0.66, 0.04), 0.13), ((0.30, -0.80, 0.04), 0.11)):   # chips of it
        kit.box(p, (s * 1.3, s, s * 0.8), MARBLE, (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), rnd.uniform(0, 3)), s * 0.2)
    ivy(kit, (0, 0, 0), lambda t: r * 1.03, 0.22, 0.80, 0.42, rnd, 3.0, 16)
    for i in range(8):
        a = rnd.uniform(2.6, 5.2)
        kit.leaf((math.cos(a) * 0.70, math.sin(a) * 0.70, 0.03), (math.cos(a), math.sin(a), 1.2), (math.cos(a), math.sin(a), 0), rnd.uniform(0.09, 0.13), rnd.choice(IVY))
    stand = M["empty"]("Stand", Vector(at) + Vector((0, 0, STUMP * k)))
    return [kit.object("Prop_BrokenPillar", at, k=k), stand], 0.80 * k


BELL_AT = 3.5   # how high the bell hangs


def bell_shrine(M, at, k):
    """The bell under its own little temple roof: round steps, four columns,
    a painted frieze, a gable and terracotta tiles. The bell is its own object
    ("Bell", turning where it hangs), and so is the small trim ("Prop_BellTrim":
    no ink line, which would turn it into black specks from afar)."""
    kit, fine = Kit(M), Kit(M)
    for z0, z1, r in ((0.0, 0.12, 1.50), (0.12, 0.24, 1.32)):
        kit.lathe((0, 0, 0), [(z0, r), (z1 - 0.025, r), (z1, r - 0.025)], lambda i, kk: MARBLE if i == 2 else MARBLE_2, 28)
    for i in range(14):   # paving, in wedges
        a0, a1 = TAU * i / 14, TAU * (i + 1) / 14
        g = 0.012
        q = [(math.cos(a) * rr, math.sin(a) * rr, 0.246) for rr, a in ((0.50, a0 + g * 2), (1.24, a0 + g), (1.24, a1 - g), (0.50, a1 - g * 2))]
        fine.poly(q, MARBLE if i % 2 else mix(MARBLE_2, TERRA, 0.10))
    fine.lathe((0, 0, 0.246), [(0, 0.44), (0.006, 0.44)], mix(MARBLE, BLUE, 0.35), 14)
    fine.lathe((0, 0, 0.250), [(0, 0.30), (0.008, 0.30)], mix(MARBLE, GOLD, 0.55), 14)
    X, Y, top = 1.0, 0.50, 3.36
    for sx in (-1, 1):
        for sy in (-1, 1):
            column(kit, (sx * X, sy * Y, 0.24), top - 0.24, 0.165, 12)
    # Beam, painted frieze, cornice.
    kit.box((0, 0, top + 0.10), (2.52, 1.50, 0.20), MARBLE)
    kit.box((0, 0, top + 0.30), (2.44, 1.42, 0.22), BLUE, edge=0.01)
    for sy in (-1, 1):
        for i in range(9):
            fine.box(((i - 4) * 0.295, sy * 0.715, top + 0.30), (0.13, 0.05, 0.22), MARBLE, edge=0.015)
            if i < 8:
                fine.ball(((i - 3.5) * 0.295, sy * 0.712, top + 0.30), (0.048, 0.02, 0.048), GOLD, 8, 4)
    for sx in (-1, 1):
        for i in range(5):
            fine.box((sx * 1.225, (i - 2) * 0.32, top + 0.30), (0.05, 0.13, 0.22), MARBLE, edge=0.015)
    kit.box((0, 0, top + 0.46), (2.78, 1.72, 0.10), MARBLE)
    # The gable and the roof.
    z0, high, hw, hd = top + 0.51, 0.56, 1.36, 0.80
    for sy in (-1, 1):
        q = [(-hw + 0.1, sy * (hd - 0.10), z0), (hw - 0.1, sy * (hd - 0.10), z0), (0, sy * (hd - 0.10), z0 + high - 0.05)]
        kit.poly(q if sy < 0 else q[::-1], mix(BLUE, MARBLE, 0.12))
        # a gold sun in the gable
        cz = z0 + 0.20
        y = sy * (hd - 0.07)
        for i in range(12):
            a, b, c = TAU * i / 12, TAU * (i + 0.5) / 12, TAU * (i + 1) / 12
            q = [(0, y, cz)] + [(math.cos(t) * rr, y, cz + math.sin(t) * rr) for t, rr in ((a, 0.10), (b, 0.175), (c, 0.10))]
            fine.poly(q if sy < 0 else q[::-1], GOLD)
    slope = math.atan2(high, hw)
    run = math.hypot(high, hw)
    for sx in (-1, 1):
        mid = Vector((sx * hw / 2, 0, z0 + high / 2 + 0.03))
        kit.box(mid, (run + 0.14, hd * 2 + 0.04, 0.09), MARBLE, (0, sx * slope, 0), 0.02)
        for row in range(4):       # tiles, each row a little over the next
            for i in range(9):
                t = (row + 0.5) / 4
                p = Vector((sx * hw * (1 - t), (i - 4) * 0.18, z0 + high * t + 0.105))
                fine.box(p, (run / 4 + 0.05, 0.165, 0.06), TERRA if (i + row) % 2 else lit(TERRA, 1.10), (0, sx * (slope - 0.06), 0), 0.02)
    kit.tube([(0, -hd - 0.03, z0 + high + 0.10), (0, hd + 0.03, z0 + high + 0.10)], 0.075, lit(TERRA, 0.88), 6)
    for p in ((-hw - 0.02, -hd + 0.05, z0 + 0.10), (hw + 0.02, -hd + 0.05, z0 + 0.10), (0, -hd + 0.02, z0 + high + 0.20)):
        kit.lathe(p, [(0, 0.05), (0.04, 0.08), (0.12, 0.09), (0.19, 0.05), (0.25, 0.01)], GOLD, 8)
    rnd = random.Random(4)
    ivy(fine, (-X, -Y, 0.24), lambda t: 0.175, 0.2, 2.5, 2.2, rnd, 1.0, 30)
    ivy(fine, (X, Y, 0.24), lambda t: 0.175, 0.2, 2.0, 1.8, rnd, 4.0, 22)
    frame = kit.object("Prop_BellFrame", at, k=k)
    b = Kit(M)
    b.box((0, 0, -0.02), (0.52, 0.16, 0.12), WOOD_DARK, edge=0.02)
    b.lathe((0, 0, -0.13), [(0, 0.055), (0.06, 0.055)], GOLD, 8)
    prof = [(-0.86, 0.43), (-0.80, 0.46), (-0.76, 0.42), (-0.66, 0.35), (-0.62, 0.36), (-0.58, 0.335), (-0.38, 0.29), (-0.24, 0.25), (-0.21, 0.255), (-0.18, 0.22), (-0.13, 0.12)]
    dark = lit(GOLD, 0.80)
    b.lathe((0, 0, 0), prof, lambda i, kk: dark if i in (2, 5, 9) else (lit(GOLD, 1.06) if i in (1, 4, 8) else GOLD), 16)
    b.lathe((0, 0, 0), [(-0.861, 0.36), (-0.862, 0.36)][::-1], lit(GOLD, 0.45), 16)
    b.ball((0, 0, -0.90), 0.085, lit(GOLD, 0.72), 8, 6)
    return [frame, fine.object("Prop_BellTrim", at, k=k), b.object("Bell", Vector(at) + Vector((0, 0, BELL_AT * k)), k=k)], 1.5 * k


def stone_bridge(M, half, rise, water=-0.9):
    """A marble bridge over the water, along y: a real arch of wedge stones,
    a paved deck that follows the game's own curve (GardenMap.ground_height)
    and a balustrade."""
    kit = Kit(M)
    L, W = half + 0.34, 0.98
    deck = lambda y: rise * (1 - min(1.0, abs(y) / half) ** 2) + 0.06
    A, CROWN = 2.10, deck(0) - 0.25          # the opening: half as wide as this, this high
    arch = lambda a, r=0.0: Vector((0, math.cos(a) * (A + r), water + math.sin(a) * (CROWN - water + r)))
    out = W + 0.20
    # Deck: slabs with dark joints.
    n = 22
    ys = [-L + 2 * L * i / n for i in range(n + 1)]
    for i in range(n):
        a, b = ys[i], ys[i + 1]
        kit.poly([(-W, a, deck(a) - 0.012), (W, a, deck(a) - 0.012), (W, b, deck(b) - 0.012), (-W, b, deck(b) - 0.012)], GROOVE)
        cuts = [-W, -W * 0.30, W * 0.38, W] if i % 2 else [-W, -W * 0.42, W * 0.26, W]
        for j in range(3):
            x0, x1, g = cuts[j] + 0.014, cuts[j + 1] - 0.014, 0.014
            tone = mix(MARBLE, (MARBLE_2, TERRA, MARBLE_2, GROOVE)[(i * 5 + j * 3) % 4], (0.15, 0.10, 0.6, 0.14)[(i * 5 + j * 3) % 4])
            kit.poly([(x0, a + g, deck(a) + 0.004), (x1, a + g, deck(a) + 0.004), (x1, b - g, deck(b) + 0.004), (x0, b - g, deck(b) + 0.004)], tone)
    m = 15                                    # wedge stones round the arch
    for s in (-1, 1):
        face = s * (W + 0.14)
        # The wall between the arch and the deck, in courses.
        q = 26
        for i in range(q):
            y0, y1 = -L + 2 * L * i / q, -L + 2 * L * (i + 1) / q

            def low(y):
                return water + (CROWN - water) * math.sqrt(max(0.0, 1 - (y / A) ** 2)) if abs(y) < A else water
            for c0 in range(3):
                pts = []
                for y, t in ((y0, c0 / 3), (y1, c0 / 3), (y1, (c0 + 1) / 3), (y0, (c0 + 1) / 3)):
                    lo = min(low(y), deck(y) - 0.12)
                    pts.append((face, y, lo + (deck(y) - 0.06 - lo) * t))
                tone = mix(MARBLE_2, GROOVE, 0.10 + 0.16 * ((i // 2 * 3 + c0 * 2) % 3))
                kit.poly(pts if s > 0 else pts[::-1], tone)
        for i in range(m):
            a0, a1 = math.pi * (i + 0.05) / m, math.pi * (i + 0.95) / m
            key = i == m // 2
            r = 0.17 if key else 0.15
            f = face + s * (0.07 if key else 0.045)
            p = [arch(a0), arch(a0, r), arch(a1, r), arch(a1)]
            tone = lit(GOLD, 1.0) if key else (MARBLE if i % 2 else MARBLE_2)
            fr = [Vector((f, v.y, v.z)) for v in p]
            bk = [Vector((s * W * 0.5, v.y, v.z)) for v in p]
            kit.poly(fr if s > 0 else fr[::-1], tone)
            for e in range(4):
                w = (e + 1) % 4
                side = [bk[e], bk[w], fr[w], fr[e]]
                kit.poly(side if s > 0 else side[::-1], mix(tone, GROOVE, 0.35))
        # A ledge along the deck's edge, then the balustrade standing on it.
        edge = [(s * W, -0.10), (s * (out + 0.05), -0.10), (s * (out + 0.05), 0.05), (s * (W - 0.02), 0.05)]
        rail = [(s * (W + 0.00), 0.40), (s * (out - 0.0), 0.40), (s * (out + 0.03), 0.44), (s * (out - 0.01), 0.49), (s * (W + 0.01), 0.49), (s * (W - 0.03), 0.44)]
        for sec, tone in ((edge, MARBLE), (rail, MARBLE)):
            rings = [[(x, y, deck(y) + z) for x, z in sec] for y in ys]
            for i in range(n):
                for e in range(len(sec)):
                    w = (e + 1) % len(sec)
                    q4 = [rings[i][e], rings[i][w], rings[i + 1][w], rings[i + 1][e]]
                    kit.poly(q4 if s < 0 else q4[::-1], tone if sec is edge or e != 0 else GROOVE)
            kit.poly(rings[0] if s > 0 else rings[0][::-1], tone)
            kit.poly(rings[-1][::-1] if s > 0 else rings[-1], tone)
        x = s * (W + 0.10)
        posts = [-L + 0.02, 0.0, L - 0.02]
        for y in posts:
            z = deck(y)
            big = y != 0.0
            kit.box((x, y, z + (0.27 if big else 0.26)), (0.30, 0.30, 0.62 if big else 0.56), MARBLE, edge=0.03)
            kit.box((x, y, z + (0.62 if big else 0.56)), (0.38, 0.38, 0.08), MARBLE_2, edge=0.025)
            kit.box((x + s * 0.153, y, z + 0.27), (0.015, 0.17, 0.30), BLUE, edge=0.004)
            if big:
                kit.lathe((x, y, z + 0.66), [(0, 0.08), (0.04, 0.05), (0.08, 0.12), (0.17, 0.155), (0.26, 0.12), (0.32, 0.03)], MARBLE, 10)
        count = 9
        for half_side in (-1, 1):
            for i in range(count):
                y = half_side * (0.30 + (L - 0.62) * (i + 0.5) / count)
                z = deck(y) + 0.045
                kit.lathe((x, y, z), [(0, 0.060), (0.04, 0.036), (0.13, 0.068), (0.22, 0.040), (0.31, 0.034), (0.36, 0.058)],
                          lambda ii, kk: MARBLE if ii in (2, 5) else MARBLE_2, 6, caps=(False, False))
    # Under the arch.
    for i in range(20):
        a0, a1 = math.pi * i / 20, math.pi * (i + 1) / 20
        p, q = arch(a0), arch(a1)
        kit.poly([(-W - 0.15, p.y, p.z), (-W - 0.15, q.y, q.z), (W + 0.15, q.y, q.z), (W + 0.15, p.y, p.z)], mix(GROOVE, (0.45, 0.55, 0.68), 0.45))
    for s in (-1, 1):                         # the ends, down into the grass
        q = [(-out, s * L, -0.3), (out, s * L, -0.3), (out, s * L, deck(L) - 0.04), (-out, s * L, deck(L) - 0.04)]
        kit.poly(q if s < 0 else q[::-1], MARBLE_2)
    rnd = random.Random(8)                    # a little ivy creeping up from the banks
    for s in (-1, 1):
        for e in (-1, 1):
            for i in range(11):
                t = rnd.random()
                y = e * (L - 0.05 - t * 1.0)
                kit.leaf((s * (W + 0.20), y, -0.05 + rnd.uniform(0, 0.30) * (1.1 - t) + deck(y) * 0.5), (s, 0, 0.2), (0, rnd.uniform(-1, 1), rnd.uniform(-0.3, 1)),
                         rnd.uniform(0.08, 0.12), rnd.choice(IVY))
    return kit.object("StoneBridge")


def basin_rim(M, rx, ry, at):
    """The paddling pool's marble edge: a low step and a ring of wedge stones,
    with a painted band just above the water."""
    kit = Kit(M)
    n = 26

    def at_(a, off):    # `off` metres out from the water's oval
        nx, ny = math.cos(a) / rx, math.sin(a) / ry
        l = math.hypot(nx, ny)
        return math.cos(a) * rx + nx / l * off, math.sin(a) * ry + ny / l * off
    for (o0, o1, z0, z1, step) in ((-0.16, 0.24, -0.45, 0.13, 0), (0.20, 0.48, -0.10, 0.055, 0.5)):
        for i in range(n):
            a0, a1 = TAU * (i + step) / n, TAU * (i + step + 1) / n
            g = 0.006
            am = (a0 + a1) / 2
            tone = mix(MARBLE, (MARBLE_2, TERRA, GROOVE)[i * 7 % 3], (0.5, 0.10, 0.12)[i * 7 % 3])
            i0, im, i1 = (at_(a, o0) for a in (a0 + g, am, a1 - g))
            u0, um, u1 = (at_(a, o1) for a in (a0 + g, am, a1 - g))
            e = 0.03
            I0, Im, I1 = (at_(a, o0 + e) for a in (a0 + g * 2.5, am, a1 - g * 2.5))
            U0, Um, U1 = (at_(a, o1 - e) for a in (a0 + g * 2.5, am, a1 - g * 2.5))
            for p, q, P, Q in ((at_(a0, o0 + 0.02), at_(am, o0 + 0.02), at_(a0, o1 - 0.02), at_(am, o1 - 0.02)), (at_(am, o0 + 0.02), at_(a1, o0 + 0.02), at_(am, o1 - 0.02), at_(a1, o1 - 0.02))):
                kit.poly([(*p, z1 - 0.03), (*P, z1 - 0.03), (*Q, z1 - 0.03), (*q, z1 - 0.03)], GROOVE)   # (what shows in the joints)
                kit.poly([(*P, z0), (*Q, z0), (*Q, z1 - 0.03), (*P, z1 - 0.03)], GROOVE)
                kit.poly([(*q, z0), (*p, z0), (*p, z1 - 0.03), (*q, z1 - 0.03)], lit(BLUE, 0.8))
            kit.poly([(*I0, z1), (*U0, z1), (*Um, z1), (*Im, z1)], tone)
            kit.poly([(*Im, z1), (*Um, z1), (*U1, z1), (*I1, z1)], tone)
            hi, zz = lit(tone, 1.06), z1 - e
            for p, q, P, Q in ((u0, um, U0, Um), (um, u1, Um, U1)):
                kit.poly([(*p, z0), (*q, z0), (*q, zz), (*p, zz)], tone)
                kit.poly([(*p, zz), (*q, zz), (*Q, z1), (*P, z1)], hi)
            for p, q, P, Q in ((i0, im, I0, Im), (im, i1, Im, I1)):
                kit.poly([(*q, zz - 0.09), (*p, zz - 0.09), (*p, zz), (*q, zz)], tone)
                if step == 0:
                    kit.poly([(*q, z0), (*p, z0), (*p, zz - 0.09), (*q, zz - 0.09)], BLUE)
                kit.poly([(*q, zz), (*p, zz), (*P, z1), (*Q, z1)], hi)
            for (p, P, q, Q, a) in ((i0, I0, u0, U0, 0), (i1, I1, u1, U1, 1)):   # the joints
                side = [(*p, zz), (*q, zz), (*Q, z1), (*P, z1)]
                kit.poly(side if a == 0 else side[::-1], mix(tone, GROOVE, 0.7))
    return kit.object("Rim", at)


def amphora(M):
    """A painted clay jar: black bands, a zigzag and a row of dots."""
    kit = Kit(M)
    clay, black, pale = (0.87, 0.50, 0.30), (0.20, 0.15, 0.16), (0.98, 0.86, 0.66)
    prof = [(0.0, 0.17), (0.05, 0.20), (0.09, 0.13), (0.16, 0.16), (0.34, 0.32), (0.40, 0.355), (0.54, 0.40), (0.70, 0.405), (0.76, 0.395), (0.90, 0.34),
            (1.02, 0.22), (1.08, 0.135), (1.12, 0.125), (1.30, 0.135), (1.34, 0.20), (1.40, 0.21), (1.42, 0.17)]
    bands = [black, black, clay, clay, black, clay, pale, black, clay, clay, black, clay, clay, black, black, black]
    n = 18
    P = lambda i, k: (math.cos(TAU * k / n) * prof[i][1], math.sin(TAU * k / n) * prof[i][1], prof[i][0])
    for i in range(len(prof) - 1):
        for k in range(n):
            a, b, c, d = P(i, k), P(i, k + 1), P(i + 1, k + 1), P(i + 1, k)
            if bands[i] == pale:         # the zigzag
                tri = [(a, b, d), (b, c, d)] if k % 2 else [(a, b, c), (a, c, d)]
                kit.poly(tri[0], black if k % 2 == 0 else clay)
                kit.poly(tri[1], pale if k % 2 == 0 else pale)
            else:
                kit.poly([a, b, c, d], bands[i])
    kit.lathe((0, 0, 1.40), [(0, 0.16), (0.004, 0.16)], (0.16, 0.10, 0.10), n)
    for k in range(9):
        a = TAU * k / 9
        kit.ball((math.cos(a) * 0.375, math.sin(a) * 0.375, 0.83), 0.035, pale, 6, 4)
    for s in (-1, 1):
        kit.tube([(s * 0.12, 0, 1.24), (s * 0.27, 0, 1.30), (s * 0.38, 0, 1.22), (s * 0.41, 0, 1.06), (s * 0.35, 0, 0.90)], [0.045, 0.045, 0.042, 0.042, 0.05], black, 6)
    return [kit.object("Amphora")], 0.42


def bench(M):
    """A marble bench on two scroll feet, with a cushion."""
    kit = Kit(M)
    kit.box((0, 0, 0.44), (1.76, 0.66, 0.11), MARBLE, edge=0.03)
    kit.box((0, 0, 0.365), (1.62, 0.54, 0.05), GOLD, edge=0.01)
    for sx in (-1, 1):
        kit.box((sx * 0.62, 0, 0.05), (0.32, 0.62, 0.10), MARBLE_2, edge=0.025)
        kit.box((sx * 0.62, 0, 0.21), (0.20, 0.34, 0.26), MARBLE_2, edge=0.02)
        for so in (-1, 1):
            for z, r in ((0.265, 0.105), (0.145, 0.078)):
                for rr, h, tone in ((r, 0.22, MARBLE), (r * 0.66, 0.226, GROOVE), (r * 0.40, 0.232, GOLD)):
                    ring = lambda y: [Vector((sx * 0.62 + so * 0.115 + math.cos(TAU * k / 10) * rr, y, z - math.sin(TAU * k / 10) * rr)) for k in range(10)]
                    kit.rings([ring(-h), ring(h)], tone)
    kit.box((0, 0, 0.525), (1.40, 0.52, 0.09), BLUE, edge=0.04)
    for sx in (-0.52, 0.52):
        kit.box((sx, 0, 0.527), (0.10, 0.525, 0.092), CREAM, edge=0.04)
    for sx in (-1, 1):
        for sy in (-1, 1):
            kit.ball((sx * 0.71, sy * 0.27, 0.51), 0.05, GOLD, 7, 5)
    stand = M["empty"]("Stand", (0, 0, 0.56))
    return [kit.object("Bench"), stand], 0.9


# ---- Frosty Field ----

def snow_ball(kit, c, r, segs=18, rows=11):
    """A packed snowball: white on top, blue in its own shade."""
    kit.ball(c, r, lambda u: mix(SNOW_LOW, SNOW, max(0.0, min(1.0, 0.62 + 0.62 * u.z + 0.05 * math.sin(u.x * 11 + u.y * 7)))), segs, rows)


def snow_heap(kit, spots):
    """Soft drifts: (x, y, radius, height)."""
    for x, y, r, h in spots:
        prof = [(0.0, r), (h * 0.55, r * 0.80), (h * 0.9, r * 0.45), (h, r * 0.10)]
        kit.lathe((x, y, 0), prof, lambda i, k: mix(SNOW_LOW, SNOW, 0.35 + 0.65 * i / 3), 12, caps=(False, True))


def snowman(M, at, k):
    """Two fat snowballs with a dino's sort of face, a scarf and a bobble hat.
    Its head and arms are their own parts."""
    B = Vector(at)
    body = Kit(M)
    snow_heap(body, [(0.10, 0.12, 0.66, 0.13), (-0.38, -0.20, 0.34, 0.11), (0.42, -0.22, 0.30, 0.10)])
    snow_ball(body, (0, 0, 0.47), (0.55, 0.53, 0.46))
    for z, y in ((0.66, -0.50), (0.47, -0.545), (0.28, -0.51)):   # buttons
        body.ball((0, y, z), (0.05, 0.035, 0.05), (0.20, 0.20, 0.26), 8, 5)
    red, cream = (0.90, 0.32, 0.34), (0.99, 0.93, 0.84)
    # The scarf: a fat ring in stripes, and an end hanging down.
    n = 24
    for j in range(8):
        for i in range(n):
            q = []
            for ii, jj in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                a, b = TAU * ii / n, TAU * jj / 8
                R = 0.345 + 0.105 * math.cos(b)
                q.append((math.cos(a) * R, math.sin(a) * R, 0.90 + 0.085 * math.sin(b) - 0.03 * math.sin(a) * -1))
            body.poly(q, cream if (i // 3) % 2 else red)
    pts = [(0.20, -0.42, 0.90), (0.27, -0.52, 0.76), (0.30, -0.585, 0.58), (0.315, -0.60, 0.40)]
    for i in range(3):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        for h in range(2):
            p, q = a.lerp(b, h / 2), a.lerp(b, (h + 1) / 2)
            body.box((p + q) / 2, (0.20, 0.06, (q - p).length + 0.01), cream if (i * 2 + h) % 2 else red, (math.atan2(-(q - p).y, -(q - p).z) * -1, 0, 0.42), 0.018)
    for i in range(4):
        body.box((0.255 + 0.038 * i, -0.635 + 0.016 * i, 0.355), (0.026, 0.035, 0.09), red if i % 2 else cream, (0, 0, 0.42), 0.006)
    out = [body.object("Prop_Snowman", B, k=k)]
    head = Kit(M)
    c = Vector((0, 0, 1.27))
    snow_ball(head, c, (0.43, 0.40, 0.375))
    for s in (-1, 1):   # tall round eyes with a shine, and pink cheeks
        head.ball(c + Vector((s * 0.165, -0.345, 0.055)), (0.047, 0.035, 0.078), (0.10, 0.09, 0.13), 10, 8)
        head.ball(c + Vector((s * 0.165 - 0.012, -0.379, 0.088)), (0.015, 0.009, 0.020), (1, 1, 1), 6, 4)
        head.ball(c + Vector((s * 0.265, -0.288, -0.055)), (0.062, 0.028, 0.040), (1.0, 0.72, 0.75), 8, 5)
    prof = [(0, 0.082), (0.09, 0.076), (0.10, 0.070), (0.19, 0.056), (0.20, 0.050), (0.29, 0.034), (0.36, 0.008)]
    head.move = Matrix.Translation(c + Vector((0, -0.36, -0.005))) @ Euler((math.pi / 2 + 0.10, 0, 0)).to_matrix().to_4x4()
    head.lathe((0, 0, 0), prof, lambda i, kk: (0.99, 0.56, 0.20) if i % 2 == 0 else (0.88, 0.43, 0.14), 9)
    # A knitted hat: a ribbed brim, a striped top and a bobble.
    head.move = Matrix.Translation(c + Vector((0.03, 0.05, 0.14))) @ Euler((-0.16, 0.13, 0)).to_matrix().to_4x4()
    knit, deep = TEAL, lit(TEAL, 0.80)
    for i in range(20):
        a0, a1 = TAU * i / 20, TAU * (i + 1) / 20
        am, w = (a0 + a1) / 2, 0.415
        for z0, z1, r0, r1 in ((0.03, 0.07, w - 0.03, w + 0.015), (0.07, 0.15, w + 0.015, w + 0.005), (0.15, 0.185, w + 0.005, w - 0.05)):
            for b0, b1, s0, s1 in ((a0, am, 0.955, 1.0), (am, a1, 1.0, 0.955)):
                q = [(math.cos(b0) * r0 * s0, math.sin(b0) * r0 * s0, z0), (math.cos(b1) * r0 * s1, math.sin(b1) * r0 * s1, z0),
                     (math.cos(b1) * r1 * s1, math.sin(b1) * r1 * s1, z1), (math.cos(b0) * r1 * s0, math.sin(b0) * r1 * s0, z1)]
                head.poly(q, [mix(CREAM, GROOVE, 0.35) if s < 1 else CREAM for s in (s0, s1, s1, s0)])
    head.lathe((0, 0, 0), [(0.16, 0.375), (0.24, 0.355), (0.30, 0.315), (0.37, 0.235), (0.42, 0.13), (0.435, 0.04)], lambda i, kk: deep if i in (1, 3) else knit, 20)
    snow = lambda u: mix(CREAM, (1, 1, 1), 0.5 + 0.5 * u.z)
    head.ball((0, 0, 0.50), 0.105, snow, 9, 6)
    head.move = Matrix()
    out.append(head.object("SnowHead", B, (0, 0, 0.92), k))
    for s, name in ((1, "ArmL"), (-1, "ArmR")):
        arm = Kit(M)
        lift = 0.34 if s > 0 else 0.10
        j = Vector((s * 0.46, -0.04, 0.66))
        w = j + Vector((s * 0.48, -0.05, lift))
        arm.tube([j, j.lerp(w, 0.5) + Vector((0, 0, -0.04)), w], [0.034, 0.028, 0.022], WOOD_DARK, 5)
        for d in ((0.15, 0, 0.10), (0.05, -0.02, 0.17), (0.17, -0.03, -0.02)):
            arm.tube([w - Vector((s * 0.03, 0, 0.01)), w + Vector((s * d[0], d[1], d[2]))], [0.019, 0.010], WOOD_DARK, 5)
        out.append(arm.object(name, B, j, k))
    return out, 0.62 * k


IGLOO = {"r": 1.70, "h": 1.90, "y": 0.36, "front": -1.86, "w": 0.80, "leg": 0.71}   # the dome, and its way in: roomy enough for
#   every grown dino to crawl through with its wings tucked in (Tune.DECOR makes it 1.3 times as big: 2.1 m wide, 1.96 m high)


def igloo(M):
    """Real snow blocks, a tunnel of wedge blocks you can see into, and a rug."""
    G = IGLOO
    kit = Kit(M)
    rnd = random.Random(12)
    R, H, cy = G["r"], G["h"], G["y"]
    dome = lambda a, t, off=0.0: Vector((math.cos(a) * math.cos(t) * (R + off), cy + math.sin(a) * math.cos(t) * (R + off), math.sin(t) * (H + off)))
    wide = G["w"] + 0.20
    back = cy - R * 0.40     # where the tunnel stops, inside the dome

    def in_tunnel(p, room=0.0):
        z = p.z - G["leg"]
        return p.y < back + 0.03 and (abs(p.x) < wide - room if z < 0 else math.hypot(p.x, z) < wide - room)

    def fit(p, off=0.0):   # a block's corner that would be in the tunnel's way: moved to where the two meet
        if not in_tunnel(p):
            return p
        w = wide - 0.05
        x, z = p.x, p.z
        if z < G["leg"]:
            x = math.copysign(w, x if abs(x) > 1e-6 else 1.0)
        else:
            l = max(1e-6, math.hypot(x, z - G["leg"]))
            x, z = x / l * w, G["leg"] + (z - G["leg"]) / l * w
        return Vector((x, cy - math.sqrt(max(0.0, (1 - (z / (H + off)) ** 2) * (R + off) ** 2 - x * x)), z))
    rows = 7
    for i in range(rows):
        t0, t1 = math.radians(84) * i / rows, math.radians(84) * (i + 1) / rows
        n = max(5, round(17 * math.cos((t0 + t1) / 2)))
        for k in range(n):
            a0, a1 = TAU * (k + 0.5 * (i % 2)) / n, TAU * (k + 1 + 0.5 * (i % 2)) / n
            if all(in_tunnel(dome(a, t)) for a in (a0, (a0 + a1) / 2, a1) for t in (t0, t1)):
                continue
            tone = mix(SNOW, SNOW_2, rnd.uniform(0.0, 0.9))
            g, e = 0.030 / max(0.25, math.cos(t0)), 0.030
            up = rnd.uniform(0.035, 0.060)
            am = (a0 + a1) / 2
            low = [dome(a0, t0), dome(am, t0), dome(a1, t0), dome(a1, t1), dome(am, t1), dome(a0, t1)]
            top = [dome(a0 + g, t0 + e, up), dome(am, t0 + e, up), dome(a1 - g, t0 + e, up), dome(a1 - g, t1 - e, up), dome(am, t1 - e, up), dome(a0 + g, t1 - e, up)]
            low, top = [fit(p) for p in low], [fit(p, up) for p in top]
            kit.poly([top[0], top[1], top[4], top[5]], tone)
            kit.poly([top[1], top[2], top[3], top[4]], tone)
            for q in range(6):
                w = (q + 1) % 6
                kit.poly([low[q], low[w], top[w], top[q]], [SNOW_LOW, SNOW_LOW, mix(SNOW_LOW, tone, 0.6), mix(SNOW_LOW, tone, 0.6)])
    kit.lathe((0, cy, H * 0.985), [(0, 0.24), (0.06, 0.22), (0.085, 0.16)], lambda i, k: SNOW if i else SNOW_LOW, 9)
    # Inside: blue shade, facing in.
    deep, shade = (0.26, 0.33, 0.55), (0.42, 0.53, 0.76)
    for i in range(6):
        t0, t1 = math.pi / 2 * i / 6, math.pi / 2 * (i + 1) / 6
        for k in range(18):
            a0, a1 = TAU * k / 18, TAU * (k + 1) / 18
            q = [dome(a0, t0, -0.05), dome(a1, t0, -0.05), dome(a1, t1, -0.05), dome(a0, t1, -0.05)]
            if in_tunnel((q[0] + q[1] + q[2] + q[3]) / 4, 0.06):
                continue
            kit.poly(q[::-1], [mix(shade, deep, p.z / H) for p in q[::-1]], tone=False)
    # The tunnel: wedge blocks in three rings.
    m = 9

    def around(t, r):   # up one side, over, and down the other
        leg, arc = G["leg"], math.pi * (r if r else 1)
        total = leg * 2 + arc
        d = t * total
        if d < leg:
            return Vector((r, 0, d))
        if d > leg + arc:
            return Vector((-r, 0, total - d))
        a = (d - leg) / r
        return Vector((math.cos(a) * r, 0, leg + math.sin(a) * r))
    front = G["front"]
    for ring in range(3):
        y0, y1 = front + (back - front) * ring / 3, front + (back - front) * (ring + 1) / 3
        big = 0.05 if ring == 0 else 0.0
        for i in range(m):
            t0, t1 = i / m, (i + 1) / m
            off = 0.0
            tone = mix(SNOW, SNOW_2, rnd.uniform(0.0, 0.9))
            steps = 3
            ro, ri, g, e = wide + big, G["w"], 0.012, 0.025
            pts = lambda r, s0, s1: [around(s0 + (s1 - s0) * q / steps, r) for q in range(steps + 1)]
            lo, hi_, inn = pts(ro - e, t0, t1), pts(ro, t0 + g, t1 - g), pts(ri, t0, t1)
            hi_ = [Vector((p.x, 0, p.z)) for p in hi_]
            Y = lambda p, y: Vector((p.x, y, p.z))
            for q in range(steps):
                kit.poly([Y(hi_[q], y0 + e), Y(hi_[q], y1 - e), Y(hi_[q + 1], y1 - e), Y(hi_[q + 1], y0 + e)], tone)
                kit.poly([Y(lo[q], y0), Y(hi_[q], y0 + e), Y(hi_[q + 1], y0 + e), Y(lo[q + 1], y0)], mix(tone, SNOW_LOW, 0.3))
                kit.poly([Y(hi_[q], y1 - e), Y(lo[q], y1), Y(lo[q + 1], y1), Y(hi_[q + 1], y1 - e)], SNOW_LOW)
                kit.poly([Y(inn[q], y1), Y(inn[q], y0), Y(inn[q + 1], y0), Y(inn[q + 1], y1)], mix(shade, SNOW_LOW, 0.5 - 0.22 * ring), tone=False)
                if ring == 0:
                    kit.poly([Y(inn[q], y0), Y(lo[q], y0), Y(lo[q + 1], y0), Y(inn[q + 1], y0)], tone if i % 2 else mix(tone, SNOW_LOW, 0.35))
            for a, b, c, d in ((lo[0], hi_[0], 0, 0), (lo[-1], hi_[-1], 1, 0)):
                q = [Y(a, y0), Y(a, y1), Y(b, y1 - e), Y(b, y0 + e)]
                kit.poly(q if c == 0 else q[::-1], SNOW_LOW)
    # Icicles over the way in, drifts round the foot, and a stripy rug (no ink line on these).
    walls, kit = kit, Kit(M)
    for x, l in ((-0.46, 0.10), (-0.23, 0.14), (0.05, 0.08), (0.30, 0.15), (0.53, 0.08)):
        z = G["leg"] + math.sqrt(G["w"] ** 2 - x * x)
        kit.rings([[Vector((x + math.cos(-TAU * k / 5) * 0.001, front + 0.05, z - l)) for k in range(5)][::-1],
                   [Vector((x + math.cos(-TAU * k / 5) * 0.045, front + 0.05 + math.sin(-TAU * k / 5) * 0.045, z + 0.03)) for k in range(5)][::-1]],
                  lambda i, k: (0.88, 0.97, 1.0) if i else (0.55, 0.80, 0.96))
    drifts = []
    for k in range(13):
        a = TAU * (k + rnd.uniform(-0.2, 0.2)) / 13
        p = dome(a, 0.0, 0.05)
        if abs(p.x) > wide + 0.05 or p.y > cy:
            drifts.append((p.x, p.y, rnd.uniform(0.30, 0.46), rnd.uniform(0.12, 0.22)))
    snow_heap(kit, drifts + [(-wide - 0.10, front + 0.35, 0.34, 0.20), (wide + 0.12, front + 0.25, 0.30, 0.16)])
    red, cream = (0.88, 0.34, 0.36), (0.99, 0.93, 0.84)
    y = front - 0.34
    stripes = [red, cream, red, TEAL, red, cream, red, cream, red, TEAL, red, cream, red]
    for i, c in enumerate(stripes):
        y0, y1 = y + 0.155 * i, y + 0.155 * (i + 1)
        kit.poly([(-0.42, y0, 0.035), (0.42, y0, 0.035), (0.42, y1, 0.035), (-0.42, y1, 0.035)], c)
    kit.poly([(-0.42, y, 0.0), (0.42, y, 0.0), (0.42, y, 0.035), (-0.42, y, 0.035)], red)
    for i in range(9):
        x = -0.40 + 0.1 * i
        kit.poly([(x - 0.02, y - 0.09, 0.012), (x + 0.02, y - 0.09, 0.012), (x + 0.028, y, 0.035), (x - 0.028, y, 0.035)], cream)
    stand = M["empty"]("Stand", (0, front + 0.42, 0.0))   # (lying in the way in, head out)
    return [walls.object("Igloo"), kit.object("Plain_Igloo"), stand], 2.4


def ice(M, at, k, seed=0):
    """A cluster of six-sided crystals, deep blue at the root and nearly white
    at the tip, out of a little drift."""
    rnd = random.Random(seed)
    kit = Kit(M)
    snow_heap(kit, [(0, 0, 0.52, 0.12), (0.30, -0.14, 0.26, 0.09), (-0.28, 0.12, 0.28, 0.10)])
    root, mid, tip = (0.36, 0.64, 0.92), (0.62, 0.87, 0.99), (0.93, 0.99, 1.0)
    for i in range(8):
        a = i * 2.4 + rnd.uniform(-0.3, 0.3)
        far = 0.0 if i == 0 else rnd.uniform(0.14, 0.30)
        lean = Vector((math.cos(a) * far * 1.7, math.sin(a) * far * 1.7, 1)).normalized()
        L = (1.35 if i == 0 else rnd.uniform(0.45, 0.95)) * (1.0 - far * 0.5)
        r = L * 0.13 + 0.035
        rot = Vector((0, 0, 1)).rotation_difference(lean).to_matrix().to_4x4()
        kit.move = Matrix.Translation(Vector((math.cos(a) * far, math.sin(a) * far, 0.0))) @ rot
        turn, off = rnd.uniform(0, 1), rnd.uniform(-0.3, 0.3)
        ring = lambda h, rr: [Vector((math.cos(turn + TAU * q / 6) * rr, math.sin(turn + TAU * q / 6) * rr, h)) for q in range(6)]
        peak = Vector((r * off, r * off, L))
        rows = [ring(0, r * 0.85), ring(L * 0.45, r * 1.08), ring(L * 0.76, r)]
        for j in range(2):
            for q in range(6):
                w = (q + 1) % 6
                f = 1.0 + 0.10 * ((q * 5) % 3 - 1)     # (each side its own tone, like cut glass)
                c0, c1 = (root, mid) if j == 0 else (mid, mix(mid, tip, 0.6))
                kit.poly([rows[j][q], rows[j][w], rows[j + 1][w], rows[j + 1][q]], [lit(c0, f), lit(c0, f), lit(c1, f), lit(c1, f)])
        for q in range(6):
            w = (q + 1) % 6
            kit.poly([rows[2][q], rows[2][w], peak], [mix(mid, tip, 0.5 if q % 2 else 0.9)] * 2 + [tip])
    kit.move = Matrix()
    return [kit.object("Prop_Ice", at, k=k)], 0.45 * k


SLED_SEAT = 0.40


def sled(M):
    """A wooden sled with curled runners, big enough to sit on. Its front is -y."""
    kit = Kit(M)
    red = (0.88, 0.30, 0.30)
    for sx in (-1, 1):
        x = sx * 0.40
        pts = [(x, 0.84, 0.05), (x, 0.40, 0.035), (x, -0.30, 0.035), (x, -0.70, 0.06), (x, -0.93, 0.17), (x, -1.02, 0.34), (x, -0.95, 0.49), (x, -0.82, 0.53)]
        for a, b in zip(pts, pts[1:]):     # the runner: a flat strip, curling up
            a, b = Vector(a), Vector(b)
            d = b - a
            kit.box((a + b) / 2, (0.085, d.length + 0.035, 0.055), red, (math.atan2(d.z, -d.y) * -1, 0, 0), 0.015)
        kit.ball((x, -0.80, 0.53), 0.06, GOLD, 8, 6)
        for y in (-0.48, 0.10, 0.62):
            kit.box((x, y, 0.18), (0.07, 0.10, 0.28), WOOD_DARK, edge=0.015)
    for y in (-0.48, 0.10, 0.62):
        kit.box((0, y, 0.31), (0.94, 0.11, 0.06), WOOD_DARK, edge=0.015)
    for i in range(5):
        x = (i - 2) * 0.185
        l = 1.62 - 0.05 * abs(i - 2)
        kit.box((x, 0.06, 0.365), (0.168, l, 0.055), red if i in (0, 4) else (WOOD_2 if i % 2 else WOOD), edge=0.018)
        for y in (-0.48, 0.62):
            kit.ball((x, y, 0.392), (0.02, 0.02, 0.01), (0.95, 0.85, 0.65), 6, 4)
    kit.tube([(-0.40, -0.80, 0.53), (0.40, -0.80, 0.53)], 0.032, WOOD_2, 6)
    rope = [(-0.38, -0.80, 0.55), (-0.34, -0.62, 0.50), (-0.20, -0.42, 0.44), (0.0, -0.36, 0.42), (0.20, -0.42, 0.44), (0.34, -0.62, 0.50), (0.38, -0.80, 0.55)]
    kit.tube(rope, 0.020, (0.96, 0.88, 0.70), 5)
    stand = M["empty"]("Stand", (0, 0.10, SLED_SEAT))
    return [kit.object("Sled"), stand], 0.85


# ---- Sunny Shores ----

def bucket_tower(kit, c, r, h, notches=7, rgb=SAND, windows=()):
    """A tower out of a bucket: a little narrower at the top, with notches."""
    c = Vector(c)
    top = r * 0.86
    n = notches * 2
    prof = [(0, r), (h * 0.30, r * 0.955), (h * 0.80, r * 0.885), (h * 0.80, r * 0.98), (h, r * 0.955)]
    tones = [SAND_WET, mix(rgb, SAND_WET, 0.25), rgb, SAND_LIGHT, SAND_LIGHT]
    kit.lathe(c, prof, lambda i, k: tones[i], n, turn=math.pi / n)
    for i in range(notches):
        a = TAU * i / notches
        rr = r * 0.80
        kit.box(c + Vector((math.cos(a) * rr, math.sin(a) * rr, h + 0.028)), (r * 0.28, r * 0.42, 0.07), SAND_LIGHT, (0, 0, a), 0.012)
    kit.lathe(c, [(h + 0.001, r * 0.64), (h + 0.002, r * 0.64)], mix(SAND, SAND_WET, 0.35), n)
    for a, z in windows:
        d = Vector((math.cos(a), math.sin(a), 0))
        s = Vector((-d.y, d.x, 0))
        w, rr = r * 0.14, r * 0.95 + 0.004
        p = c + d * rr + Vector((0, 0, h * z))
        q = [p - s * w, p + s * w, p + s * w + Vector((0, 0, 0.09)) - d * 0.008, p + Vector((0, 0, 0.14)) - d * 0.012, p - s * w + Vector((0, 0, 0.09)) - d * 0.008]
        kit.poly(q, lit(SAND_WET, 0.62), tone=False)


def scallop(kit, c, face, up, size, rgb, tip, ribs=7):
    """A scallop shell lying on a surface that faces `face`."""
    face = Vector(face).normalized()
    up = Vector(up)
    up = (up - face * up.dot(face)).normalized()
    s = up.cross(face)
    c = Vector(c)
    hinge = c - up * size * 0.55
    n = ribs * 2
    rim, mid = [], []
    for i in range(n + 1):
        a = math.radians(-74 + 148 * i / n)
        ridge = i % 2
        R = size * (1.16 if ridge else 1.04)
        d = s * math.sin(a) + up * math.cos(a)
        rim.append(hinge + d * R + face * size * (0.10 if ridge else 0.02))
        mid.append(hinge + d * R * 0.58 + face * size * (0.30 if ridge else 0.20))
    root = hinge + face * size * 0.05
    pale = mix(rgb, CREAM, 0.55)

    def put(q, cols):
        out = (q[1] - q[0]).cross(q[2] - q[0]).dot(face * 1.0 + up * 0.35) > 0
        kit.poly(q if out else q[::-1], cols if out else cols[::-1])
    for i in range(n):
        c0, c1 = (pale, rgb) if i % 2 == 0 else (rgb, pale)
        put([mid[i], mid[i + 1], rim[i + 1], rim[i]], [c0, c1, tip, tip])
        put([root, mid[i + 1], mid[i]], [pale, c1, c0])
        put([rim[i], rim[i + 1], rim[i + 1] - face * size * 0.10, rim[i] - face * size * 0.10], [tip] * 4)
    for q in (-1, 1):      # the two little ears at the hinge
        e = [hinge, hinge + s * q * size * 0.42 + up * size * 0.02, hinge + s * q * size * 0.36 + up * size * 0.26, root]
        put(e, [pale] * 4)


def star(kit, c, face, up, size, rgb, pale):
    """A starfish: five ridged arms with a row of pale dots."""
    face = Vector(face).normalized()
    up = Vector(up)
    up = (up - face * up.dot(face)).normalized()
    s = up.cross(face)
    c = Vector(c)
    mid = c + face * size * 0.26
    for i in range(5):
        a = TAU * i / 5
        dirs = [s * math.sin(t) + up * math.cos(t) for t in (a - TAU / 10, a, a + TAU / 10)]
        side = dirs[1].cross(face)
        v0, v1 = c + dirs[0] * size * 0.42, c + dirs[2] * size * 0.42
        w = size * 0.13
        t0, t1 = c + dirs[1] * size * 0.92 + side * w, c + dirs[1] * size * 0.92 - side * w
        tip = c + dirs[1] * size * 1.06
        ridge = c + dirs[1] * size * 0.90 + face * size * 0.13
        if (v0 - c).dot(side) < 0:
            t0, t1 = t1, t0
        for q, k in (([v0, mid, ridge, t0], 1.0), ([mid, v1, t1, ridge], 0.88), ([t0, ridge, tip], 0.98), ([ridge, t1, tip], 0.90)):
            n = (q[1] - q[0]).cross(q[2] - q[0])
            kit.poly(q if n.dot(face) > 0 else q[::-1], lit(rgb, k))
        for d in (0.30, 0.52, 0.72):
            p = mid.lerp(ridge, d) + face * size * 0.012
            kit.ball(p, size * (0.062 - 0.03 * d), pale, 5, 4)
    kit.ball(mid, size * 0.07, pale, 6, 4)


def sandcastle(M, at, k):
    """Bucket towers and walls round a tall keep, with a gate, shells, a flag,
    and the bucket and spade it was built with. "Castle" is what a pouncing
    dino flattens; "Flag" flies from the top."""
    B = Vector(at)
    base = Kit(M)
    n = 26                                   # the sand it stands on, and a moat
    wob = [1 + 0.035 * math.sin(3 * TAU * i / n + 1) + 0.025 * math.sin(5 * TAU * i / n) for i in range(n)]
    ring = lambda r, z: [Vector((math.cos(TAU * i / n) * r * wob[i], math.sin(TAU * i / n) * r * wob[i] * 0.94, z)) for i in range(n)]
    rows = [(ring(1.02, 0.0), SAND_LIGHT), (ring(0.94, 0.075), SAND_LIGHT), (ring(0.88, 0.075), SAND), (ring(0.80, 0.03), SAND_WET), (ring(0.74, 0.12), SAND), (ring(0.68, 0.15), SAND_LIGHT)]
    base.rings([r for r, _c in rows], lambda i, kk: rows[i][1])
    # Bucket and spade.
    base.move = Matrix.Translation(Vector((0.86, -0.62, 0.17))) @ Euler((0.0, 1.15, -0.5)).to_matrix().to_4x4()
    base.lathe((0, 0, -0.16), [(0, 0.125), (0.27, 0.165), (0.27, 0.185), (0.31, 0.185)], lambda i, kk: CORAL if i < 2 else CREAM, 12)
    base.lathe((0, 0, -0.16), [(0.311, 0.15), (0.312, 0.15)], lit(CORAL, 0.55), 12)
    for i in range(12):
        a0, a1 = TAU * i / 12, TAU * (i + 1) / 12
        if i % 3 == 0:
            q = [(math.cos(a) * r, math.sin(a) * r, z) for a, r, z in ((a0, 0.146, -0.06), (a1, 0.146, -0.06), (a1, 0.159, 0.03), (a0, 0.159, 0.03))]
            base.poly(q, CREAM)
    base.tube([(0.18, 0, 0.13), (0.25, 0.10, 0.16), (0.25, 0.20, 0.17)], 0.014, CREAM, 5)
    base.move = Matrix.Translation(Vector((-0.88, -0.52, 0.0))) @ Euler((0.18, -0.22, 0.6)).to_matrix().to_4x4()
    base.tube([(0, 0, 0.10), (0, 0, 0.50)], 0.026, CREAM, 6)
    base.tube([(-0.075, 0, 0.51), (0.075, 0, 0.51)], 0.030, TEAL, 6)
    base.box((0, 0, 0.08), (0.17, 0.035, 0.24), TEAL, edge=0.015)
    base.move = Matrix()
    bits = Kit(M)     # (too small for an ink line: "Plain")
    scallop(bits, (0.40, -0.86, 0.085), (0.1, -0.5, 1), (0.3, -1, 0), 0.085, (0.98, 0.66, 0.66), CREAM)
    star(bits, (-0.42, -0.86, 0.082), (0, -0.4, 1), (0.4, 1, 0), 0.10, CORAL, CREAM)
    out = [base.object("CastleBase", B, k=k)]
    kit = Kit(M)
    z, f = 0.12, -math.pi / 2
    corners = [(-0.46, -0.40), (0.46, -0.40), (0.46, 0.40), (-0.46, 0.40)]
    for i, (x, y) in enumerate(corners):
        bucket_tower(kit, (x, y, z), 0.205, 0.54 if i < 2 else 0.62, 6, windows=[(f, 0.42)] if i < 2 else [(math.pi / 2, 0.42)])
    for i in range(4):                       # walls between them
        a, b = Vector((*corners[i], 0)), Vector((*corners[(i + 1) % 4], 0))
        d = b - a
        ang = math.atan2(d.y, d.x)
        m = (a + b) / 2
        kit.box(m + Vector((0, 0, z + 0.17)), (d.length - 0.25, 0.15, 0.34), SAND, (0, 0, ang), 0.02)
        count = 5 if abs(d.x) > 0.5 else 4
        for q in range(count):
            p = a.lerp(b, 0.5 + (q - (count - 1) / 2) * 0.13 / d.length)
            kit.box(p + Vector((0, 0, z + 0.37)), (0.075, 0.13, 0.07), SAND_LIGHT, (0, 0, ang), 0.012)
    # The gate: a dark arch with a raised edge, and a drawbridge over the moat.
    y = -0.40 - 0.078
    curve = [(math.cos(math.pi * i / 8), math.sin(math.pi * i / 8)) for i in range(9)]
    kit.poly([(-0.10, y - 0.004, z), (0.10, y - 0.004, z)] + [(c * 0.10, y - 0.004, z + 0.13 + s * 0.10) for c, s in curve], (0.40, 0.27, 0.20), tone=False)
    for i in range(8):
        (c0, s0), (c1, s1) = curve[i], curve[i + 1]
        q = [(c0 * 0.10, z + 0.13 + s0 * 0.10), (c0 * 0.145, z + 0.13 + s0 * 0.145), (c1 * 0.145, z + 0.13 + s1 * 0.145), (c1 * 0.10, z + 0.13 + s1 * 0.10)]
        kit.poly([(px, y - 0.022, pz) for px, pz in q], SAND_LIGHT if i % 2 else mix(SAND_LIGHT, SAND, 0.6))
    kit.box((0, y - 0.20, 0.135), (0.21, 0.36, 0.03), WOOD_2, (0.12, 0, 0), 0.008)
    # The keep: two buckets, one on the other.
    bucket_tower(kit, (0, 0.02, z), 0.335, 0.72, 8, windows=[(f - 0.5, 0.60), (f + 0.5, 0.60), (f, 0.36)])
    bucket_tower(kit, (0, 0.02, z + 0.72), 0.205, 0.34, 6, windows=[(f, 0.25)])
    bits2 = Kit(M)
    scallop(bits2, (0, 0.02 - 0.312, z + 0.585), (0, -1, 0.12), (0, 0, 1), 0.085, (0.98, 0.66, 0.66), CREAM)
    for sx in (-1, 1):
        scallop(bits2, (sx * 0.27, y - 0.002, z + 0.19), (0, -1, 0.05), (0, 0, 1), 0.05, (0.99, 0.80, 0.55), CREAM, 5)
    out.append(kit.object("Castle", B, (0, 0, 0.10), k))
    out.append(bits.object("Plain_Bits", B, k=k))
    out.append(bits2.object("Plain_CastleBits", B, (0, 0, 0.10), k))   # (goes down and up with it)
    flag = Kit(M)
    top = z + 0.72 + 0.34
    flag.tube([(0, 0.02, top - 0.05), (0, 0.02, top + 0.42)], 0.014, WOOD_DARK, 5)
    flag.ball((0, 0.02, top + 0.43), 0.026, GOLD, 6, 4)
    wave = [(0, 0), (0.09, 0.025), (0.18, -0.005), (0.28, 0.02)]
    for i in range(3):
        (x0, w0), (x1, w1) = wave[i], wave[i + 1]
        h0, h1 = 0.10 * (1 - x0 / 0.29), 0.10 * (1 - x1 / 0.29)
        zc = top + 0.31
        flag.poly([(x0, 0.02 + w0, zc - h0), (x1, 0.02 + w1, zc - h1), (x1, 0.02 + w1, zc + h1), (x0, 0.02 + w0, zc + h0)], CORAL if i != 1 else CREAM, both=True)
    out.append(flag.object("Flag", B, (0, 0.02, top), k))
    return out, 0.95 * k


def palm(M, at, k, lean, seed=0):
    """A ringed, leaning trunk and long fronds cut into leaflets."""
    rnd = random.Random(seed)
    kit = Kit(M)
    H = 4.2
    at_t = lambda t: Vector((lean.x * H * t * t, lean.y * H * t * t, H * t))
    n = 13
    for i in range(n):                       # each ring flares out over the one above
        t0, t1 = i / n, (i + 1) / n
        r0, r1 = 0.25 - 0.10 * t0 + (0.10 * (1 - i / 2) if i < 2 else 0), 0.25 - 0.10 * t1
        a, b = at_t(t0), at_t(t1)
        ring = lambda c, r: [c + Vector((math.cos(TAU * (q + 0.5 * (i % 2)) / 9) * r, math.sin(TAU * (q + 0.5 * (i % 2)) / 9) * r, 0)) for q in range(9)]
        c = WOOD_2 if i % 2 else WOOD
        kit.rings([ring(a, r0 * 0.90), ring(a.lerp(b, 0.78), r1 * 1.13), ring(b, r1 * 1.0)],
                  lambda j, q, c=c: lit(c, (0.74, 1.05, 0.95)[j]), caps=(False, i == n - 1))
    top = at_t(1.0)
    for i in range(4):
        a = i * TAU / 4 + 0.5
        kit.ball(top + Vector((math.cos(a) * 0.20, math.sin(a) * 0.20, -0.14)), 0.135, lambda u: mix((0.40, 0.27, 0.18), (0.60, 0.42, 0.27), 0.5 + 0.5 * u.z), 8, 6)
    greens = [(0.33, 0.68, 0.32), (0.27, 0.60, 0.30), (0.42, 0.75, 0.34)]
    for i in range(10):
        high = i >= 7                        # three young ones reaching up
        a = (TAU * i / 7 if not high else TAU * (i - 7) / 3 + 0.4) + rnd.uniform(-0.12, 0.12)
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0))
        L, rise, drop = (1.55, 1.05, 0.95) if high else (rnd.uniform(2.05, 2.35), 0.62, 1.55)
        spine = lambda t: top + out * L * t * (1 - 0.10 * t) + Vector((0, 0, 0.05 + rise * t - drop * t * t))
        c = greens[i % 3]
        kit.tube([spine(t / 6) for t in range(7)], [0.035 - 0.004 * t for t in range(7)], mix(c, (0.75, 0.78, 0.35), 0.45), 4)
        m = 9
        for j in range(m):
            t0, t1 = 0.10 + 0.88 * j / m, 0.10 + 0.88 * (j + 0.92) / m
            wide = 0.44 * math.sin(math.pi * min(1.0, 0.20 + 0.76 * (j + 0.5) / m)) + 0.05
            p0, p1 = spine(t0), spine(t1)
            d = (p1 - p0).normalized()
            for s in (-1, 1):
                end = p1 + side * s * wide + d * wide * 0.45 - Vector((0, 0, wide * 0.42))
                mid = p0.lerp(p1, 0.35) + side * s * wide * 0.55 + d * 0.02 - Vector((0, 0, wide * 0.10))
                q = [p0, mid, end, p1] if s < 0 else [p0, p1, end, mid]
                dark, light = lit(c, 0.84), lit(c, 1.08)
                kit.poly(q, [dark, light, light, dark] if s < 0 else [dark, dark, light, light], both=True, tone=False)
        t = spine(1.0)
        kit.poly([spine(0.93) - side * 0.05, t + out * 0.10 - Vector((0, 0, 0.08)), spine(0.93) + side * 0.05], c, both=True, tone=False)
    return [kit.object("Prop_Palm", at, k=k)], 0.55 * k


def umbrella(M, at, k):
    """A big scalloped beach umbrella, leaning a little, with a towel laid out
    in its shade ("Stand": where a dino lies down)."""
    kit = Kit(M)
    kit.lathe((0, 0, 0), [(0, 0.30), (0.06, 0.24), (0.11, 0.10)], lambda i, kk: SAND_LIGHT if i else SAND, 10)
    # The towel.
    tw, tl = 0.47, 0.88
    kit.move = Matrix.Translation(Vector((0.62, -0.42, 0.0))) @ Euler((0, 0, 0.28)).to_matrix().to_4x4()
    bars = [TEAL, CREAM, TEAL, TEAL, TEAL, CREAM, TEAL, TEAL, TEAL, CREAM, TEAL]
    for i, c in enumerate(bars):
        y0, y1 = -tl + 2 * tl * i / len(bars), -tl + 2 * tl * (i + 1) / len(bars)
        lift = lambda y: 0.03 + 0.012 * math.sin(y * 7)
        kit.poly([(-tw, y0, lift(y0)), (tw, y0, lift(y0)), (tw, y1, lift(y1)), (-tw, y1, lift(y1))], c)
    kit.poly([(-tw, -tl, 0), (tw, -tl, 0), (tw, -tl, 0.03), (-tw, -tl, 0.03)], TEAL)
    for i in range(10):
        x = -tw + 0.05 + (2 * tw - 0.1) * i / 9
        kit.poly([(x - 0.022, -tl - 0.09, 0.01), (x + 0.022, -tl - 0.09, 0.01), (x + 0.03, -tl, 0.03), (x - 0.03, -tl, 0.03)], CREAM)
    tilt = Matrix.Translation(Vector((0, 0, 0.0))) @ Euler((-0.07, 0.10, 0)).to_matrix().to_4x4()
    kit.move = tilt
    kit.tube([(0, 0, -0.1), (0, 0, 1.2), (0, 0, 2.62)], [0.052, 0.050, 0.046], CREAM, 8)
    for z in (0.75, 1.55):
        kit.lathe((0, 0, z), [(0, 0.062), (0.07, 0.062)], CORAL, 8)
    segs = 10
    prof = [(0.0, 2.58), (0.50, 2.50), (1.00, 2.31), (1.50, 2.00)]
    pt = lambda a, r, z: Vector((math.cos(a) * r, math.sin(a) * r, z))
    for i in range(segs):
        a0, a1 = TAU * i / segs, TAU * (i + 1) / segs
        am = (a0 + a1) / 2
        c = CORAL if i % 2 else CREAM
        for j in range(3):
            (r0, z0), (r1, z1) = prof[j], prof[j + 1]
            sag = lambda r: 0.985 - 0.012 * r      # (the cloth dips between the ribs)
            for b0, b1, s0, s1 in ((a0, am, 1, 0), (am, a1, 0, 1)):
                f = lambda a, r, z, rib: pt(a, r if rib else r * sag(r), z if rib else z - 0.035 * r / 1.5)
                q = [f(b0, r0, z0, s0), f(b0, r1, z1, s0), f(b1, r1, z1, s1), f(b1, r0, z0, s1)]
                if j == 0:
                    q = [q[0], q[1], q[2]]
                kit.poly(q, lit(c, 1.0 if s0 else 0.95))
                kit.poly([p - Vector((0, 0, 0.03)) for p in q[::-1]], lit(c, 0.70), tone=False)
        steps = 4                                 # the scalloped edge
        for q in range(steps):
            b0, b1 = a0 + (a1 - a0) * q / steps, a0 + (a1 - a0) * (q + 1) / steps
            d0, d1 = 0.07 + 0.13 * math.sin(math.pi * q / steps), 0.07 + 0.13 * math.sin(math.pi * (q + 1) / steps)
            rr = lambda b: 1.5 * (1 - 0.03 * math.sin(math.pi * (b - a0) / (a1 - a0)))
            zz = lambda b: 2.0 - 0.035 * math.sin(math.pi * (b - a0) / (a1 - a0))
            kit.poly([pt(b0, rr(b0), zz(b0) - d0), pt(b1, rr(b1), zz(b1) - d1), pt(b1, rr(b1), zz(b1)), pt(b0, rr(b0), zz(b0))], lit(c, 0.92), both=True)
        kit.tube([pt(a0, 0.05, 2.545), pt(a0, 1.0, 2.285), pt(a0, 1.49, 1.985)], 0.014, WOOD_2, 4)
        kit.tube([pt(a0, 0.05, 1.98), pt(a0, 0.92, 2.30)], 0.011, WOOD_2, 4)
    kit.lathe((0, 0, 1.94), [(0, 0.075), (0.08, 0.075)], WOOD_2, 8)
    kit.lathe((0, 0, 2.58), [(0, 0.05), (0.05, 0.085), (0.13, 0.085), (0.20, 0.02)], GOLD, 8)
    kit.move = Matrix()
    stand = M["empty"]("Stand", Vector(at) + Vector((0.62, -0.42, 0.03)) * k)
    return [kit.object("Prop_Umbrella", at, k=k), stand], 0.30 * k


def deck_chair(M):
    """A folding chair with a striped sling, room for a dino, and a pillow. It faces -y."""
    kit = Kit(M)

    def bar(a, b, w=0.075):
        a, b = Vector(a), Vector(b)
        d = b - a
        kit.box((a + b) / 2, (w, d.length + w * 0.6, w), WOOD, (math.atan2(d.z, math.hypot(d.x, d.y)) * (1 if d.y > 0 else -1), 0, 0), 0.016)
    for sx in (-1, 1):
        x = sx * 0.56
        bar((x, -0.80, 0.40), (x, 0.70, 0.055))                   # the leg that crosses
        bar((sx * 0.48, -0.55, 0.055), (sx * 0.48, 0.92, 1.12))   # the one that holds the back
        bar((sx * 0.60, 0.20, 0.52), (sx * 0.60, 0.72, 0.10), 0.055)
        kit.ball((sx * 0.61, 0.02, 0.29), 0.045, GOLD, 8, 5)
    for p, w in (((0, -0.80, 0.42), 1.24), ((0, 0.92, 1.13), 1.06), ((0, 0.70, 0.06), 1.20), ((0, -0.55, 0.06), 1.02)):
        kit.box(p, (w, 0.08, 0.08), WOOD_2, edge=0.018)
    # The sling hangs between the front bar and the top one.
    line = [(-0.82, 0.47), (-0.62, 0.36), (-0.34, 0.285), (-0.04, 0.29), (0.26, 0.42), (0.52, 0.66), (0.74, 0.92), (0.92, 1.18)]
    n = 7
    for i in range(len(line) - 1):
        (y0, z0), (y1, z1) = line[i], line[i + 1]
        for j in range(n):
            x0, x1 = -0.44 + 0.88 * j / n, -0.44 + 0.88 * (j + 1) / n
            dip = lambda x, q: -0.05 * (1 - (x / 0.44) ** 2) * math.sin(math.pi * q / (len(line) - 1))
            c = (TEAL, CREAM, CORAL, CREAM)[j % 4] if j < 4 else (CREAM, CORAL, CREAM, TEAL)[(j - 3) % 4]
            kit.poly([(x0, y0, z0 + dip(x0, i)), (x1, y0, z0 + dip(x1, i)), (x1, y1, z1 + dip(x1, i + 1)), (x0, y1, z1 + dip(x0, i + 1))], c, both=True)
    kit.box((0, 0.74, 1.00), (0.66, 0.30, 0.13), CREAM, (0.86, 0, 0), 0.05)
    stand = M["empty"]("Stand", (0, -0.10, 0.27))
    return [kit.object("Chair"), stand], 0.85


def starfish(M, at, k, turn=0.0):
    kit = Kit(M)
    star(kit, (0, 0, 0.012), (0, 0, 1), (math.sin(turn), math.cos(turn), 0), 0.27, CORAL, CREAM)
    return [kit.object("Prop_Starfish", at, k=k)], 0.0


def shell(M, at, k, turn=0.0):
    kit = Kit(M)
    scallop(kit, (0, 0, 0.0), (0, -0.25, 1), (math.sin(turn), -math.cos(turn), 0), 0.17, (0.98, 0.62, 0.64), CREAM, 8)
    return [kit.object("Prop_Shell", at, k=k)], 0.0
