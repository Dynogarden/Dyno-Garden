"""The fruit trees and berry bushes, low poly with a tad more detail, like the
decor (decor_models.py's Kit). Crowns are still even, rounded clouds, nothing
jutting out, but each puff is cut into flat facets and shingled with chunky
leaves; trunks have ridged bark, roots and a proper fork.
Blender's axes: z up, -y toward the camera."""
import math
import random
from mathutils import Matrix, Vector
from decor_models import Kit, mix, lit, TAU

GOLDEN = math.pi * (3 - math.sqrt(5))

TREES = {
    "apple_tree": {"bark": (0.55, 0.37, 0.26), "groove": (0.37, 0.24, 0.19), "pale": (0.70, 0.51, 0.36),
                   "leaf": ((0.62, 0.86, 0.34), (0.34, 0.66, 0.28), (0.13, 0.41, 0.24)),      # sunlit, middle, shaded
                   "center": (0.03, 0, 3.12), "size": (1.58, 1.38, 1.46), "puffs": 28, "puff": 0.52, "squash": 0.95,
                   "leaf_size": (0.25, 0.62), "fork": 1.22, "lean": 0.10, "bands": False, "fruit": 0.09,
                   "bloom": ((1.0, 0.97, 0.95), (0.98, 0.82, 0.86), 7),
                   "spots": [(-0.60, -0.70, 0.42), (0.10, -0.98, 0.02), (0.68, -0.70, 0.34), (-0.70, -0.66, -0.36), (0.56, -0.80, -0.44)]},
    "peach_tree": {"bark": (0.66, 0.45, 0.35), "groove": (0.46, 0.29, 0.25), "pale": (0.82, 0.62, 0.48),
                   "leaf": ((0.76, 0.90, 0.40), (0.48, 0.74, 0.32), (0.20, 0.47, 0.25)),
                   "center": (-0.04, 0, 2.96), "size": (1.72, 1.42, 1.30), "puffs": 28, "puff": 0.53, "squash": 0.95,
                   "leaf_size": (0.32, 0.38), "fork": 0.92, "lean": -0.12, "bands": True, "fruit": 0.09,
                   "bloom": ((1.0, 0.72, 0.80), (0.93, 0.38, 0.52), 15),
                   "spots": [(-0.66, -0.66, 0.30), (0.05, -0.98, 0.10), (0.70, -0.66, 0.36), (-0.42, -0.86, -0.40), (0.72, -0.66, -0.30)]},
}
BUSHES = {
    "blueberry_bush": {"leaf": ((0.52, 0.80, 0.42), (0.24, 0.60, 0.36), (0.08, 0.36, 0.28)), "tips": (0.86, 0.46, 0.36),
                       "stem": (0.52, 0.36, 0.28), "center": (0, 0, 0.74), "size": (1.02, 0.88, 0.74), "puffs": 20, "puff": 0.33, "squash": 0.95,
                       "leaf_size": (0.16, 0.58), "bloom": ((1.0, 0.98, 0.94), (0.96, 0.80, 0.84), 6),
                       "spots": [(-0.55, -0.72, 0.42), (0.10, -0.96, -0.02), (0.72, -0.60, 0.34)]},
    "raspberry_bush": {"leaf": ((0.68, 0.88, 0.38), (0.38, 0.68, 0.30), (0.15, 0.42, 0.24)), "tips": None,
                       "stem": (0.60, 0.42, 0.26), "center": (0, 0, 0.76), "size": (1.03, 0.89, 0.76), "puffs": 18, "puff": 0.37, "squash": 0.92,
                       "leaf_size": (0.21, 0.82), "bloom": ((1.0, 1.0, 0.98), (0.98, 0.82, 0.36), 7),
                       "spots": [(-0.72, -0.62, 0.24), (0.02, -0.92, 0.36), (0.66, -0.72, -0.10)]},
}


