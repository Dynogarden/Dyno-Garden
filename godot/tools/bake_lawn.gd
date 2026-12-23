extends SceneTree
## Works out the painted lawn (scripts/lawn.gd, Tune.LAWN): where the
## patches of green lie (models/lawn/field.res) and, for each grassy garden,
## the clumps of blades along their far edges (models/lawn/<garden>.scn).
## Run again after changing a garden's land or Tune.LAWN's patches or blades:
## godot --headless --path godot --script res://tools/bake_lawn.gd -- --check

const PX := 512
var T: Dictionary
var img: Image


func _initialize() -> void:
	T = load("res://scripts/tune.gd").LAWN
	_field()
	call_deferred("_bake")


func _bake() -> void:
	for gid in T.GARDENS:
		_plant(gid)
	quit()


## Three soft fields of noise, wider than they're deep, blended at the seams
## so they repeat. Red: dark patches, green: light ones, blue: deep ones.
func _field() -> void:
	img = Image.create(PX, PX, false, Image.FORMAT_RGB8)
	var ns: Array[FastNoiseLite] = []
	for i in 3:
		var n := FastNoiseLite.new()
		n.seed = 11 + i * 7
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = [0.13, 0.12, 0.17][i]
		n.fractal_octaves = 2
		ns.append(n)
	var size: float = T.SIZE
	for y in PX:
		for x in PX:
			var p := Vector2(x, y) * size / PX
			var f := p / size
			var c := Color()
			for i in 3:
				var v := 0.0
				for q in [[0, 0, (1 - f.x) * (1 - f.y)], [1, 0, f.x * (1 - f.y)], [0, 1, (1 - f.x) * f.y], [1, 1, f.x * f.y]]:
					v += ns[i].get_noise_2d((p.x - q[0] * size) * 0.75, (p.y - q[1] * size) * 1.5) * q[2]
				c[i] = clampf(0.5 + v * 0.9, 0.0, 1.0)
			img.set_pixel(x, y, c)
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://models/lawn/field.res", ResourceSaver.FLAG_COMPRESS)


func _v(p: Vector2, ch: int) -> float:
	var u := (p / float(T.SIZE)) * PX
	return img.get_pixel(posmod(int(floor(u.x)), PX), posmod(int(floor(u.y)), PX))[ch]


## Whether a patch's far edge is right here.
func _edge(p: Vector2) -> bool:
	for i in 3:
		var l: float = T.LEVELS[i] + 0.005
		if _v(p, i) > l and _v(p + Vector2(0, -T.EDGE), i) < l:
			return true
	return false


func _plant(gid: String) -> void:
	var M: GDScript = load("res://scripts/garden_map.gd")
	M.load_layout(gid)
	# The land's own colors, by half-metre square.
	var land: Node3D = load("res://models/terrain.glb" if gid == "orchard" else "res://models/terrain_%s.glb" % gid).instantiate()
	var ground := land.find_child("Ground", true, false) as MeshInstance3D
	var arr := ground.mesh.surface_get_arrays(0)
	var paint := {}
	for i in arr[Mesh.ARRAY_VERTEX].size():
		var v: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
		paint[Vector2i(roundi(v.x * 2.0), roundi(v.z * 2.0))] = arr[Mesh.ARRAY_COLOR][i]
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	var lots: Array = [[], [], []]
	var x := -40.0
	while x < 40.0:
		var z := -40.0
		while z < 40.0:
			var p := Vector2(x + rnd.randf_range(-0.16, 0.16), z + rnd.randf_range(-0.16, 0.16))
			z += T.EVERY
			if not _edge(p) and rnd.randf() > T.STRAY:
				continue
			var at := Vector3(p.x, 0, p.y)
			if not M.on_ground(at) or M.in_water(at, 0.75) or M.on_bridge(at, 0.7):
				continue
			var c := Color(0, 0, 0, 0)
			for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				c = paint.get(Vector2i(roundi(p.x * 2.0), roundi(p.y * 2.0)) + q, c)
				if c.a > 0.0:
					break
			var key: Vector3 = T.LOOKS.get(gid, {}).get("KEY", Vector3.ZERO)
			if (Vector3(c.r, c.g, c.b).distance_to(key) > 0.09) if key != Vector3.ZERO else c.g - maxf(c.r, c.b) < 0.1:   # (stone or damp earth)
				continue
			var s := rnd.randf_range(0.75, 1.2)
			lots[rnd.randi() % lots.size()].append([Transform3D(Basis.from_scale(Vector3(s * (1.0 if rnd.randf() < 0.65 else -1.0), s, s)),
				Vector3(p.x, M.ground_height(at) - 0.02, p.y)), c])
		x += T.EVERY
	land.free()
	var top := Node3D.new()
	top.name = "Lawn"
	var count := 0
	for l in lots:
		# (As plain numbers: without a window Godot doesn't keep a MultiMesh's.
		# Per clump: three rows of its transform, then its color.)
		var nums := PackedFloat32Array()
		for q in l:
			var t: Transform3D = q[0]
			var c: Color = q[1]
			nums.append_array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y,
				t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z, c.r, c.g, c.b, 1.0])
		count += l.size()
		var lot := Node3D.new()
		lot.set_meta("clump", _clump(rnd))
		lot.set_meta("nums", nums)
		top.add_child(lot)
		lot.owner = top
	var pack := PackedScene.new()
	pack.pack(top)
	ResourceSaver.save(pack, "res://models/lawn/%s.scn" % gid, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d clumps, %d blades" % [gid, count, count * int(T.BLADES)])
	top.free()


## A clump: curved blades leaning mostly one way, each ending in a point.
func _clump(rnd: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in int(T.BLADES):
		var x := rnd.randf_range(-0.26, 0.26)
		var z := rnd.randf_range(-0.05, 0.05)
		var h := rnd.randf_range(T.TALL[0], T.TALL[1])
		var lean := rnd.randf_range(-0.05, 0.26) + x * 0.3
		var w := rnd.randf_range(0.030, 0.045)
		var prev := []
		for k in 4:
			var t := k / 3.0
			var c := Vector3(x + lean * t * t, h * (t - 0.18 * t * t), z)
			var half := Vector3(w * (1.0 - pow(t, 1.6)), 0, 0)
			var row := [c - half, c + half, t]
			if k > 0:
				var tris := [[prev[0], prev[2]], [row[0], t], [prev[1], prev[2]]]
				if k < 3:
					tris += [[prev[1], prev[2]], [row[0], t], [row[1], t]]
				for v in tris:
					st.set_color(Color.WHITE)
					st.set_uv(Vector2(0, v[1]))
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
			prev = row
	st.index()
	return st.commit()
