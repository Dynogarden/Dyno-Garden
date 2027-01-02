extends SceneTree
## Concept only: poses and photographs make_dream.py's sheepy girl. Never touches a save.
## godot --path godot --script <this file> --resolution 900x1000 -- --check --views=dream,front --out=DIR
## "ink_…" views wear the game's own look (flat shade and ink lines) instead of soft clay.
## "con_…" views show girl_console.glb, made the way the dinos are: simple shapes, their shading and their ink line.
## --garden=OUT.png (with --shot=none --wait=9999 --hour=12): she stands in the real garden with its dinos (a test run, its own save).
var L: GDScript
var world: Node3D
var cam: Camera3D
var opts := {}
var here := ""
var clay := ShaderMaterial.new()
var console := false
var t := 0.0
var left := -1

const LEGS := ["Shin", "Warmer", "Shoe"]
## With a baby dino ("pet": where, turned how (degrees), awake or napping). "arms": how each is bent; "bow": all of her above the
## hips bends over by this much; "down": how far she's crouched.
const HOLDS := {
	"reach": {"HeadJ": Vector3(-12, 0, 0), "LegL": Vector3(-36, 0, 4), "LegR": Vector3(-36, 0, -4), "bend": {"L": 0.46, "R": 0.46}, "down": 0.035, "bow": 34.0, "arms": {"L": {"Reach": 1.0}, "R": {"Reach": 1.0}}, "turn": -58.0, "mouth": "Open",
		"pet": [Vector3(0, 0, 0.66), Vector3(0, 180, 0), "stand", -0.35]},
	"cuddle": {"HeadJ": Vector3(8, 0, -13), "arms": {"L": {"Under": 1.0}, "R": {"Under": 0.85, "Round": 0.15}}, "shut": true, "mouth": "Smile", "lean": 1.5,
		"pet": [Vector3(-0.02, 0.575, 0.205), Vector3(-52, 38, 0), "stand", 0.40]},
	"rock": {"HeadJ": Vector3(17, 0, -6), "arms": {"L": {"Under": 1.0}, "R": {"Under": 1.0}}, "mouth": "Smile", "lean": 3.5,
		"pet": [Vector3(-0.01, 0.600, 0.222), Vector3(4, 76, 0), "nap", 0.0]},
}
## Turns (degrees) per part; keys: shape keys by part; "turn", "up", "lean": all of her.
const POSES := {
	"neutral": {},
	"dream": {"HeadJ": Vector3(1, 0, 8), "ArmL": Vector3(-4, 0, 3), "ArmR": Vector3(-4, 0, -3), "LegR": Vector3(0, 0, 0), "knock": {"L": 1.0, "R": 0.12}, "look": 1.0, "turn": 7.0, "lean": -1.0},
	"walking": {"HeadJ": Vector3(2, 0, 0), "ArmL": Vector3(16, 0, 0), "ArmR": Vector3(-16, 0, 0), "LegL": Vector3(-27, 0, 0), "LegR": Vector3(25, 0, 0), "bend": {"R": 0.22}, "stream": 1.0, "turn": -62.0, "up": 0.0, "mouth": "Smile"},
	"happy": {"HeadJ": Vector3(-3, 0, -6), "ArmL": Vector3(0, 0, 17), "ArmR": Vector3(0, 0, -17), "LegL": Vector3(-4, 0, 3), "bend": {"L": 0.85}, "stream": 0.25, "lean": 2.0, "mouth": "Open"},
}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else true
	here = (get_script() as Script).resource_path.get_base_dir()
	if opts.has("garden"):
		change_scene_to_file("res://scenes/garden.tscn")
	else:
		_go.call_deferred()


func key(m: Node, part: String, name: String, to: float) -> void:
	var mi: MeshInstance3D = m.find_child(part, true, false)
	var k := mi.find_blend_shape_by_name(name) if mi else -1
	if k >= 0:
		mi.set_blend_shape_value(k, to)


