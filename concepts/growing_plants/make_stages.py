"""Concept only: the life stages of fruit trees and berry bushes, from a seed in the ground to bearing fruit, in
three directions: a "leafy", b "little clouds", c "looked after". Built with the game's own tools/plant_models.py,
which stays as it is. The grown plants are the game's.
blender -b --factory-startup --python make_stages.py   → models/<direction>_<kind>_<stage>.glb"""
import math
import os
import random
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "godot", "tools"))
import plant_models as pm  # noqa: E402
from plant_models import TAU, V, mix, shade, smooth, unit  # noqa: E402

pm.KINDS["soil"] = {"leaf": ((0.70, 0.49, 0.35), (0.53, 0.35, 0.26), (0.34, 0.21, 0.18))}
# a tree half grown, as a few round clouds (direction b)
pm.SHAPES["little"] = {"trunks": [([(0.07, 0, -0.05), (-0.06, 0, 0.35), (0.04, 0, 0.8), (0.0, 0, 1.3)], [0.20, 0.15, 0.125, 0.11])],
                       "pads": [(0.0, 0.0, 2.34, 0.88, 0.64, 7, 1), (-0.84, -0.12, 1.86, 0.52, 0.42, 5, 0.85), (0.86, -0.08, 2.02, 0.48, 0.40, 5, 0.9)]}
FRUIT = {"apple": ((0.86, 0.16, 0.16), (0.42, 0.72, 0.30)), "peach": ((1.0, 0.60, 0.42), (0.48, 0.74, 0.32)),
         "blueberry": ((0.28, 0.38, 0.86), (0.36, 0.70, 0.46)), "raspberry": ((0.92, 0.22, 0.40), (0.46, 0.74, 0.32))}
WOOD = ((0.93, 0.76, 0.52), (0.66, 0.46, 0.30))
RIBBON = (1.0, 0.56, 0.66)


