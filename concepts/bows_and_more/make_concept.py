"""Concept only (not in the game yet): bows, bowties and other things for a dino's head and back, modeled over the
game's own dinos. show_concept.gd takes the pictures.
blender -b --factory-startup --python-exit-code 1 --python concepts/bows_and_more/make_concept.py -- [species …]"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "..", "..", "godot", "models")
OUT = os.path.join(HERE, "models")
os.makedirs(OUT, exist_ok=True)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
TAU = math.tau


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def dark(c, k=0.82):
    return tuple(v * k for v in c)


def ease(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


WHITE, CREAM, GOLD, LEAF = rgb("#fffaf0"), rgb("#f6efdf"), rgb("#f2b92f"), rgb("#6bad70")
PINK, RED, NAVY, TEAL = rgb("#f58fb2"), rgb("#e0555c"), rgb("#46569c"), rgb("#55b8b0")


# ---- Shapes ----
class Thing:
    """One accessory being built: every shape goes into one mesh, with a color per point."""

    def __init__(self):
        self.bm, self.col = bmesh.new(), []

    def v(self, p, c):
        self.col.append(c)
        return self.bm.verts.new(p)

    def face(self, *q):
        if len(set(q)) > 2:
            self.bm.faces.new(q)

    def tube(self, P, r, color, closed=False, sides=12, flat=1.0, face_to=None):
        """A cord (flat: a strap, thin the way face_to(i) looks) along points. r and color may be functions of 0 … 1."""
        n, rings, up = len(P), [], None
        for i, p in enumerate(P):
            go = (P[(i + 1) % n if closed else min(n - 1, i + 1)] - P[i - 1 if closed or i else 0]).normalized()
            if face_to:
                a = face_to(i)
            else:
                a = up if up else (Z if abs(go.z) < 0.9 else X)
            a = (a - go * a.dot(go)).normalized()
            up, b = a, go.cross(a)
            t = i / max(1, n - 1)
            R, c = r(t) if callable(r) else r, color(t) if callable(color) else color
            rings.append([self.v(p + (a * math.cos(TAU * k / sides) * flat + b * math.sin(TAU * k / sides)) * R, c) for k in range(sides)])
        for i in range(n if closed else n - 1):
            q, w = rings[i], rings[(i + 1) % n]
            for k in range(sides):
                self.face(q[k], q[(k + 1) % sides], w[(k + 1) % sides], w[k])
        if not closed:
            self.face(*rings[0]), self.face(*rings[-1])

    def round(self, at, axis, prof, color, segs=36, wob=None):
        """A round shape spun round an axis from (up, out) pairs; color(up index, angle); wob(angle, out): how much it's bent up."""
        a = Vector(axis).normalized()
        e = (X - a * a.x).normalized()
        f = a.cross(e)
        rings = []
        for i, (h, r) in enumerate(prof):
            rings.append([self.v(at + a * (h + (wob(TAU * k / segs, r) if wob else 0)) + (e * math.cos(TAU * k / segs) + f * math.sin(TAU * k / segs)) * max(r, 1e-4),
                                 color(i, TAU * k / segs) if callable(color) else color) for k in range(segs)])
        for q, w in zip(rings, rings[1:]):
            for k in range(segs):
                self.face(q[k], q[(k + 1) % segs], w[(k + 1) % segs], w[k])

    def ball(self, at, r, color, axes=(X, Y, Z), squash=(1, 1, 1), segs=20):
        rows, half = [], segs // 2
        for i in range(half + 1):
            b = math.pi * i / half
            rows.append([self.v(at + axes[0] * (r * squash[0] * math.sin(b) * math.cos(TAU * k / segs)) + axes[1] * (r * squash[1] * math.sin(b) * math.sin(TAU * k / segs))
                                + axes[2] * (r * squash[2] * math.cos(b)), color) for k in range(segs)])
        for q, w in zip(rows, rows[1:]):
            for k in range(segs):
                self.face(q[k], q[(k + 1) % segs], w[(k + 1) % segs], w[k])

    def sheet(self, rows, thick, color):
        """A grid of points as cloth with some thickness. color(i, j)."""
        n, m = len(rows), len(rows[0])
        N = []
        for i in range(n):
            N.append([])
            for j in range(m):
                d1 = rows[min(n - 1, i + 1)][j] - rows[max(0, i - 1)][j]
                d2 = rows[i][min(m - 1, j + 1)] - rows[i][max(0, j - 1)]
                q = d1.cross(d2)
                N[-1].append(q.normalized() if q.length > 1e-9 else Z)
        side = [[[self.v(rows[i][j] + N[i][j] * s * thick / 2, color(i, j)) for j in range(m)] for i in range(n)] for s in (1, -1)]
        for g in side:
            for i in range(n - 1):
                for j in range(m - 1):
                    self.face(g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j])
        rim = [(0, j) for j in range(m)] + [(i, m - 1) for i in range(1, n)] + [(n - 1, j) for j in range(m - 2, -1, -1)] + [(i, 0) for i in range(n - 2, 0, -1)]
        for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
            self.face(side[0][a][b], side[0][c][d], side[1][c][d], side[1][a][b])

    def box(self, at, axes, half, color, power=5.0, segs=40):
        """A rounded box (power: how square; color(x, y, z), each -1 … 1)."""
        rows = []
        for i in range(segs // 2 + 1):
            b = math.pi * i / (segs // 2)
            row = []
            for k in range(segs):
                a = TAU * k / segs
                d = Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), math.cos(b)))
                d /= (abs(d.x) ** power + abs(d.y) ** power + abs(d.z) ** power) ** (1 / power)
                row.append(self.v(at + sum((axes[q] * (d[q] * half[q]) for q in range(3)), Vector()), color(*d) if callable(color) else color))
            rows.append(row)
        for q, w in zip(rows, rows[1:]):
            for k in range(segs):
                self.face(q[k], q[(k + 1) % segs], w[(k + 1) % segs], w[k])

    def done(self, name, species, root):
        me = bpy.data.meshes.new(name)
        lay = self.bm.verts.layers.float_color.new("Col")
        for v, c in zip(self.bm.verts, self.col):
            v[lay] = (*c, 1.0)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=2e-4)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me)
        for p in me.polygons:
            p.use_smooth = True
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = me.color_attributes.find("Col")
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        m = bpy.data.materials.new(name)
        me.materials.append(m)
        o.parent = root


