"""Builds the dragonfruit and the dragon parts they grow, sculpted onto each
dino (run after make_models.py changes a dino's body). With Blender:

    blender -b --factory-startup --python godot/tools/make_dragons.py
    (-- --only=blob,moon does just these: dinos, looks, "fruit")

then `godot --headless --path godot --import`. Three looks (Tune.DRAGON):
  pitaya  pink fruit: bat wings, swept horns, leafy spines and cheek fins
          like the fruit's own flaps, a tiny dragonfruit for a tail ball
  golden  yellow fruit: antlers, whiskers, a cloud mane, flame wings and tail
  moon    violet fruit: curled ram horns, starry night wings, crystals, a crescent tail
One models/dragon_<look>_<model>.glb per dino, loaded only by dinos that have
that look (scripts/dragon.gd). Part names: Dg… sit on the body and carry its
shape keys (sleepy curl, head swing, a baby's leanings), WingL/R_dragon hang at
the shoulder, Tail… ride on the tail. Uses make_models.py's helpers."""
import os, math, random, sys
TOOL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_models.py")
src = open(TOOL, encoding="utf-8").read().rstrip()
assert src.endswith("main()")
__file__ = TOOL
exec(compile(src[:-len("main()")], TOOL, "exec"))   # (all of it but its last line, which builds everything)

PINK, DEEP, LIME, GREEN = (0.96, 0.27, 0.52), (0.80, 0.13, 0.42), (0.90, 0.88, 0.36), (0.38, 0.72, 0.30)
CREAM = (1.0, 0.95, 0.84)
GOLD, AMBER, FLAME = (1.0, 0.83, 0.27), (1.0, 0.62, 0.18), (0.95, 0.36, 0.22)
NIGHT, VIOLET, LILAC, STAR = (0.20, 0.19, 0.48), (0.50, 0.33, 0.80), (0.82, 0.74, 0.98), (1.0, 0.92, 0.55)
FLAPS = {"pitaya": (DEEP, PINK, LIME, GREEN), "golden": (AMBER, GOLD, (0.98, 0.93, 0.5), (0.62, 0.78, 0.32)),
         "moon": (NIGHT, VIOLET, LILAC, STAR)}


_ray = surface_point


def surface_point(target, origin, toward):
    hit, n = _ray(target, origin, Vector(toward) + Vector((0.0007, 0.0013, 0.0011)))   # (a ray exactly along an axis can miss)
    if hit is None:   # the ray slipped past: the nearest skin to where it aimed
        tree = BVHTree.FromObject(target, bpy.context.evaluated_depsgraph_get())
        inv = target.matrix_world.inverted()
        hit, n, _i, _d = tree.find_nearest(inv @ Vector(toward))
        hit = target.matrix_world @ hit
        print("nearest used", tuple(round(c, 2) for c in origin), "->", tuple(round(c, 2) for c in hit))
    return hit, n


def mix(cols, t):
    t = max(0.0, min(1.0, t)) * (len(cols) - 1)
    i = min(int(t), len(cols) - 2)
    f = t - i
    return tuple(a + (b - a) * f for a, b in zip(cols[i], cols[i + 1])) + (1.0,)


def new_bm():
    bm = bmesh.new()
    return bm, bm.verts.layers.float_color.new("Col")


def leaf(bm, col, root, d, face, L, W, T, curl, cols, point=1.0):
    """A soft pointed flap from root along d, broad side toward `face`, its
    tip curling toward `face`; colored from root to tip."""
    d = Vector(d).normalized()
    f = Vector(face)
    f = (f - d * f.dot(d)).normalized()
    side = d.cross(f)
    res = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=1.0)
    for v in res["verts"]:
        z, y, x = v.co
        t = (x + 1) * 0.5
        w = (math.sin(math.pi * min(0.999, max(0.0, t ** 0.62))) ** 0.8) * (1 - 0.25 * t * point) + 0.02
        v.co = Vector(root) + d * (L * t) + side * (y * W * w / max(0.15, math.sqrt(max(1e-4, 1 - x * x))) if abs(x) < 0.995 else 0.0) \
            + f * (z * T + curl * L * t * t)
        v[col] = mix(cols, t ** 1.15)


