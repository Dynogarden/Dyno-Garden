"""The lantern of each garden, in the style of decor_models.py (low poly, crisp
painted faces). Up is z, -y faces the camera. "Glow_…" shines, "Neon_…" is neon."""
import math
import random
from mathutils import Vector
from decor_models import Kit, mix, lit, column, ivy, fluted, scallop, star, snow_heap, TAU, IVY, SNOW, SNOW_2, SNOW_LOW, SAND, SAND_LIGHT, SAND_WET, GOLD, MARBLE, MARBLE_2, TERRA, CORAL, CREAM, WOOD, WOOD_2, WOOD_DARK

BARK, BARK_2 = (0.44, 0.28, 0.20), (0.60, 0.40, 0.27)
FIRE, FIRE_2, FIRE_3 = (1.0, 0.50, 0.16), (1.0, 0.76, 0.25), (1.0, 0.95, 0.66)


def warm(c, z, at, reach=0.35, k=0.35):
    """Painted firelight: things near the flame are a little warmer (its real
    light leaves the lantern itself alone, or it would bleach it)."""
    return mix(c, (1.0, 0.72, 0.36), k * max(0.0, 1.0 - abs(z - at) / reach))


def flame(M, c, r, h):
    """A cartoon fire: a fat faceted drop with a bent tip, two small tongues
    beside it, and a pale heart in front."""
    kit = Kit(M)
    c = Vector(c)
    for dx, dy, k, bend, tone in ((0, 0, 1.0, 0.18, 0), (0.62, 0.10, 0.55, 0.30, 1), (-0.60, -0.05, 0.62, -0.34, 1)):
        prof = [(0.0, 0.50), (0.14, 0.92), (0.30, 1.0), (0.52, 0.74), (0.74, 0.38), (1.0, 0.03)]
        rings = []
        for i, (t, w) in enumerate(prof):
            mid = c + Vector((dx * r + bend * r * t * t * 1.6, dy * r, t * h * k))
            rings.append([mid + Vector((math.cos(TAU * j / 7 + 0.3) * w * r * k, math.sin(TAU * j / 7 + 0.3) * w * r * k, 0)) for j in range(7)])
        kit.rings(rings, lambda i, j: mix(FIRE_2, FIRE, min(1.0, prof[i][0] * 1.25 + 0.12 * (j % 2))))
    for sy in (-1, 1):   # (its pale heart, a little flame of its own, front and back)
        prof2 = [(0.0, 0.42), (0.16, 0.80), (0.32, 0.86), (0.60, 0.48), (1.0, 0.03)]
        kit.rings([[c + Vector((0.10 * r * t + math.cos(TAU * j / 6) * w * r * 0.60, sy * r * (0.66 - 0.45 * t * t) + math.sin(TAU * j / 6) * w * r * 0.42, h * (0.02 + 0.56 * t))) for j in range(6)] for t, w in prof2],
                  lambda i, j: mix(FIRE_3, FIRE_2, 0.75 * prof2[i][0] ** 2))
    return kit.object("Glow_Flame")


