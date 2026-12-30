"""Bows, bowties, hats and things for the back, fitted over the finished dinos (their models aren't touched):
models/wear/<species>.glb, and models/wear/<species>.json for what goes along with a dino as one solid piece.
The owner's picks from concepts/bows_and_more. Run again after changing a dino's shape (all five at once is fine):
blender -b --factory-startup --python-exit-code 1 --python godot/tools/make_wear.py -- [species …]

Meshes are "Acc_<kind>" and "Acc_<kind>__<piece>" (scripts/gear.gd). Two sorts:
  solid   hats, bows, the backpack…: no shape keys. Each sits on a spot of skin and goes wherever that spot goes,
          turned and moved but never bent (`Rider`; gear.gd `ride` reads the .json).
  cloth   bands, straps, the sash: shape keys like the body's, every point staying as far off its own bit of skin.
Vertex colors as for all gear (black: the item's color, red: trim, blue: part, green: darker), and with alpha 0 a
color of its own that never changes (petals, straw: `own`; "own" in Tune.ACCESSORIES)."""
import bpy, bmesh, json, math, os, sys
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "..", "models")
OUT = os.path.join(MODELS, "wear")
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
TAU = math.tau
MAIN, TRIM, PART, DARK, DARK_TRIM = (0, 0, 0, 1), (1, 0, 0, 1), (0, 0, 1, 1), (0, 1, 0, 1), (1, 1, 0, 1)


def own(h, k=1.0):
    """A color of its own (as the shader wants it: linear)."""
    return (*((int(h[i:i + 2], 16) / 255 * k) ** 2.2 for i in (1, 3, 5)), 0.0)


def shade(q):
    """The item's color, this far (0 … 1) toward its darker version."""
    return (0, 0.4 + 0.2 * min(1.0, q), 0, 1) if q > 0.02 else MAIN


