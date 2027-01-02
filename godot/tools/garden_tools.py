"""The tools for looking after plants, won in the Beginner cups (Tune.TOOLS, scripts/garden_tool.gd): a shovel with a
ribbon round its neck, and a round watering can with a daisy on it. In the style of the growing plants (plant_stages.py).
Made with make_models.py: --only=tools -> models/shovel.glb, models/watering_can.glb, and the scrapbook's trophy.glb.

Axes: z up, -y toward the camera. The shovel stands on the tip of its blade (the middle of the file); the can's
middle is the middle of its body, with the spout to the left. "Rose" marks where its water comes out."""
import math

import numpy as np

import plant_models as pm
import plant_stages as ps
from plant_models import TAU, V, mix, smooth, unit
from plant_stages import RIBBON, WOOD

STEEL = ((0.80, 0.90, 0.97), (0.55, 0.69, 0.84))
MINT, MINT_DARK, CREAM = (0.47, 0.83, 0.77), (0.28, 0.62, 0.64), (1.0, 0.95, 0.84)
GOLDEN = (1.0, 0.82, 0.36)


def turned(s, rings, color, n=28):
    """Something round, like a pot: rings of (radius, height) going up, closed at both ends. color(height 0-1) -> rgb."""
    P, C = [], []
    for r, z in rings:
        t = (z - rings[0][1]) / max(1e-6, max(q[1] for q in rings) - rings[0][1])
        for k in range(n):
            P.append(V(math.cos(TAU * k / n) * r, math.sin(TAU * k / n) * r, z))
            C.append(color(t))
    s.add(P, pm.grid(len(rings), n), C)


def shovel(M):
    w, b, plain = pm.Shape(), pm.Shape(), pm.Shape()
    # The blade: a rounded spade, a little hollow in front.
    rows, cols = 15, 11
    front, back, C = [], [], []
    for i in range(rows):
        t = i / (rows - 1)                      # (0 the tip … 1 the shoulders)
        half = 0.205 * (math.sin(min(1.0, t / 0.62) * math.pi / 2) ** 0.62 if t else 0.0) * (1 - 0.55 * smooth(0.86, 1.0, t)) + 0.004
        for k in range(cols):
            u = math.sin((k / (cols - 1) * 2 - 1) * math.pi / 2)
            dish = -0.060 * u * u + 0.050 * (1 - t) ** 2 * -1
            thick = 0.022 * math.sqrt(max(0.0, 1 - u * u)) + 0.004
            at = V(half * u, dish, 0.46 * t)
            front.append(at - V(0, thick, 0)); back.append(at + V(0, thick, 0))
            C.append(mix(STEEL[1], STEEL[0], 0.25 + 0.75 * smooth(0.0, 0.75, t) - 0.18 * (abs(u) < 0.16)))
    F = pm.grid(rows, cols, False)
    b.add(front, F, C)
    b.add(back, F[:, ::-1], np.array(C) * 0.86)
    # The neck, the handle and its grip.
    pm.limb(b, [V(0, 0.0, 0.36), V(0, 0.005, 0.47), V(0, 0.01, 0.58)], [0.040, 0.048, 0.050], lambda t: mix(STEEL[1], STEEL[0], 0.5 * t + 0.2), 6, 12)
    wood = lambda t: mix(WOOD[1], WOOD[0], 0.30 + 0.65 * t)
    pm.limb(w, [V(0, 0.01, 0.54), V(0, 0.012, 0.82), V(0, 0.01, 1.10)], [0.036, 0.034, 0.036], wood, 7, 12)
    loop = [V(0, 0.01, 1.06), V(-0.07, 0.01, 1.14), V(-0.135, 0.01, 1.25), V(-0.10, 0.01, 1.335), V(0, 0.01, 1.35), V(0.10, 0.01, 1.335), V(0.135, 0.01, 1.25), V(0.07, 0.01, 1.14), V(0, 0.01, 1.06)]
    pm.limb(w, loop, [0.034] * 9, lambda t: mix(WOOD[1], WOOD[0], 0.85), 33, 10)
    # A ribbon where they meet, its bow in front.
    at, r = V(0, 0.01, 0.60), 0.056
    w.add([at + V(math.cos(TAU * k / 18) * r, math.sin(TAU * k / 18) * r, dz) for dz in (-0.034, 0.034) for k in range(18)], pm.grid(2, 18), RIBBON)
    P, F = pm.ico(2)
    for side in (-1, 1):
        w.add(P * V(0.080, 0.030, 0.052) * V(1, 1, 1 + 0) + at + V(side * 0.082, -r - 0.022, 0.012), F, mix(RIBBON, (1, 1, 1), 0.12))
        tail = [at + V(side * x, -r - 0.018, z) for x, z in ((0.012, 0.0), (0.050, -0.075), (0.072, -0.135))]
        pm.limb(w, tail, [0.016, 0.022, 0.024], lambda t: RIBBON, 5, 8)
    w.add(P * 0.034 + at + V(0, -r - 0.034, 0.008), F, V(*RIBBON) * 0.9)
    root = M["empty"]("Tool", (0, 0, 0))
    b.object("Blade", root)
    w.object("Handle", root)
    return root


