"""Turns the owner's own Blender models (godot/blender_src/*.blend) into game
models in godot/models/. Run with Blender (no window opens):

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
        --python godot/tools/import_models.py

Each piece's material colors are baked (with Cycles) into vertex colors, the
way the game's toon shader wants them; the bridge's procedural wood grain is
too fine for that, so it's baked into a picture (bridge_wood.png) instead.
Pieces are joined, sized for the garden, set on their base and saved as .glb.

  bridge.blend      → bridge.glb        (planks + beams)
  pine_tree.blend   → pine_tree.glb     (the big pine; duplicate tiers skipped)
                    → little_pine.glb   (the little one beside it)
  apple.blend       → fruit_apple.glb   (apple, stem, leaf)
  peach.blend       → fruit_peach.glb   (peach, stem and leaves)
"""

import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(HERE, "blender_src")
OUT = os.path.join(HERE, "models")

# name in the .blend → (model file, object names, target size, size along)
JOBS = {
    "bridge.blend": [("bridge", ["Beam_L", "Beam_R"] + ["Plank_%d" % i for i in range(1, 7)], None, None)],
    "pine_tree.blend": [("pine_tree", ["1st trunk", "PineBottom", "PineMidBottom", "PineMid", "PineTop"], 5.2, "z"),
                        ("little_pine", ["little trunk", "LittleGuyPine"], 2.4, "z")],
    "apple.blend": [("fruit_apple", ["Apple", "stem", "Leaf"], 0.30, "x")],
    "peach.blend": [("fruit_peach", ["Peach", "stem.001"], 0.27, "x")],
}
BRIDGE_SCALE = 1.15     # the bridge as modeled spans ~3.1 m; the river needs a bit more
TEXTURE_SIZE = 1024


def to_srgb(c):
    return tuple(max(0.0, min(1.0, x)) ** (1 / 2.2) for x in c[:3]) + (1.0,)


def setup_cycles():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 4
    sc.cycles.device = "CPU"


def real_mesh(obj):
    """A copy of obj with its modifiers applied, in world space."""
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    mesh.transform(obj.matrix_world)
    if obj.matrix_world.determinant() < 0:
        mesh.flip_normals()   # a mirrored piece (the pine trunks) would come out inside out
    if "ine" in obj.name or "trunk" in obj.name:
        # The pine's tiers were drawn inside out (you saw the far inside of
        # each cone, so they looked flat): turn every face outward.
        bm = bmesh.new()
        bm.from_mesh(mesh)
        if "Pine" in obj.name:
            # Each tier is an open cone: close its underside, so the ink line
            # has an edge to wrap round at the brim (it showed gaps there).
            # (A fan from the middle: the brim is spiky, and one flat
            # piece would stick out past its points.)
            caps = bmesh.ops.holes_fill(bm, edges=bm.edges, sides=0)["faces"]
            bmesh.ops.poke(bm, faces=caps)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
    copy = bpy.data.objects.new(obj.name + "_baked", mesh)
    bpy.context.scene.collection.objects.link(copy)
    return copy


def select_only(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def bake_vertex_colors(objs):
    for o in objs:
        attr = o.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        o.data.color_attributes.active_color = attr
    select_only(objs)
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, target="VERTEX_COLORS")
    for o in objs:
        attr = o.data.color_attributes["Col"]
        for d in attr.data:
            d.color = to_srgb(d.color)


def bake_texture(objs, name):
    """Bakes the materials' colors into one picture, laid out by smart UV."""
    img = bpy.data.images.new(name, TEXTURE_SIZE, TEXTURE_SIZE)
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        for mat in o.data.materials:
            node = mat.node_tree.nodes.new("ShaderNodeTexImage")
            node.image = img
            mat.node_tree.nodes.active = node
    select_only(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.scene.render.bake.margin = 4
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, target="IMAGE_TEXTURES")
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()
    print("wrote", img.filepath_raw)


def finish(objs, filename, size, axis, flat):
    """Joins the pieces, sizes them, sets the base at the origin, exports."""
    select_only(objs)
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = "Water" if False else filename
    me = obj.data
    lo = Vector((min(v.co.x for v in me.vertices), min(v.co.y for v in me.vertices), min(v.co.z for v in me.vertices)))
    hi = Vector((max(v.co.x for v in me.vertices), max(v.co.y for v in me.vertices), max(v.co.z for v in me.vertices)))
    span = hi - lo
    k = BRIDGE_SCALE if size is None else size / {"x": span.x, "y": span.y, "z": span.z}[axis]
    # Fruit hang from their middle; everything else stands on its base.
    base = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2 if filename.startswith("fruit") else lo.z))
    if filename == "bridge":
        base.z = 0.0          # the bridge's ends sit at its own ground level
    for v in me.vertices:
        v.co = (v.co - base) * k
    for p in me.polygons:
        p.use_smooth = not flat
    for m in me.materials:
        pass
    root = bpy.data.objects.new("Model", None)
    bpy.context.scene.collection.objects.link(root)
    obj.parent = root
    select_only([root, obj])
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, filename + ".glb"), export_format="GLB",
                              use_selection=True, export_vertex_color="ACTIVE", export_yup=True,
                              export_materials="NONE" if filename != "bridge" else "EXPORT")
    print("wrote", filename, "scale", round(k, 3), "size", tuple(round(c * k, 2) for c in span))


def main():
    setup_cycles()
    only = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--only=")]   # e.g. --only=pine_tree.blend
    for blend, jobs in JOBS.items():
        if only and blend not in only[0].split(","):
            continue
        for filename, names, size, axis in jobs:
            bpy.ops.wm.open_mainfile(filepath=os.path.join(SRC, blend))
            setup_cycles()
            objs = [real_mesh(bpy.data.objects[n]) for n in names]
            for o in bpy.data.objects:
                if o not in objs and o.type != "EMPTY":
                    o.hide_render = True
            if filename == "bridge":
                bake_texture(objs, "bridge_wood")
            else:
                bake_vertex_colors(objs)
            finish(objs, filename, size, axis, flat=False)   # (pines too: faceted, they read as flat cut-outs)


main()
