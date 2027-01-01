"""Variants of drafts A (Cloud) and B (Petals), two of them on the curving branches of draft C.
blender -b --factory-startup --python make_clouds.py [-- NAME …]   → models/<name>_<tree>.glb"""
import math
import os
import random
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_boughs as mb  # noqa: E402
import make_concept as mc  # noqa: E402
from make_concept import V, unit, smooth, TAU, GOLDEN  # noqa: E402

MID = V(0, 0, 3.05)
SIZE = {"apple": V(1.48, 1.40, 1.40), "peach": V(1.62, 1.44, 1.28), "cherry": V(1.72, 1.50, 1.30)}


def fluff(kind, puffs, c, size, melt=0.5, fine=3, crease=0.20, big=0.42):
    """Round puffs (middle, radii) as one cloud, a little darker in the creases where they meet."""
    s = mc.Shape()
    for i, (m, e) in enumerate(puffs):
        P, F = mc.ico(fine if max(e) > big else 2)
        N, P = P.copy(), m + P * e
        F = mc.hidden(P, F, [p for j, p in enumerate(puffs) if j != i], 0.05)
        if not len(F):
            continue
        used, F = np.unique(F, return_inverse=True)
        P, N, F = P[used], N[used], F.reshape(-1, 3)
        gap = np.min([(np.linalg.norm((P - m2) / e2, axis=1) - 1) * min(e2) for j, (m2, e2) in enumerate(puffs) if j != i], 0)
        own = (N[:, 2] * 0.5 + 0.5) - 0.34 * (1 - smooth(-0.1 * crease, crease, gap))
        s.add(P, F, mc.shade(mc.KINDS[kind]["leaf"], mc.sunny(P, c, size, own, (0.58, 0.52), -0.02)), unit(N * (1 - melt * 0.5) + unit((P - c) / size) * melt))
    return s


def ball_of_puffs(kind, n, R, rnd, start):
    size, c, out = SIZE[kind], MID, []
    for i in range(n):
        z = 1 - 2 * (i + 0.3) / n
        a, f = i * GOLDEN + start, math.sqrt(1 - z * z)
        r = R * rnd.uniform(0.88, 1.12)
        out.append((c + V(math.cos(a) * f, math.sin(a) * f, z * (0.80 if z < 0 else 1.0)) * (size - r), V(r, r, r * 0.95)))
    return out + [(c, size * 0.80)]


def petal_ball(s, kind, m, e, tiers, L, W, rnd, c, size, others=(), fine=(5, 7), flare=0.20, flat=None):
    """Rows of big rounded leaves (the cherry's: petals) lapping over each other, round one ball (middle, radii)."""
    P, F = mc.ico(2)
    P = m + P * e * 0.95
    if flat is not None:
        under = P[:, 2] < flat
        P[under, 2] = flat + (P[under, 2] - flat) * 0.3
    F = mc.hidden(P, F, others, 0.05)
    if len(F):
        s.add(P, F, mc.shade(mc.KINDS[kind]["leaf"], mc.sunny(P, c, size, 0 * P[:, 2], (0.45, 0), -0.02)))
    rows, cols = fine
    for row, (el, count) in enumerate(tiers):
        for k in range(count):
            a = TAU * (k + 0.5 * (row % 2)) / count + rnd.uniform(-0.05, 0.05) + 0.2
            n = V(math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el))
            at = m + n * e
            out = unit(n / e)
            if any(np.linalg.norm((at + out * 0.06 - m2) / e2) < 0.97 for m2, e2 in others):
                continue
            down = unit(V(0, 0, -1) + out * out[2]) if abs(out[2]) < 0.98 else V(math.cos(a), math.sin(a), 0)
            side = np.cross(down, out)
            short = 0.66 + 0.34 * math.cos(max(0.0, el))   # (smaller, and lying flatter, toward the top)
            long, broad = short * L * rnd.uniform(0.95, 1.05), (0.8 + 0.2 * short) * W * rnd.uniform(0.96, 1.04)
            pts, col = [], []
            for i in range(rows):
                for j in range(cols):
                    u = math.sin((j / (cols - 1) - 0.5) * math.pi)
                    if kind == "peach":
                        end = 0.44 + 0.56 * (0.55 * (1 - abs(u)) ** 0.8 + 0.45 * math.sqrt(1 - u * u))
                    elif kind == "apple":
                        end = 0.50 + 0.47 * math.sqrt(1 - u * u) + 0.03 * (1 - abs(u))
                    else:
                        end = 0.50 + 0.50 * math.sqrt(1 - u * u) - 0.13 * max(0.0, 1 - abs(u) * 1.9)
                    t = i / (rows - 1) * end
                    w = {"apple": 0.60, "peach": 0.62, "cherry": 0.52}[kind]
                    w += (1 - w) * float(smooth(0, 0.5, t))
                    lift = (0.02 + flare * max(0.25, math.cos(el)) * t ** 1.8 + 0.05 * math.sin(math.pi * t) - 0.12 * u * u * w) * L / 0.86
                    q = at + down * (t - 0.42) * long + side * u * w * broad * 0.5
                    pts.append(m + unit((q - m) / e) * e * (1 + lift / e.mean()))
                    col.append(t)
            pts, t = np.array(pts), np.array(col)
            f = mc.grid(rows, cols, False)[:, ::-1]
            turned = mc.facing(pts, f).mean(0) @ out < 0
            if turned:
                f = f[:, ::-1]
            N = unit(mc.facing(pts, f) + out * 0.6)
            s.add(pts, f, mc.shade(mc.KINDS[kind]["leaf"], mc.sunny(pts, c, size, t, (0.54, 0.58), -0.10 + rnd.uniform(-0.03, 0.03))), N)
            top = rows - 3
            grid = pts.reshape(rows, cols, 3)
            back = (pts - N * 0.035 * L / 0.86).reshape(rows, cols, 3)[top:].copy()
            back[-1], back[:, 0], back[:, -1] = grid[-1], grid[top:, 0], grid[top:, -1]
            g = mc.grid(3, cols, False)
            if (f == mc.grid(rows, cols, False)).all():
                g = g[:, ::-1]
            s.add(back.reshape(-1, 3), g, mc.shade(mc.KINDS[kind]["leaf"], np.full(3 * cols, 0.10)))


