extends Node3D
## Sheepy girl, walking about in the real garden. You steer her: she pets
## and hugs dinos, carries them in her arms, rocks them to sleep, twirls them
## round, feeds them by hand and throws a ball for anyone who'd like to play. She
## shakes trees and picks fruit, and from her signpost (signpost.gd) she goes to
## the other gardens, the Shop and the races, with whoever's in her arms.
## Optional: Settings, Extras (garden.play_as_girl).
## Model: concepts/sheepy_girl/make_dream.py -- --console. While she's out the
## dinos take her for "you" (garden.camera_position, near_you).

const Tune := preload("res://scripts/tune.gd")
const SIZE := 1.667            # the dinos are 60% of their size beside her in the drafts: here she's bigger instead
const WALK := 3.3              # m per second
const RUN := 6.2               # …sprinting (Shift, or the stick pushed right to its edge)
const RUN_FROM := 1.12         # how far out the stick has to be for that (1: where walking tops out)
const JUMP := 5.4              # m per second off the ground (about a metre up)…
const FALL := 14.5
const TURN := 11.0
const HIP := Vector3(0, 0.47, 0)
const LEG := 0.46
## Poses: how much of each (degrees for head, arms and legs; 0 to 1 for the shape keys). What a pose leaves out is 0.
const POSES := {
	"stand": {},
	"reach": {"reachL": 1.0, "reachR": 1.0, "head_x": -8.0, "open": 1.0},
	"pet": {"reachR": 1.0, "reachL": 0.25, "head_x": 2.0, "head_z": -9.0, "shut": 1.0},
	"hug": {"underL": 0.55, "reachL": 0.45, "underR": 0.55, "reachR": 0.45, "head_x": 0.0, "head_z": -12.0, "shut": 1.0},
	"hold": {"underL": 1.0, "underR": 0.85, "roundR": 0.15, "head_x": 7.0, "head_z": -10.0},
	"cuddle": {"underL": 1.0, "underR": 0.85, "roundR": 0.15, "head_x": 9.0, "head_z": -14.0, "shut": 1.0},
	"rock": {"underL": 1.0, "underR": 1.0, "head_x": 16.0, "head_z": -5.0},
	"up": {"reachL": 1.0, "reachR": 1.0, "armL_x": -50.0, "armR_x": -50.0, "head_x": -14.0, "open": 1.0},
	"ball": {"underL": 0.9, "underR": 0.9, "head_x": 3.0},
	"wind": {"reachR": 1.0, "armR_x": -105.0, "reachL": 0.5, "twist": -16.0, "head_x": -4.0},
	"throw": {"reachR": 1.0, "armR_x": -25.0, "twist": 20.0, "bow": 10.0, "open": 1.0},
	"fruit": {"underL": 0.8, "underR": 0.8, "reachL": 0.1, "reachR": 0.1, "head_x": 3.0},
	"give": {"reachL": 1.0, "reachR": 1.0, "head_x": 4.0, "head_z": -5.0},
	"shake": {"reachL": 1.0, "reachR": 1.0, "head_x": -6.0},
	"pluck": {"reachL": 1.0, "reachR": 1.0, "armL_x": -78.0, "armR_x": -78.0, "head_x": -18.0, "open": 1.0},
	"wave": {"reachR": 1.0, "armR_x": -92.0, "armR_z": -14.0, "head_z": 6.0, "open": 1.0},
}
## Where a baby is in her arms (her own units): spot, turn (degrees).
const SPOTS := {
	"hold": [Vector3(-0.015, 0.560, 0.205), Vector3(-45, 65, 0)],
	"rock": [Vector3(-0.01, 0.600, 0.222), Vector3(4, 76, 0)],
	"up": [Vector3(0.0, 0.86, 0.50), Vector3(-12, 180, 0)],
}
## How far out each kind has to be there, held, rocked and asleep, so its head and hers stay clear of each other
## (measured: tools/girl_clip.gd --fit; do that again after changing her or a dino's shape).
const FIT := {
	"baby": [0.24, 0.22, 0.21],
	"blob": [0.24, 0.21, 0.22], "blob/swim": [0.24, 0.28, 0.21], "blob/fly": [0.24, 0.31, 0.30], "blob/run": [0.25, 0.27, 0.28], "blob/power": [0.26, 0.24, 0.24],
	"triceratops": [0.22, 0.32, 0.21], "triceratops/swim": [0.27, 0.33, 0.23], "triceratops/fly": [0.26, 0.33, 0.22], "triceratops/run": [0.22, 0.35, 0.29], "triceratops/power": [0.30, 0.34, 0.26],
	"flyno": [0.20, 0.18, 0.18], "flyno/swim": [0.23, 0.18, 0.18], "flyno/fly": [0.19, 0.18, 0.18], "flyno/run": [0.20, 0.20, 0.18], "flyno/power": [0.23, 0.24, 0.19],
	"run_dino": [0.23, 0.20, 0.20], "run_dino/swim": [0.23, 0.20, 0.20], "run_dino/fly": [0.23, 0.19, 0.18], "run_dino/run": [0.24, 0.21, 0.18], "run_dino/power": [0.22, 0.23, 0.22],
	"swim_dino": [0.22, 0.20, 0.20], "swim_dino/swim": [0.26, 0.23, 0.27], "swim_dino/fly": [0.27, 0.30, 0.34], "swim_dino/run": [0.22, 0.18, 0.18], "swim_dino/power": [0.31, 0.29, 0.29],
}
const ROCK_OUT := 0.265
## …and how it settles there (Dino.strike).
const SETTLED := {
	"hold": {"flop": 0.45, "tuck": 0.6, "head": 0.02},
	"rock": {"flop": 0.7, "head": 0.12, "tuck": 0.6},
}
const SLEEPY_AFTER := 4.5      # seconds of rocking before a baby nods off
const LINE_CLOSE := [0.02, 1.2]
const REACH := 2.1             # m past a dino's nose at which its buttons come up

var garden: Node
var held: Dino = null          # the baby in her arms (its action's "carried", so everyone leaves it be)
var _has := false              # …and she has one
var near: Dino = null          # who the buttons are about…
var plant: Plant = null        # …or which tree or bush…
var at_post := false           # …or her signpost
var fallen: Node3D = null      # fruit on the grass near her
var sign_post: Node3D = null
var fruit := ""                # what she's holding out (it stays in your basket until it's eaten)
var _fruit: Node3D
var _fruit_k := 1.0            # 0 where she took it, 1 in her hands
var _fruit_from := Vector3.ZERO
var _goal := Vector3.ZERO      # where she's walking to
static var by_post := false    # she's just come from another garden…
static var bring := ""         # …with this dino (its id)…
static var bring_asleep := false
var ball: Decor = null         # her own ball (never saved)
var state := "free"            # free, busy (petting, hugging, lifting…), rock, up
var snoozing := false          # the baby in her arms is asleep

const Joining := preload("girl_play.gd")
var fun: Joining                 # the treadmill, parties, joining in with the dinos (girl_play.gd)

var _m: Node3D
var _parts := {}
var _home := {}
var _keys := {}                # "reachL" -> [[mesh, shape], …]
var _pose := "stand"
var _now := {}
var _more := {}                # on top of the pose: bowing down to a small dino, an arm up to a tall one
var _face := 0.0
var _face_goal := 0.0
var _speed := 0.0
var _stride := 0.0
var _running := false
var _dust := 0.0
var _perch := 0.0              # how high up she's standing (on a treadmill or a trampoline)
var _up := 0.0                 # how high she's jumped…
var _up_v := 0.0
var _land := 0.0               # …and the give in her knees as she lands
var _shadow: Node3D
var _jump_btn: Button
var _path: Array[Vector3] = []
var _then := Callable()        # what she does once she's there
var _chasing: Dino = null      # who she's on her way to
var _tries := 0
var _job := 0
var _t := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _rocked := 0.0
var _love_t := 0.0
var _spin := 0.0
var _bounce := 0.0
var _hold_k := 0.0             # 0 where it stood, 1 in her arms
var _scale_from := 1.0
var _lowering := false
var _hold_from := Transform3D()
var _hold_at := Transform3D()
var _stroke := 0.0
var _ball_in := false          # the ball's in her hands
var _thrown_at := -9.0
var _pal: Dino = null          # who she played with last

var _ui: CanvasLayer
var _root: Control
var _btns: Array[Button] = []
var _stick: Control
var _stick_finger := -99       # (-1: the mouse)
var _stick_way := Vector2.ZERO


func setup(g: Node) -> void:
	garden = g
	fun = Joining.new(self)
	process_priority = 10   # (after the dinos, so one in her arms goes where her arms go)
	_m = (load("res://player/girl.glb") as PackedScene).instantiate()
	_m.scale = Vector3.ONE * SIZE
	add_child(_m)
	for mi in Look.meshes(_m):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _dress(mi)
		mi.extra_cull_margin = 1.0
	for n in ["Torso", "HeadJ", "ArmL", "ArmR", "LegL", "LegR", "Plain_Whites", "Plain_Irises", "Plain_Lids", "Plain_Shut",
			"Plain_MouthNeutral", "Plain_MouthSmile", "Plain_MouthSmall", "Plain_MouthOpen"]:
		_parts[n] = _m.find_child(n, true, false)
		_home[n] = (_parts[n] as Node3D).transform
	for s in ["L", "R"]:
		for k in ["Reach", "Under", "Round"]:
			_keys[k.to_lower() + s] = _shapes(["Sleeve" + s, "Hand" + s], k)
		_keys["bend" + s] = _shapes(["Shin" + s, "Warmer" + s, "Shoe" + s], "Bend")
	_keys["stream"] = _shapes(["Hair"], "Stream")
	_shadow = Look.contact_shadow(0.62)
	add_child(_shadow)
	_settle_in()
	_face_goal = atan2(garden.camera.global_position.x - position.x, garden.camera.global_position.z - position.z)
	_face = _face_goal
	_build_ui()
	garden.visibility_changed.connect(func():
		if not garden.visible:   # (the shop, the races: she's not steered meanwhile)
			_root.visible = false)
	if bring != "":
		_arrive_with()
	else:
		Game.say("Push the stick right to its edge to run, or tap where you'd like to go." if Screen.touch else "WASD to walk, hold Shift to run, Space to jump.")
	_pose_her(1.0)


func _shapes(parts: Array, key: String) -> Array:
	var out := []
	for p: String in parts:
		var mi: MeshInstance3D = _m.find_child(p, true, false)
		var i := mi.find_blend_shape_by_name(key)
		if i >= 0:
			out.append([mi, i])
	return out


## The dinos' flat shade and bold line (round her outside only), with a fine warm line where things on her overlap.
func _dress(mi: MeshInstance3D) -> ShaderMaterial:
	var n := String(mi.name)
	var mat: ShaderMaterial = Look.scenery(0.0).duplicate()
	mat.set_shader_parameter("shadow_strength", 0.06 if n.begins_with("Plain") else (0.10 if n == "Head" else 0.24))
	if n.begins_with("Plain"):
		return mat
	var small := n.begins_with("Bow") or n.begins_with("Collar") or n.begins_with("Hand") or n.begins_with("Neck")
	var line: ShaderMaterial = Look.outline(3.2).duplicate()
	line.set_shader_parameter("most", 0.030)
	line.set_shader_parameter("depth_push", (0.09 if not small else 0.225) * SIZE)
	var fine: ShaderMaterial = Look.outline(3.2).duplicate()
	fine.set_shader_parameter("most", 0.0055)
	fine.set_shader_parameter("depth_push", (0.014 if n == "Horns" else 0.006) * SIZE)
	fine.set_shader_parameter("color", Color("#5b352b"))
	line.next_pass = fine
	mat.next_pass = line
	return mat


