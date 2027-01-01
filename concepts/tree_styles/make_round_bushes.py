"""Berry bushes, second draft: today's simple round bush, with the cloud trees' soft puffs as gentle bumps on it.
blender -b --factory-startup --python make_round_bushes.py   → models/<shape>_<berry>.glb"""
import math
import os
import random
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_boughs as mb  # noqa: E402
import make_clouds as cl  # noqa: E402
import make_concept as mc  # noqa: E402
import make_bushes  # noqa: E402,F401  (the berries' colors)
from make_concept import V, mix, smooth, TAU  # noqa: E402

GOLDEN = math.pi * (3 - math.sqrt(5))
# half its width, depth and height; how many puffs, how wide each is, how big the round middle they sit on is; where the turn starts
SHAPES = {
    "small": ((1.02, 0.92, 0.79), 26, 0.37, 0.885, 0.5),
    "soft": ((1.03, 0.92, 0.79), 18, 0.45, 0.86, 0.2),
    "big": ((1.04, 0.94, 0.80), 12, 0.56, 0.80, 0.9),
}
LOW = 0.64   # the bottom half is this much flatter than the top: a dome sitting on the grass


def bush(shape, kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rnd = random.Random("round %s %s" % (shape, kind))
    size, n, R, middle, start = SHAPES[shape]
    size, c = V(*size), V(0, 0, 0.675)
    start += 0.0 if kind == "blueberry" else 1.9
    puffs = [(c + V(0, 0, size[2] * (1 - LOW) / 2), size * middle * V(1, 1, (1 + LOW) / 2))]
    for i in range(n):   # spread evenly, all about the same size and none poking out, so the outline stays round
        z = 1 - 2 * i / (n - 0.5)
        a, f = i * GOLDEN + start, math.sqrt(max(0.0, 1 - z * z))
        r = R * rnd.uniform(0.95, 1.05)
        e = V(r, r, r * 0.86)
        puffs.append((c + V(math.cos(a) * f, math.sin(a) * f, z * (LOW if z < 0 else 1.0)) * (size - e), e))
    bark = mc.Shape()
    lit, dark, _ = mc.KINDS[kind]["bark"]
    for k in range(3):   # just a hint of stems under it
        a = TAU * k / 3 - math.pi / 2 + rnd.uniform(-0.15, 0.15)
        foot = V(math.cos(a) * 0.17, math.sin(a) * 0.20, -0.05)
        mc.limb(bark, [foot, foot * V(1.25, 1.25, 0) + V(0, 0, 0.14), foot * V(1.6, 1.6, 0) + V(0, 0, 0.42)], [0.085, 0.07, 0.05], lambda t, a: mix(dark, lit, 0.25 + 0.75 * float(smooth(0, 0.5, t))), rings=4, sides=8)
    leaves = cl.fluff(kind, puffs, c, size, 0.25, 3, 0.10, 0.30)
    mb.finish(shape, kind, leaves, bark, [(c + V(0, 0, 0.22), 1.12, size[2], 0)], rnd, False, 3, (0.10, 0.07, 0.12), 0.095)


if __name__ == "__main__":
    for sh in SHAPES:
        for kd in ("blueberry", "raspberry"):
            bush(sh, kd)