def orchard(M):
    """A crooked branch with a paper apple hanging off it."""
    rnd = random.Random(4)
    k = Kit(M)
    pts = [(0.02, 0, 0), (0.0, 0, 0.12), (-0.03, 0.01, 0.42), (0.015, 0, 0.78), (-0.015, 0, 1.10), (0.04, 0, 1.30), (0.17, 0, 1.40), (0.30, 0, 1.385), (0.385, 0, 1.31)]
    k.tube(pts, [0.115, 0.075, 0.062, 0.058, 0.055, 0.052, 0.044, 0.034, 0.018], lambda i, j: (BARK, BARK_2)[j % 2] if i else lit(BARK, 0.85), 8)
    for a in (0.3, 1.7, 2.9, 4.2, 5.4):   # roots
        d = Vector((math.cos(a), math.sin(a), 0))
        k.tube([d * 0.05 + Vector((0, 0, 0.13)), d * 0.12 + Vector((0, 0, 0.05)), d * 0.20 + Vector((0, 0, -0.01))], [0.045, 0.036, 0.014], BARK, 5)
    k.tube([(-0.02, 0, 0.93), (-0.12, -0.02, 1.04), (-0.16, -0.02, 1.13)], [0.034, 0.026, 0.018], BARK_2, 6)   # a twig
    G = [(0.42, 0.72, 0.28), (0.34, 0.62, 0.26), (0.55, 0.80, 0.34)]
    for p, u, s in (((-0.17, -0.03, 1.17), (-0.6, 0, 1), 0.085), ((-0.13, -0.05, 1.12), (0.7, 0, 1), 0.07), ((0.06, -0.05, 1.37), (-0.6, 0, 1), 0.08), ((0.13, -0.05, 1.43), (0.3, 0, 1), 0.075)):
        k.leaf(p, (0.1, -1, 0.35), u, s, rnd.choice(G))
    for q in range(5):   # one blossom
        a = TAU * q / 5
        k.ball((-0.055 + math.cos(a) * 0.034, -0.075, 0.70 + math.sin(a) * 0.034), (0.024, 0.012, 0.024), (1.0, 0.80, 0.87), 6, 4)
    k.ball((-0.055, -0.088, 0.70), 0.015, GOLD, 5, 4)
    # The apple: paper over thin ribs, dimpled at the stalk.
    A = Vector((0.31, 0, 1.0))
    k.tube([(0.335, 0, 1.36), (0.325, 0, 1.26), A + Vector((0, 0, 0.14))], 0.011, WOOD_DARK, 5)
    k.leaf(A + Vector((0.055, -0.03, 0.225)), (0, -0.7, 0.8), (1, 0, 0.35), 0.075, G[0])
    k.lathe(A + Vector((0, 0, -0.195)), [(0.0, 0.050), (0.022, 0.058), (0.034, 0.048)], WOOD_DARK, 8)
    paper = Kit(M)
    n, prof = 15, [(-0.185, 0.060), (-0.168, 0.105), (-0.10, 0.158), (0.00, 0.198), (0.075, 0.208), (0.135, 0.180), (0.168, 0.115), (0.150, 0.055), (0.118, 0.02)]

    def at(j, r, z):   # five soft lobes, like an apple's, deepest underneath
        a = TAU * j / n
        q = r * (1.0 + (0.07 if z < -0.15 else 0.03) * math.cos(a * 5))
        return A + Vector((math.cos(a) * q, math.sin(a) * q, z + (0.014 * math.cos(a * 5) if z > 0.1 else 0.0)))
    hot, red = (1.0, 0.72, 0.34), (0.93, 0.20, 0.17)
    paper.rings([[at(j, r, z) for j in range(n)] for z, r in prof], lambda i, j: mix(hot, red, (0.95, 0.8, 0.45, 0.18, 0.35, 0.75, 1.0, 1.0, 1.0)[i]))
    return [k.object("Post"), paper.object("Glow_Apple")]


def beach(M):
    """A bamboo torch tied up with rope, a shell and a starfish on its cup."""
    k = Kit(M)
    B, B2 = (0.88, 0.72, 0.40), (0.76, 0.58, 0.30)
    prof = [(0.0, 0.060)]
    for z in (0.26, 0.54, 0.82, 1.08):   # its joints
        prof += [(z - 0.022, 0.052), (z - 0.012, 0.066), (z + 0.012, 0.066), (z + 0.022, 0.054)]
    k.lathe((0, 0, 0), prof, lambda i, j: warm(B2 if i % 4 in (2, 3) else mix(B, B2, 0.35 * (j % 2)), prof[i][0], 1.3, 0.4), 8)
    for i in range(5):   # rope
        k.lathe((0, 0, 0.90 + i * 0.026), [(0.0, 0.058), (0.013, 0.070), (0.026, 0.058)], (0.95, 0.86, 0.66) if i % 2 else (0.86, 0.74, 0.52), 8, caps=(False, False))
    k.tube([(0.05, -0.05, 0.93), (0.09, -0.07, 0.86), (0.085, -0.075, 0.76)], [0.014, 0.013, 0.018], (0.86, 0.74, 0.52), 5)
    # The woven cup: strips that swap which one is in front, row by row.
    cup = [(0.0, 0.055), (0.05, 0.095), (0.10, 0.125), (0.15, 0.148), (0.20, 0.166)]
    n = 14
    tone = lambda i, j: mix((0.74, 0.48, 0.27), (0.92, 0.68, 0.40), (i + j) % 2)
    for i in range(4):
        (z0, r0), (z1, r1) = cup[i], cup[i + 1]
        for j in range(n):
            o = 0.008 if (i + j) % 2 else -0.004
            q = [Vector((math.cos(TAU * a / n) * (r + o), math.sin(TAU * a / n) * (r + o), 1.09 + z)) for a, r, z in ((j, r0, z0), (j + 1, r0, z0), (j + 1, r1, z1), (j, r1, z1))]
            k.poly(q, warm(tone(i, j), 1.09 + z1, 1.38, 0.35))
    k.lathe((0, 0, 1.09), [(z, r - 0.010) for z, r in cup], lit((0.74, 0.48, 0.27), 0.8), n)
    k.lathe((0, 0, 1.285), [(0.0, 0.165), (0.0, 0.186), (0.035, 0.186), (0.035, 0.150), (0.01, 0.140)], (0.96, 0.76, 0.46), n, caps=(False, True))
    scallop(k, (0.0, -0.150, 1.18), (0, -1, -0.25), (0, 0, 1), 0.085, CORAL, CREAM, 5)
    for x, y, r, h in ((0.0, 0.0, 0.22, 0.055), (0.13, -0.09, 0.12, 0.035)):   # sand heaped round its foot
        k.lathe((x, y, 0), [(0, r), (h * 0.6, r * 0.72), (h, r * 0.2)], lambda i, _j: (SAND_WET, SAND, SAND_LIGHT)[i], 10, caps=(False, True))
    star(k, (0.14, -0.15, 0.045), (0.1, -0.5, 1), (0.3, 1, 0), 0.085, CORAL, CREAM)
    return [k.object("Post"), flame(M, (0, 0, 1.30), 0.105, 0.33)]


