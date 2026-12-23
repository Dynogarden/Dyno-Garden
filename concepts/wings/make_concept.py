"""Concept only (not in the game): wings that grow by gaining another round
"swoop", from the owner's wing drawing (0_your_drawing.png): a smooth front
edge up to one big round tip, then soft swoops down the back, each smaller
than the last. Nub, small and medium are traced from the drawing; big goes
one step further. Two takes: "a" (notches as drawn) and "b" (gentler waves,
the front edge arched). Wings only: show_concept.gd puts them on the dinos.
Run: blender -b --factory-startup --python concepts/wings/make_concept.py
     (-- --morph=30: also the growing pictures' in-between wings)"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "..", "..", "godot", "tools", "make_models.py")
src = open(TOOL, encoding="utf-8").read().rstrip()
assert src.endswith("main()")
__file__ = TOOL
exec(compile(src[:-len("main()")], TOOL, "exec"))
OUT = os.path.join(HERE, "models")
PX = 0.0031       # metres per drawing px (the drawn dino is as tall as the model)

# Each wing: (back, up) from where it joins, in drawing px. The front edge,
# the round tip, then a swoop per list; a swoop starts at its notch.
STAGES = {
    "nub": {"front": [(0, 0), (28, 25), (62, 42)], "tip": [(88, 36), (97, 16)],
            "swoops": [[(72, -6), (58, -25), (34, -31), (12, -18)]]},
    "small": {"front": [(0, 0), (38, 44), (84, 78)], "tip": [(114, 72), (126, 46)],
              "swoops": [[(105, 24), (103, 6), (84, -5)], [(66, -5), (48, -15), (26, -17), (9, -8)]]},
    "medium": {"front": [(0, 0), (46, 68), (92, 128)], "tip": [(122, 142), (154, 122), (158, 90)],
               "swoops": [[(134, 64), (153, 42), (150, 14), (138, 0)], [(118, -5), (106, -21), (76, -29)],
                          [(58, -23), (42, -28), (22, -23), (7, -10)]]},
    "big": {"front": [(0, 0), (58, 96), (112, 178)], "tip": [(152, 206), (198, 190), (210, 148)],
            "swoops": [[(182, 110), (210, 84), (208, 42), (190, 22)], [(166, 14), (164, -10), (140, -28), (118, -28)],
                       [(103, -23), (90, -36), (66, -39)], [(50, -32), (36, -36), (18, -28), (6, -12)]]},
}
ORDER = ["nub", "small", "medium", "big"]
# Standing in 3D: turned up a little (degrees) and sized, so the small ones
# perch on the back like the drawn ones, and where they join, raised (m).
PERCH = {"nub": (20, 1.22), "small": (15, 1.16), "medium": (9, 1.05), "big": (7, 1.0)}
RAISE = 0.055


def perch(q, turn, k):
    a = math.radians(turn)
    return Vector((q.x * math.cos(a) - q.y * math.sin(a), q.x * math.sin(a) + q.y * math.cos(a))) * k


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



def outline(stage, take):
    S = STAGES[stage]
    pts = [(0.0, 0.0, 1)] + S["front"][1:] + S["tip"]
    size = max(math.hypot(*p) for p in S["tip"])
    if take == "b":   # the front edge arches forward
        pts = [pts[0]] + [(x - 0.075 * size * math.sin(math.pi * min(1, math.hypot(x, y) / size)), y + 0.02 * size) for x, y in S["front"][1:]] + S["tip"]
    for k, sw in enumerate(S["swoops"]):
        nx, ny = sw[0]
        if take == "b":   # (the notch half filled in: a wave, not a cut)
            before, after = pts[-1], sw[1]
            mx, my = (before[0] + after[0]) / 2, (before[1] + after[1]) / 2
            nx, ny = nx + (mx - nx) * 0.45, ny + (my - ny) * 0.45
        pts.append((nx, ny) if take == "b" else (nx, ny, 1))
        pts += sw[1:]
    return pts


def segments(stage, take, n=26):
    """The outline in matching parts: front and tip, then each swoop."""
    P = outline(stage, take)
    loop = curve(P, 12)
    firsts = [0]
    i = len(STAGES[stage]["front"]) + len(STAGES[stage]["tip"])
    for sw in STAGES[stage]["swoops"]:
        firsts.append(i)
        i += len(sw)
    cuts = [f * 12 for f in firsts] + [len(loop)]
    loop.append(loop[0])
    return [even(loop[a:b + 1], n) for a, b in zip(cuts, cuts[1:])]


def even(pts, n):
    d = [0.0]
    for a, b in zip(pts, pts[1:]):
        d.append(d[-1] + (b - a).length)
    out, k = [], 0
    for i in range(n + 1):
        t = d[-1] * i / n
        while k < len(d) - 2 and d[k + 1] < t:
            k += 1
        out.append(pts[k].lerp(pts[k + 1], (t - d[k]) / max(1e-9, d[k + 1] - d[k])))
    return out


def between(t, take):
    """The wing part way between stages (0 nub … 3 big): the last swoop
    splits and a new one buds out of it."""
    i = min(int(t), 2)
    f = smoothstep(0.0, 1.0, t - i)
    A, B = segments(ORDER[i], take), segments(ORDER[i + 1], take)
    last = even(A[-1], 200)
    A = A[:-1] + [even(last[:125], 26), even(last[124:], 26)]
    loop = []
    for a, b in zip(A, B):
        loop += [p.lerp(q, f) for p, q in zip(a, b)][:-1]
    return loop


def build(name, loop, side, turn, k):
    loop = [perch(q, turn, k) for q in loop]
    s = 1 if side == "R" else -1
    up = Vector((s * 0.52, 0.0, 0.86)).normalized()
    back = Vector((s * 0.16, 1.0, 0.0))
    back = (back - up * back.dot(up)).normalized()
    out = up.cross(back)
    out = out if out.x * s > 0 else -out
    size = max(p.length for p in loop) * PX

    def place(p, h):
        b, a = p.x * PX, p.y * PX
        d = math.hypot(a, b)
        near = 1.0 - 0.35 * smoothstep(0.25 * size, 0.0, d)      # (a little slimmer where it joins)
        return Vector((-s * 0.02, 0, RAISE)) + up * a + back * b + out * (0.16 * d * d + h * near)
    global curve
    keep, curve = curve, lambda q: q                             # (already smooth)
    wing = pillow(name, loop, place, 0.030 + 0.030 * size, 7.0, ACCENT, puff=20.0 + 30.0 * size)
    curve = keep
    paint(wing, solid(ACCENT))
    material(wing, "Skin")
    return wing


def save(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_vertex_color="ACTIVE",
                              export_all_vertex_colors=True, export_apply=False, use_selection=True)


def fresh():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


for take in "ab":
    fresh()
    for st in ORDER:
        for side in "LR":
            build("Wing%s_%s" % (side, st), curve(outline(st, take), 9), side, *PERCH[st])
    save("wings_" + take)
n = next((int(a.split("=")[1]) for a in sys.argv if a.startswith("--morph=")), 0)
if n:
    fresh()
    for i in range(n + 1):
        for side in "LR":
            t = 3.0 * i / n
            j = min(int(t), 2)
            f = smoothstep(0.0, 1.0, t - j)
            at = [a + (b - a) * f for a, b in zip(PERCH[ORDER[j]], PERCH[ORDER[j + 1]])]
            build("Wing%s_m%02d" % (side, i), between(t, "a"), side, *at)
    save("wings_grow")