func girl(at: Vector3, yaw: float, pose := "neutral", ink := false) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(here + ("/models/girl_console.glb" if console else "/models/girl_dream.glb"), st)
	var m := doc.generate_scene(st)
	world.add_child(m)
	var p: Dictionary = POSES.get(pose, HOLDS.get(pose, {}))
	m.position = at + Vector3(0, p.get("up", 0.0) - p.get("down", 0.0), 0)
	m.rotation = Vector3(0, yaw + deg_to_rad(p.get("turn", 0.0)), deg_to_rad(p.get("lean", 0.0)))
	for mi in L.meshes(m):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = clay
		if ink:
			var line := 0.0 if String(mi.name).begins_with("Plain") else 0.95
			var mat: ShaderMaterial = L.scenery(line).duplicate()
			if line > 0.0:
				mat.next_pass = mat.next_pass.duplicate()
				mat.next_pass.set_shader_parameter("color", Color("#4a302a"))
				mat.next_pass.set_shader_parameter("depth_push", 0.010)
			mi.material_override = mat
		if console:
			mi.material_override = like_a_dino(mi)
	for part in ["HeadJ", "ArmL", "ArmR", "LegL", "LegR"]:
		if p.has(part):
			(m.find_child(part, true, false) as Node3D).rotation_degrees = p[part]
	for side in ["L", "R"]:
		for part in LEGS:
			key(m, part + side, "Knock", p.get("knock", {}).get(side, 0.0))
			key(m, part + side, "Bend", p.get("bend", {}).get(side, 0.0))
		for how in p.get("arms", {}).get(side, {}):
			for part in ["Sleeve", "Hand"]:
				key(m, part + side, how, p.arms[side][how])
	if p.has("bow"):   # from the hips up
		var hip := Vector3(0, 0.40 * 1.18, 0)
		for part in ["Torso", "HeadJ", "ArmL", "ArmR"]:
			var n: Node3D = m.find_child(part, true, false)
			n.transform = Transform3D(Basis.IDENTITY, hip) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(p.bow)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hip) * n.transform
	if p.has("pet"):
		var who := dino("blob", "#8fc7ea", Vector3.ZERO, 0.0, true)
		var pet: Node3D = who.get_parent()
		pet.reparent(m, false)
		pet.position = p.pet[0] + Vector3(0, p.get("down", 0.0), 0)
		pet.rotation_degrees = p.pet[1]
		pet.scale = Vector3.ONE * float(opts.get("pets", "0.6")) * float(opts.get("newborn", "0.7"))   # (small enough to carry: a newborn)
		who.mode = p.pet[2]
		who.peer = p.pet[3]
		who._zzz.text = ""
		if p.pet[0].y > 0.1:
			who.get_child(-1).free()   # (no shadow on the grass from up there)
	var shut: bool = p.get("shut", false)
	m.find_child("Plain_Shut", true, false).visible = shut
	for one in ["Plain_Whites", "Plain_Irises", "Plain_Lids"]:
		m.find_child(one, true, false).visible = not shut
	key(m, "Hair", "Stream", p.get("stream", 0.0))
	key(m, "Plain_Irises", "Look", p.get("look", 0.0))
	for one in ["Neutral", "Smile", "Small", "Open"]:
		m.find_child("Plain_Mouth" + one, true, false).visible = one == p.get("mouth", "Smile" if console else "Neutral")
	shadow(at, 0.62 if not ink else 0.42)
	return m


