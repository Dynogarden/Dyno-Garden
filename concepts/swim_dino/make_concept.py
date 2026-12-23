"""Concept only (not in the game): an oversized snail shell to wear on the
back, fitted to every dino. (The swim dino drafts in this folder, from the
owner's sketch, 0_your_sketch.png, are done: B is the game's swim dino now,
and swim_a / swim_b in models/ are those drafts.)
Run: blender -b --factory-startup --python concepts/swim_dino/make_concept.py"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "..", "..", "godot", "tools", "make_models.py")
src = open(TOOL, encoding="utf-8").read().rstrip()
assert src.endswith("main()")
__file__ = TOOL
exec(compile(src[:-len("main()")], TOOL, "exec"))
OUT = os.path.join(HERE, "models")
def only(o, name):
    root = empty("Shell", (0, 0, 0))
    parent_keep(o, root)
    export(root, name + ".glb")


# Where the shell sits: how far back (y) and how big (radius, m).
SHELLS = {"blob": (0.38, 0.50), "triceratops": (0.40, 0.50), "run_dino": (0.27, 0.48), "swim_dino": (0.342, 0.557), "flyno": (0.33, 0.42)}
TURNS, GROW = 2.15, 2.0     # how many times it winds, how much bigger each time round
CREAM, SWIRL, LIP, GROOVE = (0.98, 0.89, 0.74), (0.96, 0.60, 0.50), (1.0, 0.96, 0.88), (0.52, 0.32, 0.30)


def snail_shell(body, spot):
    """A coiled shell standing on the back, its spiral facing both sides: a
    tube winding outward and fattening as it goes, ending in a rolled lip
    toward the neck."""
    y0, size = spot
    t = (GROW - 1) / (GROW + 1)               # the tube just touches its last turn
    R1 = size / (1 + t)
    back, _n = surface_point(body, (0, y0, 3.0), (0, y0, 0.0))
    mid = Vector((0, y0, back.z + size * 0.74))
    bm = bmesh.new()
    col = bm.verts.layers.float_color.new("Col")
    rows, N, M = [], 190, 26
    for i in range(N + 1):
        f = i / N
        w = TURNS * f                          # turns so far
        a = -math.tau * (w - TURNS) + math.radians(212)   # (where the lip ends up: low, in front)
        R = R1 * GROW ** (w - TURNS)
        r = R * t * 1.10
        open_ = max(0.0, (f - 0.965) / 0.035)
        r *= 1 + 0.16 * math.sin(open_ * math.pi * 0.5)
        c = mid + Vector((0, math.cos(a), math.sin(a))) * R
        rad = Vector((0, math.cos(a), math.sin(a)))
        # Inner turns stand out a little more to the sides, like a real one's middle.
        wide = max(r * 1.12, R1 * t * (0.50 + 0.62 * f))
        ring = []
        for j in range(M):
            b = math.tau * j / M
            v = bm.verts.new(c + rad * (r * math.cos(b)) + Vector((wide * math.sin(b), 0, 0)))
            u = math.cos(b)                          # 1 on the coil's outside … -1 in the groove
            s = smoothstep(-0.05, 0.08, u) * (1 - smoothstep(0.62, 0.75, u)) * (1 - smoothstep(0.93, 0.95, f))   # a stripe following the coil
            q = tuple(m + (n - m) * s for m, n in zip(CREAM, SWIRL))
            q = LIP if f > 0.955 else q
            g = smoothstep(0.80, 0.90, -u) * (1 - smoothstep(0.93, 0.95, f))
            q = tuple(m + (n - m) * g for m, n in zip(q, GROOVE))
            shade = 1.0
            v[col] = tuple(m * shade for m in q) + (1.0,)
            ring.append(v)
        rows.append(ring)
    for p, q in zip(rows, rows[1:]):
        for j in range(M):
            bm.faces.new((p[j], p[(j + 1) % M], q[(j + 1) % M], q[j]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])                      # (closed: it rests on the back)
    for s in (-1, 1):                           # the button in the middle, each side
        res = bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=10, radius=1.0)
        k0 = R1 * GROW ** -TURNS
        for v in res["verts"]:
            x, y, z = v.co
            v.co = mid + Vector((s * R1 * t * 0.42 + x * k0 * 1.0, y * k0 * 1.75, z * k0 * 1.75))
            v[col] = CREAM + (1.0,)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    shell = bm_object("Snail", bm)
    use_colors(shell)
    material(shell, "Scenery")
    return shell


def shell_for(sp):
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(TOOL), "..", "models", sp + ".glb"))
    body = next(o for o in bpy.data.objects if o.name == "Body")
    if body.data.shape_keys:
        body.shape_key_clear()
    bpy.context.view_layer.update()
    shell = snail_shell(body, SHELLS[sp])
    for o in list(bpy.data.objects):
        if o is not shell:
            bpy.data.objects.remove(o, do_unlink=True)
    only(shell, "shell_" + sp)


for sp in SHELLS:
    shell_for(sp)
