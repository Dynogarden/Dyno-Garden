"""Concept only (not in the game): goggles and sunglasses that sit across the
front of the face, resting on the snout, instead of a lens on each side of
the head. Shapes from the owner's references: a chunky wraparound mask on a
strap, and sharp, pointy shades.
Run: blender -b --factory-startup --python concepts/glasses/make_concept.py
then show_concept.gd draws them on the real dinos with the game's shaders."""
import math
import os

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "..", "..", "godot", "models")
OUT = os.path.join(HERE, "models")
os.makedirs(OUT, exist_ok=True)

# How each dino wears them. side / front: how far the front curve stands from
# the middle of the head beside the eyes and over the snout; strap: how far
# round the strap goes (degrees; the triceratops's stops at its frill).
FIT = {
    "blob": {"side": 0.405, "front": 0.500, "strap": 180},
    "triceratops": {"side": 0.450, "front": 0.500, "strap": 106},
    "flyno": {"side": 0.405, "front": 0.500, "strap": 180},
    "run_dino": {"side": 0.405, "front": 0.505, "strap": 180},
    "swim_dino": {"side": 0.300, "front": 0.400, "strap": 180},
}

# The outlines, right half, from the middle of the top edge round to the
# middle of the bottom: (degrees round the face, height from the eyes' middle).
GOGGLES = [(0, .165), (20, .185), (46, .185), (67, .155), (74, .03), (67, -.10), (48, -.15), (29, -.125), (17, -.02), (0, .06)]
SHADES = [(0, .125), (16, .135), (80, .235), (72, .05), (50, -.155), (24, -.03), (10, .07), (0, .078)]
SHADES_LENS = [(9, .106), (17, .112), (68, .182), (63, .04), (49.5, -.112), (27, -.01), (14, .083)]


class Face:
    def __init__(self, species):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, species + ".glb"))
        bpy.context.view_layer.update()
        o = {x.name: x for x in bpy.data.objects}
        body = o["Body"]
        self.skin = BVHTree.FromPolygons([body.matrix_world @ v.co for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons])
        eye = [o["EyeL"].matrix_world @ v.co for v in o["EyeL"].data.vertices]
        lo, hi = [Vector(f(v[i] for v in eye) for i in range(3)) for f in (min, max)]
        self.z = (lo.z + hi.z) / 2
        self.cy = (lo.y + hi.y) / 2 + 0.28
        self.k = min(1.0, max(0.74, self.skin_r(45, 0.0) / 0.37))   # smaller heads, smaller glasses
        self.fit = FIT[species]
        for x in list(bpy.data.objects):
            bpy.data.objects.remove(x, do_unlink=True)

    def way(self, deg):
        a = math.radians(deg)
        return Vector((math.sin(a), -math.cos(a), 0))

    def skin_r(self, deg, h):
        """How far the skin is from the middle of the head that way (0 if it isn't)."""
        d = self.way(deg)
        c = Vector((0.0007, self.cy, self.z + h))
        hit = self.skin.ray_cast(c + d * 3 + Vector((0, 0, 0.0009)), -d)[0]
        return max(0.0, (hit - c).dot(d)) if hit else 0.0

    def curve(self, deg, h):
        """The glasses' front: a wide, flattish curve, leaning back toward the forehead."""
        a = math.radians(min(abs(deg), 90))
        s, f = self.fit["side"], self.fit["front"]
        n = 2.5
        r = 1.0 / ((math.sin(a) / s) ** n + (math.cos(a) / f) ** n) ** (1 / n)
        return r - 0.42 * max(0.0, h)

    def at(self, deg, h, out=0.0):
        return Vector((0, self.cy, self.z + h)) + self.way(deg) * (self.curve(deg, h) + out)

    def rest(self, deg, h, gap):
        """Lifts a point till it clears the skin: this is what sits it on the snout."""
        while h < 0.16 and self.skin_r(deg, h) > self.curve(deg, h) - gap:
            h += 0.004
        return h


