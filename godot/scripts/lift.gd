class_name Lift
extends Node
## Bringing a dino out of Dino Storage: the enormous bronto (bronto.gd) lifts
## it up to the garden on his head. The first time (and whenever the last one
## leaves) you see all of it: the bay rattles and rises, up and up; the hole in
## the garden groans open, out they pop, he bows and your dino slides off; back
## down he goes, and the lid drops into place. After that it's a short one,
## without leaving the garage. A tap, Enter, Space or Esc skips it. Started by
## garage.gd (bring_out); numbers in Tune.LIFT. Test: --garage=N --lift[=short].

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal over

const BURST := 2.45               # when the bay goes up, after the rumbling (s)
const FAR_DOWN := -9.0
const DIP := 0.6                  # how far he bows to let it off (0 to 1)
const LEAP := 4.75                # …and when it jumps
var garage: Garage
var garden: Node
var full := true
var stage := "up"
var _b: Bronto
var _who: Racer
var _d: DinoData
var _pit: MeshInstance3D          # the hole in the garage's floor
var _fill: OmniLight3D            # so you can see his face down there
var _cam: Camera3D                # in the garden
var _hint: CanvasLayer
var _hatch: MeshInstance3D
var _eek: Label3D                 # "!"
var _shake := 0.0                 # how hard the bay's rattling (0 to 1)
var _who_mats: Array[ShaderMaterial] = []
var _s := 0.0                     # seconds into this stage
var _said := {}                   # sounds and one-off things done this stage
var _base := Vector3.ZERO         # where the lid lies
var _yaw := 0.0                   # the garden's camera…
var _face := 0.0                  # …which way he bows…
var _land := Vector3.ZERO         # …and where your dino lands
var _from := Transform3D.IDENTITY  # …and jumps from
var _swing := 0.0                 # the lamp it bumps
var _done := false


func setup(g: Garage, who: Racer, whole: bool) -> void:
	garage = g
	garden = g.garden
	process_mode = Node.PROCESS_MODE_ALWAYS
	_who = who
	_d = who.data
	full = whole
	_who_mats = who.get_meta("sunk")
	_b = g.bronto
	_base = _b.position
	_b.awake = true
	_pit = g.pit
	_fill = g.fill
	_hatch = MeshInstance3D.new()   # the way out, in the ceiling
	var hq := PlaneMesh.new()
	hq.size = Vector2.ONE * float(Tune.LIFT.LID) * 1.06
	_hatch.mesh = hq
	_hatch.material_override = Look.flat(Color.BLACK)
	_hatch.rotation.x = PI
	_hatch.position.y = 4.68 - _pit.position.y
	_pit.add_child(_hatch)
	_eek = Label3D.new()
	_eek.text = "!"
	_eek.font = Ui.title_font()
	_eek.font_size = 120
	_eek.pixel_size = 0.006
	_eek.outline_size = 36
	_eek.outline_modulate = Ui.INK
	_eek.modulate = Ui.hot(Ui.LEMON)
	_eek.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_eek.no_depth_test = true
	_eek.visible = false
	add_child(_eek)
	Screen.hold = true
	Game.hold_saves = true
	if full:
		garage._ui.visible = false
		_hint = CanvasLayer.new()
		_hint.layer = 20
		add_child(_hint)
		var l := Ui.words("Tap to skip ❯", 17, Color(1, 1, 1, 0.85))
		l.name = "Skip"
		_hint.add_child(l)
	_go("up" if full else "short")
	_process(0.0)


func _go(to: String) -> void:
	stage = to
	_s = 0.0
	_said.clear()


# ---- Timing ----

## Through [time, value] keys, smoothly.
static func keys(k: Array, at: float) -> float:
	if at <= k[0][0]:
		return k[0][1]
	for i in k.size() - 1:
		if at < k[i + 1][0]:
			return lerpf(k[i][1], k[i + 1][1], smoothstep(0.0, 1.0, (at - k[i][0]) / (k[i + 1][0] - k[i][0])))
	return k[-1][1]


