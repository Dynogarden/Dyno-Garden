"""Concept only (not in the game): two ideas each for a Swim rival (Nettle,
Sundew) and a Run rival (Teasel, Burr). Makes just what each one wears and
its face, fitted over the game's own swim dino / run dino; show_concept.gd
puts the two together. Uses the helpers from concepts/rival/make_concept.py.
Run: blender -b --factory-startup --python concepts/run_swim_rivals/make_concept.py
     (-- --only=nettle,burr)"""
import os, random, sys
MINE = os.path.dirname(os.path.abspath(__file__))
_old = os.path.join(MINE, "..", "rival", "make_concept.py")
_src = open(_old, encoding="utf-8").read()
__file__ = os.path.abspath(_old)
exec(compile(_src[:_src.index("only = [a.split")], _old, "exec"))
OUT = os.path.join(MINE, "models")
os.makedirs(OUT, exist_ok=True)
MODELS = os.path.join(MINE, "..", "..", "godot", "models")

NAVY, GOLD, CREAM, WHITE = (0.13, 0.15, 0.33), (0.97, 0.72, 0.22), (1.0, 0.94, 0.82), (1.0, 0.99, 0.97)
TEAL, RED, INK = (0.16, 0.62, 0.62), (0.86, 0.27, 0.27), (0.05, 0.04, 0.08)


def part(name, build, mat="Scenery"):
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    build(bm, col)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm)
    use_colors(o)
    material(o, mat)
    return o


def ball_at(bm, col, c, r, color, squash=1.0, axis=(0, 0, 1)):
    _colored(bm, col, color, lambda: add_ball(bm, Vector(c), Vector(axis), r, 20, 12, squash))


def petal(bm, col, root, d, L, W, T, sweep, color, tip=None, curl=0.0):
    """A soft tuft or petal (the same shape as Thistle's), any color."""
    before = set(bm.verts)
    plume(bm, col, Vector(root), Vector(d), L, W, T, Vector(sweep), curl)
    d = Vector(d).normalized()
    for v in bm.verts:
        if v not in before:
            t = max(0.0, min(1.0, (v.co - Vector(root)).dot(d) / L))
            c = color if tip is None else tuple(a + (b - a) * smoothstep(0.35, 0.95, t) for a, b in zip(color, tip))
            v[col] = tuple(c) + (1.0,)


def spine(bm, col, root, d, L, r, color, tip, lean=Vector((0, 0, 0))):
    """A small sharp spine (cheap: a burr has dozens)."""
    d = Vector(d).normalized()
    _a, e1, e2 = perp_basis(d, Vector((1, 0, 0)) if abs(d.x) < 0.9 else Vector((0, 1, 0)))
    loops = []
    for t, w in ((0, 0.8), (0.3, 1.0), (0.7, 0.62), (1.0, 0.08)):
        ring = []
        for k in range(7):
            v = bm.verts.new(Vector(root) + d * L * t + lean * L * t * t + (e1 * math.cos(math.tau * k / 7) + e2 * math.sin(math.tau * k / 7)) * r * w)
            v[col] = tuple(a + (b - a) * t for a, b in zip(color, tip)) + (1.0,)
            ring.append(v)
        loops.append(ring)
    for a, b in zip(loops, loops[1:]):
        for k in range(7):
            bm.faces.new((a[k], a[(k + 1) % 7], b[(k + 1) % 7], b[k]))
    bm.faces.new(loops[0][::-1])
    bm.faces.new(loops[-1])


def sheet_ring(bm, col, make, n, rows, thick, color):
    """A round sheet: make(angle, 0 inner … 1 outer) → a point; color(angle, t)."""
    layers = []
    for off in (thick / 2, -thick / 2):
        grid = []
        for j in range(rows + 1):
            t = j / rows
            ring = []
            for i in range(n):
                a = math.tau * i / n
                p = Vector(make(a, t))
                q, w = Vector(make(a + 0.01, t)), Vector(make(a, t + 0.01))
                nn = (q - p).cross(w - p).normalized()
                v = bm.verts.new(p + nn * off)
                v[col] = tuple(color(a, t)) + (1.0,)
                ring.append(v)
            grid.append(ring)
        layers.append(grid)
    top, bot = layers
    for j in range(rows):
        for i in range(n):
            k = (i + 1) % n
            bm.faces.new((top[j][i], top[j][k], top[j + 1][k], top[j + 1][i]))
            bm.faces.new((bot[j][i], bot[j + 1][i], bot[j + 1][k], bot[j][k]))
    for j in (0, rows):
        for i in range(n):
            k = (i + 1) % n
            bm.faces.new((top[j][i], top[j][k], bot[j][k], bot[j][i]))


