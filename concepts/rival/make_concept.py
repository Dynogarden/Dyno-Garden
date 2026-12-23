"""Concept only (not in the game): the new rival from the owner's flying
drawing (0_your_drawing.png), sculpted onto two bodies to compare: the
(leaner) Flyno and the grown blob. Everything drawn is modeled: the swept
mane, slanted black-rimmed sunglasses with a violet streak, top fang,
fluffy chest, big butterfly-feather wings with an inner panel (traced from
the drawing), dark legs in studded cuffs, and a long tail with a tuft.
Run: blender -b --factory-startup --python concepts/rival/make_concept.py
     (-- --only=flyno|blob) ; then show_concept.gd draws them."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.environ.get("FDW_TOOL") or os.path.join(HERE, "..", "..", "godot", "tools", "make_models.py")
src = open(TOOL, encoding="utf-8").read().rstrip()
assert src.endswith("main()")
__file__ = TOOL
exec(compile(src[:-len("main()")], TOOL, "exec"))
OUT = os.path.join(HERE, "models")

PANEL = (0.60, 0.55, 0.90)
PANEL_BACK = (0.52, 0.47, 0.84)
BLACK = (0.035, 0.03, 0.06)
IRIS = (0.60, 0.40, 0.98)
IRIS_LIGHT = (0.80, 0.66, 1.0)
STUD = (0.98, 0.98, 1.0)

_ray = surface_point


def surface_point(target, origin, toward):
    hit, n = _ray(target, origin, Vector(toward) + Vector((0.0007, 0.0013, 0.0011)))
    if hit is None:
        tree = BVHTree.FromObject(target, bpy.context.evaluated_depsgraph_get())
        hit, n, _i, _d = tree.find_nearest(Vector(toward))
    return hit, n


# The wing, traced from the drawing (px; "!" points are sharp notches).
WING = [(905, 806), (940, 690), (962, 570), (990, 450), (1035, 345), (1120, 280), (1230, 248, 1), (1239, 300), (1222, 348, 1),
        (1300, 275), (1394, 225, 1), (1433, 275), (1438, 330), (1415, 372, 1), (1450, 430), (1460, 490), (1435, 535), (1390, 560, 1),
        (1386, 620), (1345, 675), (1290, 708), (1235, 730, 1), (1212, 768), (1160, 795), (1080, 800), (990, 825)]
PANE = [(940, 792), (953, 748), (992, 695), (1050, 592), (1108, 498), (1150, 452), (1190, 435), (1240, 455), (1275, 486), (1262, 520), (1212, 556, 1),
        (1262, 566), (1248, 612), (1192, 650, 1), (1217, 668), (1200, 704), (1150, 722, 1), (1168, 742), (1125, 768), (1060, 790), (985, 806)]
WING_ROOT = (905, 806)
PX = 0.00190     # metres per drawing px


def curve(points, n=7):
    """A smooth closed outline through the points, sharp at the notches."""
    P = [Vector((p[0], p[1])) for p in points]
    sharp = [len(p) > 2 for p in points]
    out, N = [], len(P)
    for i in range(N):
        p1, p2 = P[i], P[(i + 1) % N]
        p0 = P[i - 1] if not sharp[i] else p1 - (p2 - p1) * 0.4
        p3 = P[(i + 2) % N] if not sharp[(i + 1) % N] else p2 + (p2 - p1) * 0.4
        for j in range(n):
            t = j / n
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return out


def inside(p, loop):
    c = False
    for a, b in zip(loop, loop[1:] + loop[:1]):
        if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
            c = not c
    return c


def edge_dist(p, loop):
    best = 1e9
    for a, b in zip(loop, loop[1:] + loop[:1]):
        d = b - a
        t = max(0.0, min(1.0, (p - a).dot(d) / max(1e-9, d.length_squared)))
        best = min(best, (p - a - d * t).length)
    return best


def pillow(name, outline, place, thick, step, color, puff=26.0):
    """A soft flat cushion of an outline (px). place(p, h) puts a point of
    the drawing in space, h metres off the sheet."""
    loop = curve(outline)
    n = len(loop)
    pts = list(loop)
    xs, ys = [p.x for p in loop], [p.y for p in loop]
    y, row = min(ys), 0
    while y < max(ys):
        x = min(xs) + (step / 2 if row % 2 else 0)
        while x < max(xs):
            p = Vector((x, y))
            if inside(p, loop) and edge_dist(p, loop) > step * 0.45:
                pts.append(p)
            x += step
        y += step * 0.87
        row += 1
    vs, _e, fs, *_ = delaunay_2d_cdt(pts, [], [list(range(n))], 1, 1e-5)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    top, bot = [], []
    for i, p in enumerate(vs):
        d = 0.0 if i < n else edge_dist(p, loop)
        h = thick * math.sqrt(max(0.0, 1 - (1 - min(1.0, d / puff)) ** 2))
        a = bm.verts.new(place(p, h + 0.004))
        b = bm.verts.new(place(p, -h - 0.004))
        a[col] = b[col] = tuple(color) + (1.0,)
        top.append(a)
        bot.append(b)
    for f in fs:
        bm.faces.new([top[i] for i in f])
        bm.faces.new([bot[i] for i in reversed(f)])
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top[j], top[i], bot[i], bot[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm_object(name, bm)


def set_origin(o, at):
    for v in o.data.vertices:
        v.co -= at
    o.location = at
    bpy.context.view_layer.update()


def rival_wings(body, side, k, shoulder):
    s = 1 if side == "R" else -1
    sy, sz = shoulder
    hit, normal = surface_point(body, (s * 0.9, sy, sz), (0, sy, sz))
    root = hit - normal * 0.03
    up = Vector((s * 0.36, 0.02, 0.93)).normalized()
    back = Vector((s * 0.10, 1, 0.0))
    back = (back - up * back.dot(up)).normalized()
    out = up.cross(back) * s
    if out.x * s < 0:
        out = -out

    def place(p, h, lift=0.0):
        b, a = (p.x - WING_ROOT[0]) * PX * k, (WING_ROOT[1] - p.y) * PX * k
        bow = 0.10 * (a * a + b * b)          # it bows gently outward toward the tips
        return root + up * a + back * b + out * (bow + h + lift)
    wing = pillow("Wing%s_big" % side, WING, place, 0.022, 17, ACCENT)
    paint(wing, solid(ACCENT))
    material(wing, "Skin")
    set_origin(wing, root)
    outs = [wing]
    for nm, lift in (("Out", 0.026), ("In", -0.026)):
        pane = pillow("Paint_Pane%s%s" % (side, nm), PANE, lambda p, h, l=lift: place(p, h, l), 0.010, 17, PANEL, puff=14.0)
        use_colors(pane)
        material(pane, "Scenery")
        parent_keep(pane, wing)
        outs.append(pane)
    return outs


# His black-rimmed sunglasses, one slanted lens per eye (degrees round the
# face, height from the eyes; right side): high at the temples, low by the
# nose, flat along the bottom, with a violet streak of light down each lens.
LENS = [(17, .030), (40, .078), (71, .135), (73, .06), (67, -.085), (45, -.092), (22, -.085)]
STREAK = [(37, .062), (52, .090), (46, .02), (50, -.082), (35, -.082), (40, .0)]
LENS_DARK = (0.075, 0.05, 0.15)


def rival_shades(body, species, soft):
    """soft: pushed up on his forehead, so his eyes show."""
    face = FaceCurve(body, species)
    face.z += 0.022
    k = face.k
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")

    def add(color, make):
        _colored(bm, col, color, make)
    for s in (1, -1):
        half = [(s * d, h) for d, h in LENS]
        loop = face.outline(half if s > 0 else half[::-1], 0.012 * k, 2)
        P = [face.at(d, h, 0.0) for d, h in loop]
        add(LENS_DARK, lambda: eyewear_plate(bm, face, loop, 0.006 * k, -0.010 * k))
        add(BLACK, lambda: eyewear_tube(bm, P, [face.way(d) for d, h in loop], 0.019 * k, 0.020 * k, 10))
        half = [(s * d, h) for d, h in STREAK]
        glare = face.outline(half if s > 0 else half[::-1], -1.0, 3)
        add(lambda p: tuple(a + (b - a) * smoothstep(-0.05, 0.09, p.z - face.z) for a, b in zip(IRIS, IRIS_LIGHT)),
            lambda: eyewear_plate(bm, face, glare, 0.013 * k, 0.004 * k))
    b = [(d, (0.030 + 0.020 * math.cos(math.radians(d * 4.6))) * k) for d in range(-19, 20, 2)]
    add(BLACK, lambda: eyewear_tube(bm, [face.at(d, h, 0.004) for d, h in b], [face.way(d) for d, h in b], 0.013 * k, 0.012 * k, 8, closed=False))
    add(BLACK, lambda: eyewear_band(bm, face, 72, 112, 0.095 * k, 0.05 * k, 0.020 * k, 0.012 * k, 0.010, 0.018))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object("Plain_Shades" + ("_soft" if soft else "_cool"), bm)
    use_colors(o)
    material(o, "Scenery")
    if soft:
        set_origin(o, Vector((0, face.cy - face.fit["front"], face.z)))
        o.rotation_euler = (math.radians(-24), 0, 0)
        o.location += Vector((0, 0.10, 0.235))
        bpy.context.view_layer.update()
    return o


def patch(name, body, hit, normal, fwd, up, outline, color, lift, step=0.012, light=None):
    """A flat shape laid onto the skin round `hit`."""
    loop = curve([(p[0], p[1], 1) if len(p) > 2 else p for p in outline], 6)
    n = len(loop)
    pts = list(loop)
    x = min(p.x for p in loop)
    while x < max(p.x for p in loop):
        y = min(p.y for p in loop)
        while y < max(p.y for p in loop):
            p = Vector((x, y))
            if inside(p, loop) and edge_dist(p, loop) > step * 0.5:
                pts.append(p)
            y += step
        x += step
    vs, _e, fs, *_ = delaunay_2d_cdt(pts, [], [list(range(n))], 1, 1e-6)
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    top = []
    for i, p in enumerate(vs):
        w = hit + fwd * p.x + up * p.y
        q, nq = surface_point(body, w + normal * 0.25, w - normal * 0.05)
        d = min(1.0, (0 if i < n else edge_dist(p, loop)) / 0.02)
        v = bm.verts.new(q + nq * (lift * (0.25 + 0.75 * math.sqrt(d))))
        c = color if light is None else tuple(a + (b - a) * smoothstep(-0.05, 0.03, p.y) for a, b in zip(light, color))
        v[col] = tuple(c) + (1.0,)
        top.append(v)
    for f in fs:
        bm.faces.new([top[i] for i in f])
    for f in bm.faces:
        f.normal_update()
    if sum((f.normal.dot(normal) for f in bm.faces)) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    o = bm_object(name, bm)
    use_colors(o)
    material(o, "Scenery")
    return o


def ink_line(name, body, pts, r):
    """An ink stroke over the skin through (origin, toward) rays."""
    m = meta_object(name, resolution=0.005)
    path = []
    for i, (o, t) in enumerate(pts):
        q, nq = surface_point(body, o, t)
        k = math.sin(math.pi * (0.12 + 0.76 * i / max(1, len(pts) - 1)))
        path.append((tuple(q + nq * 0.004), r * (0.45 + 0.55 * k)))
    chain(m, path)
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    return o


def rival_face(body, spec, species, soft=False):
    """soft: petted, or after a race well run. The shades go up, and
    there's a small smile and a blush."""
    parts = []
    tag = "_soft" if soft else "_cool"
    parts.append(rival_shades(body, species, soft))
    if soft:
        for side, s in (("L", -1), ("R", 1)):
            ax, ay, az = spec["eye_aim"]
            hit, normal = surface_point(body, HEAD + Vector((s * (ax + 0.05), ay + 0.14, az - 0.24)), HEAD)
            fwd = (Vector((0, -1, 0)) - normal * -normal.y).normalized()
            up = normal.cross(fwd) * (1 if normal.cross(fwd).z > 0 else -1)
            parts.append(patch("Plain_Blush" + side + tag, body, hit, normal, fwd, up, [(0.080 * math.cos(q), 0.044 * math.sin(q)) for q in [i / 12 * math.tau for i in range(12)]], (0.93, 0.50, 0.72), 0.006, 0.014))
    # The mouth: always a smug smirk. Flat on one side, pulled up into the
    # cheek on the other, with a little crease where it ends.
    c = Vector(FACE_MID)
    far = math.radians(62)

    def mouth(a):
        t = a / far
        if t < 0:
            return c.z + (0.030 * t * t if soft else -0.004 * t)
        return c.z + 0.078 * t ** 1.9 - 0.010 * math.sin(math.pi * t)
    ray = lambda a, z: (Vector((math.sin(a) * 0.9, c.y - math.cos(a) * 0.9, z)), Vector((0, c.y, z)))
    pts = [ray(a, mouth(a)) for a in [far * (-0.62 + 1.62 * i / 34) for i in range(35)]]
    parts.append(ink_line("Ink_Mouth" + tag, body, pts, 0.0125))
    z1 = mouth(far)
    parts.append(ink_line("Ink_Crease" + tag, body, [ray(far + 0.13 * math.sin(math.pi * u) - 0.03, z1 - 0.030 + 0.064 * u) for u in [i / 10 for i in range(11)]], 0.0105))
    # One little fang from his top lip, pointing down.
    a = math.radians(34)
    z = mouth(a)
    aim = lambda dz: surface_point(body, Vector((math.sin(a) * 0.9, c.y - math.cos(a) * 0.9, z + dz)), Vector((0, c.y, z + dz)))
    q, nq = aim(0.004)
    low, nl = aim(-0.052)
    f = cone("Paint_Fang" + tag, (0, 0, 0), tuple(low + nl * 0.012 - q), 0.023, location=q)
    paint(f, solid((1.0, 0.99, 0.97)))
    material(f, "Scenery")
    parts.append(f)
    return parts