## True once, when this stage gets to `at`.
func _now(at: float) -> bool:
	if _s < at or _said.has(at):
		return false
	_said[at] = true
	return true


func _shut(blinks: Array) -> float:
	for q in blinks:
		if absf(_s - q) < 0.09:
			return 1.0
	return 0.0


func _process(delta: float) -> void:
	if _done:
		return
	_s += delta
	if _hint:
		var sz := Screen.size()
		var l: Label = _hint.get_node("Skip")
		l.visible = _s > 0.6 or stage != "up"
		l.position = sz - l.get_combined_minimum_size() - Vector2(22, 18)
	match stage:
		"up": _up()
		"out": _out()
		"home": _home()
		"short": _short()
	if _done:
		return
	if stage != "out":
		_through(_pit.global_position, Tune.LIFT.LID * 0.5, true)
		_fill.light_energy = Tune.LIFT.FILL * clampf(_b.position.y - _base.y, 0.0, 1.0)
		garage.nudge_lamp(_swing, _shake)


## In the garage: his head up to `y`, your dino on it, facing `face` and
## `hop` m up off the lid. The whole bay rattles by _shake.
func _ride(up: float, turn: float, shut: float, face := NAN, hop := 0.0) -> void:
	_b.position = _base + Vector3(0.05 * sin(_s * 61.0), 0.025 * absf(sin(_s * 37.0)), 0.03 * sin(_s * 53.0)) * _shake + Vector3(0, up, 0)
	_b.rotation.z = 0.02 * sin(_s * 47.0) * _shake
	_b.pose(turn, 0.0, shut)
	if _who and is_instance_valid(_who):
		_who.global_position = _b.seat() + Vector3(0, hop, 0)
		_who.rotation = Vector3(0, lerp_angle(_who.rotation.y, 0.25 + turn * 0.6 if is_nan(face) else face, 0.12), _b.rotation.z)
		_eek.global_position = _who.global_position + Vector3(0, 0.35 + 1.75 * _d.size(), 0)
	# The lamp swings out of the way as its head gets there, and back.
	var high := up + hop + 1.3 * _d.size() if _who else up
	_swing = lerpf(_swing, 1.0 if high > Tune.GARAGE.LAMP_Y - 0.9 and up < 25.0 else 0.0, 0.16)


## Something's down there: your dino looks at the floor, not at all sure
## about this, then nearly jumps out of its skin when it goes up (at `burst`).
func _fright(uneasy: float, burst: float) -> void:
	var s := _s
	if not _who:
		return
	_who.peer = keys([[uneasy, 0.0], [uneasy + 0.2, 0.6]], s) if s < burst else 0.0
	_who.winded = s > uneasy + 0.25 and s < burst   # (a drop of sweat)
	_who.startled = keys([[burst, 0.0], [burst + 0.07, 1.0], [burst + 0.75, 1.0], [burst + 1.15, 0.0]], s)
	_eek.visible = s > burst + 0.03 and s < burst + 0.8
	_eek.scale = Vector3.ONE * keys([[burst, 0.2], [burst + 0.12, 1.35], [burst + 0.22, 1.0]], s)
	if _now(uneasy + 0.3):
		Sfx.play("gulp")
	if _now(burst + 0.02):
		Sfx.play("eek")


## He and his passenger show through this opening on their way up.
func _through(p: Vector3, r: float, square: bool) -> void:
	_b.in_hole(p, r, square)
	if _who and is_instance_valid(_who):
		Sunk.at(_who_mats, p, r, square)


# ---- The whole thing ----