def branches(name):   # the trunk, and two or three branches up into one round crown
    return {"trunks": mb.SHAPES[name]["trunks"], "pads": [(-0.85, -0.12, 2.62, 0.6, 0.5, 5, 0.85), (0.88, -0.10, 2.66, 0.6, 0.5, 5, 0.9), (0.0, 0.05, 2.9, 0.6, 0.5, 5, 1)]
            if name != "twin" else [(0.62, 0, 2.9, 0.6, 0.5, 5, 1), (1.02, -0.1, 2.5, 0.5, 0.4, 5, 0.72), (-0.85, -0.08, 2.7, 0.6, 0.5, 5, 1, 1)]}


def on_boughs(shape, kind, rnd, wide=1.0, tall=1.0):
    spec = mb.SHAPES[shape]
    spread, h, flips = mb.WAYS[kind]
    flip = flips.get(shape, 1)
    pads = [(V(p[0] * spread * flip, p[1], p[2]), p[3] * wide * rnd.uniform(0.97, 1.04), p[4] * h * tall, p[5]) for p in spec["pads"]]
    return spec, flip, pads


def a1(kind, rnd):   # Cloud, as drafted, with softer creases
    puffs = ball_of_puffs(kind, {"apple": 15, "peach": 15, "cherry": 18}[kind], 0.64, rnd, 0.5)
    return fluff(kind, puffs, MID, SIZE[kind]), branches("round"), 1, puffs[:-1]


def a2(kind, rnd):   # Big puffs: just a few, like a cumulus cloud
    k = SIZE[kind] / 1.5
    flip = -1 if kind == "peach" else 1
    puffs = [(MID + V(x * flip, y, z) * k, V(r, r, r * 0.94) * k.mean()) for x, y, z, r in
             ((0.08, 0.05, 0.62, 0.92), (-0.82, -0.10, 0.06, 0.78), (0.86, -0.05, 0.12, 0.74), (0.04, -0.66, -0.12, 0.82), (-0.42, -0.42, -0.52, 0.62), (0.56, -0.40, -0.48, 0.62), (0.0, 0.66, -0.06, 0.88))]
    return fluff(kind, puffs, MID, SIZE[kind], 0.4), branches("first"), flip, puffs


def a3(kind, rnd):   # Fluffy: lots of little puffs, like popcorn
    puffs = ball_of_puffs(kind, {"apple": 40, "peach": 40, "cherry": 46}[kind], 0.40, rnd, 1.1)
    return fluff(kind, puffs, MID, SIZE[kind], 0.55, 2), branches("twin"), -1 if kind == "peach" else 1, puffs[:-1]


def cloud_boughs(shape):   # Full round clouds on curving branches
    def make(kind, rnd):
        spec, flip, pads = on_boughs(shape, kind, rnd, 1.0, 1.16)
        puffs = []
        for q, r, h, n in pads:
            turn = rnd.uniform(0, TAU)
            puffs.append((q + V(0, 0, h * 0.10), V(r * 0.74, r * 0.70, h * 0.92)))
            for k in range(n - 1):
                a = turn + TAU * k / (n - 1) + rnd.uniform(-0.15, 0.15)
                w = r * rnd.uniform(0.40, 0.50)
                puffs.append((q + V(math.cos(a) * (r - w), math.sin(a) * (r - w) * 0.92, h * rnd.uniform(-0.22, 0.10)), V(w, w, min(w, h * 0.80))))
        lo, hi = min(m[2] - e[2] for m, e in puffs), max(m[2] + e[2] for m, e in puffs)
        c = V(np.mean([p[0][0] for p in pads]), 0, (lo + hi) / 2)
        return fluff(kind, puffs, c, V(1.7, 1.5, (hi - lo) / 2), 0.25, 3, big=0.52), spec, flip, [(q, V(r, r, h)) for q, r, h, _n in pads]
    return make


