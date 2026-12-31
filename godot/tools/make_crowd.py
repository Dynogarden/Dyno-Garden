"""Builds models/crowd.glb: a tiny version of every dino (under 1,000
triangles, where the real ones have about 50,000) for the audience in the
stands (scripts/crowd.gd draws a hundred or so of them at once). Made from the
finished models, so run it after make_models.py changes a dino. With Blender:

    blender -b --factory-startup --python godot/tools/make_crowd.py

then `godot --headless --path godot --import`. One mesh per kind, all its parts
joined. Vertex colors are the dinos' own masks (red pale, green speckles, blue
wings), all three for black (the eyes), red and green for horns; alpha: 1, less where the
accent color shows (accents.py). UV: x = wing (how far out along
it, + right, - left), y = how much it turns with the head."""
import bpy, os, sys, math, json
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import accents
MODELS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models")
# triangles for each kind of part
BUDGET = {"Body": 430, "Leg": 34, "TailBall": 36, "Tail": 60, "Wing": 56, "Horn": 14, "Eye": 14, "Ruff": 90}
WINGS = {"flyno": "big"}
KINDS = ("blob", "triceratops", "flyno", "run_dino", "swim_dino")

# The blobs in the stands are grown ones: make_models.py knows where that puts things.
_tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_models.py")
_src = open(_tool, encoding="utf-8").read().rstrip()
M = {"__file__": _tool, "__name__": "models"}
exec(compile(_src[:-len("main()")], _tool, "exec"), M)


GO = json.load(open(os.path.join(MODELS, "grown.json")))   # (written along with the blob)
goes = lambda n: Vector((GO[n][0], -GO[n][2], GO[n][1]))


def grow(o, n, me):
    """A blob's part, grown (me: its points, in place). Its own "grown" shape is already on."""
    at = o.matrix_world.translation
    k = 1.0
    if n == "TailBall":
        go, k = goes("tail") + goes("ball") - (at - o.parent.matrix_world.translation), GO["ball_size"]
    else:
        go = goes("tail" if n == "Tail" else n if n.startswith("Leg") else n[:5] if n.startswith("Wing") else "head")
    for v in me.vertices:
        v.co = at + go + (v.co - at) * k


for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
made = []


def accent_of(x, y):
    """How much of the accent color shows (toon_dino.gdshader's sum; the band is too fine to see from the track)."""
    x = max(0.0, min(1.0, x))
    return float(accents.ease(x, accents.FADE, 1.0) if y > accents.MARK / 2 else accents.ease(accents.even(x), accents.SMALL, 1.0))


