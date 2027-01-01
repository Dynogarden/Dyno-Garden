"""Builds the top Power and Fly rivals (models/holly.glb, edelweiss.glb) from
their concepts (concepts/fly_power_rivals): the game's own triceratops or flyno
with what each one wears, their faces and tails. Run it after make_models.py
changes the triceratops's or flyno's body. With Blender:

    blender -b --factory-startup --python godot/tools/make_top_rivals.py
    (-- --only=holly)

then `godot --headless --path godot --import`. What they wear is joined into a
few parts, named for when it shows (Tune.LOOKS "before" / "after"): …_Worn
always, …_Was until they're fond of you, …_Now from then on, and …_Just only
for a moment (flying drops: "just"). Uses make_rivals.py's helpers."""
import copy, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_r = os.path.join(HERE, "make_rivals.py")
_s = open(_r, encoding="utf-8").read()
__file__ = _r
exec(compile(_s[:_s.index('ALL = {"burr"')], _r, "exec"))

BERRY = (0.88, 0.16, 0.20)
CANE_GREEN = (0.05, 0.60, 0.22)   # (brighter than her skin)
LEATHER, LEATHER2, BRASS = (0.50, 0.31, 0.20), (0.66, 0.45, 0.30), (0.90, 0.68, 0.30)


def slab(bm, col, f, nu, nv, thick, color):
    """A closed sheet: f(u -1 … 1, v 0 … 1) -> a point; color(u, v)."""
    lay = []
    e = 0.01
    for off in (thick / 2, -thick / 2):
        g = []
        for j in range(nv + 1):
            row = []
            for i in range(nu + 1):
                u, v = i / nu * 2 - 1, j / nv
                p = Vector(f(u, v))
                n = (Vector(f(u + e, v)) - Vector(f(u - e, v))).cross(Vector(f(u, v + e)) - Vector(f(u, v - e)))
                n = n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))
                q = bm.verts.new(p + n * off)
                q[col] = tuple(color(u, v)) + (1.0,)
                row.append(q)
            g.append(row)
        lay.append(g)
    a, b = lay
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((a[j][i], a[j][i + 1], a[j + 1][i + 1], a[j + 1][i]))
            bm.faces.new((b[j][i], b[j + 1][i], b[j + 1][i + 1], b[j][i + 1]))
    ring = [(0, i) for i in range(nu + 1)] + [(j, nu) for j in range(1, nv + 1)] + [(nv, i) for i in range(nu - 1, -1, -1)] + [(j, 0) for j in range(nv - 1, 0, -1)]
    for (j, i), (k, m) in zip(ring, ring[1:] + ring[:1]):
        bm.faces.new((a[j][i], b[j][i], b[k][m], a[k][m]))


def mix(a, b, t):
    return tuple(x + (y - x) * max(0.0, min(1.0, t)) for x, y in zip(a, b))


def basis(n, up=(0, 0, 1)):
    n = Vector(n).normalized()
    u = Vector(up) - n * Vector(up).dot(n)
    u = u.normalized() if u.length > 1e-3 else n.orthogonal().normalized()
    return n, u, u.cross(n)


def leaf(bm, col, root, d, n, L, W, color, edge, spiny=False, bend=0.25, thick=0.014):
    """A leaf from root along d, its face to n; spiny: a holly leaf's points."""
    d = Vector(d).normalized()
    n = Vector(n)
    n = (n - d * n.dot(d)).normalized()
    s = d.cross(n)

    def f(u, v):
        t = max(0.0, min(1.0, v))
        w = W * (math.sin(math.pi * min(0.985, 0.03 + t * 0.95) ** 0.85)) ** 0.7
        if spiny:
            x = (t * 3.5) % 1.0
            w *= 0.62 + 0.48 * x ** 1.5 if t < 0.97 else 0.6
        return Vector(root) + d * L * v + s * u * w + n * (abs(u) * w * 0.38 + L * bend * (v * (1 - v)) * 1.2 - L * bend * 0.5 * v * v)
    slab(bm, col, f, 4, 21 if spiny else 9, thick, lambda u, v: edge if abs(u) > 0.9 or abs(u) < 0.1 else color)