## Puts up her signpost; she starts beside it if that's how she came.
func _settle_in() -> void:
	var post: Node3D = load("res://player/signpost.gd").new()
	garden.add_child(post)
	post.put_up(garden)
	sign_post = post   # (only now: or it would be in its own way)
	garden._solid_dirty = true
	position = _start()
	if by_post:
		by_post = false
		for a in [0.5, -0.5, 1.2, -1.2, 2.0, -2.0, PI]:
			var p: Vector3 = sign_post.position + Vector3(sin(a), 0, cos(a)) * 1.25
			if _free(p):
				position = Vector3(p.x, garden.ground_height(p), p.z)
				break


## From another garden, with a dino in her arms.
func _arrive_with() -> void:
	for d: Dino in garden.dinos:
		if d.data.id == bring:
			d.position = position
			garden.choose(d)
			snoozing = bring_asleep
			_take_up(d)
			_hold_k = 1.0
			_hold_from = _hold_at
			_scale_from = _arm_scale(d)
			Game.say("%s came along with you! 💛" % d.data.name)
	bring = ""
	bring_asleep = false


## Somewhere on the grass near the picked dino, toward you.
func _start() -> Vector3:
	var from: Vector3 = garden.chosen.position if garden.chosen and is_instance_valid(garden.chosen) else Vector3(0, 0, 3)
	for r in [2.6, 3.4, 4.4, 1.8]:
		for a in [0.3, -0.5, 1.1, -1.3, 2.0, -2.2, PI]:
			var p := from + Vector3(sin(a), 0, cos(a)) * float(r)
			if _free(p):
				return Vector3(p.x, garden.ground_height(p), p.z)
	return garden.random_lawn_point(from)


func _free(p: Vector3) -> bool:
	var q: Vector3 = garden.clamp_to_lawn(p)
	return Vector2(q.x - p.x, q.z - p.z).length() < 0.05 and not garden.in_water(p, 0.15) and not garden.blocked(p, 0.3)


func leave() -> void:
	if sign_post:
		sign_post.queue_free()
		sign_post = null
	_let_go()
	_drop_ball()
	queue_free()


func _exit_tree() -> void:
	fun.stop()
	_let_go()
	_drop_ball()


# ---- Every frame ----

func _process(delta: float) -> void:
	_t += delta
	if _has and (not is_instance_valid(held) or held.action != "carried"):   # (you picked it up yourself, or it went somewhere)
		_let_go()
	if ball and (not is_instance_valid(ball) or ball.is_queued_for_deletion()):
		ball = null
		_ball_in = false
	var plain := _plain()
	if plain and get_viewport().gui_get_focus_owner() is BaseButton:   # (a clicked button keeps the keyboard: Space is for her to jump)
		get_viewport().gui_release_focus()
	var way := _way() if plain else Vector3.ZERO
	if way != Vector3.ZERO:
		_asked_post = false
		if garden.focus:
			garden.zoom_out()
		if state == "busy" and not held:   # (walking off ends a pat or a hug)
			_job += 1
			state = "free"
			_take("stand")
		_steady()
		_path.clear()
		_chasing = null
		_then = Callable()
	if state == "play":   # (what she's at: fun)
		fun.tick(delta)
	elif state == "busy":
		way = Vector3.ZERO
		_speed = move_toward(_speed, 0.0, delta * 14.0)
		if not _has:
			_clear_view(delta)
	elif way != Vector3.ZERO:
		_running = not snoozing and (_stick_far or Input.is_physical_key_pressed(KEY_SHIFT))   # (never with a baby asleep in her arms)
		_speed = move_toward(_speed, RUN if _running else WALK * minf(way.length(), 1.0), delta * 14.0)
		_face_goal = atan2(way.x, way.z)
		_step(way.normalized() * _speed * delta)
	elif not _path.is_empty():
		_follow(delta)
	else:
		_speed = move_toward(_speed, 0.0, delta * 14.0)
	_face = lerp_angle(_face, _face_goal, 1.0 - exp(-TURN * delta))
	position.y = lerpf(position.y, garden.ground_height(position), 1.0 - exp(-14.0 * delta))
	_stride += _speed * delta / lerpf(1.0, 1.4, _run())   # (longer strides)
	_fly_up(delta)
	_make_room(delta)
	_find_near()
	_mind_ball()
	_mind_fruit(delta)
	if held:
		_mind_baby(delta)
	_pose_her(delta)
	if held:
		_carry(delta)
	_layout(plain)


## 0 walking, 1 flat out.
func _run() -> float:
	return clampf((_speed - WALK) / (RUN - WALK), 0.0, 1.0)


func _jump() -> void:
	if state == "play" and _plain():   # (on the trampoline: a somersault)
		if fun.kind == "bounce":
			fun.flip()
			return
		if fun.kind != "party":
			fun.stop()
	if _up > 0.0 or state == "busy" or not _plain():
		return
	if snoozing:
		Game.say("Shh, %s is asleep." % held.data.name)
		return
	_steady()
	_up_v = JUMP * (0.75 if held else 1.0)   # (a smaller one with a baby)
	_up = 0.001
	Sfx.play("hop")
	if held:
		held._happy = 1.5


## The jump itself, the landing, and little puffs of dust behind her when she sprints.
func _fly_up(delta: float) -> void:
	_land = maxf(0.0, _land - delta * 4.5)
	if _up > 0.0:
		_up += _up_v * delta
		_up_v -= FALL * delta
		if _up <= 0.0:
			_up = 0.0
			_up_v = 0.0
			_land = 1.0
			if state != "play":
				garden.color_puff(position + Vector3(0, 0.1, 0), Color("#efe3c4"), 5)
	_shadow.scale = Vector3.ONE * (1.0 - 0.3 * minf(_up, 1.2))
	_dust -= delta
	if _run() > 0.8 and _up <= 0.0 and _dust <= 0.0:
		_dust = 0.26
		garden.color_puff(position - Vector3(sin(_face), 0, cos(_face)) * 0.35 + Vector3(0, 0.08, 0), Color("#efe3c4"), 2)


## The ordinary garden: no menu, shop, race or card open.
func _plain() -> bool:
	var h = garden.hud
	return garden.visible and h.visible and not h.decorating and not h.wheel.is_open() and h._tray_open == "" and not garden.minigame and not garden.race \
		and not garden.shop and not garden.wardrobe and not garden.scrapbook and not garden.garage and not garden.plaza and not garden.colosseum and garden._placing.is_empty()


## Which way you're steering her, over the ground (up to 1 long).
func _way() -> Vector3:
	var w := _stick_way
	if not get_viewport().gui_get_focus_owner() is LineEdit:
		for k in [[KEY_W, KEY_UP, Vector2(0, 1)], [KEY_S, KEY_DOWN, Vector2(0, -1)], [KEY_A, KEY_LEFT, Vector2(-1, 0)], [KEY_D, KEY_RIGHT, Vector2(1, 0)]]:
			if Input.is_physical_key_pressed(k[0]) or Input.is_physical_key_pressed(k[1]):
				w += k[2]
	if w.length() < 0.15:
		return Vector3.ZERO
	return (garden._cam_right() * w.x + garden._cam_forward() * w.y).limit_length(1.0)


## A step, sliding along whatever's in the way.
func _step(by: Vector3) -> bool:
	for v: Vector3 in [by, by.rotated(Vector3.UP, 0.8) * 0.7, by.rotated(Vector3.UP, -0.8) * 0.7, by.rotated(Vector3.UP, 1.4) * 0.5, by.rotated(Vector3.UP, -1.4) * 0.5]:
		var p := position + v
		if _can_be(p):
			position = Vector3(p.x, position.y, p.z)
			return true
	return false


func _can_be(p: Vector3) -> bool:
	var q: Vector3 = garden.clamp_to_lawn(p)
	if Vector2(q.x - p.x, q.z - p.z).length() > 0.02:
		return false
	if garden.in_water(p, 0.05) and not garden.in_water(position, 0.05):
		return false
	if garden.blocked(p, 0.25) and not garden.blocked(position, 0.25):
		return false
	for d: Dino in garden.dinos:   # (she walks round someone who won't budge: asleep, or eating)
		if d == held or d.give() >= 1.0 or d.altitude() > 1.0:
			continue
		for c in d.footprint():
			var mid: Vector3 = c[0]
			var r: float = c[1] + 0.28
			var to := Vector2(p.x - mid.x, p.z - mid.z).length()
			if to < r and to < Vector2(position.x - mid.x, position.z - mid.z).length():
				return false
	for pl: Plant in garden.plants:   # (never through a trunk, however close she's come to it)
		var to := _flat(p - pl.position).length()
		if to < 0.7 and to < _flat(position - pl.position).length():
			return false
	return true


## Dinos step aside for her.
func _make_room(delta: float) -> void:
	for d: Dino in garden.dinos:
		if d == held or d.give() < 1.0 or d.altitude() > 1.0:
			continue
		for c in d.footprint():
			var out: Vector3 = (c[0] - position) * Vector3(1, 0, 1)
			var over: float = c[1] + 0.34 - out.length()
			if over > 0.0 and out.length() > 0.01:
				garden._nudge(d, out.normalized() * minf(over, 0.3) * minf(1.0, delta * 9.0))


func _follow(delta: float) -> void:
	if _chasing:
		if not is_instance_valid(_chasing) or not _can_touch(_chasing):
			_path.clear()
			_chasing = null
			return
		var far := _flat(_chasing.position - position).length()
		if far < 4.0 and _chasing.action in ["idle", "walk"]:   # (it sees her coming, and waits)
			if _chasing.action == "walk":
				_chasing._start_job("idle")
			_chasing._next_think = _chasing._t + 3.0
			_chasing._face_toward(position)
		if far <= _gap(_chasing) + 0.06 and _hidden(position - _chasing.position) < SEEN:
			_arrive()
			return
		if _chasing.position.distance_to(_chase_at) > 0.5:   # (it's moved)
			_path = _way_to(_chasing)
			if _path.is_empty():
				return
	var to := _flat(_path[0] - position)
	_running = not snoozing and (to.length() > 4.0 or _running and to.length() > 1.2)   # (a long way off: she runs)
	_speed = move_toward(_speed, RUN if _running else WALK, delta * 14.0)
	if to.length() <= maxf(_speed * delta, 0.08):
		_path.pop_front()
		if _path.is_empty():
			if _chasing and _tries < 4 and _flat(_chasing.position - position).length() > _gap(_chasing) + 0.25:   # (it's wandered on)
				_tries += 1
				_path = _way_to(_chasing)
			else:
				_arrive()
		return
	_face_goal = atan2(to.x, to.z)
	var before := position
	if not _step(to.normalized() * _speed * delta) or position.distance_to(before) < _speed * delta * 0.2:
		_path.clear()
		if _chasing and _flat(_chasing.position - position).length() < _gap(_chasing) + 0.7:
			_arrive()
		elif _chasing == null and _then.is_valid() and _flat(_goal - position).length() < 0.9:
			_arrive()
		else:
			_chasing = null
			_then = Callable()


