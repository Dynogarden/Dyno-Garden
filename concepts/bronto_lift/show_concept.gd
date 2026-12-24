extends SceneTree
## Concept only: the bronto lift, acted out in the real garage and garden
## (make_concept.py's bronto). Writes numbered pictures; make_clip.py puts them
## together. Uses a test save, never the real one.
## godot --path godot --fixed-fps 60 --script <this file> -- --shot=x.png --wait=9999 --hour=12 --garage=5 --out=DIR [--every=5]

const LID := 2.9
const SKIN := Color("#b4dbe6")
const PALE := Color("#e8f8fd")
const DARK := Color("#8fb9d6")
const CARD := Color("#d3a068")
const BAY := 2               # whose turn it is to go up
var opts := {}
var f := 0
var t := 0.0
var L: GDScript
var b: Node3D                # the bronto; its y is the lid's top
var head: Node3D             # …turning under the lid
var eyes: Array[Node3D] = []
var lid: Node3D
var pit: MeshInstance3D
var who: Node3D
var stage := "wait"
var began := 0.0
var cam: Camera3D
var saved := 0
var base: Vector3            # where its lid lies shut


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	change_scene_to_file("res://scenes/garden.tscn")


func slab(to: Node3D, s: Vector3, p: Vector3, c: Color, line := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = s
	mi.mesh = q
	mi.material_override = L.flat(c, line)
	mi.position = p
	to.add_child(mi)
	return mi


func bronto(to: Node, turned: float) -> void:
	b = Node3D.new()
	to.add_child(b)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path("res://") + "../concepts/bronto_lift/models/bronto_lift.glb", st)
	head = doc.generate_scene(st)
	b.add_child(head)
	head.rotation.y = turned
	eyes.clear()
	lid = Node3D.new()
	b.add_child(lid)
	for mi in L.meshes(head):
		var nm := String(mi.name)
		if nm.begins_with("Eye"):
			mi.material_override = L.eye()
			eyes.append(mi)
		elif nm.begins_with("Tape"):
			mi.material_override = L.flat(Color("#f3e2b4"), 1.6)
		else:
			mi.material_override = L.skin()
			L.param(mi, "main_color", DARK if nm == "Ridge" else SKIN)
			L.param(mi, "tummy_color", PALE)
	# The lid: a square cut out of the garage floor, bay lines and all.
	var G: Dictionary = Tune.GARAGE
	slab(lid, Vector3(LID, 0.16, LID), Vector3(0, -0.09, 0), CARD, 3.0)
	slab(lid, Vector3(LID, 0.012, LID), Vector3(0, -0.004, 0), G.FLOOR)
	for s in [-1.0, 1.0]:
		slab(lid, Vector3(0.11, 0.012, LID), Vector3(s * G.BAY * 0.5, 0.004, 0), G.LINE)
	var l := Label3D.new()
	l.text = "%02d" % (BAY + 1)
	l.font = load("res://scripts/ui.gd").title_font()
	l.font_size = 120
	l.pixel_size = 0.62 / 120.0
	l.outline_size = 0
	l.shaded = true
	l.modulate = G.LINE
	l.position = Vector3(0, 0.02, 1.15)
	l.rotation.x = -PI * 0.5
	lid.add_child(l)


## The hole in the garage floor under the lid.
func dig(ga: Node3D) -> void:
	base = Vector3(ga._bay_x(BAY), 0, 0.25)
	var lamp := OmniLight3D.new()   # (so his face shows)
	lamp.light_color = Color("#fff0d8")
	lamp.light_energy = 0.4
	lamp.omni_range = 7.0
	lamp.omni_attenuation = 0.8
	lamp.position = base + Vector3(-1.6, 1.9, 4.6)
	ga.add_child(lamp)
	pit = slab(ga, Vector3(LID - 0.06, 0.02, LID - 0.06), base + Vector3(0, 0.022, 0), Color("#050308"))


