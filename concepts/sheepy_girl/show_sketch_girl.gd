extends SceneTree
## Concept only: poses and photographs draft F (make_sketch_girl.py) with the game's shaders. Never touches a save.
## godot --path godot --script <this file> --resolution 700x900 -- --check --views=neutral,walking --out=DIR
var L: GDScript
var world: Node3D
var cam: Camera3D
var opts := {}
var models := ""

## Turns (degrees: x nods / swings, y, z tilts) per part, and shape keys. "up": how far she stands off the ground.
const POSES := {
	"neutral": {},
	"curious": {"HeadJ": Vector3(2, 14, 8), "ArmL": Vector3(0, 0, 0), "ArmR": Vector3(-20, 12, 17), "LegL": Vector3(-2, -20, 5), "LegR": Vector3(0, -16, -3), "bend": {"SleeveL": 1.0, "HandL": 1.0}, "turn": 0.0, "up": 0.004},
	"walking": {"HeadJ": Vector3(0, 0, 0), "ArmL": Vector3(16, 0, 0), "ArmR": Vector3(-16, 0, 0), "LegL": Vector3(-33, 0, 0), "LegR": Vector3(32, 0, 0), "bend": {"HairBack": 1.0, "Plain_BackLines": 1.0, "ShinR": 0.16, "WarmerR": 0.16, "ShoeR": 0.16}, "turn": -70.0, "up": -0.030},
	"happy": {"HeadJ": Vector3(-3, 0, 5), "ArmL": Vector3(0, -24, 32), "ArmR": Vector3(0, 24, -32), "LegL": Vector3(6, 6, 7), "LegR": Vector3(0, 0, 2), "bend": {"ShinL": 1.0, "WarmerL": 1.0, "ShoeL": 1.0, "HairBack": 0.15, "Plain_BackLines": 0.15}, "turn": 0.0, "lean": 3.0, "smile": true},
}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	models = (get_script() as Script).resource_path.get_base_dir() + "/models/"
	_go.call_deferred()


func girl(at: Vector3, yaw: float, pose := "neutral", who := "f") -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(models + "girl_%s.glb" % who, st)
	var m := doc.generate_scene(st)
	world.add_child(m)
	m.position = at
	m.rotation.y = yaw
	var fine := {"Bow": 1.0, "Collar": 1.6, "Shoes": 1.7, "Curl": 1.7, "Ears": 1.7, "Tail": 1.7, "HandL": 0.9, "HandR": 0.9, "HairBack": 1.2}
	for mi in L.meshes(m):
		var n := String(mi.name)
		mi.material_override = L.scenery(0.0 if n.begins_with("Plain") else float(fine.get(n, 1.5 if n.begins_with("Shoe") or n.begins_with("Warmer") or n.begins_with("Sleeve") else 2.0)))
		if n.begins_with("Hair") or n.begins_with("Plain") or n in ["Curl", "Horns", "Ears", "Head", "Bow", "Collar", "Skirt", "Tail"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if who == "f":
		var p: Dictionary = POSES[pose]
		for part in ["HeadJ", "ArmL", "ArmR", "LegL", "LegR"]:
			if p.has(part):
				var q: Vector3 = p[part]
				(m.find_child(part, true, false) as Node3D).rotation_degrees = q
		for b in p.get("bend", {}):
			(m.find_child(b, true, false) as MeshInstance3D).set_blend_shape_value(0, p.bend[b])
		m.find_child("Plain_Mouth", true, false).visible = not p.get("smile", false)
		m.find_child("Plain_MouthOpen", true, false).visible = p.get("smile", false)
		m.rotation.y += deg_to_rad(p.get("turn", 0.0))
		m.position.y += p.get("up", 0.0)
		m.rotation.z = deg_to_rad(p.get("lean", 0.0))
	var sh: Node3D = L.contact_shadow(0.40)
	world.add_child(sh)
	sh.position = Vector3(at.x, sh.position.y, at.z)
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
	e.background_color = Color("#efe9df")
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
	var who: String = opts.get("who", "f")
	for v in String(opts.views).split(","):
		stage()
		_view(v, who)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [opts.out, who, v])
	quit()


func _view(v: String, who: String) -> void:
	match v:
		"neutral", "curious", "walking", "happy":
			girl(Vector3.ZERO, 0.0, v)
			var x := 0.16 if v == "walking" else 0.0   # (room for her hair)
			cam.look_at_from_position(Vector3(x, 1.0, 4.6), Vector3(x, 0.75, 0))
		"front", "three", "side", "back":
			girl(Vector3.ZERO, {"front": 0.0, "three": 0.6, "side": PI / 2, "back": PI + 0.45}[v], "neutral", who)
			cam.look_at_from_position(Vector3(0, 1.1, 4.6), Vector3(0, 0.75, 0))
		"face":
			girl(Vector3.ZERO, 0.25, "neutral", who)
			cam.look_at_from_position(Vector3(0, 1.06 if who == "f" else 0.97, 2.9), Vector3(0, 1.03 if who == "f" else 0.94, 0))
		"dinos":
			girl(Vector3(0.15, 0, 0.45), 0.12, "happy")
			dino("blob", "#7fc4b0", Vector3(-1.75, 0, -0.1), 0.85)
			dino("triceratops", "#f2a65a", Vector3(1.85, 0, -0.1), -0.7)
			dino("blob", "#f6a5b8", Vector3(-0.95, 0, 1.15), 0.5, true)
			cam.look_at_from_position(Vector3(0.1, 1.7, 8.6), Vector3(0.1, 0.82, 0))