func _arrive() -> void:
	_path.clear()
	var d := _chasing
	_chasing = null
	if d and is_instance_valid(d):
		_look_at(d.position)
		if not d.is_asleep():
			d._face_toward(position)
	var what := _then
	_then = Callable()
	if what.is_valid():
		what.call()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _look_at(p: Vector3) -> void:
	_face_goal = atan2(p.x - position.x, p.z - position.z)


## How far from a dino's middle she stands to touch it.
func _gap(d: Dino) -> float:
	return d._foot_front * d._model.scale.x + (0.38 if d.data.baby else 0.46)


func _beside(d: Dino) -> Vector3:
	var out := _flat(position - d.position)
	out = out.normalized() if out.length() > 0.05 else Vector3(0, 0, 1)
	var best := d.position + out * _gap(d)
	var least := INF
	for i in 16:
		var dir := out.rotated(Vector3.UP, TAU * i / 16.0)
		var p := d.position + dir * _gap(d)
		var cost: float = p.distance_to(position) + _hidden(dir) * 9.0
		if cost < least and _free(p):
			least = cost
			best = p
	return best


## How badly you'd see them both with her standing that way from a dino (0: fine). Best is
## beside it and a little beyond, so that she faces you and the dino doesn't hide her.
func _hidden(way: Vector3) -> float:
	var dir := _flat(way).normalized()
	return maxf(0.0, 0.50 - dir.dot(garden._cam_forward())) + maxf(0.0, 0.62 - absf(dir.dot(garden._cam_right())))


const SEEN := 0.16


## The way there, going round the dino if it's in between.
func _way_to(d: Dino) -> Array[Vector3]:
	_chase_at = d.position
	var path: Array[Vector3] = garden.route(position, _beside(d))
	return garden._round(position, path, _flat(d.position), _gap(d) * 0.9, _gap(d) + 0.2)

var _chase_at := Vector3.ZERO


## Turns the view a little if her back's in the way of what she's doing.
func _clear_view(delta: float) -> void:
	var ahead := Vector3(sin(_face_goal), 0, cos(_face_goal))
	var off: float = ahead.signed_angle_to(garden._cam_forward(), Vector3.UP)
	if absf(off) < 1.75:
		garden.turn_view(-(1.0 if off >= 0.0 else -1.0) * (1.75 - absf(off)) * (1.0 - exp(-2.6 * delta)) * TURN_WAY)


const TURN_WAY := -1.0


## Someone she's busy with, or about to be.
func with(d: Dino) -> bool:
	return d == held or d == near or d == _chasing or d == _pal and (state == "busy" or _t - _thrown_at < 12.0)


func _can_touch(d: Dino) -> bool:
	return d != held and d.give() > 0.0 and d.altitude() < 0.4 and not d.action in ["cocoon", "paddle", "float"]


## Whose buttons are up: the nearest dino within reach (the one she's with stays it a little longer).
func _find_near() -> void:
	if state in ["busy", "play"] or _chasing:
		return
	at_post = sign_post != null and _flat(sign_post.position - position).length() < (1.6 if held and not _asked_post else 2.4)   # (holding someone: only right beside it)
	fallen = null
	_asked_post = _asked_post and (at_post or not _path.is_empty())
	if held or _ball_in or _asked_post and at_post:
		near = null
		plant = null
		return
	for f: Node3D in garden.ground_fruit:
		if _can_take(f) and _flat(f.position - position).length() < 2.2 and (fallen == null or f.position.distance_to(position) < fallen.position.distance_to(position)):
			fallen = f
	var best: Dino = null
	var least := INF
	for d: Dino in garden.dinos:
		if not _can_touch(d):
			continue
		var far := _flat(d.position - position).length() - _gap(d)
		if far < REACH + (0.5 if d == near else 0.0):
			var ahead := _flat(d.position - position).normalized().dot(Vector3(sin(_face), 0, cos(_face)))
			var cost := far - ahead * 0.8 - (0.5 if d == near else 0.0)
			if cost < least:
				least = cost
				best = d
	# A tree or bush (or the signpost) she's facing comes before a dino that's farther off.
	var tree: Plant = null
	for p: Plant in garden.plants:
		if not (p.grown() or p.thirsty()):
			continue
		var far := _flat(p.position - position).length() - p.radius() - 0.3
		if far > 0.9:
			continue
		var ahead := _flat(p.position - position).normalized().dot(Vector3(sin(_face), 0, cos(_face)))
		var cost := maxf(far, 0.0) - ahead * 0.8 + 0.35 - (0.5 if p == plant else 0.0)
		if cost < least:
			least = cost
			tree = p
	if at_post:
		var ahead := _flat(sign_post.position - position).normalized().dot(Vector3(sin(_face), 0, cos(_face)))
		at_post = (best == null and tree == null) or _flat(sign_post.position - position).length() - 1.1 - ahead * 0.8 < least
	plant = tree if not at_post else null
	near = best if tree == null and not at_post else null


func _can_take(f) -> bool:
	return is_instance_valid(f) and not f.is_queued_for_deletion() and not f.has_meta("claimed") and not f.has_meta("lifted")


# ---- Where you tap ----

## Did you tap her signpost? She goes over, and its buttons stay up until she walks off.
func tapped_post(screen: Vector2) -> bool:
	if sign_post and _plain() and not garden.focus:
		var a: Vector2 = garden.camera.unproject_position(sign_post.position)
		var b: Vector2 = garden.camera.unproject_position(sign_post.position + Vector3.UP * 2.4)
		var tall := absf(a.y - b.y)
		if not garden.camera.is_position_behind(sign_post.position) and Rect2(minf(a.x, b.x) - tall * 0.3, b.y, tall * 0.6 + absf(a.x - b.x), tall * 1.08).has_point(screen):
			_asked_post = true
			_walk_to(_near_spot(sign_post.position, 1.2), func(): _look_at(sign_post.position))
			return true
	return false

var _asked_post := false


## A tree or bush she's busy with (garden keeps it from fading), and how far the view rises for its crown.
func busy_with(it) -> bool:
	return it == plant or it == sign_post and at_post and state != "play" or it != null and (it == fun.toy or it == fun._off or it == fun.pal or it == fun.music)

func view_up(delta: float) -> float:
	_view_up = lerpf(_view_up, 0.9 if fun.kind == "bounce" else 0.75 if plant and is_instance_valid(plant) and plant.is_tree() else 0.0, 1.0 - exp(-3.0 * delta))
	return _view_up

var _view_up := 0.0


## Fruit on the grass: she goes and picks it up.
func tapped_fruit(f: Node3D) -> void:
	if held or _ball_in or state == "busy":   # (her arms are full: straight into the basket)
		garden.collect_ground_fruit(f)
		return
	if _flat(f.position - position).length() < 1.2:
		_gather(f)
	else:
		_walk_to(_near_spot(f.position, 0.75), _gather.bind(f))


## A tree or bush: a fruit off it, or a shake if none is ripe. One that's still growing gets some water.
## A toy for her to use. False: a dino's sent to it instead.
func tapped_toy(dc: Decor) -> bool:
	return fun.tapped(dc)


## (Whatever she's standing on is being put away, or moved.)
func cancel() -> void:
	fun.stop()

func is_asleep() -> bool:
	return false


func tapped_plant(p: Plant) -> void:
	if state == "busy":
		return
	if held or _ball_in:
		Game.say("Her arms are full! Put %s down first." % (held.data.name if held else "the ball"))
		Sfx.play("no")
		return
	var what := _pick_fruit if p.ripe_count() > 0 else _shake
	if not p.grown():
		what = _water
		if not p.thirsty():
			p.shake()
			Sfx.play("rustle")
			Game.say("%s: it'll be all grown up in about %d min. 🌱" % [Plant.called(Plant.kind_of(p.entry)), p.minutes_left()])
			return
	_to_plant(p, what.bind(p))


func _to_plant(p: Plant, what: Callable) -> void:
	plant = p
	near = null
	var gap := p.radius() + 0.32
	if _flat(p.position - position).length() < gap + 0.5:
		what.call()
	else:
		_walk_to(_near_spot(p.position, gap), what)


## A free spot `gap` m from something, where you'll see what she does.
func _near_spot(mid: Vector3, gap: float) -> Vector3:
	var out := _flat(position - mid)
	out = out.normalized() if out.length() > 0.05 else Vector3(0, 0, 1)
	var best := mid + out * gap
	var least := INF
	for i in 16:
		var dir := out.rotated(Vector3.UP, TAU * i / 16.0)
		var p := mid + dir * gap
		var cost: float = p.distance_to(position) + maxf(0.0, 0.7 - absf(dir.dot(garden._cam_right()))) * 5.0 + maxf(0.0, dir.dot(garden._cam_forward()) + 0.3) * 7.0   # (beside it and a little in front, never behind)
		if cost < least and _free(p):
			least = cost
			best = p
	return best


func _walk_to(p: Vector3, what: Callable) -> void:
	if state == "busy":
		return
	_steady()
	_chasing = null
	_goal = p
	_then = what
	_path = garden.route(position, p)
	if _path.is_empty():
		_arrive()


## Walks to a spot you tapped.
func go(p: Vector3) -> void:
	if state == "busy":
		return
	_steady()
	var to: Vector3 = garden.clamp_to_lawn(p)
	if garden.in_water(to, 0.2):
		to = GardenMap.nearest_dry(to, 0.5)
	_chasing = null
	_then = Callable()
	_path = garden.route(position, to)


## Walking off: no more rocking or twirling (one that's asleep sleeps on).
func _steady() -> void:
	fun.stop()
	if state in ["rock", "up"] and held:
		state = "free"
		if not snoozing:
			held.strike({})
			_hold("hold")


## Goes over to a dino, then does `what`.
func _go_to(d: Dino, what: Callable) -> void:
	if state == "busy":
		return
	fun.stop()
	_pal = d
	_tries = 0
	_then = what
	_chasing = d
	if _flat(d.position - position).length() <= _gap(d) + 0.25 and _hidden(position - d.position) < SEEN:
		_arrive()
		return
	_path = _way_to(d)
	if _path.is_empty():
		_arrive()


## You tapped a dino: she goes and pets it.
func tapped(d: Dino) -> void:
	if d == held:
		d.pet()
		return
	if held or _ball_in or not _can_touch(d):
		d.pet()
		return
	near = d
	_go_to(d, _pet.bind(d))


# ---- Petting and hugging ----

func _wait(job: int, s: float) -> bool:
	await get_tree().create_timer(s).timeout
	return job == _job and is_inside_tree()


func _begin() -> int:
	_job += 1
	state = "busy"
	_path.clear()
	_chasing = null
	return _job


func _end(job: int) -> void:
	if job != _job:
		return
	state = "free"
	_stroke = 0.0
	_take("stand")