def outline(face, half, gap, soft):
    """The whole outline from its right half, resting on the face, its
    corners rounded `soft` times, as (degrees, height) points."""
    pts = [(d, h * face.k) for d, h in half]
    if half[0][0] == 0:
        pts = pts + [(-d, h) for d, h in reversed(pts[1:-1])]
    n = len(pts)
    dense = []
    for i in range(n):
        (a, b), (c, d) = pts[i], pts[(i + 1) % n]
        m = 7
        dense += [(a + (c - a) * t / m, b + (d - b) * t / m) for t in range(m)]
    top = [i for i, (d, h) in enumerate(dense) if h > 0.1 * face.k]
    dense = [(d, h) if i in top else (d, face.rest(d, h, gap)) for i, (d, h) in enumerate(dense)]
    for _ in range(soft):
        m = len(dense)
        dense = [tuple((dense[i - 1][j] + 2 * dense[i][j] + dense[(i + 1) % m][j]) / 4 for j in (0, 1)) for i in range(m)]
    return dense


def fill(loop, step=3.0):
    """Triangles filling an outline, with points inside so it can curve."""
    k = 220.0   # (degrees and metres on one scale)
    P = [Vector((d, h * k)) for d, h in loop]
    n = len(P)
    lo = [min(p[i] for p in P) for i in (0, 1)]
    hi = [max(p[i] for p in P) for i in (0, 1)]

    def inside(q):
        c = False
        for i in range(n):
            a, b = P[i], P[i - 1]
            if (a.y > q.y) != (b.y > q.y) and q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x:
                c = not c
        return c
    grid = []
    y = lo[1]
    while y < hi[1]:
        x = lo[0]
        while x < hi[0]:
            q = Vector((x, y))
            if inside(q) and min((q - p).length for p in P) > step * 0.6:
                grid.append(q)
            x += step
        y += step
    verts, _e, faces, *_ = delaunay_2d_cdt(P + grid, [], [list(range(n))], 1, 1e-5)
    return [(v.x, v.y / k) for v in verts], faces


def plate(bm, face, loop, front, back):
    """A curved plate: the outline filled in, `front` to `back` metres off the curve."""
    pts, tris = fill(loop)
    layers = [[bm.verts.new(face.at(d, h, o)) for d, h in pts] for o in (front, back)]
    edges = {}
    for t in tris:
        bm.faces.new([layers[0][i] for i in t])
        bm.faces.new([layers[1][i] for i in reversed(t)])
        for i in range(len(t)):
            e = (t[i], t[(i + 1) % len(t)])
            if (e[1], e[0]) in edges:
                del edges[(e[1], e[0])]
            else:
                edges[e] = True
    for a, b in edges:
        bm.faces.new((layers[0][b], layers[0][a], layers[1][a], layers[1][b]))


def tube(bm, P, out, wide, deep, sides=12):
    """A rounded rim along a closed line (`out`: which way is away from the face)."""
    n = len(P)
    rings = []
    for i in range(n):
        t = (P[(i + 1) % n] - P[i - 1]).normalized()
        o = (out[i] - t * out[i].dot(t)).normalized()
        s = t.cross(o)
        ring = []
        for k in range(sides):
            a = math.tau * k / sides
            c, d = math.cos(a), math.sin(a)
            q = lambda x: math.copysign(abs(x) ** 0.72, x)   # (squarish, like moulded rubber)
            ring.append(bm.verts.new(P[i] + s * q(c) * wide + o * q(d) * deep))
        rings.append(ring)
    for i in range(n):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))


def band(bm, face, deg0, deg1, h0, h1, half0, half1, gap, thick):
    """A strap (or an arm) over the skin from one angle to another, both sides."""
    for side in (1, -1):
        rows = []
        n = max(6, int(abs(deg1 - deg0) / 4))
        for i in range(n + 1):
            t = i / n
            d, h, w = deg0 + (deg1 - deg0) * t, h0 + (h1 - h0) * t, half0 + (half1 - half0) * t
            row = []
            for q in (-1, 0, 1):
                z = (h + q * w)
                r = max(face.skin_r(side * d, z), 0.04)
                if t < 0.35:   # from the frame's edge down onto the skin
                    r = max(r, (face.curve(d, z) - 0.03) * (1 - t / 0.35) + r * (t / 0.35))
                row.append(r)
            row = [max(row)] * 3 if face.fit["strap"] < 180 else row   # (over the triceratops's bumpier cheeks: level)
            c = [Vector((0, face.cy, face.z + h + q * w)) for q in (-1, 0, 1)]
            u = face.way(side * d)
            rows.append(([bm.verts.new(c[k] + u * (row[k] + gap + thick)) for k in range(3)], [bm.verts.new(c[k] + u * (row[k] + gap)) for k in range(3)]))
        for (o0, i0), (o1, i1) in zip(rows, rows[1:]):
            for k in range(2):
                bm.faces.new((o0[k], o1[k], o1[k + 1], o0[k + 1]))
                bm.faces.new((i0[k + 1], i1[k + 1], i1[k], i0[k]))
            bm.faces.new((o0[0], i0[0], i1[0], o1[0]))
            bm.faces.new((o1[2], i1[2], i0[2], o0[2]))
        for o, i in (rows[0], rows[-1]):
            for k in range(2):
                bm.faces.new((o[k], o[k + 1], i[k + 1], i[k]))


