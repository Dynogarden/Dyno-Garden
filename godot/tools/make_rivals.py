"""Builds the Run and Swim rivals (models/burr.glb, nettle.glb, teasel.glb,
sundew.glb) from their concepts (concepts/run_swim_rivals): the game's own run
dino or swim dino with what each one wears, their faces and tails. Run it after
make_models.py changes the run or swim dino's body. With Blender:

    blender -b --factory-startup --python godot/tools/make_rivals.py
    (-- --only=burr,nettle)

then `godot --headless --path godot --import`. Part names the game knows
(racer.gd, Tune.LOOKS): "Ink_" flat black, "Paint_" / "Plain_" their own
colors (Plain: no ink line); a rival's "before" and "after" parts show until
they're fond of you and from then on. Paint_Leg… and Paint_Tail… hang on that
leg or the tail. Uses make_models.py's and make_thistle.py's helpers."""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_t = os.path.join(HERE, "make_thistle.py")
_src = open(_t, encoding="utf-8").read().rstrip()
assert _src.endswith("build_thistle()")
__file__ = _t
exec(compile(_src[:-len("build_thistle()")], _t, "exec"))

NAVY, GOLD, CREAM, WHITE = (0.13, 0.15, 0.33), (0.97, 0.72, 0.22), (1.0, 0.94, 0.82), (1.0, 0.99, 0.97)
TEAL, RED, INK, ORANGE = (0.16, 0.62, 0.62), (0.86, 0.27, 0.27), (0.05, 0.04, 0.08), (0.98, 0.55, 0.20)


def part(name, build, mat="Scenery"):
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    build(bm, col)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm)
    use_colors(o)
    material(o, mat)
    return o


def ball_at(bm, col, c, r, color, squash=1.0, segs=14, rings=8):
    _colored(bm, col, color, lambda: add_ball(bm, Vector(c), Vector((0, 0, 1)), r, segs, rings, squash))


def petal(bm, col, root, d, L, W, T, sweep, color, tip=None, curl=0.0):
    d = Vector(d).normalized()
    for v in leaf_petal(bm, root, d, L, W, T, sweep, curl):
        t = max(0.0, min(1.0, (v.co - Vector(root)).dot(d) / L))
        c = color if tip is None else tuple(a + (b - a) * smoothstep(0.35, 0.95, t) for a, b in zip(color, tip))
        v[col] = tuple(c) + (1.0,)


def spine(bm, col, root, d, L, r, color, tip, lean=Vector((0, 0, 0))):
    """A small sharp spine (cheap: a burr has dozens)."""
    d = Vector(d).normalized()
    _a, e1, e2 = perp_basis(d, Vector((1, 0, 0)) if abs(d.x) < 0.9 else Vector((0, 1, 0)))
    loops = []
    for t, w in ((0, 0.8), (0.4, 1.0), (1.0, 0.08)):
        ring = []
        for k in range(5):
            v = bm.verts.new(Vector(root) + d * L * t + lean * L * t * t + (e1 * math.cos(math.tau * k / 5) + e2 * math.sin(math.tau * k / 5)) * r * w)
            v[col] = tuple(a + (b - a) * t for a, b in zip(color, tip)) + (1.0,)
            ring.append(v)
        loops.append(ring)
    for a, b in zip(loops, loops[1:]):
        for k in range(5):
            bm.faces.new((a[k], a[(k + 1) % 5], b[(k + 1) % 5], b[k]))
    bm.faces.new(loops[-1])


def face_ray(face, deg, h):
    c = Vector((0, face.cy, face.z + h))
    return c + face.way(deg) * 1.2, c


def on_face(body, face, deg, h):
    return surface_point(body, *face_ray(face, deg, h))


def stroke(name, body, face, pts, r=0.0125):
    return ink_line(name, body, [face_ray(face, d, h) for d, h in pts], r)


def along_u(f, a, b, n):
    return [f(a + (b - a) * i / (n - 1)) for i in range(n)]


def fang(name, body, face, deg, h, down=True, L=0.05, r=0.022):
    q, n = on_face(body, face, deg, h)
    low, nl = on_face(body, face, deg, h + (-L if down else L))
    f = cone(name, (0, 0, 0), tuple(low + nl * 0.012 - q), r, location=q)
    paint(f, solid(WHITE))
    material(f, "Scenery")
    return f


def blushes(body, face, deg, h, color, w=0.062, t=0.036):
    out = []
    for nm, s in (("L", -1), ("R", 1)):
        hit, n = on_face(body, face, s * deg, h)
        fwd = (Vector((0, -1, 0)) - n * -n.y).normalized()
        up = n.cross(fwd)
        up = up if up.z > 0 else -up
        out.append(patch("Plain_Cheek" + nm, body, hit, n, fwd, up, [(w * math.cos(q), t * math.sin(q)) for q in [i / 12 * math.tau for i in range(12)]], color, 0.005, 0.014))
    return out