## Down to a little one, or an arm up to a big one.
func _to_height(d: Dino) -> void:
	var h := 0.9 if d.is_asleep() else d.height()
	if d.is_asleep():
		h = d.height() * 0.6
	_more = {"bow": clampf((1.35 - h) * 38.0, 0.0, 34.0), "armR_x": -clampf((h - 1.15) * 55.0, 0.0, 50.0)}
	_more["head_x"] = -float(_more.bow) * 0.3
	_more["legs"] = float(_more.bow)


func _pet(d: Dino) -> void:
	if not is_instance_valid(d) or not _can_touch(d) or not _reaches(d, _pet.bind(d)):
		return
	var job := _begin()
	_take("pet")
	_to_height(d)
	_look_at(d.position)
	if d.action == "walk":
		d._start_job("idle")
	d._next_think = d._t + 3.0
	if not await _wait(job, 0.35) or not is_instance_valid(d):
		_end(job)
		return
	_stroke = 1.0
	for i in 2:
		d.pet()
		if not d.is_asleep():
			d._face_toward(position)
			d.gesture({"head": -0.12, "tilt": 0.22}, 0.9)   # (leaning into her hand)
		if not await _wait(job, 0.75) or not is_instance_valid(d):
			_end(job)
			return
	_end(job)


func _hug(d: Dino) -> void:
	if not is_instance_valid(d) or not _can_touch(d) or not _reaches(d, _hug.bind(d)):
		return
	var job := _begin()
	_take("hug")
	_to_height(d)
	_more["armR_x"] = -clampf((d.height() - 1.2) * 45.0, 0.0, 34.0)
	_more["armL_x"] = _more["armR_x"]
	_look_at(d.position)
	if not await _wait(job, 0.5) or not is_instance_valid(d):
		_end(job)
		return
	d.pet()
	d._face_toward(position)
	d.strike({"head": 0.12, "tilt": 0.16, "wings": 0.5})
	d._love = 2.4
	Sfx.play("pet", 0.85)
	for i in 3:
		if not await _wait(job, 0.75) or not is_instance_valid(d):
			break
		d.data.change("affection", 2.0)
		garden.float_text(d, "♥", Color("#f06292"))
	if is_instance_valid(d):
		d.data.add_bond(0.2)
		if d.action in ["idle", "walk"]:
			d.strike({})
	_end(job)


# ---- A baby in her arms ----

## How big it is there, next to how it stands: a newborn's a touch bigger, so you can see
## it, and a nearly grown one a touch smaller.
func _arm_scale(d: Dino) -> float:
	var k := clampf((d.data.grown_by() - 0.6) / 0.4, 0.0, 1.0)
	return lerpf(0.38, 0.46, k) / maxf(d.data.size(), 0.1)


## Near enough to touch? (If it's wandered off meanwhile, she goes after it.)
func _reaches(d: Dino, what: Callable) -> bool:
	if _flat(d.position - position).length() <= _gap(d) + 0.3:
		return true
	if _tries < 4:
		_tries += 1
		_chasing = d
		_then = what
		_path = _way_to(d)
	return false


func _spot(what: String) -> Transform3D:
	var s: Array = SPOTS[what]
	var q := Basis.from_euler(s[1] * (PI / 180.0))
	var bigger := 0.0
	var at: Vector3 = s[0]
	if held and what != "up":
		at.z = _fit(held, 0 if what == "hold" else (2 if snoozing else 1))
		if what == "rock" and at.z > ROCK_OUT:   # (never so far out that it's off her arms: lower instead)
			at.y -= (at.z - ROCK_OUT) * 0.9
			at.z = ROCK_OUT
	if held:
		bigger = maxf(0.0, _arm_scale(held) * held.data.size() - 0.45)
	return Transform3D(q, at + Vector3(0, -0.10, 0.16) * bigger)


func _fit(d: Dino, i: int) -> float:
	var kind: String = "baby" if d.data.baby else d.data.species
	var out: float = FIT.get(kind, FIT.blob)[i]
	var z := out
	for k: String in d._evo:   # (as far as it's evolved again)
		z += (float(FIT.get(kind + "/" + k, FIT.blob)[i]) - out) * float(d._evo[k]) if FIT.has(kind + "/" + k) else 0.0
	return z


func _hold(what: String) -> void:
	_hold_from = _in_arms()
	_hold_at = _spot(what)
	_hold_k = 0.0
	_take(what)
	_more = {}


## Asleep across her arms: on its tummy, legs out, head hanging.
func _lull(d: Dino) -> void:
	d.lulled = true
	d._happy = 0.0
	d.strike({"flop": 0.7, "head": 0.55, "tuck": 1.0})
	if held == d and _hold_k >= 1.0:
		_hold_from = _in_arms()
		_hold_at = _spot("rock")
		_hold_k = 0.0


## A dino's ink line sits well behind it, so it would be lost inside her: closer while she's holding it.
var _lines := []

func _line(d: Dino, close: bool) -> void:
	if close:
		_lines.clear()
		for mi in d._skin:
			var m: ShaderMaterial = Look.own(mi)
			while m and m.next_pass is ShaderMaterial:
				m = m.next_pass
				_lines.append([m, m.get_shader_parameter("depth_push"), m.get_shader_parameter("push_widths")])
				m.set_shader_parameter("depth_push", LINE_CLOSE[0])
				m.set_shader_parameter("push_widths", LINE_CLOSE[1])
		return
	for q in _lines:
		q[0].set_shader_parameter("depth_push", q[1])
		q[0].set_shader_parameter("push_widths", q[2])
	_lines.clear()


## She turns (half) toward you with it.
func _show_you() -> void:
	var cam: Vector3 = garden.camera.global_position
	_face_goal = atan2(cam.x - position.x, cam.z - position.z) + 0.35


## Where it is now, in her own units (between the last spot and this one).
func _in_arms() -> Transform3D:
	var k := smoothstep(0.0, 1.0, _hold_k)
	var t := _hold_from.interpolate_with(_hold_at, k)
	t.origin.y += sin(k * PI) * 0.03 * (-1.0 if state == "rock" or _pose == "hold" else 1.0)
	t.origin.z += sin(k * PI) * (0.17 if held and held.data.species == "triceratops" else 0.10)   # (round her face, not through it)
	return t


func _pick_up(d: Dino) -> void:
	if not is_instance_valid(d) or not _can_touch(d) or not _reaches(d, _pick_up.bind(d)):
		return
	var job := _begin()
	_take("reach")
	_to_height(d)
	_more["bow"] = 32.0
	_more["legs"] = 32.0
	_look_at(d.position)
	if not await _wait(job, 0.45) or not is_instance_valid(d) or not _can_touch(d):
		_end(job)
		return
	snoozing = d.is_asleep()
	_take_up(d)
	Sfx.play("hop")
	if not snoozing:
		d._happy = 2.0
		d.data.change("affection", Tune.TOUCH.CARRY_AFFECTION)
	if await _wait(job, 0.55):
		state = "free"


## Into her arms, from wherever it is.
func _take_up(d: Dino) -> void:
	_show_fruit("")
	d._leave_nest()
	if snoozing and d.snuggle_with and is_instance_valid(d.snuggle_with):
		if d.snuggle_with.snuggle_with == d:
			d.snuggle_with.snuggle_with = null
		d.snuggle_with = null
	d.data.asleep = false
	d._start_job("carried")
	held = d
	d.snug = true
	_has = true
	_scale_from = 1.0
	_line(d, true)
	if snoozing:
		_lull(d)
	_pal = d
	_rocked = 0.0
	_love_t = 0.0
	var a := (_m.global_transform * _upper()).affine_inverse() * d.global_transform
	_hold_from = Transform3D(a.basis.orthonormalized(), a.origin)
	_hold_at = _spot("rock" if snoozing else "hold")
	_hold_k = 0.0
	_more = {}
	_take("rock" if snoozing else "hold")
	_show_you()


## Each frame: cuddles, rocking it to sleep, and the twirl.
func _mind_baby(delta: float) -> void:
	if _lowering:
		return
	_hold_k = minf(1.0, _hold_k + delta * 2.2)
	if _hold_k >= 1.0:
		_scale_from = _arm_scale(held)
	held._next_think = held._t + 1.0
	if held._pose_goal.is_empty() and not snoozing:   # (settled in, whatever it's just been doing)
		held.strike(SETTLED["rock" if state == "rock" else "hold"])
	if snoozing:
		held._blink = 0.2
		if held.data.rest < 90.0:
			held.data.change("rest", Tune.NAP_REST_PER_SEC * delta)
	match state:
		"rock":
			_rocked += delta
			if not snoozing and _rocked > SLEEPY_AFTER * 0.55:   # (its eyes keep falling shut)
				if fmod(_rocked, 1.1) < 0.6:
					held._blink = 0.1
			if not snoozing and _rocked > SLEEPY_AFTER:
				snoozing = true
				_lull(held)
				Sfx.play("yawn")
				Game.say("%s fell fast asleep in your arms. 💤" % held.data.name)
				Game.live(held.data, "pet")
		"up":
			_spin += delta
			var k := clampf(_spin / 2.2, 0.0, 1.0)
			if k >= 1.0:
				state = "free"
				_hold("hold")
		_:
			_rocked = 0.0
	if not snoozing and state != "busy":
		_love_t += delta
		if _love_t > 2.6:   # (it's lovely in there)
			_love_t = 0.0
			held._happy = 1.5
			held.data.change("affection", 1.5)
			held.data.add_bond(0.05)
			garden.float_text(held, "♥", Color("#f06292"))


## Puts it where her arms are (after she's moved).
func _carry(_delta: float) -> void:
	var t := _in_arms()
	var k := smoothstep(0.0, 1.0, _hold_k)
	var s := lerpf(_arm_scale(held), 1.0, k) if _lowering else lerpf(_scale_from, _arm_scale(held), k)
	var w := _m.global_transform * _upper() * t
	held.global_transform = Transform3D(w.basis.orthonormalized().scaled(Vector3.ONE * s), w.origin)
	held._face_goal = held.rotation.y
	held._face = held.rotation.y
	held._shadow.visible = false
	held._ring.visible = false
	if held._held_fruit and is_instance_valid(held._held_fruit):   # (her hand brings it to its mouth: _pose_her)
		if held._fruit_in == "hand":
			held._held_fruit.global_position = held.offered()
		elif held._fruit_in == "hands":
			held._held_fruit.global_position = held._hands_point()


func _rock() -> void:
	if state == "rock":
		state = "free"
		if not snoozing:
			held.strike({})
			_hold("hold")
		return
	state = "rock"
	_rocked = 0.0
	_show_you()
	_hold("rock")
	if not snoozing:
		held.strike(SETTLED.rock)
		Game.say("Rock-a-bye, %s…" % held.data.name)


func _twirl() -> void:
	if snoozing:
		Game.say("Shh, %s is asleep." % held.data.name)
		return
	state = "up"
	_spin = 0.0
	_show_you()
	_hold("up")
	Sfx.play("level", 1.15)
	held._happy = 3.0
	held.strike({"wings": 1.0, "paws": 1.0, "head": -0.1})
	held.data.change("affection", 3.0)
	Game.live(held.data, "play")
	var d := held
	get_tree().create_timer(2.3).timeout.connect(func():
		if is_instance_valid(d) and d == held and not snoozing:
			d.strike({}))


