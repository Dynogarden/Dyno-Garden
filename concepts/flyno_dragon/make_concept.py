"""Concept only (not in the game): Flyno with the "Little dragon" build from the
grown blob drafts (../blob_growing_up): high chest, small waist, longer legs that
narrow to the ankle, a tail swept up in a curve. It keeps its own head, feather
crest, angel wings and puffball. show_concept.gd takes the pictures.
Run: blender -b --factory-startup --python-exit-code 1 --python concepts/flyno_dragon/make_concept.py [-- 1,2]"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
__file__ = os.path.join(HERE, "..", "blob_growing_up", "make_concept.py")
_blobs = open(__file__, encoding="utf-8").read()
exec(compile(_blobs[:_blobs.rindex("\nonly = ")], __file__, "exec"))   # (limb, and all of make_models.py)
OUT = os.path.join(HERE, "models")

# The same names as DRAFTS there: body = middle, waist, hips, chest, neck lumps. Never
# an even tube (the owner's rule): a deep chest, a waist tucked up, round hips.
FLYERS = {
    "1": {"head": ((-0.06, 0.13), 0.97),
          "body": [((0, 0.00, 0.67), (0.205, 0.28, 0.205)), ((0, 0.21, 0.725), (0.145, 0.24, 0.112)), ((0, 0.37, 0.69), (0.185, 0.20, 0.180)), ((0, -0.24, 0.69), (0.180, 0.21, 0.235)),
                   ((0, -0.10, 0.78), (0.170, 0.21, 0.165)), ((0, -0.36, 0.86), (0.150, 0.18, 0.17))],
          "legs": ((0.180, -0.20), (0.190, 0.39)), "hip": 0.47, "leg": (0.118, 0.080, 0.106), "haunch": ((0.110, 0.140, 0.17), (0.125, 0.185, 0.205)),
          "tail": ((0, 0.49, 0.71), (0, 1.36, 1.12), (0, 0.07, -0.20), (0.155, 0.114, 0.080, 0.055, 0.038)), "ball": 0.122,
          "chest": (0.66, 0.44, 0.135), "shoulder": (-0.05, 0.82)},
    "2": {"head": ((-0.13, 0.27), 0.92),
          "body": [((0, 0.14, 0.795), (0.150, 0.36, 0.118)), ((0, 0.38, 0.755), (0.195, 0.21, 0.195)), ((0, -0.15, 0.76), (0.215, 0.25, 0.225)), ((0, -0.31, 0.74), (0.200, 0.22, 0.280)),
                   ((0, -0.38, 0.97), (0.155, 0.18, 0.18)), ((0, -0.43, 1.10), (0.142, 0.17, 0.16))],
          "legs": ((0.185, -0.24), (0.200, 0.42)), "hip": 0.53, "leg": (0.130, 0.080, 0.112), "haunch": ((0.115, 0.150, 0.21), (0.140, 0.210, 0.240)),
          "tail": ((0, 0.51, 0.74), (0, 1.44, 1.26), (0, 0.11, -0.27), (0.160, 0.116, 0.080, 0.054, 0.036)), "ball": 0.124,
          "chest": (0.80, 0.52, 0.140), "shoulder": (-0.08, 0.96)},
    "3": {"head": ((-0.24, 0.31), 0.88),
          "body": [((0, 0.18, 0.800), (0.138, 0.44, 0.108)), ((0, 0.50, 0.750), (0.188, 0.22, 0.190)), ((0, -0.17, 0.76), (0.210, 0.27, 0.225)), ((0, -0.36, 0.77), (0.195, 0.22, 0.275)),
                   ((0, -0.46, 1.00), (0.150, 0.175, 0.18)), ((0, -0.53, 1.13), (0.138, 0.165, 0.16))],
          "legs": ((0.180, -0.27), (0.190, 0.55)), "hip": 0.52, "leg": (0.122, 0.074, 0.108), "haunch": ((0.110, 0.150, 0.21), (0.130, 0.205, 0.230)),
          "tail": ((0, 0.63, 0.78), (0, 1.78, 1.20), (0, 0.08, -0.25), (0.155, 0.112, 0.078, 0.053, 0.036)), "ball": 0.126,
          "chest": (0.82, 0.52, 0.132), "shoulder": (-0.12, 0.97)},
}
WAS = dict(FLY)


def build_flyno(key):
    global HEAD, FLY
    d = FLYERS[key]
    clear_scene()
    (dy, dz), k = d["head"]
    H0 = Vector(WAS["head"])
    HEAD = H0 + Vector((0, dy, dz))
    to = lambda c: HEAD + (Vector(c) - H0) * k
    root = empty("Dino", (0, 0, 0))
    m = meta_object("Body", resolution=0.024)
    for c, r in d["body"]:
        ellipsoid(m, c, r)
    for (x, y), hr, x_in in zip(d["legs"], d["haunch"], (0.80, 0.78)):
        for s in (-1, 1):
            ellipsoid(m, (s * x * x_in, y, d["hip"] + hr[2] * 0.42), hr, stiffness=1.7)
    for part in ("skull", "dome", "nape", "jaw", "snout", "nose"):
        c, r = WAS[part]
        ellipsoid(m, tuple(to(c)), tuple(q * k for q in r), stiffness=HEAD_BLEND.get(part, 2.0))
    body = to_mesh(m)
    ovals, spots = [], []
    aim, radii = CUTE_FACE["cheek"]
    by = d["legs"][1][1]
    for s in (-1, 1):
        hit, _ = surface_point(body, HEAD + Vector((s * aim[0], aim[1], aim[2])) * k, HEAD)
        if hit:
            ovals.append((hit, Vector(radii) * k))
        for y, z, r in ((0.00, 0.31, 0.030), (0.06, 0.23, 0.019), (-0.09, 0.27, 0.025)):
            hit, _ = surface_point(body, (s * 0.9, by + y, d["hip"] + z + 0.1), (0, by + y, d["hip"] + z - 0.1))
            if hit:
                spots.append((hit, r))
    zc, zh, wide = d["chest"]
    jaw = to((0, 0, 0.775)).z

    def mask(p, n):
        pale = 0.0
        if p.y < -0.10 and (n.y < -0.2 or (n.z < -0.5 and p.z < d["hip"] + 0.15)):
            up = (p.z - zc) / zh
            half = wide * (math.sqrt(max(0.0, 1.0 - up * up)) if up > 0 else max(0.0, 1.0 + up) ** 0.75)
            pale = ramp(min(half - abs(p.x), jaw - p.z))
        if -0.16 < p.y < by - 0.02 and n.z < -0.5:
            pale = max(pale, ramp(min(d["hip"] + 0.24 - p.z, wide - abs(p.x))))
        return (pale, speckle_amount(p, ovals, spots), 0.0, 1.0)
    paint(body, mask)
    material(body, "Skin")
    parts = [body]
    (fx, fy), (bx, by_) = d["legs"]
    for n, x, y, back in (("LegFL", -fx, fy, 0), ("LegFR", fx, fy, 0), ("LegBL", -bx, by_, 1), ("LegBR", bx, by_, 1)):
        parts.append(limb(n, d, x, y, back))
    a, b, bend, rs = d["tail"]
    spec = dict(WAS, tail_base=a, tail_tip=b, tail_bend=bend, tail_r=rs, tail_ball=d["ball"], shoulder=d["shoulder"],
                eye_aim=tuple(q * k for q in WAS["eye_aim"]), eye_size=WAS["eye_size"] * k)
    parts.append(dino_tail(spec))
    for e in dino_eyes(body, spec):
        if e.name.startswith("Squint"):
            bpy.data.objects.remove(e, do_unlink=True)
        else:
            parts.append(e)
    for side in ("L", "R"):
        parts += dino_wings(side, body, spec)
    FLY = dict(WAS, crest=[((x * k, to((0, y, 0)).y), way, L * k, W * k) for (x, y), way, L, W in WAS["crest"]])
    fly_crest(body)
    for p in parts:
        if p.parent is None:
            parent_keep(p, root)
    export(root, key + ".glb")


for key in (sys.argv[sys.argv.index("--") + 1].split(",") if "--" in sys.argv else FLYERS):
    build_flyno(key)
