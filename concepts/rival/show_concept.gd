extends SceneTree
## Concept only: draws the leaner Flyno and the new rival (make_concept.py's
## models) with the game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --scene=flyno --out=DIR [--models=DIR]

var L: GDScript
var world: Node3D
var cam: Camera3D
var frame := 0
var opts := {}
var spinners: Array[Node3D] = []
var flappers := []
var models := ""
const WINGS := ["nub", "small", "medium", "big"]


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


## One dino. o: tummy, accent, dark (the leg color), wing (stage), wear
## ([accessory, color]), scale, shape ({key: weight}), fly (tilt it as if flying).
func dino(path: String, color: String, at: Vector3, yaw: float, o := {}) -> Node3D:
	var pivot := Node3D.new()
	var m := glb(path)
	pivot.add_child(m)
	world.add_child(pivot)
	pivot.position = at
	pivot.rotation.y = yaw
	m.scale = Vector3.ONE * o.get("scale", 1.2)
	var main := Color(color)
	var accent: Color = Color(o.accent) if o.has("accent") else main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE)
	for mi in L.meshes(m):
		var n := String(mi.name)
		if n.begins_with("Acc_") or n.begins_with("Squint") or n == "Wobble" or n == "TailHeart" or (n == "Frown" and not o.get("frown", false)):
			mi.visible = false
			continue
		if n.ends_with("_soft") != o.get("soft", false) and (n.ends_with("_soft") or n.ends_with("_cool")):
			mi.visible = false
			continue
		if path.contains("rival") and n.begins_with("Eye") and not o.get("soft", false):
			mi.visible = false   # (behind his shades)
			continue
		if n.begins_with("Wing") and not n.ends_with(o.get("wing", "big")):
			mi.visible = false
		if n.begins_with("Ink"):
			mi.material_override = L.flat(Color("#0d0a14"))
		elif n.begins_with("Eye") or n == "Frown":
			mi.material_override = L.eye()
		elif n.begins_with("Paint"):   # (its own painted colors)
			mi.material_override = L.scenery(2.4)
		elif n.begins_with("Plain"):
			mi.material_override = L.scenery(0.0)
		else:
			mi.material_override = L.skin()
			L.param(mi, "main_color", main)
			L.param(mi, "tummy_color", Color(o.get("tummy", Tune.DEFAULT_TUMMY)))
			L.param(mi, "accent_color", accent)
			if n.begins_with("Leg") and o.has("dark"):
				L.param(mi, "tummy_color", Color(o.dark))
		for k in o.get("shape", {}):
			var i: int = mi.find_blend_shape_by_name(k)
			if i >= 0:
				mi.set_blend_shape_value(i, o.shape[k])
	if o.get("fly", false):
		m.rotation.x = 0.10
		for k in [["LegFL", -0.9], ["LegFR", -0.7], ["LegBL", 0.95], ["LegBR", 0.8]]:
			var leg := m.find_child(k[0], true, false) as Node3D
			if leg:
				leg.rotate_object_local(Vector3.RIGHT, k[1])
		var tail := m.find_child("Tail", true, false) as Node3D
		if tail:
			tail.rotate_object_local(Vector3.RIGHT, -float(o.get("tail_drop", 0.5)))
	else:
		var sh: Node3D = L.contact_shadow(1.0)
		pivot.add_child(sh)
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
	models = opts.get("models", "C:/Users/Colleen/git/FunkyDinoWorld/concepts/rival/models/")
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
	call("_scene_" + String(opts.get("scene", "flyno")))


