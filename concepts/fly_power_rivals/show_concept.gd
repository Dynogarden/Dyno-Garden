extends SceneTree
## Concept only: photographs the Power and Fly rival ideas (make_concept.py's
## models) with the game's shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --who=briar --views=front,side --out=DIR --models=DIR/

var L: GDScript
var world: Node3D
var cam: Camera3D
var opts := {}
var models := ""

const WHO := {
	"briar": {"main": "#bd4a72", "tummy": "#fde1d8", "accent": "#f7b3c2", "size": 1.05},
	"holly": {"main": "#5f9c78", "tummy": "#f6f0d6", "accent": "#cfe6c6", "size": 0.90},
	"edelweiss": {"main": "#a9b6cd", "tummy": "#fbf4e2", "accent": "#f4f3ee", "size": 1.04},
	"dandelion": {"main": "#efb93f", "tummy": "#fff3d2", "accent": "#fff0b8", "size": 0.92},
	"holly_simple": {"main": "#5f9c78", "tummy": "#f6f0d6", "accent": "#cfe6c6", "size": 0.90},
	"bramble_berries": {"main": "#948775", "tummy": "#e0e0d1", "size": 0.95},
	"bramble_ideas": {"main": "#948775", "tummy": "#e0e0d1", "size": 0.95},
	"holly_cane": {"base": "holly", "main": "#5f9c78", "tummy": "#f6f0d6", "accent": "#cfe6c6", "size": 0.90},   # (the game's own, with candy cane horns)
	"holly_v_a": {"main": "#5f9c78", "tummy": "#f6f0d6", "accent": "#cfe6c6", "size": 0.90},   # (with a little v mouth: make_holly_mouths.py)
	"holly_v_b": {"main": "#5f9c78", "tummy": "#f6f0d6", "accent": "#cfe6c6", "size": 0.90},
	"bramble": {"base": "triceratops", "main": "#948775", "tummy": "#e0e0d1", "size": 0.95},
	"thistle": {"base": "thistle", "main": "#7779cc", "tummy": "#b4a8ea", "accent": "#c4b9f3", "dark": "#5049ab", "size": 1.0},
}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	models = opts.models
	_go.call_deferred()


func glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(path, st)
	return doc.generate_scene(st)


func gold(mi: MeshInstance3D) -> void:   # the plain gold bandana
	mi.visible = true
	mi.material_override = load("res://scripts/gear.gd").material(false)
	for q in ["main_color", "trim_color", "part_color"]:
		L.param(mi, q, Color("#e3bb52"))


func dress(mi: MeshInstance3D, w: Dictionary) -> void:
	var n := String(mi.name)
	var main := Color(w.main)
	if n.begins_with("Ink"):
		mi.material_override = L.flat(Color("#0d0a14"))
	elif n.begins_with("Eye") or n == "Frown":
		mi.material_override = L.eye()
	elif n.begins_with("Paint"):
		mi.material_override = L.scenery(1.1 if n.begins_with("Paint_Clock") else 2.0)
	elif n.begins_with("Plain"):
		mi.material_override = L.scenery(0.0)
	else:
		mi.material_override = L.skin()
		L.param(mi, "main_color", main)
		L.param(mi, "tummy_color", Color(w.dark if n.begins_with("Leg") and w.has("dark") else w.tummy))
		L.param(mi, "accent_color", Color(w.accent) if w.has("accent") else main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))


## One rival. as: which of its looks (a, b, c); pose: stand | fly | push.
func rival(who: String, at: Vector3, yaw: float, as_look := "a", pose := "stand") -> Node3D:
	var w: Dictionary = WHO[who]
	var pivot := Node3D.new()
	world.add_child(pivot)
	pivot.position = at
	pivot.rotation.y = yaw
	pivot.scale = Vector3.ONE * 1.2 * w.size
	var m := glb("res://models/%s.glb" % w.base if w.has("base") else models + who + ".glb")
	pivot.add_child(m)
	for mi in L.meshes(m):
		var n := String(mi.name)
		dress(mi, w)
		if n.begins_with("Acc_"):
			mi.visible = false
			if who == "bramble" and n == "Acc_bandana":
				gold(mi)
			continue
		if n.begins_with("Squint") or n in ["Wobble", "TailHeart"] or n.contains("Blush") or (n == "Frown" and not who.begins_with("bramble")):
			mi.visible = false
		if n.begins_with("Wing") and not n.ends_with("big" if who in ["thistle", "edelweiss", "dandelion"] else "nub"):
			mi.visible = false
		if n.ends_with("_Now") or n.ends_with("_Just"):
			mi.visible = false
		if n == "TailBall" and who == "bramble_ideas" and as_look == "a":
			mi.visible = false
		if n.contains("__"):
			mi.visible = as_look.contains(n.get_slice("__", 1).left(1))
		if who == "thistle" and n.begins_with("Eye"):
			mi.visible = false
	if (who == "briar" and as_look == "b") or who in ["bramble_berries", "bramble_ideas"]:   # (under the belt: a gold bandana, just like her little brother's)
		var t := glb("res://models/triceratops.glb")
		var b := t.find_child("Acc_bandana", true, false) as MeshInstance3D
		b.owner = null
		b.get_parent().remove_child(b)
		m.add_child(b)
		gold(b)
		t.free()
	var part := func(n: String) -> Node3D: return m.find_child(n, true, false)
	if pose == "fly":
		m.position.y = 0.55
		m.rotation.x = -0.10
		for k in [["LegFL", 0.75], ["LegFR", 0.55], ["LegBL", 0.95], ["LegBR", 0.75], ["Tail", 0.15]]:
			part.call(k[0]).rotate_object_local(Vector3.RIGHT, k[1])
		for k in [["WingL_big", -0.30], ["WingR_big", 0.30]]:
			var g: Node3D = part.call(k[0])
			if g:
				g.rotate(Vector3(0, 0, 1), k[1])
	elif pose == "push":
		m.rotation.x = 0.13
		for k in [["LegFL", -0.35], ["LegFR", 0.30], ["LegBL", 0.55], ["LegBR", 0.15], ["Tail", -0.2]]:
			part.call(k[0]).rotate_object_local(Vector3.RIGHT, k[1])
	pivot.add_child(L.contact_shadow(1.0))
	return pivot