for kind in KINDS:
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, kind + ".glb"))
    new = [o for o in bpy.context.selected_objects]
    keep = []
    head = None
    for o in new:
        n = o.name.split(".")[0]
        if o.type != "MESH" or n.startswith(("Acc_", "Squint", "Wobble", "Frown", "Plain_", "TailHeart", "Evo_", "Studs")):
            continue
        if n.startswith("Wing") and not n.endswith("_" + WINGS.get(kind, "nub")):
            continue
        keep.append((o, n))
    bpy.context.view_layer.update()
    eyes = [o.matrix_world.translation for o, n in keep if n.startswith("Eye")]
    if kind == "blob":
        eyes = [(p + goes("head")) * M["GROWN"]["head"] for p in eyes]
    ez = sum(p.z for p in eyes) / len(eyes)
    ey = sum(p.y for p in eyes) / len(eyes)
    parts = []
    for o, n in keep:
        if o.data.shape_keys:   # (as it stands, not curled up or swinging)
            for kb in o.data.shape_keys.key_blocks:
                kb.value = 1.0 if kb.name == "grown" else 0.0
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
        me.transform(o.matrix_world)
        if kind == "blob":
            if n != "Body":
                grow(o, n, me)
            for v in me.vertices:
                v.co *= M["GROWN"]["head"]
        if n.startswith("Leg"):   # (no toes: too small to see from the track)
            bm = M["bmesh"].new()
            bm.from_mesh(me)
            tint = bm.verts.layers.float_color.active or bm.verts.layers.color.active
            loop_tint = bm.loops.layers.float_color.active or bm.loops.layers.color.active
            M["bmesh"].ops.delete(bm, geom=[v for v in bm.verts if (v[tint][0] if tint else v.link_loops[0][loop_tint][0]) > 0.5], context="VERTS")
            bm.to_mesh(me)
            bm.free()
        c = bpy.data.objects.new("c_" + n, me)
        bpy.context.scene.collection.objects.link(c)
        want = next(v for k, v in BUDGET.items() if n.startswith(k))
        if n == "Body" and kind == "triceratops":
            want += 120   # (the frill)
        if n.startswith("Wing") and kind == "flyno":
            want = 110
        bpy.context.view_layer.objects.active = c
        # (the glTF importer splits points along seams: join them first, or it tears)
        w = c.modifiers.new("w", "WELD")
        w.merge_threshold = 0.0005
        d = c.modifiers.new("d", "DECIMATE")
        me.calc_loop_triangles()
        d.ratio = min(1.0, want / max(1, len(me.loop_triangles)))
        dg = bpy.context.evaluated_depsgraph_get()
        low = bpy.data.meshes.new_from_object(c.evaluated_get(dg), depsgraph=dg)
        bpy.data.objects.remove(c, do_unlink=True)
        src = low.color_attributes.active_color or (low.color_attributes[0] if len(low.color_attributes) else None)
        cols = [(0, 0, 0, 1)] * len(low.vertices)
        if src is not None:
            if src.domain == "POINT":
                cols = [tuple(q.color) for q in src.data]
            else:
                for lp in low.loops:
                    cols[lp.vertex_index] = tuple(src.data[lp.index].color)
        eye = n.startswith("Eye")
        cols = [(1.0, 1.0, 1.0, 1.0) if eye else (q[0], q[1], q[2], 1.0) for q in cols]
        # (accents.py keeps the accent color and nails in the parts' UVs)
        extra = [(0.0, 0.0)] * len(low.vertices)
        if low.uv_layers and not eye:
            for lp in low.loops:
                q = low.uv_layers[0].data[lp.index].uv
                extra[lp.vertex_index] = (accent_of(q[0], 1.0 - q[1]), 1.0 - q[1])
        cols = [(1.0, 1.0, 0.0, 1.0) if x[1] > 0.5 else (q[0], q[1], q[2], 1.0 - x[0]) for q, x in zip(cols, extra)]
        for a in list(low.color_attributes):
            low.color_attributes.remove(a)
        while low.uv_layers:
            low.uv_layers.remove(low.uv_layers[0])
        att = low.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, q in enumerate(cols):
            att.data[i].color = q
        uv = low.uv_layers.new(name="UVMap")
        rx = min(abs(v.co.x) for v in low.vertices)
        for lp in low.loops:
            p = low.vertices[lp.vertex_index].co
            wing = 0.0
            if n.startswith("Wing"):
                wing = math.copysign(abs(p.x) - rx, p.x)
            t = (p.z - (ez - 0.38)) / 0.30 - max(0.0, p.y - (ey + 0.34)) * 4.0   # (the head: up high, and in front)
            uv.data[lp.index].uv = (wing, 1.0 - (max(0.0, min(1.0, t)) if not n.startswith(("Wing", "Tail", "Leg")) else 0.0))   # (glTF flips v)
        for f in low.polygons:
            f.use_smooth = True
        low.materials.clear()
        parts.append(bpy.data.objects.new("p_" + n, low))
        bpy.context.scene.collection.objects.link(parts[-1])
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = kind
    o.data.name = kind
    o.data.color_attributes.active_color = o.data.color_attributes["Col"]
    o.data.color_attributes.render_color_index = 0
    mat = bpy.data.materials.get("Crowd") or bpy.data.materials.new("Crowd")
    o.data.materials.append(mat)
    o.data.calc_loop_triangles()
    print("crowd", kind, len(o.data.loop_triangles), "triangles")
    made.append(o)
bpy.ops.object.select_all(action="DESELECT")
for o in made:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, "crowd.glb"), export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_yup=True, export_morph=False)
print("wrote crowd.glb")
