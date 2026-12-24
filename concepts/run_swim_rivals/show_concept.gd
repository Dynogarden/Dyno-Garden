extends SceneTree
## Concept only: draws the Swim and Run rival ideas (make_concept.py's models
## over the game's own dinos) with the game's shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --scene=sheet --who=nettle --view=front --out=DIR

var L: GDScript
var world: Node3D
var cam: Camera3D
var frame := 0
var opts := {}
var models := ""

const WHO := {
	"nettle": {"base": "swim_dino", "main": "#c8605a", "tummy": "#fbe3c4", "accent": "#f3b598", "size": 1.0},
	"sundew": {"base": "swim_dino", "main": "#93bd9c", "tummy": "#f7f0d0", "accent": "#f2aabf", "size": 0.97},
	"teasel": {"base": "run_dino", "main": "#e58c4f", "tummy": "#fdeccb", "accent": "#fbd9a6", "size": 1.0},
	"burr": {"base": "run_dino", "main": "#a9a661", "tummy": "#f7eecb", "accent": "#dfd9a0", "size": 0.9, "eyes": 1.14},
	"bramble": {"base": "triceratops", "main": "#948775", "tummy": "#e0e0d1", "size": 0.95},
	"thistle": {"base": "thistle", "main": "#7779cc", "tummy": "#b4a8ea", "accent": "#c4b9f3", "dark": "#5049ab", "size": 1.0},
}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	call_deferred("_build")


func glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(path, st)
	return doc.generate_scene(st)


func dress(mi: MeshInstance3D, w: Dictionary) -> void:
	var n := String(mi.name)
	var main := Color(w.main)
	if n.begins_with("Ink"):
		mi.material_override = L.flat(Color("#0d0a14"))
	elif n.begins_with("Eye") or n == "Frown":
		mi.material_override = L.eye()
	elif n.begins_with("Paint"):
		mi.material_override = L.scenery(2.0)
	elif n.begins_with("Plain"):
		mi.material_override = L.scenery(0.0)
	else:
		mi.material_override = L.skin()
		L.param(mi, "main_color", main)
		L.param(mi, "tummy_color", Color(w.dark if n.begins_with("Leg") and w.has("dark") else w.tummy))
		L.param(mi, "accent_color", Color(w.accent) if w.has("accent") else main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))


## One rival. pose: stand | run | swim; patch: which eye Nettle's patch is on.
func rival(who: String, at: Vector3, yaw: float, pose := "stand", patch := "R") -> Node3D:
	var w: Dictionary = WHO[who]
	var pivot := Node3D.new()
	world.add_child(pivot)
	pivot.position = at
	pivot.rotation.y = yaw
	pivot.scale = Vector3.ONE * 1.2 * w.size
	var m := glb("res://models/%s.glb" % w.base)
	pivot.add_child(m)
	for mi in L.meshes(m):
		var n := String(mi.name)
		if n.begins_with("Acc_") and not (who == "bramble" and n == "Acc_bandana"):
			mi.visible = false
			continue
		if n.begins_with("Squint") or n in ["Wobble", "TailHeart"] or n.contains("Blush") or (n == "Frown" and who != "bramble"):
			mi.visible = false
			continue
		if n.begins_with("Wing") and not n.ends_with("big" if who == "thistle" else "nub"):
			mi.visible = false
		if n == "TailBall" and who in ["teasel", "burr"]:
			mi.visible = false
		if n == "Acc_bandana":
			mi.material_override = load("res://scripts/gear.gd").material(false)
			for q in ["main_color", "trim_color", "part_color"]:
				L.param(mi, q, Color("#e3bb52"))
			continue
		dress(mi, w)
		if who == "thistle" and n.begins_with("Eye"):
			mi.visible = false
		if n.begins_with("Eye") and who == "sundew":
			mi.visible = patch == "L"   # (awake, for once)
			mi.scale *= 1.2
		if n.begins_with("Eye") and w.has("eyes"):
			mi.scale *= float(w.eyes)
	var path := models + who + ".glb"
	if FileAccess.file_exists(path):
		var x := glb(path)
		m.add_child(x)
		for mi in L.meshes(x):
			var n := String(mi.name)
			dress(mi, w)
			if n.begins_with("Paint_Patch"):
				mi.visible = n.ends_with(patch)
			if n.begins_with("Ink_Sleep"):
				mi.visible = patch == "R"
			if n.contains("_On"):
				var to := m.find_child(n.get_slice("_On", 1).get_slice("_", 0), true, false) as Node3D
				var t: Transform3D = m.global_transform.affine_inverse() * mi.global_transform
				var keep: Transform3D = (m.global_transform.affine_inverse() * to.global_transform).affine_inverse() * t
				mi.get_parent().remove_child(mi)
				to.add_child(mi)
				mi.transform = keep
	if pose == "run":
		m.rotation.x = 0.16
		m.position.y = 0.10
		for k in [["LegBL", -0.85], ["LegBR", 0.95], ["LegFL", 0.5], ["LegFR", -0.6], ["Tail", 0.18]]:
			(m.find_child(k[0], true, false) as Node3D).rotate_object_local(Vector3.RIGHT, k[1])
	elif pose == "swim":
		m.position.y = -0.36
		m.rotation.x = -0.12
		for k in [["LegFL", Vector3(0, 0.75, -0.25)], ["LegFR", Vector3(0, 0.45, 0.45)]]:
			(m.find_child(k[0], true, false) as Node3D).rotation += k[1]
	if pose != "swim" and not opts.has("noshadow"):
		pivot.add_child(L.contact_shadow(1.0))
	return pivot