class Kind(Base):
    """The game's triceratops or flyno, ready to dress. leans: the second evolution it's in, all the way."""

    def __init__(self, species, eyes=1.0, leans=""):
        clear_scene()
        self.evo, self.leans = flyno_evolutions() if species == "flyno" else None, leans
        if not leans:
            self.make(species, eyes)
            return
        self.evo.get_ready(globals(), None)
        with self.evo.numbers(leans):
            self.make(species, eyes)

    def make(self, species, eyes):
        global HEAD, CURL, FRILL
        FRILL = None
        self.species = species
        trike = species == "triceratops"
        self.spec = copy.deepcopy(TRIKE_FACE if trike else FLY)
        self.spec["eye_size"] = self.spec["eye_size"] * eyes
        HEAD = Vector((0, -0.42, 1.05)) if trike else Vector(FLY["head"])
        CURL = CURLS.get(species, CURL_BABY)
        F = frame_of(species)
        self.body = dino_body(species)
        self.legs = {k: dino_leg("Leg" + k, (x, y, F["hip_z"]), species) for k, (x, y) in F["legs"].items()}
        self.tail = dino_tail(None if trike else self.spec)
        self.eyes = dino_eyes(self.body, self.spec)
        self.horns = dino_horns(self.body) if trike else []
        self.bare = self.body
        if trike:
            m = meta_object("Bare", resolution=BABY["res"])
            body_elements(m, species=species, bare=True)
            self.bare = to_mesh(m)
            bpy.context.view_layer.update()
            FRILL = BVHTree.FromObject(self.bare, bpy.context.evaluated_depsgraph_get())
        bpy.context.view_layer.update()
        self.face = FaceCurve(self.body, species)
        self.on_body = []

    def grown(self, name):
        """Something its second evolution grows (flyno_evolutions.py)."""
        return next(q for q in self.evo.parts_of(self.leans, self.body, self.tail) if q.name == name)

    def save(self, name):
        body, sp = self.body, self.species
        wings = []
        for side in ("L", "R"):
            wings += dino_wings(side, body, dict(BABY, **TRIKE["wings"]) if sp == "triceratops" else FLY)
        if self.leans:
            for w in wings:
                for v, q in zip(w.data.vertices, self.evo.wing_points(w, self.leans)):
                    v.co = q
        wob = dino_wobble(body, self.eyes)
        if self.bare is not body:
            bpy.data.objects.remove(self.bare, do_unlink=True)
        worn = in_few(self.on_body)
        add_curl_key(body)
        add_swing_keys(body, sp)
        bpy.context.view_layer.update()
        moves = swing_moves(sp)
        if sp == "triceratops":   # (what's pinned to the frill holds back with it as the head swings)
            skin = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
            moves = {k: (lambda f: lambda p: f(p, frill_weight(skin.find_nearest(p)[0])))(f) for k, f in moves.items()}
        for o in worn:
            follow_body_keys(o, body, moves)
        root = empty("Dino", (0, 0, 0))
        for p in [body, self.tail, wob] + list(self.legs.values()) + self.eyes + self.horns + wings + worn:
            if p is not None and p.parent is None:
                parent_keep(p, root)
        export(root, name + ".glb")