## The big ball the Power races push.
func big_ball(at: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	mi.mesh = s
	mi.material_override = L.flat(Color("#f2c14e"), 2.4)
	mi.position = at + Vector3.UP * r
	world.add_child(mi)
	var band := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r * 0.93
	t.outer_radius = r * 1.02
	band.mesh = t
	band.material_override = L.flat(Color("#ef6f6c"), 0.0)
	band.position = mi.position
	band.rotation = Vector3(0.4, 0, 0.5)
	world.add_child(band)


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


func stage() -> void:
	if world:
		world.free()
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#e4dcf1")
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


func look(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


func _go() -> void:
	L = load("res://scripts/look.gd")
	for v in String(opts.views).split(","):
		stage()
		_view(v)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [opts.out, opts.who, v])
	quit()


func _view(v: String) -> void:
	var who: String = opts.who
	if who == "family":
		var x := -4.75
		for w in ["bramble", "briar", "holly", "thistle", "edelweiss", "dandelion"]:
			rival(w, Vector3(x, 0, 0), 0.5 - x * 0.03)
			text(w.capitalize(), Vector3(x, -0.36, 0.5), 62)
			x += {"holly": 2.15, "thistle": 2.1, "edelweiss": 2.1}.get(w, 1.62)
		look(Vector3(0.1, 1.6, 9.0), Vector3(0.1, 0.80, 0))
		return
	if who.contains("+"):   # two together, turned toward each other
		var two := who.split("+")
		rival(two[0], Vector3(-0.85, 0, 0), 0.50, v if v in ["a", "b", "c", "d", "e", "f", "bf"] else "a")
		rival(two[1], Vector3(0.85, 0, 0), -0.50)
		look(Vector3(0, 1.45, 6.6), Vector3(0, 0.92, 0))
		return
	if v == "close":
		rival(who, Vector3.ZERO, -0.42)
		look(Vector3(0, 1.35, 4.3), Vector3(0, 0.98, 0.1))
		return
	if who == "bramble_ideas":
		rival(who, Vector3.ZERO, 1.85 if v == "a" else 0.45, v)
		look(Vector3(0, 1.45, 5.4), Vector3(0, 0.95, 0.1))
		return
	var fly := who in ["edelweiss", "dandelion"]
	var mid := 1.0 if fly else 0.92
	match v:
		"front":
			rival(who, Vector3.ZERO, 0.62)
			look(Vector3(0, mid + 0.55, 6.1), Vector3(0, mid, 0))
		"face":
			rival(who, Vector3.ZERO, 0.0)
			look(Vector3(0, mid + 0.55, 5.6), Vector3(0, mid + 0.05, 0.3))
		"side":
			rival(who, Vector3.ZERO, PI / 2)
			look(Vector3(-0.22 if fly else -0.1, mid + 0.25, 7.4), Vector3(-0.22 if fly else -0.1, mid, 0))
		"back":
			rival(who, Vector3.ZERO, PI - 0.7)
			look(Vector3(-0.2 if fly else 0.0, mid + 0.8, 7.2), Vector3(-0.2 if fly else 0.0, mid, 0))
		"b", "c":
			rival(who, Vector3.ZERO, 0.45, v)
			look(Vector3(0, mid + 0.50, 5.6), Vector3(0, mid + 0.06, 0.1))
		"action":
			if fly:
				rival(who, Vector3.ZERO, 0.95, "a", "fly")
				look(Vector3(0, mid + 0.75, 7.6), Vector3(0, mid + 0.45, 0))
			else:
				rival(who, Vector3(-0.80, 0, 0), 1.15, "a", "push")
				big_ball(Vector3(0.98, 0, 0.72), 0.78)
				look(Vector3(0.22, 1.6, 8.0), Vector3(0.22, 0.85, 0))
