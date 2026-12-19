class_name Dino
extends Node3D
## One dino in the garden: its 3D model (recolored with its colors), its
## little animations (walking legs, wagging tail, blinking, flapping), and
## what it does on its own (wander, nap, raid fruit, take dips) or when asked
## (eat, play, paddle, fly).
##
## Actions are "jobs": short async scripts. Starting a new one cancels the
## old one cleanly (each await checks it's still the current job), like the
## prototype's cancelable scenario scripts.

signal walk_done(ok: bool)

const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]
const WING_STAGES := ["nub", "small", "medium", "big"]
const HINTS := ["power", "run", "swim", "fly"]

var data: DinoData
var garden: Node                       # the garden (garden.gd)
var action := "idle"                   # what it's doing: idle, walk, eat, sleep, paddle, carried, bash, play, fly...
var selected := false:
	set(v):
		selected = v
		if _ring:
			_ring.visible = v

var _pivot: Node3D                     # holds the model; hops, lifting and tilting happen here
var _model: Node3D
var _parts := {}
var _rest := {}                        # each part's resting transform (after shaping)
var _base_rest := {}                   # ...as the model has it
var _body_mesh: MeshInstance3D
var _wings: Array[String] = []         # the wing parts shown now
var _shape := {}                       # hint shapes shown now (power, run, swim, fly)
var _curl_tune: Dictionary = Tune.CURL  # how its model curls up asleep (Tune.CURL_BY_MODEL)
var _shape_lift := 0.0                 # longer or shorter legs raise or lower the body
var _cocoon: MeshInstance3D
var _size_tick := 0.0
var _skin: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _shadow: MeshInstance3D           # the soft shadow under its feet
var _gear: Array[MeshInstance3D] = []  # its accessory meshes (shown when worn)
var _zzz: Label3D
var _heart_amt := 0.0                  # 0: the tail ball, 1: popped into a heart
var _love_at := 8.0                    # a very happy dino's next spontaneous heart
var _love := 0.0                       # seconds of spontaneous heart left
var _ball_size := 1.0
var _nest: Decor                       # the cozy nest it's napping in (or heading for)
var _held_fruit: Node3D

var _job := 0
var _t := 0.0
var _next_think := 1.0
var _path: Array[Vector3] = []
var _speed := 1.0
var _walking := false
var _stride := 0.0
var _leg_amp := 0.0
var _face := 0.0
var _face_goal := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _happy := 0.0                      # seconds of happy face + fast wag left
var _flash := 0.0
var _flap := 0.0                       # seconds of wing flapping left
var _hop_y := 0.0
var _hop_v := 0.0
var _lift := 0.0                       # carried: how high it dangles
var _lift_goal := 0.0
var _wade := 0.0                       # 0 on land, 1 swimming
var _wade_goal := 0.0
var _curl := 0.0                       # 0 standing, 1 curled up asleep
var _nod := 0.0                        # bite nod
var _shake_no := 0.0                   # shaking its head "no thanks"
var _lunge := 0.0                      # bashing a tree
var _fade := 0.0


func setup(d: DinoData, g: Node) -> void:
	data = d
	garden = g
	name = "Dino_" + d.name
	position = Vector3(d.pos.x, 0, d.pos.y)
	_face = randf_range(-0.8, 0.8)
	_face_goal = _face
	rotation.y = _face

	_pivot = Node3D.new()
	add_child(_pivot)
	_build_model()

	# Picking: taps, holds and drags find the dino through this.
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.72
	shape.shape = sphere
	shape.position = Vector3(0, 0.7, 0.0)
	body.add_child(shape)
	add_child(body)

	# The gold ring round the chosen dino's feet.
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	_ring.mesh = torus
	_ring.scale = Vector3(1, 0.15, 1)
	_ring.position.y = 0.02
	_ring.material_override = Look.flat(Color("#f2cd4a"))
	_ring.visible = false
	add_child(_ring)
	_shadow = Look.contact_shadow(Tune.SHADOW.DINO)
	add_child(_shadow)

	_zzz = _label("z Z z", Color("#5a6fb0"), 64)
	_zzz.position = Vector3(0.2, 1.75, 0)
	_zzz.visible = false
	add_child(_zzz)
	if d.cocoon_left > 0.0:
		_enter_cocoon()
	elif d.asleep:
		action = "sleep"
		_curl = 1.0


## Loads its species' model and dresses it (again after evolving).
func _build_model() -> void:
	if _model:
		_model.queue_free()
	_parts.clear()
	_rest.clear()
	_base_rest.clear()
	_skin.clear()
	var mname := model_name(data)
	_model = load("res://models/%s.glb" % mname).instantiate()
	_curl_tune = Tune.CURL.merged(Tune.CURL_BY_MODEL.get(mname, {}), true)
	_pivot.add_child(_model)
	for node in _model.find_children("*", "Node3D", true, false):
		_parts[node.name] = node
		_rest[node.name] = node.transform
		_base_rest[node.name] = node.transform
	_body_mesh = _parts.get("Body") as MeshInstance3D
	for mi in Look.meshes(_model):
		if mi.name.begins_with("Acc_"):
			continue
		if mi.name.begins_with("Eye"):
			mi.material_override = Look.eye()
		else:
			mi.material_override = Look.skin()
			_skin.append(mi)
	if _parts.has("TailHeart"):
		_parts["TailHeart"].visible = false
	dress()
	apply_colors()
	apply_size()
	if _fade > 0.0:
		var f := _fade
		_fade = -1.0
		set_fade(f)