## The ground shakes; your dino looks down at it. Shakes again, harder. Then
## up it goes, with a face under it, and a neck, and more neck.
func _up() -> void:
	var s := _s
	var up := keys([[BURST, 0.0], [BURST + 0.5, 2.35], [BURST + 0.75, 2.15], [4.7, 2.15], [6.0, 7.0]], s)
	if s > 5.7:
		up = 6.55 + (s - 5.7) * 4.2
	_shake = keys([[0.4, 0.0], [0.5, 0.55], [1.0, 0.55], [1.15, 0.0], [1.6, 0.0], [1.75, 0.8], [BURST - 0.1, 1.3], [BURST + 0.1, 0.0]], s)
	if _now(0.4):
		Sfx.play("rustle")
	if _now(1.6):
		Sfx.play("rustle", 0.85)
		Sfx.play("rumble")
	if _now(BURST):
		Sfx.play("untape")
	if _now(3.55):
		Sfx.play("bronto")
	if _now(4.9):
		Sfx.play("up_we_go")
	_fright(0.75, BURST)
	var face := NAN
	var hop := 0.0
	if _who:
		_who.mode = "cheer" if s > 4.7 else "stand"
		if s < BURST:   # a look round, a look at you…
			face = keys([[0.6, 0.35], [0.9, 0.95], [1.2, 0.95], [1.5, 0.15], [1.9, 0.15], [2.1, 0.7]], s)
		else:
			hop = 0.6 * maxf(0.0, sin((s - BURST - 0.06) / 0.85 * PI)) if s < BURST + 0.91 else 0.0
			if s > 3.75 and s < 4.6:   # (…and who IS that?)
				_who.peer = 0.55
				face = 0.5
	_ride(up, keys([[3.5, 0.0], [3.8, -0.55], [4.1, -0.55], [4.5, 0.4], [5.4, 0.4], [7.2, 2.6]], s), _shut([3.3, 3.5, 4.3]), face, hop)
	var jolt := Vector3(sin(s * 59.0), sin(s * 71.0), 0) * 0.018 * _shake
	_film(garage._cam, Vector3(_base.x, keys([[BURST - 0.1, 1.25], [BURST + 0.35, 2.55], [BURST + 0.9, 2.45], [4.0, 2.1], [4.7, 2.05], [5.6, 1.5]], s), 0) + jolt, Vector3(-0.3, 0.17, 1.0), keys([[0.0, 3.8], [BURST - 0.05, 3.5], [BURST + 0.35, 5.9], [BURST + 0.9, 5.7], [4.0, 5.1], [4.7, 5.0], [5.6, 4.2]], s), 3.6)
	if s > 6.7:
		_to_garden()


## The hole in the garden groans open, and somebody's here.
func _out() -> void:
	var s := _s
	var h: Hole = garden.hole
	var L: Dictionary = Tune.LIFT
	h.wide = keys([[0.2, 1.0], [0.6, 1.6], [0.75, 1.4], [1.3, L.OPEN], [7.6, L.OPEN], [8.2, 0.9], [8.4, 1.06], [8.55, 1.0]], s)
	var up: float = L.UP
	_b.global_position = h.position + Vector3(0, keys([[1.0, FAR_DOWN * 0.4], [2.2, up + 0.35], [2.5, up], [6.9, up], [7.15, up + 0.2], [8.0, FAR_DOWN * 0.45]], s), 0)
	var look := keys([[2.6, 0.15], [2.9, -0.45], [3.25, -0.45]], s)
	var bow := keys([[3.6, 0.0], [4.3, DIP], [5.0, DIP], [5.8, 0.0]], s)
	var turn: float = lerp_angle(_yaw + look, _face, keys([[3.2, 0.0], [3.7, 1.0]], s))
	turn = lerp_angle(turn, _yaw + 0.2, keys([[5.9, 0.0], [6.4, 1.0]], s))
	_b.pose(turn, bow, _shut([2.8, 4.9, 6.45, 6.65]))
	_through(h.opening(), Hole.R * h.wide, false)
	if _now(0.2):
		Sfx.play("groan", 1.15)
		h.stare()
	if _now(1.5):
		Sfx.play("up_we_go", 1.1)
	if _now(2.2):
		Sfx.play("pop")
	if _now(2.75):
		Sfx.play("bronto", 1.05)
	if _now(4.65):
		Sfx.play("wee")
	if _now(5.45):
		Sfx.play("hop")
	if _now(6.4):
		Sfx.play("bronto", 1.25)
	if _now(7.1):
		Sfx.play("down_we_go")
	if _now(8.2):
		Sfx.play("thud")
	if _who:
		var lid := _b.top.global_basis.orthonormalized()   # (it leans with the lid, so its feet stay on it)
		if s < LEAP:
			_who.global_position = _b.seat(keys([[4.1, -0.25], [LEAP, 1.2]], s))
			_who.global_basis = lid * Basis(Vector3.UP, 0.25 * (1.0 - bow))
			_who.mode = "cheer" if s > 1.7 and s < 3.6 else "stand"
			_from = _who.global_transform
		else:   # one good jump, up and out, well clear of the edge
			var q := clampf((s - LEAP) / 0.7, 0.0, 1.0)
			var out := 1.0 - pow(1.0 - q, 1.5)
			_who.mode = "cheer"
			_who.global_position = Vector3(lerpf(_from.origin.x, _land.x, out), lerpf(_from.origin.y, _land.y, q * q) + sin(q * PI) * 0.55, lerpf(_from.origin.z, _land.z, out))
			_who.global_basis = _from.basis.slerp(Basis(Vector3.UP, _face), smoothstep(0.0, 0.6, q))
			if q >= 1.0:
				_who.queue_free()
				_who = null
				_deliver()
	_film(_cam, h.position + Vector3(sin(_face), 0, cos(_face)) * 1.4 + Vector3(0, keys([[0.0, 1.5], [2.0, 3.3]], s), 0), Vector3(sin(_yaw), 0.36, cos(_yaw)), keys([[0.0, 6.4], [2.0, 8.6]], s), 7.8)
	if s > 9.0:
		_from_garden()


