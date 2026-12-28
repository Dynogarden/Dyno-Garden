extends SceneTree
## Concept only: pictures of the subtle second evolutions (make_concept.py's
## models) with the game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check OUT_FOLDER views,comma [kinds] [wing stage] [colors: own]
const VIEWS := {   # turned, how high the camera is (radians), what it looks at, how far
	"front": [0.62, 0.12, 0.98, 5.6], "face": [0.0, 0.08, 0.98, 5.6], "side": [PI / 2, 0.04, 0.98, 6.0], "back": [PI - 0.7, 0.22, 0.95, 5.8],
	"feet": [0.45, 0.42, 0.25, 2.6], "frill": [0.4, 0.10, 1.38, 3.6], "game": [0.75, 0.62, 0.8, 6.2]}
const OWN := {"today": "#80a8a0", "swim": "#7eb4d8", "fly": "#b7a0dc", "run": "#93c98d", "power": "#dd9086"}
const CELL := Vector2i(760, 760)


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var kinds: Array = Array(a[3].split(",")) if a.size() > 3 else ["today", "swim", "fly", "run", "power"]
	var stage: String = a[4] if a.size() > 4 else "small"
	var L = load("res://scripts/look.gd")
	var T = load("res://scripts/tune.gd")
	var vp := SubViewport.new()
	vp.size = CELL
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#efe9f7")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("#fff4ea")
	we.environment.ambient_light_energy = 0.55
	we.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	for kind: String in kinds:
		var turn := Node3D.new()
		vp.add_child(turn)
		turn.scale = Vector3.ONE * 1.26
		var st := GLTFState.new()
		var doc := GLTFDocument.new()
		doc.append_from_file(get_script().resource_path.get_base_dir().path_join("models/%s.glb" % kind) if get_script().resource_path.is_absolute_path() and not get_script().resource_path.begins_with("res://") else ProjectSettings.globalize_path("res://") + "../concepts/trike_evolutions_subtle/models/%s.glb" % kind, st)
		var m: Node = doc.generate_scene(st)
		turn.add_child(m)
		turn.add_child(L.contact_shadow(1.0))
		var main := Color(OWN[kind] if a.size() > 5 else OWN.today)
		for mi in L.meshes(m):
			var n := String(mi.name)
			if n.begins_with("Squint") or n == "TailHeart":
				mi.visible = false
			if n.begins_with("Wing") and not n.ends_with(stage):
				mi.visible = false
			if n.begins_with("Eye"):
				mi.material_override = L.eye()
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			mi.material_override = L.skin()
			L.param(mi, "main_color", main)
			L.param(mi, "tummy_color", L.pale(main))
			L.param(mi, "wing_color", L.pale(main))
			L.fine_line(mi)
		for v: String in a[2].split(","):
			var q: Array = VIEWS[v]
			turn.rotation.y = q[0]
			var at := Vector3(0, q[2], 0)
			if v == "feet":
				at = Vector3(0.12, 0.2, 0.25)
			cam.look_at_from_position(at + Vector3(0, sin(q[1]), cos(q[1])) * q[3], at)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s%s.png" % [a[1], kind, v, "" if stage == "small" else "_" + stage])
		turn.free()
	quit()
