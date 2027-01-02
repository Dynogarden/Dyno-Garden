extends SceneTree
## Concept only: photographs the sheepy girl drafts (make_sheepy.py's models) with the game's shaders. Never touches a save.
## godot --path godot --script <this file> --resolution 700x900 -- --check --who=a --views=front,side --out=DIR
var L: GDScript
var world: Node3D
var cam: Camera3D
var opts := {}
var models := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	models = (get_script() as Script).resource_path.get_base_dir() + "/models/"
	_go.call_deferred()


func girl(who: String, at: Vector3, yaw: float) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(models + "girl_%s.glb" % who, st)
	var m := doc.generate_scene(st)
	world.add_child(m)
	m.position = at
	m.rotation.y = yaw
	var wool := m.find_child("HairWool", true, false)
	if wool:   # one ink line round the whole cloud
		L.dress_plant(wool, 2.2)
	for mi in L.meshes(m):
		if String(mi.name) in ["HairWool", "InkLine"]:
			continue
		var n := String(mi.name)
		mi.material_override = L.scenery(0.0 if n.begins_with("Plain") else (1.7 if n in ["Bow", "Collar", "Shoes", "Curl", "Ears", "Hands"] else 2.2))
	for mi in L.meshes(m):   # (no shadow of her hair across her face)
		if String(mi.name).begins_with("Hair") or String(mi.name) in ["Curl", "Horns", "Ears", "Head", "Plain_Face", "Plain_Shine", "Bow", "Skirt", "Collar"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(L.contact_shadow(0.42))
	return m


func dino(sp: String, hex: String, at: Vector3, yaw: float, baby := false) -> void:
	var d = load("res://scripts/dino_data.gd").hatch(sp, hex, "Pip")
	d.baby = baby
	d.grow = 0.1 if baby else 1.0
	d.face = {}
	var who = load("res://scripts/racer.gd").new()
	world.add_child(who)
	who.setup(d)
	who._next_blink = 99.0
	who.position = at
	who.rotation.y = yaw
	who.add_child(L.contact_shadow(0.8 * d.size()))


func stage() -> void:
	if world:
		world.free()
	world = Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#dfe6d6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff4ea")
	e.ambient_light_energy = 0.42
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	we.environment = e
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.82
	sun.shadow_enabled = true
	world.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 24.0
	world.add_child(cam)
	cam.make_current()


func _go() -> void:
	L = load("res://scripts/look.gd")
	for v in String(opts.views).split(","):
		stage()
		_view(v, opts.who)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [opts.out, opts.who, v])
	quit()


func _view(v: String, who: String) -> void:
	var h: float = {"a": 1.86, "d": 1.62, "e": 1.58}.get(who, 1.62)
	match v:
		"front", "three", "side", "back":
			girl(who, Vector3.ZERO, {"front": 0.0, "three": 0.6, "side": PI / 2, "back": PI + 0.45}[v])
			cam.look_at_from_position(Vector3(0, h * 0.5 + 0.45, h * 2.95), Vector3(0, h * 0.5, 0))
		"face":
			girl(who, Vector3.ZERO, 0.28)
			var fy: float = {"d": 1.04, "e": 0.94}.get(who, h * 0.76)
			cam.look_at_from_position(Vector3(0, fy + 0.03, 2.9 if who in ["d", "e"] else 2.5), Vector3(0, fy, 0))
		"all":   # the three of them together
			for i in 3:
				girl("abc"[i], Vector3(-1.15 + 1.15 * i, 0, 0), 0.12)
			cam.look_at_from_position(Vector3(0, 1.25, 6.4), Vector3(0, 0.96, 0))
		"dinos":   # beside the dinos, for size
			girl(who, Vector3(0.15, 0, 0.45), 0.12)
			dino("blob", "#7fc4b0", Vector3(-1.75, 0, -0.1), 0.85)
			dino("triceratops", "#f2a65a", Vector3(1.75, 0, -0.1), -0.7)
			dino("blob", "#f6a5b8", Vector3(-0.95, 0, 1.15), 0.5, true)
			cam.look_at_from_position(Vector3(0.1, 1.7, 8.6), Vector3(0.1, 0.82, 0))
