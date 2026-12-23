class_name LawnDraft
extends Node3D
## Draft only: a painted lawn. look: "a" painted greens on the ground,
## "b" the same with blades standing along the patches' edges, "c" like b in
## the deeper greens of the owner's sketch.

const SIZE := 48.0
const PX := 512
const BASE := Color(0.60, 0.86, 0.38)
const DEEP_BASE := Vector3(0.25, 0.68, 0.37)
var count := 0


static func field() -> Image:
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	var ns: Array[FastNoiseLite] = []
	for i in 3:
		var n := FastNoiseLite.new()
		n.seed = 11 + i * 7
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = [0.13, 0.12, 0.17][i]
		n.fractal_octaves = 2
		ns.append(n)
	for y in PX:
		for x in PX:
			var p := Vector2(x, y) * SIZE / PX
			var c := Color()
			for i in 3:
				# Wider than deep, and blended at the seams so it repeats.
				var v := 0.0
				var f := p / SIZE
				for q in [[0, 0, (1 - f.x) * (1 - f.y)], [1, 0, f.x * (1 - f.y)], [0, 1, (1 - f.x) * f.y], [1, 1, f.x * f.y]]:
					v += ns[i].get_noise_2d((p.x - q[0] * SIZE) * 0.75, (p.y - q[1] * SIZE) * 1.5) * q[2]
				c[i] = clampf(0.5 + v * 0.9, 0.0, 1.0)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return img


static func clump(rnd: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 7:
		var x := rnd.randf_range(-0.24, 0.24)
		var z := rnd.randf_range(-0.05, 0.05)
		var h := rnd.randf_range(0.20, 0.42)
		var lean := rnd.randf_range(-0.05, 0.26) + x * 0.3
		var w := rnd.randf_range(0.028, 0.042)
		var prev := []
		for k in 5:
			var t := k / 4.0
			var c := Vector3(x + lean * t * t, h * (t - 0.18 * t * t), z)
			var half := w * (1.0 - pow(t, 1.6))
			var row := [c - Vector3(half, 0, 0), c + Vector3(half, 0, 0), t]
			if k > 0:
				for v in [[prev[0], prev[2]], [row[0], t], [prev[1], prev[2]], [prev[1], prev[2]], [row[0], t], [row[1], t]]:
					st.set_uv(Vector2(0, v[1]))
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
			prev = row
	return st.commit()


func setup(land: Node3D, look: String) -> void:
	var img := field()
	var tex := ImageTexture.create_from_image(img)
	var mats: Array[ShaderMaterial] = []
	for mi in Look.meshes(land):
		if String(mi.name) == "Ground":
			var m := ShaderMaterial.new()
			m.shader = load("res://grass/ground.gdshader")
			mi.material_override = m
			mats.append(m)
	mats[0].set_shader_parameter("strokes", 1.1 if look == "a" else 0.0)
	mats[0].set_shader_parameter("deep_lawn", 1.0 if look == "c" else 0.0)
	mats[0].set_shader_parameter("deep_base", DEEP_BASE)
	if look != "a":
		var m := ShaderMaterial.new()
		m.shader = load("res://grass/blades.gdshader")
		m.set_shader_parameter("base", DEEP_BASE if look == "c" else Vector3(BASE.r, BASE.g, BASE.b))
		mats.append(m)
	for m in mats:
		m.set_shader_parameter("field", tex)
		m.set_shader_parameter("field_size", SIZE)
		if look == "c":
			m.set_shader_parameter("light_mul", Vector3(1.75, 1.10, 0.92))
			m.set_shader_parameter("dark_mul", Vector3(0.52, 0.80, 0.88))
			m.set_shader_parameter("deep_mul", Vector3(0.32, 0.62, 0.72))
	if look == "a":
		return
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	var lots: Array[Array] = [[], [], [], []]
	var step := 0.30
	var x := -34.0
	while x < 34.0:
		var z := -34.0
		while z < 34.0:
			var p := Vector2(x + rnd.randf_range(-0.14, 0.14), z + rnd.randf_range(-0.14, 0.14))
			z += step
			if not _edge(img, p) and rnd.randf() > 0.035:
				continue
			var at := Vector3(p.x, 0, p.y)
			if not GardenMap.on_ground(at) or GardenMap.in_water(at, 0.75) or GardenMap.on_bridge(at, 0.7):
				continue
			var s := rnd.randf_range(0.75, 1.2)
			var b := Basis(Vector3.UP, rnd.randf_range(-0.5, 0.5)).scaled(Vector3(s * (1.0 if rnd.randf() < 0.65 else -1.0), s, s))
			lots[rnd.randi() % 4].append(Transform3D(b, Vector3(p.x, GardenMap.ground_height(Vector3(p.x, 0, p.y)) - 0.02, p.y)))
		x += step
	for l in lots:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = clump(rnd)
		mm.instance_count = l.size()
		for i in l.size():
			mm.set_instance_transform(i, l[i])
		count += l.size()
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mats[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	print("LAWN: %d clumps, %d blades" % [count, count * 7])


## Whether a patch's far edge is right here (its blades show against what's behind).
func _edge(img: Image, p: Vector2) -> bool:
	for q in [[0, 0.555], [1, 0.565], [2, 0.635]]:
		if _v(img, p, q[0]) > q[1] and _v(img, p + Vector2(0, -0.42), q[0]) < q[1]:
			return true
	return false


func _v(img: Image, p: Vector2, ch: int) -> float:
	var u := (p / SIZE) * PX
	return img.get_pixel(posmod(int(floor(u.x)), PX), posmod(int(floor(u.y)), PX))[ch]