def ease(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


WHITE, CREAM, GOLD, LEAF, STEM = "#fffaf0", "#f6efdf", "#f2b92f", "#6bad70", "#5e9a5c"
DOT = 0.075 / 0.058      # polka dots: how far apart they are (the shader's pattern_size / m)


# ---- Shapes ----
class Thing:
    """One mesh being built, with a color (and where it is on the cloth, for dots) per point."""

    def __init__(self):
        self.bm, self.col, self.uv = bmesh.new(), [], []

    def v(self, p, c, uv=(0.0, 0.0)):
        self.col.append(c)
        self.uv.append(uv)
        return self.bm.verts.new(p)

    def face(self, *q):
        if len(set(q)) > 2:
            self.bm.faces.new(q)

    def tube(self, P, r, color, closed=False, sides=8, flat=1.0, face_to=None):
        """A cord (flat: a strap, thin the way face_to(i) looks) along points. r and color may be functions of 0 … 1."""
        n, rings, up = len(P), [], None
        for i, p in enumerate(P):
            go = (P[(i + 1) % n if closed else min(n - 1, i + 1)] - P[i - 1 if closed or i else 0]).normalized()
            a = face_to(i) if face_to else up if up else (Z if abs(go.z) < 0.9 else X)
            a = (a - go * a.dot(go)).normalized()
            up, b = a, go.cross(a)
            t = i / max(1, n - 1)
            R, c = r(t) if callable(r) else r, color(t) if callable(color) else color
            rings.append([self.v(p + (a * math.cos(TAU * (k + 0.5) / sides) * flat + b * math.sin(TAU * (k + 0.5) / sides)) * R, c) for k in range(sides)])
        for i in range(n if closed else n - 1):
            q, w = rings[i], rings[(i + 1) % n]
            for k in range(sides):
                self.face(q[k], q[(k + 1) % sides], w[(k + 1) % sides], w[k])
        if not closed:
            self.face(*rings[0]), self.face(*rings[-1])

    def round(self, at, axis, prof, color, segs=28, wob=None):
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

    def ball(self, at, r, color, axes=(X, Y, Z), squash=(1, 1, 1), segs=12):
        rows, half = [], max(3, segs // 2)
        for i in range(half + 1):
            b = math.pi * i / half
            rows.append([self.v(at + axes[0] * (r * squash[0] * math.sin(b) * math.cos(TAU * k / segs)) + axes[1] * (r * squash[1] * math.sin(b) * math.sin(TAU * k / segs))
                                + axes[2] * (r * squash[2] * math.cos(b)), color) for k in range(segs)])
        for q, w in zip(rows, rows[1:]):
            for k in range(segs):
                self.face(q[k], q[(k + 1) % segs], w[(k + 1) % segs], w[k])

    def sheet(self, rows, thick, color, closed=False):
        """A grid of points as cloth with some thickness (closed: its last row joins its first). color(i, j)."""
        n, m = len(rows), len(rows[0])
        N = []
        for i in range(n):
            N.append([])
            for j in range(m):
                d1 = rows[(i + 1) % n if closed else min(n - 1, i + 1)][j] - rows[i - 1 if closed else max(0, i - 1)][j]
                d2 = rows[i][min(m - 1, j + 1)] - rows[i][max(0, j - 1)]
                q = d1.cross(d2)
                N[-1].append(q.normalized() if q.length > 1e-9 else Z)
        side = [[[self.v(rows[i][j] + N[i][j] * s * thick / 2, color(i, j)) for j in range(m)] for i in range(n)] for s in (1, -1)]
        for g in side:
            for i in range(n if closed else n - 1):
                for j in range(m - 1):
                    w = g[(i + 1) % n]
                    self.face(g[i][j], g[i][j + 1], w[j + 1], w[j])
        rims = [[(i, 0) for i in range(n)], [(i, m - 1) for i in range(n)]] if closed else [[(0, j) for j in range(m)] + [(i, m - 1) for i in range(1, n)] + [(n - 1, j) for j in range(m - 2, -1, -1)] + [(i, 0) for i in range(n - 2, 0, -1)]]
        for rim in rims:
            for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
                self.face(side[0][a][b], side[0][c][d], side[1][c][d], side[1][a][b])

    def box(self, at, axes, half, color, power=5.0, segs=20):
        """A rounded box (power: how square)."""
        rows = []
        for i in range(segs // 2 + 1):
            b = math.pi * i / (segs // 2)
            row = []
            for k in range(segs):
                a = TAU * (k + 0.5) / segs
                d = Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), math.cos(b)))
                d /= (abs(d.x) ** power + abs(d.y) ** power + abs(d.z) ** power) ** (1 / power)
                row.append(self.v(at + sum((axes[q] * (d[q] * half[q]) for q in range(3)), Vector()), color))
            rows.append(row)
        for q, w in zip(rows, rows[1:]):
            for k in range(segs):
                self.face(q[k], q[(k + 1) % segs], w[(k + 1) % segs], w[k])

    def done(self, name):
        """The object, still where it was built. A face between two sorts of color takes just one of them."""
        bm = self.bm
        bm.verts.index_update()
        c4, uv = bm.verts.layers.float_color.new("At"), bm.verts.layers.float_vector.new("On")
        bm.verts.ensure_lookup_table()
        for v, c, u in zip(bm.verts, self.col, self.uv):
            v[c4], v[uv] = c, (*u, 0.0)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        lc, lu = bm.loops.layers.float_color.new("Col"), bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            mixed = len({round(v[c4][3]) for v in f.verts}) > 1
            one = max((tuple(v[c4]) for v in f.verts), key=lambda c: sum(tuple(v[c4])[3] == c[3] for v in f.verts))
            for l in f.loops:
                l[lc] = one if mixed else l.vert[c4]
                l[lu].uv = (l.vert[uv][0], 1.0 - l.vert[uv][1])
        bm.verts.layers.float_color.remove(c4)
        bm.verts.layers.float_vector.remove(bm.verts.layers.float_vector["On"])
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = me.color_attributes.find("Col")
        me.materials.append(bpy.data.materials.get("Gear") or bpy.data.materials.new("Gear"))
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        return o


def bow(t, at, out, right, size, slim=1.0, color=None):
    """A plump ribbon bow. out: the way it faces; right: along its loops; size: how far each loop reaches."""
    n = Vector(out).normalized()
    r = (Vector(right) - n * Vector(right).dot(n)).normalized()
    u = n.cross(r)
    if u.z < 0:
        u = -u
    N, K = 14, 24
    for s in (1, -1):
        rows = []
        for i in range(N + 1):
            f = 1 - (1 - i / N) ** 1.25       # (closer together at its end, which is round)
            row = []
            for k in range(K):
                a = TAU * k / K
                v, w = math.sin(a), math.cos(a)     # up the loop, and out of its face
                tall = 0.17 + 0.47 * ease(0.0, 0.82, f)
                puff = 0.10 + 0.21 * math.sin(math.pi * min(1.0, f * 0.93 + 0.05)) ** 0.8
                end = math.sqrt(max(0.0, 1 - (max(0.0, f - 0.74) / 0.26) ** 2.4))
                vv = math.copysign(abs(v) ** 0.80, v)
                folds = sum(math.exp(-((vv - c0) / 0.15) ** 2) for c0 in (-0.36, 0.36)) * (1 - ease(0.20, 0.72, f)) * ease(0.0, 0.08, f)   # two soft pleats running out of the knot
                x, y = f * (0.96 + 0.09 * vv * vv), vv * tall * slim * (0.62 + 0.38 * end)
                z = w * puff * (0.30 + 0.70 * end) * (1 - 0.42 * folds)
                p = at + r * (s * size * x) + u * (size * (y + 0.05 * f)) + n * (size * (z - 0.10 * f * f))
                row.append(t.v(p, color or shade(min(1.0, folds) * ease(0.0, 0.3, w)), (s * size * x * DOT + 0.0375, size * y * DOT + 0.0375)))
            rows.append(row)
        for q, w in zip(rows, rows[1:]):
            for k in range(K):
                t.face(q[k], q[(k + 1) % K], w[(k + 1) % K], w[k])
        t.face(*rows[0]), t.face(*rows[-1])
    t.box(at + n * size * 0.06, (r, u, n), (size * 0.17, size * 0.235 * (0.7 + 0.3 * slim), size * 0.20), color or MAIN, 2.8, 14)


def ribbon(t, path, size, wide, s):
    """A bow's ribbon end, lying along `path` (drape), with a notch in it."""
    g = []
    for i, (q, m) in enumerate(path):
        f = i / (len(path) - 1)
        go = (path[min(len(path) - 1, i + 1)][0] - path[max(0, i - 1)][0]).normalized()
        across = m.cross(go).normalized()
        g.append([q + across * (e * wide * (0.60 + 0.50 * f)) + go * (abs(e) * wide * 0.75 * ease(0.70, 1.0, f)) + m * (0.034 + size * (0.05 + 0.07 * math.sin(f * 6.0 + s))) for e in (-1, -0.5, 0, 0.5, 1)])
    t.sheet(g, size * 0.09, lambda i, j: MAIN)


# ---- Each dino ----
def pieces(P, faces):
    """Which piece each point belongs to: the skin itself is the biggest, spikes and crests are stuck on it."""
    ids, seen = [], {}
    for p in P:
        ids.append(seen.setdefault(tuple(round(float(x) * 5000) for x in p), len(seen)))
    up = list(range(len(seen)))

    def root(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i
    for f in faces:
        for a, b in zip(f, f[1:]):
            up[root(ids[a])] = root(ids[b])
    return np.array([root(i) for i in ids])


class Dino:
    """The game's own model. Everything is made on it standing (a blob: all grown), and then works out where it
    goes for each of the skin's shapes."""

    def __init__(self, species):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, species + ".glb"))
        self.sp = species
        body = bpy.data.objects["Body"]
        self.keys, base = self.read(body)
        self.faces = [tuple(f.vertices) for f in body.data.polygons]
        self.piece = pieces(self.keys["Basis"], self.faces)
        self.skin = self.piece == np.bincount(self.piece).argmax()
        self.skin_faces = [f for f in self.faces if all(self.skin[i] for i in f)]
        self.spike = np.zeros(len(body.data.vertices))
        if len(body.data.uv_layers) > 1:   # (accents.py "tag")
            uv = body.data.uv_layers[1].data
            for loop in body.data.loops:
                self.spike[loop.vertex_index] = round(uv[loop.index].uv[0])
        self.home = ("grown",) if species == "blob" else ()
        H = self.at(self.home)
        self.H, self.Hn = H, self.normals(H)
        self.tree = self.bvh(H, self.faces)
        self.near = self.bvh(H, self.skin_faces)
        self.kd = KDTree(len(H))
        for i in np.where(self.skin)[0]:
            self.kd.insert(H[i], int(i))
        self.kd.balance()
        P, F = [Vector(p) for p in H], list(self.faces)
        for o in bpy.data.objects:       # (with its legs and tail, for ribbons to lie on)
            if o.type == "MESH" and (o.name.startswith("Leg") or o.name == "Tail"):
                k = len(P)
                P += [o.matrix_world @ v.co for v in o.data.vertices]
                F += [tuple(k + i for i in f.vertices) for f in o.data.polygons]
        self.whole = BVHTree.FromPolygons(P, F)
        S = self.read(bpy.data.objects["Acc_sweater"])[0]
        self.sweater = self.bvh(sum((S[k] - S["Basis"] for k in self.home if k in S), S["Basis"].copy()), [tuple(f.vertices) for f in bpy.data.objects["Acc_sweater"].data.polygons])
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        self.root = bpy.data.objects.new("Wear", None)
        bpy.context.collection.objects.link(self.root)
        self.solid = {}
        # The skin's shapes, and which others are on when each is (its second evolutions go on top of being grown…).
        h, self.states = set(self.home), {}
        for k in self.keys:
            if k == "Basis":
                continue
            on = {k}
            if k == "grown_curl":
                on |= {"grown", "curl"}
            elif k.startswith("lean_"):
                on |= h | {"_".join(k.split("_")[:2])}
                on |= {"curl"} | ({"grown_curl"} if h else set()) if k.endswith("_curl") else {"swing_a"} if k.endswith("_swing") else {"swing_b"} if k.endswith("_swingb") else set()
            self.states[k] = on
        self.states = dict(sorted(self.states.items(), key=lambda q: len(q[1])))

    @staticmethod
    def read(o):
        M = np.array(o.matrix_world)
        out = {}
        for k in o.data.shape_keys.key_blocks:
            a = np.empty(len(o.data.vertices) * 3)
            k.data.foreach_get("co", a)
            out[k.name] = a.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
        return out, M

    def at(self, on):
        B = self.keys["Basis"]
        return sum((self.keys[k] - B for k in on), B.copy())

    @staticmethod
    def bvh(P, faces):
        return BVHTree.FromPolygons([Vector(p) for p in P], faces)

    def normals(self, P):
        T = np.array([(f[0], f[i], f[i + 1]) for f in self.faces for i in range(1, len(f) - 1)])
        n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        out = np.zeros_like(P)
        for k in range(3):
            np.add.at(out, T[:, k], n)
        # (points at the same spot, where colors meet, share theirs)
        _u, same = np.unique(np.round(P, 4), axis=0, return_inverse=True)
        same = same.reshape(-1)
        both = np.zeros((same.max() + 1, 3))
        np.add.at(both, same, out)
        out = both[same]
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)

    def down(self, x, y):
        p, n, _f, _d = self.near.ray_cast(Vector((x, y, 3)), -Z)   # (the skin itself, not a crest on it)
        return p, n

    def toward(self, start, end):
        a, b = Vector(start), Vector(end)
        p, n, _f, _d = self.tree.ray_cast(a, (b - a).normalized())
        return p, n

    def skin_out(self, c, d):
        p, n, _f, _d = self.near.ray_cast(c, d)
        return (p, n) if p else (c + d * 0.25, d)

    def covers(self, at, up, wide):
        """Which spikes a hat goes over: a bit for each (accents.py "tag" gives them the same numbers)."""
        q = self.H - np.array(at)
        h = q @ np.array(up)
        far = np.linalg.norm(q - h[:, None] * np.array(up), axis=1)
        return sum(1 << int(k) for k in set(self.spike[self.spike > 0]) if ((self.spike == k) & (h > 0.01) & (far < wide - 0.02)).any())

    def drape(self, at, way, length, steps=14):
        """A ribbon lying on the dino from under `at`, off toward `way`: points along it and which way the skin faces."""
        p, n, _f, _d = self.whole.find_nearest(at)
        out, way = [], Vector(way).normalized()
        for _ in range(steps + 1):
            out.append((p, n))
            go = (way - n * way.dot(n)).normalized()
            q = p + go * length / steps
            hit, m, _f, _d = self.whole.ray_cast(q + n * 0.15, -n, 0.4)
            p, n = (hit, (n * 2 + m).normalized()) if hit and (hit - q).length < 0.06 else (q, n)
        for _ in range(3):
            out = [out[0]] + [((out[i - 1][0] + out[i][0] * 2 + out[i + 1][0]) / 4, (out[i - 1][1] + out[i][1] * 2 + out[i + 1][1]).normalized()) for i in range(1, steps)] + [out[-1]]
        return out

    def ring(self, c, axis, out, n=48, soft=6):
        """A loop round the body or neck, `out` off the skin, starting in front."""
        a = Vector(axis).normalized()
        e = (-Y - a * -a.y).normalized()
        f = a.cross(e)
        dirs = [e * math.cos(TAU * i / n) + f * math.sin(TAU * i / n) for i in range(n)]
        R = [(self.skin_out(c, d)[0] - c).length for d in dirs]
        for _ in range(soft):
            R = [max(R[i], (R[i - 1] + 2 * R[i] + R[(i + 1) % n]) / 4) for i in range(n)]
        return [c + d * (r + out) for d, r in zip(dirs, R)], dirs

    def over_wool(self, p, n):
        """How much further out something has to go to lie on a sweater."""
        hit = self.sweater.ray_cast(Vector(p) + Vector(n) * 0.16, -Vector(n), 0.17)[0]
        return max(0.0, (hit - Vector(p)).dot(Vector(n)) + 0.006) if hit else 0.0

    # ---- Solid things ----
    def rider(self, thing, name, seat, wide=0.11, pivot=None, spin=None, over=None, clear=False, brim=None):
        """A solid piece that rides on the skin round `seat`. pivot: the point it turns about; spin: its own axis;
        over: how far it moves when there's a sweater under it; clear: asleep, it's lifted out of the skin;
        brim: (its middle, which way is up, how wide) of a hat that spikes and crests would poke out through."""
        o = thing.done(name)
        pivot = Vector(pivot or seat)
        for v in o.data.vertices:
            v.co -= pivot
        o.location = pivot
        o.parent = self.root
        ids = [i for _c, i, d in self.kd.find_range(seat, wide)]
        if len(ids) < 12:
            ids = [i for _c, i, _d in self.kd.find_n(seat, 30)]
        A = self.H[ids]
        w = np.exp(-((A - np.array(seat)) ** 2).sum(1) / (wide * 0.7) ** 2)
        w /= w.sum()
        ca = (A * w[:, None]).sum(0)

        def fit(on):
            """Where the piece's pivot goes, and how it's turned, with these shapes on."""
            B = self.at(on)[ids]
            cb = (B * w[:, None]).sum(0)
            u, _s, vt = np.linalg.svd(((A - ca) * w[:, None]).T @ (B - cb))
            R = vt.T @ np.diag([1, 1, np.sign(np.linalg.det(vt.T @ u.T))]) @ u.T
            p = R @ (np.array(pivot) - ca) + cb
            if clear and "curl" in on:
                tree = self.bvh(self.at(on), self.skin_faces)
                V = np.array([v.co[:] for v in o.data.vertices])[::3]
                was = [self.deep(self.near, q + np.array(pivot))[0] for q in V]
                for _ in range(14):
                    push = [n * (d - max(x, 0.0)) for (d, n), x in ((self.deep(tree, R @ q + p), x) for q, x in zip(V, was)) if 0.0 < d < 0.2 and d > x + 0.004]
                    if not push:
                        break
                    p = p + np.array(sum(push, Vector()) / len(push)) * 0.8
            q = Matrix(R.tolist()).to_quaternion()
            if q.w < 0:
                q.negate()
            ax, an = q.to_axis_angle()
            return np.array([*p, *(ax * an)])
        flip = lambda a: [round(float(x), 5) for x in (a[0], a[2], -a[1], a[3], a[5], -a[4])]   # (the models' own axes)
        rest, keys = fit(()), {}
        for k, on in self.states.items():
            d = fit(on) - rest - sum((keys[q] for q in on if q != k and q in keys), np.zeros(6))
            keys[k] = d
        info = {"rest": flip(rest), "keys": {k: flip(d) for k, d in keys.items() if np.abs(d).max() > 0.0015}}
        for (sp, kind), what in TWEAKS.items():
            if sp == self.sp and name[4:].split("__")[0] in what:
                by, size = what[name[4:].split("__")[0]]
                k = info["keys"].setdefault("lean_" + kind, [0.0] * 6)
                tip = math.radians(by[3]) if len(by) > 3 else 0.0
                for i, x in enumerate((by[0], by[2], -by[1], tip)):
                    k[i] = round(k[i] + x, 5)
                if size != 1.0:
                    info.setdefault("size", {})["lean_" + kind] = size
        if spin:
            info["spin"] = [round(x, 4) for x in (spin.x, spin.z, -spin.y)]
        if brim and self.spike.any():
            info["hides"] = self.covers(*brim)
        if over:
            info["over"] = [round(x, 4) for x in (over.x, over.z, -over.y)]
        self.solid[name] = info
        return o

    @staticmethod
    def deep(tree, p):
        q, n, _i, _d = tree.find_nearest(Vector(p))
        return (q - Vector(p)).dot(n), n

    # ---- Cloth ----
    def cloth(self, thing, name, over=False, soft=0.05):
        """A band or strap: each point stays as far off its own bit of skin, evened out a little."""
        o = thing.done(name)
        P = np.array([v.co[:] for v in o.data.vertices])
        tris, ws = [], []
        from mathutils.geometry import barycentric_transform
        for p in P:
            q, _n, i, _d = self.near.find_nearest(Vector(p))
            t = self.skin_faces[i][:3]
            w = np.array(barycentric_transform(q, *(Vector(self.H[k]) for k in t), X, Y, Z)[:])
            if w.min() < -0.01:
                w = np.eye(3)[min(range(3), key=lambda k: (Vector(self.H[t[k]]) - q).length)]
            tris.append(t), ws.append(w)
        T, W = np.array(tris), np.array(ws)[:, :, None]
        mix = lambda a: (a[T] * W).sum(1)
        unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-12)
        g = np.exp(-((P[:, None] - P[None]) ** 2).sum(2) / (2 * soft ** 2))
        g /= g.sum(1, keepdims=True)
        foot, n0 = mix(self.H), unit(g @ mix(self.Hn))
        high = ((P - foot) * n0).sum(1, keepdims=True)
        side = P - foot - n0 * high

        def goes(on):
            B = self.at(on)
            f, n = mix(B), unit(g @ mix(self.normals(B)))
            low = foot + g @ (f - foot)
            under = np.maximum(0.0, ((f - low) * n).sum(1, keepdims=True))   # (never under the skin it's on)
            return low + n * (np.maximum(high, 0.004) + under) + side
        rest, keys = goes(()), {}
        for k, on in self.states.items():
            keys[k] = goes(on) - rest - sum((keys[q] for q in on if q != k and q in keys), np.zeros_like(rest))
        if over:
            far = np.array([self.over_wool(p, n) for p, n in zip(P, n0)])[:, None]
            for _ in range(3):
                far = np.maximum(far, g @ far)
            keys["over"] = n0 * far
        for v, p in zip(o.data.vertices, rest):
            v.co = p
        o.shape_key_add(name="Basis", from_mix=False)
        for k, d in keys.items():
            if np.linalg.norm(d, axis=1).max() > 0.003 or k == "grown":   # (without "grown" the game would take it for a hat)
                b = o.shape_key_add(name=k, from_mix=False)
                b.data.foreach_set("co", (rest + d).ravel())
        o.parent = self.root
        return o