def bow(t, at, out, right, size, color, tails=0.0, knot=None, dots=None, slim=1.0, fall=None, drape=None, tail_wide=0.20):
    """A plump ribbon bow. out: the way it faces; right: along its loops; size: how far each loop reaches;
    tails: how long its two ribbon ends are (fall: which way each goes, drape: what lays them on the skin); dots: polka dots in this color."""
    n = Vector(out).normalized()
    r = (Vector(right) - n * Vector(right).dot(n)).normalized()
    u = n.cross(r)
    if u.z < 0:
        u = -u
    crease = dark(color, 0.78)
    spots = [(0.56, 0.34), (0.60, -0.34), (0.86, 0.02), (0.90, 0.62), (0.90, -0.62), (0.34, 0.0)]
    N, K = (110, 150) if dots else (44, 64)
    for s in (1, -1):
        rows = []
        for i in range(N + 1):
            f = i / N
            row = []
            for k in range(K):
                a = TAU * k / K
                v, w = math.sin(a), math.cos(a)     # up the loop, and out of its face
                tall = 0.17 + 0.47 * ease(0.0, 0.82, f)
                puff = (0.10 + 0.21 * math.sin(math.pi * min(1.0, f * 0.93 + 0.05)) ** 0.8)
                end = math.sqrt(max(0.0, 1 - (max(0.0, f - 0.74) / 0.26) ** 2.4))       # its end rounds off
                vv = math.copysign(abs(v) ** 0.80, v)
                folds = 0.0
                for c0 in (-0.36, 0.36):                                       # two soft pleats running out of the knot
                    folds += math.exp(-((vv - c0) / 0.15) ** 2)
                folds *= (1 - ease(0.20, 0.72, f)) * ease(0.0, 0.08, f)
                x = f * (0.96 + 0.09 * vv * vv)                          # the corners reach a little further than the middle
                y = vv * tall * slim * (0.62 + 0.38 * end)
                z = w * puff * (0.30 + 0.70 * end) * (1 - 0.42 * folds)
                p = at + r * (s * size * x) + u * (size * (y + 0.05 * f)) + n * (size * (z - 0.10 * f * f))
                q = min(1.0, folds) * ease(0.0, 0.3, w)
                c = tuple(m * (1 - q) + n_ * q for m, n_ in zip(color, crease))
                if dots and w > 0:
                    for fx, fv in spots:
                        if ((f - fx) / 0.085) ** 2 + ((vv * tall - fv * 0.64) / 0.080) ** 2 < 1:
                            c = dots
                row.append(t.v(p, c))
            rows.append(row)
        for q, w in zip(rows, rows[1:]):
            for k in range(K):
                t.face(q[k], q[(k + 1) % K], w[(k + 1) % K], w[k])
        t.face(*rows[0]), t.face(*rows[-1])
        if tails:
            path = drape(at, fall(s), tails)
            wide, g = size * tail_wide, []
            for i, (q, m) in enumerate(path):
                f = i / (len(path) - 1)
                go = (path[min(len(path) - 1, i + 1)][0] - path[max(0, i - 1)][0]).normalized()
                across = m.cross(go).normalized()
                g.append([q + across * (e * wide * (0.60 + 0.50 * f)) + go * (abs(e) * wide * 0.75 * ease(0.70, 1.0, f)) + m * (0.034 + size * (0.05 + 0.07 * math.sin(f * 6.0 + s))) for e in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
            t.sheet(g, size * 0.09, lambda i, j: color)
    t.box(at + n * size * 0.06, (r, u, n), (size * 0.17, size * 0.235 * (0.7 + 0.3 * slim), size * 0.20), knot or color, 2.8, 24)


# ---- Each dino ----
class Dino:
    """The game's own model, standing: what everything is fitted to."""

    def __init__(self, species):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, species + ".glb"))
        self.sp = species
        body = bpy.data.objects["Body"]
        keys = body.data.shape_keys.key_blocks if body.data.shape_keys else []
        for k in keys:
            k.value = 1.0 if k.name == "grown" else 0.0
        bpy.context.view_layer.update()
        ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = ev.to_mesh()
        P = [body.matrix_world @ v.co for v in me.vertices]
        self.tree = BVHTree.FromPolygons(P, [tuple(f.vertices) for f in me.polygons])
        self.lo, self.hi = Vector([min(p[i] for p in P) for i in range(3)]), Vector([max(p[i] for p in P) for i in range(3)])
        F = [tuple(f.vertices) for f in me.polygons]
        for o in bpy.data.objects:       # (with its legs and tail, for ribbons to lie on)
            if o.type == "MESH" and (o.name.startswith("Leg") or o.name == "Tail"):
                k = len(P)
                P += [o.matrix_world @ v.co for v in o.data.vertices]
                F += [tuple(k + i for i in f.vertices) for f in o.data.polygons]
        self.whole = BVHTree.FromPolygons(P, F)
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        self.root = bpy.data.objects.new("Things", None)
        bpy.context.collection.objects.link(self.root)

    def down(self, x, y):
        """The skin right under a point high up: (where, which way it faces)."""
        p, n, _f, _d = self.tree.ray_cast(Vector((x, y, 3)), -Z)
        return p, n

    def toward(self, start, end):
        a, b = Vector(start), Vector(end)
        p, n, _f, _d = self.tree.ray_cast(a, (b - a).normalized())
        return p, n

    def skin_out(self, c, d):
        """From inside, out to the skin."""
        p, n, _f, _d = self.tree.ray_cast(c, d)
        return (p, n) if p else (c + d * 0.25, d)

    def drape(self, at, way, length, steps=22):
        """A ribbon lying on the dino from under `at`, off toward `way`: points along it and which way the skin faces."""
        p, n, _f, _d = self.whole.find_nearest(at)
        out, way = [], Vector(way).normalized()
        for _ in range(steps + 1):
            out.append((p, n))
            go = (way - n * way.dot(n)).normalized()
            q = p + go * length / steps
            hit, m, _f, _d = self.whole.ray_cast(q + n * 0.15, -n, 0.4)
            p, n = (hit, (n * 2 + m).normalized()) if hit and (hit - q).length < 0.06 else (q, n)
        for _ in range(4):
            out = [out[0]] + [((out[i - 1][0] + out[i][0] * 2 + out[i + 1][0]) / 4, (out[i - 1][1] + out[i][1] * 2 + out[i + 1][1]).normalized()) for i in range(1, steps)] + [out[-1]]
        return out

    def ring(self, c, axis, out, n=96, soft=6, turn=0.0):
        """A loop round the body or neck, `out` off the skin, starting in front."""
        a = Vector(axis).normalized()
        e = (-Y - a * -a.y).normalized()
        f = a.cross(e)
        R = []
        for i in range(n):
            d = e * math.cos(TAU * i / n) + f * math.sin(TAU * i / n)
            p, _n = self.skin_out(c, d)
            R.append((p - c).length)
        for _ in range(soft):
            R = [max(R[i], (R[i - 1] + 2 * R[i] + R[(i + 1) % n]) / 4) for i in range(n)]
        dirs = [e * math.cos(TAU * i / n) + f * math.sin(TAU * i / n) for i in range(n)]
        return [c + d * (r + out) for d, r in zip(dirs, R)], dirs