def body_loop(body, c, z_of, out, reach=1.0, n=48):
    P = []
    for i in range(n):
        a = math.tau * i / n
        t = Vector((c[0], c[1], z_of(a)))
        hit, nn = surface_point(body, t + Vector((math.sin(a), -math.cos(a), 0)) * reach, t)
        P.append(hit + nn * out)
    return P


def sleeve(name, leg, z0, z1, out, color, cuts, bump=None):
    """A sock or shoe: the leg's own shape between two heights, a little
    fatter. cuts: planes (point, normal) its colors change at, so every edge
    is crisp without a finer mesh; color(middle of a face) paints it."""
    bm = bmesh.new()
    bm.from_mesh(leg.data)
    bm.transform(leg.matrix_world)
    for lay in list(bm.verts.layers.float_color.values()):
        bm.verts.layers.float_color.remove(lay)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    for z, over in ((z1, True), (z0, False)):
        if z is not None:
            bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=over, clear_inner=not over)
    for co, no in cuts:
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=co, plane_no=no, dist=1e-4)
    bm.normal_update()
    tone = {f: tuple(color(f.calc_center_median())) + (1.0,) for f in bm.faces}
    way = {v: v.normal.copy() for v in bm.verts}
    for _ in range(8):                        # (evened out, so it doesn't pucker where the foot meets the shin)
        way = {v: (n * 2 + sum((way[e.other_vert(v)] for e in v.link_edges), Vector())).normalized() for v, n in way.items()}
    base = {v: v.co.copy() for v in bm.verts}
    rim = [e for e in bm.edges if len(e.link_faces) == 1]
    lip = bmesh.ops.extrude_edge_only(bm, edges=rim)
    turned = [f for f in lip["geom"] if isinstance(f, bmesh.types.BMFace)]
    for v, p in base.items():
        v.co = p + way[v] * out * (bump(p) if bump else 1.0)
        v.co.z = max(v.co.z, 0.004)
    lay = bm.loops.layers.float_color.new("Col")
    top_tone = color(Vector((0, 0, (z1 or 0) - 0.002)))
    for f in bm.faces:
        c = tone.get(f, tuple(top_tone) + (1.0,)) if f not in turned else tuple(top_tone) + (1.0,)
        for l in f.loops:
            l[lay] = c
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm)
    use_colors(o)
    material(o, "Scenery")
    return o


def level(z):
    return ((0, 0, z), (0, 0, 1))


# ---- Building one ----

class Base:
    """The run or swim dino, as make_models.py builds it, ready to dress."""

    def __init__(self, species, eyes=1.0):
        global HEAD, CURL, FRILL
        clear_scene()
        FRILL = None
        self.species = species
        self.spec = dict(SPECS[species])
        self.spec["eye_size"] = self.spec["eye_size"] * eyes
        HEAD = Vector(self.spec["head"])
        CURL = CURLS.get(species, CURL_BABY)
        self.legs = {}
        if species == "run_dino":
            self.body = run_body()
            for k, hip in RUN["legs"].items():
                self.legs["Leg" + k] = run_leg("Leg" + k, hip, toes=False)   # (they wear socks and shoes)
            for k, sh in RUN["arms"].items():
                self.legs["Leg" + k] = run_arm("Leg" + k, sh)
        else:
            self.body = swim_body()
            for k, (r0, r1) in SWIM["flippers"].items():
                self.legs["Leg" + k] = swim_flipper("Leg" + k, r0, r1)
        self.tail = dino_tail(self.spec)
        self.eyes = dino_eyes(self.body, self.spec)
        bpy.context.view_layer.update()
        self.face = FaceCurve(self.body, species)
        self.on_body = []            # what bends with the body

    def add(self, *parts):
        self.on_body += parts

    def on_leg(self, leg, o):
        set_origin(o, self.legs[leg].location.copy())
        parent_keep(o, self.legs[leg])

    def tail_top(self, o):
        """In place of the tail ball (which still turns into a heart)."""
        ball = next(c for c in self.tail.children if c.name.startswith("TailBall"))
        bpy.context.view_layer.update()
        at = ball.matrix_world.translation.copy()
        for v in ball.data.vertices:
            v.co *= 0.3                # (tucked away inside)
        set_origin(o, at)
        parent_keep(o, ball)

    def tail_at(self):
        ball = next(c for c in self.tail.children if c.name.startswith("TailBall"))
        bpy.context.view_layer.update()
        return ball.matrix_world.translation.copy()

    def save(self, name):
        body, sp = self.body, self.species
        wings = []
        for side in ("L", "R"):
            wings += dino_wings(side, body, self.spec)
        wob = dino_wobble(body, self.eyes)
        if sp == "run_dino":
            run_spikes(body, self.tail)
        add_curl_key(body)
        add_swing_keys(body, sp)
        bpy.context.view_layer.update()
        for o in self.on_body:
            follow_body_keys(o, body, swing_moves(sp))
        root = empty("Dino", (0, 0, 0))
        for p in [body, self.tail, wob] + list(self.legs.values()) + self.eyes + wings + self.on_body:
            if p is not None and p.parent is None:
                parent_keep(p, root)
        export(root, name + ".glb")