def done(name, bm, loc, parent):
    loc = Vector(loc)
    for v in bm.verts:
        v.co -= loc
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm, location=loc)
    o.data.color_attributes.active_color = o.data.color_attributes["Col"]
    o.data.color_attributes.render_color_index = 0
    material(o, "Fruit")
    parent_keep(o, parent)
    return o


def sweep(bm, pts, sides=12):
    """A smooth round tube through (point, radius) pairs, with rounded ends."""
    P = [Vector(p) for p, _ in pts]
    R = [r for _, r in pts]
    path = []
    for i in range(len(P) - 1):
        p0, p1, p2, p3 = P[max(0, i - 1)], P[i], P[i + 1], P[min(len(P) - 1, i + 2)]
        for j in range(5):
            t = j / 5
            path.append((0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3),
                         R[i] + (R[i + 1] - R[i]) * t))
    path.append((P[-1], R[-1]))
    d0, d1 = (path[1][0] - path[0][0]).normalized(), (path[-1][0] - path[-2][0]).normalized()
    cap = lambda c, r, d: [(c + d * r * math.sin(q), r * math.cos(q)) for q in (0.5, 1.0, 1.4)]
    path = cap(path[0][0], path[0][1], -d0)[::-1] + path + cap(path[-1][0], path[-1][1], d1)
    side = None
    rings = []
    for i, (c, r) in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)][0] - path[max(0, i - 1)][0]).normalized()
        if side is None:
            side = d.orthogonal().normalized()
        side = (side - d * side.dot(d)).normalized()
        e = d.cross(side)
        rings.append([bm.verts.new(c + (side * math.cos(k * math.tau / sides) + e * math.sin(k * math.tau / sides)) * r) for k in range(sides)])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def tubes(name, paths, color, parent, loc=None, mat="Fruit"):
    bm = bmesh.new()
    for pts in paths:
        sweep(bm, pts)
    loc = Vector(loc if loc is not None else paths[0][0][0])
    for v in bm.verts:
        v.co -= loc
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm, location=loc)
    bpy.context.view_layer.update()
    paint(o, color if callable(color) else solid(color))
    material(o, mat)
    parent_keep(o, parent)
    return o


def tube(name, pts, color, parent):
    return tubes(name, [pts], color, parent)


# ---- The fruit ----

FRUIT_SIZE = 0.44   # (sculpted big, saved as big as the other fruit)