## Which 3D model a dino wears: babies have their own (the species'
## baby_model), grown dinos their species' model.
static func model_name(d: DinoData) -> String:
	var sp: Dictionary = Tune.SPECIES.get(d.species, Tune.SPECIES.blob)
	if d.baby and sp.has("baby_model"):
		return sp.baby_model
	return sp.get("model", d.species)


func _label(text: String, color: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Color.WHITE
	l.outline_size = 12
	l.font_size = size
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	return l


## Puts on what it's wearing (data.accessories), hides the rest.
func dress() -> void:
	_gear = Gear.dress(_model, data.accessories)
	Gear.set_shape(_gear, "curl", _curl)
	if _shape:
		for k in _shape:
			Gear.set_shape(_gear, k, _shape[k])


## Wears an owned accessory (in its slot), or takes it off if already worn.
func wear(it: String) -> void:
	var slot := Gear.slot_of(it)
	if data.accessories.get(slot, "") == it:
		data.accessories.erase(slot)
	else:
		data.accessories[slot] = it
		_love = 1.5
		Sfx.play("pet")
	dress()
	Game.save_game()


func apply_colors() -> void:
	var main := Color(data.color)
	var tummy := Color(data.tummy if data.tummy != "" else Tune.DEFAULT_TUMMY)
	for mi in _skin:
		mi.set_instance_shader_parameter("main_color", main)
		mi.set_instance_shader_parameter("tummy_color", tummy)
		mi.set_instance_shader_parameter("accent_color", main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))
		mi.set_instance_shader_parameter("finish", Tune.FINISH_IDS.get(data.finish, 0.0))


## Size, wings and body shape: babies are smaller; wings show the stage its
## Fly has reached; hint shapes lean the body toward an evolution.
func apply_size() -> void:
	var sp: Dictionary = Tune.SPECIES.get(data.species, {})
	_model.scale = Vector3.ONE * sp.get("scale", 1.0) * data.size()
	_shape = data.shape_weights()
	var power: float = _shape.get("power", 0.0)
	var run: float = _shape.get("run", 0.0)
	var swim: float = _shape.get("swim", 0.0)
	var fly: float = _shape.get("fly", 0.0)
	if _body_mesh and _body_mesh.mesh and _body_mesh.mesh.get_blend_shape_count() > 0:
		for k in HINTS:
			var i := _body_mesh.find_blend_shape_by_name(k)
			if i >= 0:
				_body_mesh.set_blend_shape_value(i, _shape.get(k, 0.0))
			Gear.set_shape(_gear, k, _shape.get(k, 0.0))
	# Legs: long for runners, stubby flippers for swimmers, thick for power.
	var thick := 1.0 + 0.22 * power + 0.3 * swim
	var leg_scale := Vector3(thick, 1.0 + 0.45 * run - 0.3 * swim, thick)
	for leg in LEGS:
		_reshape(leg, leg_scale)
	_shape_lift = 0.3 * (0.45 * run - 0.3 * swim)
	# Tail: longer for runners, a wide flat paddle for swimmers.
	_reshape("Tail", Vector3(1.0 + 0.4 * swim + 0.12 * power, 1.0 - 0.25 * swim, 1.0 + 0.3 * run))
	# Wings: the stage its Fly has reached (or the species' fixed wings).
	var stage: String
	var wing: float
	if sp.has("fixed_wings"):
		stage = sp.fixed_wings
		var g: Array = Tune.WINGS.FIXED_GROWTH
		wing = lerpf(g[0], g[1], clampf(float(data.stats.get("fly", 0)) / g[2], 0.0, 1.0))
	else:
		var ws: Array = data.wing_stage()
		stage = ws[0]
		wing = lerpf(Tune.WINGS.WITHIN_STAGE[0], Tune.WINGS.WITHIN_STAGE[1], ws[1]) * (1.0 + 0.35 * fly)
	_wings.clear()
	for side in ["L", "R"]:
		for st in WING_STAGES:
			var n := "Wing%s_%s" % [side, st]
			if not _parts.has(n):
				continue
			_parts[n].visible = st == stage
			if st == stage:
				_reshape(n, Vector3.ONE * wing)
				_wings.append(n)


func _reshape(n: String, s: Vector3) -> void:
	if _base_rest.has(n):
		var b: Transform3D = _base_rest[n]
		_rest[n] = Transform3D(b.basis * Basis.from_scale(s), b.origin)


## Fades it out of the way (0 = solid, 1 = gone), when it stands in front
## of the dino the camera is zoomed in on.
func set_fade(f: float) -> void:
	if absf(f - _fade) < 0.01:
		return
	_fade = f
	for mi in Look.meshes(_model):
		mi.transparency = f
	_ring.transparency = f


func is_asleep() -> bool:
	return action == "sleep"


func is_free() -> bool:
	return action == "idle" or action == "walk"