# ---- Burr: can't stand still ----

def burr_ball(bm, col, c, r, seed=0, n=40):
    ball_at(bm, col, c, r * 0.74, (0.50, 0.40, 0.24), segs=12, rings=7)
    for i in range(n):
        u = 1 - 2 * (i + 0.5) / n
        a = i * 2.399963 + seed
        q = Vector((math.cos(a) * math.sqrt(1 - u * u), math.sin(a) * math.sqrt(1 - u * u), u))
        top = q.z > 0.62
        spine(bm, col, Vector(c) + q * r * 0.60, q, r * (0.80 if top else 0.62), r * 0.105, (0.85, 0.35, 0.68) if top else (0.62, 0.55, 0.30),
              (0.98, 0.62, 0.86) if top else (0.88, 0.84, 0.54), q.orthogonal() * (0.0 if top else 0.25))


def burr():
    D = Base("run_dino", eyes=1.14)
    body, face = D.body, D.face

    def mop(bm, col):   # scruff that has never met a brush
        rnd = random.Random(11)
        for i in range(24):
            y, x = rnd.uniform(-0.60, -0.12), rnd.uniform(-0.15, 0.15)
            hit, nn = surface_point(body, (x, y, 2.1), (x * 0.9, y, 0.9))
            d = nn + Vector((x * 3.0 + rnd.uniform(-.45, .45), rnd.uniform(-.55, .55), rnd.uniform(0, .5)))
            petal(bm, col, hit - nn * 0.05, d, rnd.uniform(0.19, 0.30), 0.052, 0.040, Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), -0.4)), (0.50, 0.44, 0.25), (0.74, 0.68, 0.40), rnd.uniform(0.1, 0.55))
    D.add(part("Paint_Mop", mop))

    def stuck(bm, col):   # burrs on his head, back and hip (none on his chest: the owner's wish)
        for k, (o, t, r) in enumerate((((0.9, 0.05, 0.95), (0, 0.02, 0.62), 0.072), ((-0.9, -0.02, 0.98), (0, 0.0, 0.70), 0.060), ((0.8, 0.40, 0.75), (0, 0.20, 0.55), 0.056),
                                     ((0.50, -0.20, 2.0), (0.17, -0.27, 1.2), 0.066), ((-0.9, 0.35, 0.65), (0, 0.18, 0.50), 0.066), ((-0.35, -0.55, 1.95), (-0.20, -0.40, 1.3), 0.050))):
            hit, nn = surface_point(body, Vector(o), Vector(t))
            burr_ball(bm, col, hit + nn * r * 0.45, r, k, 34)
    D.add(part("Paint_Burrs", stuck))
    at = D.tail_at()
    D.tail_top(part("Paint_TailBurr", lambda bm, col: burr_ball(bm, col, at + Vector((0, 0.02, 0.02)), 0.150, 2, 46)))
    # Odd socks: one pulled up, one falling down.
    LILAC = (0.60, 0.55, 0.74)      # (a calm one with white polka dots: the owner's wish)
    sock = sleeve("Paint_LegBLSock", D.legs["LegBL"], None, 0.335, 0.015, lambda p: WHITE if p.z > 0.302 else LILAC, [level(0.302)], lambda p: 1.0 + 0.8 * smoothstep(0.300, 0.318, p.z))
    bpy.context.view_layer.update()
    mid = D.legs["LegBL"].location
    ring = [(0.024 * math.cos(q), 0.024 * math.sin(q)) for q in [i / 12 * math.tau for i in range(12)]]
    dots = []
    for row, z in enumerate((0.050, 0.110, 0.170, 0.230, 0.284)):
        for i in range(9):
            a = math.tau * (i + 0.5 * (row % 2)) / 9
            hit, nn = surface_point(sock, (mid.x + math.sin(a) * 0.6, mid.y - 0.02 - math.cos(a) * 0.6, z), (mid.x, mid.y - 0.02, z))
            if (Vector((hit.x, hit.y, 0)) - Vector((mid.x, mid.y, 0))).length > 0.30 or abs(nn.z) > 0.75:
                continue
            up = (Vector((0, 0, 1)) - nn * nn.z).normalized()
            dots.append(patch("Plain_LegBLDot", sock, hit, nn, nn.cross(up), up, ring, WHITE, 0.004, 0.014))
    bpy.ops.object.select_all(action="DESELECT")
    for o in dots:
        o.select_set(True)
    bpy.context.view_layer.objects.active = dots[0]
    bpy.ops.object.join()
    dots[0].name = "Plain_LegBLDots"
    D.on_leg("LegBL", sock)
    D.on_leg("LegBL", dots[0])
    D.on_leg("LegBR", sleeve("Paint_LegBRSock", D.legs["LegBR"], None, 0.235, 0.017, lambda p: (1.0, 0.82, 0.32) if (p.z - 0.012) % 0.098 < 0.034 else (0.33, 0.53, 0.84),
                             [level(z) for z in (0.012, 0.046, 0.110, 0.144, 0.208)], lambda p: 1.0 + 0.75 * (0.5 + 0.5 * math.cos((p.z - 0.232) / 0.030 * math.pi)) * smoothstep(0.130, 0.150, p.z)))
    # The bandage over the bridge of his nose.
    hit, nn = surface_point(body, (0, -0.86, 2.0), (0, -0.84, 1.0))
    x = Vector((1, 0, 0))
    u = nn.cross(x).normalized()
    a = (x * math.cos(0.35) + u * math.sin(0.35)).normalized()
    b = nn.cross(a).normalized()
    pill = [(0.100 * math.copysign(1, math.cos(q)) * abs(math.cos(q)) ** 0.45, 0.034 * math.copysign(1, math.sin(q)) * abs(math.sin(q)) ** 0.7) for q in [i / 20 * math.tau for i in range(20)]]
    D.add(patch("Plain_Bandage", body, hit, nn, a, b, pill, (0.94, 0.71, 0.54), 0.014, 0.012),
          patch("Plain_Bandage2", body, hit, nn, a, b, [(px * 0.36, py * 0.82) for px, py in pill], (1.0, 0.95, 0.88), 0.019, 0.010))
    # A great big open grin, his tongue hanging out.
    hit, nn = on_face(body, face, 4, -0.170)
    fwd = Vector((1, 0, 0))
    fwd = (fwd - nn * fwd.dot(nn)).normalized()
    upv = nn.cross(fwd)
    upv = upv if upv.z > 0 else -upv
    grin = [(-0.150, 0.046, 1), (-0.075, 0.018), (0.0, 0.008), (0.075, 0.018), (0.150, 0.046, 1), (0.120, -0.022), (0.062, -0.066), (0.0, -0.078), (-0.062, -0.066), (-0.120, -0.022)]
    D.add(patch("Plain_Grin", body, hit, nn, fwd, upv, grin, (0.34, 0.08, 0.14), 0.007, 0.014))
    m = meta_object("Ink_Grin", resolution=0.008)
    pts = []
    G = curve(grin, 5)
    for p in G + G[:1]:
        w = hit + fwd * p.x + upv * p.y
        q, qn = surface_point(body, w + nn * 0.25, w - nn * 0.05)
        pts.append((tuple(q + qn * 0.004), 0.0085))
    chain(m, pts)
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    D.add(o)
    root = hit + fwd * 0.040 - upv * 0.036 + nn * 0.004
    D.add(part("Paint_Tongue", lambda bm, col: petal(bm, col, root, -upv + nn * 0.42 + fwd * 0.10, 0.150, 0.046, 0.017, fwd, (0.96, 0.45, 0.55), (1.0, 0.62, 0.70))))
    D.add(fang("Paint_Tooth", body, face, -9, -0.158, down=True, L=0.034, r=0.022))
    for nm, s in (("L", -1), ("R", 1)):   # brows up in the air
        D.add(stroke("Ink_Brow" + nm, body, face, along_u(lambda d: (s * d, 0.128 + 0.022 * math.sin(math.pi * (d - 28) / 28)), 28, 56, 14), 0.0130))
    D.save("burr")


