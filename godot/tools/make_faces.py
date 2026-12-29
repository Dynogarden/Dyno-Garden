"""Builds the faces dinos hatch with (models/face_<dino>.glb, one per dino,
sculpted onto its own head; run after make_models.py changes a dino's head).
With Blender:

    blender -b --factory-startup --python godot/tools/make_faces.py
    (-- --only=blob,flyno does just these)

then `godot --headless --path godot --import`. After the owner's list: eyes that
are sleepy, always cheerful, shy or brave, and mouths that are little v and ^,
curved smiles and frowns, or squiggles. Which dino gets which: scripts/dino_face.gd,
Tune.FACES. The usual round eyes are the dino's own (make_models.py dino_eyes);
these take their place, in the very same spot. Uses make_models.py's helpers."""
import os, sys
TOOL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_models.py")
src = open(TOOL, encoding="utf-8").read().rstrip()
assert src.endswith("main()")
__file__ = TOOL
exec(compile(src[:-len("main()")], TOOL, "exec"))

# Eyes with a lid: the usual eye, just as slim (the owner found wider ones didn't
# belong), its top tucked under a small lid. Where the lid crosses (m above the
# eye's middle), its tilt (degrees; + its outer end hangs down, - its inner end),
# the lid's line (thickness, how far past the eye it goes in front, behind).
LIDS = {
    "Sleepy": {"at": 0.014, "tilt": 7, "line": 0.0100, "front": 0.003, "back": 0.012},
    "Shy": {"at": 0.032, "tilt": 30, "line": 0.0085, "front": 0.000, "back": 0.009},
    "Brave": {"at": 0.030, "tilt": -32, "line": 0.0110, "front": 0.007, "back": 0.004},
}
# Mouths: [degrees round the face from the front, height] by u (-1 to 1), thickness.
MOUTHS = {
    "Vee": (lambda u: (10 * u, 0.060 * abs(u) - 0.030), 0.0140),
    "Caret": (lambda u: (10 * u, 0.030 - 0.060 * abs(u)), 0.0140),
    # (Short ones: the owner found mouths reaching round the head uncanny.)
    "Smile": (lambda u: (16.5 * u, 0.062 * abs(u) ** 2.1 - 0.030), 0.0140),
    "Frown": (lambda u: (15.5 * u, 0.028 - 0.058 * abs(u) ** 2.1), 0.0140),
    "Squiggle": (lambda u: (20 * u, 0.024 * math.sin(u * math.pi * 2.5)), 0.0130),
    "Wobbly": (lambda u: (24 * u, 0.020 * math.sin(u * math.pi * 1.6 + 0.5) + 0.030 * u), 0.0135),
}
MOUTH_H = {"blob": -0.215, "triceratops": -0.215, "flyno": -0.215, "run_dino": -0.215, "swim_dino": -0.150}   # below the eyes


def line(m, pts, r):
    """A round-ended ink stroke, a little thinner toward its ends."""
    n = len(pts)
    for (i, a), b in zip(enumerate(pts), pts[1:]):
        steps = max(1, int((b - a).length / 0.004))
        for j in range(steps):
            u = (i + j / steps) / (n - 1)
            ball(m, tuple(a.lerp(b, j / steps)), r * (0.62 + 0.38 * math.sin(math.pi * min(1.0, max(0.0, u)))))
    ball(m, tuple(pts[-1]), r * 0.62)


def inked(m):
    o = to_mesh(m)
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    return o


def rounder(co, big):
    return Vector((co.x, co.y * big[0], co.z * big[1]))


def eye_line(eye, s, body, pts, r, big, name):
    """A stroke over the eye and the skin round it; pts: (y, z) on the eye."""
    dg = bpy.context.evaluated_depsgraph_get()
    skins = [BVHTree.FromObject(body, dg)]
    M = eye.matrix_world
    out = M.to_3x3() @ Vector((s, 0, 0))
    dome = BVHTree.FromPolygons([M @ rounder(v.co, big) for v in eye.data.vertices], [p.vertices[:] for p in eye.data.polygons])
    path = []
    for y, z in pts:
        p = M @ Vector((0, y, z))
        hits = [t.ray_cast(p + out * 0.4, -out) for t in skins + [dome]]
        q = max((h[0] for h in hits if h[0] is not None), key=lambda h: h.dot(out))
        path.append(M.inverted() @ (q + out * r * 0.35))
    m = meta_object(name, resolution=0.006)
    line(m, path, r)
    return inked(m)


