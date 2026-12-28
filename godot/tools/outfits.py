"""Outfits: overalls, raincoat, hero cape, tutu, swim ring, champion's jacket,
puffer vest and island shirt, fitted over each dino's own body. Part of
make_models.py (build_accessories runs build() here), which rebuilds them
with the dinos. First pictures: concepts/body_wear.

Meshes are "Acc_<kind>", with extra pieces named "Acc_<kind>__<what>":
  __BL / __BR    rides on that leg (trouser legs)
  __neck, __back is hidden while something's worn in that slot (gear.gd), so
                 a collar makes room for a scarf and a hood for a cape.
Vertex colors as for all gear (red = trim, blue = the fixed part, green =
darker); the cape's alpha says how freely it flutters (1 = not at all)."""
import math
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

NU, NT = 96, 48     # how finely the body is measured: round, and along
AROUND = 64         # columns in a piece of cloth
MAIN, TRIM, PART, DARK, DARK_TRIM = (0, 0, 0, 1), (1, 0, 0, 1), (0, 0, 1, 1), (0, 1, 0, 1), (1, 1, 0, 1)

# Overalls go on past the sweater's hem, to the tail: the last cut (a point
# on it, y, z, and which way it faces, y, z).
SEAT = {
    "blob": ((0.40, 0.50), (-0.86, -0.50)),
    "flyno": ((0.50, 0.55), (-0.86, -0.50)),
    "run_dino": ((0.05, 0.33), (-0.10, 1.0)),    # (it stands up: straight round the hips)
    "swim_dino": ((0.50, 0.36), (-0.95, -0.30)),
}
SEAT["triceratops"] = SEAT["blob"]
# The cape: how long, how high it floats over the back, how far its end is
# above where it starts.
CAPE = {
    "blob": (0.98, 0.17, 0.06), "triceratops": (0.98, 0.17, 0.06), "flyno": (1.12, 0.17, 0.10),
    "run_dino": (0.92, 0.24, 0.02), "swim_dino": (1.08, 0.17, 0.06),
}
# The tutu's waistband: its front edge and where the frill starts, each from under the
# tummy (y, z) to the back (y, z).
TUTU = {
    "blob": (((-0.02, 0.25), (0.13, 0.76)), ((0.05, 0.25), (0.27, 0.72))),
    "flyno": (((0.00, 0.34), (0.16, 0.76)), ((0.08, 0.37), (0.30, 0.75))),
    "swim_dino": (((0.12, 0.10), (0.20, 0.71)), ((0.22, 0.10), (0.33, 0.69))),
}
TUTU["triceratops"] = TUTU["blob"]
FRILL, CLEAR = 0.26, 0.12   # m: how long the frill is, and how far off the ground it stays