# ---- Nettle: the pirate captain of the swim lanes ----

def nettle():
    D = Base("swim_dino")
    body, face = D.body, D.face
    # The hat: a navy tricorn edged in gold, her fin ears poking up through the brim.
    R, rc, L = 0.330, 0.165, 0.150
    lean = Vector((0.07, -0.10, 1))
    T = leaning((0.0, -0.425, 1.232), lean)

    def brim(a, t):
        fold = 0.5 - 0.5 * math.cos(3 * a)
        r = rc * 0.9 + (R * (1 + 0.24 * math.cos(3 * a)) - rc * 0.9) * t - 0.055 * fold * t * t
        return T((math.sin(a) * r, -math.cos(a) * r, 0.012 + L * fold * t ** 1.7 - 0.012 * (1 - fold) * t))

    def hat(bm, col):
        def navy(v, a, t):
            v[col] = NAVY + (1.0,)
        round_sheet(bm, brim, 72, 7, 0.016, navy)
        _colored(bm, col, NAVY, lambda: add_lathe(bm, T((0, 0, 0)), lean, [(0, rc), (0.075, rc * 1.0), (0.13, rc * 0.90), (0.165, rc * 0.66), (0.18, rc * 0.32), (0.184, 1e-4)], 28))
        _colored(bm, col, GOLD, lambda: add_lathe(bm, T((0, 0, 0)), lean, [(0.028, rc + 0.002), (0.030, rc + 0.012), (0.056, rc + 0.012), (0.058, rc + 0.001)], 28))
        _dtube(bm, col, [Vector(brim(math.tau * i / 72, 1.0)) for i in range(73)], 0.014, GOLD, 6)
    D.add(part("Paint_Hat", hat))
    p = Vector(T((0, -rc + 0.004, 0.066)))      # a scallop shell pinned to its front
    n = Vector((0, -1, 0.10)).normalized()
    up = (lean - n * lean.dot(n)).normalized()
    side = n.cross(up)

    def badge(bm, col):
        for i in range(7):
            b = math.radians(-69 + 23 * i)
            petal(bm, col, p + n * 0.006, up * math.cos(b) + side * math.sin(b) + n * 0.05, 0.105 - 0.014 * abs(i - 3) / 3, 0.021, 0.016, side, (1.0, 0.66, 0.60), (1.0, 0.95, 0.90))
        ball_at(bm, col, p + n * 0.020, 0.019, WHITE)
    D.add(part("Paint_HatBadge", badge))
    # The eyepatch, one for each eye: it changes sides from race to race.
    for nm, s in (("R", 1), ("L", -1)):
        half = [(s * d, h) for d, h in EYEPATCH]
        loop = face.outline(half if s > 0 else half[::-1], 0.012, 3)
        strap = smooth_loop(skin_loop(face, lambda d: 0.095 - s * 0.085 * math.sin(math.radians(d)), 0.006), 3)

        def eyepatch(bm, col):
            _colored(bm, col, INK, lambda: eyewear_plate(bm, face, loop, 0.012, -0.012))
            _colored(bm, col, (0.13, 0.11, 0.17), lambda: eyewear_tube(bm, [face.at(d, h, 0.004) for d, h in loop], [face.way(d) for d, h in loop], 0.010, 0.012, 8))
            _colored(bm, col, INK, lambda: loop_tube(bm, strap, 0.011))
        D.add(part("Paint_Patch" + nm, eyepatch))
    # A big swaggering grin, one snaggle tooth sticking up out of it.
    m = lambda d: -0.165 + 0.112 * abs(d / 58) ** 1.9 + 0.022 * d / 58
    D.add(stroke("Ink_Mouth", body, face, along_u(lambda d: (d, m(d)), -52, 60, 40)))
    for nm, d in (("L", -52), ("R", 60)):
        D.add(stroke("Ink_Crease" + nm, body, face, along_u(lambda u: (d + (3 if d > 0 else -3) * math.sin(math.pi * u), m(d) - 0.026 + 0.052 * u), 0, 1, 10), 0.0105))
    D.add(fang("Paint_Fang", body, face, -26, m(-26) - 0.004, down=False, L=0.052, r=0.023))
    # The ruff: a sea nettle's frills.
    N = leaning((0, -0.292, 0.650), (0, -0.30, 1))

    def ruff(bm, col):
        for r1, dz, wav, ph in ((0.330, -0.045, 0.026, 0.0), (0.282, 0.016, 0.024, 0.5)):
            def make(a, t):
                w = 14 * a + ph * math.pi
                r = (0.145 + (r1 - 0.145) * t) * (1 + 0.035 * t * math.cos(w))
                return N((math.sin(a) * r, -math.cos(a) * r, dz * (0.4 + 0.6 * t) + wav * t * math.sin(w)))

            def tone(v, a, t):
                v[col] = ((1.0, 0.62, 0.42) if t > 0.75 else CREAM) + (1.0,)
            round_sheet(bm, make, 140, 5, 0.016, tone)
    D.add(part("Paint_Ruff", ruff))

    def barn(bm, col):
        for o, t, r in (((0.62, 0.16, 0.95), (0, 0.16, 0.45), 0.040), ((0.68, 0.25, 0.80), (0, 0.24, 0.42), 0.029), ((0.66, 0.10, 0.80), (0, 0.10, 0.42), 0.023),
                        ((-0.66, 0.36, 0.9), (0, 0.33, 0.42), 0.036), ((-0.70, 0.27, 0.8), (0, 0.26, 0.42), 0.024)):
            hit, nn = surface_point(body, Vector(o), Vector(t))
            _colored(bm, col, (0.93, 0.89, 0.86), lambda: add_lathe(bm, hit - nn * 0.01, nn, [(0, r), (r * 0.5, r * 0.92), (r * 1.0, r * 0.62), (r * 1.05, r * 0.45), (r * 0.8, r * 0.36), (r * 0.8, 1e-4)], 12))
            _colored(bm, col, (0.42, 0.30, 0.38), lambda: add_ball(bm, hit + nn * r * 0.78, nn, r * 0.36, 8, 5, 0.4))
    D.add(part("Paint_Barnacles", barn))
    D.save("nettle")


