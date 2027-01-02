extends SceneTree
## Concept only: poses and photographs drafts G and H (make_from_sketches.py) and G2 (make_refined.py) with the game's shaders. Never touches a save.
## godot --path godot --script <this file> --resolution 700x900 -- --check --views=neutral,walking --out=DIR
var L: GDScript
var world: Node3D
var cam: Camera3D
var opts := {}
var models := ""

## Turns (degrees: x nods / swings, y, z tilts) per part, and shape keys. "up": how far she stands off the ground.
const POSES := {
	"neutral": {"HeadJ": Vector3(3, 0, 0)},
	"curious": {"HeadJ": Vector3(4, 12, 9), "ArmR": Vector3(-14, 8, 10), "LegL": Vector3(0, 6, 2), "LegR": Vector3(-13, -12, 0), "bend": {"SleeveL": 1.0, "HandL": 1.0, "ShinR": 0.22, "WarmerR": 0.22, "ShoeR": 0.22}, "knock": {"R": 1.0, "L": 0.35}, "mouth": "Smile"},
	"walking": {"HeadJ": Vector3(2, 0, 0), "ArmL": Vector3(14, 0, 0), "ArmR": Vector3(-14, 0, 0), "LegL": Vector3(-31, 0, 0), "LegR": Vector3(31, 0, 0), "bend": {"Hair": 1.0, "ShinR": 0.14, "WarmerR": 0.14, "ShoeR": 0.14}, "turn": -74.0, "up": -0.058, "mouth": "Small"},
	"happy": {"HeadJ": Vector3(0, 0, 6), "ArmL": Vector3(0, -14, 20), "ArmR": Vector3(0, 14, -18), "LegL": Vector3(6, -48, 8), "LegR": Vector3(0, 0, 1), "bend": {"ShinL": 0.95, "WarmerL": 0.95, "ShoeL": 0.95, "Hair": 0.12}, "lean": 2.0, "mouth": "Open"},
}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	models = (get_script() as Script).resource_path.get_base_dir() + "/models/"
	_go.call_deferred()


func girl(at: Vector3, yaw: float, pose := "neutral", who := "h") -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(models + "girl_%s.glb" % who, st)
	var m := doc.generate_scene(st)
	world.add_child(m)
	m.position = at
	m.rotation.y = yaw
	var fine := {"Bow": 0.8, "Collar": 1.0, "Curl": 1.25, "Ears": 1.2, "Tail": 1.2, "HandL": 0.75, "HandR": 0.75, "Skirt": 1.1, "WarmerL": 0.9, "WarmerR": 0.9}
	for mi in L.meshes(m):
		var n := String(mi.name)
		var line := 0.0 if n.begins_with("Plain") else float(fine.get(n, 1.35))
		var mat: ShaderMaterial = L.scenery(line).duplicate()
		if line > 0.0:   # (a warm, softer ink than the dinos')
			mat.next_pass = mat.next_pass.duplicate()
			mat.next_pass.set_shader_parameter("color", Color("#3a2a27"))
			if n in ["Hair", "Curl"] or n.begins_with("Warmer") or n.begins_with("Tail"):   # (only round its shapes, not in every little dip)
				mat.next_pass.set_shader_parameter("depth_push", 0.012)
		mi.material_override = mat
		if n.begins_with("Hair") or n.begins_with("Plain") or n in ["Curl", "Horns", "Ears", "Head", "Bow", "Collar", "Tail", "Skirt", "Sweater"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p: Dictionary = POSES[pose]
	for part in ["HeadJ", "ArmL", "ArmR", "LegL", "LegR"]:
		if p.has(part):
			(m.find_child(part, true, false) as Node3D).rotation_degrees = p[part]
	for b in p.get("bend", {}):
		(m.find_child(b, true, false) as MeshInstance3D).set_blend_shape_value(0, p.bend[b])
	for b in ["ShinR", "WarmerR", "ShoeR", "ShinL", "WarmerL", "ShoeL"]:
		var mi: MeshInstance3D = m.find_child(b, true, false)
		var k := mi.find_blend_shape_by_name("Knock")
		if k >= 0:   # (only the refined draft can tuck her knees in: both feet on the ground)
			mi.set_blend_shape_value(k, p.get("knock", {}).get(b.right(1), 0.0))
			if p.has("knock"):
				mi.set_blend_shape_value(0, 0.0)
	if p.has("knock") and m.find_child("ShinR", true, false).find_blend_shape_by_name("Knock") >= 0:
		m.find_child("LegR", true, false).rotation_degrees = Vector3.ZERO
		m.find_child("LegL", true, false).rotation_degrees = Vector3.ZERO
	for one in ["Neutral", "Smile", "Small", "Open"]:
		m.find_child("Plain_Mouth" + one, true, false).visible = one == p.get("mouth", "Neutral")
	m.rotation.y += deg_to_rad(p.get("turn", 0.0))
	m.position.y += p.get("up", 0.0) * (0.7 if who.begins_with("g") else 1.0)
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
	var who: String = opts.get("who", "h")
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
			girl(Vector3.ZERO, 0.0, v, who)
			var x := 0.15 if v == "walking" else 0.0   # (room for her hair)
			cam.look_at_from_position(Vector3(x, 1.0, 4.9), Vector3(x, 0.78, 0))
		"front", "three", "side", "back":
			girl(Vector3.ZERO, {"front": 0.0, "three": 0.6, "side": PI / 2, "back": PI + 0.45}[v], "neutral", who)
			cam.look_at_from_position(Vector3(0, 1.1, 4.9), Vector3(0, 0.78, 0))
		"face":
			girl(Vector3.ZERO, 0.25, "neutral", who)
			var z := 1.24 if who == "h" else 1.11
			cam.look_at_from_position(Vector3(0, z + 0.03, 2.0 if who == "h" else 2.4), Vector3(0, z, 0))
		"dinos":
			girl(Vector3(0.15, 0, 0.45), 0.12, "happy", who)
			dino("blob", "#7fc4b0", Vector3(-1.75, 0, -0.1), 0.85)
			dino("triceratops", "#f2a65a", Vector3(1.85, 0, -0.1), -0.7)
			dino("blob", "#f6a5b8", Vector3(-0.95, 0, 1.15), 0.5, true)
			cam.look_at_from_position(Vector3(0.1, 1.7, 8.6), Vector3(0.1, 0.82, 0))
