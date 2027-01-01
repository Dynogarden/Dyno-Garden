"""The fruit trees, berry bushes and cherry trees: "cloud boughs", the owner's pick (drafts:
concepts/tree_styles/). Trees are round clouds of leaves on curving branches, each kind in several shapes so no
two beside each other look the same; bushes are one simple round dome with soft puffs (never lumpy, the
owner's wish) that sits low on the grass, just a hint of stem showing. Every surface is shaded smoothly,
with the color painted on.
Blender's axes: z up, -y toward the camera."""
import math
import random

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

TAU = math.tau
GOLDEN = math.pi * (3 - math.sqrt(5))
V = lambda *p: np.array(p, float)

# leaf: sunlit, middle, shaded (the sunlit one clearly green too: Neon Night recolors what's green);
# bark: lit, dark, pale marks; bloom: petals, heart, how many
KINDS = {
    "apple": {"leaf": ((0.70, 0.92, 0.38), (0.38, 0.74, 0.31), (0.13, 0.47, 0.30)), "bark": ((0.62, 0.42, 0.29), (0.38, 0.24, 0.19), (0.78, 0.57, 0.40)),
              "bloom": ((1.0, 0.98, 0.96), (1.0, 0.80, 0.42), 7)},
    "peach": {"leaf": ((0.82, 0.96, 0.45), (0.60, 0.81, 0.35), (0.27, 0.57, 0.30)), "bark": ((0.72, 0.49, 0.38), (0.46, 0.28, 0.24), (0.88, 0.68, 0.54)),
              "bloom": ((1.0, 0.74, 0.81), (0.93, 0.36, 0.50), 9)},
    "cherry": {"leaf": ((1.0, 0.91, 0.93), (1.0, 0.73, 0.81), (0.88, 0.49, 0.64)), "bark": ((0.50, 0.34, 0.33), (0.30, 0.19, 0.22), (0.70, 0.52, 0.49)),
               "bloom": ((1.0, 0.97, 0.97), (0.93, 0.36, 0.52), 32)},
    "blueberry": {"leaf": ((0.56, 0.86, 0.50), (0.25, 0.64, 0.42), (0.07, 0.38, 0.33)), "bark": ((0.56, 0.38, 0.30), (0.36, 0.23, 0.20), (0.7, 0.5, 0.4)),
                  "bloom": ((1.0, 0.95, 0.97), (0.96, 0.66, 0.74), 8)},
    "raspberry": {"leaf": ((0.80, 0.95, 0.44), (0.46, 0.75, 0.33), (0.18, 0.48, 0.27)), "bark": ((0.66, 0.44, 0.34), (0.42, 0.26, 0.22), (0.7, 0.5, 0.4)),
                  "bloom": ((1.0, 0.98, 0.94), (1.0, 0.82, 0.44), 8)},
}