def tilt(center, up):
    """Turns a point built round (0, 0, 0) standing up into one round center, leaning."""
    m = Vector((0, 0, 1)).rotation_difference(Vector(up).normalized()).to_matrix()
    c = Vector(center)
    return lambda p: c + m @ Vector(p)


def face_ray(face, deg, h):
    c = Vector((0, face.cy, face.z + h))
    return c + face.way(deg) * 1.2, c


def on_face(body, face, deg, h):
    o, t = face_ray(face, deg, h)
    return surface_point(body, o, t)


def stroke(name, body, face, pts, r=0.0125):
    return ink_line(name, body, [face_ray(face, d, h) for d, h in pts], r)


def line(f, a, b, n=26):
    return [f(a + (b - a) * i / (n - 1)) for i in range(n)]


def skin_loop(body, face, h_of, out, r_in=0.0):
    """Points all round the head, resting on the skin."""
    P = []
    for i in range(72):
        d = 360 * i / 72
        P.append(face.at_skin(d, h_of(d), out))
    return P


def _at_skin(self, deg, h, out):
    r = max(self.skin_r(deg, h), 0.05)
    return Vector((0, self.cy, self.z + h)) + self.way(deg) * (r + out)


FaceCurve.at_skin = _at_skin


def smooth_loop(P, times=3):
    for _ in range(times):
        P = [(P[i - 1] + P[i] * 2 + P[(i + 1) % len(P)]) / 4 for i in range(len(P))]
    return P


def band(name, face, h_of, half, thick, colors):
    """A cloth band round the head: rows of loops, colors(q) with q -1 … 1 across it."""
    rows = [smooth_loop(skin_loop(None, face, lambda d, q=q: h_of(d) + q * half, 0.012 + thick * (1 - q ** 4)), 4) for q in [i / 5 - 1 for i in range(11)]]

    def make(bm, col):
        V = [[bm.verts.new(p) for p in row] for row in rows]
        for j, row in enumerate(V):
            for v in row:
                v[col] = tuple(colors(j / 5 - 1)) + (1.0,)
        for a, b in zip(V, V[1:]):
            for i in range(72):
                k = (i + 1) % 72
                bm.faces.new((a[i], a[k], b[k], b[i]))
        inner = [[bm.verts.new(p + (Vector((0, face.cy, p.z)) - p).normalized() * 0.03) for p in row] for row in (rows[0], rows[-1])]
        for row, edge in zip(inner, (V[0], V[-1])):
            for v in row:
                v[col] = tuple(colors(1.0)) + (1.0,)
            for i in range(72):
                k = (i + 1) % 72
                bm.faces.new((edge[i], edge[k], row[k], row[i]))
    return part(name, make)


def body_loop(body, c, z_of, out, reach=1.0, n=64):
    P = []
    for i in range(n):
        a = math.tau * i / n
        z = z_of(a)
        d = Vector((math.sin(a), -math.cos(a), 0))
        t = Vector((c[0], c[1], z))
        hit, nn = surface_point(body, t + d * reach, t)
        P.append(hit + nn * out)
    return P


def sleeve(name, leg, z0, z1, out, color, bump=None):
    """A sock or shoe: the leg's own shape between two heights, a little fatter."""
    bm = bmesh.new()
    bm.from_mesh(leg.data)
    bm.transform(leg.matrix_world)
    for layer in list(bm.verts.layers.float_color.values()) + list(bm.verts.layers.color.values()):
        if hasattr(layer, "name"):
            try:
                bm.verts.layers.float_color.remove(layer)
            except Exception:
                bm.verts.layers.color.remove(layer)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    for z, clear_out in ((z1, True), (z0, False)):
        if z is None:
            continue
        geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=clear_out, clear_inner=not clear_out)
    bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=5, use_grid_fill=True)   # (fine enough to paint crisp stripes on)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.normal_update()
    col = bm.verts.layers.float_color.new("Col")
    way = {v: v.normal.copy() for v in bm.verts}
    for _ in range(14):                       # (evened out, so it doesn't pucker where the foot meets the shin)
        way = {v: (n * 2 + sum((way[e.other_vert(v)] for e in v.link_edges), Vector())).normalized() for v, n in way.items()}
    base = {v: (v.co.copy(), way[v]) for v in bm.verts}
    rim = [e for e in bm.edges if len(e.link_faces) == 1]
    ext = bmesh.ops.extrude_edge_only(bm, edges=rim)
    inner = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    for v in inner:
        v[col] = tuple(color(v.co)) + (1.0,)
    for v, (p, n) in base.items():
        k = out * (bump(p) if bump else 1.0)
        v.co = p + n * k
        if v.co.z < 0.004:
            v.co.z = 0.004
        v[col] = tuple(color(p)) + (1.0,)
    edge = set(inner) | {v for e in rim if e.is_valid for v in e.verts}
    for _ in range(10):
        bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if v not in edge and v.co.z > 0.03], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in base:                            # (painted last, where each point ended up: crisp stripes)
        v[col] = tuple(color(v.co)) + (1.0,)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = bm_object(name, bm)
    use_colors(o)
    material(o, "Scenery")
    return o