def frost(M):
    """A slate lamp under a fat cap of snow, with icicles and lit windows."""
    k = Kit(M)
    ST, ST2 = (0.47, 0.54, 0.70), (0.57, 0.64, 0.79)
    T = math.pi / 4
    sq = lambda r: r * math.sqrt(2)
    k.lathe((0, 0, 0), [(0.0, sq(0.17)), (0.09, sq(0.17)), (0.12, sq(0.145)), (0.16, sq(0.085))], lambda i, j: ST if i < 2 else ST2, 4, T)
    k.lathe((0, 0, 0.16), [(0.0, sq(0.070)), (0.24, sq(0.056)), (0.26, sq(0.072)), (0.31, sq(0.072)), (0.33, sq(0.056)), (0.54, sq(0.062)), (0.62, sq(0.150)), (0.655, sq(0.155))],
            lambda i, j: warm(ST2 if i in (2, 3, 6, 7) else ST, 0.16 + i * 0.08, 0.95, 0.3), 4, T)
    for sx in (-1, 1):
        for sy in (-1, 1):   # the corner posts
            k.box((sx * 0.125, sy * 0.125, 0.95), (0.036, 0.036, 0.28), warm(ST, 1, 1, 1, 0.25), edge=0.006)
    for a in range(4):       # each window's bars
        c, s = math.cos(a * TAU / 4), math.sin(a * TAU / 4)
        k.box((s * 0.128, -c * 0.128, 0.95), (0.016, 0.016, 0.25), ST, (0, 0, a * TAU / 4), 0.003)
        k.box((s * 0.128, -c * 0.128, 0.97), (0.22, 0.016, 0.016), ST, (0, 0, a * TAU / 4), 0.003)
    k.lathe((0, 0, 1.08), [(0.0, sq(0.20)), (0.04, sq(0.205)), (0.09, sq(0.15)), (0.17, sq(0.05))], ST, 4, T)
    # The snow: a rounded square, sagging over the edge.
    n = 16
    def ring(r, z, sag=0.0, off=(0, 0)):
        out = []
        for j in range(n):
            a = TAU * j / n
            q = r / max(abs(math.cos(a)), abs(math.sin(a))) ** 0.72
            out.append(Vector((off[0] + math.cos(a) * q, off[1] + math.sin(a) * q, z - sag * (0.5 + 0.5 * math.sin(j * 2.3 + 1.0)))))
        return out
    k.rings([ring(0.205, 1.112, 0.03), ring(0.228, 1.135, 0.022), ring(0.215, 1.185, 0.008), ring(0.155, 1.255), ring(0.080, 1.315), ring(0.028, 1.340)],
            lambda i, j: mix(SNOW_LOW, SNOW, (0.05, 0.45, 0.8, 0.95, 1.0, 1.0)[i]))
    for x, y, h in ((-0.17, -0.20, 0.085), (-0.09, -0.205, 0.13), (0.02, -0.205, 0.07), (0.13, -0.20, 0.11), (0.205, -0.08, 0.10), (0.205, 0.08, 0.07), (-0.205, -0.03, 0.12), (-0.205, 0.12, 0.08), (0.0, 0.205, 0.10), (-0.12, 0.205, 0.07)):
        k.lathe((x, y, 1.115 - h), [(0.0, 0.002), (h * 0.55, 0.012), (h, 0.022)], lambda i, _j: ((0.70, 0.87, 1.0), (0.82, 0.93, 1.0), SNOW_2)[i], 5, caps=(False, False))
    k.lathe((0, 0, 0.815), [(0.0, 0.20), (0.018, 0.215), (0.030, 0.17)], lambda i, j: (SNOW_2, SNOW, SNOW)[i], 8, T / 2, caps=(False, False))
    snow_heap(k, ((0.0, 0.0, 0.30, 0.10), (0.20, -0.11, 0.16, 0.075), (-0.20, -0.06, 0.13, 0.055)))
    g = Kit(M)
    g.lathe((0, 0, 0.82), [(0.0, sq(0.112)), (0.10, sq(0.112)), (0.26, sq(0.112))], lambda i, j: ((1.0, 0.66, 0.28), (1.0, 0.86, 0.50), (1.0, 0.72, 0.34))[i], 4, T)
    return [k.object("Post"), g.object("Glow_Window")]