def finish(name, bm, smooth=True, crisp=True):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if smooth and crisp:   # (soft faces, crisp edges)
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(42))
        o.select_set(False)
    return o


def glint(bm, face, strips, out):
    """Slanted white shines on a lens."""
    for d0, d1, h0, h1, lean in strips:
        for side in (1, -1):
            rows = []
            for i in range(9):
                t = i / 8
                h = (h0 + (h1 - h0) * t) * face.k
                rows.append([bm.verts.new(face.at(side * d0 + lean * t if side > 0 else -d1 + lean * t, h, out)), bm.verts.new(face.at(side * d1 + lean * t if side > 0 else -d0 + lean * t, h, out))])
            for a, b in zip(rows, rows[1:]):
                bm.faces.new((a[0], a[1], b[1], b[0]))


def goggles(face):
    k = face.k
    loop = outline(face, GOGGLES, 0.022 * k, 5)
    P = [face.at(d, h) for d, h in loop]
    out = [face.way(d) for d, h in loop]
    bm = bmesh.new()
    tube(bm, P, out, 0.025 * k, 0.034 * k)
    # The soft part behind the rim, reaching back to the face all the way round.
    n = len(loop)
    rows = []
    for (d, h), p in zip(loop, P):
        r = min(face.skin_r(d, h), face.curve(d, h) - 0.01) - 0.02
        q = Vector((0, face.cy, face.z + h)) + face.way(d) * max(r, 0.12)
        rows.append([bm.verts.new(p), bm.verts.new((p + q) / 2), bm.verts.new(q)])
    for i in range(n):
        a, b = rows[i], rows[(i + 1) % n]
        for j in range(2):
            bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    finish("Frame", bm)
    bm = bmesh.new()
    plate(bm, face, loop, 0.012 * k, 0.004 * k)
    finish("Lens", bm)
    bm = bmesh.new()
    glint(bm, face, [(51, 55, -0.02, 0.115, 7), (58, 59.5, 0.0, 0.115, 7)], 0.017 * k)
    finish("Glint", bm)
    bm = bmesh.new()
    band(bm, face, 70, face.fit["strap"], 0.03 * k, 0.0, 0.040 * k, 0.036 * k, 0.010, 0.022)
    finish("Strap", bm)


def shades(face):
    k = face.k
    loop = outline(face, SHADES, 0.012 * k, 1)
    bm = bmesh.new()
    P = [face.at(d, h, -0.002) for d, h in loop]
    plate(bm, face, loop, 0.012 * k, -0.016 * k)
    tube(bm, P, [face.way(d) for d, h in loop], 0.013 * k, 0.017 * k, 8)   # (a rounded edge: the ink line stays whole round the points)
    finish("Frame", bm, crisp=False)
    bm = bmesh.new()
    for s in (1, -1):
        side = [(s * d, h) for d, h in SHADES_LENS]
        lens = outline(face, side if s > 0 else side[::-1], 0.03 * k, 1)
        plate(bm, face, lens, 0.022 * k, 0.012 * k)
    finish("Lens", bm)
    bm = bmesh.new()
    glint(bm, face, [(37, 42, 0.015, 0.105, 8), (46, 48, 0.02, 0.11, 8)], 0.026 * k)
    finish("Glint", bm)
    bm = bmesh.new()
    band(bm, face, 74, min(112, face.fit["strap"]), 0.135 * k, 0.05 * k, 0.030 * k, 0.012 * k, 0.012, 0.020)
    finish("Strap", bm, crisp=False)


for species in FIT:
    for kind, build in (("goggles", goggles), ("shades", shades)):
        face = Face(species)
        build(face)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "%s_%s.glb" % (kind, species)), export_yup=True)
        print("made", kind, species, "size %.2f" % face.k)
