extends SceneTree
## Concept only: pictures for the UI draft (concepts/ui/draft.html), made
## from the game's own models: dino portraits, menu icons and a race hub plaza.
## godot --path godot --script <this> -- --check --out=DIR
var out := ""
var shots := []      # [viewport, name]
var frame := 0
var L: GDScript


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
	call_deferred("_go")


func stage(name: String, size: Vector2i, clear := true, energy := 0.85) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = clear
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff2ea")
	e.ambient_light_energy = 0.5
	if not clear:
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("#8bd7ea")
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -30, 0)
	sun.light_energy = energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	vp.add_child(sun)
	shots.append([vp, name])
	return vp


func aim(vp: SubViewport, from: Vector3, to: Vector3, fov := 30.0) -> void:
	var c := Camera3D.new()
	c.fov = fov
	vp.add_child(c)
	c.look_at_from_position(from, to)


func dino(vp: Node, sp: String, color: String, tummy := "", worn := {}, drag := {}, mode := "stand") -> Node3D:
	var d = load("res://scripts/dino_data.gd").new()
	d.species = sp
	d.color = color
	d.tummy = tummy
	d.accessories = worn
	d.dragon = drag
	d.stats["fly"] = 50
	var r = load("res://scripts/racer.gd").new()
	vp.add_child(r)
	r.setup(d)
	r.mode = mode
	r._next_blink = 99.0
	return r


func mesh(p: Node, m: Mesh, at: Vector3, col: String, line := 2.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = L.flat(Color(col), line)
	mi.position = at
	p.add_child(mi)
	return mi


func box(p: Node, s: Vector3, at: Vector3, col: String, line := 2.6) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return mesh(p, b, at, col, line)


func cyl(p: Node, r0: float, r1: float, h: float, at: Vector3, col: String, line := 2.6) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = h
	c.radial_segments = 40
	return mesh(p, c, at, col, line)


func orb(p: Node, r: float, at: Vector3, col: String, squash := 1.0, line := 2.6) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = 2.0 * r * squash
	return mesh(p, s, at, col, line)


func model(p: Node, path: String, at: Vector3, size := 1.0) -> Node3D:
	var m: Node3D = load("res://models/%s.glb" % path).instantiate()
	L.dress(m, 2.4)
	m.position = at
	m.scale = Vector3.ONE * size
	p.add_child(m)
	return m


func _go() -> void:
	L = load("res://scripts/look.gd")
	var crew := [
		["pip", "blob", "#7fcfc0", "", {"neck": "bandana:yellow"}, {"n": 10, "horns": "moon", "spines": "golden", "tail": "pitaya", "wings": "golden"}],
		["clover", "triceratops", "#a78bea", "", {}, {}],
		["waffles", "flyno", "#74bdf0", "", {}, {}],
		["pebble", "run_dino", "#f0a56a", "", {}, {}],
		["mochi", "swim_dino", "#f08fb0", "", {}, {}]]
	for c in crew:
		var h: float = {"swim_dino": 1.55, "run_dino": 1.3, "triceratops": 1.32}.get(c[1], 1.22)
		var vp := stage("face_" + c[0], Vector2i(420, 420))
		dino(vp, c[1], c[2], c[3], c[4], c[5]).rotation.y = 0.5
		aim(vp, Vector3(0.18, h + 0.2, 4.6), Vector3(0.18, h, 0), 22.0 if c[1] != "triceratops" else 25.0)
		vp = stage("body_" + c[0], Vector2i(760, 700))
		dino(vp, c[1], c[2], c[3], c[4], c[5]).rotation.y = 0.62
		aim(vp, Vector3(0, 1.5, 6.4), Vector3(0, 0.92, 0), 25.0)
	# Menu icons.
	var v := stage("icon_food", Vector2i(360, 360))
	var ap := load("res://scripts/fruit_look.gd").make("apple") as Node3D
	v.add_child(ap)
	aim(v, Vector3(0.1, 0.25, 1.3), Vector3(0, 0.03, 0), 17.0)
	v = stage("icon_gardens", Vector2i(360, 360))
	model(v, "peach_tree", Vector3.ZERO, 1.0)
	aim(v, Vector3(0, 3.2, 11.0), Vector3(0, 1.75, 0), 24.0)
	v = stage("icon_settings", Vector2i(360, 360))
	var gear := Node3D.new()
	v.add_child(gear)
	for i in 8:
		var tooth := box(gear, Vector3(0.34, 0.3, 0.42), Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0)) * 0.92, "#eec096")
		tooth.rotation.y = TAU * i / 8.0
	cyl(gear, 0.86, 0.86, 0.36, Vector3.ZERO, "#eec096")
	cyl(gear, 0.6, 0.6, 0.42, Vector3.ZERO, "#fbd9b4")
	cyl(gear, 0.34, 0.34, 0.46, Vector3.ZERO, "#2b2533")
	gear.rotation = Vector3(1.05, 0.2, 0.25)
	aim(v, Vector3(0, 0, 6.4), Vector3.ZERO, 24.0)
	v = stage("icon_stadium", Vector2i(360, 360))
	cyl(v, 0.07, 0.07, 2.3, Vector3(-0.75, 0, 0), "#fff6ea")
	orb(v, 0.14, Vector3(-0.75, 1.2, 0), "#ffd23f")
	for r in 4:
		for c in 5:
			box(v, Vector3(0.3, 0.27, 0.06), Vector3(-0.52 + c * 0.3, 1.0 - r * 0.27 + sin(c * 1.1) * 0.07, 0), "#2b2533" if (r + c) % 2 else "#ffffff", 2.6)
	aim(v, Vector3(0.6, 0.3, 6.6), Vector3(0, 0.1, 0), 24.0)
	v = stage("icon_colosseum", Vector2i(360, 360))
	box(v, Vector3(2.3, 0.22, 0.9), Vector3(0, -0.85, 0), "#e9dcc0")
	for i in 4:
		cyl(v, 0.17, 0.15, 1.2, Vector3(-0.84 + i * 0.56, -0.14, 0), "#fff6e2")
	box(v, Vector3(2.3, 0.26, 0.8), Vector3(0, 0.58, 0), "#f3e3bd")
	var roof := PrismMesh.new()
	roof.size = Vector3(2.4, 0.55, 0.8)
	mesh(v, roof, Vector3(0, 0.98, 0), "#ffd23f")
	aim(v, Vector3(1.2, 0.8, 6.6), Vector3(0, 0.05, 0), 23.0)
	_plaza("hub_wide", Vector2i(1600, 900), Vector3(0, 3.7, 14.2), Vector3(0, 2.35, 0), 38.0, 4.6)
	_plaza("hub_tall", Vector2i(900, 1240), Vector3(0, 4.4, 17.5), Vector3(0, 2.6, 0), 43.0, 3.0)