func pond(at: Vector3) -> void:
	for q in [[1.75, Color("#ffffff"), -0.012], [1.68, Color("#58b8ea"), 0.0], [1.02, Color("#ffffff"), 0.004], [0.95, Color("#86d3f4"), 0.008]]:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = q[0]
		c.bottom_radius = q[0]
		c.height = 0.01
		c.radial_segments = 72
		mi.mesh = c
		mi.material_override = L.flat(q[1])
		mi.position = at + Vector3(0, q[2], 0)
		mi.scale = Vector3(1, 1, 0.82)
		world.add_child(mi)


func text(s: String, at: Vector3, size := 64) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = L.hand_font()
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = Color("#3a3140")
	l.outline_modulate = Color.WHITE
	l.outline_size = 16
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = at
	world.add_child(l)


func _build() -> void:
	models = opts.get("models", ProjectSettings.globalize_path("res://") + "../concepts/run_swim_rivals/models/")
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
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # (or the pale background turns their eyes grey)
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
	call("_scene_" + String(opts.get("scene", "sheet")))


func look(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


func _scene_sheet() -> void:
	var who: String = opts.who
	var swims: bool = WHO[who].base == "swim_dino"
	var mid := 0.80 if swims else 0.98
	var far := 1.0 if swims else 1.13
	match String(opts.get("view", "front")):
		"front":
			rival(who, Vector3.ZERO, 0.62)
			look(Vector3(0, mid + 0.55, 5.6 * far), Vector3(0, mid, 0))
		"side":
			rival(who, Vector3.ZERO, PI / 2)
			look(Vector3(0, mid + 0.25, 6.0 * far), Vector3(0, mid, 0))
		"back":
			rival(who, Vector3.ZERO, PI - 0.7)
			look(Vector3(0, mid + 0.8, 6.0 * far), Vector3(0, mid, 0))
		"face":
			rival(who, Vector3.ZERO, 0.0, "stand", "R")
			look(Vector3(0, mid + 0.62, 4.2 * far * far), Vector3(0, mid + (0.36 if swims else 0.46), 0.4))
		"other":   # (Nettle, her patch on the other eye; Sundew awake)
			rival(who, Vector3.ZERO, 0.62, "stand", "L")
			look(Vector3(0, mid + 0.55, 5.6), Vector3(0, mid, 0))
		"action":
			rival(who, Vector3.ZERO, 0.95, "swim" if swims else "run")
			if swims:
				pond(Vector3.ZERO)
				look(Vector3(0, 1.9, 5.8), Vector3(0, 0.48, 0))
			else:
				look(Vector3(0, mid + 0.35, 6.0 * far), Vector3(0, mid, 0))


## Everybody together: the two rivals you know, and the four ideas.
func _scene_family() -> void:
	var x := -4.75
	for who in ["bramble", "thistle", "nettle", "sundew", "teasel", "burr"]:
		rival(who, Vector3(x, 0, 0), 0.5 - x * 0.03)
		text(who.capitalize(), Vector3(x, -0.36, 0.5), 62)
		x += 1.9
	look(Vector3(0, 1.5, 7.9), Vector3(0, 0.82, 0))


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	if frame == 12:
		root.get_texture().get_image().save_png("%s/%s.png" % [opts.out, opts.get("name", "shot")])
		return true
	return false
