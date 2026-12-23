extends SceneTree
## Concept only: puts the draft wings (make_concept.py) on the game's own
## dinos, with the game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --scene=stages --out=DIR

var L: GDScript
var world: Node3D
var cam: Camera3D
var frame := 0
var opts := {}
var models := ""
var grower: Node3D
const WINGS := ["nub", "small", "medium", "big"]
const PINK := "#ecaec6"
const GROW := 30          # in-between wings in wings_grow.glb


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
	var m := glb("res://models/%s.glb" % kind)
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
	models = ProjectSettings.globalize_path("res://").path_join("../concepts/wings/models/")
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


## Every stage: the game now, then the two drafts.
func _scene_stages() -> void:
	var y := 3.9
	for q in [["", "Now"], ["a", "Draft A"], ["b", "Draft B"]]:
		for i in 4:
			dino("blob", PINK, Vector3(-3.6 + i * 2.4, y, 0), -PI / 2 + 0.28, q[0], WINGS[i], 1.25)
		text(q[1], Vector3(-5.6, y + 0.75, 0), 84)
		y -= 2.35
	for i in 4:
		text(["Nub", "Small", "Medium", "Big"][i], Vector3(-3.6 + i * 2.4, -1.35, 0.5), 76)
	look(Vector3(-0.5, 2.15, 16.0), Vector3(-0.5, 2.15, 0))


## The drawing's angle (put beside the drawing afterward).
func _scene_match() -> void:
	for i in 3:
		dino("blob", PINK, Vector3(-3.1 + i * 3.1, 0, 0), -PI / 2 + 0.10, "a", WINGS[i], 1.5)
	look(Vector3(0, 0.95, 9.2), Vector3(0, 0.95, 0))


## Big wings from all round, on each kind that grows them.
func _scene_around() -> void:
	var y := 2.0
	for take in ["a", "b"]:
		var x := -4.5
		for yaw in [-PI / 2, -0.75, 0.0, PI, PI - 0.8]:
			dino("blob", PINK, Vector3(x, y, 0), yaw, take, "big", 1.25)
			x += 2.25
		text("Draft " + take.to_upper(), Vector3(-6.1, y + 0.7, 0), 76)
		y -= 2.4
	look(Vector3(-0.4, 1.4, 14.0), Vector3(-0.4, 1.4, 0))


func _scene_kinds() -> void:
	var y := 2.0
	for take in ["a", "b"]:
		var x := -3.9
		for q in [["blob", "#8fc7b5"], ["triceratops", "#b79be8"], ["run_dino", "#f2a65e"], ["swim_dino", "#8dbdf0"]]:
			dino(q[0], q[1], Vector3(x, y, 0), -0.95, take, "big", 1.2)
			x += 2.7
		text("Draft " + take.to_upper(), Vector3(-5.9, y + 0.7, 0), 76)
		y -= 2.5
	look(Vector3(-0.4, 1.4, 14.0), Vector3(-0.4, 1.4, 0))


func _scene_grow() -> void:
	grower = dino("blob", PINK, Vector3.ZERO, -PI / 2 + 0.45, "grow", "m00", 1.5)
	look(Vector3(0, 1.1, 5.6), Vector3(0, 1.1, 0))


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	if grower:
		var i := clampi(frame - 8, 0, GROW)
		for mi in L.meshes(grower):
			if String(mi.name).begins_with("Wing") and "_m" in String(mi.name):
				mi.visible = String(mi.name).ends_with("_m%02d" % i)
		if frame > 9 and i > 0:
			root.get_texture().get_image().save_png("%s/grow_%03d.png" % [opts.out, frame])
		return frame > GROW + 10
	if frame == 12:
		root.get_texture().get_image().save_png("%s/%s.png" % [opts.out, opts.scene])
		return true
	return false