def fruit(look):
    half = False
    clear_scene()
    root = empty("Fruit", (0, 0, 0))
    cols = FLAPS[look]
    rind = {"pitaya": PINK, "golden": GOLD, "moon": VIOLET}[look]
    flesh = {"pitaya": (1.0, 0.98, 0.96), "golden": (1.0, 0.99, 0.93), "moon": (0.88, 0.30, 0.66)}[look]
    seeds = {"pitaya": (0.13, 0.11, 0.15), "golden": (0.13, 0.11, 0.15), "moon": STAR}[look]
    a, h = 0.30, 0.38       # half width, half height
    bm, col = new_bm()
    bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=18, radius=1.0)
    for v in bm.verts:
        z = v.co.z
        fat = 1.0 + 0.05 * -z
        v.co = Vector((v.co.x * a * fat, v.co.y * a * fat, z * h))
        v[col] = mix((tuple(c * 0.86 for c in rind), rind, tuple(min(1, c * 1.08 + 0.03) for c in rind)), (z + 1) / 2)
    if half:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, 0), plane_no=(0, -1, 0), clear_outer=True)
        edge = [e for e in bm.edges if e.is_boundary]
        bmesh.ops.holes_fill(bm, edges=edge)
    done("Rind", bm, (0, 0, 0), root)
    # Flaps spiral up the fruit, longer toward the top, tips curling out.
    bm, col = new_bm()
    n = 19
    for i in range(n):
        zc = -0.72 + 1.5 * i / (n - 1)
        th = i * 2.39996 + 0.5
        rr = math.sqrt(max(0.0, 1 - min(0.98, abs(zc)) ** 2))
        p = Vector((math.cos(th) * rr * a, math.sin(th) * rr * a, zc * h)) * 0.95
        if half and p.y < 0.05:
            continue
        out = Vector((math.cos(th), math.sin(th), 0.0))
        d = out * (0.62 - 0.25 * max(0, zc)) + Vector((0, 0, 0.85))
        leaf(bm, col, p, d, out, 0.20 + 0.10 * (zc + 0.72), 0.095, 0.020, 0.42, cols)
    for i in range(6):      # the crown
        th = i * math.tau / 6 + 0.3
        out = Vector((math.cos(th), math.sin(th), 0.0))
        if half and out.y < -0.1:
            continue
        leaf(bm, col, Vector((0, 0.03 if half else 0, h * 0.86)) + out * 0.05, out * 0.42 + Vector((0, 0, 0.9)), out, 0.34, 0.08, 0.02, 0.35, cols)
    done("Flaps", bm, (0, 0, 0), root)
    if half:
        bm, col = new_bm()
        bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=20, radius=1.0)
        for v in bm.verts:
            v.co = Vector((v.co.x * a * 0.90, v.co.y * 0.028 - 0.004, v.co.z * h * 0.915))
            v[col] = flesh + (1.0,)
        done("Flesh", bm, (0, 0, 0), root)
        bm, col = new_bm()
        rnd = random.Random(4)
        spots = []
        while len(spots) < 62:
            x, z = rnd.uniform(-1, 1), rnd.uniform(-1, 1)
            if x * x + z * z < 0.70 and all((x - q[0]) ** 2 + (z - q[1]) ** 2 > 0.021 for q in spots):
                spots.append((x, z))
        for x, z in spots:
            k = math.sqrt(1 - x * x - z * z)
            r = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=1.0)
            tilt = rnd.uniform(-1, 1)
            for v in r["verts"]:
                q = Vector((v.co.x * 0.009, v.co.y * 0.007, v.co.z * 0.014))
                q.rotate(Euler((0, tilt, 0)))
                v.co = q + Vector((x * a * 0.9, -0.004 - 0.028 * k, z * h * 0.915))
                v[col] = seeds + (1.0,)
        done("PlainSeeds", bm, (0, 0, 0), root)
    for o in list(root.children):
        o.data.transform(Matrix.Scale(FRUIT_SIZE, 4))
    export(root, "fruit_dragon_%s.glb" % look)


# ---- Dragon parts, sculpted onto a dino ----