## The lid comes down, and it's a parking bay again.
func _home() -> void:
	var s := _s
	_ride(keys([[0.0, 8.5], [1.3, 2.15], [2.2, 2.15], [2.7, 0.10], [2.8, 0.0], [2.9, 0.05], [3.0, 0.0]], s), keys([[1.2, 0.5], [1.6, -0.35], [2.1, 0.0]], s), _shut([1.5, 1.95]))
	if _now(0.05):
		Sfx.play("down_we_go")
	if _now(2.75):
		Sfx.play("thud")
	_film(garage._cam, Vector3(_base.x, 1.8, 0), Vector3(-0.3, 0.17, 1.0), 5.0, 3.8)
	if s > 3.4:
		_finish()


# ---- The short one ----

func _short() -> void:
	var s := _s
	var up := keys([[0.8, 0.0], [1.15, 2.3], [1.3, 2.15], [1.75, 2.15], [2.4, 9.0], [2.65, 9.0], [3.25, 0.0], [3.32, 0.06], [3.4, 0.0]], s)
	_shake = keys([[0.05, 0.0], [0.15, 0.6], [0.7, 1.1], [0.85, 0.0]], s)
	if _now(0.05):
		Sfx.play("rustle")
	if _now(1.25):
		Sfx.play("bronto", 1.15)
	if _now(1.8):
		Sfx.play("up_we_go", 1.2)
	if _now(2.42):
		Sfx.play("pop")
		if _who:
			_who.visible = false
	if _now(3.2):
		Sfx.play("thud")
	_fright(0.1, 0.8)
	var hop := 0.0
	if _who:
		_who.mode = "cheer" if s > 1.9 else "stand"
		hop = 0.45 * maxf(0.0, sin((s - 0.84) / 0.55 * PI)) if s < 1.39 else 0.0
	_ride(up, keys([[1.25, 0.0], [1.5, -0.35], [1.8, 0.3], [2.4, 1.4], [2.7, 0.0]], s), _shut([1.5]), 0.7 if s < 0.8 else NAN, hop)
	if s > 3.6:
		_finish()


# ---- There and back ----

func _to_garden() -> void:
	var h: Hole = garden.hole
	garden.show_from_below(true)
	_yaw = _clear_view(h.position)
	_choose_landing(h.position)
	h.make_way(_land, _yaw)
	_cam = Camera3D.new()
	_cam.near = 0.5   # (nothing comes that close, and things down the hole need the finer depth)
	garden.add_child(_cam)
	_cam.make_current()
	_b.rest(garage.at)
	_b.reparent(garden, false)
	_shake = 0.0
	_who.startled = 0.0
	_who.winded = false
	_who.peer = 0.0
	_who.reparent(garden, false)
	_go("out")
	_out()


