"""Drafts: smooth, stylized, low poly fruit trees (apple, peach, and the cherry blossoms round the koi pond), in four
styles: cloud, petals, boughs, swirl. Few points, but every surface is shaded smoothly, with the color painted on.
blender -b --factory-startup --python make_concept.py [-- STYLE …]   → models/<style>_<tree>.glb
Each is built like the game's own (Trunk, Canopy, Plain_Blossom, Spot_00 …), so the game can show them as they are.
Blender's axes: z up, -y toward the camera."""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
TAU = math.tau
GOLDEN = math.pi * (3 - math.sqrt(5))
V = lambda *p: np.array(p, float)

# leaf: sunlit, middle, shaded; bark: lit, dark, pale marks
KINDS = {
    "apple": {"leaf": ((0.70, 0.92, 0.38), (0.38, 0.74, 0.31), (0.13, 0.47, 0.30)), "bark": ((0.62, 0.42, 0.29), (0.38, 0.24, 0.19), (0.78, 0.57, 0.40)),
              "bloom": ((1.0, 0.98, 0.96), (1.0, 0.80, 0.42)), "blooms": 7},
    "peach": {"leaf": ((0.88, 0.95, 0.46), (0.60, 0.81, 0.35), (0.27, 0.57, 0.30)), "bark": ((0.72, 0.49, 0.38), (0.46, 0.28, 0.24), (0.88, 0.68, 0.54)),
              "bloom": ((1.0, 0.74, 0.81), (0.93, 0.36, 0.50)), "blooms": 9},
    "cherry": {"leaf": ((1.0, 0.91, 0.93), (1.0, 0.73, 0.81), (0.88, 0.49, 0.64)), "bark": ((0.50, 0.34, 0.33), (0.30, 0.19, 0.22), (0.70, 0.52, 0.49)),
               "bloom": ((1.0, 0.97, 0.97), (0.93, 0.36, 0.52)), "blooms": 30},
}
SPOTS = [(-0.62, -0.74, 0.40), (0.08, -0.98, 0.06), (0.68, -0.72, 0.34), (-0.58, -0.78, -0.34), (0.58, -0.80, -0.40)]


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def mix(a, b, t):
    a, b, t = np.asarray(a, float), np.asarray(b, float), np.asarray(t, float)
    return a + (b - a) * (t[..., None] if t.ndim else t)


def shade(leaf, t):
    """The leaf color at t: 0 in the shade … 1 in the sun."""
    t = np.clip(np.asarray(t, float), 0, 1)
    t = t * t * (3 - 2 * t)
    return np.where((t < 0.5)[..., None], mix(leaf[2], leaf[1], t * 2), mix(leaf[1], leaf[0], t * 2 - 1))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def facing(P, F):
    """Which way each point faces, smoothly."""
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    out = np.zeros_like(P)
    for k in range(3):
        np.add.at(out, F[:, k], n)
    return unit(out)


class Shape:
    """Smooth pieces gathered into one object."""
    def __init__(self):
        self.P, self.F, self.C, self.N, self.n = [], [], [], [], 0

    def add(self, P, F, C, N=None):
        P, F = np.asarray(P, float), np.asarray(F, int)
        C = np.broadcast_to(np.asarray(C, float), P.shape)
        self.P.append(P); self.F.append(F + self.n); self.C.append(C); self.N.append(facing(P, F) if N is None else N)
        self.n += len(P)

    def all(self):
        return [np.concatenate(x) for x in (self.P, self.F, self.C, self.N)]

    def object(self, name, root):
        P, F, C, N = self.all()
        me = bpy.data.meshes.new(name)
        me.from_pydata(P.tolist(), [], F.tolist())
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", np.concatenate([np.clip(C, 0, 1), np.clip(0.49 + 0.49 * N[:, 2:3], 0, 0.98)], 1).astype(np.float32).ravel())   # (alpha: how much it faces up, for snow)
        me.color_attributes.active_color = col
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices(N.tolist())
        m = bpy.data.materials.get("Scenery") or bpy.data.materials.new("Scenery")
        me.materials.append(m)
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        o.parent = root
        return o