func _put_down() -> void:
	if not held or state == "busy":
		return
	var job := _begin()
	var d := held
	var ahead := Vector3(sin(_face), 0, cos(_face))
	var at := position
	var nest: Decor = null
	if snoozing:   # (a nest right there: tucked in)
		var n: Decor = garden.free_nest(d)
		if n and n.toy() != "igloo" and _flat(n.position - position).length() < 2.6:
			nest = n
			at = n.position
			_look_at(at)
	if nest == null:
		for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.7, -1.7, PI]:
			var p := position + ahead.rotated(Vector3.UP, a) * 1.0
			if _free(p):
				at = p
				_look_at(p)
				break
	at.y = garden.ground_height(at)
	_take("reach")
	_more = {"bow": 32.0, "legs": 32.0, "head_x": -8.0}
	var side := 0.0 if snoozing else 0.9   # (standing it's turned a little toward you)
	var g := _flat(at - position)
	var turn := atan2(g.x, g.z) + side
	if not await _wait(job, 0.16) or not held:
		_end(job)
		return
	_hold_from = _in_arms()
	_hold_at = _hold_from
	_hold_k = 0.0
	_lowering = true
	var k := 0.0
	while k < 1.0:   # (down to the grass, back to its own size)
		await get_tree().process_frame
		if job != _job or held != d or not is_instance_valid(d):
			_end(job)
			return
		k = minf(1.0, k + get_process_delta_time() / 0.5)
		# (that spot as her bowed arms see it, so it lands just there)
		var g2 := (_m.global_transform * _upper()).affine_inverse() * Transform3D(Basis(Vector3.UP, turn), at)
		_hold_at = Transform3D(g2.basis.orthonormalized(), g2.origin)
		_hold_k = k
	var slept := snoozing
	held = null
	_has = false
	_lowering = false
	snoozing = false
	_set_free(d, at, turn)
	if slept:
		if nest and is_instance_valid(nest) and nest.user == null:
			nest.user = d
			d._nest = nest
		d.data.rest = minf(d.data.rest, 92.0)   # (sleeps on a moment, even if it's rested)
		d._start_job("sleep")
		d._curl = 1.0
		d.data.asleep = true
		Game.say("%s is tucked in, sound asleep. 💤" % d.data.name if nest else "%s sleeps on in the grass. 💤" % d.data.name)
	else:
		d._happy = 1.5
		d.hop(2.0)
		d._next_think = d._t + 2.5
	Sfx.play("pop")
	await _wait(job, 0.2)
	_end(job)


func _set_free(d: Dino, at: Vector3, turn: float) -> void:
	d.scale = Vector3.ONE
	d.rotation = Vector3(0, turn, 0)
	d.position = at
	d._face = turn
	d._face_goal = turn
	d._ring.visible = d.selected
	d.lulled = false
	d.snug = false
	_line(d, false)
	if d.action == "carried":
		d.action = "idle"
	d.strike({})


## Whatever happened to it, it isn't in her arms any more.
func _let_go() -> void:
	var d = held
	held = null
	_has = false
	_lowering = false
	snoozing = false
	if d and is_instance_valid(d) and d.is_inside_tree():
		var was: String = d.action
		var at := Vector3(d.position.x, 0, d.position.z)
		if was == "carried":
			at = garden.clamp_to_lawn(at)
			at.y = garden.ground_height(at)
		_set_free(d, at, d._face)
	if state != "free" or _pose != "stand":
		_job += 1
		state = "free"
		_take("stand")


# ---- Trees, fruit and feeding ----

## Steps right up to a tree or bush (closer than she'd walk by herself).
func _snug(p: Plant, tree_gap: float) -> void:
	_look_at(p.position)
	var gap := tree_gap if p.is_tree() else p.radius() * 0.72 + 0.34
	var out := _flat(position - p.position)
	if out.length() < 0.1:
		return
	var to := p.position + out.normalized() * gap
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "position:x", to.x, 0.25)
	tw.tween_property(self, "position:z", to.z, 0.25)


func _shake(p: Plant) -> void:
	if not is_instance_valid(p):
		return
	var job := _begin()
	_show_fruit("")
	_snug(p, 1.12)
	_take("shake")
	_more = {"bow": 20.0, "legs": 22.0}   # (ducking under the leaves)
	if not await _wait(job, 0.32):
		return
	for i in 4:
		_more = {"bow": 30.0 if i % 2 == 0 else 12.0, "legs": 26.0 if i % 2 == 0 else 18.0}
		if i % 2 == 0 and is_instance_valid(p):
			p.shake()
			Sfx.play("rustle", 1.0 + i * 0.05)
		if not await _wait(job, 0.19):
			return
	_more = {}
	if is_instance_valid(p):
		var what := "tree" if p.is_tree() else "bush"
		var down := []
		for q in p.take_ripe(3):   # (round her feet, where you can see it)
			var at: Vector3 = position - garden._cam_forward() * randf_range(0.15, 0.7) + garden._cam_right() * (-0.75 + 0.75 * down.size() + randf_range(-0.15, 0.15))
			down.append(garden._ground_fruit(q[0], q[1], garden.clamp_to_lawn(at)))
		if down.is_empty():
			Game.say("Nothing's ripe on this %s yet. 🌱" % what)
		else:
			Game.say("You shook the %s, and %s! 🧺" % [what, "a fruit fell down" if down.size() == 1 else "%d fruits fell down" % down.size()])
			_look_at(garden.camera.global_position)
	await _wait(job, 0.3)
	_end(job)


func _pick_fruit(p: Plant) -> void:
	if not is_instance_valid(p):
		return
	if p.ripe_count() == 0:
		Game.say("Nothing's ripe here yet. 🌱")
		Sfx.play("no")
		return
	var job := _begin()
	_show_fruit("")
	_snug(p, 1.75)
	_take("pluck" if p.is_tree() else "reach")
	if not p.is_tree():
		_more = {"bow": 20.0, "legs": 16.0}
	if not await _wait(job, 0.34):
		return
	if p.is_tree():   # (a little hop to reach it)
		_up = 0.001
		_up_v = 3.4
		Sfx.play("hop", 1.15)
		if not await _wait(job, 0.2):
			return
	var got: Array = p.pick(_hands()) if is_instance_valid(p) else []
	if not got.is_empty():
		p.shake()
		Game.add_fruit(got[0])
		_show_fruit(got[0], got[1])
		Sfx.play("pop")
		Game.say("You picked %s! Give it to a dino, or keep it in the basket. 🧺" % _named(got[0]))
	if not await _wait(job, 0.3):
		return
	_end(job)
	_show_you()


## Picks up what's lying there, and anything right beside it.
func _gather(f) -> void:
	if not _can_take(f):
		return
	var job := _begin()
	_look_at(f.position)
	_take("reach")
	_more = {"bow": 34.0, "legs": 34.0, "head_x": -8.0}
	if not await _wait(job, 0.36):
		return
	var got := []
	var mid := _flat(f.position) if _can_take(f) else position
	for o: Node3D in garden.ground_fruit.duplicate():
		if _can_take(o) and _flat(o.position - mid).length() < 1.1:
			got.append([String(o.get_meta("fruit")), o.global_position])
			Game.add_fruit(got[-1][0])
			garden.remove_ground_fruit(o)
	if not got.is_empty():
		_show_fruit(got[0][0], got[0][1])
		Sfx.play("pop")
		Game.say("You picked up %s. 🧺" % (_named(got[0][0]) if got.size() == 1 else "%d fruits" % got.size()))
	await _wait(job, 0.12)
	_end(job)


func _water(p: Plant) -> void:
	if not is_instance_valid(p) or not p.thirsty():
		return
	var job := _begin()
	_show_fruit("")
	_look_at(p.position)
	_take("give")
	_more = {"bow": 10.0}
	garden.water(p)
	await _wait(job, 1.5)
	_end(job)


func _named(id: String) -> String:
	var f: String = Tune.FRUITS[Game.base_fruit(id)].label.to_lower()
	return ("a huge " if id.begins_with("huge") else ("an " if f[0] in "aeiou" else "a ")) + f


## What she'd feed this dino: what's in her hands, its favorite, or whatever
## there's most of (special fruit and huge ones only if you picked them out).
func _food(d: Dino) -> String:
	if fruit != "" and Game.basket.get(fruit, 0) > 0:
		return fruit
	if Game.basket.get(d.data.favorite, 0) > 0:
		return d.data.favorite
	var best := ""
	for huge in [false, true]:
		for id: String in Game.basket:
			if Game.basket[id] > 0 and id.begins_with("huge") == huge and not Tune.FRUITS.get(Game.base_fruit(id), {"special": true}).get("special", false) \
					and (best == "" or Game.basket[id] > Game.basket[best]):
				best = id
		if best != "":
			break
	return best


## Holds it out, and the dino eats out of her hands.
func _feed(d: Dino) -> void:
	if not is_instance_valid(d) or not _can_touch(d) or d.is_asleep() or not _reaches(d, _feed.bind(d)):
		return
	var id := _food(d)
	if id == "":
		return
	var job := _begin()
	if fruit != id:
		_show_fruit(id, _hands())
	_look_at(d.position)
	if d.action == "walk":
		d._start_job("idle")
	d._next_think = d._t + 3.0
	d._face_toward(position)
	_take("give")
	if not await _hold_out(job, d):
		_end(job)
		return
	d.feed(id, true, _hands())
	if d.action != "eat":   # (no, thank you)
		_to_height(d)
		await _wait(job, 0.8)
		_end(job)
		return
	_show_fruit("")
	while is_instance_valid(d) and d.action == "eat":
		await get_tree().process_frame
		if job != _job or not is_inside_tree():   # (she's walked off: it finishes off the grass)
			if is_instance_valid(d):
				d.onto_grass()
			return
	if is_instance_valid(d):
		_more["shut"] = 1.0
		d.data.change("affection", 2.0)
		d.data.add_bond(0.1)
		garden.float_text(d, "♥", Color("#f06292"))
	await _wait(job, 0.6)
	_end(job)


## Holds what's in her hands right where its mouth will be: as low as it takes, and a step back if she's too close.
func _hold_out(job: int, d: Dino) -> bool:
	var at := d.offered(FruitLook.bottom(_fruit) if _fruit else 0.1) if not d.has_hands() else d._hands_point()
	var bow := 0.0
	while bow < 50.0 and _hands_low(bow).y * SIZE > at.y:
		bow += 1.0
	_more = {"bow": bow, "legs": bow, "head_x": -bow * 0.35}
	var to_me := _flat(position - d.position)
	to_me = to_me.normalized() if to_me.length() > 0.05 else Vector3.BACK
	var stand := d.position + to_me * (_flat(at - d.position).length() + _hands_low(bow).x * SIZE + (0.12 if d.has_hands() else 0.0))
	var t := 0.0
	while t < 0.5:
		await get_tree().process_frame
		if job != _job or not is_instance_valid(d) or not is_inside_tree():
			return false
		var dt := get_process_delta_time()
		t += dt
		var to := _flat(stand - position)
		var by := to.limit_length(1.3 * dt)
		if by.length() > 0.0005 and _can_be(position + by):
			position += by
	return true