def hero(M):
    """A bronze fire bowl on a fluted column, ivy climbing up it."""
    rnd = random.Random(3)
    k = Kit(M)
    k.box((0, 0, 0.045), (0.37, 0.37, 0.09), MARBLE_2, edge=0.014)
    k.lathe((0, 0, 0.09), [(0, 0.145), (0.03, 0.158), (0.06, 0.142), (0.07, 0.118)], lambda i, j: MARBLE if i == 1 else MARBLE_2, 14)
    fluted(k, (0, 0, 0.16), 0.66, 0.112, 9, 0.86, (0.5,))
    k.lathe((0, 0, 0.80), [(0.0, 0.100), (0.018, 0.120), (0.036, 0.100)], GOLD, 14)
    k.lathe((0, 0, 0.836), [(0.0, 0.100), (0.05, 0.155)], lambda i, j: warm(MARBLE_2, 1, 1, 1, 0.2), 14)
    k.box((0, 0, 0.91), (0.34, 0.34, 0.055), warm(MARBLE, 1, 1, 1, 0.16), edge=0.012)
    BR, BR2, BR3 = (0.72, 0.42, 0.21), (0.88, 0.58, 0.28), (0.52, 0.29, 0.17)
    k.lathe((0, 0, 0.937), [(0.0, 0.105), (0.018, 0.100), (0.045, 0.055), (0.075, 0.075), (0.115, 0.180), (0.170, 0.250), (0.205, 0.268), (0.205, 0.292), (0.238, 0.292), (0.238, 0.245), (0.200, 0.215)],
            lambda i, j: (BR3, BR, BR3, BR, BR, BR2, BR, GOLD, GOLD, BR2, (0.45, 0.2, 0.1))[i], 14)
    for i in range(14):      # studs round the rim
        a = TAU * (i + 0.5) / 14
        k.ball((math.cos(a) * 0.247, math.sin(a) * 0.247, 1.108), 0.016, GOLD, 5, 4)
    for s in (-1, 1):        # its ring handles
        k.tube([(s * (0.27 + 0.055 * math.sin(math.pi * q / 6)), 0, 1.135 - 0.115 * q / 6) for q in range(7)], 0.014, GOLD, 5)
    for i in range(6):       # coals
        a = TAU * i / 6
        k.ball((math.cos(a) * 0.14, math.sin(a) * 0.14, 1.155), (0.06, 0.06, 0.04), (0.40, 0.20, 0.17) if i % 2 else (0.85, 0.32, 0.14), 6, 4)
    iv = lambda t: 0.118 * (1.10 - 0.12 * t)
    ivy(k, (0, 0, 0), iv, 0.14, 0.70, 1.3, rnd, 3.6, 0)
    for i in range(15):
        t = (i + 0.5) / 15
        a = 3.6 + 1.3 * TAU * t + rnd.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0))
        k.leaf(d * 0.128 + Vector((0, 0, 0.14 + 0.56 * t + rnd.uniform(-0.03, 0.03))), d + Vector((0, 0, 0.3)), (rnd.uniform(-0.7, 0.7), 0, rnd.choice((-1, 1))), rnd.uniform(0.038, 0.055), rnd.choice(IVY))
    return [k.object("Post"), flame(M, (0, 0, 1.13), 0.150, 0.40)]