def watering_can(M):
    s, h, plain = pm.Shape(), pm.Shape(), pm.Shape()
    mint = lambda t: mix(MINT_DARK, MINT, 0.25 + 0.75 * smooth(0.0, 0.55, t))
    turned(s, [(0.002, -0.235), (0.24, -0.235), (0.275, -0.215), (0.300, -0.14), (0.305, -0.04), (0.290, 0.07), (0.262, 0.155), (0.245, 0.19)], mint)
    turned(s, [(0.245, 0.175), (0.268, 0.180), (0.276, 0.200), (0.268, 0.220), (0.240, 0.222), (0.225, 0.200), (0.220, 0.150), (0.002, 0.140)], lambda t: CREAM)
    turned(s, [(0.002, -0.240), (0.290, -0.238), (0.312, -0.222), (0.318, -0.200), (0.312, -0.178), (0.288, -0.168)], lambda t: CREAM)
    turned(plain, [(0.224, 0.156), (0.216, 0.157), (0.002, 0.158)], lambda t: (0.45, 0.80, 0.98))   # (full of water)
    # The spout, and its rose.
    line = [V(-0.24, 0, -0.13), V(-0.40, 0, -0.06), V(-0.50, 0, 0.09), V(-0.60, 0, 0.24)]
    pm.limb(s, line, [0.085, 0.064, 0.050, 0.046], lambda t: mint(0.35 + 0.65 * t), 14, 14)
    d = unit(V(-0.62, 0, 0.78))
    side = V(0, 1, 0)
    up = np.cross(d, side)
    ring = lambda r, along: [line[-1] + d * along + (side * math.cos(TAU * k / 20) + up * math.sin(TAU * k / 20)) * r for k in range(20)]
    s.add(ring(0.045, -0.02) + ring(0.060, 0.03) + ring(0.118, 0.085) + ring(0.124, 0.105) + ring(0.112, 0.125) + ring(0.002, 0.135), pm.grid(6, 20), [CREAM] * 120)
    for r, n in ((0.0, 1), (0.062, 6)):
        for k in range(n):
            P, F = pm.ico(1)
            plain.add(P * 0.013 + line[-1] + d * 0.134 + (side * math.cos(TAU * k / n) + up * math.sin(TAU * k / n)) * r, F, MINT_DARK)
    # One big round handle, from the rim over to the back.
    pm.limb(h, [V(-0.20, 0, 0.19), V(-0.13, 0, 0.37), V(0.06, 0, 0.46), V(0.28, 0, 0.38), V(0.40, 0, 0.17), V(0.38, 0, -0.03), V(0.27, 0, -0.12)], [0.032, 0.036, 0.038, 0.038, 0.038, 0.036, 0.032], lambda t: WOOD[0] if 0.18 < t < 0.62 else mix(MINT_DARK, MINT, 0.75), 33, 12)
    # A daisy painted on the front (and on the back: it's seen from both sides).
    for y in (-1, 1):
        x0 = 0.03
        face = unit(V(x0, y * 1.0, 0.08))
        at = V(x0, y * 0.303, -0.035)
        bloom = pm.Shape()
        pm.flower(bloom, at, face, 0.135, (1.0, 1.0, 1.0), GOLDEN, 0.3, False)
        P, F, C, _N = bloom.all()
        high = -(P - at) @ -face          # (bent round the can, lying close on it)
        r0 = np.interp(P[:, 2], [-0.14, -0.04, 0.07, 0.155], [0.300, 0.305, 0.290, 0.262])
        a = P[:, 0] / r0
        r1 = r0 + 0.006 + np.clip(high, 0, 0.05) * 0.35
        plain.add(np.stack([np.sin(a) * r1, y * np.cos(a) * r1, P[:, 2]], 1), F, C)
    root = M["empty"]("Tool", (0, 0, 0))
    s.object("Can", root)
    h.object("Grip", root)
    plain.object("Plain_Bits", root)
    rose = M["empty"]("Rose", tuple(line[-1] + d * 0.14))
    rose.parent = root
    return root