def load(species):
    global HEAD
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, species + ".glb"))
    for o in list(bpy.data.objects):
        if o.name.startswith("Acc_"):
            bpy.data.objects.remove(o, do_unlink=True)
    ob = {o.name: o for o in bpy.data.objects}
    body = ob["Body"]
    if body.data.shape_keys:
        body.shape_key_clear()
    HEAD = Vector((RUN if species == "run_dino" else SWIM)["head"])
    bpy.context.view_layer.update()
    return ob, body, FaceCurve(body, species)


def save(name, parts):
    root = empty("Extras", (0, 0, 0))
    for o in list(bpy.data.objects):
        if o not in parts and o is not root:
            bpy.data.objects.remove(o, do_unlink=True)
    for p in parts:
        parent_keep(p, root)
    export(root, name + ".glb")


def fang(name, body, face, deg, h, down=True, L=0.05, r=0.022):
    q, n = on_face(body, face, deg, h)
    s = -1 if down else 1
    low, nl = on_face(body, face, deg, h + s * L)
    f = cone(name, (0, 0, 0), tuple(low + nl * 0.012 - q), r, location=q)
    paint(f, solid(WHITE))
    material(f, "Scenery")
    return f


def blush(body, face, deg, h, color, w=0.062, t=0.036):
    out = []
    for s in (-1, 1):
        hit, n = on_face(body, face, s * deg, h)
        fwd = (Vector((0, -1, 0)) - n * -n.y).normalized()
        up = n.cross(fwd)
        up = up if up.z > 0 else -up
        out.append(patch("Plain_Blush%d" % s, body, hit, n, fwd, up, [(w * math.cos(q), t * math.sin(q)) for q in [i / 12 * math.tau for i in range(12)]], color, 0.005, 0.014))
    return out


def barnacle(bm, col, hit, n, r):
    _colored(bm, col, (0.93, 0.89, 0.86), lambda: add_lathe(bm, hit - n * 0.01, n, [(0, r), (r * 0.5, r * 0.92), (r * 1.0, r * 0.62), (r * 1.05, r * 0.45), (r * 0.8, r * 0.36), (r * 0.8, 1e-4)], 14))
    _colored(bm, col, (0.42, 0.30, 0.38), lambda: add_ball(bm, hit + n * r * 0.78, n, r * 0.36, 10, 6, 0.4))


# ---- Nettle: the pirate captain of the swim lanes ----