## Where its mouth is (for fruit and bites), in world space.
func mouth_point() -> Vector3:
	var s: float = _model.scale.x
	return global_transform * Vector3(0, 0.88 * s, 0.82 * s)


# ---- Every frame ----

func _process(delta: float) -> void:
	_t += delta
	_needs(delta)
	_move(delta)
	if action == "idle" and _t >= _next_think:
		_think()
	_animate(delta)


func _needs(delta: float) -> void:
	var minutes := delta / 60.0
	var hunger: float = Tune.DRAIN.ASLEEP_HUNGER if is_asleep() else 1.0
	data.change("fullness", -Tune.DRAIN.FULLNESS_PER_MIN * minutes * hunger)
	data.change("affection", -Tune.DRAIN.AFFECTION_PER_MIN * minutes)
	if is_asleep():
		data.change("rest", Tune.NAP_REST_PER_SEC * delta * (Tune.NEST_REST_BONUS if _nest else 1.0))
		if data.rest >= Tune.NEED_MAX:
			wake()
	else:
		data.change("rest", -Tune.DRAIN.REST_PER_MIN * minutes)
	data.age_min += minutes
	data.pos = Vector2(position.x, position.z)
	if action == "cocoon":
		data.cocoon_left -= delta
		if data.cocoon_left <= 0.0:
			_open_cocoon()
	elif data.baby:
		if data.grow_by(delta, Game.fast_grow):
			_grow_up()
		_size_tick += delta
		if _size_tick > 0.5:
			_size_tick = 0.0
			apply_size()


func _move(delta: float) -> void:
	if not _walking:
		return
	if _path.is_empty():
		_walking = false
		walk_done.emit(true)
		return
	var target := _path[0]
	var to := Vector3(target.x - position.x, 0, target.z - position.z)
	var dist := to.length()
	var step := _speed * delta
	if dist <= step:
		position = Vector3(target.x, 0, target.z)
		_path.pop_front()
	else:
		position += to / dist * step
		_face_goal = atan2(to.x, to.z)
	position.y = garden.ground_height(position)   # up and over the bridge
	_stride += step


func _animate(delta: float) -> void:
	if has_meta("test_turn"):
		_face_goal = get_meta("test_turn")
	_face = lerp_angle(_face, _face_goal, minf(1.0, delta * 7.0))
	rotation.y = _face
	_happy = maxf(0.0, _happy - delta)
	_flash = maxf(0.0, _flash - delta * 1.5)
	_flap = maxf(0.0, _flap - delta)
	_blink = maxf(0.0, _blink - delta)
	_nod = maxf(0.0, _nod - delta * 4.0)
	_shake_no = maxf(0.0, _shake_no - delta)
	_lunge = maxf(0.0, _lunge - delta * 2.5)
	_lift = lerpf(_lift, _lift_goal, minf(1.0, delta * 10.0))
	_wade = lerpf(_wade, _wade_goal, minf(1.0, delta * 3.0))
	_curl = lerpf(_curl, 1.0 if is_asleep() else 0.0, minf(1.0, delta * 3.0))
	if _t >= _next_blink:
		_blink = 0.14
		_next_blink = _t + randf_range(2.5, 6.0)

	# Hops: a little jump with gravity.
	if _hop_v != 0.0 or _hop_y > 0.0:
		_hop_y += _hop_v * delta
		_hop_v -= 14.0 * delta
		if _hop_y <= 0.0:
			_hop_y = 0.0
			_hop_v = 0.0

	# Walking: legs swing in diagonal pairs and the body bobs.
	var walking := _walking and action != "carried"
	_leg_amp = lerpf(_leg_amp, clampf(_speed * 0.3, 0.3, 0.75) if walking else 0.0, minf(1.0, delta * 8.0))
	var swing := sin(_stride * 7.0) * _leg_amp
	var bob := absf(sin(_stride * 7.0)) * 0.05 * _leg_amp / 0.5
	var breathe := 1.0 + sin(_t * 2.2) * 0.012 * (2.0 if is_asleep() else 1.0)

	var carried := action == "carried"
	var dangle := sin(_t * 3.0) * 0.35 if carried else 0.0
	var paddle := sin(_t * 6.0) * 0.5 * _wade
	_leg("LegFL", swing + dangle + paddle, -1.25)
	_leg("LegBR", swing + dangle + paddle, 1.25)
	_leg("LegFR", -swing - dangle - paddle, -1.25)
	_leg("LegBL", -swing - dangle - paddle, 1.25)

	# The whole dino: hops, dangling, sinking into the pond, curling up.
	var s: float = _model.scale.x
	var nested := 0.12 if _nest and is_asleep() else 0.0
	_pivot.position = Vector3(0, nested + _hop_y + _lift + bob + _shape_lift * s - _wade * 0.33 * s - _curl * Tune.CURL.SINK * s, _lunge * 0.35)
	# The shadow stays on the ground, smaller and fainter the higher it goes
	# (hidden while it swims: the water's in the way).
	var up := maxf(0.0, _hop_y + _lift + bob)
	var k := clampf(1.0 - up * Tune.SHADOW.FLY_SHRINK, 0.35, 1.0)
	_shadow.scale = Vector3.ONE * s * k * (1.15 if _curl > 0.5 else 1.0)
	_shadow.visible = _wade < 0.3 and _cocoon == null
	_pivot.rotation = Vector3(
		_nod * 0.18 + _curl * 0.05 - _lunge * 0.25,
		sin(_shake_no * 25.0) * 0.25 * minf(1.0, _shake_no * 3.0),
		sin(_t * 1.6) * 0.06 * _wade + (sin(_t * 2.0) * 0.12 if carried else 0.0))
	_pivot.scale = Vector3(1.0, breathe, 1.0)

	# Tail: a lazy sway, a fast wag when happy, curled round when asleep.
	var wag := 0.0
	if _parts.has("Tail"):
		wag = sin(_t * (14.0 if _happy > 0.0 else 3.0)) * (0.55 if _happy > 0.0 else 0.12)
		_set_part("Tail", Basis(Vector3.UP, wag * (1.0 - _curl) + _curl * Tune.CURL.TAIL_TURN) * Basis(Vector3.RIGHT, _curl * Tune.CURL.TAIL_DOWN))
	_tail_ball(delta, wag)

	# Wings: flapping, or a gentle rest.
	var flap := sin(_t * 22.0) * 0.8 if _flap > 0.0 else sin(_t * 2.0) * 0.05
	for w in _wings:
		_set_part(w, Basis(Vector3.BACK, flap if w.begins_with("WingR") else -flap))
	if _cocoon and _cocoon.visible:
		_cocoon.rotation.z = sin(_t * 2.3) * 0.06 + sin(_t * 9.0) * 0.02 * maxf(0.0, 3.0 - data.cocoon_left)
		_cocoon.scale = Vector3.ONE * (1.0 + sin(_t * 1.7) * 0.02)

	# Curling up: the body's shape, and the horns along with the head.
	if _body_mesh and _body_mesh.mesh:
		var ci := _body_mesh.find_blend_shape_by_name("curl")
		if ci >= 0:
			_body_mesh.set_blend_shape_value(ci, _curl)
	Gear.set_shape(_gear, "curl", _curl)
	for h in ["HornL", "HornR", "HornNose"]:
		if _parts.has(h):
			_set_part(h, Basis())

	# Eyes: blinking, closed asleep, happy squint.
	var closed := _blink > 0.0 or _curl > 0.5 or _happy > 0.25
	for e in ["EyeL", "EyeR"]:
		_set_part(e, Basis.from_scale(Vector3(1, 0.14 if closed else 1.0, 1)))

	for mi in _skin:
		mi.set_instance_shader_parameter("flash", _flash)
	_zzz.visible = is_asleep()
	if _zzz.visible:
		_zzz.position.y = 1.75 + sin(_t * 1.5) * 0.08


