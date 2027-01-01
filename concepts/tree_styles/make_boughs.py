"""Variants of draft C, Boughs: cushions of leaves on curving branches, in several shapes for each tree, so a row of them
never looks like the same tree again and again. Built with the pieces of make_concept.py.
blender -b --factory-startup --python make_boughs.py [-- SHAPE …]   → models/<shape>_<tree>.glb"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_concept as mc  # noqa: E402
from make_concept import V, unit, mix, smooth, TAU  # noqa: E402

# (the trunk as light at its top as the branches that go on from it)
mc.barky = lambda kind, low=0.30: lambda t, a: mix(mc.KINDS[kind]["bark"][1], mc.KINDS[kind]["bark"][0], low + (0.90 - low) * float(smooth(0.0, 0.38, t)))

# Each: the trunk (its line and how thick), and the cushions: x, y, z, how wide, how tall, puffs round it,
# where along the trunk its branch leaves (and which trunk, if there are two).
SHAPES = {
    "first": {"trunks": [([(-0.22, 0, -0.06), (0.14, 0, 0.55), (0.12, 0, 1.15), (-0.14, 0, 1.85)], [0.33, 0.25, 0.21, 0.19])],
              "pads": [(0.24, 0.05, 3.68, 1.12, 0.76, 7, 1), (-0.98, -0.05, 3.12, 0.94, 0.66, 7, 0.9), (1.12, -0.15, 2.84, 0.92, 0.63, 7, 0.8), (-0.20, -0.72, 2.48, 0.88, 0.58, 7, 0.9), (0.1, 0.8, 2.85, 1.0, 0.6, 6, 0.9), (-1.46, 0.20, 2.42, 0.60, 0.46, 5, 0.75)]},
    "round": {"trunks": [([(0.05, 0, -0.06), (-0.06, 0, 0.5), (0.05, 0, 1.1), (0.0, 0, 1.75)], [0.34, 0.26, 0.22, 0.20])],
              "pads": [(0.02, 0.05, 3.78, 0.98, 0.74, 7, 1), (-0.88, -0.22, 3.16, 0.80, 0.62, 6, 0.95), (0.90, -0.16, 3.24, 0.78, 0.62, 6, 0.9), (0.04, -0.82, 2.98, 0.78, 0.56, 6, 1), (-0.55, 0.72, 3.05, 0.84, 0.60, 6, 1), (0.62, 0.72, 3.02, 0.84, 0.60, 6, 1),
                       (-0.72, -0.40, 2.38, 0.68, 0.50, 6, 0.85), (0.74, -0.36, 2.42, 0.68, 0.50, 6, 0.85), (0.0, 0.55, 2.40, 0.80, 0.50, 6, 0.9)]},
    "steps": {"trunks": [([(-0.10, 0, -0.06), (0.12, 0, 0.75), (-0.10, 0, 1.55), (0.10, 0, 2.4), (0.0, 0, 3.4)], [0.34, 0.26, 0.21, 0.16, 0.10])],
              "pads": [(-0.84, -0.18, 1.98, 0.88, 0.52, 7, 0.36), (0.84, -0.10, 2.48, 0.86, 0.52, 7, 0.50), (-0.62, -0.05, 2.98, 0.80, 0.50, 7, 0.66), (0.46, -0.05, 3.44, 0.70, 0.46, 6, 0.82), (-0.06, 0.0, 3.92, 0.60, 0.46, 5, 1), (0.10, 0.70, 2.30, 0.76, 0.48, 6, 0.48), (0.0, 0.50, 3.10, 0.62, 0.42, 5, 0.7)]},
    "umbrella": {"trunks": [([(0.30, 0, -0.06), (-0.16, 0, 0.6), (-0.18, 0, 1.25), (0.10, 0, 2.05)], [0.34, 0.25, 0.20, 0.18])],
                 "pads": [(0.05, 0.05, 3.66, 1.16, 0.66, 8, 1), (-1.18, -0.05, 3.28, 0.90, 0.54, 7, 0.95), (1.22, -0.10, 3.22, 0.90, 0.54, 7, 1), (0.10, -0.90, 3.02, 0.86, 0.48, 7, 1), (0.0, 0.95, 3.15, 0.98, 0.52, 7, 1), (-1.86, 0.10, 2.78, 0.52, 0.38, 5, 0.8), (1.84, -0.20, 2.70, 0.52, 0.38, 5, 0.85)]},
    "windswept": {"trunks": [([(-0.62, 0, -0.06), (-0.46, 0, 0.55), (-0.08, 0, 1.2), (0.34, 0, 1.95)], [0.34, 0.26, 0.21, 0.18])],
                  "pads": [(0.34, 0.05, 3.66, 1.04, 0.70, 7, 1), (1.28, -0.05, 3.06, 0.92, 0.60, 7, 1), (-0.72, -0.10, 2.98, 0.80, 0.56, 6, 0.7), (0.46, -0.70, 2.52, 0.80, 0.50, 6, 0.9), (1.84, 0.05, 2.42, 0.58, 0.42, 5, 0.85), (0.4, 0.75, 2.90, 0.92, 0.54, 6, 0.95)]},
    "twin": {"trunks": [([(0.06, 0, -0.06), (0.16, 0, 0.5), (0.52, 0, 1.25), (0.52, 0, 2.3)], [0.33, 0.24, 0.19, 0.16]), ([(-0.04, 0, 0.02), (-0.12, -0.03, 0.45), (-0.62, -0.08, 1.05), (-0.78, -0.08, 1.75)], [0.26, 0.20, 0.17, 0.14])],
             "pads": [(0.50, 0.05, 3.66, 1.04, 0.72, 7, 1), (1.26, -0.05, 2.94, 0.78, 0.56, 6, 0.75), (-0.82, -0.10, 2.78, 0.96, 0.64, 7, 1, 1), (-1.44, -0.16, 2.20, 0.56, 0.42, 5, 0.75, 1), (0.28, -0.62, 2.46, 0.72, 0.48, 6, 0.8), (0.1, 0.72, 2.90, 0.90, 0.56, 6, 0.9)]},
    "young": {"trunks": [([(0.10, 0, -0.05), (-0.08, 0, 0.4), (0.06, 0, 0.9), (0.0, 0, 1.5)], [0.21, 0.155, 0.13, 0.11])],
              "pads": [(0.02, 0.0, 2.62, 0.78, 0.62, 6, 1), (-0.60, -0.10, 2.06, 0.56, 0.44, 5, 0.8), (0.62, -0.08, 2.18, 0.52, 0.42, 5, 0.85), (0.05, 0.42, 2.10, 0.56, 0.42, 5, 0.9)]},
}
# How each tree wears them: how far they spread, how tall the cushions are, and which way round
WAYS = {"apple": (0.94, 1.10, {"windswept": -1, "steps": -1}), "peach": (1.02, 1.0, {"first": -1, "umbrella": -1, "twin": -1}), "cherry": (1.06, 0.92, {})}


def crown(kind, pads, rnd):
    """Every cushion: puffs round a bigger one, domed on top, nearly flat underneath; nothing hidden inside is kept."""
    low, high = min(p[0][2] - p[2] * 0.4 for p in pads), max(p[0][2] + p[2] for p in pads)
    c, size = V(np.mean([p[0][0] for p in pads]), 0, (low + high) / 2), V(1.6, 1.4, (high - low) / 2)
    puffs = []
    for q, r, h, n in pads:
        R, turn = V(r, r * 0.92, h), rnd.uniform(0, TAU)
        flat = q[2] - h * 0.30
        puffs.append((q + V(0, 0, h * 0.12), R * V(0.66, 0.66, 0.92), 3, q, R, flat))
        for k in range(n):
            a = turn + TAU * k / n + rnd.uniform(-0.12, 0.12)
            w = rnd.uniform(0.38, 0.48)
            puffs.append((q + V(math.cos(a) * r * (1 - w), math.sin(a) * r * 0.92 * (1 - w), h * rnd.uniform(-0.16, 0.06)), V(r * w, r * w, h * rnd.uniform(0.66, 0.78)), 2, q, R, flat))
    s = mc.Shape()
    for i, (m, e, fine, q, R, flat) in enumerate(puffs):
        P, F = mc.ico(fine)
        N, P = P.copy(), m + P * e
        under = P[:, 2] < flat
        P[under, 2] = flat + (P[under, 2] - flat) * 0.30
        keep = np.ones(len(F), bool)
        for j, (m2, e2, _f, _q, _R, flat2) in enumerate(puffs):
            if j != i:
                keep &= ~((np.linalg.norm((P - m2) / (e2 - 0.06), axis=1) < 1) & (P[:, 2] > flat2))[F].all(1)
        F = F[keep]
        if not len(F):
            continue
        used, F = np.unique(F, return_inverse=True)
        P, N, F = P[used], N[used], F.reshape(-1, 3)
        own = np.clip((P[:, 2] - flat) / (R[2] * 1.3), 0, 1) * 0.6 + (N[:, 2] * 0.5 + 0.5) * 0.4
        s.add(P, F, mc.shade(mc.KINDS[kind]["leaf"], mc.sunny(P, c, size, own, (0.30, 0.80), -0.08)), unit(N * 0.7 + unit((P - q) / R) * 0.45))
    return s


def wood(kind, spec, pads, flip):
    s = mc.Shape()
    lit, dark, _ = mc.KINDS[kind]["bark"]
    lines = []
    for i, (line, radii) in enumerate(spec["trunks"]):
        line = [(x * flip, y, z) for x, y, z in line]
        x0, y0, z0 = line[0]
        path = mc.curve([(x0, y0, z0 - 0.45)] + line, 200)   # (standing up straight out of the ground; then evenly spaced points along it)
        path = path[path[:, 2] >= z0]
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        even = np.linspace(0, along[-1], 12)
        line = [tuple(np.interp(t, along, path[:, k]) for k in range(3)) for t in even]
        lines.append((mc.curve(line, 41), np.interp(np.linspace(0, 1, 41), np.linspace(0, 1, len(radii)), radii)))
        if i == 0:
            mc.trunk(s, kind, line, radii, [], sides=16)
        else:
            mc.limb(s, line, radii, mc.barky(kind), rings=9, sides=12)
    for p, (q, r, h, n) in zip(spec["pads"], pads):
        path, rr = lines[p[7] if len(p) > 7 else 0]
        k = int(p[6] * 40)
        start, thick = path[max(0, k - 1)], rr[k]
        end = q - V(0, 0, h * 0.22)
        out = end - start
        mid = start + V(out[0] * 0.55, out[1] * 0.55, out[2] * (0.34 if p[6] < 1 or abs(out[0]) > 0.5 else 0.5))
        joins, radii = [start], [thick * 0.72]
        if p[6] == 1 and not any(p is not o and o[6] == 1 and (o[7:] == p[7:]) and abs(o[0]) < abs(p[0]) for o in spec["pads"]):
            joins, radii = [path[33], path[40]], [rr[33] * 0.97, thick]   # (the trunk simply goes on into this one)
        mc.limb(s, joins + [mid, end], radii + [thick * 0.66, thick * 0.38], lambda t, a: mix(lit, dark, 0.10 + 0.55 * float(smooth(0.35, 1.0, t))), rings=8, sides=10)
    return s


def tree(shape, kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rnd = random.Random("%s %s" % (shape, kind))
    spec = SHAPES[shape]
    wide, tall, flips = WAYS[kind]
    flip = flips.get(shape, 1)
    pads = [(V(p[0] * wide * flip, p[1], p[2]), p[3] * rnd.uniform(0.96, 1.05), p[4] * tall, p[5]) for p in spec["pads"]]
    finish(shape, kind, crown(kind, pads, rnd), wood(kind, spec, pads, flip), pads, rnd, shape == "young")


def finish(shape, kind, leaves, bark, pads, rnd, little=False, fruit=5, room=(0.13, 0.10, 0.2), petals=None):
    """Hangs the fruit, dots on the blossoms, and saves it."""
    root = bpy.data.objects.new("Tree", None)
    bpy.context.scene.collection.objects.link(root)
    blooms = mc.Shape()
    P, F, C, N = leaves.all()
    skin = BVHTree.FromPolygons(P.tolist(), F.tolist())
    both = [a for a in (bark.all(),)][0]
    sticks = BVHTree.FromPolygons(both[0].tolist(), both[1].tolist())
    taken = []
    if kind != "cherry":   # the fruit: low on the front of the cushions, well apart, nothing in front of it
        could = []
        for q, r, h, n in pads:
            for i in range(60):
                a = -math.pi / 2 + rnd.uniform(-1.05, 1.05)
                at, face, _i, _d = skin.ray_cast(Vector(q + V(math.cos(a), math.sin(a), 0) * 4 + V(0, 0, h * rnd.uniform(-0.24, 0.34))), Vector((-math.cos(a), -math.sin(a), 0)))
                if at is None:
                    continue
                at = np.array(at) + unit(np.array(face) + V(0, -0.6, 0)) * room[0]
                if at[2] < 0.42 or abs(at[0] - q[0]) > r * 0.56 or skin.find_nearest(Vector(at))[3] < room[1] or any(skin.ray_cast(Vector(at + V(x, 0, z)), Vector((0, -1, 0.14)))[0] for x, z in ((0, 0), (-0.15, 0), (0.15, 0), (0, 0.15), (0, -0.13))) or sticks.find_nearest(Vector(at))[3] < room[2]:
                    continue
                could.append(at)
        mid = np.mean(could, 0)
        taken.append(min(could, key=lambda p: np.linalg.norm((p - mid)[[0, 2]])))
        while len(taken) < fruit:
            taken.append(max(could, key=lambda p: min(np.linalg.norm((p - t)[[0, 2]]) for t in taken)))
        for k, at in enumerate(taken):
            e = bpy.data.objects.new("Spot_%02d" % k, None)
            bpy.context.scene.collection.objects.link(e)
            e.location, e.parent = at, root
    petal, heart = mc.KINDS[kind]["bloom"]
    made, tries, groups = 0, 0, []
    want = {"apple": 7, "peach": 9, "cherry": 32}.get(kind, 8) // (2 if little else 1)
    while made < want and tries < 1500:
        tries += 1
        q, r, h, n = pads[rnd.randrange(len(pads))]
        if kind == "cherry" and made % 3 and rnd.random() < 0.9:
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
        mc.flower(blooms, at + np.array(face) * 0.015, unit(np.array(face)), petals or (0.15 if kind != "cherry" else rnd.choice((0.10, 0.12, 0.15))), petal, heart, rnd.uniform(0, TAU))
        made += 1
    count = {}
    for s, name in ((bark, "Trunk"), (leaves, "Canopy"), (blooms, "Plain_Blossom")):
        count[name] = len(s.object(name, root).data.polygons)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "models", "%s_%s.glb" % (shape, kind)), export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_yup=True)
    print("TREE", shape, kind, count, sum(count.values()))


if __name__ == "__main__":
    for sh in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(SHAPES)):
        for kd in mc.KINDS:
            tree(sh, kd)