func _from_garden() -> void:
	_leave_garden()
	if Game.box.is_empty():
		_finish()
		return
	garden.show_from_below(false)
	garage.empty_bay()
	_base = garage.bay_at(garage.at)
	garage._cam.make_current()
	_go("home")
	_home()


func _leave_garden() -> void:
	garden.hole.close_up()
	_b.reparent(garage, false)
	_b.rest(garage.at)
	if _cam:
		_cam.queue_free()
		_cam = null


## It's in the garden now (the ride's over as far as the save's concerned).
func _deliver() -> void:
	if _d == null:
		return
	var d := _d
	_d = null
	Game.hole["lifted"] = true
	Game.take_out(d)
	if _land == Vector3.ZERO:
		_yaw = garden._yaw
		_choose_landing(garden.hole.position)
	garden.bring_out(d, _land, _face)


func _finish() -> void:
	if _done:
		return
	_done = true
	if stage == "out" and _cam:
		_leave_garden()
	_deliver()
	if _who and is_instance_valid(_who):
		_who.queue_free()
	_hatch.queue_free()
	_fill.light_energy = 0.0
	_b.awake = false
	garage.nudge_lamp(0.0)
	Screen.hold = false
	Game.hold_saves = false
	garden.show_from_below(false)
	garage._ui.visible = true
	garage._cam.make_current()
	over.emit()
	queue_free()


func _input(e: InputEvent) -> void:
	var press: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed) \
			or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE])
	if e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventKey:
		get_viewport().set_input_as_handled()   # (nothing else hears it meanwhile)
	if press and (_s > 0.4 or stage in ["out", "home"]):
		_finish()


# ---- Looking ----

## At least `high` m up and `across` m wide round `look`, on any screen.
func _film(cam: Camera3D, look: Vector3, from: Vector3, high: float, across: float) -> void:
	var sz := Screen.size()
	cam.fov = 34.0
	var t := 2.0 * tan(deg_to_rad(17.0))
	cam.look_at_from_position(look + from.normalized() * maxf(high / t, across / (t * sz.x / sz.y)), look)


## The garden from the side you were looking from, or as near to it as has
## nothing big in the way.
func _clear_view(at: Vector3) -> float:
	var best: float = garden._yaw
	var least := INF
	for off in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.3, -1.3, 1.8, -1.8]:
		var yaw: float = garden._yaw + off
		var to := Vector3(sin(yaw), 0, cos(yaw))
		var bad := absf(off) * 0.5
		for it in garden.items():
			if it is Decor and it.info.get("low", false):
				continue
			var p: Vector3 = it.position - at
			var ahead := p.dot(to)
			if ahead > 1.5 and ahead < 16.0 and absf(p.cross(to).y) < 2.4 + it.radius():
				bad += 1.0
		for f in GardenMap.L.falls:   # (from outside the cliffs, a waterfall)
			var p := Vector3(f.into[0], 0, f.into[1]) - at
			if p.dot(to) > 0.0 and absf(p.cross(to).y) < 4.0 + float(f.width):
				bad += 3.0
		if bad < least:
			least = bad
			best = yaw
	return best


func _choose_landing(at: Vector3) -> void:
	for off in [0.8, -0.8, 1.25, -1.25, 0.4, -0.4, 1.7, -1.7, 2.3, -2.3, PI]:
		_face = _yaw + off
		_land = at + Vector3(sin(_face), 0, cos(_face)) * float(Tune.LIFT.LAND)
		if GardenMap.on_lawn(_land) and not GardenMap.in_water(_land, 0.5) and not garden.blocked(_land, 0.5):
			if not garden.items().any(func(it): return it.entry.id not in ["scn_tufts", "scn_flowers", "scn_stone"] and it.position.distance_to(_land) < it.radius() + 0.5):
				return
	_face = _yaw + 0.8
	_land = GardenMap.nearest_dry(at + Vector3(sin(_face), 0, cos(_face)) * float(Tune.LIFT.LAND), 0.5)