# A tree's shape: its trunks (the line each follows and how thick it is), and its clouds of leaves: x, y, z, how
# wide, how tall, puffs in it, where along the trunk its branch leaves (and which trunk, if there are two).
# "over": moved this far sideways, so what stands on its spot is the tree and not just its foot.
SHAPES = {
    "first": {"trunks": [([(-0.22, 0, -0.06), (0.14, 0, 0.55), (0.12, 0, 1.15), (-0.14, 0, 1.85)], [0.33, 0.25, 0.21, 0.19])],
              "pads": [(0.24, 0.05, 3.68, 1.12, 0.76, 7, 1), (-0.98, -0.05, 3.12, 0.94, 0.66, 7, 0.9), (1.12, -0.15, 2.84, 0.92, 0.63, 7, 0.8), (-0.20, -0.72, 2.48, 0.88, 0.58, 7, 0.9), (0.1, 0.8, 2.85, 1.0, 0.6, 6, 0.9), (-1.46, 0.20, 2.42, 0.60, 0.46, 5, 0.75)]},
    "umbrella": {"trunks": [([(0.30, 0, -0.06), (-0.16, 0, 0.6), (-0.18, 0, 1.25), (0.10, 0, 2.05)], [0.34, 0.25, 0.20, 0.18])],
                 "pads": [(0.05, 0.05, 3.66, 1.16, 0.66, 8, 1), (-1.18, -0.05, 3.28, 0.90, 0.54, 7, 0.95), (1.22, -0.10, 3.22, 0.90, 0.54, 7, 1), (0.10, -0.90, 3.02, 0.86, 0.48, 7, 1), (0.0, 0.95, 3.15, 0.98, 0.52, 7, 1), (-1.86, 0.10, 2.78, 0.52, 0.38, 5, 0.8), (1.84, -0.20, 2.70, 0.52, 0.38, 5, 0.85)]},
    "windswept": {"over": 0.30, "trunks": [([(-0.62, 0, -0.06), (-0.46, 0, 0.55), (-0.08, 0, 1.2), (0.34, 0, 1.95)], [0.34, 0.26, 0.21, 0.18])],
                  "pads": [(0.34, 0.05, 3.66, 1.04, 0.70, 7, 1), (1.28, -0.05, 3.06, 0.92, 0.60, 7, 1), (-0.72, -0.10, 2.98, 0.80, 0.56, 6, 0.7), (0.46, -0.70, 2.52, 0.80, 0.50, 6, 0.9), (1.84, 0.05, 2.42, 0.58, 0.42, 5, 0.85), (0.4, 0.75, 2.90, 0.92, 0.54, 6, 0.95)]},
    "twin": {"trunks": [([(0.06, 0, -0.06), (0.16, 0, 0.5), (0.52, 0, 1.25), (0.52, 0, 2.3)], [0.33, 0.24, 0.19, 0.16]), ([(-0.04, 0, 0.02), (-0.12, -0.03, 0.45), (-0.62, -0.08, 1.05), (-0.78, -0.08, 1.75)], [0.26, 0.20, 0.17, 0.14])],
             "pads": [(0.50, 0.05, 3.66, 1.04, 0.72, 7, 1), (1.26, -0.05, 2.94, 0.78, 0.56, 6, 0.75), (-0.82, -0.10, 2.78, 0.96, 0.64, 7, 1, 1), (-1.44, -0.16, 2.20, 0.56, 0.42, 5, 0.75, 1), (0.28, -0.62, 2.46, 0.72, 0.48, 6, 0.8), (0.1, 0.72, 2.90, 0.90, 0.56, 6, 0.9)]},
    "young": {"trunks": [([(0.10, 0, -0.05), (-0.08, 0, 0.4), (0.06, 0, 0.9), (0.0, 0, 1.5)], [0.21, 0.155, 0.13, 0.11])],
              "pads": [(0.02, 0.0, 2.62, 0.78, 0.62, 6, 1), (-0.60, -0.10, 2.06, 0.56, 0.44, 5, 0.8), (0.62, -0.08, 2.18, 0.52, 0.42, 5, 0.85), (0.05, 0.42, 2.10, 0.56, 0.42, 5, 0.9)]},
}
# How each kind wears them: how far its clouds spread, how tall they are, and which shapes it turns the other way round
WAYS = {"apple": (0.94, 1.10, ("windswept",)), "peach": (1.02, 1.0, ("first", "umbrella", "twin")), "cherry": (1.06, 0.92, ())}

# The bush: half its width, depth and height; how many puffs, how wide each; how big the round middle they sit on
# is; how much flatter its bottom half is.
BUSH = {"size": (1.03, 0.92, 0.79), "puffs": 18, "puff": 0.45, "middle": 0.86, "low": 0.64, "z": 0.675}


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def mix(a, b, t):
    a, b, t = np.asarray(a, float), np.asarray(b, float), np.asarray(t, float)
    return a + (b - a) * (t[..., None] if t.ndim else t)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def shade(leaf, t):
    """The leaf color at t: 0 in the shade … 1 in the sun."""
    t = np.clip(np.asarray(t, float), 0, 1)
    t = t * t * (3 - 2 * t)
    return np.where((t < 0.5)[..., None], mix(leaf[2], leaf[1], t * 2), mix(leaf[1], leaf[0], t * 2 - 1))