func look(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


const TEAL := "#80a8a0"


## The blob, Flyno now and the leaner Flyno, from the side and three-quarter.
func _scene_flyno() -> void:
	var G := "res://models/"
	var x := -3.7
	for q in [[G + "blob.glb", "Blob", "nub"], ["flyno_before", "Flyno before", "big"], ["flyno_leaner", "Flyno, leaner", "big"]]:
		dino(q[0], TEAL, Vector3(x, 1.75, 0), -PI / 2, {"wing": q[2]})
		dino(q[0], TEAL, Vector3(x, -1.15, 0), -0.75, {"wing": q[2]})
		text(q[1], Vector3(x, -1.6, 0.6), 80)
		x += 3.7
	look(Vector3(0, 1.0, 14.6), Vector3(0, 1.0, 0))


const HIM := {"tummy": "#b4a8ea", "accent": "#c4b9f3", "dark": "#5049ab"}
const INDIGO := "#7779cc"


func _him(o := {}) -> Dictionary:
	var h := HIM.duplicate()
	h.merge(o, true)
	return h


## Quick check: him from the side, three-quarter, front and flying.
func _scene_check() -> void:
	var f: String = "rival_" + String(opts.get("base", "flyno"))
	dino(f, INDIGO, Vector3(-2.3, 1.7, 0), -PI / 2, _him())
	dino(f, INDIGO, Vector3(1.6, 1.7, 0), -0.75, _him())
	dino(f, INDIGO, Vector3(-2.3, -1.3, 0), 0.0, _him())
	dino(f, INDIGO, Vector3(1.6, -1.1, 0), -PI / 2 + 0.25, _him({"fly": true}))
	dino(f, INDIGO, Vector3(4.2, 1.6, 0), -0.4, _him({"soft": true}))
	dino(f, INDIGO, Vector3(4.4, -1.3, 0), 0.0, _him({"soft": true}))
	look(Vector3(1, 1.1, 12.6), Vector3(1, 1.1, 0))


## The same angle as the drawing (put beside it by a script).
func _scene_match() -> void:
	dino("rival_flyno", INDIGO, Vector3(-0.25, -0.1, 0), -PI / 2 + 0.22, _him({"fly": true, "tail_drop": 0.78}))
	look(Vector3(0, 1.0, 6.2), Vector3(0, 1.0, 0))


## Which body: Flyno's or a grown blob's.
func _scene_bodies() -> void:
	var x := -2.2
	for q in [["rival_flyno", "A: Flyno body"], ["rival_blob", "B: grown blob body"]]:
		dino(q[0], INDIGO, Vector3(x, 2.0, 0), -PI / 2, _him())
		dino(q[0], INDIGO, Vector3(x, -1.0, 0), -0.55, _him())
		text(q[1], Vector3(x, -1.45, 0.6), 76)
		x += 4.4
	look(Vector3(0, 1.15, 13.4), Vector3(0, 1.15, 0))


func _scene_moods() -> void:
	dino("rival_flyno", INDIGO, Vector3(-1.45, 0, 0), -0.30, _him())
	dino("rival_flyno", INDIGO, Vector3(1.45, 0, 0), -0.78, _him({"soft": true}))
	text("At the starting line", Vector3(-1.45, -0.42, 0.6), 56)
	text("Once he likes you", Vector3(1.45, -0.42, 0.6), 56)
	look(Vector3(0.22, 1.25, 7.4), Vector3(0.22, 0.82, 0))


func _scene_turn() -> void:
	spinners.append(dino("rival_flyno", INDIGO, Vector3.ZERO, 0.62, _him()))
	look(Vector3(0, 1.9, 7.4), Vector3(0, 1.0, 0))


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	var t := frame / 25.0
	for f in flappers:
		f[0].transform = f[1] * Transform3D(Basis(Vector3.BACK, sin(t * TAU * 1.0) * 0.3 * f[2]), Vector3.ZERO)
	if opts.has("spin"):
		for s in spinners:
			s.rotation.y = 0.62 + t * TAU / 5.0
		if frame > 6 and frame <= 131:
			root.get_texture().get_image().save_png("%s/spin_%03d.png" % [opts.out, frame])
		return frame > 131
	if frame == 12:
		root.get_texture().get_image().save_png("%s/%s.png" % [opts.out, opts.scene])
		return true
	return false