SHORT = {"apple": (0.86, 0.84), "peach": (0.94, 0.68), "cherry": (0.84, 0.88)}   # how long and broad a leaf is
ROWS = {"apple": [(-0.62, 8), (-0.22, 11), (0.18, 11), (0.56, 9), (0.92, 6), (1.26, 4)], "peach": [(-0.66, 10), (-0.28, 13), (0.10, 13), (0.46, 11), (0.82, 8), (1.18, 5)]}


FRONT = {k: [(MID + V(x * SIZE[k][0], 0, z), V(0.62, 1.1, 0.5)) for x, z in ((-0.42, 0.50), (0.40, 0.56), (0.0, 0.05), (-0.46, -0.42), (0.48, -0.36))] for k in SIZE}   # where its fruit may hang


def b1(kind, rnd):   # Petals, as drafted, with rounder ends
    s = mc.Shape()
    petal_ball(s, kind, MID, SIZE[kind] * 0.92, ROWS.get(kind, ROWS["apple"]), *SHORT[kind], rnd, MID, SIZE[kind], flare=0.15)
    return s, branches("umbrella"), 1, FRONT[kind]


def b2(kind, rnd):   # Peony: a few huge leaves, opening outward at their ends
    s = mc.Shape()
    L, W = SHORT[kind]
    petal_ball(s, kind, MID, SIZE[kind] * 0.88, [(-0.50, 7), (0.02, 8), (0.50, 7), (0.94, 5), (1.34, 4)], L * 1.30, W * 1.40, rnd, MID, SIZE[kind], fine=(6, 9), flare=0.22)
    return s, branches("round"), 1, FRONT[kind]


def b3(kind, rnd):   # Petal clouds: a cloud whose puffs are made of petals
    k = SIZE[kind] / 1.5
    flip = -1 if kind == "peach" else 1
    puffs = [(MID + V(x * flip, y, z) * k, V(r, r, r * 0.92) * k.mean()) for x, y, z, r in
             ((0.06, 0.05, 0.66, 0.80), (-0.86, -0.12, 0.14, 0.68), (0.88, -0.06, 0.20, 0.66), (0.04, -0.72, -0.02, 0.74), (-0.52, -0.42, -0.56, 0.58), (0.60, -0.40, -0.50, 0.58), (-0.45, 0.66, 0.0, 0.76), (0.50, 0.66, -0.04, 0.76))]
    s = mc.Shape()
    L, W = SHORT[kind]
    for i, (m, e) in enumerate(puffs):
        petal_ball(s, kind, m, e, [(-0.55, 6), (-0.05, 8), (0.45, 7), (0.95, 4), (1.38, 3)], L * 0.60, W * 0.66, rnd, MID, SIZE[kind], [p for j, p in enumerate(puffs) if j != i], (4, 5), 0.16)
    return s, branches("first"), flip, puffs


def petal_boughs(shape):   # Cushions of petals on curving branches
    def make(kind, rnd):
        spec, flip, pads = on_boughs(shape, kind, rnd, 1.02, 1.24)
        s = mc.Shape()
        L, W = SHORT[kind]
        balls = [(V(q[0] * 0.96, q[1], 2.8 + (q[2] - 2.8) * 0.88), V(r, r * 0.92, h)) for q, r, h, _n in pads]   # (snugly together)
        lo, hi = min(m[2] - e[2] * 0.5 for m, e in balls), max(m[2] + e[2] for m, e in balls)
        c = V(np.mean([m[0] for m, _e in balls]), 0, (lo + hi) / 2)
        for i, (m, e) in enumerate(balls):
            big = min(1.0, e[0] / 0.9)
            n = max(7, round(10 * big))
            petal_ball(s, kind, m, e, [(-0.14, n), (0.32, n), (0.76, n - 2), (1.26, 4)], L * 0.62 * big ** 0.5, W * 0.72 * big ** 0.3, rnd, c, V(1.7, 1.5, (hi - lo) / 2), [p for j, p in enumerate(balls) if j != i], (4, 5), 0.16, m[2] - e[2] * 0.34)
        return s, spec, flip, balls
    return make


MAKE = {"a1": a1, "a2": a2, "a3": a3, "a4": cloud_boughs("first"), "b1": b1, "b2": b2, "b3": b3, "b4": petal_boughs("first")}
for k in ("umbrella", "windswept", "twin", "young"):
    MAKE["a4" + k], MAKE["b4" + k] = cloud_boughs(k), petal_boughs(k)

if __name__ == "__main__":
    for name in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MAKE)):
        for kind in mc.KINDS:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            rnd = random.Random("%s %s" % (name, kind))
            leaves, spec, flip, balls = MAKE[name](kind, rnd)
            ends = [(V(p[0] * flip * (mb.WAYS[kind][0] if name[:2] in ("a4", "b4") else 1), p[1], p[2]), p[3], p[4], p[5]) for p in spec["pads"]]
            mb.finish(name, kind, leaves, mb.wood(kind, spec, ends, flip), [(m, e[0], e[2], 0) for m, e in balls], rnd, name.endswith("young"))
