"""How fruit trees and berry bushes grow up, from a seed to just before they bear fruit: the owner's pick, "C, looked
after", of the drafts in concepts/growing_plants/. A mound of earth in a ring of pebbles with a name tag, a sprout, then for a
tree a sapling tied to a stake with a ribbon and a young tree in blossom, for a bush a little bush in blossom. Grown, they're the plants
in plant_models.py. Made with make_models.py: --only=plant_stages -> models/<kind>_tree_<stage>.glb, <kind>_bush_<stage>.glb
(the stages: Tune.PLANT_STAGES)."""
import math
import random

import bpy
import numpy as np

import plant_models as pm
from plant_models import TAU, V, mix, shade, smooth, unit

pm.KINDS["soil"] = {"leaf": ((0.70, 0.49, 0.35), (0.53, 0.35, 0.26), (0.34, 0.21, 0.18))}
FRUIT = {"apple": ((0.86, 0.16, 0.16), (0.42, 0.72, 0.30)), "peach": ((1.0, 0.60, 0.42), (0.48, 0.74, 0.32)),
         "blueberry": ((0.28, 0.38, 0.86), (0.36, 0.70, 0.46)), "raspberry": ((0.92, 0.22, 0.40), (0.46, 0.74, 0.32))}
WOOD = ((0.93, 0.76, 0.52), (0.66, 0.46, 0.30))
RIBBON = (1.0, 0.56, 0.66)
PLAIN = []   # what gets no ink line, so it stays clear from afar: pebbles, the painting on a tag
SOIL = []    # the earth, a piece of its own
M = {}       # (make_models.py's helpers)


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
    """A little heap of soft earth (a piece of its own: it turns dark when it's watered, Plant.wet)."""
    s = SOIL[0]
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
    root = M["empty"]("Tree" if kind in ("apple", "peach") else "Bush", (0, 0, 0))
    for s, n in ((wood, "Trunk"), (leaves, "Canopy"), (flowers, "Plain_Blossom"), (PLAIN[0], "Plain_Bits"), (SOIL[0], "Soil")):
        if s is not None and s.n:
            s.object(n, root)
    bare(("Trunk", "Plain_Bits", "Soil"))
    return root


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


def seed(kind):
    rnd = random.Random("seed " + kind)
    w = pm.Shape()
    mound(w, rnd)
    pebbles(w, rnd)
    tag(w, kind, V(0.64, 0.04, 0))
    return done(kind, w, pm.Shape())


def sprout(kind):
    rnd = random.Random("sprout " + kind)
    w, l = pm.Shape(), pm.Shape()
    mound(w, rnd)
    pebbles(w, rnd)
    tag(w, kind, V(0.64, 0.04, 0))
    if kind in ("blueberry", "raspberry"):   # (two little shoots side by side: it'll be a bush)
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


def sapling(kind):
    """A tree, a meter and a half tall: one round cloud on a thin stem, tied to a stake."""
    rnd = random.Random("sapling " + kind)
    w, l = pm.Shape(), pm.Shape()
    flip = -1 if kind == "peach" else 1
    mound(w, rnd, 1.0)
    stem = [V(0, 0, 0.08), V(-0.07 * flip, 0, 0.45), V(0.05 * flip, 0, 0.88), V(0.0, 0, 1.24)]
    line = pm.curve(stem, 41)
    pm.limb(w, stem, [0.085, 0.07, 0.058, 0.045], stem_color(kind), 9, 9)
    merge(l, round_cloud(kind, V(0, 0, 1.56), V(0.50, 0.47, 0.44), 12, 0.25, rnd, 0.85))
    for t, a in ((0.48, 2.75), (0.62, -0.4)):   # a few leaves on the way
        blade(l, kind, line[int(t * 40)], V(math.cos(a), math.sin(a), 0.9), 0.30, 0.23, 0.45)
    pebbles(w, rnd)
    tag(w, kind, V(0.58, 0.02, 0))
    x = 0.15
    pm.limb(w, [V(x, 0.03, 0.02), V(x, 0.03, 0.55), V(x, 0.03, 1.12)], [0.040, 0.038, 0.036], lambda t: mix(WOOD[1], WOOD[0], 0.35 + 0.55 * t), 5, 8)
    P, F = pm.ico(1)
    w.add(P * 0.040 + V(x, 0.03, 1.12), F, WOOD[0])
    ribbon(w, V(*line[24]), 0.075)
    return done(kind, w, l)


def little(kind):
    """A bush half grown, in blossom."""
    rnd = random.Random("half " + kind)
    w, l = pm.Shape(), pm.Shape()
    mound(w, rnd, 1.0)
    merge(l, round_cloud(kind, V(0, 0, 0.44), V(0.56, 0.51, 0.42), 14, 0.26, rnd, 0.64))
    flowers = bloom(kind, l, 9, rnd)
    pebbles(w, rnd, 0.66, 13)
    tag(w, kind, V(0.74, -0.06, 0))
    return done(kind, w, l, flowers)


def young(kind):
    """plant_models.py's young tree, in full bloom and with no fruit yet."""
    whole = pm.finish
    pm.finish = lambda *a: whole(*a[:7], 16, 0, *a[9:])
    try:
        root = pm.tree(M, kind, "young")
    finally:
        pm.finish = whole
    rnd = random.Random("young " + kind)
    s = pm.Shape()
    pebbles(s, rnd, 0.60, 12)
    tag(s, kind, V(0.66, 0.0, 0))
    s.object("Trunk2", root)
    PLAIN[0].object("Plain_Bits", root)
    bare(("Trunk2", "Plain_Bits"))
    return root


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


def everything():
    """File name -> what makes it."""
    out = {}
    for kind in ("apple", "peach", "blueberry", "raspberry"):
        tree = kind in ("apple", "peach")
        for stage, make in (("seed", seed), ("sprout", sprout)) + ((("sapling", sapling), ("young", young)) if tree else (("little", little),)):
            out["%s_%s_%s" % (kind, "tree" if tree else "bush", stage)] = lambda helpers, make=make, kind=kind: _make(helpers, make, kind)
    return out


def _make(helpers, make, kind):
    M.update(helpers)
    PLAIN[:] = [pm.Shape()]
    SOIL[:] = [pm.Shape()]
    return make(kind)
