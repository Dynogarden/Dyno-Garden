"""Concept only (not in the game yet): grown blobs sculpted from the baby, instead of
the baby stretched (today's grown blob), and a slightly tidied baby (T). Each keeps
the baby's head, wings, toes and tail ball. show_concept.gd takes the pictures.
Run: blender -b --factory-startup --python-exit-code 1 --python concepts/blob_growing_up/make_concept.py [-- A,B]"""
import os
MINE = os.path.dirname(os.path.abspath(__file__))
_tool = os.path.join(MINE, "..", "..", "godot", "tools", "make_models.py")
_src = open(_tool, encoding="utf-8").read()
__file__ = os.path.abspath(_tool)
exec(compile(_src[:_src.rindex("\nmain()")], _tool, "exec"))
OUT = os.path.join(MINE, "models")
record_glows = lambda root, filename: None

# In m, Blender's way up (z up, facing -y). head: how far it moves from the baby's
# (y, z), its size. body: lumps (middle, radii, how firm). legs: where (x, y of the
# front ones, then the back ones), hip height, radii at the top, the ankle and the
# foot. tail: from, to, how its middle bends, radii. chest: the pale shield's middle,
# half its height, half its width. spots: freckles on its back (x, y, radius).
H = 1.8
DRAFTS = {
    "T": {"name": "The baby, tidied",
          "head": ((0.0, 0.0), 1.0),
          "body": [((0, 0.10, 0.475), (0.29, 0.38, 0.245)), ((0, 0.22, 0.54), (0.25, 0.26, 0.22)), ((0, -0.12, 0.60), (0.20, 0.22, 0.20)), ((0, -0.29, 0.50), (0.20, 0.22, 0.25)),
                   ((0, -0.36, 0.70), (0.165, 0.21, 0.17)), ((0, -0.38, 0.86), (0.16, 0.21, 0.16))],
          "legs": ((0.215, -0.19), (0.225, 0.29)), "hip": 0.30, "leg": (0.140, 0.102, 0.120), "haunch": ((0.13, 0.15, 0.17), (0.145, 0.18, 0.19)),
          "tail": ((0, 0.38, 0.50), (0, 0.80, 0.78), (0, 0.03, -0.075), (0.175, 0.125, 0.082, 0.052, 0.034)), "ball": 0.105,
          "chest": (0.45, 0.40, 0.15), "shoulder": (-0.03, 0.70), "spots": ()},
    "A": {"name": "Big kid",
          "head": ((-0.08, 0.17), 0.95),
          "body": [((0, 0.12, 0.60), (0.30, 0.43, 0.26)), ((0, 0.28, 0.66), (0.26, 0.28, 0.24)), ((0, -0.17, 0.70), (0.215, 0.26, 0.23)), ((0, -0.35, 0.61), (0.205, 0.22, 0.27)),
                   ((0, -0.40, 0.82), (0.170, 0.20, 0.18)), ((0, -0.44, 0.98), (0.155, 0.19, 0.17))],
          "legs": ((0.215, -0.24), (0.235, 0.36)), "hip": 0.40, "leg": (0.155, 0.108, 0.132), "haunch": ((0.14, 0.16, 0.20), (0.16, 0.21, 0.23)),
          "tail": ((0, 0.46, 0.64), (0, 1.06, 0.90), (0, 0.06, -0.14), (0.20, 0.145, 0.10, 0.065, 0.040)), "ball": 0.118,
          "chest": (0.56, 0.46, 0.155), "shoulder": (-0.09, 0.84),
          "spots": ((0.000, 0.05, 0.056), (0.135, 0.12, 0.048), (-0.125, 0.16, 0.054), (0.020, 0.25, 0.046), (-0.240, 0.06, 0.034), (0.245, 0.03, 0.036), (0.170, 0.25, 0.032))},
    "B": {"name": "Gentle giant",
          "head": ((-0.19, 0.36), 0.84),
          "body": [((0, 0.16, 0.66), (0.325, 0.44, 0.29)), ((0, 0.27, 0.74), (0.27, 0.31, 0.25)), ((0, -0.15, 0.73), (0.235, 0.28, 0.25)), ((0, -0.33, 0.68), (0.205, 0.22, 0.28)),
                   ((0, -0.40, 0.90), (0.165, 0.185, 0.18)), ((0, -0.47, 1.06), (0.145, 0.165, 0.17)), ((0, -0.53, 1.20), (0.135, 0.155, 0.15))],
          "legs": ((0.225, -0.22), (0.25, 0.38)), "hip": 0.45, "leg": (0.170, 0.116, 0.142), "haunch": ((0.15, 0.17, 0.22), (0.18, 0.225, 0.25)),
          "tail": ((0, 0.50, 0.68), (0, 1.30, 0.72), (0, 0.0, -0.20), (0.215, 0.155, 0.105, 0.068, 0.040)), "ball": 0.112,
          "chest": (0.70, 0.56, 0.150), "shoulder": (-0.06, 0.91),
          "spots": ((0.000, 0.05, 0.059), (0.142, 0.12, 0.050), (-0.131, 0.16, 0.057), (0.021, 0.25, 0.048), (-0.252, 0.06, 0.036), (0.257, 0.03, 0.038), (0.179, 0.25, 0.034))},
    "C": {"name": "Cuddly pudge",
          "head": ((-0.03, 0.12), 0.98),
          "body": [((0, 0.13, 0.55), (0.46, 0.47, 0.37)), ((0, 0.24, 0.63), (0.38, 0.35, 0.32)), ((0, -0.13, 0.66), (0.28, 0.27, 0.26)), ((0, -0.27, 0.53), (0.31, 0.27, 0.30)),
                   ((0, -0.37, 0.80), (0.185, 0.22, 0.19)), ((0, -0.41, 0.95), (0.165, 0.20, 0.17))],
          "legs": ((0.265, -0.19), (0.30, 0.33)), "hip": 0.27, "leg": (0.165, 0.135, 0.152), "haunch": ((0.15, 0.17, 0.17), (0.19, 0.22, 0.21)),
          "tail": ((0, 0.48, 0.58), (0, 0.92, 0.92), (0, 0.07, -0.10), (0.26, 0.195, 0.14, 0.092, 0.055)), "ball": 0.138,
          "chest": (0.50, 0.44, 0.225), "shoulder": (-0.03, 0.86),
          "spots": ((0.000, 0.05, 0.067), (0.162, 0.12, 0.058), (-0.150, 0.16, 0.065), (0.024, 0.25, 0.055), (-0.288, 0.06, 0.041), (0.294, 0.03, 0.043), (0.204, 0.25, 0.038))},
    "D": {"name": "Little dragon",
          "head": ((-0.13, 0.30), 0.87),
          "body": [((0, 0.10, 0.66), (0.245, 0.42, 0.215)), ((0, 0.31, 0.67), (0.225, 0.25, 0.225)), ((0, -0.16, 0.76), (0.215, 0.26, 0.24)), ((0, -0.32, 0.72), (0.215, 0.23, 0.28)),
                   ((0, -0.39, 0.93), (0.160, 0.185, 0.18)), ((0, -0.45, 1.08), (0.142, 0.17, 0.16))],
          "legs": ((0.195, -0.23), (0.21, 0.38)), "hip": 0.47, "leg": (0.145, 0.090, 0.122), "haunch": ((0.125, 0.155, 0.22), (0.15, 0.22, 0.25)),
          "tail": ((0, 0.47, 0.68), (0, 1.20, 1.06), (0, 0.10, -0.22), (0.165, 0.120, 0.084, 0.056, 0.036)), "ball": 0.112,
          "chest": (0.74, 0.52, 0.150), "shoulder": (-0.09, 0.93),
          "spots": ((0.000, 0.05, 0.049), (0.119, 0.12, 0.042), (-0.110, 0.16, 0.048), (0.018, 0.25, 0.040), (-0.211, 0.06, 0.030), (0.216, 0.03, 0.032), (0.150, 0.25, 0.028))},
}
HEAD0 = Vector((0, -0.42, 1.05))