def nettle():
    ob, body, face = load("swim_dino")
    parts = []
    # The hat: a navy tricorn with a gold edge, her fin ears poking up through the brim.
    R, rc, L = 0.330, 0.165, 0.150
    T = tilt((0.0, -0.425, 1.232), (0.07, -0.10, 1))

    def brim(a, t):
        fold = 0.5 - 0.5 * math.cos(3 * a)
        r = rc * 0.9 + (R * (1 + 0.24 * math.cos(3 * a)) - rc * 0.9) * t - 0.055 * fold * t * t
        return T((math.sin(a) * r, -math.cos(a) * r, 0.012 + L * fold * t ** 1.7 - 0.012 * (1 - fold) * t))

    def hat(bm, col):
        sheet_ring(bm, col, brim, 120, 12, 0.016, lambda a, t: NAVY)
        _colored(bm, col, NAVY, lambda: add_lathe(bm, T((0, 0, 0)), Vector((0.07, -0.10, 1)), [(0, rc), (0.075, rc * 1.0), (0.13, rc * 0.90), (0.165, rc * 0.66), (0.18, rc * 0.32), (0.184, 1e-4)], 36))
        _colored(bm, col, GOLD, lambda: add_lathe(bm, T((0, 0, 0)), Vector((0.07, -0.10, 1)), [(0.028, rc + 0.002), (0.030, rc + 0.012), (0.056, rc + 0.012), (0.058, rc + 0.001)], 36))
        edge = [Vector(brim(math.tau * i / 120, 1.0)) for i in range(121)]
        _dtube(bm, col, edge, 0.014, GOLD, 8)
    parts.append(part("Paint_Hat", hat))
    # A scallop shell pinned to the front of the crown.
    p = Vector(T((0, -rc + 0.004, 0.066)))
    n = Vector((0, -1, 0.10)).normalized()
    up = (Vector((0.07, -0.10, 1)) - n * Vector((0.07, -0.10, 1)).dot(n)).normalized()
    side = n.cross(up)

    def badge(bm, col):
        for i in range(7):
            b = math.radians(-69 + 23 * i)
            d = up * math.cos(b) + side * math.sin(b)
            petal(bm, col, p + n * 0.006, d + n * 0.05, 0.105 - 0.014 * abs(i - 3) / 3, 0.021, 0.016, side, (1.0, 0.66, 0.60), (1.0, 0.95, 0.90))
        ball_at(bm, col, p + n * 0.020, 0.019, WHITE)
    parts.append(part("Paint_Badge", badge))
    # The eyepatch: one for each eye (it changes sides from race to race).
    for nm, s in (("R", 1), ("L", -1)):
        half = [(22, .055), (41, .105), (62, .070), (58, -.055), (42, -.125), (26, -.060)]
        half = [(s * d, h) for d, h in half]
        loop = face.outline(half if s > 0 else half[::-1], 0.012, 3)
        strap = smooth_loop(skin_loop(body, face, lambda d: 0.095 - s * 0.085 * math.sin(math.radians(d)), 0.006), 3)

        def eyepatch(bm, col):
            _colored(bm, col, INK, lambda: eyewear_plate(bm, face, loop, 0.012, -0.012))
            _colored(bm, col, (0.13, 0.11, 0.17), lambda: eyewear_tube(bm, [face.at(d, h, 0.004) for d, h in loop], [face.way(d) for d, h in loop], 0.010, 0.012, 8))
            _dtube(bm, col, strap + strap[:1], 0.011, INK, 8)
        parts.append(part("Paint_Patch" + nm, eyepatch))
    # A big swaggering grin, one snaggle tooth sticking up out of it.
    m = lambda d: -0.165 + 0.112 * abs(d / 58) ** 1.9 + 0.022 * d / 58
    parts.append(stroke("Ink_Mouth", body, face, line(lambda d: (d, m(d)), -52, 60, 40)))
    for d in (-52, 60):
        parts.append(stroke("Ink_Crease%d" % d, body, face, line(lambda u: (d + (3 if d > 0 else -3) * math.sin(math.pi * u), m(d) - 0.026 + 0.052 * u), 0, 1, 10), 0.0105))
    parts.append(fang("Paint_Fang", body, face, -26, m(-26) - 0.004, down=False, L=0.052, r=0.023))
    # The ruff: a sea nettle's frills.
    N = tilt((0, -0.292, 0.650), (0, -0.30, 1))

    def ruff(bm, col):
        for k, (r1, dz, wav, ph) in enumerate(((0.330, -0.045, 0.026, 0.0), (0.282, 0.016, 0.024, 0.5))):
            def make(a, t):
                r = 0.145 + (r1 - 0.145) * t
                w = 14 * a + ph * math.pi
                return N((math.sin(a) * r * (1 + 0.035 * t * math.cos(w)), -math.cos(a) * r * (1 + 0.035 * t * math.cos(w)), dz * (0.4 + 0.6 * t) + wav * t * math.sin(w)))
            sheet_ring(bm, col, make, 320, 14, 0.016, lambda a, t: (1.0, 0.62, 0.42) if t > 0.80 else CREAM)
    parts.append(part("Paint_Ruff", ruff))

    def barn(bm, col):
        for o, t, r in (((0.62, 0.16, 0.95), (0, 0.16, 0.45), 0.040), ((0.68, 0.25, 0.80), (0, 0.24, 0.42), 0.029), ((0.66, 0.10, 0.80), (0, 0.10, 0.42), 0.023),
                        ((-0.66, 0.36, 0.9), (0, 0.33, 0.42), 0.036), ((-0.70, 0.27, 0.8), (0, 0.26, 0.42), 0.024)):
            barnacle(bm, col, *surface_point(body, Vector(o), Vector(t)), r)
    parts.append(part("Paint_Barnacles", barn))
    save("nettle", parts)


# ---- Sundew: half asleep, and somehow winning ----

def sleepy_eyes(body, face):
    """Eyes shut in two soft curves, with lashes (the show script hides her own)."""
    out = []
    for s in (-1, 1):
        f = lambda u: (s * (42 + 19 * u), 0.012 - 0.052 * (1 - u * u) + 0.012 * u)
        out.append(stroke("Ink_Sleep%d" % s, body, face, line(f, -1, 1, 24), 0.0165))
        for i, (u, d, h) in enumerate(((0.35, 4, -0.040), (0.68, 8, -0.034), (0.98, 11, -0.020))):
            a = f(u)
            out.append(stroke("Ink_SleepLash%d%d" % (s, i), body, face, line(lambda t: (a[0] + s * d * t, a[1] + h * t), 0, 1, 10), 0.0125))
    return out