def empty(name, at, parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = at
    bpy.context.scene.collection.objects.link(e)
    return e


def parent_keep(child, parent):
    child.parent = parent


M = {"empty": empty, "parent_keep": parent_keep}


def blade(s, kind, base, way, long, wide, curl=0.5, sun=1.0):
    """One plump rounded leaf growing from `base` along `way`, bending over by `curl`, its face turned up and toward the camera."""
    way = unit(np.asarray(way, float))
    face = V(0, -0.75, 0.66)
    up = unit(face - way * (face @ way))
    side = np.cross(way, up)
    rows, cols = 9, 7
    top, under, C = [], [], []
    p = np.asarray(base, float)
    for i in range(rows):
        t = i / (rows - 1)
        a = -curl * t
        d = way * math.cos(a) + up * math.sin(a)
        n = -way * math.sin(a) + up * math.cos(a)
        if i:
            p = p + d * long / (rows - 1)
        w = wide * (max(0.0, math.sin(math.pi * (0.06 + 0.94 * t) ** 0.80)) ** 0.62 + 0.03)
        for k in range(cols):
            u = math.sin((k / (cols - 1) * 2 - 1) * math.pi / 2)
            plump = math.sqrt(max(0.0, 1 - u * u)) * w
            crease = math.exp(-(u / 0.22) ** 2)
            top.append(p + side * w * u * 0.5 + n * (plump * 0.20 - 0.05 * w * crease))
            under.append(p + side * w * u * 0.5 - n * plump * 0.12)
            C.append(shade(pm.KINDS[kind]["leaf"], (0.42 + 0.58 * t - 0.20 * crease * (1 - 0.5 * t)) * sun))
    F = pm.grid(rows, cols, False)
    P, C = np.array(top), np.array(C)
    if np.cross(P[F[0][1]] - P[F[0][0]], P[F[0][2]] - P[F[0][0]]) @ up < 0:
        F = F[:, ::-1]
    s.add(P, F, C)
    s.add(np.array(under), F[:, ::-1], C * 0.78)


def mound(s, rnd, size=1.0):
    """A little heap of soft earth."""
    puffs = [(V(0, 0, 0.0), V(0.40, 0.38, 0.19) * size)]
    for k in range(8):
        a, w = TAU * k / 8 + rnd.uniform(-0.2, 0.2), rnd.uniform(0.13, 0.17) * size
        puffs.append((V(math.cos(a) * 0.35, math.sin(a) * 0.33, 0.0) * size, V(w, w, w * 0.72)))
    for x, y, z, w in ((-0.14, -0.10, 0.11, 0.14), (0.15, -0.05, 0.10, 0.13), (0.02, 0.15, 0.11, 0.13)):
        puffs.append((V(x, y, z) * size, V(w, w, w * 0.7) * size))
    earth = pm.fluff("soil", puffs, V(0, 0, 0.05), V(0.5, 0.5, 0.2) * size, 0.2, 0.05, 9.0)
    for P, F, C, N in zip(earth.P, earth.F, earth.C, earth.N):
        s.P.append(P); s.C.append(C); s.N.append(N); s.F.append(F + s.n)
    s.n += earth.n


PLAIN = []   # what gets no ink line, so it stays clear from afar: pebbles, the painting on a tag


def pebbles(s, rnd, r=0.56, n=11):
    """A ring of round pebbles."""
    s = PLAIN[0]
    for k in range(n):
        a = TAU * k / n + rnd.uniform(-0.07, 0.07)
        P, F = pm.ico(2)
        w = rnd.uniform(0.085, 0.115)
        t = rnd.uniform(-0.05, 0.05)
        col = mix(V(0.46, 0.46, 0.52), V(0.74, 0.73, 0.72), smooth(-0.7, 0.9, P[:, 2])) + t
        s.add(P * V(w * 1.15, w, w * 0.72) + V(math.cos(a) * r, math.sin(a) * r * 0.95, 0.035), F, col)


def slab(s, outline, y, thick, color, at, edge=None):
    """A flat shape facing the camera (x, z points going round), a bit thick."""
    n = len(outline)
    front = [at + V(x, y - thick / 2, z) for x, z in outline]
    back = [at + V(x, y + thick / 2, z) for x, z in outline]
    mid = np.mean(front, 0)
    s.add([mid] + front, [(0, k + 1, (k + 1) % n + 1) for k in range(n)], color, np.tile(V(0, -1, 0.15), (n + 1, 1)))
    s.add([np.mean(back, 0)] + back, [(0, (k + 1) % n + 1, k + 1) for k in range(n)], color, np.tile(V(0, 1, 0.15), (n + 1, 1)))
    P = front + back
    s.add(P, [f for k in range(n) for f in ((k, k + n, (k + 1) % n + n), (k, (k + 1) % n + n, (k + 1) % n))], edge if edge is not None else V(*color) * 0.8)


def tag(s, kind, at):
    """A wooden name tag with the fruit it will grow painted on."""
    pm.limb(s, [at + V(0, 0.02, -0.05), at + V(0.006, 0.02, 0.2), at + V(0, 0.02, 0.42)], [0.030, 0.030, 0.028], lambda t: mix(WOOD[1], WOOD[0], 0.4 + 0.3 * t), 4, 8)
    w, h, r, B = 0.23, 0.18, 0.08, 1.35
    board = []
    for cx, cz, a0 in ((w - r, h - r, 0), (r - w, h - r, 1), (r - w, r - h, 2), (w - r, r - h, 3)):
        board += [(cx + math.cos(TAU / 4 * (a0 + j / 4)) * r, cz + math.sin(TAU / 4 * (a0 + j / 4)) * r) for j in range(5)]
    slab(s, board, -0.005, 0.04, WOOD[0], at + V(0, 0, 0.47), WOOD[1])
    fruit, leaf = FRUIT[kind]
    dot = lambda x, z, q: [((x + math.cos(TAU * j / 14) * q) * B, (z + math.sin(TAU * j / 14) * q) * B) for j in range(14)]
    spots = {"blueberry": ((-0.040, -0.010, 0.046), (0.044, -0.004, 0.046), (0.0, -0.058, 0.046)),
             "raspberry": ((-0.036, 0.012, 0.036), (0.036, 0.012, 0.036), (0.0, 0.016, 0.036), (-0.020, -0.034, 0.036), (0.020, -0.034, 0.036), (0.0, -0.066, 0.030))}.get(kind, ((0.0, -0.022, 0.078),))
    for i, (x, z, q) in enumerate(spots):
        slab(PLAIN[0], dot(x, z, q), -0.030 - 0.002 * i, 0.012, mix(fruit, (1, 1, 1), 0.10 * (i % 2)), at + V(0, 0, 0.47))
    slab(PLAIN[0], [(0.055 * (j / 6) * B, (0.050 + 0.045 * (j / 6) + 0.022 * math.sin(math.pi * j / 6) * q) * B) for q, js in ((-1, range(7)), (1, range(5, 0, -1))) for j in js], -0.036, 0.012, leaf, at + V(0, 0, 0.47))


def ribbon(s, at, r):
    """A soft ribbon round stem and stake, tied in a bow in front."""
    ring = [at + V(math.cos(TAU * k / 16) * r * 1.5 + r * 0.55, math.sin(TAU * k / 16) * r * 1.1, dz) for dz in (-0.045, 0.045) for k in range(16)]
    s.add(ring, pm.grid(2, 16), RIBBON)
    P, F = pm.ico(2)
    for side in (-1, 1):
        s.add(P * V(0.085, 0.030, 0.055) + at + V(r * 0.55 + side * 0.085, -r * 1.1 - 0.035, 0.02 + 0.0), F, mix(RIBBON, (1, 1, 1), 0.12))
    s.add(P * 0.036 + at + V(r * 0.55, -r * 1.1 - 0.045, 0.015), F, V(*RIBBON) * 0.9)


def done(kind, wood, leaves, flowers=None):
    root = empty("Tree" if kind in ("apple", "peach") else "Bush", (0, 0, 0))
    for s, n in ((wood, "Trunk"), (leaves, "Canopy"), (flowers, "Plain_Blossom"), (PLAIN[0], "Plain_Bits")):
        if s is not None and s.n:
            s.object(n, root)
    bare(("Trunk", "Plain_Bits"))


def bare(names):
    """No snow on these: a planted seed still has to show in Frosty Field."""
    for n in names:
        if n in bpy.data.objects:
            for c in bpy.data.objects[n].data.color_attributes["Col"].data:
                c.color = (*c.color[:3], min(c.color[3], 0.49))


def stem_color(kind, green=0.0):
    lit, dark, _ = pm.KINDS[kind]["bark"]
    return lambda t: mix(mix(dark, lit, 0.35 + 0.6 * t), pm.KINDS[kind]["leaf"][1], min(1.0, green + 0.35 * t * (green > 0)))


def round_cloud(kind, c, size, n, R, rnd, low=0.8):
    """One simple round cloud of soft puffs, like the game's bush."""
    puffs = [(c + V(0, 0, size[2] * (1 - low) / 2), size * 0.86 * V(1, 1, (1 + low) / 2))]
    turn = rnd.uniform(0, TAU)
    for i in range(n):
        z = 1 - 2 * i / (n - 0.5)
        a, f = i * pm.GOLDEN + turn, math.sqrt(max(0.0, 1 - z * z))
        r = R * rnd.uniform(0.95, 1.05)
        e = V(r, r, r * 0.86)
        puffs.append((c + V(math.cos(a) * f, math.sin(a) * f, z * (low if z < 0 else 1.0)) * (size - e), e))
    return pm.fluff(kind, puffs, c, size, 0.25, 0.07, 9.0)


def merge(a, b):
    for P, F, C, N in zip(b.P, b.F, b.C, b.N):
        a.P.append(P); a.F.append(F - 0 + a.n); a.C.append(C); a.N.append(N)
    a.n += b.n


def seed(way, kind):
    rnd = random.Random("seed " + kind)
    w = pm.Shape()
    mound(w, rnd)
    if way == "c":
        pebbles(w, rnd)
        tag(w, kind, V(0.64, 0.04, 0))
    return done(kind, w, pm.Shape())


def sprout(way, kind):
    rnd = random.Random("sprout " + kind)
    w, l = pm.Shape(), pm.Shape()
    mound(w, rnd)
    is_bush = kind in ("blueberry", "raspberry")
    if way == "c":
        pebbles(w, rnd)
        tag(w, kind, V(0.64, 0.04, 0))
    if way == "b":
        pm.limb(w, [V(0, 0, 0.1), V(0.02, 0, 0.24), V(0, 0, 0.42)], [0.045, 0.04, 0.035], stem_color(kind, 0.55), 5, 8)
        merge(l, round_cloud(kind, V(0, 0, 0.56 if not is_bush else 0.42), V(0.25, 0.24, 0.22) if not is_bush else V(0.31, 0.29, 0.22), 7, 0.145, rnd))
        return done(kind, w, l)
    if is_bush:   # (two little shoots side by side: it'll be a bush)
        for x, lean, h in ((-0.13, -0.35, 0.34), (0.13, 0.30, 0.43)):
            tip = V(x + lean * 0.16, 0, h)
            pm.limb(w, [V(x * 0.6, 0, 0.1), V(x, 0, 0.22), tip], [0.036, 0.032, 0.028], stem_color(kind, 0.6), 5, 8)
            for s in (-1, 1):
                blade(l, kind, tip - V(0, 0, 0.01), V(s * 0.95 + lean * 0.3, -0.10, 0.66), 0.27, 0.195, 0.30)
    else:
        tip = V(0, 0, 0.46)
        pm.limb(w, [V(0, 0, 0.1), V(0.03, 0, 0.27), tip], [0.046, 0.040, 0.034], stem_color(kind, 0.6), 6, 8)
        for s, long in ((-1, 0.40), (1, 0.45)):
            blade(l, kind, tip - V(0, 0, 0.015), V(s * 0.95, -0.10, 0.62), long, 0.29, 0.30)
    return done(kind, w, l)


def sapling(way, kind):
    """A tree, a meter and a half tall."""
    rnd = random.Random("sapling " + kind)
    w, l = pm.Shape(), pm.Shape()
    flip = -1 if kind == "peach" else 1
    mound(w, rnd, 1.0)
    stem = [V(0, 0, 0.08), V(-0.07 * flip, 0, 0.45), V(0.05 * flip, 0, 0.88), V(0.0, 0, 1.24)]
    line = pm.curve(stem, 41)
    pm.limb(w, stem, [0.062, 0.052, 0.045, 0.036] if way == "a" else [0.085, 0.07, 0.058, 0.045], stem_color(kind), 9, 9)
    if way == "a":
        for t, x, y, k in ((0.44, 1, 0.1, 0.95), (0.56, -1, 0.0, 1.1), (0.72, 1, 0.1, 1.15), (0.84, -1, 0.15, 1.0)):   # (in turns to either side, then a crown of three)
            blade(l, kind, line[int(t * 40)], V(x, y, 0.75), 0.50 * k, 0.37 * k, 0.45)
        for x, z, k in ((-0.75, 0.9, 1.0), (0.80, 0.9, 1.0), (0.05, 1.0, 1.15)):
            blade(l, kind, line[40] - V(0, 0, 0.03), V(x, -0.05 if abs(x) > 0.1 else 0.1, z), 0.44 * k, 0.33 * k, 0.35)
        return done(kind, w, l)
    c, size = (V(0, 0, 1.50), V(0.48, 0.46, 0.42)) if way == "b" else (V(0, 0, 1.56), V(0.50, 0.47, 0.44))
    merge(l, round_cloud(kind, c, size, 12, 0.25, rnd, 0.85))
    if way == "c":   # a stake to hold it up, and a few leaves on the way
        for t, a in ((0.48, 2.75), (0.62, -0.4)):
            blade(l, kind, line[int(t * 40)], V(math.cos(a), math.sin(a), 0.9), 0.30, 0.23, 0.45)
        pebbles(w, rnd)
        tag(w, kind, V(0.58, 0.02, 0))
        x = 0.15
        pm.limb(w, [V(x, 0.03, 0.02), V(x, 0.03, 0.55), V(x, 0.03, 1.12)], [0.040, 0.038, 0.036], lambda t: mix(WOOD[1], WOOD[0], 0.35 + 0.55 * t), 5, 8)
        P, F = pm.ico(1)
        w.add(P * 0.040 + V(x, 0.03, 1.12), F, WOOD[0])
        q = line[24]
        ribbon(w, V(q[0], q[1], q[2]), 0.075)
    return done(kind, w, l)


def half_bush(way, kind):
    rnd = random.Random("half " + kind)
    w, l = pm.Shape(), pm.Shape()
    mound(w, rnd, 1.0)
    if way == "a":   # a handful of leafy shoots
        for x, y, h, k in ((-0.27, 0.04, 0.44, 1.0), (0.29, 0.02, 0.50, 1.0), (0.02, 0.14, 0.66, 1.12), (0.02, -0.18, 0.36, 0.85)):
            foot, tip = V(x * 0.35, y * 0.35, 0.1), V(x, y, h)
            pm.limb(w, [foot, (foot + tip) / 2 + V(0, 0, 0.05), tip], [0.036, 0.032, 0.026], stem_color(kind, 0.3), 5, 7)
            for sx, sz in ((-1, 0.55), (1, 0.55), (0.04, 1)):
                blade(l, kind, tip - V(0, 0, 0.02), V(sx + x * 0.5, -0.05, sz), 0.33 * k, 0.26 * k, 0.45)
        return done(kind, w, l)
    merge(l, round_cloud(kind, V(0, 0, 0.44), V(0.56, 0.51, 0.42), 14, 0.26, rnd, 0.64))
    flowers = bloom(kind, l, 9, rnd)
    if way == "c":
        pebbles(w, rnd, 0.66, 13)
        tag(w, kind, V(0.74, -0.06, 0))
    return done(kind, w, l, flowers)


def young(way, kind):
    """The game's own young tree (b: its few round clouds), with blossoms and no fruit yet."""
    whole = pm.finish
    pm.finish = lambda *a: whole(*a[:7], 16, 0, *a[9:])   # (in full bloom: fruit next)
    try:
        pm.tree(M, kind, "little" if way == "b" else "young")
    finally:
        pm.finish = whole
    if way == "c":
        root = bpy.data.objects["Tree"]
        rnd = random.Random("young " + kind)
        s = pm.Shape()
        pebbles(s, rnd, 0.60, 12)
        tag(s, kind, V(0.66, 0.0, 0))
        s.object("Trunk2", root)
        PLAIN[0].object("Plain_Bits", root)
        bare(("Trunk2", "Plain_Bits"))


def bloom(kind, leaves, n, rnd):
    """A few blossoms on a round cloud."""
    from mathutils import Vector
    skin, out, been = leaves.tree(), pm.Shape(), []
    petal, heart, _ = pm.KINDS[kind]["bloom"]
    while len(been) < n:
        a, z = rnd.uniform(0, TAU), rnd.uniform(0.15, 0.85)
        d = unit(V(math.cos(a), math.sin(a), z))
        at, face, _i, _d = skin.ray_cast(Vector(V(0, 0, 0.42) + d * 3), Vector(-d))
        if at is None or any(np.linalg.norm(np.array(at) - b) < 0.24 for b in been):
            continue
        been.append(np.array(at))
        pm.flower(out, been[-1] + np.array(face) * 0.015, unit(np.array(face)), 0.085, petal, heart, rnd.uniform(0, TAU), False)
    return out


def save(name, make, *args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PLAIN[:] = [pm.Shape()]
    make(*args)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "models", name + ".glb"), export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_yup=True)
    print("STAGE", name, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"))


if __name__ == "__main__":
    for way_ in "abc":
        for kind_ in ("apple", "peach", "blueberry", "raspberry"):
            tree_ = kind_ in ("apple", "peach")
            for stage, make_ in (("seed", seed), ("sprout", sprout)) + ((("sapling", sapling), ("young", young)) if tree_ else (("half", half_bush),)):
                save("%s_%s_%s" % (way_, kind_, stage), make_, way_, kind_)