class Shape:
    """Smooth pieces gathered into one object."""
    def __init__(self):
        self.P, self.F, self.C, self.N, self.n = [], [], [], [], 0

    def add(self, P, F, C, N=None):
        P, F = np.asarray(P, float), np.asarray(F, int)
        if N is None:   # (which way each point faces, smoothly)
            n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
            N = np.zeros_like(P)
            for k in range(3):
                np.add.at(N, F[:, k], n)
            N = unit(N)
        self.P.append(P); self.F.append(F + self.n); self.C.append(np.broadcast_to(np.asarray(C, float), P.shape)); self.N.append(N)
        self.n += len(P)

    def all(self):
        return [np.concatenate(x) for x in (self.P, self.F, self.C, self.N)]

    def tree(self):
        P, F, _C, _N = self.all()
        return BVHTree.FromPolygons(P.tolist(), F.tolist())

    def object(self, name, root, over=0.0):
        P, F, C, N = self.all()
        me = bpy.data.meshes.new(name)
        me.from_pydata((P + V(over, 0, 0)).tolist(), [], F.tolist())
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        # (alpha: how much it faces up, for snow: toon.gdshader)
        col.data.foreach_set("color", np.concatenate([np.clip(C, 0, 1), np.clip(0.49 + 0.49 * N[:, 2:3], 0, 0.98)], 1).astype(np.float32).ravel())
        me.color_attributes.active_color = col
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices(N.tolist())
        me.materials.append(bpy.data.materials.get("Scenery") or bpy.data.materials.new("Scenery"))
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        o.parent = root
        return len(F)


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


# ---- Wood ----

def limb(s, pts, radii, color, rings, sides, roots=False):
    """A trunk or branch: a smooth tube. color(how far along, 0–1) → rgb. With roots, its foot flares out, flat on the ground."""
    line = curve(pts, rings)
    r = np.interp(np.linspace(0, 1, rings), np.linspace(0, 1, len(radii)), radii)
    side, P, C = V(1, 0, 0), [], []
    for i in range(rings):
        d = unit(line[min(i + 1, rings - 1)] - line[max(i - 1, 0)])
        foot = 0.0
        if roots:
            upright = 1 - smooth(0.0, 0.30, i / (rings - 1))
            d = unit(d * (1 - upright) + V(0, 0, 1) * upright)
            foot = 1 - smooth(0.0, 0.34, i / (rings - 1))
        side = unit(side - d * (side @ d))
        up = np.cross(d, side)
        for k in range(sides):
            a = TAU * k / sides
            P.append(line[i] + (side * math.cos(a) + up * math.sin(a)) * r[i] * (1 + foot * (0.34 + 0.30 * math.cos(a * 4 + math.pi))))
            C.append(color(i / (rings - 1)))
    s.add(P, grid(rings, sides), C)


def marks(s, kind, path, rr):
    """Soft pale dashes on the bark; on an apple tree, one smooth round knot."""
    _lit, dark, pale = KINDS[kind]["bark"]
    for t, a0, wide in {"peach": [(0.34, -1.9, 0.9), (0.50, -1.1, 0.8), (0.66, -1.8, 0.7)], "cherry": [(0.28, -1.2, 0.9), (0.40, -2.0, 0.7), (0.53, -1.3, 0.8), (0.68, -1.8, 0.7)]}.get(kind, []):
        i, P = int(t * 39), []
        for row in range(3):
            for k in range(7):
                u = k / 6 * 2 - 1
                a = a0 + u * wide * 0.5
                P.append(path[i] + V(math.cos(a), math.sin(a), 0) * (rr[i] + (0.016 if row == 1 else 0.004)) + V(0, 0, (row - 1) * 0.0385 * math.sqrt(max(0.0, 1 - u * u))))
        s.add(P, grid(3, 7, False), pale)
    if kind == "apple":
        i = int(0.46 * 39)
        for r, y, col in ((0.115, 0.0, pale), (0.070, -0.022, mix(dark, V(0, 0, 0), 0.25))):
            P, F = ico(2)
            s.add(P * V(r * 0.85, 0.032, r * 1.1) + path[i] + V(0.03, -rr[i] * 0.99 + y, 0), F, col)


