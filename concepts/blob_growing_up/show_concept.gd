extends SceneTree
## Concept only: pictures of the grown blob drafts (make_concept.py) beside today's
## baby and grown blob, with the game's own shaders. Never touches a save.
## godot --path godot --resolution 560x460 --script <this file> -- --check --out=DIR
## --beside=1: today's baby stands next to each one, at its own size (--beside=2: as tall as it).
## Names: now_baby, now_grown, T, A, B, C, D; views: front, side, back.
## (Draft A was picked and is in the game, so now_grown looks like A since then.)

const DIR := "../concepts/blob_growing_up/models/"
var L: GDScript
var world: Node3D
var cam: Camera3D
var who: Node3D
var jobs := []
var f := 0
var opts := {"out": ".", "who": "now_baby,now_grown,T,A,B,C,D", "views": "front,side,back", "color": "#80a8a0", "bg": "#efe9f7"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() > 1:
			opts[kv[0]] = kv[1]
	call_deferred("_build")


func _build() -> void:
	L = load("res://scripts/look.gd")
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(opts.bg)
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
	for w in opts.who.split(","):
		for v in opts.views.split(","):
			jobs.append([w, v])


## How high the top of its head is.
func tall(n: Node3D) -> float:
	var y := 0.0
	for mi in L.meshes(n):
		if mi.name == "Body":
			var t: Transform3D = Transform3D.IDENTITY
			var q: Node = mi
			while q != n:
				t = q.transform * t
				q = q.get_parent()
			var m: Mesh = mi.mesh
			var key: int = mi.find_blend_shape_by_name("grown")
			var grown: bool = key >= 0 and mi.get_blend_shape_value(key) > 0.5
			for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				y = maxf(y, (t * (v + load("res://scripts/grown.gd").move() if grown else v)).y)
	return y * n.scale.y


func blob(id: String) -> Node3D:
	var now := id.begins_with("now")
	var m: Node3D
	if now:
		m = load("res://models/blob.glb").instantiate()
	else:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file(ProjectSettings.globalize_path("res://") + DIR + id + ".glb", st)
		m = doc.generate_scene(st)
	var pivot := Node3D.new()
	pivot.add_child(m)
	pivot.scale = Vector3.ONE * (0.72 if id in ["now_baby", "T"] else 1.2)
	var main := Color(opts.color)
	var parts := {}
	var base := {}
	for mi in L.meshes(m):
		var n := String(mi.name)
		if n.begins_with("Acc") or n.begins_with("Squint") or n.begins_with("Wobble") or n.begins_with("Frown") or n.begins_with("Mouth") or n.begins_with("Face") or n == "TailHeart" or (n.begins_with("Wing") and not n.ends_with("nub" if id in ["now_baby", "T"] else "small")):
			mi.visible = false
		if n.begins_with("Eye"):
			mi.visible = n in ["EyeL", "EyeR"]
			mi.material_override = L.eye()
		elif not n.begins_with("Acc"):
			mi.material_override = L.skin()
			L.param(mi, "main_color", main)
			L.param(mi, "tummy_color", Color("#f2ead8"))
			L.param(mi, "accent_color", main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))
		parts[n] = mi
		base[n] = mi.transform
	if id == "now_grown":
		var G: GDScript = load("res://scripts/grown.gd")
		var rest := base.duplicate()
		G.place(parts, base, rest, 1.0)
		G.shape(parts["Body"], "grown", 1.0)
		L.param(parts["Body"], "grown", 1.0)
		for n in parts:
			if parts[n].visible:
				parts[n].transform = rest[n]
				if n.begins_with("Leg"):
					G.shape(parts[n], "grown", 1.0)
	pivot.add_child(L.contact_shadow(0.8))
	return pivot


func _process(_dt: float) -> bool:
	if cam == null:
		return false
	f += 1
	if f % 5 == 1:
		if jobs.is_empty():
			return true
		if who:
			who.free()
		who = Node3D.new()
		world.add_child(who)
		var it := blob(jobs[0][0])
		who.add_child(it)
		if opts.has("beside"):
			var baby := blob("now_baby")
			if opts.beside == "2":
				baby.scale *= tall(it) / tall(baby)
			who.add_child(baby)
			var turn: float = {"front": 0.75, "side": PI / 2, "back": PI - 0.75}[jobs[0][1]]
			var side: bool = jobs[0][1] == "side"
			for q in [[it, 1.15], [baby, (-2.25 if side else -1.6) if opts.beside == "2" else (-1.6 if side else -1.35)]]:
				q[0].position.x = q[1]
				q[0].rotation.y = turn
		var small: bool = jobs[0][0] in ["now_baby", "T"] and not opts.has("close")
		var mid := Vector3(0, 0.95, 0)
		match jobs[0][1]:
			"front":
				who.rotation.y = 0.75
				cam.look_at_from_position(Vector3(0, 1.6, 6.6), mid)
			"side":
				who.rotation.y = PI / 2
				cam.look_at_from_position(Vector3(-0.1, 1.15, 6.9), mid - Vector3(0.1, 0, 0))
			"back":
				who.rotation.y = PI - 0.75
				cam.look_at_from_position(Vector3(0, 2.6, 6.4), mid)
		if not small and jobs[0][0] in ["now_baby", "T"]:
			who.scale = Vector3.ONE * 1.2
		if opts.has("beside"):   # (from far off with a long lens, so both are seen from the same angle)
			who.rotation.y = 0.0
			cam.fov = 10.0
			cam.position = mid + (cam.position - mid) * tan(deg_to_rad(14.0)) / tan(deg_to_rad(5.0))
	elif f % 5 == 4:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [opts.out, jobs[0][0], jobs[0][1]])
		jobs.pop_front()
	return false
