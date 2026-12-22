extends SceneTree
## Concept only: draws the dragonfruit ideas (make_concept.py's models) on
## the real dinos with the game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --scene=hero --out=DIR [--spin]

const HERE := "C:/Users/Colleen/git/FunkyDinoWorld/concepts/dragonfruit/models/"
var R: GDScript      # racer.gd and look.gd, loaded once the game's globals are up
var L: GDScript
var world: Node3D
var cam: Camera3D
var frame := 0
var opts := {}
var spinners: Array[Node3D] = []
var wings := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	call_deferred("_build")


func _glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(path, st)
	return doc.generate_scene(st)


func _dress(n: Node3D, main: Color, line := 2.6) -> void:
	for mi in L.meshes(n):
		if mi.name.begins_with("Main"):
			mi.material_override = L.skin()
			L.param(mi, "main_color", main)
		else:
			mi.material_override = L.scenery(0.0 if mi.name.begins_with("Plain") else (1.4 if mi.name.begins_with("Whisker") else line))


func fruit(id: String, at: Vector3, size := 1.0, yaw := 0.0) -> Node3D:
	var f := _glb(HERE + "fruit_%s.glb" % id)
	_dress(f, Color.WHITE)
	f.scale = Vector3.ONE * size
	f.position = at
	f.rotation.y = yaw
	world.add_child(f)
	var sh: Node3D = L.contact_shadow(0.42 * size)
	sh.position = Vector3(at.x, 0.005, at.z)
	world.add_child(sh)
	return f


## grow: horns, spines, wings, tail (0 to 1 each).
func dino(species: String, color: String, tummy: String, look: String, at: Vector3, yaw: float, grow := [1.0, 1.0, 1.0, 1.0], baby := false) -> Node3D:
	var d = load("res://scripts/dino_data.gd").new()
	d.name = "Demo"
	d.species = species
	d.color = color
	d.tummy = tummy
	if baby:
		d.baby = true
	var r = R.new()
	world.add_child(r)
	r.setup(d)
	r.position = at
	r.rotation.y = yaw
	var sh: Node3D = L.contact_shadow(1.0)
	r.add_child(sh)
	if look != "":
		var p := _glb(HERE + "dragon_%s_%s.glb" % [look, species])
		_dress(p, Color(color))
		r._model.add_child(p)
		if grow[2] > 0.0:
			for w in r._wings:
				r._parts[w].visible = false
		if species == "triceratops":
			for h in ["HornL", "HornR"]:
				r._parts[h].visible = grow[0] <= 0.0
		for n in p.find_children("*", "Node3D", true, false):
			var nm := String(n.name)
			var k := 1.0
			if nm.begins_with("Horn") or nm.begins_with("Whisker"):
				k = grow[0]
			elif nm.begins_with("Spines") or nm.begins_with("Fin") or nm.begins_with("Mane") or nm.begins_with("Crystals") or nm.begins_with("TailSpines"):
				k = grow[1]
				if k < 1.0 and k > 0.0:
					k = 1.0
			elif nm.begins_with("DWing"):
				k = grow[2]
			elif nm.begins_with("TailTip"):
				k = grow[3]
			if k <= 0.0:
				n.visible = false
			elif k != 1.0:
				n.scale *= k
			if nm.begins_with("DWing") and k > 0.0:
				wings.append([n, n.transform, nm.ends_with("R")])
		# The new tail tip rides on the tail, in the ball's place.
		var tail: Node3D = r._parts.get("Tail")
		if grow[3] > 0.0 and tail:
			r._parts.TailBall.visible = false
			r._parts.erase("TailBall")
		for n in p.find_children("*", "Node3D", true, false):
			if String(n.name).begins_with("Tail") and tail:
				n.reparent(tail)
	return r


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
	R = load("res://scripts/racer.gd")
	L = load("res://scripts/look.gd")
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(opts.get("bg", "#f6ead9"))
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
	call("_scene_" + String(opts.get("scene", "hero")))


func look(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


func _scene_hero() -> void:
	spinners.append(dino("blob", "#80a8a0", "", "pitaya", Vector3.ZERO, 0.62))
	if not opts.has("spin"):
		fruit("pitaya", Vector3(1.75, 0.40, 0.55), 1.05, 0.3)
		fruit("pitaya_half", Vector3(-1.75, 0.38, 0.65), 1.0, 0.25)
	look(Vector3(0, 1.9, 6.4), Vector3(0, 0.86, 0))


func _scene_back() -> void:
	dino("blob", "#80a8a0", "", "pitaya", Vector3(-1.5, 0, 0), PI * 0.5 + 0.35)
	dino("blob", "#80a8a0", "", "pitaya", Vector3(1.5, 0, 0), PI + 0.5)
	look(Vector3(0, 2.6, 6.6), Vector3(0, 0.8, 0))


func _scene_looks() -> void:
	var x := -3.1
	for q in [["pitaya", "#80a8a0", "Pitaya dragon"], ["golden", "#d2705f", "Golden dragon"], ["moon", "#7797c9", "Moon dragon"]]:
		dino("blob", q[1], "", q[0], Vector3(x, 0, 0), 0.62)
		fruit(q[0], Vector3(x - 0.95, 0.30, 1.15), 0.75, 0.3)
		fruit(q[0] + "_half", Vector3(x + 0.95, 0.29, 1.2), 0.72, 0.15)
		text(q[2], Vector3(x, 2.35, 0), 80)
		x += 3.1
	look(Vector3(0, 2.6, 11.2), Vector3(0, 1.0, 0))


func _scene_turn() -> void:   # (with --spin)
	var x := -2.7
	for q in [["pitaya", "#80a8a0"], ["golden", "#d2705f"], ["moon", "#7797c9"]]:
		spinners.append(dino("blob", q[1], "", q[0], Vector3(x, 0, 0), 0.62))
		x += 2.7
	look(Vector3(0, 2.7, 9.4), Vector3(0, 0.85, 0))


func _scene_family() -> void:
	var x := -4.4
	for q in [["blob", "#80a8a0"], ["triceratops", "#9a86c2"], ["flyno", "#7fb6d8"], ["run_dino", "#8fbf7f"], ["swim_dino", "#e0a070"]]:
		dino(q[0], q[1], "", "pitaya", Vector3(x, 0, 0), 0.62)
		x += 2.2
	look(Vector3(0, 2.6, 11.4), Vector3(0, 0.95, 0))


func _scene_grow() -> void:
	var x := -3.6
	for q in [["1: horn buds", [0.45, 0.0, 0.0, 0.0]], ["3: spines, fruity tail", [0.75, 1.0, 0.0, 1.0]], ["6: little wings", [0.9, 1.0, 0.55, 1.0]], ["10: full dragon!", [1.0, 1.0, 1.0, 1.0]]]:
		dino("blob", "#dea3b9", "", "pitaya", Vector3(x, 0, 0), 0.62, q[1])
		text(q[0], Vector3(x, 2.3, 0), 60)
		x += 2.4
	look(Vector3(0, 2.5, 10.6), Vector3(0, 1.0, 0))


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	var t := frame / 25.0
	for w in wings:
		if is_instance_valid(w[0]):
			var f := sin(t * TAU * 0.8) * 0.16 if opts.has("spin") else 0.0
			w[0].transform = w[1] * Transform3D(Basis(Vector3.BACK, f if w[2] else -f), Vector3.ZERO)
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