def leaf(kit, base, way, up, length, wide, rgb):
    """A chunky folded leaf: a ridge down its middle, a flat underside, so it's
    solid and the ink line runs round it."""
    way, up = Vector(way).normalized(), Vector(up)
    up = (up - way * up.dot(way)).normalized()
    side = way.cross(up) * length * wide * 0.5
    base = Vector(base)
    a, tip = base, base + way * length - up * length * 0.10
    mid = base + way * length * 0.42
    ridge, under = mid + up * length * 0.17, mid - up * length * 0.05
    l, r = mid - side, mid + side
    pale, dark = lit(rgb, 1.10), lit(rgb, 0.90)
    kit.poly([a, r, ridge], pale, tone=False)
    kit.poly([ridge, r, tip], pale, tone=False)
    kit.poly([a, ridge, l], dark, tone=False)
    kit.poly([ridge, tip, l], dark, tone=False)
    kit.poly([a, l, under], lit(rgb, 0.72), tone=False)
    kit.poly([under, l, tip], lit(rgb, 0.72), tone=False)
    kit.poly([a, under, r], lit(rgb, 0.72), tone=False)
    kit.poly([under, tip, r], lit(rgb, 0.72), tone=False)


def shade(leafs, t):
    """The leaf color at t: 0 in the shade … 1 in the sun."""
    t = max(0.0, min(1.0, t))
    return mix(leafs[2], leafs[1], t * 2) if t < 0.5 else mix(leafs[1], leafs[0], t * 2 - 1)


def crown(kit, shingles, spec, rnd):
    """The cloud of leaves. Gives back its puffs: (middle, radius)."""
    c0, size = Vector(spec["center"]), spec["size"]
    n, R, sq = spec["puffs"], spec["puff"], spec["squash"]
    core = [s - R * 0.75 for s in size]
    kit.ball(c0, core, lambda u: shade(spec["leaf"], 0.12), 10, 6)
    puffs = []
    for i in range(n):
        z = 1 - 2 * i / (n - 0.5)   # (the first one right on top, so there's no dip there)
        flat = math.sqrt(max(0.0, 1 - z * z))
        a = i * GOLDEN + 0.6
        d = Vector((math.cos(a) * flat, math.sin(a) * flat, z * (0.84 if z < 0 else 1.0)))
        r = R * rnd.uniform(0.97, 1.03)
        puffs.append((c0 + Vector((d.x * (size[0] - r), d.y * (size[1] - r), d.z * (size[2] - r * sq))), r))

    def sun(p, own):   # how sunlit: its height in the crown, and in its own puff
        high = (p.z - c0.z) / size[2] * 0.5 + 0.5
        return -0.06 + 0.50 * high + 0.54 * own + 0.05 * max(0.0, -(p.y - c0.y) / size[1])
    inside = lambda p, me: any(j != me and ((p - q) * Vector((1, 1, 1))).length < rr * 0.90 for j, (q, rr) in enumerate(puffs))
    for i, (c, r) in enumerate(puffs):
        turn = rnd.uniform(0, TAU)
        segs, rows = 8, 5
        pts = []
        for row in range(rows + 1):
            th = math.pi * row / rows
            ring = []
            for k in range(segs):
                a = turn + TAU * (k + 0.5 * (row % 2)) / segs
                w = 1.0 if row in (0, rows) else rnd.uniform(0.94, 1.05)
                ring.append(c + Vector((math.cos(a) * math.sin(th) * r * w, math.sin(a) * math.sin(th) * r * w, -math.cos(th) * r * sq * (0.86 if row < rows / 2 else 1.0))))
            pts.append(ring)

        def tri(q):
            m = (q[0] + q[1] + q[2]) / 3
            own = (m.z - c.z) / (r * sq) * 0.5 + 0.5
            kit.poly(q, shade(spec["leaf"], sun(m, own) + rnd.uniform(-0.05, 0.05)), tone=False)
        for row in range(rows):   # (rows turned half a step: the facets are triangles, like cut paper)
            for k in range(segs):
                j = (k + 1) % segs
                a0, a1, b0, b1 = pts[row][k], pts[row][j], pts[row + 1][k], pts[row + 1][j]
                if row % 2 == 0:
                    if row > 0:
                        tri([a0, a1, b0])
                    if row < rows - 1:
                        tri([a1, b1, b0])
                    elif row > 0:
                        pass
                else:
                    if row > 0:
                        tri([a0, a1, b1])
                    if row < rows - 1:
                        tri([a0, b1, b0])
    # Leaves lapping over each puff in neat rows, like shingles, all pointing down.
    L, wide = spec["leaf_size"]
    clear = [on_crown(spec, puffs, d)[0] for d in spec["spots"]]   # (none in front of the fruit)
    for i, (c, r) in enumerate(puffs):
        turn = rnd.uniform(0, TAU)
        for el, count, bright in spec.get("rows", ((0.92, 5, 0.22), (0.42, 9, 0.12), (-0.12, 11, 0.04))):
            count = max(3, round(count * r / 0.52 * 0.25 / L * 1.0))
            for k in range(count):
                a = turn + TAU * (k + rnd.uniform(-0.12, 0.12)) / count
                e = el + rnd.uniform(-0.05, 0.05)
                u = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
                p = c + Vector((u.x * r, u.y * r, u.z * r * sq)) * 0.98
                if inside(p + u * 0.05, i) or (p - c0).dot(u) < 0 or any((p - q).length < L * 0.5 + 0.20 for q in clear):
                    continue
                down = (Vector((0, 0, -1)) + u * u.z).normalized()
                side = u.cross(down)
                way = down + u * 0.26 + side * rnd.uniform(-0.16, 0.16)
                size_ = L * rnd.uniform(0.92, 1.08)
                own = (p.z - c.z) / (r * sq) * 0.5 + 0.5
                col = shade(spec["leaf"], sun(p, own) + bright + rnd.uniform(-0.05, 0.07))
                if spec.get("tips") and rnd.random() < 0.09:
                    col = mix(col, spec["tips"], 0.7)
                leaf(shingles, p - down * size_ * 0.45 + u * size_ * 0.07, way, u, size_, wide, col)
            turn += 0.5 * TAU / count
    return puffs