# Where a second evolution has something growing right where a hat goes: how much further it moves (x, y, z) and tips
# (degrees), and its size there. (Crests and helmets that a hat goes right over are put away instead: Evolved.make_room.)
TWEAKS = {("run_dino", "swim"): {"straw_hat": ((0, 0, 0.035), 1.0)}, ("swim_dino", "power"): {"flower_crown": ((0, -0.02, 0.075), 1.0)},
          ("run_dino", "power"): {"top_hat": ((0, 0.07, 0.02), 1.0), "little_crown": ((0, 0.07, 0.02), 1.0)}}

# Where things sit, m (y: front is minus). hat: the middle of the head, where hats go straight on (the owner's wish: never
# off to one side or down over the brow): (y, how far one leans back, its size). side: a bow by the ear (x, y).
# neck: the middle of the neck and which way it points. back: y of what rides on the back, and how big. waist: the sash.
AT = {
    "blob": {"hat": (-0.36, 0.0, 1.0), "side": (-0.20, -0.36), "neck": ((0, -0.29, 0.690), (0, -0.28, 1)), "back": (0.36, 1.12), "waist": ((0, 0.34, 0.55), (0, 1, -0.50))},
    "triceratops": {"hat": (-0.47, -0.54, 0.92), "side": (-0.30, -0.33), "neck": ((0, -0.33, 0.70), (0, -0.25, 1)), "back": (0.40, 1.12), "waist": ((0, 0.36, 0.53), (0, 1, -0.50))},
    "run_dino": {"hat": (-0.40, 0.0, 0.95), "side": (-0.20, -0.42), "neck": ((0, -0.27, 0.915), (0, -0.32, 1)), "back": (0.12, 1.08), "waist": ((0, 0.02, 0.64), (0, -0.62, 1))},
    "swim_dino": {"hat": (-0.44, 0.0, 0.95), "side": (-0.17, -0.48), "neck": ((0, -0.31, 0.74), (0, -0.35, 1)), "back": (0.28, 1.0), "waist": ((0, 0.50, 0.42), (0, 1, -0.25))},
    "flyno": {"hat": (-0.39, 0.0, 0.95), "side": (-0.20, -0.44), "neck": ((0, -0.30, 0.72), (0, -0.30, 1)), "back": (0.26, 0.9), "waist": ((0, 0.40, 0.60), (0, 1, -0.45))},
}