def shaped(name, q, colors, look):
    """One of flyno_evolutions.py's parts, all grown, as a part of its own."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in q.pts], [], q.faces)
    for f in me.polygons:
        f.use_smooth = True
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for c, k in zip(col.data, colors, strict=True):
        c.color = (*k, 1.0)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    use_colors(o)
    material(o, look)
    return o


def in_few(parts):
    """Everything worn, joined into a few meshes (quicker to draw): by kind
    (Paint_ / Plain_ / Ink_) and by when it shows: always, "Was" (names ending
    __a: until they're fond of you), "Now" (__b: from then on) or "Just" (__c: drops flying)."""
    groups = {}
    for o in parts:
        when = {"__a": "Was", "__b": "Now", "__c": "Just"}.get(o.name.split(".")[0][-3:], "Worn")
        groups.setdefault(o.name.split("_")[0] + "_" + when, []).append(o)
    out = []
    for name, objs in groups.items():
        for o in objs:   # (all with their colors kept the same way, or joining loses them)
            me = o.data
            old = me.color_attributes.active_color or me.color_attributes[0]
            at = [tuple(old.data[l.vertex_index if old.domain == "POINT" else l.index].color) for l in me.loops]
            while me.color_attributes:
                me.color_attributes.remove(me.color_attributes[0])
            new = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
            for d, c in zip(new.data, at):
                d.color = c
            me.color_attributes.active_color = new
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        objs[0].name = name
        use_colors(objs[0])
        out.append(objs[0])
    return out


def frill_at(body, deg, r):
    """A spot on the front of the frill."""
    q = math.radians(deg)
    x, z = r * math.cos(q), 1.02 + r * math.sin(q)
    return surface_point(body, (x, -2.0, z), (x, 0.4, z))


LASHES = ((46, 0.034), (17, 0.028))   # two fine ones: degrees up round the eye's outer edge, length


def lashes(D):
    """Fine lashes growing out of the eyes, part of the eye itself, so they
    blink and close with it (the owner's wish: subtle, and joined to the eye)."""
    skin = BVHTree.FromObject(D.body, bpy.context.evaluated_depsgraph_get())
    for eye in [e for e in D.eyes if e.name.startswith("Eye")]:
        M = eye.matrix_world.copy()
        s = 1 if M.translation.x > 0 else -1
        out = M.to_3x3() @ Vector((s, 0, 0))
        own = BVHTree.FromPolygons([M @ v.co for v in eye.data.vertices], [p.vertices[:] for p in eye.data.polygons])
        ys, zs = [v.co.y for v in eye.data.vertices], [v.co.z for v in eye.data.vertices]
        cy, cz, ry, rz = (max(ys) + min(ys)) / 2, (max(zs) + min(zs)) / 2, (max(ys) - min(ys)) / 2, (max(zs) - min(zs)) / 2
        m = meta_object("Lash", resolution=0.004)
        for deg, long in LASHES:
            a = math.radians(deg)
            root = Vector((0, cy + ry * 0.86 * math.cos(a), cz + rz * 0.86 * math.sin(a)))
            d = Vector((0, math.cos(a * 0.75), math.sin(a * 0.75)))
            path = []
            for i in range(9):
                t = i / 8
                p = M @ (root + d * (0.008 + long) * t + Vector((0, 0, 0.010 * t * t)))     # (curling up a little)
                hits = [h[0] for h in (b.ray_cast(p + out * 0.4, -out) for b in (skin, own)) if h[0] is not None]
                path.append((tuple(max(hits, key=lambda h: h.dot(out)) + out * 0.001), 0.0088 - 0.0045 * t))
            chain(m, path)
        lash = to_mesh(m)
        bm = bmesh.new()
        bm.from_mesh(lash.data)
        bm.transform(M.inverted() @ lash.matrix_world)
        bm.from_mesh(eye.data)
        bm.to_mesh(eye.data)
        bm.free()
        bpy.data.objects.remove(lash, do_unlink=True)
        for f in eye.data.polygons:
            f.use_smooth = True
        paint(eye, solid((0, 0, 0)))


def open_smile(D, w, top, deep, tag="", teeth=False, tongue=True, h=-0.165, deg=0):
    """A happy open mouth, short and low."""
    body, face = D.body, D.face
    hit, nn = on_face(body, face, deg, h)
    fwd = Vector((1, 0, 0))
    fwd = (fwd - nn * fwd.dot(nn)).normalized()
    up = nn.cross(fwd)
    up = up if up.z > 0 else -up
    shape = [(-w, top, 1), (-w * 0.5, top * 0.35), (0, top * 0.15), (w * 0.5, top * 0.35), (w, top, 1), (w * 0.78, -deep * 0.35), (w * 0.4, -deep * 0.9), (0, -deep), (-w * 0.4, -deep * 0.9), (-w * 0.78, -deep * 0.35)]
    D.add(patch("Plain_Mouth" + tag, body, hit, nn, fwd, up, shape, (0.36, 0.09, 0.16), 0.007, 0.012))
    if tongue:
        D.add(patch("Plain_Tongue" + tag, body, hit, nn, fwd, up, [(w * 0.42 * math.cos(q), -deep * 0.62 + deep * 0.26 * math.sin(q)) for q in [i / 12 * math.tau for i in range(12)]], (0.96, 0.48, 0.56), 0.011, 0.010))
    if teeth:
        D.add(patch("Plain_Teeth" + tag, body, hit, nn, fwd, up, [(-w * 0.72, top * 0.50, 1), (0, top * 0.10), (w * 0.72, top * 0.50, 1), (w * 0.62, -deep * 0.02), (0, -deep * 0.26), (-w * 0.62, -deep * 0.02)], WHITE, 0.011, 0.010))
    m = meta_object("Ink_MouthLine" + tag, resolution=0.008)
    G = curve(shape, 5)
    pts = []
    for p in G + G[:1]:
        o = hit + fwd * p.x + up * p.y
        q, qn = surface_point(body, o + nn * 0.25, o - nn * 0.05)
        pts.append((tuple(q + qn * 0.004), 0.0085))
    chain(m, pts)
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    D.add(o)


def brows(D, f, r=0.016, a=28, b=56, tag=""):
    for nm, s in (("L", -1), ("R", 1)):
        D.add(stroke("Ink_Brow" + nm + tag, D.body, D.face, along_u(lambda d: (s * d, f((d - a) / (b - a), s)), a, b, 14), r))


def tail_flower(D, build):
    at = D.tail_at()
    D.tail_top(part("Paint_TailTop", lambda bm, col: build(bm, col, at)))


# ---- Holly: perfect manners, terrifyingly strong ----

def holly():
    D = Kind("triceratops")
    body, face, bare = D.body, D.face, D.bare
    DARK, MIDRIB = (0.14, 0.38, 0.25), (0.42, 0.68, 0.44)

    def sprigs(bm, col):   # holly pinned to her frill
        for deg, r, size in ((41, 0.385, 0.195),):
            p, n = frill_at(body, deg, r)
            n = (n + Vector((0, -0.8, 0.1))).normalized()
            _n, u, s = basis(n)
            for a in (-1.15, 0.0, 1.15):
                q = math.radians(deg - 90) + a
                d = u * math.cos(q) - s * math.sin(q)
                leaf(bm, col, p + d * 0.020 + n * 0.018, d + n * 0.12, n, size * (1.0 if a else 0.95), size * 0.36, DARK, MIDRIB, spiny=True)
            for k in range(3):
                a = math.tau * k / 3 + 0.5
                ball_at(bm, col, p + n * 0.045 + (u * math.cos(a) + s * math.sin(a)) * 0.032, 0.036, BERRY)
    D.add(part("Paint_Sprigs", sprigs))

    # Candy cane horns (the owner's idea): a red stripe and a green one winding up
    # each, so going up it's red, white, green, white, just the once (more was too busy).
    for h, (_n, _a, _b, tip, r) in zip(D.horns, TRIKE["horns"]):
        ax = Vector(tip)
        L = ax.length
        ax, e1, e2 = basis(ax, (0, -1, 0))
        turns, wide = (1.0, 0.23) if r > 0.06 else (0.8, 0.23)     # (how often round; how much of each turn one stripe takes)

        def stripe(bm, col):
            n = 72
            for tone, start in ((BERRY, 0.0), (CANE_GREEN, 0.5)):
                rows = []
                for i in range(-n // 2, n + n // 2 + 1):   # (from below the skin to past the tip)
                    a = math.tau * turns * i / n
                    row = []
                    for k in range(4):
                        s = max(0.02, min(0.992, i / n + (start + (k / 3 - 0.5) * wide) / turns))
                        v = bm.verts.new(ax * L * s + (e1 * math.cos(a) + e2 * math.sin(a)) * (r * (1 - 0.88 * s) + 0.0035))
                        v[col] = tone + (1.0,)
                        row.append(v)
                    rows.append(row)
                for a, b in zip(rows, rows[1:]):
                    for k in range(3):
                        f = (a[k], a[k + 1], b[k + 1], b[k])
                        if (a[k].co - a[k + 1].co).length > 1e-4 or (b[k].co - b[k + 1].co).length > 1e-4:
                            bm.faces.new(f)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
            bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
        o = part("Plain_Cane" + h.name, stripe)
        if sum((f.normal).dot(f.center - ax * (f.center.dot(ax))) for f in o.data.polygons) < 0:   # (an open strip: its faces outward)
            o.data.flip_normals()
        o.location = h.location.copy()
        bpy.context.view_layer.update()
        parent_keep(o, h)

    # A red ribbon and its bow, where Bramble wears his bandana.
    def ribbon(bm, col):
        loop = smooth_loop(body_loop(bare, (0, -0.20), lambda a: 0.835 - 0.205 * ((1 + math.cos(a)) / 2) ** 1.3, 0.012, n=64), 3)
        mid = sum(loop, Vector()) / len(loop)
        _colored(bm, col, BERRY, lambda: eyewear_tube(bm, loop, [((p - mid) * Vector((1, 1, 0))).normalized() for p in loop], 0.030, 0.012, 8))

    def bow(bm, col, tip, droop):   # (and later, once she's laughed: all crooked)
        front = body_loop(bare, (0, -0.20), lambda a: 0.835 - 0.205 * ((1 + math.cos(a)) / 2) ** 1.3, 0.012, n=64)
        c = min(front, key=lambda q: q.y) + Vector((0, -0.022, -0.004))
        n, up, side = basis((0, -1, 0.15))
        up, side = up * math.cos(tip) + side * math.sin(tip), side * math.cos(tip) - up * math.sin(tip)
        for s in (-1, 1):
            low = droop if s > 0 else 0.0
            leaf(bm, col, c + n * 0.012, side * s + up * (0.20 - 1.1 * low), n, 0.165 + 0.03 * low, 0.064 - 0.018 * low, BERRY, (0.70, 0.08, 0.14), bend=0.5, thick=0.032)
            leaf(bm, col, c + n * 0.006, side * s * (0.42 - 0.25 * low) - up, n, 0.165 + 0.05 * low, 0.036, BERRY, (0.70, 0.08, 0.14), bend=0.15, thick=0.018)
        ball_at(bm, col, c + n * 0.024, 0.038, BERRY)
    D.add(part("Paint_Collar", ribbon))
    D.add(part("Paint_Bow__a", lambda bm, col: bow(bm, col, 0.0, 0.0)), part("Paint_Bow__b", lambda bm, col: bow(bm, col, 0.42, 1.0)))

    def berries(bm, col, at):
        leaf(bm, col, at + Vector((0, 0.02, 0.0)), Vector((0.87, 0.25, 0.50)), Vector((0, 1, 0.6)), 0.21, 0.075, DARK, MIDRIB, spiny=True)
        ball_at(bm, col, at + Vector((0, 0.02, 0)), 0.095, BERRY)
    tail_flower(D, berries)
    # A soft little v (Bramble's frown, the other way up)… and later, a real laugh.
    lashes(D)
    D.add(stroke("Ink_Mouth__a", body, face, along_u(lambda d: (d, -0.196 + 0.042 * ((abs(d) / 7.5) ** 2 + 0.05) ** 0.5), -7.5, 7.5, 20), 0.0130))
    open_smile(D, 0.085, 0.030, 0.092, "__b")
    D.add(*blushes(body, face, 60, -0.110, (0.95, 0.62, 0.58), 0.052, 0.032))
    D.save("holly")


# ---- Edelweiss: the grand old ace ----

CLOUD_PUFFS = 21   # (10 and 11 round his neck)


def edelweiss():
    D = Kind("flyno", leans="fly")   # (a grand old ace: he's grown into its Fly evolution, with its big wings, kite of a fin and collar of cloud)
    body, face = D.body, D.face
    WOOL, WOOL2, BUD = (0.985, 0.98, 0.95), (0.80, 0.86, 0.80), (0.98, 0.80, 0.30)

    # A leather flying cap: the shape of his own head, a little bigger.
    co, no = Vector((0, -0.62, face.z + 0.150)), Vector((0, 0.36, 1.0)).normalized()

    def cap():
        bm = bmesh.new()
        bm.from_mesh(body.data)
        bm.transform(body.matrix_world)
        for lay in list(bm.verts.layers.float_color.values()):
            bm.verts.layers.float_color.remove(lay)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        geom = lambda: list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(bm, geom=geom(), plane_co=co, plane_no=no, clear_inner=True)
        bmesh.ops.bisect_plane(bm, geom=geom(), plane_co=co + no * 0.030, plane_no=no)
        for x in (0.016, -0.016):
            bmesh.ops.bisect_plane(bm, geom=geom(), plane_co=(x, 0, 0), plane_no=(1, 0, 0))
        bm.normal_update()
        rim = [e for e in bm.edges if len(e.link_faces) == 1]
        way = {v: v.normal.copy() for v in bm.verts}
        ext = bmesh.ops.extrude_edge_only(bm, edges=rim)
        new = {v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)}
        for v, w in way.items():
            low = (v.co - co).dot(no) < 0.031
            v.co += w * (0.032 if low else 0.022)
        lay = bm.loops.layers.float_color.new("Col")
        for f in bm.faces:
            m = f.calc_center_median()
            tone = LEATHER2 if (m - co).dot(no) < 0.036 or abs(m.x) < 0.0155 else LEATHER
            for l in f.loops:
                l[lay] = tuple(tone) + (1.0,)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = bm_object("Paint_Cap", bm)
        use_colors(o)
        material(o, "Scenery")
        return o
    D.add(cap())

    def flaps(bm, col):   # ear flaps, a brass button on each
        for s in (-1, 1):
            def f(u, v):
                d = 97 + u * 21 * max(0.0, 1 - 0.80 * v ** 3.0) ** 0.6
                h = 0.115 - 0.300 * v
                return at_skin(face, s * d, h, 0.026)
            slab(bm, col, f, 6, 8, 0.024, lambda u, v: LEATHER2 if abs(u) > 0.8 or v > 0.9 else LEATHER)
            p = at_skin(face, s * 97, -0.130, 0.040)
            _colored(bm, col, BRASS, lambda: add_ball(bm, p, face.way(s * 97), 0.024, 12, 7, 0.6))
    D.add(part("Paint_Flaps", flaps))

    def goggles(tag, deg, h, r, tip):   # up on his forehead… or down over his eyes
        def make(bm, col):
            for s in (-1, 1):
                p, n = on_face(body, face, s * deg, h)
                n = (n * (1 - tip) + face.way(s * deg) * tip).normalized()
                c = p + n * 0.022
                _colored(bm, col, LEATHER, lambda: add_lathe(bm, c - n * 0.045, n, [(0, r * 0.98), (0.030, r * 1.14), (0.050, r * 1.10)], 26))
                _colored(bm, col, BRASS, lambda: add_lathe(bm, c - n * 0.002, n, [(0, r * 0.80), (0, r * 1.16), (0.022, r * 1.16), (0.034, r * 1.04), (0.034, r * 0.86), (0.018, r * 0.82)], 28))
            top = h + (0.075 if tip else 0.01)
            line = [on_face(body, face, d, top) for d in range(-int(deg * 0.62), int(deg * 0.62) + 1, 2)]
            _dtube(bm, col, [q + nn * 0.020 for q, nn in line], 0.015, BRASS, 8)
        D.add(part("Paint_Goggles" + tag, make))

        def lens(bm, col):
            for s in (-1, 1):
                p, n = on_face(body, face, s * deg, h)
                n = (n * (1 - tip) + face.way(s * deg) * tip).normalized()
                c = p + n * 0.022
                if tip:        # (clear, so his eyes show: just a glint)
                    _n, u, sd = basis(n)
                    for x, w in ((0.040, 0.0095), (0.064, 0.0055)):
                        _dtube(bm, col, [c + n * 0.030 + sd * (x + 0.02 * k) * -s + u * (0.055 - 0.050 * k) for k in (0, 0.5, 1)], w, WHITE, 6)
                else:
                    _colored(bm, col, lambda q: mix((0.35, 0.62, 0.80), (0.74, 0.92, 1.0), 0.5 + (q - c).z * 7), lambda: add_lathe(bm, c + n * 0.004, n, [(0, r * 0.84), (0.012, r * 0.80), (0.020, r * 0.45), (0.022, 1e-4)], 26))
        D.add(part("Plain_Lens" + tag, lens))
    goggles("__a", 27, 0.228, 0.088, 0.0)
    goggles("__b", 50, 0.012, 0.112, 0.55)

    def puff(name, rows, res):   # soft white hair: a plump line over the skin
        m = meta_object(name, resolution=res)
        for f, r in rows:
            pts = []
            for i in range(25):
                u = i / 24
                deg, h, out = f(u)
                p, n = on_face(body, face, deg, h)
                pts.append((tuple(p + n * out), r(u)))
            chain(m, pts)
        o = to_mesh(m)
        paint(o, solid(WOOL))
        material(o, "Scenery")
        return o
    # The moustache: three soft tufts a side, turned up at the ends (each its
    # own piece, so there's a line between them).
    for s, nm in ((-1, "L"), (1, "R")):
        for k, (far, h0, dip, curl, r) in enumerate(((25, -0.118, 0.048, 0.044, 0.043), (20, -0.150, 0.042, 0.026, 0.038), (13, -0.178, 0.028, 0.008, 0.031))):
            D.add(puff("Paint_Moustache%s%d" % (nm, k), [(
                lambda u: (s * (4.5 + far * u), h0 - dip * math.sin(math.pi * min(1, u * 1.15)) + curl * max(0, u - 0.55) / 0.45, 0.020 - 0.004 * k + 0.012 * u),
                lambda u: r * (0.62 + 0.38 * math.sin(math.pi * min(1, 0.15 + u * 0.9))) * (1 - 0.72 * u ** 3))], 0.015))
    for tag, h0, dh in (("__a", 0.118, -0.050), ("__b", 0.150, -0.075)):   # bushy eyebrows to match
        for s, nm in ((-1, "L"), (1, "R")):
            D.add(puff("Paint_Brow%s%s" % (nm, tag), [(lambda u: (s * (26 + 34 * u), h0 + (dh * u if tag == "__b" else 0.020 * math.sin(math.pi * u) + dh * 0.4 * u), 0.012), lambda u: 0.030 * (1 - 0.55 * u))], 0.013))

    cloud = D.grown("Cloud")   # a flying jacket's woolly collar: a cloud, only its two lower rows, a bit bluer than the petals so they stand out
    n = CLOUD_PUFFS * len(D.evo.puff(Vector(), (1, 1, 1))[0])
    cloud.pts, cloud.faces = cloud.pts[:n], [f for f in cloud.faces if max(f) < n]
    D.add(shaped("Paint_Cloud", cloud, [(0.80, 0.85, 0.94)] * n, "Scenery"))
    wool, skin = BVHTree.FromPolygons(cloud.pts, cloud.faces), BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    neck = Vector((0, -0.62, 0.785)).normalized()

    def bloom(bm, col):   # …and over it, the petals of his flower, lying on the wool
        def on_wool(o, high):
            c = Vector((0, -0.235, 0.845)) + neck * high
            hits = [t.ray_cast(c + o * 0.9, -o)[0] for t in (wool, skin)]
            return max((h for h in hits if h is not None), key=lambda h: (h - c).dot(o))
        for row, (cnt, L, W, high) in enumerate(((13, 0.270, 0.080, -0.010), (13, 0.190, 0.066, 0.030))):
            for i in range(cnt):
                a = math.tau * (i + 0.5 * row) / cnt
                o = Vector((math.sin(a), 0, 0)) - neck.cross(Vector((1, 0, 0))).normalized() * math.cos(a) * (1 if neck.cross(Vector((1, 0, 0))).y > 0 else -1)
                up = high + 0.115 * (0.5 + 0.5 * math.cos(a)) ** 1.5   # (higher under his chin, where the wool juts out)
                p, q = on_wool(o, up), on_wool(o, up - L * 0.62)
                d = (q - p).normalized() + o * (0.50 + 0.25 * row)   # (down along the wool, its tip lifting off it)
                petal(bm, col, p + o * 0.004, d, L * (1.0 if i % 2 else 0.88), W, 0.028, neck.cross(o), WOOL2, WOOL, 0.0)
        o = Vector((0, neck.z, -neck.y)) * -1
        c = on_wool(o, 0.105) + o * 0.060
        for k in range(6):
            a = math.tau * k / 5
            ball_at(bm, col, c + (Vector((math.cos(a) * 0.036, 0, 0)) + neck * math.sin(a) * 0.036 if k < 5 else o * 0.016), 0.0225, BUD, 1.0, 10, 6)
    D.add(part("Paint_Collar", bloom))

    kite = D.grown("Kite")
    fin = shaped("Kite", kite, [(0, 0, k) for k in kite.tone], "Skin")
    D.evo.F.paint_uvs(fin.data, list(zip(kite.show, kite.nail)))
    set_origin(fin, D.tail.matrix_world.translation.copy())
    parent_keep(fin, D.tail)

    def tail(bm, col, at):
        n, u, s = basis((0, 0.80, 0.60))
        for row, (cnt, L, W) in enumerate(((8, 0.215, 0.052), (7, 0.145, 0.044))):
            for i in range(cnt):
                a = math.tau * (i + 0.5 * row) / cnt
                d = u * math.cos(a) + s * math.sin(a)
                petal(bm, col, at + n * (0.02 + 0.022 * row), d + n * 0.22, L, W, 0.022, n.cross(d), WOOL2, WOOL, 0.0)
        for k in range(6):
            a = math.tau * k / 5
            ball_at(bm, col, at + n * 0.072 + ((u * math.cos(a) + s * math.sin(a)) * 0.045 if k < 5 else n * 0.02), 0.029, BUD, 1.0, 10, 6)
    tail_flower(D, tail)
    # Laugh lines by his eyes; a wobbly mouth once he owns up.
    for nm, s in (("L", -1), ("R", 1)):
        for i, (h, dh) in enumerate(((0.030, 0.026), (-0.012, -0.012))):
            D.add(stroke("Ink_Crow%s%d__a" % (nm, i), body, face, along_u(lambda t: (s * (70 + 9 * t), h + dh * t), 0, 1, 8), 0.0095))
    def sweat(bm, col):
        for x, y, z, k in ((-0.50, -0.42, 1.34, 1.5), (-0.60, -0.36, 1.17, 1.1), (0.50, -0.42, 1.30, 1.3)):
            _colored(bm, col, (0.55, 0.85, 1.0), lambda: add_lathe(bm, Vector((x, y, z)), Vector((x * 0.8, 0, 1)), [(-0.028 * k, 1e-4), (-0.020 * k, 0.021 * k), (0.0, 0.028 * k), (0.020 * k, 0.018 * k), (0.056 * k, 1e-4)], 12))
    D.add(part("Paint_Sweat__c", sweat))
    D.save("edelweiss")


ALL = {"holly": holly, "edelweiss": edelweiss}
only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
for nm in (only[0] if only else ALL):
    ALL[nm]()