def sundew():
    ob, body, face = load("swim_dino")
    parts = sleepy_eyes(body, face)
    PAD, PAD2 = (0.33, 0.62, 0.36), (0.55, 0.80, 0.45)
    up = Vector((-0.10, -0.05, 1)).normalized()
    T = tilt((0.0, -0.40, 1.262), up)

    # A lily pad for a hat, notched at the side, a lotus and a small frog on it.
    def pad(bm, col):
        n0 = math.radians(48)

        def make(a, t):
            d = math.atan2(math.sin(a - n0), math.cos(a - n0))
            r = 0.345 * t * (1 - 0.62 * math.exp(-(d / 0.13) ** 2)) * (1 + 0.02 * math.sin(5 * a))
            return T((math.sin(a) * max(r, 0.004), -math.cos(a) * max(r, 0.004), 0.018 - 0.055 * t * t + 0.075 * max(0.0, t - 0.72) / 0.28 * 0.62))

        def color(a, t):
            vein = abs(math.sin(4.5 * a)) < 0.10 and 0.10 < t < 0.86
            return PAD2 if vein or t > 0.93 else PAD
        sheet_ring(bm, col, make, 160, 14, 0.022, color)
    parts.append(part("Paint_Pad", pad))

    def lotus(bm, col):
        c = Vector(T((0.135, 0.07, 0.03)))
        for ring, (n, lean, L, W) in enumerate(((8, 0.95, 0.125, 0.034), (7, 0.55, 0.125, 0.032), (5, 0.22, 0.110, 0.028))):
            for i in range(n):
                a = math.tau * (i + 0.5 * ring) / n
                o = Vector((math.cos(a), math.sin(a), 0))
                petal(bm, col, c + o * 0.012, up + o * lean * 1.4, L, W, 0.014, up.cross(o), (0.94, 0.42, 0.62), (1.0, 0.86, 0.92))
        ball_at(bm, col, c + up * 0.045, 0.026, (1.0, 0.82, 0.35))
    parts.append(part("Paint_Lotus", lotus))

    def frog(bm, col):
        c = Vector(T((-0.125, -0.115, 0.022)))
        G, B = (0.62, 0.85, 0.32), (0.97, 0.97, 0.80)
        _colored(bm, col, lambda p: B if (p - c).y < -0.036 and (p - c).z < 0.040 else G, lambda: add_ball(bm, c + up * 0.032, up, 0.056, 22, 14, 0.78))
        for s in (-1, 1):
            ball_at(bm, col, c + Vector((s * 0.030, -0.020, 0.080)), 0.021, G)
            _colored(bm, col, INK, lambda: add_ball(bm, c + Vector((s * 0.030, -0.037, 0.082)), Vector((0, -1, 0.1)), 0.0125, 12, 8, 0.5))
            ball_at(bm, col, c + Vector((s * 0.052, 0.004, 0.012)), 0.027, G, 0.7)
            ball_at(bm, col, c + Vector((s * 0.028, -0.050, 0.004)), 0.014, G, 0.6)
    parts.append(part("Paint_Frog", frog))

    # Sundew hairs, each holding a drop of dew: down the back of the neck, along the back.
    def hairs(bm, col):
        rnd = random.Random(4)
        spots = [((0, 0.6, z), (0, -0.36, z), 0.115) for z in (1.12, 1.0, 0.88, 0.76)]
        spots += [((x, y, 1.6), (x * 0.9, y, 0.3), 0.13 - 0.05 * abs(x)) for x, y in ((0, -0.02), (0.13, 0.06), (-0.13, 0.06), (0, 0.15), (0.14, 0.25), (-0.14, 0.25), (0, 0.34), (0.11, 0.44), (-0.11, 0.44), (0, 0.53))]
        for o, t, L in spots:
            hit, n = surface_point(body, Vector(o), Vector(t))
            lean = (n + Vector((rnd.uniform(-.15, .15), 0.30, 0.25))).normalized()
            curl = Vector((0, -0.45, 0.35))
            pts = [hit - n * 0.01 + lean * L * u + curl * L * 0.55 * u * u for u in [i / 7 for i in range(8)]]
            _dtube(bm, col, pts, 0.0095, (0.93, 0.36, 0.48), 8)
            ball_at(bm, col, pts[-1], 0.031, (1.0, 0.50, 0.62))
            ball_at(bm, col, pts[-1] + Vector((0.014, -0.012, 0.018)), 0.011, WHITE)
    parts.append(part("Paint_Hairs", hairs))
    # A small, dreamy smile.
    parts.append(stroke("Ink_Mouth", body, face, line(lambda d: (d, -0.140 + 0.030 * (d / 26) ** 2), -26, 26, 24)))
    parts += blush(body, face, 58, -0.125, (0.96, 0.56, 0.62))
    save("sundew", parts)


# ---- Teasel: every hundredth of a second counts ----

