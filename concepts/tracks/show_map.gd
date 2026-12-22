extends SceneTree
## Concept only: draws the raceway island (make_map.py) with the game's own
## shaders, models and dinos. Never touches a save.
## godot --path godot --script <this file> -- --check --scene=map --out=DIR
## Scenes: map (also writes map_layout.json: where every track lands in the
## picture), and close-ups: meadow, quarry, cliffs, lagoon, stadium, points.

const HERE := "C:/Users/Colleen/git/FunkyDinoWorld/concepts/tracks/"
const SKILL := {"run": Color("#35c27a"), "power": Color("#f0606a"), "fly": Color("#a45fe0"), "swim": Color("#2aa6e6")}
const INK := Color("#17121f")
const SIZE := Vector2i(2000, 1420)
var R: GDScript
var L: GDScript
var world: Node3D
var view: SubViewport
var cam: Camera3D
var frame := 0
var opts := {}
var net := {}
var heights := PackedFloat32Array()
var nx := 0
var nz := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	call_deferred("_build")


# ---- Shapes ----

func put(mesh: Mesh, mat: Material, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	(parent if parent else world).add_child(mi)
	return mi


func box(size: Vector3, c: Color, at: Vector3, yaw := 0.0, line := 2.0, parent: Node3D = null) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := put(m, L.flat(c, line), at, parent)
	mi.rotation.y = yaw
	return mi


func ball(r: float, c: Color, at: Vector3, line := 2.0, squash := 1.0, parent: Node3D = null) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0 * squash
	m.radial_segments = 24
	m.rings = 12
	return put(m, L.flat(c, line), at, parent)


func rod(r: float, h: float, c: Color, at: Vector3, line := 2.0, parent: Node3D = null, top := -1.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if top < 0.0 else top
	m.height = h
	m.radial_segments = 24
	return put(m, L.flat(c, line), at, parent)


func ring(r: float, thick: float, c: Color, at: Vector3, line := 2.0, parent: Node3D = null) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = r - thick
	m.outer_radius = r + thick
	m.rings = 40
	m.ring_segments = 12
	return put(m, L.flat(c, line), at, parent)


func model(name: String, at: Vector3, yaw: float, size: float) -> void:
	var file: String = {"palm": "palm_tree"}.get(name, name)
	var n: Node3D = load("res://models/%s.glb" % file).instantiate()
	world.add_child(n)
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3.ONE * size
	L.dress(n, 1.3 if opts.scene == "map" else 2.0)


func height(x: float, z: float) -> float:
	var i := clampi(roundi((z + 57.0) / 0.4), 0, nz - 1)
	var j := clampi(roundi((x + 75.0) / 0.4), 0, nx - 1)
	return heights[i * nx + j]


## A place along a piece of track (0 to 1), and which way it runs there.
func on(id: String, f: float) -> Vector3:
	var p: Array = net.edges[id].pts
	var t := f * (p.size() - 1)
	var i := mini(int(t), p.size() - 2)
	return _v(p[i]).lerp(_v(p[i + 1]), t - i)


func ahead(id: String, f: float) -> Vector3:
	return (on(id, minf(f + 0.02, 1.0)) - on(id, maxf(f - 0.02, 0.0))).normalized()


func yaw(id: String, f: float) -> float:
	var a := ahead(id, f)
	return atan2(a.x, a.z)


func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


func dino(species: String, color: String, id: String, f: float, mode: String, side := 0.0, lift := 0.0, size := 1.5) -> Node3D:
	var d = load("res://scripts/dino_data.gd").new()
	d.name = "Demo"
	d.species = species
	d.color = color
	d.stats["fly"] = 800
	var r = R.new()
	world.add_child(r)
	r.setup(d)
	r.mode = mode
	r._next_blink = 99.0
	r._t = f * 40.0
	r._stride = f * 31.0 + side
	var a := ahead(id, f)
	r.position = on(id, f) + Vector3(-a.z, 0, a.x) * side + Vector3.UP * lift
	r.rotation.y = atan2(a.x, a.z)
	r.scale = Vector3.ONE * size
	if mode in ["run", "stand", "push", "cheer"]:
		r.add_child(L.contact_shadow(0.9))
	return r


# ---- The island ----

func _land() -> void:
	var f := FileAccess.open(HERE + "model/land.bin", FileAccess.READ)
	nx = f.get_32()
	nz = f.get_32()
	heights = f.get_buffer(nx * nz * 4).to_float32_array()
	var nn := f.get_buffer(nx * nz * 12).to_float32_array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	v.resize(nx * nz)
	n.resize(nx * nz)
	uv.resize(nx * nz)
	for i in nz:
		for j in nx:
			var k := i * nx + j
			v[k] = Vector3(-75.0 + j * 0.4, heights[k], -57.0 + i * 0.4)
			n[k] = Vector3(nn[k * 3], nn[k * 3 + 1], nn[k * 3 + 2])
			uv[k] = Vector2(float(j) / (nx - 1), float(i) / (nz - 1))
	var idx := PackedInt32Array()
	for i in nz - 1:
		for j in nx - 1:
			var k := i * nx + j
			if maxf(maxf(heights[k], heights[k + 1]), maxf(heights[k + nx], heights[k + nx + 1])) < -0.6:
				continue   # (all under water)
			idx.append_array([k, k + 1, k + nx, k + 1, k + nx + 1, k + nx])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	put(m, _painted("land.png"), Vector3.ZERO)
	var sea := PlaneMesh.new()
	sea.size = Vector2(150, 114)
	var w := put(sea, _painted("sea.png"), Vector3.ZERO)
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var far := PlaneMesh.new()
	far.size = Vector2(900, 900)
	put(far, L.flat(Color("#35b4dc")), Vector3(0, -0.12, 0))


func _painted(file: String) -> ShaderMaterial:
	var img := Image.load_from_file(HERE + "model/" + file)
	img.generate_mipmaps()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/toon.gdshader")
	m.set_shader_parameter("use_vertex_color", false)
	m.set_shader_parameter("use_texture", true)
	m.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("shadow_strength", 0.22)
	return m


# ---- The stadium ----

func _stadium() -> void:
	var seats := [Color("#8bd7ea"), Color("#f4989a"), Color("#fbdf72"), Color("#8fe3b0"), Color("#d799ec")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 60:
		var a := TAU * (i + 0.5) / 60.0
		var near := absf(wrapf(a, 0.0, PI * 0.5) - PI * 0.25)   # (0 between the arches)
		if near > PI * 0.25 - 0.4:
			continue
		var out := Vector3(cos(a), 0, sin(a))
		for t in 3:
			var r := 13.4 + t * 1.15
			var h := 0.9 + t * 0.85
			var b := box(Vector3(TAU * r / 60.0 + 0.12, h, 1.2), seats[(i / 3) % 5].lerp(Color.WHITE, 0.25 * (t % 2)), out * r + Vector3.UP * (1.0 + h * 0.5), -a + PI * 0.5, 0.0)
			b.material_override = L.flat(seats[(i / 3) % 5].lerp(Color.WHITE, 0.22 * (t % 2)), 0.0)
			if rng.randf() < 0.72:   # the crowd
				ball(0.36, Color.from_hsv(rng.randf(), 0.38, 0.92), out * r + Vector3.UP * (1.0 + h + 0.28), 1.2)
		var r3 := 13.4 + 3 * 1.15
		box(Vector3(TAU * r3 / 60.0 + 0.14, 4.0, 0.35), Color.WHITE, out * (r3 - 0.35) + Vector3.UP * 3.0, -a + PI * 0.5, 0.0)
		if i % 3 == 1:
			rod(0.07, 2.2, Color.WHITE, out * r3 + Vector3.UP * 6.0, 1.0)
			var fl := box(Vector3(1.1, 0.62, 0.06), seats[(i / 3 + 2) % 5], out * r3 + Vector3(0.6, 6.7, 0), 0.0, 1.4)
			fl.rotation.y = 0.2
	for q in [["meadow_home", Vector3(-12.6, 1, 0.3), PI * 0.5], ["quarry_home", Vector3(-0.4, 1, -12.6), 0.0], ["cliffs_home", Vector3(12.6, 1, -0.2), PI * 0.5], ["lagoon_home", Vector3(0.2, 1, 12.6), 0.0]]:
		_arch(q[1], q[2], SKILL[net.edges[q[0]].skill], 4.0, 5.0)
	# The winner's stand, in the middle.
	for q in [[0.0, 1.5, Color("#fbdf72")], [-1.5, 1.0, Color("#e4e8f2")], [1.5, 0.7, Color("#eec096")]]:
		box(Vector3(1.45, q[1], 1.45), q[2], Vector3(q[0], 1.0 + q[1] * 0.5, 0.6), 0.0, 1.6)


func _arch(at: Vector3, turn: float, c: Color, half: float, tall: float, checks := true) -> void:
	var n := Node3D.new()
	world.add_child(n)
	n.position = at
	n.rotation.y = turn
	for s in [-1.0, 1.0]:
		for k in 5:
			rod(0.3, tall / 5.0, c if k % 2 == 0 else Color.WHITE, Vector3(s * half, tall * (k + 0.5) / 5.0, 0), 1.6, n)
		ball(0.48, Color("#fbdf72"), Vector3(s * half, tall + 0.3, 0), 1.6, 1.0, n)
	box(Vector3(half * 2.0 + 0.5, 1.2, 0.3), Color.WHITE if checks else c, Vector3(0, tall - 0.55, 0), 0.0, 1.8, n)
	if checks:
		for i in 10:
			for j in 2:
				if (i + j) % 2:
					box(Vector3((half * 2.0 + 0.5) / 10.0, 0.6, 0.36), INK, Vector3((i - 4.5) * (half * 2.0 + 0.5) / 10.0, tall - 0.85 + j * 0.6, 0), 0.0, 0.0, n)


# ---- What's on each piece of track ----

func _bush_rock(at: Vector3, r: float, c := Color("#c9b9a4")) -> void:
	var m := ball(r, c, at, 1.8, 0.8)
	m.rotation = Vector3(r * 3.0, r * 7.0, 0.2)


func _hoop(at: Vector3, turn: float, r := 2.3, c := Color("#ffd23f")) -> void:
	var h := ring(r, 0.2, c, at, 1.8)
	h.rotation = Vector3(PI * 0.5, 0, 0)
	var n := Node3D.new()
	world.add_child(n)
	h.reparent(n, false)
	h.position = Vector3.ZERO
	n.position = at
	n.rotation.y = turn
	for i in 8:
		var a := TAU * i / 8.0
		ball(0.27, Color.WHITE, Vector3(cos(a) * r, sin(a) * r, 0), 0.0, 1.0, n)


func _cloud(at: Vector3, s: float) -> void:
	for q in [[0.0, 0.0, 0.0, 1.0], [-1.1, -0.2, 0.2, 0.72], [1.1, -0.15, 0.1, 0.8], [0.45, 0.35, -0.3, 0.75], [-0.5, 0.25, 0.3, 0.65]]:
		var m := ball(q[3] * s, Color("#ffffff"), at + Vector3(q[0], q[1], q[2]) * s, 0.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.param(m, "shadow_strength", 0.12)


func _buoy(at: Vector3, c: Color) -> void:
	rod(0.42, 0.4, Color.WHITE, at + Vector3.UP * 0.1, 1.4)
	rod(0.36, 0.95, c, at + Vector3.UP * 0.7, 1.4, null, 0.12)


func _beside(id: String, f: float, side: float) -> Vector3:
	var a := ahead(id, f)
	return on(id, f) + Vector3(-a.z, 0, a.x) * side


func _tracks() -> void:
	for f in [0.2, 0.38, 0.56, 0.74, 0.9]:   # Log Meadow
		var g := Node3D.new()
		world.add_child(g)
		g.position = on("meadow", f) + Vector3.UP * 0.32
		g.rotation.y = yaw("meadow", f)
		var l := rod(0.34, 6.7, Color("#a9714a"), Vector3.ZERO, 1.8, g)
		l.rotation.z = PI * 0.5
		for s in [-1.0, 1.0]:
			var e := rod(0.25, 0.04, Color("#e6c193"), Vector3(s * 3.37, 0, 0), 0.0, g)
			e.rotation.z = PI * 0.5
	for id in ["meadow_home", "shore"]:   # little flags along the runs
		for i in 6:
			for s in [-4.2, 4.2]:
				var f: float = 0.16 + i * 0.13
				var p := _beside(id, f, s)
				p.y = maxf(height(p.x, p.z), 0.2)
				rod(0.06, 1.3, Color.WHITE, p + Vector3.UP * 0.65, 1.0)
				box(Vector3(0.62, 0.42, 0.05), SKILL.run if i % 2 else Color("#fbdf72"), p + Vector3(0.33, 1.1, 0), 0.0, 1.2)

	# Climbing Wall: a face of planks with holds on it.
	var n := Node3D.new()
	world.add_child(n)
	n.position = on("wall", 0.5) * Vector3(1, 0, 1) + Vector3(0, 1.2, 0)
	n.rotation.y = yaw("wall", 0.5)
	n.rotation.x = 0.0
	box(Vector3(7.6, 4.9, 0.7), Color("#d98f63"), Vector3(0, 2.3, 0.3), 0.0, 2.2, n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 5:
		for j in 7:
			ball(0.26, [Color("#fbdf72"), Color("#8bd7ea"), Color("#8fe3b0"), Color("#f4989a")][(i + j * 3) % 4], Vector3(-3.0 + j + rng.randf_range(-0.2, 0.2), 0.7 + i * 0.85, -0.1), 1.2, 1.0, n)

	# Crystal Cave: a hill over the track, dark doorways, glowing crystals.
	for q in [[0.42, 0.0, 5.2], [0.5, -1.4, 5.2], [0.54, 1.4, 5.4], [0.63, -0.6, 5.3], [0.7, 0.6, 4.9], [0.4, 3.6, 2.9], [0.68, -3.4, 3.0]]:
		var c := _beside("cave", q[0], q[1])
		c.y = on("cave", q[0]).y
		ball(q[2], Color("#e3cda8"), c, 1.6, 0.98)
		ball(q[2] * 0.86, Color("#a7e06a"), c + Vector3.UP * q[2] * 0.36, 0.0, 0.86)
	for q in [[0.44, 0.4, 7.0], [0.56, 0.9, 7.3], [0.67, -0.6, 7.0]]:   # crystals poking out of the top
		var c := _beside("cave", q[0], q[1])
		c.y = on("cave", q[0]).y + q[2] - 0.9
		for k in 3:
			var cr := rod(0.42, 2.0 - k * 0.45, [Color("#d799ec"), Color("#8bd7ea"), Color("#f4a8dc")][k], c + Vector3((k - 1) * 0.6, 0, k * 0.3), 1.4, null, 0.04)
			cr.rotation.z = (1 - k) * 0.4
			L.param(cr, "emit", 0.35)
	for q in [[0.19, 1.0], [0.9, -1.0]]:
		var d := Node3D.new()
		world.add_child(d)
		d.position = on("cave", q[0])
		d.rotation.y = yaw("cave", q[0])
		var hole := rod(3.5, 1.6, Color("#2a2140"), Vector3(0, 1.0, q[1] * 0.9), 0.0, d)
		hole.rotation.x = PI * 0.5
		var rim := ring(3.6, 0.36, Color("#efe3cf"), Vector3(0, 1.0, q[1] * 0.1), 1.8, d)
		rim.rotation.x = PI * 0.5
	for q in [[0.2, 4.7, 1.0], [0.2, -4.7, 0.8], [0.9, 4.7, 1.0], [0.9, -4.7, 0.9]]:
		var p := _beside("cave", q[0], q[1])
		p.y = height(p.x, p.z)
		for k in 3:
			var cr := rod(0.34 * q[2], 1.9 * q[2] * (1.0 - k * 0.22), [Color("#d799ec"), Color("#8bd7ea"), Color("#f4a8dc")][k], p + Vector3((k - 1) * 0.45, 0.8 * q[2], (k % 2) * 0.3), 1.6, null, 0.04)
			cr.rotation.z = (1 - k) * 0.35
			L.param(cr, "emit", 0.35)

	# Boulder Quarry: boulders on the track, rubble beside it.
	for q in [[0.25, -2.6, 1.05], [0.29, 0.2, 1.2], [0.26, 2.7, 1.0], [0.52, -1.5, 1.25], [0.55, 1.5, 1.1], [0.76, -2.7, 1.1], [0.8, 0.0, 1.25], [0.77, 2.6, 1.05]]:
		_bush_rock(_beside("quarry", q[0], q[1]) + Vector3.UP * q[2] * 0.72, q[2], Color("#c79d86"))
	for i in 26:
		var f := rng.randf()
		var s: float = (1.0 if i % 2 else -1.0) * rng.randf_range(4.4, 6.4)
		var p := _beside("quarry", f, s)
		p.y = height(p.x, p.z)
		if p.y > 4.5:
			_bush_rock(p + Vector3.UP * 0.15, rng.randf_range(0.35, 0.85), Color("#d9b79a"))
	for q in [0.3, 0.46, 0.62]:   # Crate Crush: a stack to smash at each step down
		var p := on("quarry_home", q)
		var y := yaw("quarry_home", q)
		var side := Vector3(cos(y), 0, -sin(y))
		for k in [[-2.8, 0.6], [-1.45, 0.6], [-0.05, 0.6], [1.35, 0.6], [2.75, 0.6], [-2.1, 1.8], [-0.7, 1.8], [0.7, 1.8], [2.1, 1.8]]:
			var b := box(Vector3(1.2, 1.2, 1.2), Color("#e0a765"), p + side * k[0] + Vector3.UP * k[1], y + sin(k[0] * 5.0) * 0.12, 1.8)
			box(Vector3(1.26, 0.2, 1.26), Color("#b77c45"), Vector3(0, 0.0, 0), 0.0, 0.0, b)

	# Rope Bridge.
	for i in 27:
		var f := 0.36 + i * 0.012
		var sag := -0.9 * (1.0 - pow((i - 13.0) / 13.0, 2.0))
		var pl := box(Vector3(7.0, 0.18, 0.34), Color("#b98350") if i % 2 else Color("#c9935c"), on("bridge", f) + Vector3.UP * (sag + 0.1), yaw("bridge", f), 1.2)
		pl.rotation.z = sin(i * 1.7) * 0.05
		if i % 4 == 1:
			for s in [-3.5, 3.5]:
				rod(0.07, 1.3, Color("#8a5f3c"), _beside("bridge", f, s) + Vector3.UP * (sag + 0.7), 1.0)
		for s in [-3.5, 3.5]:
			ball(0.12, Color("#f6e6c4"), _beside("bridge", f, s) + Vector3.UP * (sag + 1.35), 0.8)

	for q in [["clouds", [0.24, 0.42, 0.6, 0.78]], ["cliffs", [0.16, 0.34, 0.5, 0.66, 0.82]], ["cliffs_home", [0.22, 0.42, 0.62]], ["canyon", [0.3, 0.55, 0.78]]]:
		for f in q[1]:
			_hoop(on(q[0], f) + Vector3.UP * 1.0, yaw(q[0], f), 2.7 if q[0] == "canyon" else 3.4, Color("#ffd23f") if q[0] != "canyon" else Color("#ff9d5c"))
	for q in [["clouds", 0.33, 5.8, 1.5], ["clouds", 0.52, -5.6, 1.8], ["clouds", 0.7, 5.6, 1.3], ["clouds", 0.12, -5.0, 1.1], ["cliffs", 0.26, 6.2, 1.2], ["cliffs", 0.75, -6.0, 1.2]]:
		_cloud(_beside(q[0], q[1], q[2]) + Vector3.DOWN * 0.8, q[3])
	for f in [0.15, 0.45, 0.72]:   # windmills up on the Windy Cliffs
		var p := _beside("cliffs", f, 7.2)
		p.y = height(p.x, p.z)
		if p.y < 4.0:
			continue
		rod(0.5, 4.4, Color.WHITE, p + Vector3.UP * 2.2, 1.8, null, 0.28)
		var hub := ball(0.4, Color("#fbdf72"), p + Vector3(0, 4.4, 0.45), 1.6)
		for k in 4:
			var bl := box(Vector3(0.62, 2.1, 0.08), [Color("#f4989a"), Color("#8bd7ea")][k % 2], Vector3.ZERO, 0.0, 1.6, hub)
			bl.rotation.z = k * PI * 0.5 + 0.4
			bl.position = Vector3(-sin(bl.rotation.z), cos(bl.rotation.z), 0) * 1.3

	# The swims: buoys down both sides; lily pads; a slide mouth of foam.
	for q in [["lagoon", 10], ["lagoon_home", 7], ["sea", 10]]:
		for i in q[1]:
			var f: float = (i + 0.8) / (q[1] + 0.9)
			if q[0] == "lagoon_home" and f > 0.8:
				continue
			if q[0] == "sea" and (f < 0.12 or f > 0.86):
				continue
			for s in [-3.9, 3.9]:
				var p := _beside(q[0], f, s)
				if height(p.x, p.z) < 0.0:
					_buoy(Vector3(p.x, 0, p.z), Color("#ff7a68") if i % 2 else Color("#fbdf72"))
	for i in 22:
		var p := _beside("lagoon", rng.randf_range(0.08, 0.92), (1.0 if i % 2 else -1.0) * rng.randf_range(4.7, 6.8))
		if height(p.x, p.z) < -0.3:
			rod(rng.randf_range(0.55, 1.0), 0.12, Color("#6cc96a"), Vector3(p.x, 0.07, p.z), 1.4)
			if i % 3 == 0:
				ball(0.36, Color("#ffb3d6"), Vector3(p.x, 0.35, p.z), 1.4, 0.8)
	for i in 11:   # the splash at the waterfall's foot
		var a := TAU * i / 11.0
		_cloud(on("falls", 0.60) + Vector3(cos(a) * 3.7, 0.1, sin(a) * 1.7), 0.72)


## The turntables where the ways part, and the start arch of each area.
func _points() -> void:
	for z in net.zones:
		var c: Color = SKILL[net.edges[z].skill]
		var p := on(z, 1.0)
		rod(4.9, 0.5, Color.WHITE, p + Vector3.UP * 0.1, 2.0)
		rod(4.45, 0.56, c.lerp(Color.WHITE, 0.25), p + Vector3.UP * 0.1, 0.0)
		if opts.scene != "map":
			var to: String = opts.get("turn", z + "_home")
			var id: String = to if net.edges[to].frm == z + "_out" else z + "_home"
			var g := Node3D.new()
			world.add_child(g)
			g.position = p + Vector3.UP * 0.46
			g.rotation.y = yaw(id, 0.12)
			box(Vector3(1.4, 0.12, 4.2), Color("#fffaf0"), Vector3(0, 0, -0.9), 0.0, 1.6, g)
			var tip := PrismMesh.new()
			tip.size = Vector3(3.6, 2.6, 0.12)
			var t := put(tip, L.flat(Color("#fffaf0"), 1.6), Vector3(0, 0, 2.3), g)
			t.rotation.x = PI * 0.5
			for way in net.edges:   # a barrier across each way that's shut
				if net.edges[way].frm == z + "_out" and way != id:
					var f: float = 7.6 / (float(net.edges[way].m) / 1.1)
					var b := Node3D.new()
					world.add_child(b)
					b.position = on(way, f)
					b.position.y = maxf(p.y, height(b.position.x, b.position.z))
					b.rotation.y = yaw(way, f)
					for s in [-1.0, 1.0]:
						rod(0.16, 1.3, Color.WHITE, Vector3(s * 3.4, 0.65, 0), 1.4, b)
					for k in 11:
						box(Vector3(0.6, 0.42, 0.16), Color("#f0606a") if k % 2 else Color.WHITE, Vector3(-3.0 + k * 0.6, 1.05, 0), 0.0, 1.4, b)
		_arch(on(z, 0.09), yaw(z, 0.09), c, 4.0, 4.6)


# ---- Scenes ----

func _build() -> void:
	R = load("res://scripts/racer.gd")
	L = load("res://scripts/look.gd")
	net = JSON.parse_string(FileAccess.get_file_as_string(HERE + "model/network.json"))
	view = SubViewport.new()
	view.size = SIZE if opts.get("scene", "map") == "map" else Vector2i(1600, 1000)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = true
	root.add_child(view)
	world = Node3D.new()
	view.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#bfeaf6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#eef4ff")
	e.ambient_light_energy = 0.42
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 0.72
	sun.light_color = Color("#fff8ec")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.6
	sun.directional_shadow_max_distance = 420.0 if opts.get("scene", "map") == "map" else 120.0
	world.add_child(sun)
	cam = Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	cam.far = 900.0
	_land()
	for p in net.props:
		model(p[0], Vector3(p[1], p[2], p[3]), p[4], p[5])
	_stadium()
	_tracks()
	_points()
	call("_scene_" + String(opts.get("scene", "map")))


func look(from: Vector3, to: Vector3, fov := 32.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)


func _scene_map() -> void:
	look(Vector3(0, 196, 166), Vector3(0, 0, 2.0), 23.8)


## A whole field, a lane each: [species, color], spread out along the track.
const FIELD := [["blob", "#80a8a0"], ["run_dino", "#d69a66"], ["triceratops", "#9a86c2"], ["flyno", "#7fb6d8"], ["swim_dino", "#dea3b9"]]

func _field(id: String, f: float, mode: String, spread := [0.0, 0.035, -0.02, 0.05, 0.012], lift := 0.0) -> void:
	for i in 5:
		dino(FIELD[i][0], FIELD[i][1], id, f + spread[i], mode, (i - 2) * 1.4, lift + (0.9 if mode == "run" and id == "meadow" and f < 0.6 and i in [1, 3] else 0.0))


## Five abreast, coming down the Home Straight.
func _scene_lanes() -> void:
	_field("meadow_home", 0.44, "run", [0.0, 0.012, -0.012, 0.018, 0.0])
	look(on("meadow_home", 0.44) + ahead("meadow_home", 0.44) * 13.0 + Vector3(1.0, 5.5, 3.0), on("meadow_home", 0.44) + Vector3(0, 0.6, 0), 36)


func _scene_meadow() -> void:
	_field("meadow", 0.44, "run")
	look(Vector3(-58, 14, 47), Vector3(-37.5, 1.5, 29), 36)


func _scene_quarry() -> void:
	_field("quarry", 0.17, "push", [0.0, 0.03, 0.01, 0.035, -0.01])
	look(Vector3(-60, 17, -9), Vector3(-42.5, 5.5, -27), 38)


func _scene_cliffs() -> void:
	_field("cliffs", 0.43, "fly", [0.0, 0.1, -0.08, 0.05, -0.04], -0.2)
	look(Vector3(20, 23, -9), Vector3(37, 12, -33), 38)


func _scene_lagoon() -> void:
	_field("lagoon", 0.4, "swim", [0.0, 0.05, -0.03, 0.02, 0.07], -0.4)
	look(Vector3(59, 17, 48), Vector3(39, 0.5, 28), 36)


func _scene_stadium() -> void:
	_field("meadow_home", 0.72, "run", [0.0, 0.06, -0.05, 0.03, -0.02])
	look(Vector3(-31, 23, 33), Vector3(-6, 1.0, -1), 38)


## The turntable where Log Meadow ends: straight home, or on to the quarry.
func _scene_points() -> void:
	_field("meadow", 0.82, "run", [0.0, 0.05, -0.03, 0.04, 0.0])
	look(Vector3(-27, 23, 37), Vector3(-46.5, 1.5, 7.5), 38)


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	if frame == 14:
		view.get_texture().get_image().save_png("%s/%s%s.png" % [opts.out, opts.scene, opts.get("tag", "")])
		if opts.scene == "map":
			var out := {"w": SIZE.x, "h": SIZE.y, "edges": {}, "zones": {}}
			for id in net.edges:
				var pts := []
				var lift := 0.6 if net.edges[id].skill == "fly" else 0.3
				for f in 61:
					var q := cam.unproject_position(on(id, f / 60.0) + Vector3.UP * lift * minf(1.0, minf(f, 60.0 - f) / 6.0))
					pts.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1)])
				var e: Dictionary = net.edges[id]
				out.edges[id] = {"name": e.name, "kind": e.kind, "skill": e.skill, "frm": e.frm, "to": e.to, "about": e.about, "m": e.m, "pts": pts}
			FileAccess.open("%s/map_layout.json" % opts.out, FileAccess.WRITE).store_string(JSON.stringify(out))
		return true
	return false