_ico = {}


def ico(sub):
    if sub not in _ico:
        import bmesh
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
        bm.verts.ensure_lookup_table()
        _ico[sub] = np.array([v.co[:] for v in bm.verts]), np.array([[v.index for v in f.verts] for f in bm.faces])
        bm.free()
    return _ico[sub]


def grid(rows, cols, wrap=True):
    """Triangles over rows of points (each counterclockwise from above, going up)."""
    F = []
    for i in range(rows - 1):
        for k in range(cols if wrap else cols - 1):
            j = (k + 1) % cols
            a, b, c, d = i * cols + k, i * cols + j, (i + 1) * cols + j, (i + 1) * cols + k
            F += [(a, b, c), (a, c, d)]
    return np.array(F)


def curve(pts, n):
    """A smooth line through points."""
    p = [np.asarray(q, float) for q in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for t in np.linspace(0, len(p) - 3 - 1e-6, n):
        i, u = int(t), t - int(t)
        a, b, c, d = p[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    return np.array(out)


def limb(s, pts, radii, color, rings=8, sides=9, roots=0.0, turn=0.0):
    """A trunk or branch: a smooth tube. color(height along 0–1, which way round) → rgb."""
    line = curve(pts, rings)
    r = np.interp(np.linspace(0, 1, rings), np.linspace(0, 1, len(radii)), radii)
    side, P, C = None, [], []
    for i in range(rings):
        d = unit(line[min(i + 1, rings - 1)] - line[max(i - 1, 0)])
        if roots:   # (flat on the ground at its foot)
            upright = 1 - smooth(0.0, 0.30, i / (rings - 1))
            d = unit(d * (1 - upright) + V(0, 0, 1) * upright)
        side = V(1, 0, 0) if side is None else side
        side = unit(side - d * (side @ d))
        up = np.cross(d, side)
        foot = (1 - smooth(0.0, 0.34, i / (rings - 1))) * roots
        for k in range(sides):
            a = TAU * k / sides
            w = r[i] * (1 + foot * (0.34 + 0.30 * math.cos(a * 4 + turn)))
            P.append(line[i] + (side * math.cos(a) + up * math.sin(a)) * w)
            C.append(color(i / (rings - 1), a))
    s.add(P, grid(rings, sides), C)


def barky(kind, low=0.30):
    lit, dark, _ = KINDS[kind]["bark"]
    return lambda t, a: mix(dark, lit, low + (1 - low) * float(smooth(0.0, 0.38, t)) * (1 - 0.55 * float(smooth(0.72, 1.0, t))))


def trunk(s, kind, line, radii, ends, thick=0.15, sides=12):
    """A curvy trunk that flares into soft roots, and branches from near its top out to `ends`."""
    limb(s, line, radii, barky(kind), rings=11, sides=sides, roots=1.0, turn=math.pi)
    top, before = V(*line[-1]), V(*line[-2])
    lit, dark, pale = KINDS[kind]["bark"]
    for e in ends:
        e = V(*e)
        start = top + (before - top) * 0.30
        out = e - start
        mid = start + out * 0.45 + V(out[0] * 0.10, out[1] * 0.10, -0.10 * abs(out[0]) - 0.02)
        limb(s, [start, mid, e], [thick, thick * 0.82, thick * 0.5], lambda t, a: mix(lit, dark, 0.10 + 0.55 * float(smooth(0.35, 1.0, t))), rings=6, sides=8)
    path = curve(line, 40)
    rr = np.interp(np.linspace(0, 1, 40), np.linspace(0, 1, len(radii)), radii)
    marks = {"apple": [], "peach": [(0.34, -1.9, 0.9), (0.50, -1.1, 0.8), (0.66, -1.8, 0.7)], "cherry": [(0.28, -1.2, 0.9), (0.40, -2.0, 0.7), (0.53, -1.3, 0.8), (0.68, -1.8, 0.7)]}[kind]
    for t, a0, wide in marks:   # soft pale dashes on the bark
        i = int(t * 39)
        P, C = [], []
        for row in range(3):
            for k in range(7):
                u = k / 6 * 2 - 1
                a = a0 + u * wide * 0.5
                h = (row - 1) * 0.035 * math.sqrt(max(0.0, 1 - u * u)) * 1.1
                P.append(path[i] + V(math.cos(a), math.sin(a), 0) * (rr[i] + (0.016 if row == 1 else 0.004)) + V(0, 0, h))
                C.append(pale)
        s.add(P, grid(3, 7, False), C)
    if kind == "apple":   # …a smooth round knot
        i = int(0.46 * 39)
        c = path[i] + V(0.03, -rr[i] * 0.99, 0)
        for r, y, col in ((0.115, 0.0, pale), (0.070, -0.022, mix(dark, V(0, 0, 0), 0.25))):
            P, F = ico(2)
            s.add(P * V(r * 0.85, 0.032, r * 1.1) + c + V(0, y, 0), F, col)


def hidden(P, F, others, room=0.10):
    """Only the faces that aren't deep inside one of the other puffs: (middle, radii)."""
    keep = np.ones(len(F), bool)
    for c, r in others:
        keep &= ~((np.linalg.norm((P - c) / np.maximum(r - room, 0.01), axis=1) < 1)[F].all(1))
    return F[keep]


def sunny(P, c, size, own, amount=(0.60, 0.46), base=-0.06):
    """How sunlit: its height in the whole crown, and in its own piece."""
    return base + amount[0] * ((P[:, 2] - c[2]) / size[2] * 0.5 + 0.5) + amount[1] * own


# ---- The four styles: each gives the crown and how the trunk goes ----

def cloud(kind, rnd):
    """Big soft puffs, shaded as if they'd melted together."""
    s = Shape()
    wide = {"apple": (1.52, 1.40, 1.42), "peach": (1.66, 1.42, 1.28), "cherry": (1.76, 1.50, 1.30)}[kind]
    c = V(0, 0, 3.06)
    n, R = {"apple": (15, 0.64), "peach": (15, 0.63), "cherry": (19, 0.58)}[kind]
    size, puffs = V(*wide), []
    for i in range(n):
        z = 1 - 2 * (i + 0.25) / n
        a = i * GOLDEN + {"apple": 0.5, "peach": 1.6, "cherry": 0.9}[kind]
        f = math.sqrt(1 - z * z)
        r = R * rnd.uniform(0.92, 1.10)
        puffs.append((c + V(math.cos(a) * f, math.sin(a) * f, z * (0.80 if z < 0 else 1.0)) * (size - r), V(r, r, r * 0.94)))
    puffs.append((c, size * 0.80))
    for i, (q, r) in enumerate(puffs):
        P, F = ico(3)
        N = unit(P / r)
        P = q + P * r
        F = hidden(P, F, [p for j, p in enumerate(puffs) if j != i])
        if not len(F):
            continue
        used, F = np.unique(F, return_inverse=True)
        P, N, F = P[used], N[used], F.reshape(-1, 3)
        own = N[:, 2] * 0.5 + 0.5
        whole = unit((P - c) / size)
        s.add(P, F, shade(KINDS[kind]["leaf"], sunny(P, c, size, own)), unit(N * 0.72 + whole * 0.45))
    line = {"apple": [(0, 0, -0.06), (0.03, 0, 0.45), (0.0, 0, 1.0), (-0.03, 0, 1.55)], "peach": [(0.05, 0, -0.06), (-0.04, 0, 0.45), (-0.02, 0, 0.95), (0.10, 0, 1.5)],
            "cherry": [(-0.10, 0, -0.06), (0.06, 0, 0.5), (0.10, 0, 1.05), (-0.08, 0, 1.65)]}[kind]
    ends = [(-0.85, -0.15, 2.45), (0.85, -0.10, 2.45), (0.05, 0.4, 2.6)]
    return s, c, size, line, [0.34, 0.27, 0.235, 0.21], ends


def petals(kind, rnd):
    """Tiers of big rounded leaves lapping over each other, the cherry's with a petal's notch."""
    s = Shape()
    c = V(0, 0, 3.02)
    size = V(*{"apple": (1.42, 1.34, 1.38), "peach": (1.50, 1.36, 1.26), "cherry": (1.58, 1.44, 1.26)}[kind])
    L, W = {"apple": (0.86, 0.80), "peach": (0.98, 0.62), "cherry": (0.84, 0.86)}[kind]
    P, F = ico(2)
    s.add(c + P * size * 0.95, F, shade(KINDS[kind]["leaf"], sunny(c + P * size, c, size, 0 * P[:, 2], (0.5, 0), -0.05)))
    tiers = [(-0.62, 8), (-0.22, 11), (0.18, 11), (0.56, 9), (0.92, 6), (1.26, 4)]
    if kind == "peach":
        tiers = [(-0.66, 10), (-0.28, 13), (0.10, 14), (0.46, 12), (0.82, 9), (1.18, 5)]
    for row, (el, count) in enumerate(tiers):
        for k in range(count):
            a = TAU * (k + 0.5 * (row % 2)) / count + rnd.uniform(-0.05, 0.05) + 0.2
            e = el + rnd.uniform(-0.03, 0.03)
            n = V(math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))
            at = c + n * size
            out = unit(n / size)
            down = unit(V(0, 0, -1) + out * out[2]) if abs(out[2]) < 0.98 else V(math.cos(a), math.sin(a), 0)
            side = np.cross(down, out)
            long, broad = L * rnd.uniform(0.95, 1.05), W * rnd.uniform(0.96, 1.04)
            rows, cols = 5, 7
            pts, col = [], []
            for i in range(rows):
                for j in range(cols):
                    u = math.sin((j / (cols - 1) - 0.5) * math.pi)   # across it, closer together at the sides
                    if kind == "peach":     # a long leaf with a soft point
                        end = 0.40 + 0.60 * (1 - abs(u)) ** 0.62
                    elif kind == "apple":   # round, with a hint of a tip
                        end = 0.52 + 0.43 * math.sqrt(1 - u * u) + 0.05 * (1 - abs(u))
                    else:                   # a petal, notched
                        end = 0.50 + 0.50 * math.sqrt(1 - u * u) - 0.15 * max(0.0, 1 - abs(u) * 1.9)
                    t = i / (rows - 1) * end
                    w = {"apple": 0.60, "peach": 0.62, "cherry": 0.52}[kind]
                    w += (1 - w) * float(smooth(0, 0.5, t))
                    lift = 0.02 + 0.20 * t ** 1.6 + 0.05 * math.sin(math.pi * t) - 0.13 * u * u * w   # cupped over the crown, its end lifting off it
                    q = at + down * (t - 0.42) * long + side * u * w * broad * 0.5
                    d = unit((q - c) / size)
                    pts.append(c + d * size * (1 + lift / size.mean()))
                    col.append(t)
            pts, t = np.array(pts), np.array(col)
            f = grid(rows, cols, False)[:, ::-1]
            if facing(pts, f).mean(0) @ out < 0:
                f = f[:, ::-1]
            N = unit(facing(pts, f) + out * 0.5)
            s.add(pts, f, shade(KINDS[kind]["leaf"], sunny(pts, c, size, t, (0.56, 0.56), -0.12 + rnd.uniform(-0.03, 0.03))), N)
            back = (pts - N * 0.035).reshape(rows, cols, 3)[2:].copy()   # the underside of its end, meeting it round the edge
            back[-1], back[:, 0], back[:, -1] = pts[-cols:], pts.reshape(rows, cols, 3)[2:, 0], pts.reshape(rows, cols, 3)[2:, -1]
            g = grid(rows - 2, cols, False)
            if (f == grid(rows, cols, False)).all():
                g = g[:, ::-1]
            s.add(back.reshape(-1, 3), g, shade(KINDS[kind]["leaf"], np.full((rows - 2) * cols, 0.10)))
    line = {"apple": [(0, 0, -0.06), (-0.04, 0, 0.45), (0.02, 0, 1.0), (0.0, 0, 1.6)], "peach": [(-0.05, 0, -0.06), (0.05, 0, 0.45), (0.0, 0, 1.0), (-0.06, 0, 1.6)],
            "cherry": [(0.12, 0, -0.06), (-0.05, 0, 0.5), (-0.08, 0, 1.05), (0.06, 0, 1.65)]}[kind]
    ends = [(-0.70, -0.10, 2.35), (0.70, -0.15, 2.35), (0.0, 0.4, 2.5)]
    return s, c, size, line, [0.34, 0.27, 0.235, 0.21], ends


def pad(s, kind, q, r, c, size, rnd, puffs=7):
    """A little cloud of leaves: puffs round a bigger one, domed on top and tucked in underneath."""
    turn = rnd.uniform(0, TAU)
    all_ = [(q + V(0, 0, r[2] * 0.12), r * V(0.66, 0.66, 0.92))]
    for k in range(puffs):
        a = turn + TAU * k / puffs
        w = rnd.uniform(0.40, 0.47)
        all_.append((q + V(math.cos(a) * r[0] * (1 - w), math.sin(a) * r[1] * (1 - w), r[2] * rnd.uniform(-0.16, 0.04)), V(r[0] * w, r[1] * w, r[2] * 0.72)))
    flat = q[2] - r[2] * 0.30
    for i, (m, e) in enumerate(all_):
        P, F = ico(3 if i == 0 else 2)
        N = P.copy()
        P = m + P * e
        F = hidden(P, F, [p for j, p in enumerate(all_) if j != i], 0.06)
        low = P[:, 2] < flat
        P[low, 2] = flat + (P[low, 2] - flat) * 0.30   # (nearly flat underneath)
        if not len(F):
            continue
        used, F = np.unique(F, return_inverse=True)
        P, N, F = P[used], N[used], F.reshape(-1, 3)
        own = np.clip((P[:, 2] - flat) / (r[2] * 1.3), 0, 1) * 0.6 + (N[:, 2] * 0.5 + 0.5) * 0.4
        s.add(P, F, shade(KINDS[kind]["leaf"], sunny(P, c, size, own, (0.30, 0.80), -0.08)), unit(N * 0.7 + unit((P - q) / r) * 0.45))


def boughs(kind, rnd):
    """Cushions of leaves on curving branches, together making a round crown."""
    s = Shape()
    c = V(0, 0, 2.95)
    size = V(1.6, 1.4, 1.4)
    P = {"apple": [((0.04, 0.10, 3.66), 1.12, 0.82), ((-0.86, -0.10, 2.86), 0.88, 0.70), ((0.90, -0.05, 2.96), 0.86, 0.70), ((0.06, -0.66, 2.48), 0.82, 0.60), ((0.0, 0.75, 2.75), 0.9, 0.7)],
         "peach": [((-0.20, 0.05, 3.50), 1.12, 0.76), ((0.94, -0.05, 3.06), 0.90, 0.66), ((-1.02, -0.10, 2.76), 0.88, 0.64), ((0.20, -0.66, 2.46), 0.86, 0.58), ((0.1, 0.75, 2.75), 0.9, 0.65)],
         "cherry": [((0.24, 0.05, 3.68), 1.14, 0.74), ((-1.00, -0.05, 3.16), 0.98, 0.64), ((1.18, -0.15, 2.82), 0.94, 0.60), ((-0.24, -0.72, 2.50), 0.90, 0.56), ((0.1, 0.8, 2.85), 1.0, 0.6), ((-1.50, 0.20, 2.42), 0.62, 0.46)]}[kind]
    for q, r, h in P:
        pad(s, kind, V(*q), V(r, r * 0.92, h), c, size, rnd, 5 if r < 0.7 else 7)
    line = {"apple": [(0, 0, -0.06), (0.08, 0, 0.5), (-0.05, 0, 1.1), (0.02, 0, 1.75)], "peach": [(0.12, 0, -0.06), (-0.10, 0, 0.5), (0.02, 0, 1.1), (0.08, 0, 1.7)],
            "cherry": [(-0.22, 0, -0.06), (0.14, 0, 0.55), (0.12, 0, 1.15), (-0.14, 0, 1.85)]}[kind]
    ends = [V(*q) - V(0, 0, h * 0.25) for q, r, h in P]
    return s, c, size, line, [0.33, 0.25, 0.21, 0.19], [tuple(e) for e in ends]


def swirl(kind, rnd):
    """One smooth crown of fat swoops twisting up to a soft tip."""
    s = Shape()
    c = V(0, 0, 3.02)
    size = V(*{"apple": (1.50, 1.44, 1.38), "peach": (1.62, 1.48, 1.26), "cherry": (1.70, 1.56, 1.34)}[kind])
    lobes, twist = {"apple": (6, 1.15), "peach": (6, -1.15), "cherry": (7, 1.25)}[kind]
    rows, cols = 19, lobes * 8
    P, deep = [], []
    for i in range(rows):
        t = i / (rows - 1)
        th = math.pi * (0.02 + 0.96 * t)
        z = -math.cos(th)
        ring = math.sin(th) ** 0.86
        for k in range(cols):
            a = TAU * k / cols + twist * (z + 0.2 * z ** 3)   # (the points run along with the swoops, so the folds stay clean)
            b = abs(math.cos(math.pi * k / 8)) ** 0.75   # fat and round, with a narrow fold between
            much = 0.27 * math.sin(th) ** 0.55
            r = 1 - much + much * b * 1.25
            tip = 0.16 * max(0.0, (z - 0.72) / 0.28) ** 2
            P.append(V(math.cos(a) * ring * r, math.sin(a) * ring * r, (z if z > 0 else z * 0.84) * (1 - 0.35 * much * (1 - b)) + tip))
            deep.append(b)
    P, deep = np.array(P), np.array(deep)
    F = grid(rows, cols)
    P = P * size + c
    N = facing(P, F)
    N[:cols], N[-cols:] = V(0, 0, -1), unit(N[-cols:] + V(0, 0, 2))
    own = 0.80 * deep ** 1.3 + 0.20 * (N[:, 2] * 0.5 + 0.5)
    s.add(P, F, shade(KINDS[kind]["leaf"], sunny(P, c, size, own, (0.60, 0.60), -0.22)), unit(N + unit((P - c) / size) * 0.25))
    for cap, turn in ((range(cols), -1), (range((rows - 1) * cols, rows * cols), 1)):
        q = P[list(cap)]
        m = np.concatenate([q, [q.mean(0) + V(0, 0, 0.02 * turn)]])
        s.add(m, [((k, (k + 1) % cols, cols) if turn > 0 else ((k + 1) % cols, k, cols)) for k in range(cols)], shade(KINDS[kind]["leaf"], np.full(cols + 1, 0.95 if turn > 0 else 0.05)), np.tile(V(0, 0, turn), (cols + 1, 1)))
    line = {"apple": [(0, 0, -0.06), (0.06, 0, 0.45), (-0.04, 0, 1.0), (0.0, 0, 1.6)], "peach": [(0.06, 0, -0.06), (-0.08, 0, 0.45), (0.04, 0, 1.0), (0.0, 0, 1.6)],
            "cherry": [(-0.12, 0, -0.06), (0.10, 0, 0.5), (0.06, 0, 1.05), (-0.05, 0, 1.65)]}[kind]
    ends = [(-0.70, -0.10, 2.30), (0.70, -0.15, 2.30), (0.0, 0.4, 2.4)]
    return s, c, size, line, [0.34, 0.27, 0.235, 0.21], ends


STYLES = {"cloud": cloud, "petals": petals, "boughs": boughs, "swirl": swirl}


def flower(s, p, n, size, petal, heart, turn):
    """A little blossom of five round cupped petals."""
    a0 = V(0, 0, 1) if abs(n[2]) < 0.9 else V(1, 0, 0)
    x = unit(np.cross(n, a0))
    y = np.cross(n, x)
    for k in range(5):
        a = turn + TAU * k / 5
        out, side = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
        P = [p + n * 0.01]
        for j in range(7):
            b = math.pi * (j / 6 * 2 - 1) * 0.80
            P.append(p + out * size * (0.60 + 0.44 * math.cos(b)) + side * size * 0.40 * math.sin(b) + n * size * (0.10 + 0.16 * math.cos(b)))
        F = [(0, j + 1, j + 2) for j in range(6)]
        C = np.array([mix(petal, heart, 0.55)] + [petal] * 7)
        s.add(P, F, C, np.tile(n, (8, 1)))
        s.add(np.array(P) - n * 0.012, [f[::-1] for f in F], C * 0.86, np.tile(-n, (8, 1)))
    P, F = ico(1)
    s.add(p + n * size * 0.14 + P * size * 0.17, F, heart)


def tree(style, kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rnd = random.Random({"apple": 3, "peach": 8, "cherry": 21}[kind])
    root = bpy.data.objects.new("Tree", None)
    bpy.context.scene.collection.objects.link(root)
    crown, c, size, line, radii, ends = STYLES[style](kind, rnd)
    wood, blooms = Shape(), Shape()
    trunk(wood, kind, line, radii, ends)
    P, F, C, N = crown.all()
    skin = BVHTree.FromPolygons(P.tolist(), F.tolist())

    def on(d):   # where a line from outside toward the crown's middle meets it
        d = unit(V(*d))
        start = c + unit(d * size) * 5.0
        at, n, _i, _d = skin.ray_cast(Vector(start), Vector(c - start))
        return (np.array(at), unit(unit(start - c) + np.array(n))) if at else (None, None)
    taken = []
    if kind != "cherry":
        for k, d in enumerate(SPOTS):
            at, n = on(d)
            taken.append(unit(V(*d)))
            e = bpy.data.objects.new("Spot_%02d" % k, None)
            bpy.context.scene.collection.objects.link(e)
            for _ in range(60):   # (out till it only just rests in the leaves)
                near, face, _i, far = skin.find_nearest(Vector(at))
                if far > 0.15 and (Vector(at) - near).dot(face) > 0:
                    break
                at = at + unit(at - c) * 0.02
            e.location, e.parent = at, root
    made, i = 0, 0
    petal, heart = KINDS[kind]["bloom"]
    while made < KINDS[kind]["blooms"] and i < 400:
        i += 1
        if kind == "cherry" and made % 3 and rnd.random() < 0.9:   # (in little groups)
            d = unit(taken[-1] + 0.26 * V(rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1)))
        else:
            z, a = rnd.uniform(-0.45, 0.85), rnd.uniform(0, TAU)
            d = V(math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)
        if any(np.linalg.norm(d - t) < (0.46 if kind != "cherry" else 0.17) for t in taken) or (kind == "cherry" and made % 3 == 0 and any(np.linalg.norm(d - t) < 0.42 for t in taken)):
            continue
        at, n = on(d)
        if at is None:
            continue
        taken.append(d)
        flower(blooms, at + n * 0.015, n, 0.15 if kind != "cherry" else rnd.choice((0.10, 0.12, 0.15)), petal, heart, rnd.uniform(0, TAU))
        made += 1
    count = {}
    for s, name in ((wood, "Trunk"), (crown, "Canopy"), (blooms, "Plain_Blossom")):
        o = s.object(name, root)
        count[name] = len(o.data.polygons)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "models", "%s_%s.glb" % (style, kind)), export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_yup=True)
    print("TREE", style, kind, count, sum(count.values()))


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(STYLES)
    for st in want:
        for kd in KINDS:
            tree(st, kd)
