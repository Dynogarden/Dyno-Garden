"""The things to catch, pop and guard in the garden minigames
(scripts/minigame.gd), all in one file, minigame.glb. Part of make_models.py
(--only=minigame), built with decor_models.py's Kit: low poly with crisp edges.

Everything's round the middle in Blender's axes (z up, -y = toward the camera).
The game picks pieces out by name (minigame.gd's PIECES): Star, GoldStar;
Fish, GoldFish (each with its Tail, which swishes); Balloon (pale: the game
colors it), StarBalloon; Storm with its Bolt; Basket;
Boulder, BigBoulder (with gold in it). "Plain_…" gets no ink line."""
import math
import random
from mathutils import Euler, Matrix, Vector
from decor_models import Kit, TAU, lit, mix, CREAM, GOLD, WOOD, WOOD_2, WOOD_DARK

LEMON, HONEY, AMBER = (1.0, 0.88, 0.30), (1.0, 0.76, 0.16), (0.96, 0.55, 0.10)
SKY, SKY_PALE, SKY_DEEP = (0.36, 0.70, 0.98), (0.86, 0.96, 1.0), (0.20, 0.47, 0.86)
KOI, KOI_PALE, KOI_DEEP = (1.0, 0.62, 0.14), (1.0, 0.95, 0.80), (0.94, 0.38, 0.12)
INK, WHITE = (0.13, 0.10, 0.20), (1.0, 1.0, 1.0)


def puffy_star(kit, c, R, inner, deep, rgb, ridge, arms=5):
    """A star, fat in the middle and the same from behind."""
    c = Vector(c)
    rim = []
    for i in range(arms * 2):
        a = math.pi * i / arms
        r = R if i % 2 == 0 else R * inner
        rim.append(Vector((math.sin(a) * r, 0, math.cos(a) * r)))
    blunt = []       # the tips cut off, so it's soft and not spiky
    for i, p in enumerate(rim):
        if i % 2:
            blunt.append(p)
        else:
            q0, q1 = rim[i - 1], rim[(i + 1) % len(rim)]
            blunt += [p.lerp(q0, 0.16), p.lerp(q1, 0.16)]
    t = deep * 0.34  # how thick its edge is
    for s in (-1, 1):
        mid = c + Vector((0, s * deep, 0))
        for i in range(len(blunt)):
            a, b = blunt[i], blunt[(i + 1) % len(blunt)]
            q = [mid, c + a + Vector((0, s * t, 0)), c + b + Vector((0, s * t, 0))]
            shade = 1.0 if (a.x + b.x) * 0.45 - (a.z + b.z) * 0.6 < 0 else 0.90   # (lit from the upper left)
            cols = [ridge, lit(rgb, shade), lit(rgb, shade)]
            kit.poly(q if s > 0 else q[::-1], cols if s > 0 else cols[::-1])
    for i in range(len(blunt)):
        a, b = blunt[i], blunt[(i + 1) % len(blunt)]
        kit.poly([c + a - Vector((0, t, 0)), c + b - Vector((0, t, 0)), c + b + Vector((0, t, 0)), c + a + Vector((0, t, 0))], lit(rgb, 0.84))


def stars(M):
    kit = Kit(M)
    puffy_star(kit, (0, 0, 0), 0.48, 0.52, 0.19, LEMON, (1.0, 0.96, 0.66))
    gold = Kit(M)
    puffy_star(gold, (0, 0, 0), 0.52, 0.52, 0.22, HONEY, (1.0, 0.93, 0.50))
    for i in range(5):           # a little gem between every two arms
        a = TAU * (i + 0.5) / 5
        d = Vector((math.sin(a), 0, math.cos(a)))
        s = Vector((math.cos(a), 0, -math.sin(a)))
        at = d * 0.50
        pts = {"o": at + d * 0.13, "i": at - d * 0.08, "l": at - s * 0.055, "r": at + s * 0.055, "f": at + Vector((0, -0.05, 0)), "b": at + Vector((0, 0.05, 0))}
        for p, q in (("o", "l"), ("l", "i"), ("i", "r"), ("r", "o")):
            for f in ("f", "b"):
                tri = [pts[f], pts[p], pts[q]]
                n = (tri[1] - tri[0]).cross(tri[2] - tri[0])
                gold.poly(tri if n.dot(tri[0] + tri[1] + tri[2] - at * 3) > 0 else tri[::-1], (1.0, 0.97, 0.74) if p in "ol" else AMBER)
    return [kit.object("Star"), gold.object("GoldStar")]