def wood(kind, spec, pads, flip, light):
    s = Shape()
    lit, dark, _ = KINDS[kind]["bark"]
    bark = lambda t: mix(dark, lit, 0.30 + 0.60 * float(smooth(0.0, 0.38, t)))
    lines = []
    for i, (line, radii) in enumerate(spec["trunks"]):
        line = [(x * flip, y, z) for x, y, z in line]
        x0, y0, z0 = line[0]
        path = curve([(x0, y0, z0 - 0.45)] + line, 200)   # (standing up straight out of the ground; then evenly spaced points along it)
        path = path[path[:, 2] >= z0]
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        line = [tuple(np.interp(t, along, path[:, k]) for k in range(3)) for t in np.linspace(0, along[-1], 12)]
        thick = lambda n: np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(radii)), radii)
        lines.append((curve(line, 41), thick(41)))
        limb(s, line, radii, bark, *((8, 9) if light else (11, 16) if i == 0 else (9, 12)), roots=i == 0)
        if i == 0 and not light:
            marks(s, kind, curve(line, 40), thick(40))
    for p, (q, r, h, n) in zip(spec["pads"], pads):
        path, rr = lines[p[7] if len(p) > 7 else 0]
        k = int(p[6] * 40)
        start, thick = path[max(0, k - 1)], rr[k]
        end = q - V(0, 0, h * 0.22)
        out = end - start
        mid = start + V(out[0] * 0.55, out[1] * 0.55, out[2] * (0.34 if p[6] < 1 or abs(out[0]) > 0.5 else 0.5))
        joins, radii = [start], [thick * 0.72]
        if p[6] == 1 and not any(p is not o and o[6] == 1 and o[7:] == p[7:] and abs(o[0]) < abs(p[0]) for o in spec["pads"]):
            joins, radii = [path[33], path[40]], [rr[33] * 0.97, thick]   # (the trunk simply goes on into this one)
        limb(s, joins + [mid, end], radii + [thick * 0.66, thick * 0.38], lambda t: mix(lit, dark, 0.10 + 0.55 * float(smooth(0.35, 1.0, t))), 6 if light else 8, 6 if light else 10)
    return s


# ---- Leaves ----

def fluff(kind, puffs, c, size, melt, crease, big):
    """Round puffs (middle, radii) as one cloud, a little darker in the creases where they meet. Those wider than `big` are made smoother."""
    s = Shape()
    for i, (m, e) in enumerate(puffs):
        P, F = ico(3 if max(e) > big else 2)
        N, P = P.copy(), m + P * e
        keep = np.ones(len(F), bool)   # (what's deep inside another puff is left out)
        for j, (m2, e2) in enumerate(puffs):
            if j != i:
                keep &= ~((np.linalg.norm((P - m2) / np.maximum(e2 - 0.05, 0.01), axis=1) < 1)[F].all(1))
        F = F[keep]
        if not len(F):
            continue
        used, F = np.unique(F, return_inverse=True)
        P, N, F = P[used], N[used], F.reshape(-1, 3)
        gap = np.min([(np.linalg.norm((P - m2) / e2, axis=1) - 1) * min(e2) for j, (m2, e2) in enumerate(puffs) if j != i], 0)
        own = (N[:, 2] * 0.5 + 0.5) - 0.34 * (1 - smooth(-0.1 * crease, crease, gap))
        sun = -0.02 + 0.58 * ((P[:, 2] - c[2]) / size[2] * 0.5 + 0.5) + 0.52 * own   # its height in the whole crown, and in its own puff
        s.add(P, F, shade(KINDS[kind]["leaf"], sun), unit(N * (1 - melt * 0.5) + unit((P - c) / size) * melt))
    return s


def flower(s, p, n, size, petal, heart, turn, light):
    """A little blossom of five round cupped petals."""
    x = unit(np.cross(n, V(0, 0, 1) if abs(n[2]) < 0.9 else V(1, 0, 0)))
    y = np.cross(n, x)
    rim = 4 if light else 7
    for k in range(5):
        a = turn + TAU * k / 5
        out, side = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
        P = [p + n * 0.01]
        for j in range(rim):
            b = math.pi * (j / (rim - 1) * 2 - 1) * 0.80
            P.append(p + out * size * (0.60 + 0.44 * math.cos(b)) + side * size * 0.40 * math.sin(b) + n * size * (0.10 + 0.16 * math.cos(b)))
        F = [(0, j + 1, j + 2) for j in range(rim - 1)]
        C = np.array([mix(petal, heart, 0.55)] + [petal] * rim)
        s.add(P, F, C, np.tile(n, (rim + 1, 1)))
        if not light:
            s.add(np.array(P) - n * 0.012, [f[::-1] for f in F], C * 0.86, np.tile(-n, (rim + 1, 1)))
    if light:
        around = [p + n * size * 0.16 + (x * math.cos(TAU * k / 5) + y * math.sin(TAU * k / 5)) * size * 0.17 for k in range(5)]
        s.add([p + n * size * 0.28] + around, [(0, k + 1, (k + 1) % 5 + 1) for k in range(5)], heart, np.tile(n, (6, 1)))
    else:
        P, F = ico(1)
        s.add(p + n * size * 0.14 + P * size * 0.17, F, heart)