def seat(d):
    """Where a hat goes: (the top of the head, its axis, its size)."""
    y, lean, size = AT[d.sp]["hat"]
    p, _n = d.down(0.0004, y)
    return p, Vector((0, lean, 1)).normalized(), size


def rest(d, t, base, a, inner, outer, under, most=0.09):
    """Bends a hat's brim up wherever the head or a frill would come through it: from `inner` out to `outer` (all of
    it from there on). under: how far its underside is below `base`; most: it never bends up further than this."""
    e, f = basis(a)
    N, M = 72, 10

    def need(g, r):
        q = base + (e * math.cos(g) + f * math.sin(g)) * r
        hit = d.near.ray_cast(q + a * 0.5, -a, 0.9)[0]
        return min(most, max(0.0, (hit - q).dot(a) + under + 0.012)) if hit else 0.0
    R = max((v.co - base - a * (v.co - base).dot(a)).length for v in t.bm.verts)
    up = np.array([[need(TAU * i / N, inner + (R - inner) * j / (M - 1)) for j in range(M)] for i in range(N)])
    up = np.maximum.accumulate(up, axis=1)      # (what's further out goes up with it)
    for _ in range(3):                          # (a soft bend, never a crease)
        up = np.maximum(up, (np.roll(up, 1, 0) + up * 2 + np.roll(up, -1, 0)) / 4)
    for v in t.bm.verts:
        q = v.co - base
        q -= a * q.dot(a)
        if q.length > inner:
            i, j = math.atan2(q.dot(f), q.dot(e)) / TAU * N % N, (q.length - inner) / (R - inner) * (M - 1)
            i0, j0 = int(i), min(M - 2, int(j))
            u, w = i - i0, min(1.0, j - j0)
            h = sum(up[(i0 + x) % N][j0 + y] * (u if x else 1 - u) * (w if y else 1 - w) for x in (0, 1) for y in (0, 1))
            v.co += a * h * ease(inner, outer, q.length)