# Where things sit, m (y: front is minus). hat: (y, how far a hat leans back, its size). side: a bow by the ear (x, y).
# neck: the middle of the neck and which way it points. back: y of what rides on the back, and how big.
AT = {
    "blob": {"hat": (-0.44, 0.08, 1.0), "side": (-0.20, -0.36), "neck": ((0, -0.29, 0.690), (0, -0.28, 1)), "back": (0.36, 1.12), "waist": ((0, 0.34, 0.55), (0, 1, -0.50))},
    "triceratops": {"hat": (-0.47, -0.06, 0.92), "side": (-0.30, -0.33), "neck": ((0, -0.33, 0.70), (0, -0.25, 1)), "back": (0.40, 1.12), "waist": ((0, 0.36, 0.53), (0, 1, -0.50))},
    "run_dino": {"hat": (-0.55, -0.12, 0.95), "side": (-0.20, -0.42), "neck": ((0, -0.27, 0.915), (0, -0.32, 1)), "back": (0.12, 1.08), "waist": ((0, 0.02, 0.64), (0, -0.62, 1))},
    "swim_dino": {"hat": (-0.46, 0.02, 0.95), "side": (-0.17, -0.48), "neck": ((0, -0.31, 0.74), (0, -0.35, 1)), "back": (0.28, 1.0), "waist": ((0, 0.50, 0.42), (0, 1, -0.25))},
    "flyno": {"hat": (-0.52, -0.04, 0.95), "side": (-0.20, -0.44), "neck": ((0, -0.30, 0.72), (0, -0.30, 1)), "back": (0.26, 0.9), "waist": ((0, 0.40, 0.60), (0, 1, -0.45))},
}