def bat_wing(side, spec, body, root_obj, look, k):
    s = 1 if side == "R" else -1
    sy, sz = spec["shoulder"]
    hit, normal = surface_point(body, (s * 0.9, sy, sz), (0, sy, sz))
    root = hit - normal * 0.03
    ux, uy, uz = spec.get("dragon_up", (0.62, 0.04, 0.80))
    u = Vector((s * ux, uy, uz)).normalized()
    back = Vector((s * 0.62, 1.0, 0.05))
    b = (back - u * back.dot(u)).normalized()
    n = u.cross(b).normalized()
    at = lambda p, q, w=0.0: root + (u * p + b * q) * k + n * w * k
    S, E, W = (0.0, 0.0), (0.34, -0.07), (0.70, 0.02)
    tips = [(0.98, 0.40), (0.70, 0.76), (0.32, 0.80)]
    end = (-0.02, 0.40)
    line = []       # the outline: along the arm, then scallop by scallop
    def curve(a, c, d, steps, scallop):
        for i in range(steps):
            t = i / steps
            line.append((tuple((1 - t) ** 2 * a[j] + 2 * t * (1 - t) * c[j] + t * t * d[j] for j in (0, 1)), scallop))
    curve(S, (0.15, -0.09), E, 12, 0)
    curve(E, (0.54, -0.07), W, 12, 0)
    curve(W, (0.95, 0.12), tips[0], 16, 0)
    stops = tips + [end]
    for a, d in zip(stops, stops[1:]):
        mid = ((a[0] + d[0]) / 2, (a[1] + d[1]) / 2)
        c = tuple(m + (w - m) * 0.42 for m, w in zip(mid, (0.42, 0.10)))
        curve(a, c, d, 22, 1)
    curve(end, (-0.06, 0.2), S, 12, 0)
    c0 = (0.42, 0.26)
    bm, col = new_bm()
    rings, N = 6, len(line)
    inner = {"pitaya": (DEEP, PINK, PINK, LIME), "moon": (NIGHT, NIGHT, VIOLET, LILAC)}[look]
    def row(sign):
        rows = []
        for r in range(1, rings + 1):
            f = r / rings
            vs = []
            for (p, scallop) in line:
                x, y = c0[0] + (p[0] - c0[0]) * f, c0[1] + (p[1] - c0[1]) * f
                bow = -0.16 * y * y
                v = bm.verts.new(at(x, y, bow + sign * 0.020 * math.sqrt(max(0.0, 1 - f ** 4))))
                edge = min(1.0, max(0.0, y / 0.80))
                v[col] = mix(inner, edge ** 1.1)
                vs.append(v)
            rows.append(vs)
        return rows
    top, bot = row(1), row(-1)
    for rows in (top, bot):
        cv = bm.verts.new(at(c0[0], c0[1], -0.16 * c0[1] ** 2 + (0.02 if rows is top else -0.02)))
        cv[col] = mix(inner, c0[1] / 0.8)
        for i in range(N):
            j = (i + 1) % N
            bm.faces.new((cv, rows[0][i], rows[0][j]))
            for r in range(rings - 1):
                bm.faces.new((rows[r][i], rows[r + 1][i], rows[r + 1][j], rows[r][j]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    wing = empty("Wing%s_dragon" % side, root, root_obj)
    wing.matrix_parent_inverse.identity()
    bpy.context.view_layer.update()
    done("WingSkin", bm, root, wing)
    bow = lambda y: -0.16 * y * y
    m = [((S, 0.052), (E, 0.050), (W, 0.046))] + [((W, 0.036), (((W[0] + t[0]) / 2 + 0.02, (W[1] + t[1]) / 2 - 0.02), 0.026), (t, 0.013)) for t in tips]
    tubes("WingBones", [[(at(p[0], p[1], bow(p[1]) + 0.004), r * k * 1.05) for p, r in pts] for pts in m],
          (0, 0, 0), wing, root, "Skin")
    claw = at(W[0], W[1])
    tube("WingClaw", [(claw, 0.036 * k), (claw + (u * 0.10 - b * 0.03) * k, 0.026 * k), (claw + (u * 0.17 + b * 0.0) * k, 0.010 * k)], CREAM if look == "pitaya" else STAR, wing)
    if look == "moon":   # little stars across the membrane, both sides
        bm, col = new_bm()
        for (p, q, r) in ((0.60, 0.22, 0.034), (0.76, 0.34, 0.022), (0.46, 0.40, 0.026), (0.30, 0.24, 0.022), (0.60, 0.50, 0.020), (0.24, 0.48, 0.028), (0.40, 0.12, 0.016)):
            for sg in (1, -1):
                c = at(p, q, bow(q))
                mid = [bm.verts.new(c + n * sg * 0.034 * k), bm.verts.new(c + n * sg * 0.004)]
                ring = []
                for i in range(8):
                    rr = r * (1.35 if i % 2 == 0 else 0.5)
                    an = i * math.tau / 8
                    ring.append(bm.verts.new(c + (u * math.cos(an) + b * math.sin(an)) * rr * k + n * sg * 0.030 * k))
                for i in range(8):
                    for q0 in mid:
                        bm.faces.new((q0, ring[i], ring[(i + 1) % 8]))
        for v in bm.verts:
            v[col] = STAR + (1.0,)
        done("WingStars", bm, root, wing)


def flame_wing(side, spec, body, root_obj, k):
    s = 1 if side == "R" else -1
    sy, sz = spec["shoulder"]
    hit, normal = surface_point(body, (s * 0.9, sy, sz), (0, sy, sz))
    root = hit - normal * 0.04
    ux, uy, uz = spec.get("dragon_up", (0.55, 0.10, 0.83))
    u = Vector((s * ux, uy, uz)).normalized()
    b = Vector((s * 0.45, 1.0, 0.05))
    b = (b - u * b.dot(u)).normalized()
    n = u.cross(b).normalized()
    wing = empty("Wing%s_dragon" % side, root, root_obj)
    wing.matrix_parent_inverse.identity()
    bpy.context.view_layer.update()
    bm, col = new_bm()
    for a, L, W in ((0.0, 0.62, 0.12), (0.42, 0.70, 0.13), (0.86, 0.60, 0.12), (1.30, 0.44, 0.10)):
        d = u * math.cos(a) + b * math.sin(a)
        leaf(bm, col, root, d, n, L * k, W * k, 0.042 * k, 0.0, (FLAME, AMBER, GOLD, (1.0, 0.95, 0.62)))
        # (each tongue's tip sweeps back like a flame)
    bend = b * 0.22 * k
    for v in bm.verts:
        t = min(1.0, (v.co - root).length / (0.7 * k))
        v.co += bend * t * t + u * 0.05 * k * math.sin(t * 5.0) * t
    done("WingFlames", bm, root, wing)


def head_top(body, x, y, hz):
    return surface_point(body, (x, y, hz + 0.9), (x, y, hz))


def dragon(species, look):
    clear_scene()
    keep = globals()["export"]
    globals()["export"] = lambda *a: None   # (just the parts to sculpt onto)
    build_dino(species)
    globals()["export"] = keep
    body = bpy.data.objects["Body"]
    print("keys on:", [(k.name, k.value) for k in body.data.shape_keys.key_blocks if k.value])
    for kb in body.data.shape_keys.key_blocks:   # (measure the dino standing still)
        kb.value = 0.0
    tail = bpy.data.objects["Tail"]
    ball_o = bpy.data.objects["TailBall"]
    spec = SPECS.get(species, BABY)
    if species == "triceratops":   # (wings out from under its frill)
        spec = dict(BABY, dragon_up=(0.66, 0.50, 0.56), **{"shoulder": TRIKE["wings"]["shoulder"]})
    hc = Vector(spec["head"]) if "head" in spec else Vector((0, -0.42, 1.05))
    bpy.context.view_layer.update()
    ball_at = ball_o.matrix_world.translation.copy()
    root = empty("Dragon", (0, 0, 0))
    troot = empty("OnTail", (0, 0, 0), root)
    k = 0.80 * (0.9 if species == "swim_dino" else 1.0)
    size = small = 0.78 if species == "swim_dino" else 1.0
    trike = species == "triceratops"

    # Horns: on the brow for the triceratops (it swaps its own), else on
    # the back corners of the head.
    for s, grown in ((-1, True), (1, True), (-1, False), (1, False)):   # full horns, and little buds
        name = "DgHorn" if grown else "DgBud"
        small = size if grown else size * (0.72 if trike else 0.5)
        hx, hy = (0.15, -0.63) if trike else (0.165 * size, hc.y + 0.06)
        p, nn = head_top(body, s * hx, hy, hc.z)
        p = p - nn * 0.04 * small
        if look == "pitaya":
            c = [((0, 0, 0), .066), ((.03, .05, .09), .060), ((.065, .14, .17), .049), ((.08, .25, .23), .034), ((.07, .34, .31), .014)]
            if trike:
                c = [((0, 0, 0), .070), ((.02, -.05, .11), .062), ((.04, -.06, .24), .047), ((.05, -.01, .36), .030), ((.04, .05, .44), .013)]
            pts = [(p + Vector((s * q[0], q[1], q[2])) * small, r * small) for q, r in c]
            zt = pts[-1][0].z
            tube(name, pts, lambda w, n, z0=p.z, z1=zt: mix((CREAM, CREAM, (1.0, 0.72, 0.72), PINK), (w.z - z0) / (z1 - z0)), root)
        elif look == "golden":
            c = [((0, 0, 0), .044), ((.05, .04, .13), .038), ((.12, .08, .25), .032), ((.13, .14, .38), .021), ((.10, .17, .45), .017)]
            pts = [(p + Vector((s * q[0], q[1], q[2])) * small, r * small) for q, r in c]
            paths = [pts]
            q = lambda v: p + Vector((s * v[0], v[1], v[2])) * small
            for a, tip in (((.05, .04, .13), (.02, -.09, .22)), ((.12, .08, .25), (.24, .06, .33))):
                paths.append([(q(a), .030 * small), (q(((a[0] + tip[0]) / 2, (a[1] + tip[1]) / 2 - .01, (a[2] + tip[2]) / 2 - .01)), .027 * small), (q(tip), .017 * small)])
            tubes(name, paths, lambda w, n, z0=p.z: mix((AMBER, GOLD, (1.0, 0.93, 0.6)), (w.z - z0) / (0.45 * small)), root, p)
        else:   # a ram's curl: back, down and round to the front beside the cheek
            pts = []
            for i in range(15):
                t = i / 14
                an = 1.35 - t * 4.6
                rr = (0.165 - 0.080 * t) * small
                cen = p + Vector((s * (0.05 + 0.25 * t), 0.10, -0.10)) * small
                if trike:   # on the brow, curling outward in front of the frill, like a bighorn sheep
                    an = math.pi * (1.05 - 1.75 * t)
                    rr *= 0.85
                    cen = p + Vector((s * 0.15, -0.05 - 0.04 * t, 0.13)) * small   # (high enough to keep its eyes clear)
                    pts.append((cen + Vector((s * math.cos(an) * rr, 0, math.sin(an) * rr)), (0.066 - 0.042 * t) * small))
                    continue
                pts.append((cen + Vector((0, math.cos(an) * rr, math.sin(an) * rr)), (0.062 - 0.042 * t) * small))
            pts.insert(0, (p - Vector((s * 0.03, 0, 0.02)), 0.062 * small))
            o = tube(name, pts, LILAC, root)
            path = [q[0] for q in pts]
            def ringed(w, n):
                i = min(range(len(path)), key=lambda j: (path[j] - w).length)
                return (LILAC if i % 3 else VIOLET) + (1.0,) if i < 13 else STAR + (1.0,)
            o.data.color_attributes.remove(o.data.color_attributes["Col"])
            paint(o, ringed)

    small = size

    # Wings.
    for side in ("L", "R"):
        if look == "golden":
            flame_wing(side, spec, body, root, k * 1.05)
        else:
            bat_wing(side, spec, body, root, look, k)

    # Cheek fins: the fruit's flaps fanned out behind the cheeks.
    if look == "pitaya" and not trike:
        for s in (-1, 1):
            p, nn = surface_point(body, (s * 1.0, hc.y + 0.16 * small, hc.z - 0.07), (0, hc.y + 0.16 * small, hc.z - 0.07))
            bm, col = new_bm()
            for up, L in ((0.75, 0.20), (0.15, 0.235), (-0.45, 0.17)):
                leaf(bm, col, p - nn * 0.03, (s * 0.85, 0.75, up), (0, -1, 0.1), L * small, 0.062 * small, 0.017, -0.12, FLAPS[look])
            done("DgFin", bm, p, root)

    # Down the back.
    ys = [hc.y + 0.20 + i * 0.125 for i in range(8)]
    bm, col = new_bm()
    crystals = []
    for i, y in enumerate(y for y in ys if y < spec["tail_base"][1] - 0.02):
        if trike and y < -0.14:
            continue
        p, nn = surface_point(body, (0, y, 2.4), (0, y, 0.3))
        if p is None:
            continue
        grow = 1.0 - 0.05 * i
        if look == "pitaya":
            leaf(bm, col, p - nn * 0.03, nn * 0.75 + Vector((0, 0.75, 0.1)), (1, 0, 0), 0.23 * grow, 0.085 * grow, 0.022, 0.0, FLAPS[look])
        elif look == "moon":
            crystals.append((p - nn * 0.03, (nn + Vector((0, 0.45, 0))).normalized(), 0.18 * grow, 0.050 * grow))
        else:
            crystals.append((p, nn, 0.0, 0.0))
    if look == "pitaya":
        base, tip, bend = Vector(spec["tail_base"]), Vector(spec["tail_tip"]), Vector(spec.get("tail_bend", (0, 0, 0)))
        done("DgSpines", bm, (0, 0, 0.5), root)
        bm, col = new_bm()
        for t in (0.30, 0.58):
            q = base.lerp(tip, t) + bend * math.sin(math.pi * t)
            p, nn = surface_point(tail, q + Vector((0, -0.25, 0.5)), q)
            if p:
                leaf(bm, col, p - nn * 0.02, nn * 0.6 + (tip - base).normalized() * 0.6, (1, 0, 0), 0.15, 0.055, 0.017, 0.0, FLAPS[look])
        done("TailSpines", bm, base, troot)
    elif look == "moon":
        for v in bm.verts[:]:
            bm.verts.remove(v)
        for p, d, L, r in crystals:
            a, e1, e2 = perp_basis(d)
            rows = [[bm.verts.new(p + a * h * L + (e1 * math.cos(i * math.tau / 6) + e2 * math.sin(i * math.tau / 6)) * r * w) for i in range(6)] for h, w in ((0, .9), (.55, 1.0), (1.0, 0.08))]
            for r0, r1 in zip(rows, rows[1:]):
                for i in range(6):
                    bm.faces.new((r0[i], r0[(i + 1) % 6], r1[(i + 1) % 6], r1[i]))
            bm.faces.new(rows[-1])
            bm.faces.new(rows[0][::-1])
            for rw, c in zip(rows, (VIOLET, LILAC, (0.97, 0.94, 1.0))):
                for v in rw:
                    v[col] = c + (1.0,)
        done("DgCrystals", bm, (0, 0, 0.5), root)
    else:
        bm.free()
        m = meta_object("DgMane", location=(0, 0, 0.8), resolution=0.028)
        for i, (p, nn, _a, _b) in enumerate([c for c in crystals if not trike or (c[0].y > 0.02 and c[0].z < 0.95)][:4]):   # (behind the triceratops's frill)
            r = 0.105 - 0.013 * i
            q = p + nn * 0.02 - Vector((0, 0, 0.8))
            ball(m, tuple(q), r, 2.6)
            for s in (-1, 1):
                ball(m, tuple(q + Vector((s * r * 1.05, 0.02, -r * 0.35))), r * 0.82, 2.6)
        mane = to_mesh(m)
        bpy.context.view_layer.update()
        paint(mane, lambda w, n: mix((GOLD, (1.0, 0.93, 0.66), (1.0, 0.98, 0.90)), 0.5 + 0.5 * n.z))
        material(mane, "Fruit")
        parent_keep(mane, root)
        # Whiskers: long, curling out from the snout.
        for s in (-1, 1):
            zz = hc.z - 0.13 * small
            y0 = -0.60 if species != "swim_dino" else hc.y - 0.14
            p, nn = surface_point(body, (s * 0.9, y0 - 0.12, zz), (0, y0 - 0.12, zz))
            c = [((0, 0, 0), .020), ((.09, -.04, .035), .018), ((.18, -.02, .015), .016), ((.26, .05, -.06), .014), ((.33, .13, -.07), .012), ((.39, .18, -.01), .009)]
            tube("DgWhisker", [(p + Vector((s * q[0], q[1], q[2])) * small, r * small) for q, r in c], GOLD, root)

    # The tail ball: a tiny dragonfruit, a flame, or a crescent moon.
    d = (Vector(spec["tail_tip"]) - Vector(spec["tail_base"])).normalized()
    if look == "pitaya":
        bm, col = new_bm()
        bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=18, radius=1.0)
        rot = Vector((0, 0, 1)).rotation_difference(d)
        for v in bm.verts:
            v[col] = PINK + (1.0,)
            v.co = ball_at + rot @ Vector((v.co.x * 0.112, v.co.y * 0.112, v.co.z * 0.132))
        for i in range(9):
            zc = -0.5 + 1.25 * i / 8
            th = i * 2.39996
            rr = math.sqrt(1 - zc * zc)
            o = rot @ Vector((math.cos(th), math.sin(th), 0))
            leaf(bm, col, ball_at + o * rr * 0.105 + d * zc * 0.12, o * 0.6 + d, o, 0.10 + 0.03 * i / 8, 0.040, 0.011, 0.4, FLAPS[look])
        done("TailTip", bm, ball_at, troot)
    elif look == "golden":
        bm, col = new_bm()
        sd = Vector((1, 0, 0))
        up = sd.cross(d) * -1
        for a, L in ((0.0, 0.36), (0.6, 0.27), (-0.6, 0.27)):
            dd = d * math.cos(a) + up * math.sin(a)
            leaf(bm, col, ball_at - d * 0.10, dd, up if a >= 0 else -up, L, 0.075, 0.075, 0.12, (FLAME, AMBER, GOLD, (1.0, 0.95, 0.62)))
        done("TailTip", bm, ball_at, troot)
    else:
        pts = []
        side = Vector((1, 0, 0))
        up = d
        out = side.cross(d)
        cen = ball_at + d * 0.03
        for i in range(17):
            t = i / 16
            an = -0.75 + t * (math.pi + 1.5)
            r = 0.012 + 0.040 * math.sin(math.pi * t) ** 0.8
            pts.append((cen + (up * -math.sin(an) + out * math.cos(an)) * 0.105, r))
        tube("TailTip", pts, STAR, troot)
    if species == "blob":   # (what's along its tail follows the grown one's curve: scripts/grown.gd)
        for o in descendants(root):
            if o.type == "MESH" and o.name.startswith("TailSpines"):
                bpy.context.view_layer.update()
                off = o.matrix_world.translation - Vector(BABY["tail_base"])
                o.shape_key_add(name="Basis", from_mix=False)
                key = o.shape_key_add(name="grown", from_mix=False)
                for v in o.data.vertices:
                    key.data[v.index].co = grown_tail_at(v.co + off) - off
                blob_evolutions().shape_tail_bits(o)
    if species in ("swim_dino", "run_dino", "flyno"):
        for o in descendants(root):
            if o.type == "MESH" and o.name.startswith("TailSpines"):
                bpy.context.view_layer.update()
                {"swim_dino": swim_evolutions, "run_dino": run_evolutions, "flyno": flyno_evolutions}[species]().shape_tail_bits(o)
    # What sits on the body moves with it: its shape keys, copied over.
    for o in descendants(root):
        if o.type == "MESH" and o.name.startswith("Dg"):
            follow_body_keys(o, body, swing_moves(species))
            for kb in o.data.shape_keys.key_blocks:
                kb.value = 0.0
    # (…and with its second evolutions: trike_evolutions.py, blob_evolutions.py, swim_evolutions.py, run_evolutions.py, flyno_evolutions.py)
    leans = {"triceratops": evolutions, "blob": blob_evolutions, "swim_dino": swim_evolutions, "run_dino": run_evolutions, "flyno": flyno_evolutions}[species]()
    leans.shape_clothes([o for o in descendants(root) if o.type == "MESH" and o.name.startswith("Dg")], [bpy.data.objects["Leg" + n] for n in BABY["legs"]])
    for o in descendants(root):
        if o.type == "MESH" and o.data.shape_keys:
            for kb in o.data.shape_keys.key_blocks:
                kb.value = 0.0
    export(root, "dragon_%s_%s.glb" % (look, species))


only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
only = set(only[0]) if only else None
DINOS = ("blob", "triceratops", "flyno", "run_dino", "swim_dino")
for look_id in FLAPS:
    if only and only & set(FLAPS) and look_id not in only:
        continue
    if not only or "fruit" in only:
        fruit(look_id)
    for sp in DINOS:
        if not only or sp in only or not only & (set(DINOS) | {"fruit"}):
            dragon(sp, look_id)