## The hub: two big gates off a sunny plaza, a golden egg between them, and
## the garden's dinos milling about. Your dino stands in front, from behind.
func _plaza(name: String, size: Vector2i, from: Vector3, to: Vector3, fov: float, gx: float) -> void:
	var v := stage(name, size, false, 0.9)
	aim(v, from, to, fov)
	# Sky blobs, hills.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var cx := -24.0 + i * 8.0
		for k in 4:
			orb(v, rng.randf_range(1.3, 2.4), Vector3(cx + k * 1.7, 13.5 + (i % 3) * 3.4 + sin(k * 2.0) * 0.5, -34), "#ffffff", 0.75, 0.0)
	for i in 8:
		orb(v, 7.5, Vector3(-28 + i * 8.0, -3.4 + (i % 2) * 1.0, -24), ["#a5e6a0", "#8fdc9a"][i % 2], 1.0, 2.0)
	cyl(v, 40, 40, 0.4, Vector3(0, -0.22, 0), "#f7dfae", 0.0)
	# Rings on the ground, like a big target.
	for q in [[6.2, "#f4989a"], [5.2, "#fff6ea"], [4.2, "#8bd7ea"], [3.1, "#fff6ea"], [2.0, "#d799ec"]]:
		cyl(v, q[0], q[0], 0.06 + (6.5 - q[0]) * 0.006, Vector3(0, 0.0, 2.6), q[1], 2.0 if q[0] > 6.0 else 0.0)
	# Stadium gate (left): striped posts, a checkered banner, flags.
	var a := Node3D.new()
	a.position = Vector3(-gx, 0, -2.6)
	a.rotation.y = 0.3
	v.add_child(a)
	box(a, Vector3(3.6, 4.2, 0.4), Vector3(0, 2.1, -0.75), "#57cf8e")
	box(a, Vector3(2.3, 3.0, 0.42), Vector3(0, 1.5, -0.7), "#2b2533")
	for k in 5:
		box(a, Vector3(2.25 - k * 0.32, 0.1, 0.1), Vector3(0, 0.12 + k * 0.34, -0.44), ["#ffcf8f", "#ffffff"][k % 2], 0.0)
	for s in [-1.0, 1.0]:
		for k in 7:
			cyl(a, 0.34, 0.34, 0.66, Vector3(s * 1.72, 0.33 + k * 0.66, 0), ["#8bd7ea", "#ffffff"][k % 2])
		orb(a, 0.46, Vector3(s * 1.72, 4.95, 0), "#ffd23f")
	for r in 3:
		for c in 12:
			box(a, Vector3(0.335, 0.335, 0.2), Vector3(-1.84 + c * 0.335, 4.5 - r * 0.335, 0.32), "#2b2533" if (r + c) % 2 else "#ffffff", 2.4)
	# Colosseum gate (right): columns, steps, a golden roof.
	var b := Node3D.new()
	b.position = Vector3(gx, 0, -2.6)
	b.rotation.y = -0.3
	v.add_child(b)
	for k in 3:
		box(b, Vector3(5.0 - k * 0.4, 0.2, 2.4 - k * 0.4), Vector3(0, 0.1 + k * 0.2, 0), ["#e2d0a6", "#efdfba"][k % 2])
	box(b, Vector3(3.8, 3.6, 0.4), Vector3(0, 2.3, -0.75), "#e98a6b")
	box(b, Vector3(1.7, 2.6, 0.42), Vector3(0, 1.8, -0.7), "#2b2533")
	for i in 4:
		var x: float = [-1.75, -1.1, 1.1, 1.75][i]
		cyl(b, 0.27, 0.23, 3.3, Vector3(x, 2.2, 0.1), "#fff6e2")
		box(b, Vector3(0.66, 0.18, 0.66), Vector3(x, 3.9, 0.1), "#f3e3bd")
	box(b, Vector3(4.5, 0.5, 1.3), Vector3(0, 4.25, 0), "#f3e3bd")
	var p := PrismMesh.new()
	p.size = Vector3(4.8, 1.0, 1.3)
	mesh(b, p, Vector3(0, 5.0, 0), "#ffd23f")
	orb(b, 0.3, Vector3(0, 5.0, 0.66), "#f4989a")
	# The golden egg on its stand.
	cyl(v, 1.25, 1.1, 0.5, Vector3(0, 0.25, -4.2), "#fff6ea")
	cyl(v, 0.8, 0.9, 0.9, Vector3(0, 0.9, -4.2), "#d799ec")
	orb(v, 0.95, Vector3(0, 2.5, -4.2), "#ffd23f", 1.28)
	for q in [[-0.4, 2.8, 0.2], [0.35, 2.2, 0.25], [0.15, 3.1, 0.16], [-0.3, 2.0, 0.15]]:
		orb(v, q[2], Vector3(q[0], q[1], -3.42), "#fff3b8", 1.0, 0.0)
	# Bunting from post to post.
	var cols := ["#f4989a", "#8bd7ea", "#ffd23f", "#d799ec", "#8fe3b0", "#eec096"]
	for side in [-1.0, 1.0]:
		var p0 := Vector3(side * (gx - 1.9), 4.9, -2.2)
		var p1 := Vector3(0, 4.3, -4.0)
		for i in 9:
			var t := (i + 0.5) / 9.0
			var at := p0.lerp(p1, t) - Vector3(0, sin(t * PI) * 0.7, 0)
			var f := PrismMesh.new()
			f.size = Vector3(0.4, 0.46, 0.05)
			mesh(v, f, at, cols[i % 6], 2.2).rotation.z = PI
	for q in [[-gx - 4.2, -4.5, "peach_tree"], [gx + 4.4, -4.8, "apple_tree"]]:
		model(v, q[2], Vector3(q[0], 0, q[1]), 1.25)
	# Everyone.
	var me := dino(v, "blob", "#7fcfc0", "", {"neck": "bandana:yellow"}, {"n": 10, "horns": "moon", "spines": "golden", "tail": "pitaya", "wings": "golden"})
	me.position = Vector3(0, 0.05, 4.4)
	me.rotation.y = PI - 0.35
	me.scale = Vector3.ONE * 1.15
	var k := minf(1.0, gx / 4.6)
	for q in [["triceratops", "#a78bea", -3.6, 1.6, 1.1, "stand"], ["flyno", "#74bdf0", 3.3, 1.3, -0.9, "cheer"], ["run_dino", "#f0a56a", -1.9, -0.9, 0.5, "cheer"], ["swim_dino", "#f08fb0", 2.0, -1.2, -0.6, "stand"], ["blob", "#f6d667", 5.2, 2.7, -1.4, "stand"], ["blob", "#8fd68a", -5.4, 2.9, 1.3, "stand"]]:
		var o := dino(v, q[0], q[1], "", {}, {}, q[5])
		o.position = Vector3(q[2] * k, 0.05, q[3])
		o.rotation.y = q[4]


func _process(_d: float) -> bool:
	if shots.is_empty():
		return false
	frame += 1
	if frame == 14:
		for s in shots:
			s[0].get_texture().get_image().save_png("%s/%s.png" % [out, s[1]])
		return true
	return false