def shoe(ob, leg, upper, sole, accent, sock=None, top=0.30, swoosh=True):
    """A running shoe (and the sock above it)."""
    out = []
    cx = ob[leg].matrix_world.translation.x

    def c(p):
        if p.z < 0.058:
            return sole
        if p.y < -0.055 and p.z < 0.115:
            return sole      # the toe cap
        if swoosh and abs(p.x - cx) > 0.055 and abs((p.y - 0.02) * 0.9 + (p.z - 0.12)) < 0.022:
            return accent
        return upper
    out.append(sleeve("Paint_On%s_Shoe" % leg, ob[leg], None, 0.205, 0.022, c, lambda p: 1.55 if p.z < 0.058 else 1.0))
    if sock:
        out.append(sleeve("Paint_On%s_Sock" % leg, ob[leg], 0.17, top, 0.013, sock, lambda p: 1.0 + 0.8 * smoothstep(top - 0.045, top - 0.03, p.z)))
    return out


def teasel():
    ob, body, face = load("run_dino")
    parts = []
    ORANGE = (0.98, 0.55, 0.20)
    # Sweatband and wristbands: teal with a white stripe.
    stripe = lambda q: WHITE if abs(q) < 0.30 else TEAL
    parts.append(band("Paint_Band", face, lambda d: 0.135 + 0.045 * math.cos(math.radians(d)), 0.036, 0.016, stripe))
    for leg in ("LegFL", "LegFR"):
        base = ob[leg].matrix_world.translation
        a, b = base + Vector((0, -0.075, -0.105)), base + Vector((0, -0.125, -0.165))
        ax = (b - a).normalized()

        def wrist(bm, col):
            _colored(bm, col, TEAL, lambda: add_lathe(bm, a, ax, [(-0.002, 0.045), (0.002, 0.068), (0.044, 0.068), (0.048, 0.045)], 24))
            _colored(bm, col, WHITE, lambda: add_lathe(bm, a, ax, [(0.015, 0.060), (0.016, 0.0715), (0.031, 0.0715), (0.032, 0.060)], 24))
        parts.append(part("Paint_On%s_Wrist" % leg, wrist))
    for leg in ("LegBL", "LegBR"):
        parts += shoe(ob, leg, TEAL, WHITE, ORANGE, lambda p: TEAL if 0.262 < p.z < 0.285 else WHITE, 0.315)
    # The stopwatch, on a red cord.
    cord = smooth_loop(body_loop(body, (0, -0.25), lambda a: 0.935 - 0.135 * (0.5 + 0.5 * math.cos(a)) ** 3, 0.012), 2)
    front = min(cord, key=lambda p: p.y if abs(p.x) < 0.05 else 9)
    hit, n = surface_point(body, (0, -1.0, 0.665), (0, 0, 0.665))
    n = (n + Vector((0, -0.6, 0.35))).normalized()
    c = hit + n * 0.030
    up = (Vector((0, 0, 1)) - n * n.z).normalized()
    side = up.cross(n)

    def watch(bm, col):
        _dtube(bm, col, cord + cord[:1], 0.012, RED, 8)
        _dtube(bm, col, [front, (front + c + up * 0.11) / 2 + n * 0.012, c + up * 0.118], 0.012, RED, 8)
        _colored(bm, col, (0.80, 0.82, 0.88), lambda: add_lathe(bm, c - n * 0.030, n, [(0, 1e-4), (0, 0.085), (0.012, 0.098), (0.038, 0.098), (0.050, 0.088), (0.050, 0.076), (0.044, 0.074)], 36))
        _colored(bm, col, WHITE, lambda: add_lathe(bm, c - n * 0.030, n, [(0.040, 0.076), (0.045, 0.075), (0.045, 1e-4)], 36))
        _colored(bm, col, (0.80, 0.82, 0.88), lambda: add_lathe(bm, c + up * 0.092, up, [(0, 0.022), (0.022, 0.022), (0.024, 0.030), (0.038, 0.030), (0.040, 1e-4)], 18))
        for i in range(12):
            a = math.tau * i / 12
            d = up * math.cos(a) + side * math.sin(a)
            _dtube(bm, col, [c + n * 0.017 + d * 0.056, c + n * 0.017 + d * (0.068)], 0.0042 if i % 3 else 0.0062, INK, 6)
        d = up * math.cos(0.7) + side * math.sin(0.7)
        _dtube(bm, col, [c + n * 0.021 - d * 0.014, c + n * 0.021 + d * 0.056], 0.0055, RED, 6)
        ball_at(bm, col, c + n * 0.020, 0.011, RED)
    parts.append(part("Paint_Watch", watch))

    # A crest of sharp teasel spines, and a whole teasel head at the end of the tail.
    def crest(bm, col):
        for i, (y, z, L) in enumerate(((-0.56, 1.50, 0.20), (-0.45, 1.53, 0.27), (-0.33, 1.53, 0.31), (-0.21, 1.48, 0.31), (-0.10, 1.37, 0.27), (-0.03, 1.22, 0.23))):
            hit, nn = surface_point(body, (0, y, z + 0.6), (0, y, z - 0.6))
            petal(bm, col, hit - nn * 0.05, nn + Vector((0, 0.55, 0.35)), L + 0.05, 0.066, 0.040, Vector((0, 1, -0.3)), (0.99, 0.93, 0.76), (0.72, 0.56, 0.90), 0.10)
    parts.append(part("Paint_Crest", crest))
    tb = ob["TailBall"].matrix_world.translation.copy()
    axis = Vector((0, 0.55, 0.62)).normalized()

    def head(bm, col):
        c0 = tb + axis * 0.055
        _colored(bm, col, lambda p: (0.72, 0.56, 0.90) if abs((p - c0).dot(axis) - 0.01) < 0.030 else (0.93, 0.80, 0.52), lambda: add_ball(bm, c0, axis, 0.088, 24, 18, 1.45))
        for i in range(90):
            u = 1 - 2 * (i + 0.5) / 90
            a = i * 2.399963
            _a, e1, e2 = perp_basis(axis, Vector((1, 0, 0)))
            r = math.sqrt(1 - u * u)
            q = (e1 * math.cos(a) + e2 * math.sin(a)) * r
            p = c0 + axis * u * 0.125 + q * 0.086
            col_ = (0.72, 0.56, 0.90) if abs(u * 0.127 - 0.01) < 0.034 else (0.99, 0.93, 0.76)
            spine(bm, col, p, q + axis * (0.55 + u * 0.4), 0.052, 0.0105, col_, tuple(min(1, x * 1.12) for x in col_))
        for i in range(6):
            a = math.tau * i / 6
            _a, e1, e2 = perp_basis(axis, Vector((1, 0, 0)))
            q = e1 * math.cos(a) + e2 * math.sin(a)
            petal(bm, col, c0 - axis * 0.115, q - axis * 0.10, 0.155, 0.017, 0.012, axis, (0.55, 0.68, 0.36), (0.80, 0.86, 0.52), 0.55)
    parts.append(part("Paint_OnTail_Teasel", head))
    # The face: brows down, mouth set.
    for s in (-1, 1):
        parts.append(stroke("Ink_Brow%d" % s, body, face, line(lambda d: (s * d, 0.075 + 0.068 * (d - 24) / 34), 24, 58, 16), 0.0170))
    parts.append(stroke("Ink_Mouth", body, face, line(lambda d: (d, -0.185 + 0.022 * max(0, d / 40) ** 2 - 0.008 * math.cos(d / 14)), -30, 40, 28)))
    save("teasel", parts)