def seat(d, tip=0.0):
    """Where a hat goes: (the top of the head, its axis, its size)."""
    y, lean, size = AT[d.sp]["hat"]
    p, _n = d.down(0.0004, y)
    return p, Vector((tip, lean, 1)).normalized(), size


def basis(a):
    e = (X - a * a.x).normalized()
    return e, a.cross(e)


# ---- For the head ----
def head_bow(d, t, color=PINK, tails=0.0, size=0.175, dots=None):
    x, y = AT[d.sp]["side"]
    p, n = d.down(x, y)
    out = (n * 0.55 + Vector((-0.30, -0.75, 0.25))).normalized()
    bow(t, p + n * size * 0.24, out, Vector((1.0, -0.18, 0.42)), size, color, tails, dots=dots, drape=d.drape, fall=lambda s: Vector((-0.3, -0.10 if s < 0 else 0.85, -1)))


def daisy(t, at, n, r, petals, middle, count=7):
    n = n.normalized()
    e = n.cross(Z if abs(n.z) < 0.9 else X).normalized()
    f = n.cross(e)
    for i in range(count):
        a = TAU * i / count
        o = e * math.cos(a) + f * math.sin(a)
        t.ball(at + o * r * 0.60 + n * r * 0.05, r * 0.46, petals, (o, n.cross(o), n), (1.0, 0.80, 0.34), 12)
    t.ball(at + n * r * 0.14, r * 0.36, middle, (e, f, n), (1, 1, 0.65), 12)


def rose(t, at, n, r, c):
    n = n.normalized()
    e = n.cross(Z if abs(n.z) < 0.9 else X).normalized()
    f = n.cross(e)
    t.ball(at, r * 0.80, c, (e, f, n), (1, 1, 0.78), 16)
    P = []
    for i in range(34):     # a swirl on top
        g = i / 33
        a, q = g * TAU * 1.9, r * (0.10 + 0.52 * g)
        P.append(at + (e * math.cos(a) + f * math.sin(a)) * q + n * r * (0.72 - 0.50 * g * g))
    t.tube(P, r * 0.14, dark(c, 0.86), sides=8)


def leaf(t, at, d, n, L, W, c=LEAF):
    d, n = d.normalized(), n.normalized()
    s = d.cross(n).normalized()
    t.sheet([[at + d * L * f + s * (q * W * math.sin(math.pi * min(0.97, 0.06 + f * 0.92)) ** 0.75) + n * (abs(q) * W * 0.30 + 0.30 * L * f * (1 - f)) for q in (-1, -0.5, 0, 0.5, 1)] for f in [i / 10 for i in range(11)]],
            0.012, lambda i, j: dark(c, 0.8) if j == 2 else c)


def crown_ring(d, drop, out):
    """A loop round the top of the head, lying on it like a crown of flowers."""
    p, a, k = seat(d)
    return d.ring(p - a * drop, a, out, 72, 10)