## The tail ball: bounces with the wag, perks up when happy, droops when
## lonely or sleepy, and pops into a heart while petted or very happy.
func _tail_ball(delta: float, wag: float) -> void:
	if not _parts.has("TailBall"):
		return
	var t := Tune.TAIL
	# A very happy dino now and then shows a heart all on its own.
	if data.affection >= 85.0 and not is_asleep() and _t >= _love_at:
		_love = 1.6
		_love_at = _t + randf_range(9.0, 16.0)
	_love = maxf(0.0, _love - delta)
	var hearty := (_happy > 0.0 or _love > 0.0) and not is_asleep() and action != "cocoon"
	_heart_amt = move_toward(_heart_amt, 1.0 if hearty else 0.0, delta / t.HEART_POP)
	var goal := 1.0
	if _happy > 0.0:
		goal = t.PERK
	elif data.affection < t.LOW or data.rest < t.LOW:
		goal = t.DROOP
	_ball_size = lerpf(_ball_size, goal, minf(1.0, delta * 4.0))
	# Squash and stretch with the wag, and a little jiggle on hops.
	var jiggle := 1.0 + absf(wag) * 0.12 + clampf(_hop_v * 0.02, -0.1, 0.1)
	var pop := _heart_amt
	var ball_k := _ball_size * (1.0 - smoothstep(0.0, 0.6, pop))
	var ball: Node3D = _parts["TailBall"]
	var rb: Transform3D = _rest["TailBall"]
	ball.visible = ball_k > 0.02
	ball.transform = Transform3D(rb.basis * Basis.from_scale(Vector3(jiggle, 1.0 / jiggle, jiggle) * ball_k), rb.origin)
	if _parts.has("TailHeart"):
		var heart: Node3D = _parts["TailHeart"]
		# Pops in with a little overshoot, then beats.
		var k := smoothstep(0.3, 1.0, pop)
		k *= 1.0 + 0.25 * sin(k * PI)
		k *= 1.0 + 0.08 * maxf(0.0, sin(_t * TAU * t.HEART_BEAT)) * pop
		heart.visible = k > 0.02
		if heart.visible:
			var cam: Vector3 = garden.camera_position()
			var dir := cam - heart.global_position
			var yaw := atan2(dir.x, dir.z)
			var base_scale: Vector3 = _base_rest["TailHeart"].basis.get_scale()
			heart.global_basis = Basis(Vector3.UP, yaw) * Basis.from_scale(base_scale * _model.scale.x * k)


