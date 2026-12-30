extends SceneTree
## Films the loading screen's dino from the game's own model: the teal baby blob hopping up
## and fluttering its little wings, in a dozen poses. Then make_loading.py packs them for
## the page (web_shell/loading/). (Run that one: it runs this.)
##   godot --path godot --rendering-method gl_compatibility --script res://tools/film_loading.gd -- --check --out=FOLDER
const BIG := 1040           # a picture is this big (packed at half of it)…
const TALL := 2.6           # …and shows this many meters: 400 pixels each
const INK := 2.9            # the ink line, times the garden's
const LINE := {"push_widths": 0.0, "depth_push": 0.14, "sole": -100.0}   # the line: no grass here to stay out of, and a flat camera
const TURNED := 0.8         # how far it's turned from facing us
const WINGS := 40.0         # its Fly, so its wings are big enough to see
const FAR := -0.1           # how high its far wing goes
const FLAPS := 8            # pictures in one beat of its wings
# The poses that aren't fluttering: [front legs, back legs (+ = back), wings (+ = up), tail (+ = up), nose (+ = down)].
# In the page's order: standing, about to jump, pushing off, [the flutter], about to land. (How it
# goes up, down, long and flat is the page's to do: loading.js.)
const POSES := {
	"stand": [0.0, 0.0, 0.0, 0.0, 0.0], "crouch": [0.12, -0.12, 0.55, -0.12, 0.1], "push": [-0.3, 0.6, -0.35, -0.2, -0.12],
	"land": [-0.3, -0.25, 0.75, 0.2, 0.08],
}

var out := ""
var L: GDScript
var vp: SubViewport
var who: Node3D
var jobs := []
var at := -1
var wait := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	call_deferred("_setup")


func _setup() -> void:
	L = load("res://scripts/look.gd")
	jobs = [POSES.stand, POSES.crouch, POSES.push]
	for i in FLAPS:
		var u := TAU * i / FLAPS
		jobs.append([-0.45 + 0.16 * sin(u), 0.6 - 0.16 * sin(u), 0.2 + 0.85 * cos(u), 0.15 * sin(u), -0.05 + 0.04 * sin(u)])
	jobs.append(POSES.land)
	at = 0


func _studio(size: Vector2i, sun_turn: float) -> Camera3D:
	if vp:
		vp.queue_free()
	vp = SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("#fff2ea")
	we.environment.ambient_light_energy = L.light(1.0)
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, sun_turn, 0)
	sun.light_energy = L.light(1.35)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 100.0
	vp.add_child(cam)
	return cam


func _dino() -> void:
	var tune = root.get_node("Tune")
	var d = load("res://scripts/dino_data.gd").hatch("blob", tune.COLORS.teal.hex, "Pip")
	d.accent = 210   # (always the same peach feet and tail)
	d.baby = true
	d.grow = 0.0
	d.build = 1.0
	d.finish = ""
	d.face = {}   # (the plain, round-eyed one)
	d.stats.fly = WINGS
	for t in d.traits:
		d.traits[t] = 0.0
	who = load("res://scripts/racer.gd").new()
	var cam := _studio(Vector2i(BIG, BIG), -25.0)
	vp.add_child(who)
	who.setup(d)
	who.mode = "stand"
	who._next_blink = INF
	who.scale = Vector3.ONE / d.size()   # (as big in the picture as a grown one)
	who.set_process(false)
	for mi in L.meshes(who):
		var own = L.own(mi)
		if own and own.next_pass is ShaderMaterial:
			var n := String(mi.name)
			for k in LINE:
				own.next_pass.set_shader_parameter(k, LINE[k])
				if own.next_pass.next_pass:   # (a leg's second line)
					own.next_pass.next_pass.set_shader_parameter(k, LINE[k])
			own.next_pass.set_shader_parameter("width", float(own.next_pass.get_shader_parameter("width")) * INK * (0.75 if n.begins_with("Tail") or n.begins_with("Wing") else 1.0))
	who.rotation.y = TURNED
	cam.size = TALL
	cam.look_at_from_position(Vector3(0.12, 0.86 + 0.6, 12), Vector3(0.12, 0.86, 0))


func _pose(p: Array) -> void:
	who._head = p[4]
	who._process(0.0)
	for leg in who.LEGS:
		who._set_part(leg, Basis(Vector3.RIGHT, p[0] if leg.begins_with("LegF") else p[1]))
	for w in who._wings:
		who._set_part(w, load("res://scripts/gait.gd").wing("blob", 1.0 if w.begins_with("WingR") else -1.0, p[2] if w.begins_with("WingL") else minf(p[2], FAR)))   # (the far one stays lower: raised, only a sliver of its line showed behind the head)
	who._set_part("Tail", Basis(Vector3.RIGHT, p[3]))


func _process(_d: float) -> bool:
	if at < 0:
		return false
	if at >= jobs.size():
		print("FILMED ", jobs.size())
		return true
	if wait == 0:
		if at == 0:
			_dino()
		_pose(jobs[at])
	wait += 1
	if wait > (5 if at == 0 else 3):
		vp.get_texture().get_image().save_png("%s/hop_%02d.png" % [out, at])
		wait = 0
		at += 1
	return false