def basis(a):
    e = (X - a * a.x).normalized()
    return e, a.cross(e)


# ---- For the head ----
def head_bow(d, name, size, tails=0.0):
    t = Thing()
    x, y = AT[d.sp]["side"]
    p, n = d.down(x, y)
    out = (n * 0.55 + Vector((-0.30, -0.75, 0.25))).normalized()
    at = p + n * size * 0.24
    bow(t, at, out, Vector((1.0, -0.18, 0.42)), size)
    if tails:
        for s in (1, -1):
            ribbon(t, d.drape(at, Vector((-0.3, -0.10 if s < 0 else 0.85, -1)), tails), size, size * 0.20, s)
    d.rider(t, name, p)


def daisy(t, at, n, r, petals, middle, count=7):
    n = n.normalized()
    e = n.cross(Z if abs(n.z) < 0.9 else X).normalized()
    f = n.cross(e)
    for i in range(count):
        a = TAU * i / count
        o = e * math.cos(a) + f * math.sin(a)
        t.ball(at + o * r * 0.60 + n * r * 0.05, r * 0.46, petals, (o, n.cross(o), n), (1.0, 0.80, 0.34), 8)
    t.ball(at + n * r * 0.14, r * 0.36, middle, (e, f, n), (1, 1, 0.65), 8)


def rose(t, at, n, r, c, line):
    n = n.normalized()
    e = n.cross(Z if abs(n.z) < 0.9 else X).normalized()
    f = n.cross(e)
    t.ball(at, r * 0.80, c, (e, f, n), (1, 1, 0.78), 12)
    P = []
    for i in range(22):     # a swirl on top
        g = i / 21
        a, q = g * TAU * 1.9, r * (0.10 + 0.52 * g)
        P.append(at + (e * math.cos(a) + f * math.sin(a)) * q + n * r * (0.72 - 0.50 * g * g))
    t.tube(P, r * 0.14, line, sides=5)


def leaf(t, at, d, n, L, W):
    d, n = d.normalized(), n.normalized()
    s = d.cross(n).normalized()
    t.sheet([[at + d * L * f + s * (q * W * math.sin(math.pi * min(0.97, 0.06 + f * 0.92)) ** 0.75) + n * (abs(q) * W * 0.30 + 0.30 * L * f * (1 - f)) for q in (-1, 0, 1)] for f in [i / 6 for i in range(7)]],
            0.012, lambda i, j: own(LEAF, 0.8) if j == 1 else own(LEAF))