def on_crown(spec, puffs, d):
    """Where a line from the crown's middle toward d comes out of its puffs, and which way that faces."""
    c0 = Vector(spec["center"])
    d = Vector(d)
    d = Vector((d.x * spec["size"][0], d.y * spec["size"][1], d.z * spec["size"][2])).normalized()
    best, face = 0.0, d
    for c, r in puffs:
        o = c0 - c
        b = o.dot(d)
        h = b * b - (o.dot(o) - r * r)
        if h > 0 and -b + math.sqrt(h) > best:
            best = -b + math.sqrt(h)
            face = (c0 + d * best - c).normalized()
    return c0 + d * best, face


def flower(kit, p, n, size, petal, heart, rnd):
    """Five petals, open toward n."""
    p, n = Vector(p), Vector(n).normalized()
    s = n.cross(Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))).normalized()
    t = n.cross(s)
    turn = rnd.uniform(0, TAU)
    for k in range(5):
        a = turn + TAU * k / 5
        out = s * math.cos(a) + t * math.sin(a)
        side = n.cross(out)
        root, tip = p + n * 0.02, p + out * size + n * size * 0.30
        w = side * size * 0.40
        mid = p + out * size * 0.62 + n * size * 0.22
        kit.poly([root, mid - w, tip, mid + w], [mix(petal, heart, 0.45), petal, petal, petal], both=True, tone=False)
    kit.ball(p + n * size * 0.16, size * 0.20, heart, 6, 4)