def neon(M):
    """A chunky dark post piped in neon, holding up a little ringed planet."""
    k = Kit(M)
    D, D2 = (0.23, 0.17, 0.40), (0.33, 0.25, 0.55)
    k.lathe((0, 0, 0), [(0.0, 0.19), (0.07, 0.19), (0.10, 0.155), (0.13, 0.085)], lambda i, j: D if i < 2 else D2, 6, TAU / 12)
    k.lathe((0, 0, 0.13), [(0.0, 0.066), (0.98, 0.050)], D, 6, TAU / 12)
    k.tube([(0, 0, 1.08), (0.0, 0, 1.24), (0.07, 0, 1.36), (0.19, 0, 1.40), (0.29, 0, 1.36)], [0.052, 0.050, 0.046, 0.040, 0.026], lambda i, j: D2 if j % 2 else D, 6)
    k.tube([(0.29, 0, 1.36), (0.30, 0, 1.25), (0.30, 0, 1.17)], 0.012, D2, 5)
    k.lathe((0.30, 0, 1.115), [(0.0, 0.075), (0.028, 0.055), (0.060, 0.018)], D2, 8)
    PINK, CYAN, GOLDN = (1.0, 0.42, 0.85), (0.40, 0.92, 1.0), (1.0, 0.86, 0.45)
    trim = Kit(M)
    trim.lathe((0, 0, 0.072), [(0.0, 0.194), (0.022, 0.186)], PINK, 6, TAU / 12)
    for i, z in enumerate((0.40, 0.46, 0.52)):
        trim.lathe((0, 0, z), [(0.0, 0.068), (0.020, 0.068)], (PINK, CYAN, PINK)[i], 6, TAU / 12)
    trim.tube([(0.0, -0.062, 0.62), (0.0, -0.056, 1.06)], 0.012, CYAN, 5)
    P = Vector((0.30, 0, 1.0))
    ax, ay = Vector((0.94, 0, 0.34)), Vector((0.10, 0.95, -0.28))
    ring = Kit(M)
    n = 20
    for i in range(n):       # the planet's ring: a flat band, tilted
        a, b = TAU * i / n, TAU * (i + 1) / n
        at = lambda t, r, h=0.0: P + (ax * math.cos(t) + ay * math.sin(t)) * r + ax.cross(ay) * h
        for h, f in ((0.009, 1), (-0.009, -1)):
            q = [at(a, 0.180, h), at(a, 0.248, h), at(b, 0.248, h), at(b, 0.180, h)]
            ring.poly(q if f > 0 else q[::-1], CYAN, tone=False)
        ring.poly([at(a, 0.248, -0.009), at(b, 0.248, -0.009), at(b, 0.248, 0.009), at(a, 0.248, 0.009)], CYAN, tone=False)
    orb = Kit(M)
    orb.ball(P, 0.142, lambda u: (1.0, 0.80, 0.95) if abs(u.z - 0.25) < 0.2 else mix((0.93, 0.42, 0.86), (1.0, 0.62, 0.90), 0.5 + 0.5 * u.z), 12, 8)
    s = Kit(M)               # a small star sitting on the bend
    c0 = Vector((-0.02, -0.055, 1.33))
    pts = [c0 + Vector((math.sin(TAU * i / 10), 0, math.cos(TAU * i / 10))) * (0.085 if i % 2 == 0 else 0.038) for i in range(10)]
    for i in range(10):
        s.poly([pts[i], c0 + Vector((0, -0.03, 0)), pts[(i + 1) % 10]], GOLDN, tone=False)
        s.poly([pts[(i + 1) % 10], c0 + Vector((0, 0.02, 0)), pts[i]], GOLDN, tone=False)
    return [k.object("Post"), trim.object("Neon_Trim"), ring.object("Neon_Ring"), orb.object("Neon_Orb"), s.object("Neon_Star")]


ALL = {"orchard": orchard, "beach": beach, "frost": frost, "hero": hero, "neon": neon}