# ---- Teasel: every hundredth of a second counts ----

def teasel():
    D = Base("run_dino")
    body, face = D.body, D.face

    def sweatband(bm, col):
        def tone(v, q):
            v[col] = (WHITE if abs(q) < 0.30 else TEAL) + (1.0,)
        head_band(bm, face, lambda d: 0.135 + 0.045 * math.cos(math.radians(d)), 0.036, 0.016, tone, rows=11)
    D.add(part("Paint_Band", sweatband))
    for leg in ("LegFL", "LegFR"):
        base = D.legs[leg].location
        a, b = base + Vector((0, -0.075, -0.105)), base + Vector((0, -0.125, -0.165))
        ax = (b - a).normalized()

        def wrist(bm, col):
            _colored(bm, col, TEAL, lambda: add_lathe(bm, a, ax, [(-0.002, 0.045), (0.002, 0.068), (0.044, 0.068), (0.048, 0.045)], 18))
            _colored(bm, col, WHITE, lambda: add_lathe(bm, a, ax, [(0.015, 0.060), (0.016, 0.0715), (0.031, 0.0715), (0.032, 0.060)], 18))
        D.on_leg(leg, part("Paint_%sBand" % leg, wrist))
    for leg in ("LegBL", "LegBR"):
        cx = D.legs[leg].location.x
        slope = Vector((0, 0.9, 1.0)).normalized()

        def tone(p):
            if p.z < 0.058 or (p.y < -0.055 and p.z < 0.115):
                return WHITE      # the sole and the toe cap
            if abs(p.x - cx) > 0.055 and abs((p.y - 0.02) * 0.9 + (p.z - 0.12)) < 0.022:
                return ORANGE
            return TEAL
        cuts = [level(0.058), level(0.115), ((0, -0.055, 0), (0, 1, 0)), ((0, 0.02, 0.142), slope), ((0, 0.02, 0.098), slope), ((cx - 0.055, 0, 0), (1, 0, 0)), ((cx + 0.055, 0, 0), (1, 0, 0))]
        D.on_leg(leg, sleeve("Paint_%sShoe" % leg, D.legs[leg], None, 0.205, 0.022, tone, cuts, lambda p: 1.55 if p.z < 0.0585 else 1.0))
        D.on_leg(leg, sleeve("Paint_%sSock" % leg, D.legs[leg], 0.17, 0.315, 0.013, lambda p: TEAL if 0.262 < p.z < 0.285 else WHITE, [level(0.262), level(0.285)], lambda p: 1.0 + 0.8 * smoothstep(0.285, 0.300, p.z)))
    # The stopwatch, on a red cord.
    cord = smooth_loop(body_loop(body, (0, -0.25), lambda a: 0.935 - 0.135 * (0.5 + 0.5 * math.cos(a)) ** 3, 0.012), 2)
    front = min(cord, key=lambda q: q.y if abs(q.x) < 0.05 else 9)
    hit, n = surface_point(body, (0, -1.0, 0.665), (0, 0, 0.665))
    n = (n + Vector((0, -0.6, 0.35))).normalized()
    c = hit + n * 0.030
    up = (Vector((0, 0, 1)) - n * n.z).normalized()
    side = up.cross(n)
    STEEL = (0.80, 0.82, 0.88)

    def watch(bm, col):
        _colored(bm, col, RED, lambda: loop_tube(bm, cord, 0.012))
        _dtube(bm, col, [front, (front + c + up * 0.11) / 2 + n * 0.012, c + up * 0.118], 0.012, RED, 6)
        _colored(bm, col, STEEL, lambda: add_lathe(bm, c - n * 0.030, n, [(0, 1e-4), (0, 0.085), (0.012, 0.098), (0.038, 0.098), (0.050, 0.088), (0.050, 0.076), (0.044, 0.074)], 26))
        _colored(bm, col, WHITE, lambda: add_lathe(bm, c - n * 0.030, n, [(0.040, 0.076), (0.045, 0.075), (0.045, 1e-4)], 26))
        _colored(bm, col, STEEL, lambda: add_lathe(bm, c + up * 0.092, up, [(0, 0.022), (0.022, 0.022), (0.024, 0.030), (0.038, 0.030), (0.040, 1e-4)], 14))
        for i in range(4):
            a = math.tau * i / 4
            d = up * math.cos(a) + side * math.sin(a)
            _dtube(bm, col, [c + n * 0.017 + d * 0.052, c + n * 0.017 + d * 0.068], 0.0062, INK, 5)
        d = up * math.cos(0.7) + side * math.sin(0.7)
        _dtube(bm, col, [c + n * 0.021 - d * 0.014, c + n * 0.021 + d * 0.052], 0.0070, RED, 5)
    D.add(part("Paint_Watch", watch))

    # A crest of sharp spines, and a whole teasel head at the end of the tail.
    def crest(bm, col):
        for y, z, L in ((-0.56, 1.50, 0.20), (-0.45, 1.53, 0.27), (-0.33, 1.53, 0.31), (-0.21, 1.48, 0.31), (-0.10, 1.37, 0.27), (-0.03, 1.22, 0.23)):
            hit, nn = surface_point(body, (0, y, z + 0.6), (0, y, z - 0.6))
            petal(bm, col, hit - nn * 0.05, nn + Vector((0, 0.55, 0.35)), L + 0.05, 0.066, 0.040, Vector((0, 1, -0.3)), (0.99, 0.93, 0.76), (0.72, 0.56, 0.90), 0.10)
    D.add(part("Paint_Crest", crest))
    at = D.tail_at()
    axis = Vector((0, 0.55, 0.62)).normalized()

    def flower(bm, col):
        LILAC, STRAW = (0.72, 0.56, 0.90), (0.99, 0.93, 0.76)
        c0 = at + axis * 0.055
        _colored(bm, col, lambda q: LILAC if abs((q - c0).dot(axis) - 0.01) < 0.030 else (0.93, 0.80, 0.52), lambda: add_ball(bm, c0, axis, 0.088, 14, 14, 1.45))
        _a, e1, e2 = perp_basis(axis, Vector((1, 0, 0)))
        for i in range(76):
            u = 1 - 2 * (i + 0.5) / 76
            a = i * 2.399963
            q = (e1 * math.cos(a) + e2 * math.sin(a)) * math.sqrt(1 - u * u)
            tone = LILAC if abs(u * 0.127 - 0.01) < 0.034 else STRAW
            spine(bm, col, c0 + axis * u * 0.125 + q * 0.086, q + axis * (0.55 + u * 0.4), 0.052, 0.0115, tone, tuple(min(1, k * 1.12) for k in tone))
        for i in range(6):
            a = math.tau * i / 6
            q = e1 * math.cos(a) + e2 * math.sin(a)
            petal(bm, col, c0 - axis * 0.115, q - axis * 0.10, 0.155, 0.017, 0.012, axis, (0.55, 0.68, 0.36), (0.80, 0.86, 0.52), 0.55)
    D.tail_top(part("Paint_TailTeasel", flower))
    # The face: brows down and mouth set… and once she's had some fun, brows up and a real smile.
    for nm, s in (("L", -1), ("R", 1)):
        D.add(stroke("Ink_BrowStern" + nm, body, face, along_u(lambda d: (s * d, 0.075 + 0.068 * (d - 24) / 34), 24, 58, 16), 0.0170))
        D.add(stroke("Ink_BrowHappy" + nm, body, face, along_u(lambda d: (s * d, 0.090 + 0.022 * math.sin(math.pi * (d - 28) / 28)), 28, 56, 14), 0.0140))
    D.add(stroke("Ink_MouthStern", body, face, along_u(lambda d: (d, -0.185 + 0.022 * max(0, d / 40) ** 2 - 0.008 * math.cos(d / 14)), -30, 40, 28)))
    D.add(stroke("Ink_MouthHappy", body, face, along_u(lambda d: (d, -0.205 + 0.085 * abs(d / 44) ** 1.9), -44, 44, 32)))
    D.save("teasel")