def fish(M, name, rgb, pale, deep, bands):
    """A plump little fish, nose toward -y."""
    kit = Kit(M)
    n = 10
    # Rings from the nose to where the tail joins on: (y, half width, half height, middle's height)
    body = [(-0.43, 0.045, 0.045, 0.0), (-0.36, 0.13, 0.13, 0.0), (-0.20, 0.205, 0.225, 0.01), (0.0, 0.215, 0.255, 0.015), (0.17, 0.155, 0.20, 0.01), (0.31, 0.075, 0.11, 0.0), (0.38, 0.045, 0.075, 0.0)]
    rings = [[Vector((math.cos(TAU * k / n) * w, y, z + math.sin(TAU * k / n) * h)) for k in range(n)] for y, w, h, z in body]

    def col(i, k):
        up = math.sin(TAU * k / n)
        if bands and i in (2, 4):
            return KOI_PALE
        return mix(pale, rgb, max(0.0, min(1.0, 0.45 + up * 1.4))) if up < 0.45 else mix(rgb, deep, (up - 0.45) * 0.9)
    kit.rings([r[::-1] for r in rings], lambda i, k: col(i, n - 1 - k))
    eyes = Kit(M)
    top = lambda y, z: Vector((0, y, z))
    kit.poly([top(-0.14, 0.22), top(0.20, 0.17), top(0.26, 0.33), top(0.06, 0.40)][::-1], [deep, deep, rgb, rgb], both=True)   # the fin on its back
    for s in (-1, 1):
        q = [Vector((s * 0.19, -0.08, -0.05)), Vector((s * 0.19, 0.04, -0.09)), Vector((s * 0.36, 0.17, -0.17)), Vector((s * 0.37, 0.05, -0.10))]
        kit.poly(q if s > 0 else q[::-1], [deep, deep, rgb, rgb], both=True)
        eyes.ball((s * 0.150, -0.265, 0.075), 0.066, WHITE, 8, 6)
        eyes.ball((s * 0.182, -0.290, 0.080), 0.042, INK, 7, 5)
        eyes.ball((s * 0.208, -0.312, 0.100), 0.015, WHITE, 5, 4)
    tail = Kit(M)
    for s in (-1, 1):            # two lobes, one up and one down
        q = [top(0.35, 0.0), top(0.36, s * 0.055), top(0.64, s * 0.24), top(0.66, s * 0.10), top(0.55, 0.0)]
        tail.poly(q if s > 0 else q[::-1], [deep, deep, rgb, pale, rgb], both=True)
    return [kit.object(name), eyes.object("Plain_" + name + "Eyes"), tail.object(name + "Tail", pivot=(0, 0.35, 0))]


