extends SceneTree
## Concept only: draws the goggles and sunglasses drafts (make_concept.py's
## models) on the real dinos with the game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check --scene=hero --out=DIR

const HERE := "C:/Users/Colleen/git/FunkyDinoWorld/concepts/glasses/models/"
const CREW := [["blob", "#80a8a0"], ["triceratops", "#9a86c2"], ["flyno", "#7fb6d8"], ["run_dino", "#d69a66"], ["swim_dino", "#dea3b9"]]
var R: GDScript      # racer.gd and look.gd, loaded once the game's globals are up
var L: GDScript
var world: Node3D
var cam: Camera3D
var frame := 0
var opts := {}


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


func _clear(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if c.a > 0.6 else BaseMaterial3D.CULL_BACK
	m.albedo_color = c
	return m


## wear: "goggles", "shades", "" or an accessory the game has now ("aviator_goggles:red").
func dino(species: String, color: String, wear: String, frame_c: String, strap_c: String, at: Vector3, yaw: float, pitch := 0.0) -> Node3D:
	var d = load("res://scripts/dino_data.gd").new()
	d.name = "Demo"
	d.species = species
	d.color = color
	if ":" in wear:
		d.accessories = {"face": wear}
	var r = R.new()
	world.add_child(r)
	r.setup(d)
	r._next_blink = 99.0
	r.position = at
	r.rotation = Vector3(pitch, yaw, 0)
	r.add_child(L.contact_shadow(1.0))
	if wear in ["goggles", "shades"]:
		var g := _glb(HERE + "%s_%s.glb" % [wear, species])
		for mi in L.meshes(g):
			match String(mi.name):
				"Frame": mi.material_override = L.flat(Color(frame_c), 2.6)
				"Strap": mi.material_override = L.flat(Color(strap_c), 2.6)
				"Lens": mi.material_override = _clear(Color(0.70, 0.93, 1.0, 0.045)) if wear == "goggles" else L.flat(Color("#20242f"), 0.0)
				"Glint": mi.material_override = _clear(Color(1, 1, 1, 0.75 if wear == "goggles" else 0.5))
		r._model.add_child(g)
	return r


func text(s: String, at: Vector3, size := 64) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = load("res://scripts/ui.gd").title_font()
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = Color("#17121f")
	l.outline_modulate = Color.WHITE
	l.outline_size = 18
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


## One of each, close up, the way you usually see them.
func _scene_hero() -> void:
	dino("blob", "#80a8a0", "goggles", "#f2b92f", "#d8574b", Vector3(-1.05, 0, 0), 0.5)
	dino("blob", "#dea3b9", "shades", "#17121f", "#17121f", Vector3(1.05, 0, 0), -0.5)
	look(Vector3(0, 1.55, 5.2), Vector3(0, 0.98, 0))


## Every dino (rows: goggles, shades), turned `--yaw` degrees.
func _scene_crew() -> void:
	var yaw := deg_to_rad(float(opts.get("yaw", "32")))
	var gc := [["#f2b92f", "#d8574b"], ["#f2b92f", "#4c9a72"], ["#ff8a5c", "#5c73d6"], ["#f2b92f", "#3b7be0"], ["#7fd0c0", "#d8574b"]]
	var sc := ["#17121f", "#d8574b", "#17121f", "#5c73d6", "#17121f"]
	for row in 2:
		for i in CREW.size():
			var at := Vector3(-4.6 + i * 2.3, 2.75 if row == 0 else 0.0, 0)
			if row == 0:
				dino(CREW[i][0], CREW[i][1], "goggles", gc[i][0], gc[i][1], at, yaw)
			else:
				dino(CREW[i][0], CREW[i][1], "shades", sc[i], sc[i], at, yaw)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.4
	look(Vector3(0.25, 4.3, 14.0), Vector3(0.25, 2.3, 0))


## Now (top) and the draft (bottom), from the front and three quarters.
func _scene_before() -> void:
	var now := ["aviator_goggles:red", "aviator_goggles:red", "sunglasses:black", "sunglasses:black"]
	var draft := ["goggles", "goggles", "shades", "shades"]
	for i in 4:
		var x := -3.6 + i * 2.4
		var yaw := 0.0 if i % 2 == 0 else 0.6
		dino("blob", "#80a8a0" if i < 2 else "#dea3b9", now[i], "", "", Vector3(x, 2.7, 0), yaw)
		dino("blob", "#80a8a0" if i < 2 else "#dea3b9", draft[i], "#f2b92f" if i < 2 else "#17121f", "#c9564e" if i < 2 else "#17121f", Vector3(x, 0, 0), yaw)
	text("Now", Vector3(-5.35, 3.7, 0), 90)
	text("Draft", Vector3(-5.35, 1.0, 0), 90)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.8
	look(Vector3(-0.75, 4.1, 14.0), Vector3(-0.75, 2.15, 0))


func _process(_dt: float) -> bool:
	if world == null:
		return false
	frame += 1
	if frame == 12:
		root.get_texture().get_image().save_png("%s/%s%s.png" % [opts.out, opts.scene, opts.get("tag", "")])
		return true
	return false