func _leg(n: String, swing: float, tuck: float) -> void:
	if not _parts.has(n):
		return
	_set_part(n, Basis(Vector3.RIGHT, swing + tuck * _curl * 1.0))


func _set_part(n: String, rot: Basis) -> void:
	if not _parts.has(n):
		return
	var r: Transform3D = _rest[n]
	var t := Transform3D(r.basis * rot, r.origin)
	if _curl > 0.001 and not n.begins_with("Leg") and n != "Tail":
		t = _curled(t)
	_parts[n].transform = t


static func _sstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Where a rigid part (eyes, horns, wings) goes as the head and neck swing
## round to curl up asleep, the same move the body's "curl" shape makes.
func _curled(t: Transform3D) -> Transform3D:
	var c: Dictionary = _curl_tune
	var p := t.origin   # model space; Blender's (x, y, z) = (x, -z, y)
	var w: float
	if c.has("PLANE"):
		var pl: Array = c.PLANE
		w = _sstep(pl[4], pl[5], (-p.z - pl[0]) * pl[2] + (p.y - pl[1]) * pl[3])
	else:
		w = _sstep(c.Z[0], c.Z[1], p.y) * _sstep(c.Y[0], c.Y[1], -p.z)
	if w <= 0.0:
		return t
	var turn := Basis(Vector3.UP, c.TURN * w)
	var pivot := Vector3(0, 0, -c.PIVOT_Y)
	var full := Transform3D(turn * t.basis, turn * (p - pivot) + pivot + Vector3(c.OUT * w, -c.DROP * w, 0))
	return t.interpolate_with(full, _curl)


# ---- Jobs (cancelable little scripts) ----

func _start_job(what: String) -> int:
	_job += 1
	_stop_walk()
	action = what
	return _job


func _alive(job: int) -> bool:
	return job == _job and is_inside_tree()


func _done(job: int, pause := -1.0) -> void:
	if not _alive(job):
		return
	action = "idle"
	_wade_goal = 0.0
	_next_think = _t + (pause if pause >= 0.0 else randf_range(Tune.IDLE.WAIT_MIN, Tune.IDLE.WAIT_MAX))


func _stop_walk() -> void:
	if _walking:
		_walking = false
		_path.clear()
		walk_done.emit(false)