def balloons(M):
    kit = Kit(M)
    n = 14
    prof = [(-0.42, 0.055), (-0.36, 0.13), (-0.22, 0.27), (-0.04, 0.365), (0.12, 0.385), (0.27, 0.335), (0.38, 0.21), (0.44, 0.07)]
    soft = lambda i, k: mix((0.80, 0.80, 0.84), WHITE, min(1.0, i / 4.0))
    kit.lathe((0, 0, 0), prof, soft, n)
    shine = Kit(M)               # the light it catches, up on its left
    at = lambda a, i, out: Vector((math.cos(a) * (prof[i][1] + out), math.sin(a) * (prof[i][1] + out), prof[i][0]))
    a0, w = -math.pi / 2 - 0.62, TAU / n
    a0 = round(a0 / w) * w
    shine.poly([at(a0, 4, 0.012), at(a0 + w, 4, 0.012), at(a0 + w, 5, 0.012).lerp(at(a0 + w, 4, 0.012), 0.12), at(a0, 5, 0.012).lerp(at(a0, 4, 0.012), 0.12)], WHITE, tone=False)
    knot = Kit(M)
    knot.lathe((0, 0, -0.50), [(0, 0.085), (0.035, 0.07), (0.09, 0.02)], (0.92, 0.92, 0.95), 7)
    string = Kit(M)              # hangs nearly to the ground, so you can see what it's over
    string.tube([(math.sin(i * 1.15) * 0.030 * min(1.0, i / 3), math.cos(i * 0.9) * 0.02 * min(1.0, i / 3), -0.48 - i * 0.10) for i in range(11)], 0.013, CREAM, 5)
    gold = Kit(M)                # the golden one: a shiny foil star
    puffy_star(gold, (0, 0, 0.02), 0.56, 0.60, 0.23, HONEY, (1.0, 0.96, 0.62))
    gold.lathe((0, 0, -0.46), [(-0.04, 0.075), (0.0, 0.05), (0.14, 0.05)], AMBER, 7)
    return [kit.object("Balloon"), shine.object("Plain_BalloonShine"), knot.object("BalloonKnot"), string.object("Plain_BalloonString"), gold.object("StarBalloon")]


def storm(M):
    """A grumpy little thundercloud: it's the one thing to keep away from."""
    kit = Kit(M)
    top, low = (0.62, 0.64, 0.78), (0.36, 0.36, 0.52)
    for c, r in (((0, 0, 0.08), (0.40, 0.33, 0.33)), ((-0.36, 0.02, -0.02), (0.29, 0.26, 0.23)), ((0.37, 0.02, 0.0), (0.27, 0.25, 0.23)), ((-0.17, 0.06, 0.25), (0.25, 0.23, 0.22)), ((0.21, 0.06, 0.24), (0.21, 0.20, 0.19))):
        kit.ball(c, r, lambda p: mix(low, top, max(0.0, min(1.0, 0.5 + p.z * 0.75))), 12, 8)
    face = Kit(M)
    for s in (-1, 1):
        face.ball((s * 0.145, -0.285, 0.10), (0.042, 0.022, 0.052), INK, 8, 6)
        a, b = Vector((s * 0.225, -0.295, 0.225)), Vector((s * 0.085, -0.318, 0.165))   # cross eyebrows
        face.tube([a, b], 0.018, INK, 5)
    face.tube([Vector((math.cos(math.pi * i / 6) * 0.062, -0.322, -0.035 + math.sin(math.pi * i / 6) * 0.035)) for i in range(7)], 0.013, INK, 5)
    bolt = Kit(M)
    zig = [(0.02, 0.0), (0.15, 0.0), (0.075, -0.17), (0.155, -0.17), (-0.065, -0.47), (-0.005, -0.25), (-0.085, -0.25)]
    y = 0.05
    f = [Vector((x, -y, z)) for x, z in zig]
    b = [Vector((x, y, z)) for x, z in zig]
    for i, j, k in ((0, 2, 1), (0, 6, 2), (6, 5, 2), (5, 3, 2), (5, 4, 3)):
        bolt.poly([f[i], f[j], f[k]], (1.0, 0.90, 0.30), tone=False)
        bolt.poly([b[k], b[j], b[i]], (0.98, 0.76, 0.18), tone=False)
    for i in range(len(zig)):
        j = (i + 1) % len(zig)
        bolt.poly([f[j], f[i], b[i], b[j]][::-1], AMBER)
    return [kit.object("Storm"), face.object("Plain_StormFace"), bolt.object("StormBolt", at=(0, 0, -0.20))]


