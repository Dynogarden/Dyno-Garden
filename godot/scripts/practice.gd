class_name Practice
extends Node3D
## The practice course on each garden's front lawn: a little loop with a
## start gate, rings to fly through, a splash pool, logs to hop and a bag to
## bonk, round a sparring mat. Tap the gate and your dino runs a timed lap of
## all of it; tap one part to practise just that; tap the mat for a friendly
## bout with a friend. Dinos also come and use it by themselves. Real
## training: exp in the stats it uses (Tune.PRACTICE). Where it lies in each
## garden: PRACTICE.SPOTS. What it's made of, a set per garden:
## tools/bake_practice.gd (run it again after changing SPOTS or LANE). Test: --practice=lap|swim|fly|power|spar.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const WHAT := {
	"lap": {"hint": "Send %s for a lap", "verb": "run a lap"},
	"swim": {"hint": "Send %s to splash through the pool", "verb": "splash about"},
	"fly": {"hint": "Send %s to fly through the rings", "verb": "practise flying"},
	"power": {"hint": "Send %s to bonk the bag", "verb": "bonk the bag"},
	"spar": {"hint": "A friendly bout for %s", "verb": "spar"},
}

var garden: Node
var mid := Vector3.ZERO       # the middle of the loop
var half := 5.2               # half a straight's length…
var bend := 3.4               # …and the bends' radius
var _bag: Node3D
var _bag_a := 0.0             # how far the bag's swung (radians), and how fast
var _bag_v := 0.0
var _rings: Array[Node3D] = []
var _board: Label3D
var parts: Array = []          # what stands up (it fades when it hides a zoomed-in dino)
var _spar := []               # the two on the mat


static func here() -> bool:
	return Tune.PRACTICE.SPOTS.has(Game.garden_id) and Game.has_track(Game.garden_id)


## Whether a spot is where a garden's track goes, bought or not.
static func ground(gid: String, p: Vector3, room := 0.0) -> bool:
	if not Tune.PRACTICE.SPOTS.has(gid):
		return false
	var s: Dictionary = Tune.PRACTICE.SPOTS[gid]
	var x := maxf(absf(p.x - s.at.x) - s.half, 0.0)
	return Vector2(x, p.z - s.at.y).length() - s.bend - Tune.PRACTICE.LANE * 0.5 < room


func setup(g: Node) -> void:
	garden = g
	var s: Dictionary = Tune.PRACTICE.SPOTS[Game.garden_id]
	mid = Vector3(s.at.x, 0, s.at.y)
	half = s.half
	bend = s.bend
	position = mid
	_build()


# ---- The loop ----

func length() -> float:
	return 4.0 * half + TAU * bend


## A spot `s` metres round from the gate (in garden space), `side` metres
## toward the middle: along the front to the right, round, and back.
func at(s: float, side := 0.0) -> Vector3:
	s = fposmod(s, length())
	var r := bend - side
	var turn := PI * bend
	if s < 2.0 * half:
		return mid + Vector3(-half + s, 0, r)
	s -= 2.0 * half
	if s < turn:
		var a := s / bend
		return mid + Vector3(half + sin(a) * r, 0, cos(a) * r)
	s -= turn
	if s < 2.0 * half:
		return mid + Vector3(half - s, 0, -r)
	s -= 2.0 * half
	var a := s / bend
	return mid + Vector3(-half - sin(a) * r, 0, -cos(a) * r)


func _gate_s() -> float: return 0.4
func _ring_s() -> Array:   # (hoops along the front, out of the way of the usual view)
	return (Tune.PRACTICE.RINGS if half > 3.0 else [0.5, 0.92]).map(func(f): return f * 2.0 * half)
func _pool_s() -> float: return 2.0 * half + PI * bend * 0.5
func _log_s() -> Array:
	var from := 2.0 * half + PI * bend
	return (Tune.PRACTICE.LOGS if half > 3.0 else [0.25, 0.8]).map(func(f): return from + f * 2.0 * half)
func _bag_s() -> float: return 4.0 * half + PI * bend * 1.5