def build(M, body, species):
    """Every outfit, as objects. M: make_models.py's names. body: the dino's
    body (the triceratops's without its frill)."""
    bpy, bmesh = M["bpy"], M["bmesh"]
    step = M["smoothstep"]
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    made = []

    class Fit:
        """The body from a collar to a hem as a grid: at(t, a, off) is a point
        t of the way along, a degrees round (0 = chest and tummy, 180 = the
        back, 90 / -90 = the sides), `off` metres off the skin."""

        def __init__(self, collar, hem, inside=False):
            ends = []
            for (y, z), n in (collar, hem):
                n = Vector((0, n[0], n[1])).normalized()
                ends.append((n, n.dot(Vector((0, y, z))), Vector((0, y, z))))
            X = Vector((1, 0, 0))

            def skin(c, d):   # (inside: from the middle outward; past the neck, the other way finds the head)
                hit = tree.ray_cast(c, d)[0] if inside else tree.ray_cast(c + d * 1.6, -d)[0]
                return (hit - c).dot(d) if hit else 0.2
            self.c, self.dirs, self.n, rad = [], [], [], []
            for j in range(NT + 1):
                t = j / NT
                n = ends[0][0] * (1 - t) + ends[1][0] * t
                d = ends[0][1] * (1 - t) + ends[1][1] * t
                n, d = n / n.length, d / n.length
                e = n.cross(X).normalized()
                c = ends[0][2].lerp(ends[1][2], t)
                c = c - n * (n.dot(c) - d)
                c = c + e * (skin(c, e) - skin(c, -e)) * 0.5
                dirs = [X * math.sin(math.tau * i / NU) - e * math.cos(math.tau * i / NU) for i in range(NU)]
                self.c.append(c), self.dirs.append(dirs), self.n.append(n), rad.append([skin(c, q) for q in dirs])
            raw = [list(r) for r in rad]
            for _ in range(6):   # cloth bridges the hollows, but never goes inside the skin
                rad = [[max(raw[j][i], 0.4 * rad[j][i] + 0.2 * (rad[j][i - 1] + rad[j][(i + 1) % NU]) + 0.1 * (rad[max(0, j - 1)][i] + rad[min(NT, j + 1)][i]))
                        for i in range(NU)] for j in range(NT + 1)]
            self.rad = rad

        def at(self, t, a, off=0.0):
            t = max(0.0, min(1.0, t)) * NT
            u = (a % 360) / 360 * NU
            j, i = min(int(t), NT - 1), int(u) % NU
            ft, fu = t - j, u - int(u)

            def p(jj, ii):
                return self.c[jj] + self.dirs[jj][ii % NU] * (self.rad[jj][ii % NU] + off)
            return (p(j, i) * (1 - fu) + p(j, i + 1) * fu) * (1 - ft) + (p(j + 1, i) * (1 - fu) + p(j + 1, i + 1) * fu) * ft

        def out(self, t, a):
            du = self.at(t, a + 6) - self.at(t, a - 6)
            dt = self.at(min(1, t + 0.05), a) - self.at(max(0, t - 0.05), a)
            n = du.cross(dt).normalized()
            return n if n.dot(self.at(t, a, 0.1) - self.at(t, a)) > 0 else -n

        def away(self, t, a):
            return (self.at(t, a, 1) - self.at(t, a)).normalized()

        def ring(self, t, off, n=48):
            return [self.at(t, i * 360 / n, off) for i in range(n)], [self.away(t, i * 360 / n) for i in range(n)]

    class Piece:
        """A mesh in the making: shapes are added, then done() makes the object."""

        def __init__(self, name):
            self.name, self.bm = name, bmesh.new()
            self.col = self.bm.verts.layers.float_color.new("Col")
            self.uv = {}

        def vert(self, p, c, uv=None):
            v = self.bm.verts.new(p)
            v[self.col] = c
            if uv:
                self.uv[v] = uv
            return v

        def grid(self, rows, closed=False, keep=None, about=None):
            """Faces between rows of verts, facing away from `about`."""
            faces = []
            for j, (p, q) in enumerate(zip(rows, rows[1:])):
                for i in range(len(p) if closed else len(p) - 1):
                    k = (i + 1) % len(p)
                    if keep is None or keep(j, i):
                        faces.append(self.bm.faces.new((p[i], q[i], q[k], p[k])))
            if about is not None:
                self.bm.normal_update()
                if sum(f.normal.dot(f.calc_center_median() - about) * f.calc_area() for f in faces) < 0:
                    bmesh.ops.reverse_faces(self.bm, faces=faces)
            return self

        def cloth(self, fit, rows, off, color, keep=None, uv=None):
            """rows: how far along each ring is (repeat one for a crisp change of color)."""
            g = []
            for j, t in enumerate(rows):
                g.append([self.vert(fit.at(t, (i * 360 / AROUND + 180) % 360 - 180, off(t, i, j)), color(t, (i * 360 / AROUND + 180) % 360 - 180, j),
                                    uv(t, i) if uv else None) for i in range(AROUND)])
            mid = sum(fit.c, Vector()) / len(fit.c)
            return self.grid(g, True, (lambda j, i: keep((rows[j] + rows[j + 1]) / 2, ((i + 0.5) * 360 / AROUND + 180) % 360 - 180)) if keep else None, mid)

        def rope(self, P, outs, color, wide, deep=None, closed=False, sides=8):
            deep = deep or wide
            n, rows = len(P), []
            for i in range(n):
                a, b = (P[(i + 1) % n], P[i - 1]) if closed else (P[min(i + 1, n - 1)], P[max(i - 1, 0)])
                t = (a - b).normalized()
                o = (outs[i] - t * outs[i].dot(t)).normalized()
                s = t.cross(o)
                rows.append([self.vert(P[i] + s * math.cos(math.tau * k / sides) * wide + o * math.sin(math.tau * k / sides) * deep, color(i) if callable(color) else color)
                             for k in range(sides)])
            faces = []
            for i in range(n if closed else n - 1):
                p, q = rows[i], rows[(i + 1) % n]
                faces += [self.bm.faces.new((p[k], q[k], q[(k + 1) % sides], p[(k + 1) % sides])) for k in range(sides)]
            if not closed:
                faces += [self.bm.faces.new(rows[0]), self.bm.faces.new(rows[-1])]
            bmesh.ops.recalc_face_normals(self.bm, faces=faces)
            return self

        def ball(self, c, r, color, squash=(1, 1, 1), turn=None, u=10, v=6):
            made_ = bmesh.ops.create_uvsphere(self.bm, u_segments=u, v_segments=v, radius=1.0)["verts"]
            for w in made_:
                q = Vector((w.co.x * squash[0], w.co.y * squash[1], w.co.z * squash[2])) * r
                w.co = c + (turn @ q if turn else q)
                w[self.col] = color
            return self

        def badge(self, c, n, up, shape, color, off, thick):
            """A flat shape sewn on at c, facing n, `up` as its upright."""
            w = (up - n * up.dot(n)).normalized()
            u = w.cross(n)
            rings = []
            for flat, o in ((0, off + thick), (1, off + thick), (1, off - 0.055)):   # (its face on its own, so its edge is crisp)
                rings.append([self.vert(c + u * x + w * y + n * o, color) for x, y in shape])
            faces = [self.bm.faces.new(rings[0])]
            for i in range(len(shape)):
                k = (i + 1) % len(shape)
                faces.append(self.bm.faces.new((rings[1][i], rings[2][i], rings[2][k], rings[1][k])))
            mid = c + n * (off - 0.02)
            self.bm.normal_update()
            bmesh.ops.reverse_faces(self.bm, faces=[f for f in faces if f.normal.dot(f.calc_center_median() - mid) < 0])
            return self

        def done(self, rides=""):
            bm = self.bm
            if self.uv:
                lay = bm.loops.layers.uv.new("UVMap")
                for f in bm.faces:
                    us = [self.uv.get(l.vert, (0, 0)) for l in f.loops]
                    top = max(x for x, _y in us)
                    for l, (x, y) in zip(f.loops, us):
                        l[lay].uv = (x + 1.0 if top - x > 0.5 else x, y)   # (the seam)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
            c = Vector(bpy.data.objects[rides].matrix_world.translation) if rides else sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
            for v in bm.verts:
                v.co -= c
            obj = M["bm_object"]("Acc_" + self.name, bm, location=c)
            M["use_colors"](obj)
            M["material"](obj, "Gear")
            bpy.context.view_layer.update()
            if rides:
                M["parent_keep"](obj, bpy.data.objects[rides])
            made.append(obj)
            return obj

    sw = M["SWEATER"][species]
    F = Fit(sw["collar"], sw["hem"])
    S = Fit(sw["collar"], SEAT[species], inside=True)
    UP = Vector((0, 0, 1))
    even = lambda a, b, n: [a + (b - a) * i / n for i in range(n + 1)]

    def edge(t, wide=0.03, base=0.03, lip=0.016):
        """Off the skin: closing onto it at both ends, with a soft lip."""
        k = min(t, 1 - t)
        return -0.012 + (base + 0.012) * step(0, wide * 0.4, k) + lip * step(0, wide * 0.4, k) * (1 - step(wide * 0.8, wide * 1.5, k))

    def star(r, n=5, k=0.46):
        return [((r if i % 2 == 0 else r * k) * math.sin(math.pi * i / n), (r if i % 2 == 0 else r * k) * math.cos(math.pi * i / n)) for i in range(n * 2)]

    def box(w, h, r=0.02):
        pts = []
        for cx, cy, a0 in ((w - r, h - r, 0), (r - w, h - r, 90), (r - w, r - h, 180), (w - r, r - h, 270)):
            pts += [(cx + r * math.cos(math.radians(a0 + d)), cy + r * math.sin(math.radians(a0 + d))) for d in (0, 45, 90)]
        return pts

    # ---- Overalls: a bib and straps, a seat with room for the tail, turned-up legs ----
    o = Piece("overalls")
    BIB, WAIST = 56.25, 0.40
    rows = [0.07, 0.10, 0.10, 0.16, 0.22, 0.28, 0.34, WAIST, 0.418, 0.418] + even(0.47, 0.94, 8) + [0.985, 1.0]
    o.cloth(S, rows, lambda t, i, j: 0.034 - 0.05 * step(0.985, 1.0, t), lambda t, a, j: DARK if j in (0, 1, 7, 8) else MAIN,
            lambda t, a: t > WAIST or abs(a) < BIB)
    hem = [(t, -BIB) for t in even(WAIST, 0.07, 6)] + [(0.07, a) for a in even(-BIB, BIB, 10)[1:-1]] + [(t, BIB) for t in even(0.07, WAIST, 6)]
    o.rope([S.at(t, a, 0.036) for t, a in hem], [S.out(t, a) for t, a in hem], TRIM, 0.010, sides=6)   # (the stitched edge)
    for s in (1, -1):
        L = [(0.11 + 0.33 * i / 14, s * (45 + 107 * i / 14)) for i in range(15)]
        o.rope([S.at(t, a, 0.045) for t, a in L], [S.out(t, a) for t, a in L], DARK, 0.034, 0.013)
        o.ball(S.at(0.13, s * 45, 0.058), 0.027, TRIM)
    c, n = S.at(0.25, 0), S.out(0.25, 0)
    o.badge(c, n, UP, box(0.085, 0.07), DARK, 0.040, 0.012)
    w = (UP - n * n.z).normalized()
    q = c + n * 0.060 + w * 0.075
    for i in range(6):
        o.ball(q + (Vector((1, 0, 0)) * math.cos(i * math.tau / 6) + w * math.sin(i * math.tau / 6)) * 0.033, 0.026, PART, u=8, v=5)
    o.ball(q + n * 0.018, 0.022, TRIM, u=8, v=5)
    o.done()
    if species != "swim_dino":   # (flippers don't wear trousers)
        for side in ("BL", "BR"):
            leg = bpy.data.objects["Leg" + side]
            ltree, inv = BVHTree.FromObject(leg, bpy.context.evaluated_depsgraph_get()), leg.matrix_world.inverted()
            hip = leg.matrix_world.translation
            h = hip.z
            p, g, mid = Piece("overalls__" + side), [], Vector((hip.x, hip.y, h * 0.8))
            for z, off, col in ((h + 0.24, -0.02, MAIN), (h + 0.18, 0.018, MAIN), (h + 0.10, 0.030, MAIN), (h, 0.032, MAIN), (h * 0.82, 0.034, MAIN), (h * 0.66, 0.036, MAIN),
                                (h * 0.66, 0.050, DARK), (h * 0.60, 0.056, DARK), (h * 0.50, 0.056, DARK), (h * 0.45, 0.048, DARK), (h * 0.45, -0.01, DARK)):
                row = []
                for i in range(28):
                    d = Vector((math.cos(math.tau * i / 28), math.sin(math.tau * i / 28), 0))
                    r = 0.0
                    for tr, m in ((ltree, inv), (tree, None)):
                        if m is None and z < h * 0.85:
                            continue
                        c = Vector((hip.x, hip.y, min(z, h) if m else z))
                        c = m @ c if m else c
                        hit = tr.ray_cast(c + d * 0.24, -d)[0]
                        if hit and (hit - c).dot(d) < 0.235:
                            r = max(r, (hit - c).dot(d))
                    row.append(r)
                row = [max(row[i], (row[i - 1] + 2 * row[i] + row[(i + 1) % 28]) / 4) for i in range(28)]
                g.append([p.vert(Vector((hip.x, hip.y, z)) + Vector((math.cos(math.tau * i / 28), math.sin(math.tau * i / 28), 0)) * (max(row[i], 0.07) + off), col) for i in range(28)])
            p.grid(g, True, None, mid)
            p.done("Leg" + side)

    # ---- Raincoat: a flared coat, big buttons, pocket flaps, a hood lying back ----
    o = Piece("raincoat")
    coat = lambda t: edge(t, 0.04, 0.042, 0.0) + 0.072 * step(0.55, 1.0, t) * step(0.0, 0.03, 1 - t)
    o.cloth(F, [0, 0.006, 0.02] + even(0.07, 0.92, 13) + [0.955, 0.955, 0.985, 0.994, 1.0], lambda t, i, j: coat(t), lambda t, a, j: DARK if j >= 17 else MAIN)
    L = [(t, 0) for t in even(0.03, 0.94, 14)]
    o.rope([F.at(t, a, coat(t)) for t, a in L], [F.out(t, a) for t, a in L], DARK, 0.010, 0.008, sides=6)
    for i in range(3):
        o.ball(F.at(0.12 + 0.13 * i, 12, 0.044), 0.027, PART)
    for s in (1, -1):
        o.badge(F.at(0.66, s * 100), F.out(0.66, s * 100), UP, box(0.085, 0.030, 0.014), DARK, 0.070, 0.012)
    o.done()
    P, O = F.ring(0.035, 0.066)
    Piece("raincoat__neck").rope(P, O, MAIN, 0.034, closed=True).done()
    b = F.at(0.13, 180)
    lean = Matrix.Rotation(math.radians(-38), 3, "X")
    o = Piece("raincoat__back")
    o.ball(b + Vector((0, 0.06, 0.10)), 0.19, MAIN, (1.22, 0.92, 0.56), lean, 20, 12)
    o.ball(b + Vector((0, -0.005, 0.165)), 0.145, DARK, (1.22, 0.92, 0.42), lean, 16, 8)
    o.done()

    # ---- Hero cape: tied round the neck, narrow between the wings, then wide ----
    o = Piece("hero_cape")
    long, high, end = CAPE[species]
    g = []
    ts = even(0, 0.90, 15) + [0.915, 0.915, 0.96, 1.0]
    b = F.at(0.05, 180, 0.05)
    for j, v in enumerate(ts):
        row = []
        for i in range(25):
            u = i / 12 - 1
            p = F.at(0.05, 180 + u * 58, 0.05)
            half = 0.02 + 0.30 * step(0.22, 1.0, v)
            q = Vector((p.x + u * half, p.y + long * v + 0.05 * v * math.cos(u * 6), 0))
            q.z = p.z * (1 - v) + (b.z + end) * v + high * math.sin(v * math.pi) - 0.44 * abs(u) ** 2.2 * step(0.2, 1.0, v)
            q += Vector((0, 0.1, 1)).normalized() * (0.036 * v * math.sin(u * 10.5 + v * 1.5) + 0.04 * v * math.sin(v * 7.0 + 0.6))
            row.append(o.vert(q, (*(TRIM if j >= 17 else MAIN)[:3], 1.0 - v)))
        g.append(row)
    o.grid(g, False, None, Vector((0, 0.3, -3)))
    o.done()
    o = Piece("hero_cape__neck")
    P, O = F.ring(0.05, 0.045)
    o.rope(P, O, DARK, 0.032, closed=True)
    o.badge(F.at(0.06, 0), F.out(0.10, 0), UP, star(0.085), TRIM, 0.082, 0.014)
    o.done()

    # ---- Tutu ----
    # Worn round the waist, between the front and back legs (TUTU). Its frill is
    # shorter under the tummy, and never comes closer to the ground than CLEAR.
    o = Piece("tutu")
    if species == "run_dino":   # (it stands up: straight round the hips)
        W, waist, band = F, 0.74, [0.30, 0.315, 0.355, 0.355] + even(0.42, 0.80, 5)
    else:
        ends = []
        for (y0, z0), (y1, z1) in TUTU[species]:   # (under the tummy, on the back)
            ends.append((((y0 + y1) / 2, (z0 + z1) / 2), (z0 - z1, y1 - y0)))
        W, waist, band = Fit(*ends), 0.80, [0.0, 0.02, 0.16, 0.16] + even(0.3, 0.88, 4)
    o.cloth(W, band, lambda t, i, j: 0.026 - 0.04 * (1 - step(band[0], band[1], t)), lambda t, a, j: PART if j < 3 else MAIN)
    waves, per = 16, 6

    def frill(k, a):
        """How long the frill is at this angle: all it has room for above the ground."""
        t = waist + 0.03 * k
        q, d = W.at(t, a, 0.02), W.away(t, a)
        long = (0.30 if species == "run_dino" else FRILL) - 0.045 * k
        long *= 0.62 + 0.38 * step(20, 100, abs((a + 180) % 360 - 180))
        return max(0.035, min(long, (q.z - CLEAR) / max(0.05, -d.z))) if d.z < 0 else long
    for k in range(3):
        g = []
        lens = [frill(k, i * 360 / (waves * per)) for i in range(waves * per)]
        for _ in range(8):   # (evenly from long to short)
            lens = [min(x, (lens[i - 1] + 2 * x + lens[(i + 1) % len(lens)]) / 4) for i, x in enumerate(lens)]
        for v in (0.0, 0.35, 0.7, 0.93, 0.93, 1.0):
            row = []
            for i in range(waves * per):
                a = i * 360 / (waves * per)
                t = waist + 0.03 * k
                long = lens[i]
                much = min(1.0, long / 0.24)   # (short: smaller pleats, closer together)
                fold = math.sin(math.tau * i / per + 2.1 * k)
                q = W.at(t, a, 0.02) + W.away(t, a) * long * v - W.n[min(NT, int(t * NT))] * much * (0.10 * (k - 1) * v + 0.07 * v * v - 0.045 * v * fold)
                c = PART if len(g) >= 4 else (MAIN if k == 0 else TRIM)
                row.append(o.vert(q, (*c[:3], 0.5 + 0.45 * v * fold)))   # (how high on its pleat, for the ink line: outline_sheet.gdshader)
            g.append(row)
        o.grid(g, True, None, W.c[int(waist * NT)] + W.n[int(waist * NT)] * -3)
    P, O = W.ring(waist - 0.005, 0.035)
    o.rope(P, O, PART, 0.026, 0.018, True)
    c = W.at(waist - 0.02, 180, 0.07)
    for s in (1, -1):
        o.ball(c + Vector((s * 0.085, 0, 0.03)), 0.085, PART, (1.0, 0.62, 0.55), Matrix.Rotation(math.radians(-22 * s), 3, "Y"))
    o.ball(c + Vector((0, 0, 0.025)), 0.04, PART)
    o.done()

    # ---- Swim ring ----
    o = Piece("swim_ring")
    n = 80
    P, O = F.ring(0.70, 0.118, n)
    # (each stripe's end is there twice, a hair apart, so the colors meet in a crisp line)
    PP, OO, CC = [], [], []
    for s in range(8):
        for i in range(11):
            f = (s * 10 + (i if i < 10 else 9.98)) * 360 / n
            PP.append(F.at(0.70, f, 0.118)), OO.append(F.away(0.70, f)), CC.append(MAIN if s % 2 == 0 else TRIM)
    o.rope(PP, OO, lambda i: CC[i], 0.118, closed=True, sides=14)
    c, d = F.at(0.70, 128, 0.215), F.away(0.70, 128)
    o.rope([c + d * x for x in (0.0, 0.03, 0.065)], [Vector((0, 1, 0))] * 3, PART, 0.022)
    o.done()

    # ---- Champion's jacket ----
    o = Piece("champion_jacket")
    lines = [0, 0.012, 0.030, 0.030, 0.048, 0.048, 0.062, 0.062, 0.080, 0.080, 0.105, 0.105]
    band = [DARK, DARK, DARK, TRIM, TRIM, DARK, DARK, TRIM, TRIM, DARK, DARK, MAIN]
    rows = lines + even(0.17, 0.83, 9) + [1 - x for x in reversed(lines)]
    o.cloth(F, rows, lambda t, i, j: edge(t, 0.10, 0.038, 0.014), lambda t, a, j: band[min(j, len(rows) - 1 - j, len(band) - 1)])
    L = [(t, 0) for t in even(0.11, 0.86, 12)]
    o.rope([F.at(t, a, 0.040) for t, a in L], [F.out(t, a) for t, a in L], TRIM, 0.012, 0.007, sides=6)
    for i in range(3):
        o.ball(F.at(0.18 + 0.11 * i, 12, 0.038), 0.022, TRIM)
    for s in (1, -1):
        c, n = F.at(0.55, s * 112), F.out(0.55, s * 112)
        o.badge(c, n, UP, star(0.150), TRIM, 0.046, 0.010)
        o.badge(c, n, UP, star(0.110), PART, 0.056, 0.012)
    o.done()

    # ---- Puffer vest ----
    o = Piece("puffer_vest")
    N = 4
    rolls = lambda t: abs(math.sin(math.pi * N * (t - 0.05) / 0.90)) if 0.05 < t < 0.95 else 0.0
    rows = [0, 0.01, 0.045, 0.045]
    for i in range(N):
        a = 0.05 + 0.90 * i / N
        rows += [a + 0.9 / N * f for f in (0.03, 0.09, 0.22, 0.38, 0.62, 0.78, 0.91, 0.97)]
    rows += [0.955, 0.955, 0.99, 1.0]
    o.cloth(F, rows, lambda t, i, j: -0.012 + step(0, 0.02, min(t, 1 - t)) * (0.034 + (0.028 + 0.030 * step(0.25, 0.6, t)) * rolls(t) ** 0.55),
            lambda t, a, j: TRIM if j < 3 or j > len(rows) - 4 else (DARK if rolls(t) < 0.16 else MAIN))
    o.done()
    P, O = F.ring(0.03, 0.050)
    Piece("puffer_vest__neck").rope(P, O, TRIM, 0.050, closed=True).done()

    # ---- Island shirt (its flowers are the shader's "pattern" 6, by these UVs) ----
    o = Piece("island_shirt")
    rows = [0, 0.012, 0.05, 0.05] + even(0.12, 0.90, 10) + [0.965, 0.965, 0.985, 1.0]
    o.cloth(F, rows, lambda t, i, j: edge(t, 0.05, 0.034, 0.006) + 0.02 * step(0.7, 1.0, t) * step(0.0, 0.03, 1 - t),
            lambda t, a, j: TRIM if j < 3 or j > len(rows) - 4 else MAIN, None, lambda t, i: (i / AROUND, t))
    o.done()
    o = Piece("island_shirt__neck")
    for s in (1, -1):
        g = []
        for i in range(17):
            a = s * (8 + 150 * i / 16)
            wide = 0.125 * (1 - 0.35 * i / 16)
            g.append([o.vert(F.at(0.02 + wide * v, a, 0.050 + 0.022 * math.sin(v * 2.2)), TRIM) for v in (0.0, 0.35, 0.7, 1.0)])
        o.grid(g, False, None, F.c[2])
    o.done()
    return made
