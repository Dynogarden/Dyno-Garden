extends SceneTree
## Concept only: pictures of the body wear ideas on the blob.
## Run (from the project's top folder): godot --path godot --resolution 760x600
## --script ../concepts/body_wear/show_concept.gd -- --shot=x --wait=99 --hour=11
## with IDEA=1..8 (which) and OUT=folder for the pictures.
const TOON := "shader_type spatial; render_mode cull_disabled;
void vertex() { }
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)); ROUGHNESS = 1.0; SPECULAR = 0.0; if (!FRONT_FACING) { ALBEDO *= 0.72; } }
void light() { float k = smoothstep(0.02, 0.07, dot(NORMAL, LIGHT)) * min(1.0, ATTENUATION * 1.2); DIFFUSE_LIGHT += LIGHT_COLOR * mix(0.10, 0.30, k); }"
const COLORS := ["#8fd3a5", "#8dbdf0", "#f2d06b", "#b79be8", "#8fd3a5", "#f2a65e", "#8dbdf0", "#f2d06b"]
const TURNS := [0.62, 1.45, 2.45]
var f := 0
var n := 0
var idea := int(OS.get_environment("IDEA"))
var who
var cam: Camera3D


func _initialize() -> void:
	change_scene_to_file("res://scenes/garden.tscn")


func _process(_d: float) -> bool:
	f += 1
	var g = current_scene
	if f == 20:
		g.hud.visible = false
		for d in g.dinos:
			d.cancel()
			d._next_think = 9999.0
			d.position = Vector3(-9, 0, -4)
		var d = load("res://scripts/dino_data.gd").hatch("blob", COLORS[idea - 1], "Model")
		d.build = 1.0
		d.face = {}
		who = load("res://scripts/racer.gd").new()
		g.add_child(who)
		who.setup(d)
		who.position = Vector3(0, 0, 4)
		var state := GLTFState.new()
		var doc := GLTFDocument.new()
		doc.append_from_file(ProjectSettings.globalize_path("res://") + "../concepts/body_wear/models/body_wear.glb", state)
		var all := doc.generate_scene(state)
		who._model.add_child(all)
		var sh := Shader.new()
		sh.code = TOON
		for m: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
			m.visible = m.name.contains("_%d_" % idea)
			var mat := ShaderMaterial.new()
			mat.shader = sh
			var ink: ShaderMaterial = load("res://scripts/look.gd").outline(2.6)
			if m.name.begins_with("Flat"):   # (open cloth: its line sits back, so folds stay clean)
				ink = ink.duplicate()
				ink.set_shader_parameter("depth_push", 0.09)
			mat.next_pass = ink
			m.material_override = mat
		cam = Camera3D.new()
		cam.fov = 16.5
		root.add_child(cam)
	if f > 20:
		cam.look_at_from_position(Vector3(0, 2.0, 12.5), Vector3(0, 0.86, 4))
		cam.make_current()
		who.rotation.y = TURNS[mini(n, 2)]
		who._next_blink = 9999.0
	if f > 30 and (f - 30) % 14 == 0:
		root.get_texture().get_image().save_png("%s/idea_%d_%d.png" % [OS.get_environment("OUT"), idea, n])
		n += 1
		if n == 3:
			quit()
	return false