func soft(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Through [time, value] keys, smoothly.
func keys(k: Array, at: float) -> float:
	if at <= k[0][0]:
		return k[0][1]
	for i in k.size() - 1:
		if at < k[i + 1][0]:
			return lerpf(k[i][1], k[i + 1][1], soft((at - k[i][0]) / (k[i + 1][0] - k[i][0])))
	return k[-1][1]


func go(to: String) -> void:
	stage = to
	began = t


func blink(s: float, at: Array) -> void:
	var shut := 1.0
	for q in at:
		if absf(s - q) < 0.09:
			shut = 0.12
	for e in eyes:
		e.scale = Vector3(1, shut, 1)


func film(look: Vector3, from: Vector3, far: float) -> void:
	cam.fov = 34.0
	cam.look_at_from_position(look + from.normalized() * far, look)


func _process(d: float) -> bool:
	f += 1
	t += d
	if f < 45:
		return false
	var g = current_scene
	var s := t - began
	match stage:
		"wait":
			if g.garage and f > 170:
				L = load("res://scripts/look.gd")
				g.garage._pick(BAY, false)
				dig(g.garage)
				bronto(g.garage, 0.42)
				b.position = base + Vector3(0, 0.03, 0)
				go("pick")
		"pick":   # the garage as it is: one's picked
			if s > 2.2:
				var ga = g.garage
				ga.set_process(false)
				ga._ui.visible = false
				who = ga._in[BAY]
				cam = ga._cam
				go("up")
		"up":   # the bay lifts, and there's a face under it, and a neck, and more neck
			var up := keys([[0.5, 0.0], [0.75, 0.10], [0.9, 0.04], [1.15, 0.22], [1.3, 0.16], [2.3, 1.95], [4.0, 1.95], [5.4, 7.0]], s)
			if s > 5.0:
				up = 6.45 + (s - 5.0) * 4.6
			b.position = base + Vector3(0.03 * sin(s * 60.0) if s > 0.3 and s < 1.3 else 0.0, 0.03 + up, 0)
			b.rotation.z = keys([[2.3, 0.0], [2.7, 0.05], [3.1, -0.045], [3.6, 0.0]], s)
			who.position = b.position + b.basis * Vector3(0, 0, -0.25)
			who.rotation = Vector3(0, 0.2, b.rotation.z)
			who.mode = "cheer" if s > 2.6 else "stand"
			blink(s, [2.65, 2.85, 3.7])
			head.rotation.y = keys([[2.9, 0.42], [3.3, -0.4], [3.7, -0.4], [4.0, 0.42], [4.7, 0.42], [6.2, 2.5]], s)   # (winding up, so you see it go by)
			film(Vector3(base.x, keys([[1.0, 1.3], [2.3, 1.75], [4.0, 1.75], [4.8, 1.3]], s), 0), Vector3(-0.32, 0.15, 1.0), keys([[0.0, 9.0], [2.2, 12.0], [4.0, 12.0], [4.8, 9.6]], s))
			if s > 8.4:
				who = null
				g._leave_storage()
				g.hud.visible = false
				bronto(g, 0.25)
				b.position.y = -40.0
				for o in g.dinos:
					if o.position.distance_to(g.hole.position) < 6.0:
						o.position += Vector3(-7, 0, -5)
				who = load("res://scripts/racer.gd").new()
				g.add_child(who)
				who.setup(root.get_node("Game").box[BAY])
				who.position.y = -9.0
				g.hole.set_process(false)
				g.set_process(false)
				go("out")
		"out":   # the hole in the garden groans open, and somebody's here
			var h = g.hole
			var k := keys([[0.2, 1.0], [0.6, 1.5], [0.75, 1.3], [1.3, 3.05], [7.1, 3.05], [7.8, 0.92], [8.05, 1.06], [8.2, 1.0]], s)
			h._grow.scale = Vector3(k, lerpf(1.0, k, 0.4), k)
			h._grow.rotation.y = 0.03 * sin(s * 40.0) if s < 1.3 else 0.0
			b.position = h.position + Vector3(0, keys([[1.0, -3.0], [2.2, 5.3], [2.45, 5.0], [3.0, 5.0], [3.6, 2.7], [5.6, 2.7], [5.95, 2.95], [7.1, -4.0]], s), 0)
			b.rotation = Vector3(0, -0.1, keys([[3.4, 0.0], [3.9, -0.2], [4.5, -0.2], [4.9, 0.0]], s))
			head.rotation.y = keys([[2.4, 0.25], [2.7, -0.35], [3.0, -0.35], [3.7, 0.75], [5.0, 0.75], [5.4, 0.3]], s)
			blink(s, [2.6, 5.35, 5.55])
			var on: Vector3 = b.position + b.basis * Vector3(0, 0, -0.1)
			var land: Vector3 = h.position + Vector3(3.6, 0, 0.8)
			if s < 4.05:
				who.position = on
				who.rotation = Vector3(0, 0.3, b.rotation.z)
				who.mode = "cheer" if s > 1.7 else "stand"
			else:   # down it hops
				var q := clampf((s - 4.05) / 0.8, 0.0, 1.0)
				who.position = on.lerp(land, q) + Vector3(0, sin(q * PI) * 0.8, 0)
				who.rotation = Vector3(0, lerp_angle(0.9, -0.7, soft((s - 5.0) * 3.0)), 0)
				who.mode = "cheer" if q < 1.0 or s > 5.2 else "stand"
			cam = g.camera
			film(h.position + Vector3(0.9, keys([[2.0, 2.0], [2.4, 2.9], [3.2, 2.9], [3.8, 2.0]], s), 0), Vector3(-0.1, 0.33, 1.0), 16.5)
			if s > 8.6:
				g.set_process(true)
				who.queue_free()
				b.queue_free()
				who = null
				root.get_node("Game").box.remove_at(BAY)
				g.open_storage()
				var ga = g.garage
				ga.set_process(false)
				ga._ui.visible = false
				ga._pick(BAY, false)
				ga._x = ga._bay_x(BAY)
				ga._show_t = 3.0
				cam = ga._cam
				dig(ga)
				bronto(ga, 0.4)
				go("home")
		"home":   # the lid comes down, and it's a parking bay again
			var ga = g.garage
			ga._process(d)
			if ga._in.has(BAY):
				ga._in[BAY].visible = false
			var up := keys([[0.0, 7.5], [1.5, 1.95], [2.5, 1.95], [3.0, 0.10], [3.1, 0.0], [3.2, 0.05], [3.3, 0.0]], s)
			b.position = base + Vector3(0, 0.03 + up, 0)
			b.rotation.y = keys([[2.9, 0.0], [3.1, 0.045]], s)   # (put back not quite straight)
			head.rotation.y = keys([[1.5, 0.4], [1.9, -0.35]], s)
			blink(s, [1.8, 2.3])
			film(Vector3(base.x, 1.15, 0), Vector3(-0.32, 0.2, 1.0), 10.5)
			if s > 4.8:
				quit()
				return true
	if stage != "wait" and f % int(opts.get("every", "5")) == 0:
		saved += 1
		root.get_texture().get_image().save_png("%s/%04d_%s_%.2f.png" % [opts.out, saved, stage, s])
	return false
