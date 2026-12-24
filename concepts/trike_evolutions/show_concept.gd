extends SceneTree
## Concept only: pictures of the triceratops's second evolutions
## (make_concept.py's one model, leaning as told by its shape keys), with the
## game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --view=front --lean=swim:1 --wing=small --color=#7fa8a0 --out=DIR --name=FILE

const LIFT := {"swim": -0.05, "fly": 0.02, "run": 0.105, "power": 0.0}
const KEYS := ["swim", "fly", "run", "power"]
var L: GDScript
var world: Node3D
var cam: Camera3D
var frame := 0
var opts := {}
var scn: PackedScene


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	call_deferred("_build")


func lean_of(s: String) -> Dictionary:
	var w := {}
	for q in s.split(",", false):
		w[q.get_slice(":", 0)] = float(q.get_slice(":", 1))
	return w


func trike(at: Vector3, yaw: float, lean: Dictionary, wing := "small", color := "#80a8a0", pose := "stand") -> Node3D:
	var pivot := Node3D.new()
	world.add_child(pivot)
	pivot.position = at
	pivot.rotation.y = yaw
	pivot.scale = Vector3.ONE * 1.2
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path("res://") + "../concepts/trike_evolutions/models/trike_evolutions.glb", st)
	var m: Node3D = doc.generate_scene(st)
	pivot.add_child(m)
	var up := 0.0
	for k in lean:
		up += LIFT[k] * lean[k]
	m.position.y = up
	for mi in L.meshes(m):
		var n := String(mi.name)
		for k in KEYS:
			var i: int = mi.find_blend_shape_by_name(k)
			if i >= 0:
				mi.set_blend_shape_value(i, lean.get(k, 0.0))
		if n.begins_with("Wing") and not n.ends_with(wing):
			mi.visible = false
		if n.begins_with("Eye"):
			mi.material_override = L.eye()
			continue
		mi.material_override = L.skin()
		var main := Color(color)
		L.param(mi, "main_color", main)
		L.param(mi, "tummy_color", Color("#f2ead8"))
		L.param(mi, "accent_color", main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))
	var part := func(n: String) -> Node3D: return m.find_child(n, true, false)
	match pose:
		"run":
			m.rotation.x = 0.06
			m.position.y += 0.07
			for k in [["LegBL", 0.95], ["LegBR", 0.7], ["LegFL", -0.95], ["LegFR", -0.7]]:
				part.call(k[0]).rotate_object_local(Vector3.RIGHT, k[1])
		"swim":
			m.position.y = -0.34
			m.rotation.x = -0.1
			for k in [["LegFL", Vector3(0.5, 0, -0.5)], ["LegFR", Vector3(0.2, 0, 0.6)], ["LegBL", Vector3(0.9, 0, 0)], ["LegBR", Vector3(0.6, 0, 0)]]:
				part.call(k[0]).rotation += k[1]
		"fly":
			m.position.y += 0.42
			m.rotation.x = -0.12
			for k in [["LegBL", 0.8], ["LegBR", 0.65], ["LegFL", 0.55], ["LegFR", 0.4]]:
				part.call(k[0]).rotate_object_local(Vector3.RIGHT, k[1])
			for s in [["WingL_" + wing, 1.0], ["WingR_" + wing, -1.0]]:
				part.call(s[0]).rotate_object_local(Vector3.BACK, s[1] * 0.35)
		"charge":
			m.rotation.x = 0.1
			for k in [["LegBL", 0.55], ["LegBR", -0.35], ["LegFL", -0.5], ["LegFR", 0.3]]:
				part.call(k[0]).rotate_object_local(Vector3.RIGHT, k[1])
	if pose != "swim":
		pivot.add_child(L.contact_shadow(1.0))
	return pivot


func pond() -> void:
	for q in [[1.95, Color("#ffffff"), -0.012], [1.88, Color("#58b8ea"), 0.0], [1.15, Color("#ffffff"), 0.004], [1.08, Color("#86d3f4"), 0.008]]:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = q[0]
		c.bottom_radius = q[0]
		c.height = 0.01
		c.radial_segments = 72
		mi.mesh = c
		mi.material_override = L.flat(q[1])
		mi.position.y = q[2]
		mi.scale = Vector3(1, 1, 0.82)
		world.add_child(mi)


func look(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


func _build() -> void:
	L = load("res://scripts/look.gd")
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(opts.get("bg", "#efe9f7"))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff4ea")
	e.ambient_light_energy = 0.42
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.82
	sun.shadow_enabled = true
	world.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 28.0
	world.add_child(cam)
	cam.make_current()
	var lean := lean_of(String(opts.get("lean", "")))
	var wing: String = opts.get("wing", "small")
	var color: String = opts.get("color", "#80a8a0")
	var mid := 0.92
	match String(opts.get("view", "front")):
		"front":
			trike(Vector3.ZERO, 0.62, lean, wing, color)
			var far := float(opts.get("far", "1"))
			var x := float(opts.get("x", "0"))
			look(Vector3(x, mid + 0.55, 5.7 * far), Vector3(x, mid, 0))
		"face":
			trike(Vector3.ZERO, 0.0, lean, wing, color)
			look(Vector3(0, mid + 0.3, 6.0), Vector3(0, mid, 0))
		"side":
			trike(Vector3.ZERO, PI / 2, lean, wing, color)
			look(Vector3(-0.12, mid + 0.2, 6.9), Vector3(-0.12, mid, 0))
		"back":
			trike(Vector3.ZERO, PI - 0.7, lean, wing, color)
			look(Vector3(0, mid + 0.8, 6.0), Vector3(0, mid, 0))
		"act":
			trike(Vector3.ZERO, 0.95, lean, wing, color, String(opts.pose))
			if opts.pose == "swim":
				pond()
				look(Vector3(0, 1.9, 6.0), Vector3(0, 0.5, 0))
			else:
				var up: bool = opts.pose == "fly"
				look(Vector3(-0.3 if up else 0.0, mid + 0.4, 8.0 if up else 6.4), Vector3(-0.3 if up else 0.0, mid + (0.3 if up else 0.0), 0))


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	if frame == 6:
		root.get_texture().get_image().save_png("%s/%s.png" % [opts.out, opts.get("name", "shot")])
		return true
	return false