## How far ahead (x) and up (y) her hands are, reaching out and bent down this far.
func _hands_low(bow: float) -> Vector2:
	var a := deg_to_rad(bow)
	var at := Vector2(0.44, 0.64 - HIP.y)
	return Vector2(at.x * cos(a) + at.y * sin(a), HIP.y + at.y * cos(a) - at.x * sin(a) - LEG * (1.0 - cos(a * 1.05)) * 0.9)


## Fed in her arms.
func _feed_held() -> void:
	var id := _food(held)
	if id == "" or held._held_fruit:
		return
	if state == "rock":
		_rock()
	_show_you()
	held.feed(id, true, _hands())


## Something in her hands for someone ("": nothing any more).
func _show_fruit(id: String, from := Vector3.INF) -> void:
	if _fruit:
		_fruit.queue_free()
		_fruit = null
	fruit = id
	if id == "":
		if _pose == "fruit":
			_take("stand")
		return
	_fruit = FruitLook.make(Game.base_fruit(id), id.begins_with("huge"))
	_fruit.top_level = true
	add_child(_fruit)
	_fruit_from = from if from.is_finite() else _hands()
	_fruit_k = 0.0
	_fruit.global_position = _fruit_from
	if _pose == "stand":
		_take("stand")


func _put_fruit_away() -> void:
	Game.say("%s is back in the basket. 🧺" % _named(fruit).capitalize())
	_show_fruit("")
	Sfx.play("pop")


## Between her hands.
func _hands() -> Vector3:
	var out := clampf((_v("reachL") + _v("reachR")) * 0.5, 0.0, 1.0)
	var at := Vector3(0, 0.62, 0.31).lerp(Vector3(0, 0.64, 0.44), out)
	var up := clampf(-_v("armR_x") / 78.0, 0.0, 1.0)
	return _m.global_transform * _upper() * at.lerp(Vector3(0, 1.20, 0.16), up)


func _mind_fruit(delta: float) -> void:
	if _fruit == null:
		return
	if Game.basket.get(fruit, 0) <= 0:   # (eaten some other way)
		_show_fruit("")
		return
	_fruit_k = minf(1.0, _fruit_k + delta * 3.6)
	_fruit.global_position = _fruit_from.lerp(_hands(), smoothstep(0.0, 1.0, _fruit_k)) + Vector3.UP * sin(_fruit_k * PI) * 0.25
	_fruit.rotation.y = _face


# ---- Off to other places ----

## To another garden, with whoever's in her arms (the Gardens wheel asks her).
func travel(id: String) -> void:
	if Loading.up or id == Game.garden_id:
		return
	if held:
		if not Game.garden_has_room(id):
			Game.say("%s is full, so %s can't come along. Put it down first." % [Tune.GARDENS[id].label, held.data.name])
			Sfx.play("no")
			return
		var d := held
		bring = d.data.id
		bring_asleep = snoozing
		Game.live(d.data, "new_garden")
		garden._take_leave(d)
		held = null
		_has = false
		Game.move_dino(d.data, id)
	by_post = true
	Game.switch_garden(id)


func _to_gardens() -> void:
	garden.hud.open_wheel("gardens")


func _to_shop() -> void:
	garden.open_shop()


## The races: the dino in her arms is the one that goes.
func _to_races() -> void:
	if held:
		if snoozing:
			Game.say("Shh, %s is asleep. Maybe later." % held.data.name)
			return
		garden.choose(held)
	garden.open_plaza()


# ---- The ball ----

func ball_point(_r: float) -> Vector3:   # (Decor asks whoever has it)
	var at := Vector3(0, 0.63, 0.34)
	if _pose == "wind":
		at = Vector3(-0.20, 1.12, 0.02)
	elif _pose == "throw":
		at = Vector3(-0.12, 1.02, 0.44)
	return _m.global_transform * _upper() * at


func _ball_button() -> void:
	if _ball_in:
		_throw()
		return
	if ball == null:
		ball = garden._add_item({"id": "ball", "x": position.x, "z": position.z, "rot": 0.0})
		ball.set_meta("hers", true)   # (never picked, moved or put in your storage)
		Sfx.play("pop")
		_take_ball()
	elif ball.user == null and _flat(ball.position - position).length() < 1.6:
		_take_ball()
	else:   # (lost it, or done playing)
		_drop_ball()
		Sfx.play("close")


func _take_ball() -> void:
	_show_fruit("")
	ball.taken()
	ball.stop()
	ball.user = self
	_ball_in = true
	_more = {}
	_take("ball")


func _drop_ball() -> void:
	if ball and is_instance_valid(ball):
		ball.taken()
		garden.decor.erase(ball)
		garden._solid_dirty = true
		ball.queue_free()
	ball = null
	_ball_in = false
	if _pose == "ball":
		_take("stand")


## Brought back to her feet: she scoops it up.
func _mind_ball() -> void:
	if ball and not _ball_in and not held and state == "free" and ball.user == null and not ball.has_meta("held") and _t - _thrown_at > 1.3 \
			and ball.speed() < 1.2 and _flat(ball.position - position).length() < 1.15:
		_take_ball()
		Sfx.play("hop", 1.1)


func _throw() -> void:
	var job := _begin()
	var pal := _playmate()
	# Never at the camera, where you'd lose sight of it: across the garden instead.
	var into: Vector3 = garden._cam_forward()
	var facing := Vector3(sin(_face_goal), 0, cos(_face_goal))
	if facing.dot(into) < 0.15:
		var across := into.rotated(Vector3.UP, 0.9 if into.signed_angle_to(facing, Vector3.UP) >= 0.0 else -0.9)
		_look_at(position + across)
	_take("wind")
	if not await _wait(job, 0.28) or not ball:
		_end(job)
		return
	_take("throw")
	if not await _wait(job, 0.1) or not ball:
		_end(job)
		return
	_ball_in = false
	_thrown_at = _t
	var ahead := Vector3(sin(_face_goal), 0, cos(_face_goal))
	ball.kick(ahead * float(Tune.TOYS.BALL.KICK) * 1.35, 3.2)
	ball._up_v = 3.2
	var waiting := false
	for d: Dino in garden.dinos:
		waiting = waiting or d.has_meta("again") and d.action == "fetch"
	if waiting or pal == null:
		garden.ball_noticed(ball)
	else:
		garden.play._rounds[pal.data.id] = 0
		garden.play.fetch(pal, ball)
		_pal = pal
	if pal == null and not waiting:
		Game.say("Nobody's up for a game just now.")
	await _wait(job, 0.35)
	_end(job)


## Who'd like to play: the one she was with, or whoever's nearest.
func _playmate() -> Dino:
	var best: Dino = null
	var least := 16.0
	for d: Dino in garden.dinos:
		if not d.action in ["idle", "walk"] or d.data.rest <= Tune.SLEEPY_AT:
			continue
		var far := _flat(d.position - position).length() - (5.0 if d == _pal else 0.0)
		if far < least:
			least = far
			best = d
	return best


## Where a dino brings things to her (garden.near_you).
func front(from: Vector3) -> Vector3:
	var out := _flat(from - position)
	out = out.normalized() if out.length() > 0.1 else Vector3(sin(_face), 0, cos(_face))
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.7, -1.7]:
		var p := position + out.rotated(Vector3.UP, a) * 1.75
		if _free(p):
			return Vector3(p.x, 0, p.z)
	return Vector3.INF


## "Come here!": whoever's nearest and free trots over.
func _call() -> void:
	var d := _playmate()
	if d == null:
		Game.say("Everyone's busy or asleep just now.")
		return
	var job := _begin()
	_take("wave")
	_look_at(d.position)
	Sfx.play("hop", 1.3)
	_come(d)
	await _wait(job, 1.0)
	_end(job)


func _come(d: Dino) -> void:
	_pal = d
	var mine := d._start_job("come")
	d._face_toward(position)
	d.hop(2.2)
	d._happy = 2.0
	if not await d._wait(mine, 0.35):
		return
	var to := front(d.position)
	if to != Vector3.INF:
		await d._walk(mine, to, Tune.IDLE.RUN_SPEED * 0.75)
	if not d._alive(mine):
		return
	d._face_toward(position)
	d._happy = 2.0
	d._done(mine, 4.0)


# ---- Her pose ----

func _take(what: String) -> void:
	_pose = "fruit" if what == "stand" and _fruit else what
	if what == "stand":
		_more = {}


func _v(k: String) -> float:
	return float(_now.get(k, 0.0))


## From the hips up: bowing, swaying, twisting, with her feet staying put.
func _upper() -> Transform3D:
	var q := Basis.from_euler(Vector3(deg_to_rad(_v("bow")), deg_to_rad(_v("twist")), deg_to_rad(_v("sway"))))
	return Transform3D(Basis.IDENTITY, HIP) * Transform3D(q, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -HIP)


const CHANNELS := ["reachL", "reachR", "underL", "underR", "roundL", "roundR", "bow", "twist", "sway", "legs", "head_x", "head_y", "head_z",
	"armL_x", "armL_z", "armR_x", "armR_z", "shut", "open", "stream", "sit"]