def flower_crown(d, t):
    P, D = crown_ring(d, 0.10, 0.008)
    t.tube(P, 0.020, rgb("#5e9a5c"), True)
    n = 9
    kinds = [("d", WHITE, GOLD), ("r", rgb("#f48fb4"), None), ("d", rgb("#ffd9e6"), GOLD), ("r", rgb("#ffb27a"), None), ("d", rgb("#c9b6f2"), WHITE)]
    a = seat(d)[1]
    for i in range(n):
        q = int((i + 0.5) / n * len(P)) % len(P)
        o = (D[q] * 0.8 + a * 0.75).normalized()
        kind, c, m = kinds[i % len(kinds)]
        if kind == "d":
            daisy(t, P[q] + o * 0.018, o, 0.082, c, m)
        else:
            rose(t, P[q] + o * 0.026, o, 0.068, c)
        w = int((i + 1.0) / n * len(P)) % len(P)
        go = (P[(w + 1) % len(P)] - P[w - 1]).normalized()
        for s in (1, -1):
            leaf(t, P[w], go * s * 0.7 + a * (0.5 if s > 0 else -0.35) + D[w] * 0.3, D[w] + a * 0.4, 0.100, 0.032)


def straw_hat(d, t, ribbon=RED):
    p, a, k = seat(d, -0.10)
    base = p - a * 0.075
    straw, weave = rgb("#f3d58b"), rgb("#e2ba66")
    prof = [(-0.012, 0.10), (-0.012, 0.20), (-0.020, 0.29), (-0.030, 0.375), (-0.016, 0.392), (0.004, 0.375), (0.014, 0.30), (0.020, 0.235), (0.030, 0.215), (0.05, 0.212), (0.085, 0.207),
            (0.100, 0.205), (0.13, 0.198), (0.165, 0.180), (0.192, 0.145), (0.208, 0.09), (0.213, 0.03), (0.213, 0.0)]
    rows, color = [], []
    for (h0, r0), (h1, r1) in zip(prof, prof[1:]):   # finer, so rings of weave can show
        for f in (0, 0.25, 0.5, 0.75):
            rows.append((h0 + (h1 - h0) * f, r0 + (r1 - r0) * f))
    rows.append(prof[-1])
    t.round(base, a, [(h * k, r * k) for h, r in rows], lambda i, g: ribbon if 0.042 < rows[i][0] < 0.090 else (weave if i % 5 == 0 else straw), 60,
            lambda g, r: 0.030 * max(0.0, r - 0.20) / 0.19 * math.sin(2 * g + 0.6))
    e, f = basis(a)
    g = math.radians(208)      # its bow, on the side you see
    o = e * math.cos(g) + f * math.sin(g)
    bow(t, base + a * 0.066 * k + o * 0.222 * k, o, a.cross(o), 0.105, ribbon)


def top_hat(d, t, felt=rgb("#4a4560"), band=PINK):
    p, a, k = seat(d, -0.24)
    e, f = basis(a)
    base = p - a * 0.022 - X * 0.03
    k *= 0.92
    prof = [(-0.004, 0.0), (-0.004, 0.12), (0.000, 0.19), (0.012, 0.202), (0.022, 0.190), (0.020, 0.135), (0.030, 0.122), (0.034, 0.121), (0.078, 0.119), (0.082, 0.119), (0.16, 0.124), (0.225, 0.137), (0.240, 0.132), (0.246, 0.118), (0.246, 0.06), (0.246, 0.0)]
    t.round(base, a, [(h * k, r * k) for h, r in prof], lambda i, g: band if 7 <= i <= 8 else felt, 44, lambda g, r: 0.020 * max(0.0, r - 0.13) / 0.07 * math.cos(2 * g) * k)
    g = math.radians(215)
    o = e * math.cos(g) + f * math.sin(g)
    daisy(t, base + a * 0.060 * k + o * 0.130 * k, o, 0.046, WHITE, GOLD)