def finish(M, root_name, kind, leaves, bark, pads, rnd, blooms, fruit, room, petals, over=0.0, light=False, within=None):
    """Hangs the fruit (saves count on five on a tree, three on a bush), dots on the blossoms, and puts it together."""
    root = M["empty"](root_name, (0, 0, 0))
    skin, sticks, taken = leaves.tree(), bark.tree(), []
    if fruit:   # low on the front of the clouds, well apart, nothing in front of it
        could = []
        for q, r, h in pads:
            for i in range(60):
                a = -math.pi / 2 + rnd.uniform(-1.05, 1.05)
                at, face, _i, _d = skin.ray_cast(Vector(q + V(math.cos(a), math.sin(a), 0) * 4 + V(0, 0, h * rnd.uniform(-0.24, 0.34))), Vector((-math.cos(a), -math.sin(a), 0)))
                if at is None:
                    continue
                at = np.array(at) + unit(np.array(face) + V(0, -0.6, 0)) * room[0]
                if at[2] < 0.42 or abs(at[0] - q[0]) > r * 0.56 or (within and not within(at)) or skin.find_nearest(Vector(at))[3] < room[1] or sticks.find_nearest(Vector(at))[3] < room[2]:
                    continue
                if any(skin.ray_cast(Vector(at + V(x, 0, z)), Vector((0, -1, 0.14)))[0] for x, z in ((0, 0), (-0.15, 0), (0.15, 0), (0, 0.15), (0, -0.13))):
                    continue
                could.append(at)
        mid = np.mean(could, 0)
        taken.append(min(could, key=lambda p: np.linalg.norm((p - mid)[[0, 2]])))
        while len(taken) < fruit:
            taken.append(max(could, key=lambda p: min(np.linalg.norm((p - t)[[0, 2]]) for t in taken)))
        for k, at in enumerate(taken):
            M["parent_keep"](M["empty"]("Spot_%02d" % k, tuple(at + V(over, 0, 0))), root)
    petal, heart, _n = KINDS[kind]["bloom"]
    flowers, made, tries, groups = Shape(), 0, 0, []
    while made < blooms and tries < 1500:
        tries += 1
        q, r, h = pads[rnd.randrange(len(pads))]
        if kind == "cherry" and made % 3 and rnd.random() < 0.9:   # (a cherry's in little groups)
            p = groups[-1] + 0.30 * V(rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 0.6))
        else:
            a, z = rnd.uniform(0, TAU), rnd.uniform(-0.15, 0.95)
            p = q + V(math.cos(a) * r, math.sin(a) * r, z * h)
        d = unit(p - (q - V(0, 0, h * 0.2)))
        at, face, _i, _d = skin.ray_cast(Vector(p + d * 1.5), Vector(-d))
        if at is None or face[2] < -0.2:
            continue
        at = np.array(at)
        if any(np.linalg.norm(at - t) < (0.42 if kind != "cherry" else 0.24) for t in taken):
            continue
        taken.append(at)
        groups.append(at)
        flower(flowers, at + np.array(face) * 0.015, unit(np.array(face)), petals or rnd.choice((0.10, 0.12, 0.15)), petal, heart, rnd.uniform(0, TAU), light)
        made += 1
    count = [s.object(n, root, over) for s, n in ((bark, "Trunk"), (leaves, "Canopy"), (flowers, "Plain_Blossom"))]
    print("PLANT", kind, count, sum(count))
    return root