func _pose_her(delta: float) -> void:
	var goal: Dictionary = POSES[_pose].duplicate()
	for k in _more:
		goal[k] = float(goal.get(k, 0.0)) + float(_more[k])
	var going := clampf(_speed / WALK, 0.0, 1.0)
	if held and state == "free" and going < 0.1 and not snoozing and fmod(_t, 7.0) > 4.2:   # (standing still: a proper cuddle now and then)
		goal = POSES.cuddle.duplicate()
	var run := _run()
	var air := smoothstep(0.0, 0.35, _up)
	goal["stream"] = going * 0.9 + (0.8 if state == "up" else 0.0) + air * 0.7
	goal["bow"] = float(goal.get("bow", 0.0)) + run * 15.0
	goal["head_x"] = float(goal.get("head_x", 0.0)) - run * 11.0 - air * 6.0
	if not held and not _ball_in and not _fruit:
		goal["reachL"] = float(goal.get("reachL", 0.0)) + run * 0.3   # (elbows bent, sort of)
		goal["reachR"] = float(goal.get("reachR", 0.0)) + run * 0.3
	if _up > 0.0:
		goal["open"] = 1.0
	fun.pose(goal)
	if state == "busy" and _pose in ["pet", "hug"]:   # (her face a little toward you)
		var you: float = Vector3(sin(_face), 0, cos(_face)).signed_angle_to(-garden._cam_forward(), Vector3.UP)
		goal["head_y"] = clampf(rad_to_deg(you), -24.0, 24.0)
	var ease := 1.0 - exp(-(22.0 if _pose == "throw" else 9.0) * delta)
	for k in CHANNELS:
		_now[k] = lerpf(_v(k), float(goal.get(k, 0.0)), ease)
	if state == "rock":
		_now["sway"] = lerpf(_v("sway"), 5.5 * sin(_rocked * 1.9), minf(1.0, delta * 8.0))
	# Her whole body: a bounce with each step, a little hop in the twirl.
	var step := _stride * TAU / 1.75
	var swing := sin(step) * going
	swing *= 1.0 - air
	_bounce = absf(cos(step)) * (0.030 + 0.030 * run) * going
	var turn := 0.0
	if state == "up":
		var k := clampf((_spin - 0.35) / 1.7, 0.0, 1.0)
		turn = smoothstep(0.0, 1.0, k) * TAU * 2.0
	var l := _v("legs") + 26.0 * sin(_land * PI)
	var legs := 30.0 + 14.0 * run
	var crouch := LEG * (1.0 - cos(deg_to_rad(l * 1.05))) * 0.9
	var sit := _v("sit")
	_perch = move_toward(_perch, fun.perch(), delta * 3.0)
	_m.position = Vector3(0, _perch, 0)
	_m.position.y += -sit * 0.385 * SIZE
	_m.position.y += (_bounce - LEG * (1.0 - cos(deg_to_rad(legs * swing))) * 0.55 - crouch) * SIZE + _up
	var spun: Array = fun.turns(delta)
	_m.rotation = Vector3(0, _face + turn + spun[0], 0)
	if spun[1] > 0.0:   # (head over heels, round her middle)
		_m.basis = (_m.basis.orthonormalized() * Basis(Vector3.RIGHT, spun[1])).scaled(Vector3.ONE * SIZE)
		_m.position += Vector3(0, 1.0, 0) - _m.basis.orthonormalized() * Vector3(0, 1.0, 0)
	var up := _upper()
	var breathe := sin(_t * 2.0)
	var free_arms := 0.0 if state == "play" and fun.kind != "run" else 1.0 - clampf(maxf(_v("underL"), maxf(_v("reachL"), _v("reachR")) - run * 0.3), 0.0, 1.0)
	var arms := 26.0 + 18.0 * run
	var out := 48.0 * air * free_arms   # (arms flung out as she jumps)
	_set_part("Torso", up, Vector3(0, swing * -4.0, 0))
	_set_part("HeadJ", up, Vector3(_v("head_x") + breathe * 0.6, _v("head_y") + swing * 2.5, _v("head_z") + sin(_t * 0.9) * 0.8))
	var pat := sin(_t * 9.0) * 9.0 * _stroke
	_set_part("ArmL", up, Vector3(_v("armL_x") + swing * arms * free_arms, 0, _v("armL_z") + breathe * 0.8 + going * 3.0 + out))
	_set_part("ArmR", up, Vector3(_v("armR_x") - swing * arms * free_arms + pat + (sin(_t * 13.0) * 10.0 if _pose == "wave" else 0.0), 0, _v("armR_z") - breathe * 0.8 - going * 3.0 - out))
	_set_part("LegL", Transform3D.IDENTITY, Vector3(-legs * swing - l * 1.05 - 30.0 * air - 84.0 * sit, 0, l * 0.1 + 5.0 * sit))
	_set_part("LegR", Transform3D.IDENTITY, Vector3(legs * swing - l * 1.05 + 14.0 * air - 84.0 * sit, 0, -l * 0.1 - 5.0 * sit))
	_bring_hand(up, delta)
	var horn := fun.horn(delta)
	if horn > 0.0:   # (the party horn, up to her mouth)
		var hand := Vector3(0.094, 0.135, 0.285) + Vector3(0.0, -_v("head_x") * 0.003, 0.0)
		_now["reachR"] = lerpf(_v("reachR"), 0.5, horn)
		_now["underR"] = lerpf(_v("underR"), 0.0, horn)
		_key("reachR", _v("reachR"))
		_key("underR", _v("underR"))
		var aim := Quaternion(Vector3(-0.099, -0.234, 0.220).normalized(), hand.normalized())
		(_parts.ArmR as Node3D).transform = up * (_home.ArmR as Transform3D) * Transform3D(Basis(Quaternion.IDENTITY.slerp(aim, horn)), Vector3.ZERO)
	var knee := (0.42 + 0.35 * run) * going * (1.0 - air)
	_key("bendL", l / 74.0 + maxf(0.0, cos(step + 0.5)) * knee + 0.5 * air)
	_key("bendR", l / 74.0 + maxf(0.0, -cos(step + 0.5)) * knee + 0.6 * air)
	for k in ["reachL", "reachR", "underL", "underR", "roundL", "roundR", "stream"]:
		_key(k, _v(k))
	# Her face.
	_next_blink -= delta
	if _next_blink <= 0.0:
		_next_blink = randf_range(2.0, 5.0)
		_blink = 0.13
	_blink = maxf(0.0, _blink - delta)
	var shut := _blink > 0.0 or _v("shut") > 0.5
	_parts["Plain_Shut"].visible = shut
	for n in ["Plain_Whites", "Plain_Irises", "Plain_Lids"]:
		_parts[n].visible = not shut
	var open := _v("open") > 0.5
	_parts["Plain_MouthOpen"].visible = open
	_parts["Plain_MouthSmile"].visible = not open and horn <= 0.0
	_parts["Plain_MouthNeutral"].visible = false
	_parts["Plain_MouthSmall"].visible = horn > 0.0


## Feeding someone in her arms: her left hand comes up to where the fruit is.
var _hand_up := 0.0

func _bring_hand(up: Transform3D, delta: float) -> void:
	var on: bool = held != null and held._held_fruit != null and is_instance_valid(held._held_fruit)
	_hand_up = move_toward(_hand_up, 1.0 if on else 0.0, delta * 4.0)
	if _hand_up <= 0.0:
		return
	var k := smoothstep(0.0, 1.0, _hand_up)
	_now["reachL"] = maxf(_v("reachL"), k)
	_now["underL"] = minf(_v("underL"), 1.0 - k)
	var home: Transform3D = _home.ArmL
	if on:
		_hand_to = (_m.global_transform * up * home).affine_inverse() * held._held_fruit.global_position + Vector3(0.045, -0.075, -0.01)
	var turn := Quaternion(HAND_L.normalized(), _hand_to.normalized())
	(_parts.ArmL as Node3D).transform = up * home * Transform3D(Basis(Quaternion.IDENTITY.slerp(turn, k)), Vector3.ZERO)

const HAND_L := Vector3(0.025, -0.202, 0.363)   # where that hand is from her shoulder, reaching out
var _hand_to := HAND_L


func _set_part(n: String, up: Transform3D, turn: Vector3) -> void:
	var home: Transform3D = _home[n]
	(_parts[n] as Node3D).transform = up * home * Transform3D(Basis.from_euler(turn * (PI / 180.0)), Vector3.ZERO)


func _key(k: String, to: float) -> void:
	for q in _keys[k]:
		Look.shape(q[0], q[1], clampf(to, 0.0, 1.0))


# ---- Testing ----

## --girl[=pet|hug|hold|rock|up|down|ball|throw|walk|call] with --shot: does that by herself.
func test(shot: Dictionary) -> void:
	if shot.has("girl_did") or float(shot.t) < 1.0:
		return
	shot["girl_did"] = true
	garden.zoom_out()
	garden._dist = float(shot.get("near", garden._dist))
	var d: Dino = garden.dinos[int(shot.get("who", 0))] if not garden.dinos.is_empty() else null
	match String(shot.girl):
		"clip":
			set_meta("clip", load("res://tools/girl_clip.gd").new())
			get_meta("clip").run(self, shot)   # (how deep dinos go into her: see there)
		"pet": _go_to(d, _pet.bind(d))
		"hug": _go_to(d, _hug.bind(d))
		"hold", "rock", "up", "down", "nap", "off", "card", "feed", "trip", "feedheld", "swap":
			d.position = garden.clamp_to_lawn(position + Vector3(1.2, 0, 0))
			if shot.has("kind"):
				load("res://tools/girl_clip.gd").make(d, String(shot.kind))
			_go_to(d, _pick_up.bind(d))
			var waited := 0.0
			while not (_has and state == "free"):
				await get_tree().process_frame
				waited += get_process_delta_time()
				if waited > 4.0 and not held:   # (it wandered off meanwhile)
					waited = 0.0
					_go_to(d, _pick_up.bind(d))
			match String(shot.girl):
				"rock": _rock()
				"swap":   # (from holding to rocking, or with --back the other way; --freeze=S: that far into it)
					await get_tree().create_timer(0.8).timeout
					_rock()
					if shot.has("back"):
						await get_tree().create_timer(2.0).timeout
						_rock()
					await get_tree().create_timer(float(shot.get("freeze", 0.2))).timeout
					shot["t"] = 999.0
				"nap":
					_rock()
					await get_tree().create_timer(SLEEPY_AFTER + 1.0).timeout
					_put_down()
				"up": _twirl()
				"off", "card", "feed", "trip", "feedheld":   # (awkward moments, with a baby in her arms)
					await get_tree().create_timer(0.8).timeout
					match String(shot.girl):
						"off": garden.play_as_girl(false)
						"card": garden.focus_dino(d)
						"feedheld":
							Game.add_fruit("apple")
							d.data.fullness = 40.0
							_feed_held()
						"feed":
							Game.add_fruit("apple")
							d.data.fullness = 40.0
							d.feed("apple")
						"trip": Game.switch_garden("beach")
				"down":
					await get_tree().create_timer(0.6).timeout
					_put_down()
		"on", "join":   # (on: --on=trampoline puts one down and she gets on it; join: with what dino --who is doing; --freeze=S after she starts)
			if shot.girl == "on":
				var it: Decor = null
				for dc: Decor in garden.decor:
					if dc.entry.id == String(shot.on):
						it = dc
				fun.go(String(shot.get("does", fun.TOYS.get(it.toy(), ["", "dance"])[1])), it, null)
			else:
				await get_tree().create_timer(float(shot.get("after", 3.0))).timeout
				print("OFFER ", d.action, " ", fun.doing(d))
				position = garden.clamp_to_lawn(d.position + Vector3(-1.6, 0, 0.6))
				if not fun.doing(d).is_empty():
					fun.go(fun.doing(d)[1], d._toy if fun.doing(d)[1] in ["pat", "pose"] else null, d)
			var since := 0.0
			while fun.kind == "" and since < 9.0:
				await get_tree().process_frame
				since += get_process_delta_time()
			print("DOES ", fun.kind, " ", _choices().map(func(c): return c[0]))
			if shot.has("awkward"):   # (--awkward=away|walk|race|trip|off|party|decorate)
				await get_tree().create_timer(1.3).timeout
				var was := fun.toy
				match String(shot.awkward):
					"away": garden._get_off(was)
					"gone": garden.put_away(was) if garden.has_method("put_away") else was.queue_free()
					"walk": _stick_way = Vector2(1, 0)
					"tap": go(position + Vector3(3, 0, 1))
					"dino": _go_to(d, _pick_up.bind(d))
					"trip": Game.switch_garden("beach")
					"off": garden.play_as_girl(false)
					"decorate": garden.hud.decorate() if garden.hud.has_method("decorate") else null
				if not is_inside_tree():
					return
				await get_tree().create_timer(1.6).timeout
				if not is_inside_tree():
					return
				print("AFTER ", state, " '", fun.kind, "' user ", was.user if is_instance_valid(was) else "gone", " perch %.2f up %.2f at %s" % [_perch, _up, position])
				shot["t"] = 999.0
				return
			if shot.has("press"):
				await get_tree().create_timer(0.8).timeout
				_press(int(shot.press))
			if shot.has("freeze"):
				await get_tree().create_timer(float(shot.freeze)).timeout
				shot["t"] = 999.0
		"ball": _ball_button()
		"throw":
			_ball_button()
			await get_tree().create_timer(0.6).timeout
			_press(0)
		"call": _call()
		"jump", "runjump", "run", "holdjump":
			var goes := Vector3(1, 0, 0.15)
			if shot.girl == "holdjump":
				_pick_up(d)
				await get_tree().create_timer(2.0).timeout
			elif shot.girl != "jump":
				_path.assign([position + goes * 3.0, position + goes * 9.0])
				_running = true
				await get_tree().create_timer(0.6).timeout
			if shot.girl != "run":
				_jump()
			if shot.has("freeze"):   # (the picture is taken that many seconds in)
				await get_tree().create_timer(float(shot.freeze)).timeout
				shot["t"] = 999.0
		"walk": go(position + Vector3(5, 0, 0.5))
		"give":
			if shot.has("kind"):   # (--kind=run_dino, --kind=baby, --kind=flyno/fly)
				load("res://tools/girl_clip.gd").make(d, String(shot.kind))
			if Game.basket.is_empty() or shot.has("fruit"):
				Game.add_fruit(String(shot.get("fruit", "apple")))
			d.data.fullness = 40.0
			_go_to(d, _feed.bind(d))
			if shot.has("leave"):   # (--leave: walks off halfway)
				while d.action != "eat":
					await get_tree().process_frame
				await get_tree().create_timer(1.2).timeout
				_job += 1
				state = "free"
				_take("stand")
				go(position + Vector3(2.5, 0, 0))
				await get_tree().create_timer(0.8).timeout
				shot["t"] = 999.0
		"shake", "pick", "gather", "water":   # (--plant=N: which one)
			var p: Plant = garden.plants[int(shot.get("plant", 0))]
			for i in p.growth.size():
				p.growth[i] = 1.0
			p._redraw()
			position = _near_spot(p.position, p.radius() + 0.4)
			if shot.girl == "gather":
				garden.drop_fruit(p, p.take_ripe(3))
				await get_tree().create_timer(1.0).timeout
				tapped_fruit(garden.ground_fruit[-1])
			else:
				_to_plant(p, {"shake": _shake, "pick": _pick_fruit, "water": _water}[shot.girl].bind(p))
				if shot.has("freeze"):
					await get_tree().create_timer(float(shot.freeze)).timeout
					shot["t"] = 999.0
		"post":
			print("SIGN ", Game.garden_id, " ", sign_post.position)
			_walk_to(_near_spot(sign_post.position, 1.2), func(): _look_at(sign_post.position))
		"travel", "races":   # (with a dino in her arms; --to=GARDEN)
			_go_to(d, _pick_up.bind(d))
			while not (_has and state == "free"):
				await get_tree().process_frame
			if shot.girl == "travel":
				var to := String(shot.get("to", "beach"))
				var g: Dictionary = Game.gardens.get(to, {})
				if shot.has("full") and not g.is_empty():   # (--full: no room there; only while she asks)
					var eggs: Array = g.eggs
					g.eggs = range(int(Tune.GARDEN_MAX))
					travel(to)
					g.eggs = eggs
				else:
					travel(to)
			else:
				_to_races()