def little_crown(d, t):
    p, a, k = seat(d, -0.20)
    base = p - a * 0.030
    n, R, H = 5, 0.125 * k, 0.085 * k
    N = 100
    rows = []
    for j in range(7):
        q = j / 6
        row = []
        for i in range(N + 1):
            g = TAU * i / N
            up = abs(math.cos(g * n / 2)) ** 1.7        # its points
            h = q * (H + 0.115 * k * up)
            r = R * (1 + 0.20 * q)
            e, f = basis(a)
            row.append(base + a * h + (e * math.cos(g) + f * math.sin(g)) * r)
        rows.append(row)
    t.sheet(rows, 0.022, lambda i, j: GOLD)
    e, f = basis(a)
    t.tube([base + a * 0.012 + (e * math.cos(TAU * i / 48) + f * math.sin(TAU * i / 48)) * R for i in range(48)], 0.021, dark(GOLD, 0.90), True)
    gems = [rgb("#f0708f"), rgb("#6cc3e8"), rgb("#8bd08a"), rgb("#b892ec"), rgb("#ff9c5b")]
    for i in range(n):
        g = TAU * i / n
        o = e * math.cos(g) + f * math.sin(g)
        t.ball(base + a * (H + 0.130 * k) + o * R * 1.215, 0.027, WHITE, segs=14)
        t.ball(base + a * H * 0.78 + o * R * 1.20, 0.026, gems[i], segs=14)


def propeller_cap(d, t):
    p, a, k = seat(d, -0.10)
    base = p - a * 0.095
    R = 0.215 * k
    cs = [rgb("#ef6a6a"), rgb("#ffd05a"), rgb("#5fb7e6"), rgb("#7fca7c")]
    prof = [(R * 0.92 * math.sin(math.pi / 2 * i / 14), R * math.cos(math.pi / 2 * i / 14)) for i in range(15)]
    t.round(base, a, [(-0.02, R * 0.96)] + prof, lambda i, g: cs[int(((g / TAU + 0.0625) % 1.0) * 8) % 4], 96)
    e, f = basis(a)
    t.tube([base + a * 0.000 + (e * math.cos(TAU * i / 60) + f * math.sin(TAU * i / 60)) * R * 1.0 for i in range(60)], 0.020, rgb("#ef6a6a"), True)
    rows = []       # a little brim over the brow
    for i in range(9):
        q = i / 8
        rows.append([base + a * (0.004 - 0.045 * q) + (e * math.sin(w) - f * math.cos(w)) * (R * 0.97 + 0.105 * k * q * max(0.0, math.cos(w * 1.35)) ** 0.6) for w in [math.radians(66) * (j / 12 - 1) for j in range(25)]])
    t.sheet(rows, 0.018, lambda i, j: rgb("#5fb7e6"))
    top = base + a * R * 0.92
    t.tube([top - a * 0.02, top + a * 0.075], 0.013, GOLD)
    hub = top + a * 0.080
    turn = math.radians(-28)
    for s in (1, -1):
        go = (e * math.cos(turn) + f * math.sin(turn)) * s
        side = a.cross(go)
        rows = [[hub + go * (0.175 * k * q) + side * (w * (0.020 + 0.052 * math.sin(math.pi * min(0.94, 0.10 + q * 0.85)) ** 0.7)) + a * (w * 0.020) for w in (-1, -0.5, 0, 0.5, 1)] for q in [i / 12 for i in range(13)]]
        t.sheet(rows, 0.014, lambda i, j: rgb("#ef6a6a") if s > 0 else rgb("#ffd05a"))
    t.ball(hub, 0.030, GOLD, segs=16)


def toadstool(d, t):
    p, a, k = seat(d, -0.08)
    base = p - a * 0.050
    red, R = rgb("#e8615f"), 0.310 * k
    rows = [(0.028, 0.10), (0.020, 0.18), (-0.004, 0.26), (-0.028, 0.300), (-0.030, 0.318), (-0.010, 0.330)]
    dome = [(0.275 * math.sin(b) ** 0.92 - 0.004, 0.330 * max(0.0, math.cos(b)) ** 0.80) for b in [math.pi / 2 * i / 90 for i in range(1, 91)]]
    prof = [(h * k, r * k * 0.94) for h, r in rows + dome]
    e, f = basis(a)
    spots = [(0.0, 0.0, 0.30)] + [(0.52, 40 + 72 * i, 0.20 + 0.05 * (i % 2)) for i in range(5)] + [(0.90, 8 + 45 * i, 0.15 + 0.04 * (i % 3)) for i in range(8)]

    def color(i, g):
        if i < 5:
            return dark(CREAM, 0.86) if int(g / TAU * 60) % 2 and i < 4 else CREAM
        b = (i - 6) / 90
        q = 1 - max(0.0, b)
        for sq, sg, sr in spots:
            x, y = q * math.cos(g) - sq * math.cos(math.radians(sg)), q * math.sin(g) - sq * math.sin(math.radians(sg))
            if x * x + y * y < sr * sr * 0.62:
                return WHITE
        return red
    t.round(base, a, prof, color, 260)