def trunk(kit, shingles, spec, rnd):
    """Ridged bark on a sturdy trunk with roots, forking into branches that go up into the crown."""
    f, lean, H = spec["bark"], spec["lean"], spec["fork"]
    sides = 14
    at = lambda z: Vector((lean * math.sin(z / H * 2.2) * 0.8, 0, z))
    prof = [(-0.06, 0.52), (0.05, 0.45), (0.20, 0.36), (0.45, 0.305), (H * 0.62, 0.275), (H * 0.84, 0.275), (H + 0.02, 0.25), (H + 0.20, 0.12)]
    rings, cols = [], []
    for i, (z, r) in enumerate(prof):
        ring, row = [], []
        foot = max(0.0, 1 - z / 0.42)
        for k in range(sides):
            a = TAU * k / sides + 0.10 * math.sin(z * 3)
            ridge = 1.05 if k % 2 == 0 else 0.90
            root = 1 + 0.34 * foot * max(0.0, math.cos(a * 5 + 0.7))   # (five roots)
            ring.append(at(z) + Vector((math.cos(a), math.sin(a), 0)) * r * ridge * root)
            c = f if k % 2 == 0 else spec["groove"]
            row.append(mix(lit(c, 0.80), c, min(1.0, z / 0.5 + 0.25)))
        rings.append(ring)
        cols.append(row)
    kit.rings(rings, lambda i, k: cols[i][k], (False, True))
    if spec["bands"]:   # a peach tree's bark: pale rings, broken here and there
        for z, a0 in ((0.34, 3.7), (0.56, 4.7), (0.74, 4.0), (0.80, 5.4)):
            for k in range(4):
                a, b = a0 + k * 0.26, a0 + (k + 1) * 0.26
                r = 0.315 if z > 0.5 else 0.34
                h = 0.020 + 0.012 * math.sin(math.pi * (k + 0.5) / 4)
                q = lambda t, dz: at(z) + Vector((math.cos(t) * r, math.sin(t) * r, dz))
                shingles.poly([q(a, -h), q(b, -h), q(b, h), q(a, h)], spec["pale"], both=True)
    else:               # an apple tree's: a knot hole, with a lip round it
        c = at(0.66) + Vector((0.07, -0.275, 0))
        ring = lambda r, y: [c + Vector((math.cos(TAU * k / 9) * r * 0.82, y, math.sin(TAU * k / 9) * r * 1.12)) for k in range(9)]
        kit.rings([ring(0.135, 0.06), ring(0.135, -0.035), ring(0.085, -0.055), ring(0.075, 0.0)], lambda i, k: [f, spec["pale"], spec["pale"], (0.20, 0.13, 0.13)][i], (False, True))
    top = at(H)
    c0, size = Vector(spec["center"]), spec["size"]
    ends = [(-0.62, -0.18, -0.30), (0.62, -0.10, -0.24), (0.05, 0.50, -0.20), (0.02, -0.42, -0.10)]
    for k, e in enumerate(ends):
        end = c0 + Vector((e[0] * size[0], e[1] * size[1], e[2] * size[2]))
        mid = top.lerp(end, 0.5) + Vector((e[0] * 0.22, e[1] * 0.22, -0.10))
        kit.tube([top - Vector((0, 0, 0.16)), top.lerp(mid, 0.55), mid, end], [0.20, 0.165, 0.125, 0.07],
                 lambda i, j: f if j % 2 == 0 else mix(f, spec["groove"], 0.6), 8)
    # A twig with its own two leaves, lower down.
    s = 1 if lean > 0 else -1
    p = at(H * 0.80) + Vector((-s * 0.22, -0.10, 0))
    tip = p + Vector((-s * 0.30, -0.10, 0.20))
    kit.tube([p, p.lerp(tip, 0.6) + Vector((0, 0, -0.03)), tip], [0.05, 0.036, 0.022], f, 6)
    for w in ((-s * 0.8, -0.3, 0.7), (-s * 1.0, -0.2, -0.1)):
        leaf(shingles, tip - Vector(w) * 0.03, w, (0, -0.6, 1), 0.24, spec["leaf_size"][1] * 1.1, shade(spec["leaf"], 0.8))


def foot(kit, spec, rnd, r):
    """Some greenery round the foot."""
    for i in range(9):
        a = 3.5 + i * 0.42 + rnd.uniform(-0.1, 0.1) if i < 6 else rnd.uniform(0, 2.6)
        out = Vector((math.cos(a), math.sin(a), 0))
        leaf(kit, out * r * rnd.uniform(0.92, 1.05), out * 0.8 + Vector((0, 0, rnd.uniform(0.5, 0.9))), Vector((0, 0, 1)) - out * 0.3,
             rnd.uniform(0.16, 0.24), 0.5, shade(spec["leaf"], rnd.uniform(0.45, 0.8)))