# ---- Buttons and the stick ----

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 2
	add_child(_ui)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = garden.hud.theme_of()
	_ui.add_child(_root)
	for i in 4:
		var b := Ui.pill("", [Ui.PINK, Ui.LEMON, Ui.BLUE, Ui.PEACH][i], 18)
		Screen.multi_touch(b)   # (one thumb on the stick, the other here)
		b.focus_mode = Control.FOCUS_NONE
		b.button_down.connect(_press.bind(i))   # (an extra finger only gives a button_down)
		_root.add_child(b)
		_btns.append(b)
	_jump_btn = Ui.pill("", Ui.MINT, 18)
	Screen.multi_touch(_jump_btn)
	_jump_btn.focus_mode = Control.FOCUS_NONE
	_jump_btn.button_down.connect(_jump)
	_root.add_child(_jump_btn)
	_stick = Control.new()
	_stick.mouse_filter = Control.MOUSE_FILTER_STOP
	_stick.draw.connect(_draw_stick)
	_root.add_child(_stick)


## What the buttons do now: [words, what it does], at most four, the main one first.
func _choices() -> Array:
	if state == "play":
		return fun.choices()
	var out := _here()
	if fun.partying() and not held and not at_post:   # (never squeezed out)
		out.insert(mini(out.size(), 3), ["Toot!", fun.toot])
	var offer := fun.offer()
	if at_post and not offer.is_empty():   # (after the signpost's own three)
		out.append(offer)
	elif not offer.is_empty():
		out.insert(0 if near == null and plant == null else mini(out.size(), 3 if not fun.partying() else 2), offer)
	return out.slice(0, 4)


func _here() -> Array:
	var out := []
	if at_post:
		out = [["Gardens", _to_gardens], ["Shop", _to_shop], ["Races", _to_races]]
		if held:
			out.append(["Put down", _put_down])
		return out
	if held:
		out = [["Stop" if state == "rock" else "Rock", _rock], ["Put down", _put_down]]
		if not snoozing:
			out.append(["Twirl!", _twirl])
			if _food(held) != "" and not held._held_fruit:
				out.append(["Feed", _feed_held])
		return out
	if _ball_in:
		return [["Throw!", _throw], ["Put away", _drop_ball]]
	if near and is_instance_valid(near):
		var d := near
		out = [["Pet", _go_to.bind(d, _pet.bind(d))], ["Pick up", _go_to.bind(d, _pick_up.bind(d))]]
		if not d.is_asleep():
			if _food(d) != "":
				out.append(["Feed", _go_to.bind(d, _feed.bind(d))])
			if not d.data.baby:
				out.append(["Hug", _go_to.bind(d, _hug.bind(d))])
	elif plant and is_instance_valid(plant):
		if not plant.grown():
			out = [["Water", _to_plant.bind(plant, _water.bind(plant))]]
		else:
			out = [["Shake", _to_plant.bind(plant, _shake.bind(plant))]]
			if plant.ripe_count() > 0:
				out.append(["Pick fruit", _to_plant.bind(plant, _pick_fruit.bind(plant))])
	else:
		out = [["Come here!", _call]]
	if fallen and out.size() < 4:
		out.append(["Gather", _gather.bind(fallen)])
	if fruit != "" and near == null and out.size() < 4:
		out.append(["Put away", _put_fruit_away])
	if out.size() < 4 and plant == null:
		out.append(["Ball" if ball == null else ("Pick up ball" if ball.user == null and _flat(ball.position - position).length() < 1.6 else "Put ball away"), _ball_button])
	return out


func _press(i: int) -> void:
	if state == "busy" or not _plain():
		return
	var list := _choices()
	if i < list.size():
		(list[i][1] as Callable).call()


func _unhandled_key_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo or not _plain() or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if e.physical_keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_jump()
		return
	var i: int = {KEY_X: 0, KEY_C: 1, KEY_V: 2, KEY_B: 3}.get(e.physical_keycode, -1)
	if i >= 0:
		get_viewport().set_input_as_handled()
		_press(i)


func _layout(plain: bool) -> void:
	_root.visible = plain and not garden.focus
	if not _root.visible:
		_stick_finger = -99
		_stick_way = Vector2.ZERO
		return
	var sz := Screen.size()
	var u: float = garden.hud.frame.u
	var tall: bool = garden.hud.frame.tall
	var list := _choices()
	var w := (152.0 if tall else 190.0) * u
	var h := maxf(48.0, (50.0 if tall else 54.0) * u)
	var right := sz.x - (16.0 if tall else 46.0) * u
	if tall:
		w = minf(w, (right - (_stick.position.x + _stick.size.x + 12.0 if Screen.touch else 24.0) - 8.0) * 0.5)
	var y: float = garden.hud._wheel_btn.position.y - 10.0
	# Jump is always there, at the bottom; the rest go up from it, in two rows where the screen is low.
	var top: float = garden.hud.frame.inside().position.y + (150.0 if tall else 124.0) * u
	var rows := maxi(2, int((y - top) / (h + 8.0)))
	for i in 5:
		var b: Button = _jump_btn if i == 0 else _btns[i - 1]
		b.visible = i == 0 or i <= list.size()
		if not b.visible:
			continue
		b.text = ("Jump" if i == 0 else String(list[i - 1][0])) + Screen.key_hint(["Space", "X", "C", "V", "B"][i])
		b.size = Vector2(w, h)
		Screen.fit_text(b, int((17.0 if tall else 18.0) * u))
		var col := i % 2 if tall else i / rows   # (phones held upright: pairs beside the stick, so they never cover whoever she's with)
		var row := i / 2 if tall else i % rows
		b.position = Vector2(right - w - (w + 8.0) * col, y - (h + 8.0) * (row + 1))
		b.modulate.a = 0.55 if state == "busy" else 1.0
	_stick.visible = Screen.touch
	if _stick.visible:
		var d := clampf(minf(sz.x, sz.y) * 0.32, 112.0, 150.0)
		_stick.size = Vector2(d, d)
		_stick.position = Vector2(18.0 * u + 4.0, garden.hud.frame.strip_top() - d - 16.0)
	_mind_stick()
	_stick.queue_redraw()


## The stick follows whichever finger went down on it.
var _stick_far := false        # (pushed right to its edge: sprinting)

func _mind_stick() -> void:
	_stick_way = Vector2.ZERO
	_stick_far = false
	if not _stick.visible:
		_stick_finger = -99
		return
	if not Screen.fingers.has(_stick_finger):
		_stick_finger = -99
		for i in Screen.fingers:
			if _stick.get_global_rect().grow(10.0).has_point(Screen.fingers[i]) and not _seen_fingers.has(i):
				_stick_finger = i
	_seen_fingers = Screen.fingers.duplicate()   # (one that slides onto it from elsewhere isn't steering)
	if _stick_finger == -99:
		return
	var v: Vector2 = (Screen.fingers[_stick_finger] - _stick.get_global_rect().get_center()) / (_stick.size.x * 0.40)
	_stick_far = v.length() > RUN_FROM
	v = v.limit_length(1.0)
	_stick_way = Vector2(v.x, -v.y)

var _seen_fingers := {}


## How much room the stick takes, for the training notes above it.
func stick_room() -> float:
	if not _root.visible:
		return 0.0
	if _stick.visible:
		return _stick.size.y + 20.0
	return (_jump_btn.size.y + 8.0) * 3.0 + 12.0 if garden.hud.frame.tall else 0.0   # (the buttons reach across)


## Is this finger steering? (The garden leaves it alone.)
func owns(finger: int, at: Vector2) -> bool:
	return _root.visible and _stick.visible and (finger == _stick_finger or _stick.get_global_rect().grow(10.0).has_point(at))


func _draw_stick() -> void:
	var c := _stick.size * 0.5
	var r := _stick.size.x * 0.5
	_stick.draw_circle(c, r, Color(1, 1, 1, 0.28))
	_stick.draw_arc(c, r - 1.5, 0, TAU, 48, Color(Ui.INK, 0.55), 3.0, true)
	var k := c + Vector2(_stick_way.x, -_stick_way.y) * r * 0.55
	_stick.draw_circle(k, r * 0.42, Ui.LEMON if _stick_far else Ui.PINK)
	_stick.draw_arc(k, r * 0.42, 0, TAU, 40, Ui.INK, 3.0, true)
