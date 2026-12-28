extends SceneTree
## Concept only: pictures of the swim dino's second evolutions (make_concept.py's
## models) with the game's own shaders. Never touches a save.
## godot --path godot --script <this file> -- --check OUT_FOLDER views,comma [kinds] [wing stage] [colors: own, same or shadow (plain dark shapes)]
const VIEWS := {   # turned, how high the camera is (radians), what it looks at, how far
	"front": [0.70, 0.14, 0.86, 7.6], "face": [0.0, 0.10, 0.86, 7.6], "side": [PI / 2, 0.05, 0.86, 8.4], "back": [PI - 0.75, 0.30, 0.80, 7.8],
	"top": [PI - 0.5, 0.95, 0.60, 8.2], "game": [0.75, 0.62, 0.74, 8.2], "act": [1.0, 0.18, 0.90, 8.4]}
# What each does in its action picture: how high, tipped, and how each leg swings.
const ACTS := {   # (legs: how far each fin beats down (+) or up, and sweeps back)
	"swim": {"up": -0.30, "tip": -0.10, "legs": {"LegFL": [0.1, 0.35], "LegFR": [-0.25, -0.2], "LegBL": [-0.2, 0.1], "LegBR": [0.1, 0.3]}},
	"fly": {"up": 0.62, "tip": -0.10, "roll": 0.22, "high": 0.62, "yaw": 2.25, "legs": {"LegFL": [-0.34, -0.15], "LegFR": [-0.34, -0.15], "LegBL": [-0.26, 0.0], "LegBR": [-0.26, 0.0]}},
	"run": {"up": 0.46, "tip": -0.30, "legs": {"LegFL": [0.1, 0.55], "LegFR": [0.1, 0.55], "LegBL": [0.0, 0.4], "LegBR": [0.0, 0.4]}},
	"power": {"up": 0.03, "tip": 0.13, "legs": {"LegFL": [0.0, -0.45], "LegFR": [0.0, 0.40], "LegBL": [0.0, 0.45], "LegBR": [0.0, -0.20]}},
	"today": {"up": 0.0, "tip": 0.0, "legs": {}},
}
const OWN := {"today": "#80a8a0", "swim": "#7eb4d8", "fly": "#b7a0dc", "run": "#93c98d", "power": "#dd9086"}
const TURN := {"today": 150, "swim": 120, "fly": 120, "run": 270, "power": 30}   # their accent colors (Tune.HARMONY)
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
		var stat := kind.get_slice("_", 0)   # ("swim_spino" is a Swim one)
		var turn := Node3D.new()
		vp.add_child(turn)
		turn.scale = Vector3.ONE * 1.28
		var st := GLTFState.new()
		var doc := GLTFDocument.new()
		doc.append_from_file(get_script().resource_path.get_base_dir().path_join("models/%s.glb" % kind) if get_script().resource_path.is_absolute_path() and not get_script().resource_path.begins_with("res://") else ProjectSettings.globalize_path("res://") + "../concepts/blob_evolutions/models/%s.glb" % kind, st)
		var m: Node = doc.generate_scene(st)
		turn.add_child(m)
		turn.add_child(L.contact_shadow(1.0))
		var main := Color(OWN[stat] if a.size() > 5 and a[5] == "own" else OWN.today)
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
			L.param(mi, "tummy_color", L.tummy(main))
			L.param(mi, "wing_color", L.pale(main))
			L.param(mi, "accent_color", L.accent(main, TURN[stat] if a.size() > 5 and a[5] == "own" else TURN.today))
			L.param(mi, "nail_color", L.nails(main))
			L.fine_line(mi)
			if a.size() > 5 and a[5] == "shadow":
				var dark := StandardMaterial3D.new()
				dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				dark.albedo_color = Color("#3b3350")
				mi.material_override = dark
		for v: String in a[2].split(","):
			var q: Array = VIEWS[v]
			turn.rotation.y = q[0]
			var at := Vector3(-0.20 if v == "side" else 0.0, q[2], 0)
			if v == "act":   # (last: it changes the pose)
				var act: Dictionary = ACTS[stat]
				m.position.y = act.up
				m.rotation = Vector3(act.tip, 0, act.get("roll", 0.0))
				turn.rotation.y = act.get("yaw", q[0])
				q = [q[0], act.get("high", q[1]), q[2], q[3]]
				for l: String in act.legs:
					var out := -1.0 if l.ends_with("L") else 1.0
					var f: Node3D = m.find_child(l, true, false)
					f.rotate(Vector3.UP, -out * act.legs[l][1])
					f.rotate(Vector3.BACK, -out * act.legs[l][0])
				if stat == "fly":
					at.y += 0.45
				if stat == "run":
					at.y += 0.18
				if stat in ["swim", "run"]:
					if stat == "swim":
						at.y = 0.78
					for ring in [[6.0, Color("#efe9f7"), 0.012], [1.25, Color.WHITE, 0.02], [1.18, Color("#58b8ea"), 0.03], [0.86, Color.WHITE, 0.036], [0.80, Color("#86d3f4"), 0.042]]:
						var water := MeshInstance3D.new()
						var disk := CylinderMesh.new()
						disk.top_radius = ring[0]
						disk.bottom_radius = ring[0]
						disk.height = 0.004
						disk.radial_segments = 72
						water.mesh = disk
						var plain := StandardMaterial3D.new()
						plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						plain.albedo_color = ring[1]
						water.material_override = plain
						water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						water.position.y = ring[2]
						turn.add_child(water)
			cam.look_at_from_position(at + Vector3(0, sin(q[1]), cos(q[1])) * q[3], at)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s%s.png" % [a[1], kind, v, "" if stage == "small" else "_" + stage])
		turn.free()
	quit()
