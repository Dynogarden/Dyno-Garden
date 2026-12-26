"""The owner picked the "Lid" ones: they're in the game now (tools/make_faces.py).
Drafts: the special eyes redone on the standard teardrop eye, instead of a
wider, rounder one of their own. Adds them to a copy of the game's face models
(run it on a copy of the godot folder, never the real one):

    blender -b --factory-startup --python concepts/standard_eyes/draft_eyes.py -- --game=<copy of godot> [--only=blob]

Two ways: "Lid" (the standard eye, its top tucked under a small lid) and "Brow"
(the whole standard eye with a little brow over it; sleepy, just half shut), and two extras: "Wide" (a bit bigger) and "Lash" (two small lashes)."""
import os, sys
GAME = os.path.abspath(next(a.split("=", 1)[1] for a in sys.argv if a.startswith("--game=")))
__file__ = os.path.join(GAME, "tools", "make_faces.py")
src = open(__file__, encoding="utf-8").read()
HOOK = "        # Cheerful: closed"
assert HOOK in src
head, tail = src.split("\nonly = [", 1)

# Lids: as in make_faces.py LIDS, but on the eye as it is ("big" 1, 1).
DRAFT_LIDS = {
    "Sleepylid": {"at": 0.014, "tilt": 7, "big": (1.0, 1.0), "line": 0.0100, "front": 0.003, "back": 0.012},
    "Sleepybrow": {"at": 0.006, "tilt": 5, "big": (1.0, 1.0), "line": 0.0080, "front": -0.007, "back": -0.007},
    "Shylid": {"at": 0.032, "tilt": 30, "big": (1.0, 1.0), "line": 0.0085, "front": 0.000, "back": 0.009},
    "Bravelid": {"at": 0.030, "tilt": -32, "big": (1.0, 1.0), "line": 0.0110, "front": 0.007, "back": 0.004},
}
# Brows: height over the eye's middle, tilt, half length, thickness, bow.
DRAFT_BROWS = {
    "Shybrow": (0.122, 40, 0.040, 0.0100, 0.008),
    "Bravebrow": (0.104, -24, 0.052, 0.0125, 0.004),
}


def whole(eye, big=1.0, cut=None):
    bm = bmesh.new()
    bm.from_mesh(eye.data)
    for v in bm.verts:
        v.co = Vector((v.co.x, v.co.y * big, v.co.z * big))
    return bm


def stroke(bm, eye, s, body, pts, r):
    o = eye_line(eye, s, body, pts, r, (1.0, 1.0), "Stroke")
    bm.from_mesh(o.data)
    bpy.data.objects.remove(o, do_unlink=True)


def draft(eye, side, s, body, k, root):
    for kind in DRAFT_LIDS:
        lidded(eye, side, s, body, kind, k, root)
    for kind, (up, tilt, half, r, bow) in DRAFT_BROWS.items():
        bm = whole(eye)
        a = math.radians(tilt)
        pts = [(half * u * k, (up - math.tan(a) * half * u + bow * (1 - u * u)) * k) for u in [-1 + i / 7 for i in range(15)]]
        stroke(bm, eye, s, body, pts, r * k)
        put_eye("Eye" + kind + side, bm, eye, root)
    put_eye("EyeWide" + side, whole(eye, 1.24), eye, root)
    bm = whole(eye)
    for y0, z0, y1, z1 in ((0.026, 0.060, 0.076, 0.094), (0.042, 0.026, 0.094, 0.040)):
        pts = [((y0 + (y1 - y0) * i / 8) * k, (z0 + (z1 - z0) * i / 8 - 0.008 * math.sin(math.pi * i / 8)) * k) for i in range(9)]
        stroke(bm, eye, s, body, pts, 0.0095 * k)
    put_eye("EyeLash" + side, bm, eye, root)


code = head.replace(HOOK, "        draft(eye, side, s, body, k, root)\n" + HOOK)
exec(compile(code, __file__, "exec"))
LIDS.update({})
_kinds = dict(LIDS)
LIDS_ALL = {**LIDS, **DRAFT_LIDS}


class _Lids(dict):
    """Loops over the game's own kinds, but knows the drafts' too."""
    def __getitem__(self, k):
        return LIDS_ALL[k]


LIDS = _Lids(_kinds)
only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
for sp in ("blob", "triceratops", "flyno", "run_dino", "swim_dino"):
    if not only or sp in only[0]:
        faces(sp)