def soften(o, puffs, squash):
    """How much each spot faces up, going by the round puff under it and not its
    own little facet, kept in the color's alpha (0 down … 0.98 up): snow lies on
    the clumps in soft caps that way (toon.gdshader), not on every other facet."""
    col = o.data.color_attributes["Col"].data
    for loop in o.data.loops:
        v = o.data.vertices[loop.vertex_index].co
        c, r = min(puffs, key=lambda q: abs((v - q[0]).length / q[1] - 1.0))
        d = v - c
        up = Vector((d.x, d.y, d.z / squash)).normalized().z
        i = loop.vertex_index if len(col) == len(o.data.vertices) else loop.index
        rgb = col[i].color
        col[i].color = (rgb[0], rgb[1], rgb[2], 0.49 + 0.49 * up)


def finish(M, spec, puffs, root, blooms):
    """The flowers (no ink line round those) and where the fruit hang."""
    rnd = random.Random(5)
    petal, heart, count = spec["bloom"]
    taken = [Vector(s).normalized() for s in spec["spots"]]
    made, i = 0, 0
    while made < count and i < 300:
        z = 0.92 - 1.35 * ((i * 0.618) % 1)
        a = i * GOLDEN + 0.4
        i += 1
        d = Vector((math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z))
        if any((d - t).length < 0.42 for t in taken):
            continue
        taken.append(d)
        p, n = on_crown(spec, puffs, d)
        big = spec["leaf_size"][0] * 0.56
        flower(blooms, p + n * 0.02, n, big, petal, heart, rnd)
        made += 1
    for k, s in enumerate(spec["spots"]):
        p, n = on_crown(spec, puffs, s)
        room = spec.get("fruit", 0.05)
        for _ in range(20):   # (out from between the puffs, till it's no deeper in one than that)
            if all((p - c).length > r + room for c, r in puffs):
                break
            p += n * 0.02
        M["parent_keep"](M["empty"]("Spot_%02d" % k, p), root)


def tree(M, name, seed):
    spec, rnd = TREES[name], random.Random(seed)
    root = M["empty"]("Tree", (0, 0, 0))
    wood, leaves, blooms = Kit(M), Kit(M), Kit(M)
    shingles = Kit(M)
    trunk(wood, shingles, spec, rnd)
    foot(shingles, spec, rnd, 0.52)
    puffs = crown(leaves, shingles, spec, rnd)
    finish(M, spec, puffs, root, blooms)
    crowned = [leaves.object("Canopy"), shingles.object("Shingles")]
    for o in crowned:
        soften(o, puffs, spec["squash"])
    for o in crowned + [wood.object("Trunk"), blooms.object("Plain_Blossom")]:
        M["parent_keep"](o, root)
    return root


def bush(M, name, seed):
    spec, rnd = BUSHES[name], random.Random(seed)
    root = M["empty"]("Bush", (0, 0, 0))
    leaves, blooms = Kit(M), Kit(M)
    size = spec["size"]
    for i in range(8):   # woody stems, coming up out of one spot and spreading
        a = TAU * i / 8 + rnd.uniform(-0.2, 0.2)
        out = Vector((math.cos(a) * size[0], math.sin(a) * size[1], 0))
        leaves.tube([out * 0.26 + Vector((0, 0, -0.05)), out * 0.40 + Vector((0, 0, 0.18)), out * 0.52 + Vector((0, 0, 0.52))], [0.050, 0.042, 0.030],
                    lambda k, j: spec["stem"] if j % 2 else lit(spec["stem"], 0.82), 6)
    shingles = Kit(M)
    puffs = crown(leaves, shingles, spec, rnd)
    finish(M, spec, puffs, root, blooms)
    crowned = [leaves.object("Leaves"), shingles.object("Shingles")]
    for o in crowned:
        soften(o, puffs, spec["squash"])
    for o in crowned + [blooms.object("Plain_Blossom")]:
        M["parent_keep"](o, root)
    return root