## How far a spot is outside the course (negative: on it).
func outside(p: Vector3) -> float:
	var x := maxf(absf(p.x - mid.x) - half, 0.0)
	return Vector2(x, p.z - mid.z).length() - bend - Tune.PRACTICE.LANE * 0.5


func covers(p: Vector3, room := 0.0) -> bool:
	return outside(p) < room


## Which part a dropped dino landed on ("" for none).
func part_at(p: Vector3) -> String:
	if not covers(p):
		return ""
	if Vector2(p.x - mid.x, p.z - mid.z).length() < _mat_r():
		return "spar"
	for q in [["lap", _gate_s()], ["swim", _pool_s()], ["power", _bag_s()]]:
		if at(q[1]).distance_to(Vector3(p.x, 0, p.z)) < 1.4:
			return q[0]
	return ""


# ---- Building it ----

func _mat_r() -> float:
	return minf(bend - Tune.PRACTICE.LANE * 0.5 - 0.25, 1.9)


## A part you can tap: its own node (so all of it glows under the pointer)
## at a place on the loop, turned along it, with something to tap.
func _part(what: String, s: float, size: Vector3, up: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = at(s) - mid
	parts.append(n)
	var ahead := at(s + 0.1) - at(s - 0.1)
	n.rotation.y = atan2(ahead.x, ahead.z)   # (its -/+ z along the lane)
	_tap(n, what, size, up)
	return n


func _tap(n: Node3D, what: String, size: Vector3, up: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	body.set_meta("practice", what)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = up
	body.add_child(shape)
	n.add_child(body)


const LINE := 2.4   # the ink lines

## Puts one of the garden's ready-made pieces (tools/bake_practice.gd) in its place.
func _place(kit: Node, what: String, p: Node3D) -> void:
	for mi: MeshInstance3D in kit.get_node(what).get_children():
		var m := mi.duplicate() as MeshInstance3D
		match String(mi.name):
			"Line": m.material_override = Look.scenery(LINE)
			"Plain": m.material_override = Look.scenery(0.0)
			"Glow": m.material_override = Look.glowing(LINE)
			"GlowPlain": m.material_override = Look.glowing(0.0)
			"Water":   # (the garden's own pond water, foam round its edge)
				m.material_override = Look.water()
				for k in Tune.PRACTICE.WATER:
					Look.param(m, k, Tune.PRACTICE.WATER[k])
		if not m.name.contains("Line") and m.name != "Glow":
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(m)


func _build() -> void:
	var w: float = Tune.PRACTICE.LANE
	var kit: Node = load("res://models/practice/%s.scn" % Game.garden_id).instantiate()
	_place(kit, "Track", self)
	for q in ["Road", "Kerb", "Kerb2"]:   # painted like the race island's (their shaders)
		var mi := kit.get_node_or_null(q) as MeshInstance3D
		if mi:
			mi = mi.duplicate()
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/raceway_%s.gdshader" % ("track" if q == "Road" else "kerb"))
			if q == "Road":
				m.set_shader_parameter("brush", load("res://models/raceway/ripples.png"))
				m.set_shader_parameter("half_wide", w * 0.5)
				m.set_shader_parameter("lanes", 2.0)
			var paint: Dictionary = Tune.PRACTICE.ROADS[Game.garden_id][q.trim_suffix("2")]
			for k in paint:
				m.set_shader_parameter(k, paint[k])
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

	# The start, with the time board over it.
	var gate := _part("lap", _gate_s(), Vector3(w + 0.8, 2.6, 0.9), 1.3)
	_place(kit, "Gate", gate)
	_board = Label3D.new()
	_board.font = Ui.title_font()
	_board.font_size = 56
	_board.pixel_size = 0.006
	_board.outline_size = 22
	_board.outline_modulate = Ui.INK
	_board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_board.position = Vector3(0, kit.get_meta("board_y"), 0)
	gate.add_child(_board)
	_show_best()

	for s in _log_s():   # logs across the lane
		_place(kit, "Log", _part("lap", s, Vector3(w, 0.5, 0.6), 0.25))
	_place(kit, "Pool", _part("swim", _pool_s(), Vector3(2.7, 0.7, 2.7), 0.3))
	for s in _ring_s():   # hoops on posts, over the lane
		var n := _part("fly", s, Vector3(1.9, 2.6, 0.5), 1.5)
		var hoop := Node3D.new()
		hoop.position.y = 1.85
		n.add_child(hoop)
		_place(kit, "Hoop", hoop)
		_place(kit, "Posts", n)
		_rings.append(hoop)

	# The bag, hung from a bar over the lane.
	var frame := _part("power", _bag_s(), Vector3(2.6, 2.6, 1.0), 1.3)
	_place(kit, "Frame", frame)
	_bag = Node3D.new()
	_bag.position = Vector3(0, 2.5, 0)
	frame.add_child(_bag)
	_place(kit, "Bag", _bag)

	# The sparring mat.
	var mat := Node3D.new()
	add_child(mat)
	var r := _mat_r()
	_tap(mat, "spar", Vector3(r * 1.7, 0.3, r * 1.7), 0.1)
	_place(kit, "Mat", mat)
	kit.free()


func _show_best() -> void:
	var rec: Dictionary = Game.minigames.get("lap", {})
	_board.text = "Best %.1f" % float(rec.best) if rec.has("best") else "Start"


func _process(delta: float) -> void:
	# The bag swings on its rope and settles.
	_bag_v += (-_bag_a * 22.0 - _bag_v * 1.5) * delta
	_bag_a = clampf(_bag_a + _bag_v * delta, -1.25, 1.25)
	if _bag:
		_bag.rotation.x = -_bag_a
	_board.modulate.a = 1.0 - float(parts[0].get_meta("fade", 0.0))   # (with its gate, the first part)
	_board.outline_modulate.a = _board.modulate.a


# ---- Using it ----

## Sends a dino to use a part of it (or it goes by itself: `asked` false).
func use(d: Dino, what: String, asked: bool) -> void:
	if asked and not d._ready_to_train(WHAT[what].verb):
		return
	if what == "spar":
		_start_spar(d, asked)
	else:
		_go(d, what, asked)


## How fast it goes with a stat: quick to grow at first, then slower.
func _pace(d: Dino, stat: String) -> float:
	var P: Dictionary = Tune.PRACTICE
	return lerpf(P.PACE[0], P.PACE[1], sqrt(clampf(float(d.data.stats.get(stat, 0)) / P.PACE_FULL, 0.0, 1.0)))


## Along the lane from one distance to another.
func _along(d: Dino, job: int, from: float, to: float, speed: float, side := 0.0) -> bool:
	var pts: Array[Vector3] = []
	var n := maxi(1, ceili((to - from) / 0.8))
	for i in range(1, n + 1):
		pts.append(at(lerpf(from, to, float(i) / n), side))
	if not d._alive(job):
		return false
	d._path = pts
	d._headway = INF
	d._stuck_s = 0.0
	d._speed = speed
	d._walking = true
	var ok: bool = await d.walk_done
	return ok and d._alive(job)


func _go(d: Dino, what: String, asked: bool) -> void:
	var P: Dictionary = Tune.PRACTICE
	var lap := what == "lap"
	var job := d._start_job("practice")
	var share := 1.0 if lap else 0.6
	d.data.change("rest", -P.REST * share)
	d.data.change("fullness", -P.FULLNESS * share)
	if asked:
		d.data.change("affection", P.AFFECTION)
		Game.say("%s is off to %s! 💨" % [d.data.name, WHAT[what].verb])
	var start: float = {"lap": _gate_s() - 0.7, "swim": _pool_s() - 2.6, "fly": _ring_s()[0] - 2.0, "power": _bag_s() - 2.4}[what]
	if not await d._walk(job, at(start), Tune.IDLE.RUN_SPEED if asked else Tune.IDLE.WALK_SPEED * 1.4):
		return
	var ahead := at(start + 0.5)
	d._face_toward(ahead)
	if lap:   # ready, steady…
		for i in 2:
			Sfx.play("beep")
			d.hop(1.2)
			if not await d._wait(job, 0.45):
				return
		Sfx.play("go")
	var t0 := Time.get_ticks_msec()
	var ticking := lap
	if lap:
		_tick(d, job, t0)
		if not await _along(d, job, start, _ring_s()[0] - 2.0, _pace(d, "run")):
			return
	if lap or what == "fly":
		if not await _hoops(d, job):
			return
	if lap and not await _along(d, job, _ring_s()[-1] + 1.3, _pool_s() - 1.9, _pace(d, "run")):
		return
	if lap or what == "swim":
		if not lap:
			d.swim_begin()   # (by the second in the water, like a paddle)
		for i in 1 if lap else P.REPEATS:
			if not await _pool(d, job, i > 0):
				return
	if lap:
		if not await _logs(d, job, _pool_s() + 1.9) or not await _along(d, job, _log_s()[-1] + 0.9, _bag_s() - 1.5, _pace(d, "run")):
			return
	if lap or what == "power":
		if not await _bonks(d, job, 0 if lap else P.REPEATS):
			return
	if lap:
		if not await _along(d, job, _bag_s() + 1.3, length() + _gate_s() + 0.3, _pace(d, "run") * 1.1):
			return
		_finish(d, (Time.get_ticks_msec() - t0) / 1000.0 * Engine.time_scale)
		if not await _along(d, job, length() + _gate_s() + 0.3, length() + _gate_s() + 1.8, _pace(d, "run") * 0.6):
			return
	var E: Dictionary = P.EXP[what]
	var worth := {}
	for stat in E:
		worth[stat] = int(E[stat]) if asked else ceili(E[stat] * 0.5)
	if what == "swim":
		d.swim_end(worth)   # (at least this)
	else:
		for stat in worth:
			Game.train(d.data, stat, worth[stat])
	Game.live(d.data, "track")
	if asked and lap:
		Wishes.did(d.data, "lap")
	d._happy = 2.0
	d.hop(3.0)
	d._done(job, 1.5)


## The clock over the gate, while a lap's on.
func _tick(d: Dino, job: int, t0: int) -> void:
	while is_instance_valid(d) and d._alive(job) and _board.text != "" and not d.has_meta("lap_done"):
		_board.text = "%.1f" % ((Time.get_ticks_msec() - t0) / 1000.0 * Engine.time_scale)
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if is_instance_valid(d):
		if d.has_meta("lap_done"):
			d.remove_meta("lap_done")
			await get_tree().create_timer(3.0).timeout
			if not is_inside_tree():
				return
		_show_best()


func _finish(d: Dino, secs: float) -> void:
	d.set_meta("lap_done", true)
	secs = snappedf(secs, 0.1)
	_board.text = "%.1f!" % secs
	var rec: Dictionary = Game.minigames.get("lap", {})
	var best: bool = not rec.has("best") or secs < float(rec.best)
	if best:
		Game.minigames["lap"] = {"best": secs, "who": d.data.name, "id": d.data.id}
	Sfx.play("cheer" if best else "ring")
	Game.say("%s ran a lap in %.1f seconds!%s" % [d.data.name, secs, " A new best! 🏆" if best else " (Best: %.1f, by %s.)" % [float(rec.best), rec.get("who", "someone")]])


## Hops each log; a dino that's new to running may catch its toes on one.
func _logs(d: Dino, job: int, from: float) -> bool:
	var v := _pace(d, "run")
	var clumsy: float = Tune.PRACTICE.TRIP * (1.0 - clampf(float(d.data.stats.get("run", 0)) / 300.0, 0.0, 1.0))
	for s in _log_s():
		if not await _along(d, job, from, s - v * 0.24, v):
			return false
		if randf() < clumsy:
			if not await _along(d, job, s - v * 0.24, s - 0.35, v):
				return false
			d.trip()
			if not await d._wait(job, 0.7):
				return false
		d.hop(3.4)
		Sfx.play("jump")
		if not await _along(d, job, s - v * 0.24, s + 0.9, v):
			return false
		from = s + 0.9
	return true


## Splash! In, across and out (or round and back in, for another go).
func _pool(d: Dino, job: int, again: bool) -> bool:
	var v := _pace(d, "swim") * 0.8
	var s := _pool_s()
	if again and not await d._walk(job, at(s - 1.9), 2.4):
		return false
	d.hop(3.2)
	if not await _along(d, job, s - 1.9, s - 0.7, v * 1.3):
		return false
	d._wade_goal = 0.42
	Sfx.play("splash")
	garden.crumbs(at(s) + Vector3.UP * 0.4, Color("#9fe4ff"))
	for lap in 2:
		if not await _along(d, job, s - 0.7, s + 0.6, v * 0.7):
			return false
		garden.crumbs(d.position + Vector3.UP * 0.4, Color("#9fe4ff"))
		if lap == 0 and not await d._walk(job, at(s - 0.6), v * 0.7, true):
			return false
	d._wade_goal = 0.0
	d.hop(3.4)
	return await _along(d, job, s + 0.6, s + 1.9, v * 1.3)


## Up, and through the hoops one after another, with a twirl for each.
func _hoops(d: Dino, job: int) -> bool:
	var v := _pace(d, "fly") * 1.15
	var list := _ring_s()
	d._lift_goal = 1.0
	d._flap = 9.0
	Sfx.play("jump", 0.8)
	var from: float = list[0] - 2.0
	for i in list.size():
		if not await _along(d, job, from, list[i], v):
			d._flap = 0.0
			return false
		d._twirl = 1.0
		Sfx.play("ring", 1.0 + 0.12 * i)
		garden.crumbs(d.position + Vector3.UP * 1.6, Color("#ffd23f"))
		var hoop := _rings[i]
		var tw := hoop.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(hoop, "scale", Vector3.ONE * 1.25, 0.1)
		tw.tween_property(hoop, "scale", Vector3.ONE, 0.35)
		from = list[i]
	d._lift_goal = 0.0
	d._flap = 0.4
	return await _along(d, job, from, from + 1.3, v)


## Bonks the bag: on a lap, till it's out of the way (stronger dinos need
## fewer); practising, `times` good ones.
func _bonks(d: Dino, job: int, times: int) -> bool:
	var s := _bag_s()
	var power := int(d.data.stats.get("power", 0))
	var n := times if times > 0 else (3 if power < 60 else 2 if power < 300 else 1)
	var stand := s - 0.42 - d.nose()
	if not await _along(d, job, s - 2.4 if times > 0 else s - 1.5, stand, _pace(d, "run") if times == 0 else 2.2):
		return false
	for i in n:
		d._face_toward(at(s))
		d.butt()
		if not await d._wait(job, 0.3):
			return false
		_bag_v += 5.0 + minf(power / 80.0, 5.0)
		Sfx.play("oomph" if i == n - 1 else "bonk")
		garden.float_text(d, "💥", Color.WHITE)
		if not await d._wait(job, 0.55 if times > 0 else 0.35):
			return false
	if times > 0:
		return true
	# Round it, on the inside, while it's swinging.
	return await _along(d, job, stand + 0.2, s + 1.3, _pace(d, "run"), 0.75)


# ---- Sparring ----

func _partner(d: Dino) -> Dino:
	var best: Dino = null
	for o in garden.dinos:
		if o == d or o.is_asleep() or not o.is_free() or o.data.rest <= Tune.SLEEPY_AT + 10.0 or o.data.fullness < Tune.PLAY_MIN_FULLNESS:
			continue
		if best == null or d.data.friendship(o.data) > d.data.friendship(best.data):
			best = o
	return best


func _start_spar(d: Dino, asked: bool) -> void:
	if not _spar.is_empty():
		if asked:
			Game.say("The mat's busy! Wait for %s and %s to finish." % [_spar[0].data.name, _spar[1].data.name])
		return
	var o := _partner(d)
	if o == null:
		if asked:
			Game.say("Nobody's free to spar with %s right now." % d.data.name)
			Sfx.play("no")
		return
	_spar = [d, o]
	await _bout(d, o, asked)
	_spar = []


## A friendly bout: they face each other over the middle of the mat and take
## turns bonking, the stronger more often, till one's pushed off the edge.
func _bout(a: Dino, b: Dino, asked: bool) -> void:
	var P: Dictionary = Tune.PRACTICE
	var jobs := [a._start_job("spar"), b._start_job("spar")]
	var two := [a, b]
	for d: Dino in two:
		d.data.change("rest", -P.REST * 0.7)
		d.data.change("fullness", -P.FULLNESS * 0.7)
	Game.say("%s and %s are having a friendly bout! 🤼" % [a.data.name, b.data.name])
	var ok := func() -> bool: return is_instance_valid(a) and is_instance_valid(b) and a._alive(jobs[0]) and b._alive(jobs[1])
	var apart: float = (a.nose() + b.nose()) * 0.5 + 0.06
	var here := func(i: int, shift: float) -> Vector3: return mid + Vector3((-1.0 if i == 0 else 1.0) * apart + shift, 0, 0)
	# (Each comes in from its own side.)
	b._walk(jobs[1], here.call(1, 0.0), Tune.IDLE.RUN_SPEED)
	if not await a._walk(jobs[0], here.call(0, 0.0), Tune.IDLE.RUN_SPEED):
		_stop(two, jobs)
		return
	for i in 60:
		if not ok.call() or not b._walking:
			break
		await a._wait(jobs[0], 0.1)
	if not ok.call() or b.position.distance_to(here.call(1, 0.0)) > 0.6:
		_stop(two, jobs)
		return
	a._face_toward(b.position)
	b._face_toward(a.position)
	if not await a._wait(jobs[0], 0.5) or not ok.call():
		_stop(two, jobs)
		return
	Sfx.play("go")
	var pa := 30.0 + float(a.data.stats.get("power", 0))
	var pb := 30.0 + float(b.data.stats.get("power", 0))
	var shift := 0.0
	var edge := _mat_r() * 0.62
	for turn in P.BOUT_MOST:
		var first: bool = randf() < clampf(pa / (pa + pb), 0.2, 0.8)
		var hit: Dino = a if first else b
		var got: Dino = b if first else a
		hit.butt()
		if not await hit._wait(jobs[0 if first else 1], 0.3) or not ok.call():
			_stop(two, jobs)
			return
		Sfx.play("bonk", randf_range(0.9, 1.1))
		garden.float_text(got, "💥", Color.WHITE)
		got._oops = 0.45
		got.hop(1.8)
		var to := shift + (1.0 if first else -1.0) * randf_range(P.SHOVE[0], P.SHOVE[1])
		var t := 0.0
		while t < 1.0:   # the one that's hit slides back, the other steps up
			await get_tree().process_frame
			if not is_inside_tree() or not ok.call():
				_stop(two, jobs)
				return
			t = minf(1.0, t + get_process_delta_time() / 0.3)
			got.position = here.call(1 if first else 0, lerpf(shift, to, 1.0 - pow(1.0 - t, 3.0)))
			hit.position = here.call(0 if first else 1, lerpf(shift, to, t * t))
		shift = to
		if absf(shift) > edge:
			break
		if not await a._wait(jobs[0], 0.35) or not ok.call():
			_stop(two, jobs)
			return
	var win: Dino = a if shift > 0.0 else b
	var lose: Dino = b if win == a else a
	Sfx.play("cheer")
	win._happy = 2.5
	win.hop(4.0)
	lose._happy = 1.2
	var level := win.data.befriend(lose.data, P.SPAR_FRIENDS)
	Game.say("%s wins the bout! Good game, %s. 🤝%s" % [win.data.name, lose.data.name, (" %s now." % level) if level != "" else ""])
	for d: Dino in two:
		for stat in P.EXP.spar:
			Game.train(d.data, stat, int(P.EXP.spar[stat]) if asked else ceili(P.EXP.spar[stat] * 0.5))
		d._done(jobs[two.find(d)], 1.8)


## Something came up for one of them: the other's free too.
func _stop(two: Array, jobs: Array) -> void:
	for i in 2:
		if is_instance_valid(two[i]) and two[i]._alive(jobs[i]):
			two[i]._done(jobs[i], 0.5)
