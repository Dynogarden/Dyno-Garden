extends SceneTree
## Draws a basket icon (art/fruit/<id>.png) of a fruit's 3D model, on a clear
## background: godot --path godot --script res://tools/draw_icons.gd -- --check --icons=dragon_pitaya,dragon_golden
var vp: SubViewport
var holder: Node3D
var ids: PackedStringArray
var i := -1
var wait := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--icons="):
			ids = a.get_slice("=", 1).split(",")
	call_deferred("_setup")


func _setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff4ea")
	env.environment.ambient_light_energy = 0.5
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.52
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.35, 1.5), Vector3(0, 0.03, 0))
	i = 0


func _process(_d: float) -> bool:
	if i < 0:
		return false
	if i >= ids.size():
		return true
	if holder == null:
		holder = load("res://scripts/fruit_look.gd").make(ids[i])
		vp.add_child(holder)
		var L = load("res://scripts/look.gd")
		for mi in L.meshes(holder):   # (bolder ink, so it reads when small)
			var m: ShaderMaterial = L.own(mi)
			if m and m.next_pass:
				m.next_pass.set_shader_parameter("width", 9.0)
		wait = 0
	wait += 1
	if wait > 4:
		var img := vp.get_texture().get_image()
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://art/fruit/%s.png" % ids[i])
		holder.free()
		holder = null
		i += 1
	return false