## The dinos' flat shade with its one soft edge, and their black line: as bold round her, a little finer on small parts.
func like_a_dino(mi: MeshInstance3D) -> ShaderMaterial:
	var n := String(mi.name)
	var mat: ShaderMaterial = L.scenery(0.0).duplicate()
	mat.set_shader_parameter("shadow_strength", 0.10 if n == "Head" else 0.24)
	if n.begins_with("Plain"):
		mat.set_shader_parameter("shadow_strength", 0.06)
		return mat
	# The bold line only goes round the outside of her (it sits well behind), never across her face: that
	# looked like cross eyebrows. Where things on her overlap there's a fine warm one, like the dinos' legs have.
	var line: ShaderMaterial = L.outline(3.2).duplicate()
	var small := n.begins_with("Bow") or n.begins_with("Collar") or n.begins_with("Hand") or n.begins_with("Neck")
	line.set_shader_parameter("most", float(opts.get("most", "0.030")))
	line.set_shader_parameter("depth_push", float(opts.get("push", "0.09")) * (2.5 if small else 1.0))
	var fine: ShaderMaterial = L.outline(3.2).duplicate()
	fine.set_shader_parameter("most", float(opts.get("fine", "0.0055")))
	fine.set_shader_parameter("depth_push", 0.014 if n == "Horns" else 0.006)
	fine.set_shader_parameter("color", Color("#5b352b"))
	line.next_pass = fine
	mat.next_pass = line
	return mat


func shadow(at: Vector3, r: float) -> void:   # a big soft warm pool of shade under her
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(r * 2, r * 1.7)
	q.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.42, 0.26, 0.21, 0.55), Color(0.45, 0.29, 0.24, 0.34), Color(0.5, 0.34, 0.28, 0.10), Color(0.5, 0.34, 0.28, 0.0)])
	gt.gradient = g
	sm.albedo_texture = gt
	q.material_override = sm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(q)
	q.position = Vector3(at.x, 0.002, at.z - 0.02)


func dino(sp: String, hex: String, at: Vector3, yaw: float, baby := false) -> Node3D:
	var d = load("res://scripts/dino_data.gd").hatch(sp, hex, "Pip")
	d.baby = baby
	d.grow = 0.1 if baby else 1.0
	d.face = {}
	var who = load("res://scripts/racer.gd").new()
	var pet := Node3D.new()   # (the dinos are pets here: a bit smaller beside her, --pets=1 for the game's size)
	pet.scale = Vector3.ONE * float(opts.get("pets", "0.6"))
	pet.position = at
	world.add_child(pet)
	pet.add_child(who)
	who.setup(d)
	who._next_blink = 99.0
	who.rotation.y = yaw
	who.add_child(L.contact_shadow(0.8 * d.size()))
	return who


func stage(ink: bool) -> void:
	if world:
		world.free()
	world = Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#efe2d6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff4ea") if ink else Color("#fff1e6")
	e.ambient_light_energy = 0.42 if ink else 0.34
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	we.environment = e
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0) if ink else Vector3(-42, -24, 0)
	sun.light_energy = 0.72 if ink else 0.62
	sun.shadow_enabled = ink
	world.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 20.0
	world.add_child(cam)
	cam.make_current()


func _go() -> void:
	L = load("res://scripts/look.gd")
	root.msaa_3d = Viewport.MSAA_8X
	clay.shader = Shader.new()
	clay.shader.code = FileAccess.get_file_as_string(here + "/clay.gdshader")
	for v in String(opts.views).split(","):
		console = v.begins_with("con_")
		var ink := console or v.begins_with("ink_") or v == "dinos"
		stage(ink)
		_view(v.trim_prefix("ink_").trim_prefix("con_"), ink)
		for i in 10:
			await process_frame
		if v.ends_with("rockloop"):   # swaying from side to side, her head following a little late
			var m: Node3D = world.find_child("Girl*", true, false)
			var head: Node3D = m.find_child("HeadJ", true, false)
			var was := [m.rotation, head.rotation]
			for f in 30:
				var a := TAU * f / 30.0
				m.rotation = was[0] + Vector3(0, 0.05 * sin(a), 0.062 * sin(a))
				head.rotation = was[1] + Vector3(0.02 * cos(a * 2.0), 0, -0.055 * sin(a - 0.5))
				for i in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/rock_%02d.png" % [opts.out, f])
			continue
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [opts.out, v])
	quit()