def flower_crown(d):
    t = Thing()
    p, a, _k = seat(d)
    P, D = d.ring(p - a * 0.10, a, 0.008, 54, 10)
    front = [D[i].y < 0.35 or d.sp != "triceratops" for i in range(len(P))]   # (a frill's in the way: only round the front)
    if all(front):
        t.tube(P, 0.020, own(STEM), True, 6)
    else:
        q = [i for i in range(-len(P) // 2, len(P) // 2) if front[i % len(P)]]
        t.tube([P[i % len(P)] for i in q], 0.020, own(STEM), False, 6)
    # Roses in its own color, daisies between them.
    kinds = [("d", own(WHITE), own(GOLD)), ("r", MAIN, DARK), ("d", TRIM, own(GOLD)), ("r", own("#ffb27a"), own("#ffb27a", 0.86)), ("d", own("#c9b6f2"), own(WHITE))]
    for i in range(9):
        q = int((i + 0.5) / 9 * len(P)) % len(P)
        w = int((i + 1.0) / 9 * len(P)) % len(P)
        o = (D[q] * 0.8 + a * 0.75).normalized()
        if not front[q]:
            continue
        kind, c, m = kinds[i % len(kinds)]
        if kind == "d":
            daisy(t, P[q] + o * 0.018, o, 0.082, c, m)
        else:
            rose(t, P[q] + o * 0.026, o, 0.068, c, m)
        if not front[w]:
            continue
        go = (P[(w + 1) % len(P)] - P[w - 1]).normalized()
        for s in (1, -1):
            leaf(t, P[w], go * s * 0.7 + a * (0.5 if s > 0 else -0.35) + D[w] * 0.3, D[w] + a * 0.4, 0.100, 0.032)
    d.rider(t, "Acc_flower_crown", p, 0.16)


def straw_hat(d):
    t = Thing()
    p, a, k = seat(d)
    base = p - a * (0.030 if d.sp == "triceratops" else 0.075)
    prof = [(-0.012, 0.10), (-0.012, 0.20), (-0.020, 0.29), (-0.030, 0.375), (-0.016, 0.392), (0.004, 0.375), (0.014, 0.30), (0.020, 0.235), (0.030, 0.215), (0.05, 0.212), (0.085, 0.207),
            (0.100, 0.205), (0.13, 0.198), (0.165, 0.180), (0.192, 0.145), (0.208, 0.09), (0.213, 0.03), (0.213, 0.0)]
    rows = []
    for i, ((h0, r0), (h1, r1)) in enumerate(zip(prof, prof[1:])):   # finer where rings of weave show
        for f in ((0, 0.33, 0.67) if 4 <= i <= 6 or 11 <= i <= 14 else (0,)):
            rows.append((h0 + (h1 - h0) * f, r0 + (r1 - r0) * f))
    rows.append(prof[-1])
    straw, weave = own("#f3d58b"), own("#e2ba66")
    t.round(base, a, [(h * k, r * k) for h, r in rows], lambda i, g: MAIN if 0.042 < rows[i][0] < 0.090 else (weave if i % 3 == 0 else straw), 36,
            lambda g, r: 0.030 * max(0.0, r - 0.20) / 0.19 * math.sin(2 * g + 0.6))
    e, f = basis(a)
    g = math.radians(208)      # its bow, on the side you see
    o = e * math.cos(g) + f * math.sin(g)
    bow(t, base + a * 0.066 * k + o * 0.222 * k, o, a.cross(o), 0.105)
    if d.sp != "swim_dino":      # (its fins come up through the brim)
        rest(d, t, base, a, 0.206 * k, 0.226 * k, 0.034 * k, 0.12)
    d.rider(t, "Acc_straw_hat", p, 0.13, brim=(base, a, 0.30 * k))


def top_hat(d):
    t = Thing()
    p, a, k = seat(d)
    e, f = basis(a)
    base = p - a * 0.022
    k *= 0.92
    prof = [(-0.004, 0.0), (-0.004, 0.12), (0.000, 0.19), (0.012, 0.202), (0.022, 0.190), (0.020, 0.135), (0.030, 0.122), (0.034, 0.121), (0.078, 0.119), (0.082, 0.119), (0.16, 0.124), (0.225, 0.137), (0.240, 0.132), (0.246, 0.118), (0.246, 0.06), (0.246, 0.0)]
    t.round(base, a, [(h * k, r * k) for h, r in prof], lambda i, g: TRIM if 7 <= i <= 8 else MAIN, 32, lambda g, r: 0.020 * max(0.0, r - 0.13) / 0.07 * math.cos(2 * g) * k)
    if d.sp != "swim_dino":
        rest(d, t, base, a, 0.124 * k, 0.142 * k, 0.010)
    g = math.radians(215)
    o = e * math.cos(g) + f * math.sin(g)
    daisy(t, base + a * 0.060 * k + o * 0.130 * k, o, 0.046, own(WHITE), own(GOLD))
    d.rider(t, "Acc_top_hat", p, brim=(base, a, 0.17 * k))


def little_crown(d):
    t = Thing()
    p, a, k = seat(d)
    base = p - a * (-0.004 if d.sp == "triceratops" else 0.030)
    n, R, H, N = 5, 0.125 * k, 0.085 * k, 60
    e, f = basis(a)
    way = lambda g: e * math.cos(g) + f * math.sin(g)
    cols = [[base + a * (q * (H + 0.115 * k * abs(math.cos(TAU * i / N * n / 2)) ** 1.7)) + way(TAU * i / N) * (R * (1 + 0.20 * q)) for q in (0, 0.33, 0.67, 1)] for i in range(N)]
    t.sheet(cols, 0.022, lambda i, j: MAIN, True)
    t.tube([base + a * 0.012 + way(TAU * i / 32) * R for i in range(32)], 0.021, DARK, True, 6)
    for i, c in enumerate(("#f0708f", "#6cc3e8", "#8bd08a", "#b892ec", "#ff9c5b")):
        o = way(TAU * i / n)
        t.ball(base + a * (H + 0.130 * k) + o * R * 1.215, 0.027, own(WHITE), segs=10)
        t.ball(base + a * H * 0.78 + o * R * 1.20, 0.026, own(c), segs=10)
    t.round(base, a, [(0.0, 0.0), (0.0, R * 0.9), (0.050 * k, R * 0.92), (0.068 * k, R * 0.6), (0.074 * k, 0.0)], PART, 24)   # a velvet cushion in it
    d.rider(t, "Acc_little_crown", p, brim=(base, a, 0.15 * k))


def propeller_cap(d):
    t = Thing()
    p, a, k = seat(d)
    base = p - a * (0.045 if d.sp == "triceratops" else 0.095)     # (higher where a frill rises behind it)
    R = 0.215 * k
    cs = [MAIN, TRIM, PART, own("#7fca7c")]
    prof = [(-0.02, R * 0.96)] + [(R * 0.92 * math.sin(math.pi / 2 * i / 9), R * math.cos(math.pi / 2 * i / 9)) for i in range(10)]
    e, f = basis(a)
    way = lambda g: e * math.cos(g) + f * math.sin(g)
    for j in range(8):       # eight panels
        g0 = TAU * (j / 8 - 0.0625)
        rows = [[t.v(base + a * h + way(g0 + TAU / 8 * q / 4) * max(r, 1e-4), cs[j % 4]) for q in range(5)] for h, r in prof]
        for u, w in zip(rows, rows[1:]):
            for q in range(4):
                t.face(u[q], u[q + 1], w[q + 1], w[q])
    t.tube([base + way(TAU * i / 40) * R for i in range(40)], 0.020, MAIN, True, 6)
    rows = []       # a little brim over the brow
    for i in range(6):
        q = i / 5
        rows.append([base + a * (0.004 - 0.045 * q) + (e * math.sin(w) - f * math.cos(w)) * (R * 0.97 + 0.105 * k * q * max(0.0, math.cos(w * 1.35)) ** 0.6) for w in [math.radians(66) * (j / 8 - 1) for j in range(17)]])
    t.sheet(rows, 0.018, lambda i, j: PART)
    top = base + a * R * 0.92
    t.tube([top - a * 0.02, top + a * 0.075], 0.013, own(GOLD))
    d.rider(t, "Acc_propeller_cap", p, brim=(base, a, R + 0.02))
    b = Thing()
    hub = top + a * 0.080
    turn = math.radians(-28)
    for s in (1, -1):
        go = way(turn) * s
        side = a.cross(go)
        rows = [[hub + go * (0.175 * k * q) + side * (w * (0.020 + 0.052 * math.sin(math.pi * min(0.94, 0.10 + q * 0.85)) ** 0.7)) + a * (w * 0.020) for w in (-1, 0, 1)] for q in [i / 8 for i in range(9)]]
        b.sheet(rows, 0.014, lambda i, j: MAIN if s > 0 else TRIM)
    b.ball(hub, 0.030, own(GOLD), segs=10)
    d.rider(b, "Acc_propeller_cap__blades", p, pivot=hub, spin=a)


def toadstool(d):
    t = Thing()
    p, a, k = seat(d)
    base = p - a * (0.030 if d.sp == "triceratops" else 0.050)
    k *= 1.06 if d.sp == "triceratops" else 1.0     # (wide enough to cover the tips of its horns)
    high, wide = 0.275 * k, 0.310 * k
    e, f = basis(a)
    rows = [(0.028 * k, 0.094 * k), (0.020 * k, 0.169 * k), (-0.004 * k, 0.244 * k), (-0.028 * k, 0.282 * k), (-0.030 * k, 0.299 * k), (-0.010 * k, wide)]
    dome = lambda b: (high * math.sin(b) ** 0.92 - 0.004, wide * max(0.0, math.cos(b)) ** 0.80)
    prof = rows + [dome(math.pi / 2 * i / 14) for i in range(1, 15)]
    t.round(base, a, prof, lambda i, g: (own(CREAM, 0.88) if round(g / TAU * 40) % 2 and i < 4 else own(CREAM)) if i < 5 else MAIN, 40)

    def on(x, y):
        """A point of the cap from above (0 … 1 out), and a hair over it."""
        q = min(0.995, math.hypot(x, y))
        h, r = dome(math.pi / 2 * (1 - q))
        o = (e * x + f * y) / max(q, 1e-6)
        return base + a * h + o * r + (a * (1 - q * q) + o * q).normalized() * 0.0035
    for sq, sg, sr in [(0.0, 0.0, 0.235)] + [(0.52, 40 + 72 * i, 0.155 + 0.04 * (i % 2)) for i in range(5)] + [(0.86, 8 + 45 * i, 0.105 + 0.025 * (i % 3)) for i in range(8)]:
        g0 = math.radians(sg)
        mid = (sq * math.cos(g0), sq * math.sin(g0))
        flat = 1.0 if sq < 0.8 else 0.75
        ring = lambda q: [t.v(on(*(mid[i] + (math.cos(g0), math.sin(g0))[i] * sr * q * flat * math.cos(w) + (-math.sin(g0), math.cos(g0))[i] * sr * q * math.sin(w) for i in (0, 1))), TRIM) for w in [TAU * j / 16 for j in range(16)]]
        c, r1, r2 = t.v(on(*mid), TRIM), ring(0.55), ring(1.0)
        for j in range(16):
            t.face(c, r1[j], r1[(j + 1) % 16])
            t.face(r1[j], r2[j], r2[(j + 1) % 16], r1[(j + 1) % 16])
    d.rider(t, "Acc_toadstool", p, 0.13, brim=(base + a * 0.02, a, wide + 0.02))


# ---- For the neck ----
def bowtie(d, name, size, collar=False):
    c, a = (Vector(v) for v in AT[d.sp]["neck"])
    P, D = d.ring(c, a, 0.005, 48, 14)
    band = Thing()
    band.tube(P, 0.034 if collar else 0.020, TRIM if collar else DARK, True, 6, 0.50, lambda i: D[i])
    d.cloth(band, name, True)
    t = Thing()
    at = P[0] + Vector((0, -size * 0.20, -0.012))
    out = Vector((0, -1, 0.12))
    bow(t, at, out, X, size, 0.88)
    up = max(d.over_wool(P[i % 48], D[i % 48]) for i in range(-4, 5))
    d.rider(t, name + "__tie", P[0], 0.09, over=D[0] * up, clear=True)


# ---- For the back ----
def on_back(d, dx=0.0, dy=0.0):
    y, k = AT[d.sp]["back"]
    p, n = d.down(0.0004 + dx, y + dy)
    return p, Vector((0, n.y, n.z)).normalized(), k


def backpack(d):
    t, s_ = Thing(), Thing()
    p, n, k = on_back(d)
    if d.sp == "run_dino":    # it stands up: a proper backpack, down its back
        n = Vector((0, 0.86, 0.50)).normalized()
        p, _q = d.toward(Vector((0, 1.2, 1.40)), Vector((0, 0.0, 0.72)))
    fwd = (Vector((0, -1, 0)) - n * -n.y).normalized()      # toward the neck
    half = (0.185 * k, 0.215 * k, 0.130 * k)
    m = p + n * half[2] * 0.92
    ax = (X, fwd, n)
    t.box(m, ax, half, MAIN, 4.2)
    t.box(m + fwd * half[1] * 0.42 + n * half[2] * 0.30, ax, (half[0] * 1.05, half[1] * 0.70, half[2] * 0.86), TRIM, 4.0)
    t.box(m - fwd * half[1] * 0.62 + n * half[2] * 0.72, ax, (half[0] * 0.62, half[1] * 0.40, half[2] * 0.48), DARK, 4.0, 16)
    t.box(m - fwd * half[1] * 0.27 + n * half[2] * 1.16, ax, (half[0] * 0.16, half[1] * 0.15, half[2] * 0.12), own(GOLD), 3.0, 10)
    roll = m + fwd * half[1] * 1.10 + n * half[2] * 0.62     # a rolled-up blanket on top
    R = 0.068 * k
    marks = [(-1.0, 0.80), (-0.96, 0.96), (-0.80, 1.0), (-0.62, 1.0), (-0.36, 1.0), (-0.12, 1.0), (0.12, 1.0), (0.36, 1.0), (0.62, 1.0), (0.80, 1.0), (0.96, 0.96), (1.0, 0.80)]
    for i, ((x0, r0), (x1, r1)) in enumerate(zip(marks, marks[1:])):   # its stripes
        c = own(CREAM) if i in (3, 5, 7) or i in (0, 1, 9, 10) else PART
        u, w = ([t.v(roll + X * (half[0] * 1.35 * x) + (fwd * math.cos(TAU * j / 14) + n * math.sin(TAU * j / 14)) * R * r, c) for j in range(14)] for x, r in ((x0, r0), (x1, r1)))
        for j in range(14):
            t.face(u[j], u[(j + 1) % 14], w[(j + 1) % 14], w[j])
        if i in (0, 10):
            t.face(*(u if i == 0 else w))
    d.rider(t, "Acc_backpack__pack", p, 0.13, over=n * d.over_wool(p, n))
    if d.sp == "run_dino":     # a strap over each shoulder: round the front, back under the arm
        mid = Vector((0, -0.10, 0.76))
        for s in (1, -1):
            way = [(165, 34), (140, 38), (105, 38), (62, 32), (34, 20), (20, 0), (26, -22), (50, -36), (90, -34), (135, -22), (168, -6)]   # degrees round from the front, and up
            P, O = [], []
            for i in range(len(way) * 4 - 3):
                j = min(i // 4, len(way) - 2)
                f = i / 4 - j
                g, h = (math.radians(way[j][q] * (1 - f) + way[j + 1][q] * f) for q in (0, 1))
                o = Vector((s * math.sin(g) * math.cos(h), -math.cos(g) * math.cos(h), math.sin(h)))
                P.append(d.skin_out(mid, o)[0] + o * 0.010), O.append(o)
            for _ in range(3):
                P = P[:1] + [(P[i - 1] + 2 * P[i] + P[i + 1]) / 4 for i in range(1, len(P) - 1)] + P[-1:]
            s_.tube(P, 0.032, TRIM, False, 6, 0.46, lambda i, O=O: O[i])
    else:                       # a harness: round the tummy, and round the front of the chest
        for c, a in (((0, p.y - 0.06, p.z - 0.22), (0, 1, 0.12)), ((0, -0.10, 0.60), (0, 0.50, -0.86))):
            P, O = d.ring(Vector(c), a, 0.012, 48, 12)
            s_.tube(P, 0.032, TRIM, True, 6, 0.46, lambda i, O=O: O[i])
    d.cloth(s_, "Acc_backpack", True)


def wind_up_key(d):
    t = Thing()
    p, n, _k = on_back(d)
    n = (n * 0.8 + Vector((0, 0.35, 0.5))).normalized()
    side = (Vector((0, -1, 0)) - n * -n.y).normalized()      # flat side to the side you look from
    side = (side * 0.80 + X * 0.60).normalized()
    front = n.cross(side)
    t.round(p - n * 0.025, n, [(0.0, 0.0), (0.0, 0.088), (0.036, 0.090), (0.052, 0.072), (0.052, 0.0)], DARK, 24)
    t.tube([p, p + n * 0.24], 0.032, DARK, sides=12)
    top = p + n * 0.265
    t.box(top, (side, front, n), (0.075, 0.040, 0.058), MAIN, 3.0, 16)
    for s in (1, -1):
        m = top + side * s * 0.168 + n * 0.070
        t.tube([m + side * (0.118 * math.cos(TAU * i / 30)) + n * (0.104 * math.sin(TAU * i / 30)) for i in range(30)], 0.043, MAIN, True, 10, 0.8, lambda i: front)
    d.rider(t, "Acc_wind_up_key", p, 0.13, spin=n, over=n * d.over_wool(p, n))


def back_bow(d):
    sash, t = Thing(), Thing()
    c, a = (Vector(v) for v in AT[d.sp]["waist"])
    P, D = d.ring(c, a, 0.006, 56, 16)
    sash.tube(P, 0.058, DARK, True, 8, 0.30, lambda i: D[i])
    up = max(range(len(P)), key=lambda i: P[i].z)
    p, n = P[up], D[up]
    at = p + n * 0.13 + Y * 0.02
    bow(t, at, Vector((0, 0.86, 0.50)), X, 0.33)
    for s in (1, -1):
        ribbon(sash, d.drape(at, Vector((s, 0.42, -0.35)), 0.52, 18), 0.33, 0.33 * 0.17, s)
    d.cloth(sash, "Acc_back_bow", True)
    d.rider(t, "Acc_back_bow__bow", p, 0.13, over=n * d.over_wool(p, n))


def balloons(d):
    p, _n, _k = on_back(d, 0, -0.04)
    stands = d.sp == "run_dino"      # (round its waist, tied behind)
    P, D = d.ring(Vector(AT[d.sp]["waist"][0]) + Z * 0.06, Vector((0, -0.45, 1)), 0.006, 48, 14) if stands else d.ring(p - Z * 0.20, Vector((0, 1, 0.15)), 0.006, 48, 14)
    strap = Thing()
    strap.tube(P, 0.022, own(CREAM), True, 6, 0.55, lambda i: D[i])
    d.cloth(strap, "Acc_balloons", True)
    top = max(P, key=lambda q: q.y if stands else q.z)
    knot, lines, t = Thing(), Thing(), Thing()
    bow(knot, top + (Y if stands else Z) * 0.02, Vector((-0.35, 1, 0.5)) if stands else Vector((-0.35, 0.2, 1)), X, 0.085, 1.0, own(CREAM))
    up = D[P.index(top)]
    up = up * d.over_wool(top, up)
    d.rider(knot, "Acc_balloons__knot", top, over=up)
    for (x, y, h), r, c in (((-0.20, 0.10, 0.80), 0.150, MAIN), ((0.17, 0.02, 0.92), 0.158, TRIM), ((0.00, 0.34, 1.10), 0.165, PART)):
        at = top + Vector((x, y, h))
        lines.tube([top + (at - Z * r * 1.18 - top) * q + Vector((math.sin(q * 5 + x * 9) * 0.020, 0, -0.06 * math.sin(math.pi * q))) for q in [i / 12 for i in range(13)]], 0.0085, own("#5c5470"), sides=5)
        t.round(at, Z, [(-r * 1.20, 0.0), (-r * 1.22, r * 0.16), (-r * 1.10, r * 0.07)] + [(r * (-1.10 * math.cos(b) if b < math.pi / 2 else -math.cos(b)), r * 0.95 * math.sin(b) ** 0.92) for b in [math.pi * i / 14 for i in range(1, 15)]], c, 22)
        t.ball(at + Vector((-0.42, -0.62, 0.50)).normalized() * r * 0.90, r * 0.17, own(WHITE), squash=(1, 0.8, 1.2), segs=8)
    for thing, name in ((lines, "Acc_balloons__strings"), (t, "Acc_balloons__up")):
        d.rider(thing, name, top, over=up)
        d.solid[name]["under"] = round(0.4 if stands else top.z - min(q.z for q in P), 4)


def everything(d):
    head_bow(d, "Acc_bow", 0.185)
    head_bow(d, "Acc_ribbon_bow", 0.165, 0.27)
    head_bow(d, "Acc_big_bow", 0.225)
    bowtie(d, "Acc_bowtie", 0.17)
    bowtie(d, "Acc_smart_bowtie", 0.155, True)
    for make in (flower_crown, straw_hat, top_hat, little_crown, propeller_cap, toadstool, backpack, wind_up_key, back_bow, balloons):
        make(d)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    who = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for species in who or list(AT):
        d = Dino(species)
        everything(d)
        bpy.context.view_layer.update()
        many = sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH")
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, species + ".glb"), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_morph=True, export_apply=False)
        with open(os.path.join(OUT, species + ".json"), "w", encoding="utf-8", newline="\n") as f:
            json.dump(d.solid, f, separators=(",", ":"), sort_keys=True)
        print("MADE", species, many, "points,", os.path.getsize(os.path.join(OUT, species + ".glb")) // 1024, "KB")