def limb(name, d, x, y, back):
    """A leg that's thick at the thigh and narrows to the ankle, on a round foot."""
    top, ankle, foot = d["leg"]
    h = d["hip"]
    if back:
        top *= 1.1
    m = meta_object(name, location=(x, y, h))
    fz = foot * 0.80
    knee = -0.012 if back else 0.008
    chain(m, [((0, 0, 0.04), top), ((0, knee, -h * 0.42), (top * 0.45 + ankle * 0.55)), ((0, 0.004, -h + fz + 0.03), ankle)])
    ellipsoid(m, (0, -0.014, -h + fz), (foot, foot * 1.20, fz))
    leg = to_mesh(m)
    paint(leg, solid((0, 0, 0)))
    material(leg, "Skin")
    add_toes(leg, (foot, foot * 1.20, fz), h, y=-0.014)
    return leg


def build(key):
    global HEAD
    d = DRAFTS[key]
    clear_scene()
    (dy, dz), k = d["head"]
    move = Vector((0, dy, dz))
    HEAD = HEAD0 + move
    root = empty("Dino", (0, 0, 0))
    m = meta_object("Body", resolution=0.024)
    for q in d["body"]:
        ellipsoid(m, q[0], q[1], stiffness=q[2] if len(q) > 2 else 2.0)
    for (x, y), hr, x_in in zip(d["legs"], d["haunch"], (0.80, 0.78)):
        for s in (-1, 1):
            ellipsoid(m, (s * x * x_in, y, d["hip"] + hr[2] * 0.42), hr, stiffness=1.7)
    for part in ("skull", "dome", "nape", "snout", "jaw"):
        c, r = face(CUTE_HEAD[part], "run_dino")
        ellipsoid(m, tuple(HEAD + (Vector(c) - HEAD0) * k), tuple(q * k for q in r), stiffness=HEAD_BLEND.get(part, 2.0))
    body = to_mesh(m)
    ovals, spots = [], []
    aim, radii = CUTE_FACE["cheek"]
    for s in (-1, 1):
        hit, _ = surface_point(body, HEAD + Vector((s * aim[0], aim[1], aim[2])) * k, HEAD)
        if hit:
            ovals.append((hit, Vector(radii) * k))
        by = d["legs"][1][1]
        top = d["hip"] + 0.27
        for y, z, r in ((0.02, 0.03, 0.032), (0.07, -0.05, 0.020), (-0.08, -0.02, 0.026)):
            hit, _ = surface_point(body, (s * 0.9, by + y, top + z + 0.1), (0, by + y, top + z - 0.1))
            if hit:
                spots.append((hit, r))
    for x, y, r in d["spots"]:
        hit, _ = surface_point(body, (x, y, d["shoulder"][1] + 0.35), (x, y, 0.4))
        if hit and r:
            spots.append((hit, r))
    zc, zh, wide = d["chest"]
    by = d["legs"][1][1]
    bottom = d["hip"]

    def shield(z):
        if z > zc:
            return wide * math.sqrt(max(0.0, 1.0 - ((z - zc) / zh) ** 2))
        return wide * max(0.0, (z - (zc - zh)) / zh) ** 0.75
    jaw = HEAD.z + (0.725 - HEAD0.z) * k

    def mask(p, n):
        pale = 0.0
        if p.y < -0.10 and (n.y < -0.2 or (n.z < -0.5 and p.z < bottom + 0.15)):
            pale = ramp(min(shield(p.z) - abs(p.x), jaw - p.z))
        if -0.16 < p.y < by - 0.02 and n.z < -0.5:
            pale = max(pale, ramp(min(bottom + 0.06 - p.z, wide - abs(p.x))))
        speck = 0.0
        for c, r in ovals:
            q = p - c
            speck = max(speck, ramp((1.0 - math.sqrt((q.x / r.x) ** 2 + (q.y / r.y) ** 2 + (q.z / r.z) ** 2)) * r.z))
        for c, r in spots:
            speck = max(speck, ramp(r - (p - c).length))
        return (pale, speck, 0.0, 1.0)
    paint(body, mask)
    material(body, "Skin")
    parts = [body]
    (fx, fy), (bx, by_) = d["legs"]
    for n, x, y, back in (("LegFL", -fx, fy, 0), ("LegFR", fx, fy, 0), ("LegBL", -bx, by_, 1), ("LegBR", bx, by_, 1)):
        parts.append(limb(n, d, x, y, back))
    a, b, bend, radii = d["tail"]
    parts.append(dino_tail(dict(BABY, tail_base=a, tail_tip=b, tail_bend=bend, tail_r=radii, tail_ball=d["ball"])))
    aim = CUTE_FACE["eye_aim"]
    for e in dino_eyes(body, dict(CUTE_FACE, eye_aim=tuple(q * k for q in aim), eye_size=CUTE_FACE["eye_size"] * k)):
        if e.name.startswith("Squint"):
            bpy.data.objects.remove(e, do_unlink=True)
        else:
            parts.append(e)
    for side in ("L", "R"):
        parts += dino_wings(side, body, dict(BABY, shoulder=d["shoulder"]))
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, key + ".glb")


only = sys.argv[sys.argv.index("--") + 1].split(",") if "--" in sys.argv else list(DRAFTS)
for key in only:
    build(key)
