"""Concept only (not in the game): grown blobs that stay close to the first grown design
(long body, chunky legs, big tail ball, pale nubs along the tail), with its flat back,
pipe legs and stiff tail softened. Built like concepts/blob_growing_up/make_concept.py.
Run: blender -b --factory-startup --python-exit-code 1 --python concepts/blob_first_design/make_concept.py [-- E,F]"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
_base = os.path.join(HERE, "..", "blob_growing_up", "make_concept.py")
_text = open(_base, encoding="utf-8").read()
__file__ = os.path.abspath(_base)
exec(compile(_text[:_text.rindex("\nonly = ")], _base, "exec"))
OUT = os.path.join(HERE, "models")

FRECKLES = ((0.0, 0.20, 0.060), (0.135, 0.09, 0.048), (-0.135, 0.09, 0.048), (0.16, 0.31, 0.044), (-0.16, 0.31, 0.044), (0.04, 0.40, 0.034))
NUBS = ((0.30, 0.040), (0.56, 0.048), (0.82, 0.056))   # along the tail: how far back, radius (spread out, bigger toward the ball)
BIG_KID = DRAFTS["A"]["spots"]
DRAFTS = {
    "E": {"name": "First design, tidied",
          "head": ((-0.16, 0.20), 1.0),
          "body": [((0, 0.13, 0.60), (0.33, 0.52, 0.265)), ((0, 0.31, 0.64), (0.28, 0.32, 0.25)), ((0, -0.22, 0.71), (0.225, 0.28, 0.23)), ((0, -0.43, 0.62), (0.215, 0.23, 0.28)),
                   ((0, -0.49, 0.84), (0.175, 0.21, 0.18)), ((0, -0.53, 1.02), (0.160, 0.20, 0.17))],
          "legs": ((0.250, -0.33), (0.260, 0.42)), "hip": 0.38, "leg": (0.165, 0.130, 0.150), "haunch": ((0.15, 0.17, 0.19), (0.165, 0.20, 0.21)),
          "tail": ((0, 0.52, 0.62), (0, 1.13, 1.00), (0, 0.07, -0.12), (0.215, 0.155, 0.100, 0.062, 0.040)), "ball": 0.135,
          "chest": (0.58, 0.46, 0.165), "shoulder": (-0.13, 0.86), "spots": FRECKLES, "nubs": NUBS},
    "F": {"name": "First design, rounder",
          "head": ((-0.14, 0.19), 1.0),
          "body": [((0, 0.13, 0.59), (0.375, 0.50, 0.305)), ((0, 0.28, 0.66), (0.31, 0.33, 0.27)), ((0, -0.20, 0.70), (0.240, 0.28, 0.24)), ((0, -0.40, 0.60), (0.245, 0.24, 0.29)),
                   ((0, -0.47, 0.83), (0.180, 0.21, 0.18)), ((0, -0.51, 1.01), (0.162, 0.20, 0.17))],
          "legs": ((0.260, -0.31), (0.275, 0.40)), "hip": 0.35, "leg": (0.170, 0.136, 0.156), "haunch": ((0.15, 0.17, 0.18), (0.175, 0.21, 0.21)),
          "tail": ((0, 0.51, 0.62), (0, 1.07, 0.98), (0, 0.07, -0.12), (0.235, 0.172, 0.114, 0.072, 0.045)), "ball": 0.142,
          "chest": (0.56, 0.46, 0.190), "shoulder": (-0.12, 0.87), "spots": FRECKLES, "nubs": NUBS},
    "G": {"name": "Halfway to Big kid",
          "head": ((-0.12, 0.19), 0.975),
          "body": [((0, 0.125, 0.60), (0.315, 0.475, 0.262)), ((0, 0.29, 0.65), (0.27, 0.30, 0.245)), ((0, -0.195, 0.705), (0.22, 0.27, 0.23)), ((0, -0.39, 0.615), (0.21, 0.225, 0.275)),
                   ((0, -0.445, 0.83), (0.172, 0.205, 0.18)), ((0, -0.485, 1.00), (0.157, 0.195, 0.17))],
          "legs": ((0.232, -0.285), (0.248, 0.39)), "hip": 0.39, "leg": (0.160, 0.118, 0.140), "haunch": ((0.145, 0.165, 0.195), (0.162, 0.205, 0.22)),
          "tail": ((0, 0.49, 0.63), (0, 1.10, 0.95), (0, 0.065, -0.13), (0.207, 0.150, 0.100, 0.063, 0.040)), "ball": 0.127,
          "chest": (0.57, 0.46, 0.160), "shoulder": (-0.11, 0.85), "spots": FRECKLES, "nubs": NUBS},
    # Big kid (the one in the game), with a bigger head on a smaller, stockier body.
    "H": {"name": "Big kid, bigger head",
          "head": ((-0.055, 0.10), 1.03),
          "body": [((0, 0.11, 0.545), (0.290, 0.385, 0.250)), ((0, 0.25, 0.60), (0.252, 0.255, 0.232)), ((0, -0.155, 0.645), (0.210, 0.24, 0.22)), ((0, -0.325, 0.55), (0.20, 0.215, 0.255)),
                   ((0, -0.375, 0.755), (0.172, 0.20, 0.17)), ((0, -0.415, 0.91), (0.160, 0.195, 0.165))],
          "legs": ((0.205, -0.22), (0.222, 0.325)), "hip": 0.345, "leg": (0.150, 0.112, 0.130), "haunch": ((0.135, 0.155, 0.18), (0.155, 0.20, 0.21)),
          "tail": ((0, 0.42, 0.585), (0, 0.95, 0.845), (0, 0.055, -0.125), (0.19, 0.14, 0.097, 0.063, 0.040)), "ball": 0.115,
          "chest": (0.505, 0.43, 0.152), "shoulder": (-0.08, 0.775), "spots": BIG_KID, "nubs": ()},
    "I": {"name": "Big kid, bigger head still",
          "head": ((-0.03, 0.055), 1.08),
          "body": [((0, 0.105, 0.515), (0.285, 0.36, 0.243)), ((0, 0.235, 0.565), (0.247, 0.24, 0.225)), ((0, -0.14, 0.61), (0.205, 0.23, 0.21)), ((0, -0.31, 0.52), (0.197, 0.213, 0.25)),
                   ((0, -0.365, 0.72), (0.172, 0.205, 0.17)), ((0, -0.40, 0.88), (0.162, 0.205, 0.165))],
          "legs": ((0.205, -0.205), (0.22, 0.305)), "hip": 0.315, "leg": (0.146, 0.114, 0.128), "haunch": ((0.133, 0.153, 0.17), (0.15, 0.19, 0.195)),
          "tail": ((0, 0.395, 0.55), (0, 0.885, 0.81), (0, 0.05, -0.11), (0.185, 0.135, 0.093, 0.060, 0.038)), "ball": 0.113,
          "chest": (0.475, 0.41, 0.150), "shoulder": (-0.06, 0.74), "spots": BIG_KID, "nubs": ()},
}

_plain_tail = dino_tail
_nubs = ()


def dino_tail(spec=None):
    """The usual tail, with pale nubs set along the top of it."""
    tail = _plain_tail(spec)
    tip = Vector(spec["tail_tip"]) - Vector(spec["tail_base"])
    bm = bmesh.new()
    bm.from_mesh(tail.data)
    col = bm.verts.layers.float_color.get("Col")
    bm.verts.ensure_lookup_table()
    skin = [v.co.copy() for v in bm.verts]
    for t, r in _nubs:
        # Half sunk into the skin, right on top of the tail there.
        c = max((p for p in skin if abs(p.y - tip.y * t) < 0.03 and abs(p.x) < 0.04), key=lambda p: p.z)
        c = Vector((0, tip.y * t, c.z + r * 0.1))
        for v in bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=r)["verts"]:
            v.co = v.co + c
            v[col] = ACCENT + (1.0,)
            for f in v.link_faces:
                f.smooth = True
    bm.to_mesh(tail.data)
    bm.free()
    return tail


only = sys.argv[sys.argv.index("--") + 1].split(",") if "--" in sys.argv else list(DRAFTS)
for key in only:
    _nubs = DRAFTS[key]["nubs"]
    build(key)