def lidded(eye, side, s, body, kind, k, root):
    L = LIDS[kind]
    a, h = math.radians(L["tilt"]), L["at"] * k
    bm = bmesh.new()
    bm.from_mesh(eye.data)
    cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, h), plane_no=(0, math.sin(a), math.cos(a)), clear_outer=True)
    ys = [v.co.y for v in cut["geom_cut"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if len(e.link_faces) == 1])
    y0, y1 = min(ys) - L["front"] * k, max(ys) + L["back"] * k
    pts = []
    for i in range(15):
        y = y0 + (y1 - y0) * i / 14
        bow = 0.010 * k * math.sin(math.pi * i / 14)   # (a lid's curved, not a ruler)
        pts.append((y, h - math.tan(a) * y + bow))
    lid = eye_line(eye, s, body, pts, L["line"] * k, (1.0, 1.0), "Lid")
    bm.from_mesh(lid.data)
    bpy.data.objects.remove(lid, do_unlink=True)
    put_eye("Eye" + kind + side, bm, eye, root)


def put_eye(name, bm, eye, root):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_mode = "QUATERNION"
    o.location = eye.location
    o.rotation_quaternion = eye.rotation_quaternion
    for f in me.polygons:
        f.use_smooth = True
    paint(o, solid((0, 0, 0)))
    material(o, "Eye")
    bpy.context.view_layer.update()
    parent_keep(o, root)


def faces(species):
    clear_scene()
    keep = globals()["export"]
    globals()["export"] = lambda *a: None   # (just the head to sculpt onto)
    build_dino(species)
    globals()["export"] = keep
    body = bpy.data.objects["Body"]
    for kb in body.data.shape_keys.key_blocks:
        kb.value = 0.0
    bpy.context.view_layer.update()
    k = SPECS.get(species, CUTE_FACE).get("eye_size", 1.0) if species != "triceratops" else TRIKE_FACE["eye_size"]
    root = empty("Face", (0, 0, 0))
    for side, s in (("L", -1), ("R", 1)):
        eye = bpy.data.objects["Eye" + side]
        for kind in LIDS:
            lidded(eye, side, s, body, kind, k, root)
        # Cheerful: closed in a smile, always.
        pts = [(0.076 * k * u, (0.052 - 0.082 * abs(u) ** 2.1) * k) for u in [-1 + i / 9 for i in range(19)]]
        arc = eye_line(eye, s, body, pts, 0.0185 * k, (0.2, 0.2), "Arc")
        bm = bmesh.new()
        bm.from_mesh(arc.data)
        bpy.data.objects.remove(arc, do_unlink=True)
        put_eye("EyeCheerful" + side, bm, eye, root)
    face = FaceCurve(body, species)
    for name, (f, r) in MOUTHS.items():
        P = []
        for i in range(49):
            d, h = f(-1 + i / 24)
            c = Vector((0, face.cy, face.z + MOUTH_H[species] + h))
            q, n = surface_point(body, c + face.way(d) * 1.2, c)
            P.append(q + n * 0.004)
        mid = P[24].copy()
        m = meta_object("Mouth" + name, location=mid, resolution=0.006)
        line(m, [p - mid for p in P], r)
        o = inked(m)
        bpy.context.view_layer.update()
        parent_keep(o, root)
    if species == "run_dino":   # (its snout grows longer as it leans toward Swim)
        run_evolutions().shape_face([o for o in root.children if o.name.startswith("Mouth")])
    for o in root.children:
        print("  %-14s %d" % (o.name, len(o.data.vertices)))
    export(root, "face_%s.glb" % species)


only = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
for sp in ("blob", "triceratops", "flyno", "run_dino", "swim_dino"):
    if not only or sp in only[0]:
        faces(sp)
