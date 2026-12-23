extends SceneTree
## Concept only: draws the swim dino drafts and the snail shell (make_concept.py), with the game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --scene=stages --out=DIR

var L: GDScript
var world: Node3D
var cam: Camera3D
var frame := 0
var opts := {}
var models := ""
const WINGS := ["nub", "small", "medium", "big"]
const PINK := "#ecaec6"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	call_deferred("_build")


func glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(path if path.contains("/") else models + path + ".glb", st)
	return doc.generate_scene(st)


func skin(mi: MeshInstance3D, main: Color) -> void:
	mi.material_override = L.skin()
	L.param(mi, "main_color", main)
	L.param(mi, "tummy_color", Color(Tune.DEFAULT_TUMMY))
	L.param(mi, "accent_color", main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))


## A dino from the game. take: "" its own wings now, "a" / "b" / "grow" the
## drafts; wing: the stage; flap: wings raised or lowered (radians).
func dino(kind: String, color: String, at: Vector3, yaw: float, take: String, wing: String, size := 1.0, flap := 0.0) -> Node3D:
	var pivot := Node3D.new()
	var m := glb(kind if kind.contains("/") or kind.begins_with("swim_") and kind != "swim_dino" else "res://models/%s.glb" % kind)
	pivot.add_child(m)
	world.add_child(pivot)
	pivot.position = at
	pivot.rotation.y = yaw
	pivot.scale = Vector3.ONE * size
	var main := Color(color)
	var spots := {}
	for mi in L.meshes(m):
		var n := String(mi.name)
		if n.begins_with("Acc_") or n.begins_with("Squint") or n in ["Wobble", "TailHeart", "Frown"]:
			mi.visible = false
			continue
		if n.begins_with("Wing"):
			spots[n.substr(4, 1)] = mi.position
			mi.visible = take == "" and n.ends_with(wing)
		if n.begins_with("Eye"):
			mi.material_override = L.eye()
		else:
			skin(mi, main)
	if take != "":
		var w := glb("wings_" + take)
		m.add_child(w)
		for mi in L.meshes(w):
			var n := String(mi.name)
			mi.position = spots[n.substr(4, 1)]
			if flap != 0.0:
				mi.rotation.z = flap * (1.0 if n[4] == "R" else -1.0)
			mi.visible = n.ends_with("_" + wing)
			skin(mi, main)
	if opts.get("scene") != "side":
		pivot.add_child(L.contact_shadow(1.0))
	return pivot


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
	models = ProjectSettings.globalize_path("res://").path_join("../concepts/swim_dino/models/")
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
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.82
	sun.shadow_enabled = true
	world.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 30.0
	world.add_child(cam)
	cam.make_current()
	call("_scene_" + String(opts.get("scene", "stages")))


func look(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


func with_shell(p: Node3D, which: String) -> Node3D:
	var s := glb("shell_" + which)
	p.add_child(s)
	for mi in L.meshes(s):
		mi.material_override = L.scenery(2.6)
	return p


func _scene_shell() -> void:
	var x := -4.4
	for q in [["swim_dino", "#8dbdf0", PI / 2 - 0.35], ["swim_dino", "#8dbdf0", 0.55], ["swim_dino", "#8dbdf0", PI - 0.75], ["swim_dino", "#8dbdf0", 0.0]]:
		with_shell(dino(q[0], q[1], Vector3(x, 2.9, 0), q[2], "", "nub", 1.3), q[0])
		x += 3.0
	x = -4.4
	for q in [["blob", "#ecaec6"], ["triceratops", "#b79be8"], ["run_dino", "#f2a65e"], ["flyno", "#8fe3b0"]]:
		with_shell(dino(q[0], q[1], Vector3(x, 0, 0), PI / 2 + 0.55, "", "big" if q[0] == "flyno" else "nub", 1.2), q[0])
		x += 3.0
	look(Vector3(0.1, 2.1, 15.5), Vector3(0.1, 2.0, 0))


## A big flat side view to draw over: --part=all|dino|shell (each alone on
## nothing, to stack as layers).
func _scene_side() -> void:
	root.transparent_bg = true
	for c in world.get_children():
		if c is WorldEnvironment:
			c.environment.background_mode = Environment.BG_CLEAR_COLOR
	var part := String(opts.get("part", "all"))
	var p := with_shell(dino("swim_dino", String(opts.get("color", "#8dbdf0")), Vector3.ZERO, PI / 2, "", "nub"), "swim_dino")
	for mi in L.meshes(p):
		var is_shell := String(mi.name).begins_with("Snail")
		if part != "all" and is_shell != (part == "shell"):
			mi.visible = false
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.95
	look(Vector3(0, 0.72, 8.0), Vector3(0, 0.72, 0))


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	if frame == 12:
		root.get_texture().get_image().save_png("%s/%s%s.png" % [opts.out, opts.scene, "_" + String(opts.part) if opts.has("part") else ""])
		return true
	return false