def tree(M, kind, shape="first", light=False):
    """A tree. light: for scenery seen from afar (simpler, and no fruit)."""
    rnd = random.Random("a4%s %s" % ("" if shape == "first" else shape, kind))
    spec, (spread, tall, flips) = SHAPES[shape], WAYS[kind]
    flip = -1 if shape in flips else 1
    pads = [(V(p[0] * spread * flip, p[1], p[2]), p[3] * rnd.uniform(0.97, 1.04), p[4] * tall * 1.16, p[5]) for p in spec["pads"]]
    puffs = []
    for q, r, h, n in pads:   # each cloud: a big puff with smaller ones round it
        turn = rnd.uniform(0, TAU)
        puffs.append((q + V(0, 0, h * 0.10), V(r * 0.74, r * 0.70, h * 0.92)))
        for k in range(n - 1):
            a = turn + TAU * k / (n - 1) + rnd.uniform(-0.15, 0.15)
            w = r * rnd.uniform(0.40, 0.50)
            puffs.append((q + V(math.cos(a) * (r - w), math.sin(a) * (r - w) * 0.92, h * rnd.uniform(-0.22, 0.10)), V(w, w, min(w, h * 0.80))))
    lo, hi = min(m[2] - e[2] for m, e in puffs), max(m[2] + e[2] for m, e in puffs)
    c = V(np.mean([p[0][0] for p in pads]), 0, (lo + hi) / 2)
    leaves = fluff(kind, puffs, c, V(1.7, 1.5, (hi - lo) / 2), 0.25, 0.20, 9.0 if light else 0.52)
    blooms = KINDS[kind]["bloom"][2] // (2 if shape == "young" else 1)
    return finish(M, "Tree", kind, leaves, wood(kind, spec, pads, flip, light), [(q, r, h) for q, r, h, _n in pads], rnd, blooms, 0 if light else 5, (0.13, 0.10, 0.2),
                  None if kind == "cherry" else 0.15, spec.get("over", 0.0) * flip, light)


def bush(M, kind, light=False):
    rnd = random.Random("round soft %s" % kind)
    size, n, R, low = V(*BUSH["size"]), BUSH["puffs"], BUSH["puff"], BUSH["low"]
    c, start = V(0, 0, BUSH["z"]), 0.2 if kind == "blueberry" else 2.1
    puffs = [(c + V(0, 0, size[2] * (1 - low) / 2), size * BUSH["middle"] * V(1, 1, (1 + low) / 2))]
    for i in range(n):   # spread evenly, all about the same size and none poking out, so the outline stays round
        z = 1 - 2 * i / (n - 0.5)
        a, f = i * GOLDEN + start, math.sqrt(max(0.0, 1 - z * z))
        r = R * rnd.uniform(0.95, 1.05)
        e = V(r, r, r * 0.86)
        puffs.append((c + V(math.cos(a) * f, math.sin(a) * f, z * (low if z < 0 else 1.0)) * (size - e), e))
    bark = Shape()
    lit, dark, _ = KINDS[kind]["bark"]
    for k in range(3):   # just a hint of stems under it
        a = TAU * k / 3 - math.pi / 2 + rnd.uniform(-0.15, 0.15)
        foot = V(math.cos(a) * 0.17, math.sin(a) * 0.20, -0.05)
        limb(bark, [foot, foot * V(1.25, 1.25, 0) + V(0, 0, 0.14), foot * V(1.6, 1.6, 0) + V(0, 0, 0.42)], [0.085, 0.07, 0.05], lambda t: mix(dark, lit, 0.25 + 0.75 * float(smooth(0, 0.5, t))), 4, 8)
    leaves = fluff(kind, puffs, c, size, 0.25, 0.10, 9.0 if light else 0.30)
    inside = lambda at: (at[0] / 0.68) ** 2 + ((at[2] - 0.86) / 0.36) ** 2 < 1   # (berries never on its very edge)
    return finish(M, "Bush", kind, leaves, bark, [(c + V(0, 0, 0.22), 1.12, size[2])], rnd, KINDS[kind]["bloom"][2], 0 if light else 3, (0.10, 0.07, 0.12), 0.095, 0.0, light, inside)


# Every plant's file: in the gardens, a fruit tree wears any of these shapes (Tune.PLANT_SHAPES); the "grove" ones are
# lighter, for scenery drawn many at a time (Look.grove).
GROWN = ["first", "umbrella", "windswept", "twin"]


def everything():
    """File name → what makes it."""
    out = {}
    tail = lambda s: "" if s == "first" else "_" + s
    for k in ("apple", "peach"):
        for s in GROWN:
            out["%s_tree%s" % (k, tail(s))] = lambda M, k=k, s=s: tree(M, k, s)
    for k in ("apple", "cherry"):
        for s in SHAPES:
            out["grove_%s%s" % (k, tail(s))] = lambda M, k=k, s=s: tree(M, k, s, True)
    for k in ("blueberry", "raspberry"):
        out["%s_bush" % k] = lambda M, k=k: bush(M, k)
        out["grove_%s" % k] = lambda M, k=k: bush(M, k, True)
    return out