# The mane: big soft leaves over the head and down the back of the neck
# ((y on the head's middle line or neck point, ray from), the way it sweeps, length, width).
MANE = (((0.0, -0.54), (0, -0.62, 0.80), 0.25, 0.150),
        ((0.0, -0.47), (0, 0.30, 0.95), 0.31, 0.155),
        ((0.0, -0.36), (0, 0.72, 0.70), 0.36, 0.170),
        ((0.0, -0.24), (0, 0.95, 0.28), 0.35, 0.160),
        ((0.0, -0.14), (0, 0.98, -0.12), 0.29, 0.135),
        ((0.07, -0.40), (0.35, 0.80, 0.30), 0.27, 0.110),
        ((-0.07, -0.40), (-0.35, 0.80, 0.30), 0.27, 0.110))


def plume(bm, col, root, d, L, W, T, sweep, curl):
    """One soft tuft: full near its root, drawn out to a point that curls
    toward `sweep` (its broad side lies along d and sweep)."""
    d = d.normalized()
    sweep = (sweep - d * sweep.dot(d)).normalized()
    thin = d.cross(sweep).normalized()
    rings, segs = 16, 18
    loops = []
    for i in range(rings + 1):
        t = 0.5 - 0.5 * math.cos(math.pi * i / rings)
        w = (t / 0.38) ** 0.55 if t < 0.38 else max(0.0, 1 - ((t - 0.38) / 0.62) ** 1.7) ** 0.95
        w = max(0.02, min(1.0, w))
        c = root + d * (L * t) + sweep * (curl * L * t ** 2.2)
        loops.append([bm.verts.new(c + sweep * math.cos(math.tau * k / segs) * W * w + thin * math.sin(math.tau * k / segs) * T * w ** 0.8) for k in range(segs)])
    faces = []
    for a, b in zip(loops, loops[1:]):
        for k in range(segs):
            faces.append(bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k])))
    faces.append(bm.faces.new(list(reversed(loops[0]))))
    faces.append(bm.faces.new(loops[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for l in loops:
        for v in l:
            v[col] = ACCENT + (1.0,)


def tufts(name, spots):
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    for sp in spots:
        plume(bm, col, *sp)
    m = bm_object(name, bm)
    use_colors(m)
    material(m, "Skin")
    return m


def rival_mane(body):
    spots = []
    for (x, y), d, L, W in MANE:
        hit, nrm = surface_point(body, (x, y, 2.0), (x, y, 0.5))
        front = y < -0.55
        spots.append((hit - nrm * 0.07, Vector(d), L * 1.18, W * 0.92, 0.085 if abs(x) < 0.01 else 0.06,
                      Vector((0, -0.8, -0.6)) if front else Vector((0, 0.45, -0.9)), 0.62 if front else 0.34))
    return tufts("Mane", spots)


def rival_ruff(body):
    """The fluffy chest: overlapping tufts fanning down from under the jaw."""
    spots = []
    for row, (z, half, count, L, W) in enumerate(((0.49, 30, 4, 0.27, 0.066), (0.57, 58, 6, 0.29, 0.070), (0.66, 82, 8, 0.28, 0.074), (0.74, 92, 9, 0.22, 0.072))):
        for i in range(count):
            a = math.radians(-half + 2 * half * i / (count - 1))
            o = Vector((math.sin(a) * 0.8, -0.24 - math.cos(a) * 0.8, z))
            hit, n = surface_point(body, o, Vector((0, -0.24, z)))
            d = Vector((math.sin(a) * 0.35, 0.45 * abs(math.sin(a)) ** 2, -1.0)) + n * (0.30 + 0.05 * row)
            spots.append((hit - n * 0.035 + Vector((0, 0, 0.05)), d, L * (1.0 - 0.22 * (i % 2)), W, 0.062, n.cross(d), 0.0))
    return tufts("Ruff", spots)


def cuff(name, leg, z, r):
    """A black band with round studs."""
    bm = bmesh.new()
    bm.verts.layers.float_color.new("Col")
    col = bm.verts.layers.float_color.get("Col")
    c = leg.location + Vector((0, -0.004, z))
    _colored(bm, col, BLACK, lambda: add_lathe(bm, c, Vector((0, 0, 1)), [(-0.048, r - 0.02), (-0.046, r + 0.006), (-0.032, r + 0.016), (0.032, r + 0.016), (0.046, r + 0.006), (0.048, r - 0.02)], 28))
    for i in range(6):
        a = i / 6 * math.tau + math.pi / 6
        d = Vector((math.cos(a), math.sin(a), 0))
        _colored(bm, col, STUD, lambda: add_ball(bm, c + d * (r + 0.014), d, 0.026, 12, 8))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm)
    use_colors(o)
    material(o, "Scenery")
    set_origin(o, leg.location.copy())
    parent_keep(o, leg)
    return o


def rival_tail(spec):
    tail = dino_tail(spec)
    for ch in list(tail.children):   # his own tuft instead of the ball (and its heart, for now)
        bpy.data.objects.remove(ch, do_unlink=True)
    base = Vector(spec["tail_base"])
    tip = Vector(spec["tail_tip"])
    d = (tip - base - (Vector(spec["tail_tip"]) - base) * 0.86 - Vector(spec["tail_bend"]) * math.sin(math.pi * 0.86)).normalized()
    side = Vector((1, 0, 0))
    up = side.cross(d).normalized()
    m = meta_object("TailBall", location=tip, resolution=0.014)
    k = spec.get("tuft", 1.0)
    for a, L, w in ((-1.05, 0.155, 0.080), (0.0, 0.175, 0.066), (1.05, 0.155, 0.080)):
        q = d * math.cos(a) + up * math.sin(a)
        oriented(m, q * L * 0.62 * k, (L * 0.72 * k, w * k, 0.068 * k), (q, side.cross(q).normalized(), side), stiffness=2.6)
    t = to_mesh(m)
    paint(t, solid(ACCENT))
    material(t, "Skin")
    parent_keep(t, tail)
    return tail


def build_rival(base):
    global HEAD, CURL, FRILL, FACE_MID
    clear_scene()
    fly = base == "flyno"
    spec = dict(FLY if fly else dict(BABY, **CUTE_FACE))
    HEAD = Vector(FLY["head"]) if fly else Vector((0, -0.42, 1.05))
    FACE_MID = (0, -0.56, HEAD.z - (0.150 if fly else 0.155))
    F = frame_of(base)
    if fly:
        spec.update({"tail_base": (0, 0.48, 0.60), "tail_tip": (0, 1.44, 0.62), "tail_bend": (0, 0.0, 0.14),
                     "tail_r": (0.145, 0.105, 0.078, 0.056, 0.040), "tail_puff": False, "tuft": 1.5})
    else:
        spec.update({"tail_tip": (0, 0.98, 0.66), "tail_bend": (0, 0, 0.07), "tail_r": (0.18, 0.125, 0.085, 0.06, 0.045), "tuft": 1.3})
    root = empty("Dino", (0, 0, 0))
    body = dino_body(base)
    parts = [body]
    for k, (x, y) in F["legs"].items():
        leg = dino_leg("Leg" + k, (x, y, F["hip_z"]), base)
        bpy.context.view_layer.update()
        for attr in list(leg.data.color_attributes):
            leg.data.color_attributes.remove(attr)
        paint(leg, lambda p, n: (ramp((0.19 - p.z) * 0.8), 0.0, 0.0, 1.0))   # dark lower legs
        parts.append(leg)
        cuff("Paint_Cuff" + k, leg, 0.175 - F["hip_z"], F["leg_r"] * 1.0 + (0.012 if fly else 0.022))
    parts.append(rival_tail(spec))
    parts += [e for e in dino_eyes(body, spec) if e.name.startswith("Eye")]
    parts += rival_face(body, spec, base) + rival_face(body, spec, base, True)
    parts.append(rival_mane(body))
    parts.append(rival_ruff(body))
    for side in ("L", "R"):
        parts += rival_wings(body, side, 1.14 if fly else 0.98, (0.0, 0.70))[:1]
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, "rival_%s.glb" % base)


only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
for b in (only[0] if only else ("flyno", "blob")):
    build_rival(b)