def boulder(M, name, seed, rgb, vein=None):
    """A chunky round rock, turning round its middle. vein: some faces are this color."""
    kit = Kit(M)
    rnd = random.Random(seed)
    n, rows = 9, 6
    pts = []
    for i in range(rows + 1):
        p = math.pi * i / rows
        turn = TAU / n * 0.5 * (i % 2)
        ring = [Vector((math.cos(TAU * k / n + turn) * math.sin(p), math.sin(TAU * k / n + turn) * math.sin(p), -math.cos(p))) for k in range(n)]
        pts.append([ring[0] * 0.46] * n if i in (0, rows) else [q * rnd.uniform(0.44, 0.52) for q in ring])
    for i in range(rows):
        for k in range(n):
            j = (k + 1) % n
            a, b, c, d = pts[i][k], pts[i][j], pts[i + 1][j], pts[i + 1][k]
            for tri in (((a, b, d), (b, c, d)) if i % 2 == 0 else ((a, b, c), (a, c, d))):
                shade = lit(rgb, rnd.uniform(0.88, 1.10))
                if vein and rnd.random() < 0.20:
                    shade = lit(vein, rnd.uniform(0.92, 1.05))
                kit.poly(tri, shade, tone=False)
    return [kit.object(name)]


def basket(M):
    """The fruit basket, standing on the ground."""
    kit = Kit(M)
    n = 16
    prof = [(0.0, 0.36), (0.10, 0.40), (0.20, 0.435), (0.30, 0.465), (0.40, 0.49)]
    straw = [(0.86, 0.62, 0.36), (0.74, 0.49, 0.27)]
    for i in range(len(prof) - 1):   # woven: over and under
        for k in range(n):
            (z0, r0), (z1, r1) = prof[i], prof[i + 1]
            out = 0.016 if (i + k) % 2 else 0.0
            a0, a1 = TAU * k / n, TAU * (k + 1) / n
            p = lambda a, r, z: Vector((math.cos(a) * r, math.sin(a) * r, z))
            c = straw[(i + k) % 2]
            kit.poly([p(a0, r0 + out, z0), p(a1, r0 + out, z0), p(a1, r1 + out, z1), p(a0, r1 + out, z1)], [lit(c, 0.90), lit(c, 0.90), c, c])
    ring = lambda r, z: [Vector((math.cos(TAU * k / n) * r, math.sin(TAU * k / n) * r, z)) for k in range(n)]
    kit.rings([ring(0.48, 0.385), ring(0.545, 0.40), ring(0.545, 0.455), ring(0.47, 0.47), ring(0.44, 0.40)], (0.92, 0.70, 0.43), (True, False))
    kit.poly(ring(0.45, 0.40), WOOD_DARK)
    for s in (-1, 1):            # two handles
        kit.tube([(s * (0.50 + 0.10 * math.sin(math.pi * i / 8)), math.cos(math.pi * i / 8) * 0.17, 0.43 + 0.22 * math.sin(math.pi * i / 8)) for i in range(9)], 0.030, straw[1], 6)
    red, peach = (0.90, 0.22, 0.20), (1.0, 0.66, 0.42)
    for i, (x, y, z) in enumerate([(-0.24, -0.14, 0.46), (0.05, -0.25, 0.46), (0.28, -0.04, 0.46), (0.14, 0.24, 0.46), (-0.18, 0.20, 0.46), (0.0, -0.01, 0.60)]):
        c = peach if i in (2, 4) else red
        kit.ball((x, y, z), (0.155, 0.155, 0.145), lambda p: mix(lit(c, 0.86), mix(c, (1.0, 0.9, 0.6), 0.30), max(0.0, p.z)), 10, 7)
        kit.tube([(x, y, z + 0.12), (x + 0.02, y, z + 0.20)], 0.013, WOOD_DARK, 5)
        kit.poly([(x + 0.015, y, z + 0.165), (x + 0.07, y - 0.035, z + 0.20), (x + 0.13, y, z + 0.18), (x + 0.07, y + 0.035, z + 0.21)], (0.44, 0.74, 0.30), both=True)
    return [kit.object("Basket")]


def everything(M):
    out = stars(M)
    out += fish(M, "Fish", SKY, SKY_PALE, SKY_DEEP, False) + fish(M, "GoldFish", KOI, KOI_PALE, KOI_DEEP, True)
    return out + balloons(M) + storm(M) + basket(M) \
        + boulder(M, "Boulder", 3, (0.66, 0.65, 0.70)) + boulder(M, "BigBoulder", 8, (0.55, 0.52, 0.64), (1.0, 0.78, 0.26))