func _view(v: String, ink: bool) -> void:
	match v:
		"reach", "cuddle", "rock", "rockloop", "cuddleside", "rockside", "cuddleclose":
			var close := v == "cuddleclose"
			girl(Vector3.ZERO, -0.9 if v.ends_with("side") else 0.0, v.trim_suffix("side").trim_suffix("close").trim_suffix("loop"), ink)
			var x := -0.24 if v == "reach" else 0.0   # (room for the baby)
			cam.look_at_from_position(Vector3(x, 1.0 if close else 0.95, 3.0 if close else 5.0), Vector3(x, 1.0 if close else 0.755, 0))
		"dream", "walking", "happy":
			girl(Vector3.ZERO, 0.0, v, ink)
			var x := 0.13 if v == "walking" else 0.0   # (room for her hair)
			cam.look_at_from_position(Vector3(x, 0.95, 5.0), Vector3(x, 0.755, 0))
		"front", "three", "side", "back", "left":
			girl(Vector3.ZERO, {"front": 0.0, "three": 0.65, "side": -PI / 2, "back": PI, "left": PI + 0.6}[v], "neutral", ink)
			cam.look_at_from_position(Vector3(0, 0.95, 5.0), Vector3(0, 0.755, 0))
		"face":
			girl(Vector3.ZERO, 0.0, "dream", ink)
			cam.look_at_from_position(Vector3(0, 1.10, 2.6), Vector3(0, 1.10, 0))
		"dinos", "claydinos":
			girl(Vector3(0.15, 0, 0.45), 0.0, "dream", ink)
			dino("blob", "#7fc4b0", Vector3(-1.35, 0, -0.1), 0.85)
			dino("triceratops", "#f2a65a", Vector3(1.45, 0, -0.1), -0.7)
			dino("blob", "#f6a5b8", Vector3(-0.72, 0, 1.0), 0.5, true)
			cam.look_at_from_position(Vector3(0.1, 1.7, 10.2), Vector3(0.1, 0.82, 0))


## In the real garden: two grown dinos and a baby gathered round her. She's made bigger instead of them smaller (--pets).
func _process(d: float) -> bool:
	t += d
	var g := current_scene
	if not opts.has("garden") or g == null or not g.is_node_ready() or g.dinos.size() < 2:
		return false
	var at := Vector3(float(opts.get("x", "-3.0")), 0, float(opts.get("z", "2.5")))
	if world == null and t > 2.0:
		L = load("res://scripts/look.gd")
		world = Node3D.new()
		g.add_child(world)
		console = true
		var m := girl(Vector3.ZERO, 0.25, String(opts.get("pose", "dream")), true)
		world.scale = Vector3.ONE / float(opts.get("pets", "0.6"))
		world.position = at
		m.get_parent().get_child(-1).free()   # (the garden has its own kind of shadow)
		var sh: Node3D = L.contact_shadow(0.62)
		world.add_child(sh)
		for i in g.dinos.size():
			var who = g.dinos[i]
			who.cancel()
			who._next_think = 1e9
			who.position = at + [Vector3(-2.3, 0, 0.3), Vector3(2.3, 0, 0.2), Vector3(1.3, 0, 1.9)][i % 3]
			who._face_toward(at + Vector3(0, 0, 1.6))   # (looking up at her, half our way)
	if t > 4.0:
		g.hud.visible = false
		g.set_process(false)
		for who in g.dinos:
			who._ring.visible = false
		g.camera.v_offset = 0.0
		g.camera.h_offset = 0.0
		g.camera.fov = 30.0
		g.camera.look_at_from_position(at + Vector3(0.8, 2.6, float(opts.get("far", "9.5"))), at + Vector3(0, 1.05, 0))
		left = 6 if left < 0 else left - 1
		if left == 0:
			root.get_texture().get_image().save_png(opts.garden)
			quit()
	return false