# ---- For the neck ----
def bowtie(d, t, color=NAVY, dots=None, size=0.17, collar=False):
    c, a = (Vector(v) for v in AT[d.sp]["neck"])
    P, D = d.ring(c, a, 0.005, 96, 14)
    if collar:
        t.tube(P, 0.034, WHITE, True, 12, 0.45, lambda i: D[i])
    else:
        t.tube(P, 0.020, dark(color, 0.92), True, 12, 0.55, lambda i: D[i])
    front = P[0]
    p, n = d.toward(front + Vector((0, -0.6, -0.02)), front + Vector((0, 0.3, -0.02)))
    out = Vector((0, -1, 0.12))
    bow(t, front + Vector((0, -size * 0.20, -0.012)), out, X, size, color, dots=dots, slim=0.88)


# ---- For the back ----
def on_back(d, dx=0.0, dy=0.0):
    y, k = AT[d.sp]["back"]
    p, n = d.down(0.0004 + dx, y + dy)
    n = Vector((0, n.y, n.z)).normalized()
    return p, n, k


def backpack(d, t, main=rgb("#e8925a"), flap=rgb("#7c5a48")):
    p, n, k = on_back(d)
    if d.sp == "run_dino":    # it stands up: a proper backpack, down its back
        n = Vector((0, 0.86, 0.50)).normalized()
        p, _q = d.toward(Vector((0, 1.2, 1.40)), Vector((0, 0.0, 0.72)))
    fwd = (Vector((0, -1, 0)) - n * -n.y).normalized()      # toward the neck
    half = (0.185 * k, 0.215 * k, 0.130 * k)
    m = p + n * half[2] * 0.92
    ax = (X, fwd, n)
    t.box(m, ax, half, main, 4.2)
    t.box(m + fwd * half[1] * 0.42 + n * half[2] * 0.30, ax, (half[0] * 1.05, half[1] * 0.70, half[2] * 0.86), flap, 4.0)
    t.box(m - fwd * half[1] * 0.62 + n * half[2] * 0.72, ax, (half[0] * 0.62, half[1] * 0.40, half[2] * 0.48), dark(main, 0.90), 4.0)
    t.box(m - fwd * half[1] * 0.27 + n * half[2] * 1.16, ax, (half[0] * 0.16, half[1] * 0.15, half[2] * 0.12), GOLD, 3.0, 20)
    roll = m + fwd * half[1] * 1.10 + n * half[2] * 0.62     # a rolled-up blanket on top
    R = 0.068 * k
    t.tube([roll + X * (half[0] * 1.35 * q) for q in [i / 12 - 1 for i in range(25)]], lambda q: R * (1 - 0.35 * abs(2 * q - 1) ** 12), lambda q: rgb("#7ec4c1") if int(q * 24 + 0.5) % 6 > 1 else CREAM, sides=18)
    if d.sp == "run_dino":     # a strap over each shoulder: round the front, back under the arm
        mid = Vector((0, -0.10, 0.76))
        for s in (1, -1):
            way = [(165, 34), (140, 38), (105, 38), (62, 32), (34, 20), (20, 0), (26, -22), (50, -36), (90, -34), (135, -22), (168, -6)]   # degrees round from the front, and up
            P, O = [], []
            for i in range(len(way) * 6 - 5):
                j, f = min(i // 6, len(way) - 2), i / 6 - min(i // 6, len(way) - 2)
                g, h = (math.radians(way[j][q] * (1 - f) + way[j + 1][q] * f) for q in (0, 1))
                o = Vector((s * math.sin(g) * math.cos(h), -math.cos(g) * math.cos(h), math.sin(h)))
                P.append(d.skin_out(mid, o)[0] + o * 0.010), O.append(o)
            for _ in range(5):
                P = P[:1] + [(P[i - 1] + 2 * P[i] + P[i + 1]) / 4 for i in range(1, len(P) - 1)] + P[-1:]
            t.tube(P, 0.032, flap, False, 10, 0.42, lambda i, O=O: O[i])
    else:                       # a harness: round the tummy, and round the front of the chest
        for c, a in (((0, p.y - 0.06, p.z - 0.22), (0, 1, 0.12)), ((0, -0.10, 0.60), (0, 0.50, -0.86))):
            P, O = d.ring(Vector(c), a, 0.012, 90, 12)
            t.tube(P, 0.032, flap, True, 10, 0.42, lambda i, O=O: O[i])


def wind_up_key(d, t, c=GOLD):
    p, n, k = on_back(d, 0, 0.0)
    n = (n * 0.8 + Vector((0, 0.35, 0.5))).normalized()
    side = (Vector((0, -1, 0)) - n * -n.y).normalized()      # flat side to the side you look from
    side = (side * 0.80 + X * 0.60).normalized()
    front = n.cross(side)
    t.round(p - n * 0.025, n, [(0.0, 0.0), (0.0, 0.088), (0.036, 0.090), (0.052, 0.072), (0.052, 0.0)], dark(c, 0.86), 32)
    t.tube([p, p + n * 0.24], 0.032, dark(c, 0.92), sides=16)
    top = p + n * 0.265
    t.box(top, (side, front, n), (0.075, 0.040, 0.058), c, 3.0, 24)
    for s in (1, -1):
        m = top + side * s * 0.168 + n * 0.070
        t.tube([m + side * (0.118 * math.cos(TAU * i / 44)) + n * (0.104 * math.sin(TAU * i / 44)) for i in range(44)], 0.043, c, True, 14, 0.8, lambda i: front)


def back_bow(d, t, color=PINK):
    c, a = (Vector(v) for v in AT[d.sp]["waist"])
    P, D = d.ring(c, a, 0.006, 110, 16)
    t.tube(P, 0.058, dark(color, 0.92), True, 14, 0.26, lambda i: D[i])
    up = max(range(len(P)), key=lambda i: P[i].z)
    p, n = P[up], D[up]
    out = Vector((0, 0.86, 0.50))
    bow(t, p + n * 0.13 + Y * 0.02, out, X, 0.33, color, 0.52, drape=d.drape, tail_wide=0.17, fall=lambda s: Vector((s * 1.0, 0.42, -0.35)))


def balloons(d, t):
    p, n, k = on_back(d, 0, -0.04)
    c, a = p - Z * 0.20, Vector((0, 1, 0.15))
    P, D = d.ring(c, a, 0.006, 90, 14)
    t.tube(P, 0.022, CREAM, True, 10, 0.5, lambda i: D[i])
    top = max(P, key=lambda q: q.z)
    lines = Thing()      # (the strings: no ink line round these)
    bow(t, top + Z * 0.02, Vector((-0.35, 0.2, 1)), X, 0.085, CREAM)
    for (x, y, h), r, col in (((-0.20, 0.10, 0.80), 0.150, rgb("#f2788f")), ((0.17, 0.02, 0.92), 0.158, rgb("#ffcf5c")), ((0.00, 0.34, 1.10), 0.165, rgb("#74bdea"))):
        at = top + Vector((x, y, h))
        pts = [top + (at - Z * r * 1.18 - top) * q + Vector((math.sin(q * 5 + x * 9) * 0.020, 0, -0.06 * math.sin(math.pi * q))) for q in [i / 24 for i in range(25)]]
        lines.tube(pts, 0.0085, rgb("#5c5470"), sides=8)
        t.round(at, Z, [(-r * 1.20, 0.0), (-r * 1.22, r * 0.16), (-r * 1.10, r * 0.07)] + [(r * (-1.10 * math.cos(b) if b < math.pi / 2 else -math.cos(b)), r * 0.95 * math.sin(b) ** 0.92) for b in [math.pi * i / 22 for i in range(1, 23)]], col, 32)
        t.ball(at + Vector((-0.42, -0.62, 0.50)).normalized() * r * 0.90, r * 0.17, WHITE, squash=(1, 0.8, 1.2), segs=12)
    lines.done("balloons_line", d.sp, d.root)


THINGS = {
    "bow": lambda d, t: head_bow(d, t),
    "bow_dots": lambda d, t: head_bow(d, t, RED, 0, 0.185, WHITE),
    "bow_tails": lambda d, t: head_bow(d, t, rgb("#a98be0"), 0.27, 0.165),
    "bow_big": lambda d, t: head_bow(d, t, PINK, 0, 0.225),
    "bow_teal": lambda d, t: head_bow(d, t, TEAL),
    "bowtie": lambda d, t: bowtie(d, t),
    "bowtie_dots": lambda d, t: bowtie(d, t, RED, WHITE),
    "bowtie_collar": lambda d, t: bowtie(d, t, rgb("#4a4560"), None, 0.155, True),
    "bowtie_pink": lambda d, t: bowtie(d, t, PINK),
    "flowers": flower_crown, "straw": straw_hat, "top_hat": top_hat, "crown": little_crown, "propeller": propeller_cap, "toadstool": toadstool,
    "backpack": backpack, "key": wind_up_key, "back_bow": back_bow, "balloons": balloons,
}

if __name__ == "__main__":
    who = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for species in who or list(AT):
        d = Dino(species)
        for name, make in THINGS.items():
            t = Thing()
            make(d, t)
            t.done(name, species, d.root)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, species + ".glb"), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE")
        print("MADE", species)
