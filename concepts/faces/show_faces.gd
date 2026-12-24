extends SceneTree
## Pictures of the faces dinos can hatch with (tools/make_faces.py,
## scripts/dino_face.gd), with the game's own dinos and shaders, for make_sheets.py.
## Never touches a save.
## godot --path godot --script <this file> -- --check --out=DIR --jobs=FILE
## (jobs: a JSON list of [name, species, color, eyes, mouth, mode, yaw])

var opts := {}
var jobs := []
var world: Node3D
var cam: Camera3D
var who: Node3D
var wait := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	jobs = JSON.parse_string(FileAccess.get_file_as_string(opts.jobs))
	call_deferred("_build")


func _build() -> void:
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#efe9f7")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff4ea")
	e.ambient_light_energy = 0.42
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.82
	world.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 17.5
	world.add_child(cam)
	cam.make_current()
	_next()


func _next() -> void:
	var j: Array = jobs[0]
	if who:
		who.queue_free()
	var d = load("res://scripts/dino_data.gd").new()
	d.species = j[1]
	d.color = j[2]
	d.face = {"eyes": j[3], "mouth": j[4]}
	for s in ["run", "swim", "fly", "power", "stamina"]:
		d.stats[s] = 0
	who = load("res://scripts/racer.gd").new()
	world.add_child(who)
	who.setup(d)
	who._next_blink = 99.0
	who.mode = j[5] if j.size() > 5 else "stand"
	who.rotation.y = float(j[6]) if j.size() > 6 else 0.42
	var h: float = {"swim_dino": 1.12, "run_dino": 1.33, "triceratops": 1.36, "flyno": 1.38}.get(j[1], 1.3)
	cam.look_at_from_position(Vector3(0.14, h + 0.25, 5.6), Vector3(0.14, h, 0))
	wait = 0


func _process(_d: float) -> bool:
	if who == null:
		return false
	wait += 1
	if wait == 4:
		root.get_texture().get_image().save_png("%s/%s.png" % [opts.out, jobs[0][0]])
		jobs.pop_front()
		if jobs.is_empty():
			return true
		_next()
	return false