# ---- Burr: can't stand still ----

def burr_ball(bm, col, c, r, seed=0):
    ball_at(bm, col, c, r * 0.74, (0.50, 0.40, 0.24))
    for i in range(46):
        u = 1 - 2 * (i + 0.5) / 46
        a = i * 2.399963 + seed
        q = Vector((math.cos(a) * math.sqrt(1 - u * u), math.sin(a) * math.sqrt(1 - u * u), u))
        top = q.z > 0.62
        spine(bm, col, Vector(c) + q * r * 0.60, q, r * (0.80 if top else 0.62), r * 0.10, (0.85, 0.35, 0.68) if top else (0.62, 0.55, 0.30), (0.98, 0.62, 0.86) if top else (0.88, 0.84, 0.54), q.orthogonal() * (0.0 if top else 0.25))


def burr():
    ob, body, face = load("run_dino")
    parts = []

    # A mop of scruff that has never met a brush.
    def mop(bm, col):
        rnd = random.Random(11)
        for i in range(24):
            y = rnd.uniform(-0.60, -0.12)
            x = rnd.uniform(-0.15, 0.15)
            hit, nn = surface_point(body, (x, y, 2.1), (x * 0.9, y, 0.9))
            d = nn + Vector((x * 3.0 + rnd.uniform(-.45, .45), rnd.uniform(-.55, .55), rnd.uniform(0, .5)))
            L = rnd.uniform(0.19, 0.30)
            petal(bm, col, hit - nn * 0.05, d, L, 0.052, 0.040, Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), -0.4)), (0.50, 0.44, 0.25), (0.74, 0.68, 0.40), rnd.uniform(0.1, 0.55))
    parts.append(part("Paint_Mop", mop))

    # Burrs, stuck all over him.
    def stuck(bm, col):
        for k, (o, t, r) in enumerate((((0.9, 0.05, 0.95), (0, 0.02, 0.62), 0.072), ((-0.9, -0.02, 0.98), (0, 0.0, 0.70), 0.060), ((0.8, 0.40, 0.75), (0, 0.20, 0.55), 0.056),
                                     ((0.50, -0.20, 2.0), (0.17, -0.27, 1.2), 0.066), ((-0.9, 0.35, 0.65), (0, 0.18, 0.50), 0.066), ((-0.35, -0.55, 1.95), (-0.20, -0.40, 1.3), 0.050))):
            hit, nn = surface_point(body, Vector(o), Vector(t))
            burr_ball(bm, col, hit + nn * r * 0.45, r, k)
    parts.append(part("Paint_Burrs", stuck))
    tb = ob["TailBall"].matrix_world.translation.copy()
    parts.append(part("Paint_OnTail_Burr", lambda bm, col: burr_ball(bm, col, tb + Vector((0, 0.02, 0.02)), 0.150, 2)))
    # Odd socks: one pulled up, one falling down.
    st = lambda p: RED if int((p.z + 0.004) / 0.030) % 2 == 0 else WHITE
    parts.append(sleeve("Paint_OnLegBL_Sock", ob["LegBL"], None, 0.335, 0.015, st, lambda p: 1.0 + 0.8 * smoothstep(0.300, 0.312, p.z)))

    dots = lambda p: (1.0, 0.82, 0.32) if (p.z - 0.012) % 0.098 < 0.034 else (0.33, 0.53, 0.84)
    parts.append(sleeve("Paint_OnLegBR_Sock", ob["LegBR"], None, 0.235, 0.017, dots, lambda p: 1.0 + 0.75 * (0.5 + 0.5 * math.cos((p.z - 0.232) / 0.030 * math.pi * 1.0)) * smoothstep(0.130, 0.150, p.z)))

    # A bandage over the bridge of his nose.
    hit, nn = surface_point(body, (0, -0.86, 2.0), (0, -0.84, 1.0))
    fwd = Vector((1, 0, 0))
    upv = nn.cross(fwd).normalized()
    pill = [(0.100 * math.copysign(1, math.cos(q)) * abs(math.cos(q)) ** 0.45, 0.034 * math.copysign(1, math.sin(q)) * abs(math.sin(q)) ** 0.7) for q in [i / 20 * math.tau for i in range(20)]]
    fwd2 = (fwd * math.cos(0.35) + upv * math.sin(0.35)).normalized()
    up2 = nn.cross(fwd2).normalized()
    parts.append(patch("Plain_Bandage", body, hit, nn, fwd2, up2, pill, (0.98, 0.80, 0.62), 0.014, 0.010))
    parts.append(patch("Plain_Bandage2", body, hit, nn, fwd2, up2, [(x * 0.36, y * 0.82) for x, y in pill], (1.0, 0.92, 0.80), 0.019, 0.008))
    # A great big open grin with his tongue hanging out.
    hit, nn = on_face(body, face, 4, -0.170)
    fwd = Vector((1, 0, 0))
    fwd = (fwd - nn * fwd.dot(nn)).normalized()
    upv = nn.cross(fwd)
    upv = upv if upv.z > 0 else -upv
    grin = [(-0.150, 0.046, 1), (-0.075, 0.018), (0.0, 0.008), (0.075, 0.018), (0.150, 0.046, 1), (0.120, -0.022), (0.062, -0.066), (0.0, -0.078), (-0.062, -0.066), (-0.120, -0.022)]
    parts.append(patch("Plain_Grin", body, hit, nn, fwd, upv, grin, (0.34, 0.08, 0.14), 0.007, 0.012))
    G = curve([(p[0], p[1], 1) if len(p) > 2 else p for p in grin], 5)
    rays = []
    for p in G + G[:1]:
        w = hit + fwd * p.x + upv * p.y
        rays.append((w + nn * 0.25, w - nn * 0.05))
    m = meta_object("Ink_Grin", resolution=0.006)
    chain(m, [(tuple(sum((Vector(x) for x in [surface_point(body, o, t)[0]]), Vector()) + surface_point(body, o, t)[1] * 0.004), 0.0085) for o, t in rays])
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    parts.append(o)

    def tongue(bm, col):
        root = hit + fwd * 0.040 - upv * 0.036 + nn * 0.004
        petal(bm, col, root, -upv + nn * 0.42 + fwd * 0.10, 0.150, 0.046, 0.017, fwd, (0.96, 0.45, 0.55), (1.0, 0.62, 0.70))
    parts.append(part("Paint_Tongue", tongue))
    parts.append(fang("Paint_Tooth", body, face, -9, -0.158, down=True, L=0.034, r=0.022))
    for s in (-1, 1):   # brows up in the air
        parts.append(stroke("Ink_Brow%d" % s, body, face, line(lambda d: (s * d, 0.128 + 0.022 * math.sin(math.pi * (d - 28) / 28)), 28, 56, 14), 0.0130))
    save("burr", parts)


ALL = {"nettle": nettle, "sundew": sundew, "teasel": teasel, "burr": burr}
only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
for nm in (only[0] if only else ALL):
    ALL[nm]()