# ---- Sundew: fast asleep, and somehow winning ----

def sundew():
    D = Base("swim_dino")
    body, face = D.body, D.face
    PAD, PAD2 = (0.33, 0.62, 0.36), (0.55, 0.80, 0.45)
    up = Vector((-0.10, -0.05, 1)).normalized()
    T = leaning((0.0, -0.40, 1.262), up)

    def pad(bm, col):   # the lily pad, notched at the side
        n0 = math.radians(48)

        def make(a, t):
            d = math.atan2(math.sin(a - n0), math.cos(a - n0))
            r = max(0.004, 0.345 * t * (1 - 0.62 * math.exp(-(d / 0.13) ** 2)) * (1 + 0.02 * math.sin(5 * a)))
            return T((math.sin(a) * r, -math.cos(a) * r, 0.018 - 0.055 * t * t + 0.166 * max(0.0, t - 0.72)))

        def tone(v, a, t):
            v[col] = (PAD2 if (abs(math.sin(4.5 * a)) < 0.10 and 0.10 < t < 0.86) or t > 0.93 else PAD) + (1.0,)
        round_sheet(bm, make, 110, 10, 0.022, tone)
        c = Vector(T((0.135, 0.07, 0.03)))      # the lotus
        for ring, (n, out, L, W) in enumerate(((8, 0.95, 0.125, 0.034), (7, 0.55, 0.125, 0.032), (5, 0.22, 0.110, 0.028))):
            for i in range(n):
                a = math.tau * (i + 0.5 * ring) / n
                o = Vector((math.cos(a), math.sin(a), 0))
                petal(bm, col, c + o * 0.012, up + o * out * 1.4, L, W, 0.014, up.cross(o), (0.94, 0.42, 0.62), (1.0, 0.86, 0.92))
        ball_at(bm, col, c + up * 0.045, 0.026, (1.0, 0.82, 0.35))
    D.add(part("Paint_Pad", pad))

    def frog(bm, col):   # her coach
        c = Vector(T((-0.125, -0.115, 0.022)))
        G, B = (0.62, 0.85, 0.32), (0.97, 0.97, 0.80)
        _colored(bm, col, lambda q: B if (q - c).y < -0.036 and (q - c).z < 0.040 else G, lambda: add_ball(bm, c + up * 0.032, up, 0.056, 18, 12, 0.78))
        for s in (-1, 1):
            ball_at(bm, col, c + Vector((s * 0.030, -0.020, 0.080)), 0.021, G)
            _colored(bm, col, INK, lambda: add_ball(bm, c + Vector((s * 0.030, -0.037, 0.082)), Vector((0, -1, 0.1)), 0.0125, 10, 6, 0.5))
            ball_at(bm, col, c + Vector((s * 0.052, 0.004, 0.012)), 0.027, G, 0.7)
            ball_at(bm, col, c + Vector((s * 0.028, -0.050, 0.004)), 0.014, G, 0.6)
    D.add(part("Paint_Frog", frog))

    def hairs(bm, col):   # sundew hairs down her back, each holding a drop of dew
        rnd = random.Random(4)
        spots = [((0, 0.6, z), (0, -0.36, z), 0.115) for z in (1.12, 1.0, 0.88, 0.76)]
        spots += [((x, y, 1.6), (x * 0.9, y, 0.3), 0.13 - 0.05 * abs(x)) for x, y in ((0, -0.02), (0.13, 0.06), (-0.13, 0.06), (0, 0.15), (0.14, 0.25), (-0.14, 0.25), (0, 0.34), (0.11, 0.44), (-0.11, 0.44), (0, 0.53))]
        for o, t, L in spots:
            hit, n = surface_point(body, Vector(o), Vector(t))
            lean = (n + Vector((rnd.uniform(-.15, .15), 0.30, 0.25))).normalized()
            pts = [hit - n * 0.01 + lean * L * u + Vector((0, -0.45, 0.35)) * L * 0.55 * u * u for u in [i / 5 for i in range(6)]]
            _dtube(bm, col, pts, 0.0095, (0.93, 0.36, 0.48), 6)
            ball_at(bm, col, pts[-1], 0.031, (1.0, 0.50, 0.62))
            ball_at(bm, col, pts[-1] + Vector((0.014, -0.012, 0.018)), 0.011, WHITE, segs=8, rings=5)
    D.add(part("Paint_Hairs", hairs))
    # A small, dreamy smile, and her eyes shut in two soft curves.
    D.add(stroke("Ink_Mouth", body, face, along_u(lambda d: (d, -0.140 + 0.030 * (d / 26) ** 2), -26, 26, 24)))
    D.add(*blushes(body, face, 58, -0.125, (0.96, 0.56, 0.62)))
    for nm, s in (("L", -1), ("R", 1)):
        f = lambda u: (s * (42 + 19 * u), 0.012 - 0.052 * (1 - u * u) + 0.012 * u)
        D.add(stroke("Ink_Sleep" + nm, body, face, along_u(f, -1, 1, 24), 0.0165))
        for i, (u, d, h) in enumerate(((0.35, 4, -0.040), (0.68, 8, -0.034), (0.98, 11, -0.020))):
            a = f(u)
            D.add(stroke("Ink_SleepLash%s%d" % (nm, i), body, face, along_u(lambda t: (a[0] + s * d * t, a[1] + h * t), 0, 1, 10), 0.0125))
    D.save("sundew")


ALL = {"burr": burr, "nettle": nettle, "teasel": teasel, "sundew": sundew}
only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
for nm in (only[0] if only else ALL):
    ALL[nm]()
