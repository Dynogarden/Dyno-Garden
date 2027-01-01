"""Berry bushes to go with draft A4 (Cloud boughs): little clouds of leaves on woody stems, in a few shapes.
blender -b --factory-startup --python make_bushes.py   → models/<shape>_<berry>.glb"""
import os
import random
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_boughs as mb  # noqa: E402
import make_clouds as cl  # noqa: E402
import make_concept as mc  # noqa: E402
from make_concept import V, mix, smooth, TAU  # noqa: E402
import math  # noqa: E402

mc.KINDS["blueberry"] = {"leaf": ((0.56, 0.86, 0.50), (0.25, 0.64, 0.42), (0.07, 0.38, 0.33)), "bark": ((0.56, 0.38, 0.30), (0.36, 0.23, 0.20), (0.7, 0.5, 0.4)), "bloom": ((1.0, 0.95, 0.97), (0.96, 0.66, 0.74))}
mc.KINDS["raspberry"] = {"leaf": ((0.80, 0.94, 0.44), (0.46, 0.75, 0.33), (0.18, 0.48, 0.27)), "bark": ((0.66, 0.44, 0.34), (0.42, 0.26, 0.22), (0.7, 0.5, 0.4)), "bloom": ((1.0, 0.98, 0.94), (1.0, 0.82, 0.44))}

# The clouds: x, y, z, how wide, how tall, puffs round it. They come down almost to the grass, so only a hint of the stems shows.
SHAPES = {
    "mound": [(0.02, 0.05, 1.00, 0.64, 0.50, 7), (-0.54, -0.06, 0.52, 0.54, 0.47, 7), (0.56, -0.04, 0.56, 0.52, 0.47, 7), (0.04, -0.46, 0.42, 0.54, 0.40, 7), (0.0, 0.48, 0.54, 0.58, 0.46, 7)],
    "tall": [(0.04, 0.02, 1.30, 0.54, 0.46, 7), (-0.46, -0.06, 0.88, 0.48, 0.44, 7), (0.48, -0.02, 0.96, 0.46, 0.44, 7), (0.02, -0.40, 0.66, 0.50, 0.44, 7), (-0.40, -0.20, 0.38, 0.46, 0.38, 7), (0.44, -0.16, 0.38, 0.46, 0.38, 7), (0.0, 0.44, 0.70, 0.56, 0.50, 7)],
    "spread": [(-0.16, 0.04, 0.84, 0.60, 0.47, 7), (-0.76, -0.04, 0.42, 0.48, 0.41, 7), (0.50, -0.02, 0.58, 0.54, 0.47, 7), (0.04, -0.46, 0.38, 0.52, 0.38, 7), (0.94, -0.10, 0.32, 0.38, 0.32, 6), (0.1, 0.46, 0.50, 0.54, 0.44, 7)],
    "little": [(0.0, 0.02, 0.70, 0.45, 0.39, 7), (-0.34, -0.08, 0.36, 0.37, 0.34, 6), (0.36, -0.06, 0.40, 0.35, 0.33, 6), (0.02, -0.30, 0.30, 0.35, 0.29, 6), (0.0, 0.30, 0.40, 0.38, 0.33, 6)],
}

def bush(shape, kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rnd = random.Random("%s %s" % (shape, kind))
    flip = -1 if kind == "raspberry" else 1
    pads = [(V(x * flip, y, z + 0.06), r * rnd.uniform(0.97, 1.04), h) for x, y, z, r, h, _n in SHAPES[shape]]
    puffs, bark = [], mc.Shape()
    lit, dark, _ = mc.KINDS[kind]["bark"]
    for (q, r, h), spec in zip(pads, SHAPES[shape]):
        n, turn = spec[5], rnd.uniform(0, TAU)
        puffs.append((q + V(0, 0, h * 0.10), V(r * 0.74, r * 0.70, h * 0.92)))
        for k in range(n):
            a = turn + TAU * k / n + rnd.uniform(-0.15, 0.15)
            w = r * rnd.uniform(0.38, 0.52)
            puffs.append((q + V(math.cos(a) * (r - w), math.sin(a) * (r - w) * 0.92, h * rnd.uniform(-0.26, 0.16)), V(w, w, min(w * 1.05, h * 0.80))))
        foot = V(q[0] * 0.34, q[1] * 0.34, -0.06)   # its stem, up out of the one clump
        end = q - V(0, 0, h * 0.2)
        mc.limb(bark, [foot, foot + (end - foot) * V(0.20, 0.20, 0.42), foot + (end - foot) * V(0.62, 0.62, 0.78), end], [0.082, 0.062, 0.052, 0.040], lambda t, a: mix(dark, lit, 0.25 + 0.75 * float(smooth(0, 0.5, t))), rings=8, sides=8)
    top = max(m[2] + e[2] for m, e in puffs)
    low = 0.0
    leaves = cl.fluff(kind, puffs, V(0, 0, (top + low) / 2), V(1.05, 0.95, (top - low) / 2), 0.25, 3, 0.10, 0.29)
    mb.finish(shape, kind, leaves, bark, [(q, r, h, 0) for q, r, h in pads], rnd, shape == "little", 3, (0.10, 0.07, 0.12), 0.095)


if __name__ == "__main__":
    for sh in SHAPES:
        for kd in ("blueberry", "raspberry"):
            bush(sh, kd)