func _wait(job: int, seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return _alive(job)


## Walks to a spot (around the pond unless wading). False if interrupted.
func _walk(job: int, to: Vector3, speed: float, wade := false) -> bool:
	if not _alive(job):
		return false
	_path = garden.route(position, to, wade)
	_speed = speed * (0.8 if wade else 1.0)
	_walking = true
	var ok: bool = await walk_done
	return ok and _alive(job)


func _face_toward(p: Vector3) -> void:
	_face_goal = atan2(p.x - position.x, p.z - position.z)


func cancel() -> void:
	if action == "sleep" or action == "carried":
		return
	_start_job("idle")
	_drop_held_fruit()
	action = "idle"
	_wade_goal = 0.0


## Idle life: what it does when nobody's asking anything of it.
func _think() -> void:
	_next_think = _t + randf_range(Tune.IDLE.WAIT_MIN, Tune.IDLE.WAIT_MAX)
	if data.rest <= Tune.SLEEPY_AT:
		nap()
		return
	var playful: float = data.traits.get("playful", 0.4)
	if data.fullness < Tune.FALLEN.EAT_BELOW:
		var fruit: Node3D = garden.nearest_ground_fruit(position)
		if fruit and randf() < Tune.FALLEN.GRAZE_CHANCE:
			graze(fruit)
			return
	if data.fullness < Tune.IDLE.RAID_BELOW:
		var plant: Node3D = garden.plant_to_raid(self, randf() < 0.4 + playful * 0.2)
		if plant:
			raid(plant, false)
			return
	if randf() < Tune.POND.DIP_CHANCE * (1.0 + playful):
		paddle(true)
		return
	var r := randf()
	if r < Tune.IDLE.WALK_CHANCE:
		wander()
	elif r < Tune.IDLE.WALK_CHANCE + Tune.IDLE.HOP_CHANCE:
		hop()
	else:
		_face_goal = _face + randf_range(-1.6, 1.6)


func wander() -> void:
	var job := _start_job("walk")
	var to: Vector3 = garden.random_lawn_point(position)
	await _walk(job, to, Tune.IDLE.WALK_SPEED * randf_range(0.8, 1.15))
	_done(job)


func hop(height := 3.2) -> void:
	if _hop_y <= 0.0:
		_hop_v = height


# ---- Napping ----

## Curls up for a nap: in the nearest free cozy nest if there is one (it
## toddles over first), else right where it is.
func nap(nest: Decor = null) -> void:
	if is_asleep() or action == "to_nest":
		return
	if nest == null:
		nest = garden.free_nest(self)
	if nest:
		_leave_nest()
		nest.user = self
		_nest = nest
		var job := _start_job("to_nest")
		Game.say("%s is sleepy and toddles off to the cozy nest. 🪺" % data.name)
		if not await _walk(job, nest.position, Tune.IDLE.WALK_SPEED):
			if _nest == nest and action != "sleep":
				_leave_nest()
			return
		_face_toward(garden.camera_position())
	_start_job("sleep")
	data.asleep = true
	Sfx.play("yawn")
	Game.say("%s is worn out and curled up for a nap. 💤" % data.name)


func _leave_nest() -> void:
	if _nest and is_instance_valid(_nest) and _nest.user == self:
		_nest.user = null
	_nest = null


## Testing: walks somewhere (across the bridge if need be).
func walk_to_test(to: Vector3) -> void:
	var job := _start_job("walk")
	await _walk(job, to, Tune.IDLE.WALK_SPEED)
	_done(job)


func wake(early := false) -> void:
	if not is_asleep():
		_leave_nest()
		return
	_leave_nest()
	data.asleep = false
	action = "idle"
	_next_think = _t + 1.5
	if early:
		# Woken early: a little grumpy, more the less rested it is.
		var penalty := maxf(1.0, Tune.WAKE_PENALTY_MAX * (1.0 - data.rest / Tune.NEED_MAX))
		data.change("affection", -penalty)
		Game.say("%s got woken up early and is a little grumpy. (💕 -%d)" % [data.name, roundi(penalty)])
	else:
		Game.say("%s woke up, fully rested! ☀️" % data.name)


# ---- Touch ----

func pet() -> void:
	Sfx.play("pet")
	_flash = 1.0
	if action == "cocoon":
		Game.say("Something's stirring inside %s's cocoon… 💙" % data.name)
		return
	if is_asleep():
		data.change("affection", 1)   # gentle enough that it stays asleep
		return
	data.change("affection", Tune.TOUCH.PET_AFFECTION)
	data.bond = minf(100.0, data.bond + 0.05)
	_happy = 1.2
	garden.float_text(self, "♥", Color("#f06292"))
	if action == "walk" or action == "idle":
		_start_job("idle")
		_next_think = _t + Tune.IDLE.QUIET_AFTER_ACTION
		_face_goal = atan2(garden.camera_position().x - position.x, garden.camera_position().z - position.z)


func can_carry() -> bool:
	return action != "cocoon"


func start_carry() -> void:
	if is_asleep():
		wake(true)
	_start_job("carried")
	_drop_held_fruit()
	_lift_goal = Tune.TOUCH.CARRY_LIFT
	_wade_goal = 0.0
	data.change("affection", Tune.TOUCH.CARRY_AFFECTION)
	_happy = 0.6
	Sfx.play("hop")


func carry_to(p: Vector3) -> void:
	var to := Vector3(p.x, 0, p.z)
	var d := to - position
	if d.length() > 0.02:
		_face_goal = atan2(d.x, d.z) * 0.3 + _face_goal * 0.7
	position = to


func set_down() -> void:
	_lift_goal = 0.0
	position = garden.clamp_to_lawn(position)
	action = "idle"
	_next_think = _t + 1.0
	if garden.in_pond(position):
		paddle(false, true)
	elif garden.in_water(position):
		# Set down in the river: a splash, and it paddles out to the bank.
		Sfx.play("splash")
		var bank: Vector3 = GardenMap.nearest_dry(position, 0.5)
		Game.say("Splash! %s paddled out of the river. 💦" % data.name)
		position = bank
	else:
		position.y = garden.ground_height(position)
		_happy = 0.5


# ---- Eating, bite by bite ----

## Feeds it a fruit from the basket. False if it turned it down.
func feed(fruit_id: String) -> bool:
	if action == "carried" or action == "cocoon":
		return false
	if data.fullness >= Tune.FULL_THRESHOLD:
		_shake_no = 0.7
		Sfx.play("no")
		Game.say("%s is full and turned it down. 🙅" % data.name)
		return false
	if is_asleep():
		wake(true)
	Game.add_fruit(fruit_id, -1)
	var job := _start_job("eat")
	_face_goal = atan2(garden.camera_position().x - position.x, garden.camera_position().z - position.z)
	await eat_bites(job, fruit_id)
	_done(job, 1.0)
	return true


## The one way every dino eats: the fruit sits at its mouth and shrinks
## with each bite. Fullness comes a quarter per bite; Stamina exp is handed
## out along the way. Interrupted? It keeps what it already ate.
func eat_bites(job: int, fruit_id: String) -> void:
	var base := Game.base_fruit(fruit_id)
	var f: Dictionary = Tune.FRUITS.get(base, Tune.FRUITS.apple)
	var huge := fruit_id.begins_with("huge")
	var fullness: float = f.fullness * (2.0 if huge else 1.0)
	var sections: int = f.stamina * (2 if huge else 1)
	if f.has("affection"):   # heart fruit: lots of Affection and a burst of hearts
		data.change("affection", f.affection)
		_love = 3.0
		garden.float_text(self, "💗💗💗", Color("#f06292"))
	var bites: int = Tune.EATING.BITES
	_held_fruit = FruitLook.make(base, huge)
	garden.add_child(_held_fruit)
	_held_fruit.global_position = mouth_point()
	var given := 0
	for b in bites:
		if not await _wait(job, Tune.EATING.BITE_TIME):
			_drop_held_fruit()
			return
		_nod = 1.0
		Sfx.play("eat", randf_range(0.9, 1.2))
		data.change("fullness", fullness / bites)
		if data.baby:   # food helps a baby grow up
			data.grow_by(fullness / bites * Tune.EVOLVE.FEED_SECONDS, Game.fast_grow)
		var due := floori(float(b + 1) * sections / bites)
		if due > given:
			Game.train(data, "stamina", due - given)
			given = due
		if _held_fruit:
			_held_fruit.scale = Vector3.ONE * (1.0 - float(b + 1) / bites * 0.85)
			_held_fruit.global_position = mouth_point()
	_drop_held_fruit()
	var fav := base == data.favorite
	if fav:
		Game.train(data, "stamina", Tune.FAVORITE_STAMINA)
		_happy = 2.0
		garden.float_text(self, "💖", Color("#f06292"))
	Game.say("%s ate %s%s 😋%s" % [data.name, "a huge " if huge else "a ", f.label, " Its favorite! 💖" if fav else ""])


func _drop_held_fruit() -> void:
	if _held_fruit:
		_held_fruit.queue_free()
		_held_fruit = null


## Peckish: walks over to fruit on the grass and eats it.
func graze(fruit: Node3D) -> void:
	var job := _start_job("walk")
	fruit.set_meta("claimed", self)
	var spot: Vector3 = fruit.global_position + (position - fruit.global_position).normalized() * 0.7
	if not await _walk(job, spot, Tune.IDLE.WALK_SPEED * 1.2):
		if is_instance_valid(fruit):
			fruit.remove_meta("claimed")
		return
	if not is_instance_valid(fruit) or not fruit.is_inside_tree():
		_done(job)
		return
	var id: String = fruit.get_meta("fruit")
	garden.remove_ground_fruit(fruit)
	_face_toward(fruit.global_position)
	action = "eat"
	await eat_bites(job, id)
	_done(job)


## Hungry (or asked): bash a tree or root around in a bush for fruit.
func raid(plant: Node3D, asked: bool) -> void:
	var job := _start_job("bash")
	var front: Vector3 = plant.front_spot(position)
	if not await _walk(job, front, Tune.IDLE.RUN_SPEED if asked else Tune.IDLE.WALK_SPEED * 1.3):
		return
	_face_toward(plant.global_position)
	if not await _wait(job, 0.3):
		return
	var fruit: Array = []
	if plant.is_tree():
		# Rear back, then a big bonk.
		for i in 2:
			_lunge = 1.0
			if not await _wait(job, 0.2):
				return
			Sfx.play("bonk")
			plant.shake()
			if not await _wait(job, 0.35):
				return
		fruit = plant.take_ripe(99)
		var power: int = Tune.BASH.POWER_EXP if fruit.size() > 0 else Tune.BASH.UNRIPE_POWER_EXP
		Game.train(data, "power", power)
		if fruit.is_empty():
			Game.say("%s bashed the tree, but nothing's ripe yet. 🌱 💪 Power exp +%d" % [data.name, power])
	else:
		for i in 3:
			_nod = 1.0
			Sfx.play("rustle")
			plant.shake()
			if not await _wait(job, 0.35):
				return
		fruit = plant.take_ripe(99)
		if fruit.is_empty():
			Game.say("%s rooted around in the bush, but no berries are ripe yet. 🌱" % data.name)
	if fruit.is_empty():
		_done(job)
		return
	var dropped: Array = garden.drop_fruit(plant, fruit)
	Game.say("%s %s! %d fell on the grass: tap to put them in the basket. 🧺" % [
		data.name, "bashed the tree" if plant.is_tree() else "rummaged in the bush", dropped.size()])
	# Hungry? It eats one straight away.
	if data.fullness < Tune.FALLEN.EAT_BELOW and not dropped.is_empty():
		if not await _wait(job, 0.7):
			return
		var pick: Node3D = dropped[0]
		if is_instance_valid(pick) and pick.is_inside_tree():
			graze(pick)
			return
	_done(job)


# ---- Care actions (from the card) ----

func _ready_to_train(verb: String) -> bool:
	if action == "cocoon":
		Game.say("%s is in its cocoon. Wait for it to open! 💙" % data.name)
		return false
	if data.rest <= Tune.SLEEPY_AT:
		Game.say("%s is too sleepy to %s. Let it rest. 💤" % [data.name, verb])
		if not is_asleep():
			nap()
		return false
	if data.fullness < Tune.PLAY_MIN_FULLNESS:
		Game.say("%s is too hungry to %s. Try feeding it first. 🍎" % [data.name, verb])
		return false
	if action == "carried":
		return false
	if is_asleep():
		wake(true)
	return true


func play() -> void:
	if not _ready_to_train("play"):
		return
	var job := _start_job("play")
	var p := Tune.PLAY
	data.change("affection", p.AFFECTION)
	data.change("rest", -p.REST)
	data.change("fullness", -p.FULLNESS)
	Game.say("%s zoomed around! Its little tail is going crazy." % data.name)
	_happy = 4.0
	for i in 3:
		var to: Vector3 = garden.random_lawn_point(position, 3.0)
		if not await _walk(job, to, Tune.IDLE.RUN_SPEED):
			return
		hop()
		if not await _wait(job, 0.35):
			return
	Game.train(data, "run", p.RUN)
	Game.train(data, "stamina", p.STAMINA)
	_done(job, 1.0)


func practice_fly() -> void:
	if not _ready_to_train("practice flying"):
		return
	var job := _start_job("fly")
	var f := Tune.FLY_PRACTICE
	data.change("rest", -f.REST)
	data.change("fullness", -f.FULLNESS)
	data.change("affection", f.AFFECTION)
	Game.say("%s flapped and flapped! 🪽" % data.name)
	_face_goal = atan2(garden.camera_position().x - position.x, garden.camera_position().z - position.z)
	for i in 3:
		_flap = 0.9
		hop(4.0)
		if not await _wait(job, 0.95):
			return
	var before: String = data.wing_stage()[0]
	Game.train(data, "fly", f.FLY)
	Game.train(data, "stamina", f.STAMINA)
	apply_size()
	if data.wing_stage()[0] != before:
		Game.say("%s's wings grew! 🪽✨" % data.name)
	_done(job, 1.0)


## A paddle in the pond: asked for (Swim + Stamina) or a dip on its own.
func paddle(on_own: bool, already_in := false) -> void:
	if not on_own and not already_in and not _ready_to_train("paddle"):
		return
	var job := _start_job("paddle")
	var pond: Vector3 = Tune.POND.CENTER
	var r: Vector2 = Tune.POND.RADIUS
	if not already_in:
		var side := -1.0 if position.x < pond.x else 1.0
		var edge := pond + Vector3(side * r.x * 1.15, 0, r.y * 0.2)
		if not await _walk(job, edge, Tune.IDLE.WALK_SPEED * 1.2):
			return
	_wade_goal = 1.0
	Sfx.play("splash")
	Game.say("%s %s 🌊" % [data.name, "went for a little dip." if on_own else "is paddling around the pond!"])
	for lap in Tune.POND.LAPS:
		var x := pond.x + (1.0 if lap % 2 else -1.0) * r.x * 0.55
		var to := Vector3(x, 0, pond.z + randf_range(-0.4, 0.4) * r.y)
		if not await _walk(job, to, 0.9, true):
			_wade_goal = 0.0
			return
	Sfx.play("splash")
	var out := pond + Vector3(clampf(position.x - pond.x, -r.x, r.x) * 0.6, 0, r.y * 1.6)
	if not await _walk(job, out, Tune.IDLE.WALK_SPEED, true):
		_wade_goal = 0.0
		return
	_wade_goal = 0.0
	var p := Tune.POND
	if on_own:
		Game.train(data, "swim", p.DIP_SWIM_EXP)
	else:
		data.change("rest", -p.REST)
		data.change("fullness", -p.FULLNESS)
		data.change("affection", p.AFFECTION)
		Game.train(data, "swim", p.SWIM_EXP)
		Game.train(data, "stamina", p.STAMINA_EXP)
	_done(job)


## While walking through water it sinks in (the garden checks each frame).
func _physics_process(_delta: float) -> void:
	if action == "paddle" and garden.in_pond(position, -0.2):
		_wade_goal = 1.0
	elif action == "paddle":
		_wade_goal = 0.0


# ---- Growing up and evolving ----

## A baby reaches the end of its childhood: the stat it trained most gets a
## grade better, and if one of Power / Fly / Run / Swim stood out it curls
## up in a blue cocoon to evolve (its new species is saved right away).
func _grow_up() -> void:
	var into := data.evolution_target()
	var top := data.most_trained()
	if top == "":
		top = Tune.EVOLVE.GRADE_BONUS.get(data.species, "stamina")
	data.grade_up(top)
	data.baby = false
	data.grow = 1.0
	if into != "":
		data.species = into
		data.cocoon_left = Tune.EVOLVE.COCOON_SECONDS
		_enter_cocoon()
		Game.say("%s is growing up and curled into a blue cocoon… 💙 (%s grade up!)" % [data.name, top.capitalize()])
	else:
		_build_model()   # from the baby model to the grown one (also sizes it)
		_happy = 2.5
		Sfx.play("level")
		garden.float_text(self, "✨", Color("#f2cd4a"))
		Game.say("%s grew up! (%s grade up!) 🎉" % [data.name, top.capitalize()])


func _enter_cocoon() -> void:
	_start_job("cocoon")
	data.asleep = false
	_lift_goal = 0.0
	if not _cocoon:
		_cocoon = MeshInstance3D.new()
		var egg := SphereMesh.new()
		egg.radius = 0.55
		egg.height = 1.3
		_cocoon.mesh = egg
		_cocoon.position.y = 0.62
		_cocoon.material_override = Look.flat(Color("#7fb8f0"), 3.2)
		add_child(_cocoon)
	_cocoon.visible = true
	_model.visible = false


func _open_cocoon() -> void:
	data.cocoon_left = 0.0
	_build_model()
	_model.visible = true
	if _cocoon:
		_cocoon.visible = false
	action = "idle"
	_next_think = _t + 3.0
	_happy = 3.0
	_flash = 1.0
	hop(4.0)
	Sfx.play("level")
	garden.float_text(self, "✨", Color("#f2cd4a"))
	var label: String = Tune.SPECIES.get(data.species, {}).get("label", data.species)
	Game.say("%s's cocoon opened: it evolved into a %s! ✨" % [data.name, label])
