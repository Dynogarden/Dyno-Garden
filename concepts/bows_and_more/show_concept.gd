extends SceneTree
## Concept only: the bows and other ideas (make_concept.py's models) on the game's own dinos, with the game's own shaders. Never touches a save.
## godot --path godot --script ../concepts/bows_and_more/show_concept.gd -- --check OUT_FOLDER "name|species=blob|wear=bow+bowtie|color=#…|accent=90|views=front+side;…"
const VIEWS := {   # turned, how high the camera is (radians), what height it looks at, how far
	"far_back": [2.3, 0.18, 1.02, 8.2], "far_side": [1.80, 0.16, 1.04, 7.9],
	"main": [0.62, 0.12, 1.12, 6.5], "main_back": [2.35, 0.24, 1.04, 6.6], "main_side": [1.80, 0.16, 1.06, 7.0], "tall": [0.75, 0.10, 1.52, 7.6], "tall_back": [2.3, 0.14, 1.52, 7.6],
	"front": [0.62, 0.12, 0.98, 6.9], "front_up": [0.62, 0.12, 1.30, 8.4], "head": [0.55, 0.14, 1.42, 4.3], "neck": [0.42, 0.06, 1.02, 4.1], "face": [0.0, 0.10, 1.10, 6.4],
	"side": [1.42, 0.06, 0.98, 7.2], "back": [2.35, 0.30, 0.98, 7.0], "back_up": [2.2, 0.14, 1.35, 8.6], "game": [0.75, 0.62, 0.9, 7.6], "rear": [2.7, 0.35, 0.95, 6.6]}


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var G = root.get_node("Game")
	var L = load("res://scripts/look.gd")
	var T = load("res://scripts/tune.gd")
	var code := FileAccess.get_file_as_string("res://shaders/toon_gear.gdshaderinc").replace("ALBEDO = c;", "c = pow(mask.rgb, vec3(2.2)); ALBEDO = c;")
	var toon := Shader.new()
	toon.code = "shader_type spatial;\nrender_mode cull_back;\n" + code
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 900)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	var e := we.environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#efe9f7")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff4ea")
	e.ambient_light_energy = 0.55
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 28.0
	vp.add_child(cam)
	var things := {}
	for one: String in a[2].split(";", false):
		var o := {}
		for q in one.split("|"):
			o[q.get_slice("=", 0)] = q.substr(q.find("=") + 1)
		var d = load("res://scripts/dino_data.gd").new()
		d.species = o.species
		d.baby = false
		d.grow = 1.0
		d.id = "abc"
		d.age_min = 2.0 * G.year_min
		for s in T.STATS:
			d.grades[s] = "C"; d.exp[s] = 0; d.levels[s] = 0; d.stats[s] = 0
		d.stats.fly = int(o.get("fly", 30))
		d.color = o.get("color", "#80a8a0")
		d.accent = int(o.get("accent", 90))
		var turn := Node3D.new()
		vp.add_child(turn)
		turn.scale = Vector3.ONE * 1.12
		var r = load("res://scripts/racer.gd").new()
		turn.add_child(r)
		r.setup(d)
		r._next_blink = 99.0
		turn.add_child(L.contact_shadow(1.0))
		if not things.has(o.species):
			var st := GLTFState.new()
			var doc := GLTFDocument.new()
			doc.append_from_file(ProjectSettings.globalize_path("res://") + "../concepts/bows_and_more/models/%s.glb" % o.species, st)
			things[o.species] = doc.generate_scene(st)
		var all: Node = things[o.species].duplicate()
		r._model.add_child(all)
		for m: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
			m.visible = String(m.name).trim_suffix("_line") in o.get("wear", "").split("+")
			var mat := ShaderMaterial.new()
			mat.shader = toon
			if not String(m.name).ends_with("_line"):
				mat.next_pass = L.outline(2.6).duplicate()
				mat.next_pass.set_shader_parameter("push_widths", T.INK.GEAR_BEHIND)
				mat.next_pass.set_shader_parameter("most", T.INK.GEAR)
			m.material_override = mat
		for v: String in o.get("views", "front").split("+"):
			var q: Array = VIEWS[v]
			turn.rotation.y = q[0]
			var at := Vector3(0, q[2] + float(o.get("up", 0.0)), 0)
			cam.look_at_from_position(at + Vector3(0, sin(q[1]), cos(q[1])) * q[3], at)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [a[1], one.get_slice("|", 0), v])
		turn.free()
	for n in things.values():
		n.free()
	quit()
