extends SceneTree
## Films what the loading screen is made of from the game's own models: the teal baby
## blob running, one stride in FRAMES pictures, and the plants it runs past. Then
## make_loading.py packs them for the page (web_shell/loading/). (Run that one: it runs this.)
##   godot --path godot --rendering-method gl_compatibility --script res://tools/film_loading.gd -- --check --out=FOLDER
const FRAMES := 20
const BIG := 1040           # a dino picture is this big (packed at half of it)…
const TALL := 2.6           # …and shows this many meters: 400 pixels each
const RUN := {"amp": 0.8, "bob": 1.5, "waddle": 0.05, "pitch": 0.03, "gallop": 0.12, "tail": 0.22, "sweep": 0.0, "cadence": 1.0}
const INK := 2.9            # the ink line, times the garden's
const PX := 150.0           # the plants: pixels per meter…
# …and each strip: how long and tall it is (m), how far down we look at it, and what stands where: [what, x, size, turned].
const STRIPS := {
	"trees": [12.0, 5.3, 0.16, [["apple_tree", 1.75, 1.0, 0.3], ["blueberry_bush", 3.7, 0.95, 0.0], ["peach_tree", 6.4, 0.9, 1.2], ["scn_plant", 8.0, 1.1, 0.0], ["raspberry_bush", 9.2, 0.9, 0.6], ["scn_plant", 10.9, 0.8, 1.0]]],
	"flowers": [9.0, 1.2, 0.75, [["scn_flowers", 0.8, 1.0, 0.0], ["scn_tufts", 2.1, 1.0, 0.0], ["scn_stone", 3.3, 0.8, 0.4], ["scn_flowers", 4.4, 0.9, 2.0], ["scn_tufts", 5.6, 1.2, 1.0], ["scn_flowers", 6.8, 1.0, 4.0], ["scn_tufts", 8.1, 0.9, 2.0]]],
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
	for i in FRAMES:
		jobs.append(["run_%02d" % i, i])
	for s in STRIPS:
		jobs.append([s, -1])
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
	d.baby = true
	d.grow = 0.0
	d.build = 1.0
	d.finish = ""
	d.face = {}   # (the plain, round-eyed one)
	for t in d.traits:
		d.traits[t] = 0.0
	who = load("res://scripts/racer.gd").new()
	var cam := _studio(Vector2i(BIG, BIG), -25.0)
	vp.add_child(who)
	who.setup(d)
	who.mode = "run"
	who._next_blink = INF
	who._gait.run = RUN
	who.scale = Vector3.ONE / d.size()   # (as big in the picture as a grown one)
	who.set_process(false)
	for mi in L.meshes(who):
		var own = L.own(mi)
		if own and own.next_pass is ShaderMaterial:
			var n := String(mi.name)
			own.next_pass.set_shader_parameter("width", float(own.next_pass.get_shader_parameter("width")) * INK * (0.75 if n.begins_with("Tail") or n.begins_with("Wing") else 1.0))
	who.rotation.y = PI * 0.5 - 0.32   # from the side, its face turned a little toward us
	cam.size = TALL
	cam.look_at_from_position(Vector3(0.12, 0.86 + 0.6, 12), Vector3(0.12, 0.86, 0))


func _pose(i: int) -> void:
	var u := TAU * i / FRAMES
	who._stride = u
	who._t = u / 5.0   # (its tail sways once a stride)
	who._process(0.0)
	for w in who._wings:   # a little flutter with every step
		who._set_part(w, Basis(Vector3.BACK, (1.0 if w.begins_with("WingR") else -1.0) * (0.14 + 0.2 * sin(u * 2.0 + 0.6))))


func _strip(id: String) -> void:
	var s: Array = STRIPS[id]
	var cam := _studio(Vector2i(roundi(s[0] * PX), roundi(s[1] * PX)), -25.0)
	cam.size = s[1]
	var mid := Vector3(s[0] * 0.5, 0, 0)
	cam.look_at_from_position(mid + Vector3(0, sin(s[2]), cos(s[2])) * 40.0, mid)
	cam.position += cam.basis.y * (s[1] * 0.5 - 0.3)   # (the ground is 0.3 m up from the bottom)
	var layout: Array = JSON.parse_string(FileAccess.get_file_as_string("res://models/garden_layout.json")).scenery
	var tune = root.get_node("Tune")
	var n := 0
	for p in s[3]:
		var thing: Node3D
		if p[0].begins_with("scn_"):
			var kind: String = p[0].trim_prefix("scn_")
			var all := layout.filter(func(q): return q[1] == kind)
			thing = load("res://scripts/decor.gd").scenery_piece("orchard/" + all[(n * 5) % all.size()][0])
			n += 1
			vp.add_child(thing)
			L.dress(thing, 0.0)
		else:
			thing = load("res://models/%s.glb" % p[0]).instantiate()
			vp.add_child(thing)
			L.dress_plant(thing, 0.0)
			var fruit: String = tune.DECOR[p[0]].get("fruit", "")
			for spot in thing.find_children("Spot_*", "", true, false):
				spot.add_child(load("res://scripts/fruit_look.gd").make(fruit))
		for mi in L.meshes(thing):   # (no ink lines out there: the dino stands out)
			if mi.name == "InkLine":
				mi.visible = false
			var own = L.own(mi)
			if own:
				own.next_pass = null
		thing.position = Vector3(p[1], 0, 0)
		thing.scale *= p[2]
		thing.rotation.y = p[3]


func _process(_d: float) -> bool:
	if at < 0:
		return false
	if at >= jobs.size():
		print("FILMED ", jobs.size())
		return true
	var job: Array = jobs[at]
	if wait == 0:
		if job[1] == 0:
			_dino()
		elif job[1] < 0:
			_strip(job[0])
		if job[1] >= 0:
			_pose(job[1])
	wait += 1
	if wait > (5 if job[1] <= 0 else 3):
		vp.get_texture().get_image().save_png("%s/%s.png" % [out, job[0]])
		wait = 0
		at += 1
	return false