def trophy(M):
    """The prize for a scrapbook page with every rival's signature: a golden cup with a pink heart, on a little
    wooden stand. It stands on the ground (the middle of the file)."""
    c, w, plain = pm.Shape(), pm.Shape(), pm.Shape()
    gold = lambda t: mix((0.93, 0.62, 0.20), (1.0, 0.86, 0.42), smooth(0.0, 0.8, t))
    wood = lambda t: mix(WOOD[1], WOOD[0], 0.45 + 0.5 * t)
    turned(w, [(0.002, 0.0), (0.285, 0.0), (0.300, 0.018), (0.300, 0.105), (0.283, 0.128), (0.235, 0.132), (0.228, 0.145), (0.224, 0.215), (0.208, 0.232), (0.002, 0.234)], wood, 32)
    turned(c, [(0.002, 0.225), (0.150, 0.228), (0.160, 0.250), (0.120, 0.290), (0.052, 0.335), (0.046, 0.385), (0.074, 0.410), (0.074, 0.436), (0.052, 0.458),
               (0.100, 0.490), (0.185, 0.555), (0.232, 0.650), (0.250, 0.760), (0.258, 0.860), (0.276, 0.882), (0.276, 0.905), (0.252, 0.915), (0.236, 0.895), (0.222, 0.780), (0.150, 0.640), (0.002, 0.600)], gold, 32)
    for side in (-1, 1):
        pm.limb(c, [V(side * x, 0, z) for x, z in ((0.235, 0.825), (0.335, 0.850), (0.398, 0.775), (0.365, 0.665), (0.270, 0.600), (0.195, 0.590))],
                [0.027, 0.030, 0.032, 0.031, 0.028, 0.024], lambda t: gold(0.75), 25, 10)
    # The heart, on the front and the back.
    n, rings = 40, 7
    for y in (-1, 1):
        P, C = [], []
        for i in range(rings):
            k = 1 - i / (rings - 1)
            for j in range(n):
                a = TAU * j / n
                x = 16 * math.sin(a) ** 3 / 17.0
                z = (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a) + 2.5) / 17.0
                X, Z = x * k * 0.112, 0.735 + z * k * 0.112
                r = np.interp(Z, [0.555, 0.650, 0.760, 0.860], [0.185, 0.232, 0.250, 0.258])
                out = math.sqrt(max(0.0, r * r - X * X)) + 0.004 + 0.030 * math.sqrt(max(0.0, 1 - k * k))
                P.append(V(X, y * out, Z))
                C.append(mix((0.93, 0.36, 0.50), (1.0, 0.58, 0.70), 1 - k * k))
        F = pm.grid(rings, n)
        plain.add(P, F if y > 0 else F[:, ::-1], C)
    root = M["empty"]("Trophy", (0, 0, 0))
    w.object("Stand", root)
    c.object("Cup", root)
    plain.object("Plain_Heart", root)
    return root


def everything():
    return {"shovel": shovel, "watering_can": watering_can, "trophy": trophy}
