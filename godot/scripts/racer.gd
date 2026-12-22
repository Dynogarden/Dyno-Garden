class_name Racer
extends Node3D
## A dino on the race course: the same model and colors as in the garden,
## animated by what it's doing (mode): "run", "swim", "fly", "push" (the
## Power race's ball), "climb" (the Mixed race's wall), "cheer" (won) or
## "stand". The race moves it; this only animates.

const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]
const WING_STAGES := ["nub", "small", "medium", "big"]

var data: DinoData
var mode := "stand"
var speed := 1.0          # how fast its legs go (1 = an ordinary run)
var boosting := false
var winded := false
var lunge := 0.0          # a shove at the Power race's ball (1, fading)
var trip := 0.0           # tripped over a log (1, fading)
var teeter := false       # the Colosseum: wobbling on the very edge

var _pivot: Node3D
var _model: Node3D
var _parts := {}
var _rest := {}
var _skin: Array[MeshInstance3D] = []
var _wings: Array[String] = []
var _t := 0.0
var _stride := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _hop := 0.0
var _sweat: Label3D
var _zzz: Label3D
var _puff: Label3D
var _heart := 0.0
var dazed := 0.0          # seconds of the >~< face (just got bonked)

# The bonk (Tune.BONK): what it's doing ("wind", "bonk", "knock" or ""), as
# keyframes [time, head angle, body lean] played from where it was.
var _act := ""
var _act_t := 0.0
var _act_keys := []
var _act_from := Vector2.ZERO
var _act_hard := 1.0
var _head := 0.0          # the head's angle on the neck now (+ = nose down)
var _lean := 0.0
var _swing_cfg: Dictionary = Tune.HEAD_SWING
var _gear: Array[MeshInstance3D] = []
# Flying fast (through a ring): Tune.RACE_SKILL.RUSH.
var _rush := 0.0          # seconds of it left
var _rush_k := 0.0        # how much it shows now (0 to 1)
var _spin := 0.0          # turns of barrel roll still to go
var _spin_s := 0.4        # seconds a turn takes
var _streaks: Array[MeshInstance3D] = []
var _streak_at := []      # each streak's place round the body: [angle, how far out, where along, how fast]
var _points := PackedVector3Array()   # points on its skin (model space), and how much
var _point_w := PackedFloat32Array()  # each moves with the head: for `reach`


func setup(d: DinoData) -> void:
	data = d
	_pivot = Node3D.new()
	add_child(_pivot)
	var sp: Dictionary = Tune.SPECIES.get(d.species, Tune.SPECIES.blob)
	_model = load("res://models/%s.glb" % Dino.model_name(d)).instantiate()
	_pivot.add_child(_model)
	_model.scale = Vector3.ONE * sp.get("scale", 1.0) * d.size()
	for node in _model.find_children("*", "Node3D", true, false):
		_parts[node.name] = node
		_rest[node.name] = node.transform
	_swing_cfg = Tune.HEAD_SWING.duplicate()
	_swing_cfg.merge(sp.get("swing", {}), true)
	var gear := Gear.dress(_model, d.accessories)
	_gear = gear
	for mi in Look.meshes(_model):
		if mi.name.begins_with("Acc_"):
			continue
		if mi.name.begins_with("Eye") or mi.name == "Frown" or mi.name.begins_with("Squint") or mi.name == "Wobble":
			mi.material_override = Look.eye()
		else:
			mi.material_override = Look.skin()
			_skin.append(mi)
	if _parts.has("Frown"):   # Bramble's little frown (only his)
		_parts["Frown"].visible = d.frown
	for n in ["SquintL", "SquintR", "Wobble"]:   # the >~< face, hidden till it's bonked
		if _parts.has(n):
			_parts[n].visible = false
	if _parts.has("TailHeart"):
		_parts.TailHeart.visible = false
	var main := Color(d.color)
	for mi in _skin:
		Look.param(mi, "main_color", main)
		Look.param(mi, "tummy_color", Color(d.tummy if d.tummy != "" else Tune.DEFAULT_TUMMY))
		Look.param(mi, "accent_color", main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))
		Look.param(mi, "finish", Tune.FINISH_IDS.get(d.finish, 0.0))
	# Body shape (babies lean toward their evolution; stand-in species show theirs).
	var body := _parts.get("Body") as MeshInstance3D
	var shape := d.shape_weights()
	if body and body.mesh:
		for k in shape:
			var i := body.find_blend_shape_by_name(k)
			if i >= 0:
				body.set_blend_shape_value(i, shape[k])
			Gear.set_shape(gear, k, shape[k])
	# Wings: the stage its Fly has reached.
	var stage: String = sp.get("fixed_wings", d.wing_stage()[0])
	for side in ["L", "R"]:
		for st in WING_STAGES:
			var n := "Wing%s_%s" % [side, st]
			if _parts.has(n):
				_parts[n].visible = st == stage
				if st == stage:
					_wings.append(n)
	if not d.dragon.is_empty():   # its dragon parts
		var dragon := Dragon.fit(_model, _parts, [_rest], d)
		_gear.append_array(dragon.keyed)
		for k in shape:
			Gear.set_shape(dragon.keyed, k, shape[k])
		for mi in dragon.skins:
			Look.param(mi, "main_color", main)
			Look.param(mi, "finish", Tune.FINISH_IDS.get(d.finish, 0.0))
			_skin.append(mi)
		if dragon.wings:
			for n in _wings:
				_parts[n].visible = false
			_wings.assign(["WingL_dragon", "WingR_dragon"])
			for n in _wings:
				_rest[n] = _rest[n] * Transform3D(Basis.from_scale(Vector3.ONE * dragon.wing_size), Vector3.ZERO)
	_sweat = _label("💦", 48)
	_sweat.position = Vector3(0.45, 1.6, 0)
	_zzz = _label("💤", 56)
	_zzz.position = Vector3(0, 1.5, 0)
	_puff = _label("💨", 56)
	_puff.position = Vector3(0, 0.6, 0.9)


func _label(text: String, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.visible = false
	add_child(l)
	return l


## A little hop (over a log, at the start).
func hop() -> void:
	if _hop <= 0.0:
		_hop = 1.0


## The tail ball pops into a heart (winning).
func show_heart(on: bool) -> void:
	_heart = 1.0 if on else 0.0


# ---- The bonk (the Colosseum) ----

## A polite nod before the bout.
func bow() -> void:
	_play("bow", [[0.22, 0.5, 0.08], [0.36, 0.5, 0.08], [0.6, 0.0, 0.0]])


## How big it's shown.
func size() -> float:
	return _model.scale.x


## Rears its head back, ready to bonk (and holds it there).
func wind_up() -> void:
	var B := Tune.BONK
	_play("wind", [[0.26, -B.REAR, -B.REAR_LEAN]])


## Swings its head down so the hit lands `hit_at` seconds from now.
func bonk(hit_at: float) -> void:
	var B := Tune.BONK
	var after: float = hit_at + B.STOP + B.HOLD
	_play("bonk", [[maxf(0.01, hit_at - B.STRIKE), -B.REAR * 1.1, -B.REAR_LEAN * 0.5], [hit_at, B.DOWN, B.DOWN_LEAN],
		[after, B.DOWN * 0.9, B.DOWN_LEAN], [after + 0.2, -0.08, 0.0], [after + 0.32, 0.0, 0.0]])


## Knocked back: the head snaps back, off its feet, and lands with a squash.
## hard: 0 to 1 (more for a big bonk or out of the ring).
func knock(hard: float) -> void:
	var B := Tune.BONK
	var h := maxf(B.SOFTEST, hard)
	_act_hard = h
	var air := knock_time(hard)
	_play("knock", [[0.07, -B.SNAP * minf(h, 1.0), -B.SNAP_LEAN * minf(h, 1.1)], [air, -B.SNAP * 0.3, -0.04],
		[air + 0.1, 0.24, 0.05], [air + 0.28, 0.0, 0.0]])
	dazed = air + 0.25


## How long it's off its feet.
static func knock_time(hard: float) -> float:
	return Tune.BONK.AIR * (0.6 + 0.4 * maxf(Tune.BONK.SOFTEST, hard))


func _play(what: String, keys: Array) -> void:
	_act = what
	_act_t = 0.0
	_act_keys = keys
	_act_from = Vector2(_head, _lean)


func _act_tick(delta: float) -> void:
	dazed = maxf(0.0, dazed - delta)
	if _act == "":   # (napping, its head droops)
		_head = move_toward(_head, Tune.BONK.NAP_DROOP if mode == "nap" else 0.0, delta * 1.5)
		return
	_act_t += delta
	var from := _act_from
	var t0 := 0.0
	for k in _act_keys:
		var to := Vector2(k[1], k[2])
		if _act_t < k[0]:
			var u := smoothstep(0.0, 1.0, (_act_t - t0) / (k[0] - t0))
			_head = lerpf(from.x, to.x, u)
			_lean = lerpf(from.y, to.y, u)
			return
		from = to
		t0 = k[0]
	_head = from.x
	_lean = from.y
	if _act != "wind":
		_act = ""


## How far in front of its middle it reaches (m) with its head and body at
## these angles: what keeps two dinos touching without overlapping.
func reach(head := 0.0, lean := 0.0) -> float:
	if _points.is_empty():
		_gather_points()
	var pv := _swing_pivot()
	var turn := Basis(Vector3.RIGHT, head)
	var tip := Basis(Vector3.RIGHT, lean)
	var far := 0.0
	for i in _points.size():
		var p := _points[i]
		if _point_w[i] > 0.0:
			p = p.lerp(turn * (p - pv) + pv, _point_w[i])
		far = maxf(far, (tip * p).z)
	return far * _model.scale.x


func _gather_points() -> void:
	for mi in Look.meshes(_model):
		if not mi.visible or not mi.mesh or mi.name.begins_with("Tail") or mi.name.begins_with("Wing"):
			continue
		var at := mi.transform
		var up := mi.get_parent() as Node3D
		while up and up != _model:
			at = up.transform * at
			up = up.get_parent() as Node3D
		var vs: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, vs.size(), 5):   # (every fifth point is plenty)
			var p := at * vs[i]
			_points.append(p)
			_point_w.append(_head_weight(p))


func _swing_pivot() -> Vector3:   # (model space; Blender's (x, y, z) = (x, -z, y))
	return Vector3(0, _swing_cfg.PIVOT[1], -_swing_cfg.PIVOT[0])


func _head_weight(p: Vector3) -> float:
	var pl: Array = _swing_cfg.PLANE
	return smoothstep(pl[4], pl[5], (-p.z - pl[0]) * pl[2] + (p.y - pl[1]) * pl[3])


## Through a ring: it shoots forward for `secs`, spinning `turns` times
## (never more than two left to go), wings swept back, streaks rushing past.
func rush(secs: float, turns: float, colors := [Color.WHITE, Color("#7fe3ff")]) -> void:
	_rush = maxf(_rush, secs)
	_spin = minf(_spin + turns, 2.0)
	_spin_s = Tune.RACE_SKILL.RUSH.SPIN_S if _spin <= 1.0 else Tune.RACE_SKILL.RUSH.PERFECT_SPIN_S
	if _streaks.is_empty():
		var ball := SphereMesh.new()   # (squashed into a long thin sliver)
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 6
		ball.rings = 4
		for i in int(Tune.RACE_SKILL.RUSH.STREAKS):
			var s := MeshInstance3D.new()
			s.mesh = ball
			s.material_override = StandardMaterial3D.new()
			s.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(s)
			_streaks.append(s)
			_streak_at.append([TAU * i / float(Tune.RACE_SKILL.RUSH.STREAKS) + randf_range(-0.2, 0.2), randf_range(0.8, 1.25), randf(), randf_range(1.6, 2.6)])
	for i in _streaks.size():
		_streaks[i].material_override.albedo_color = colors[i % colors.size()]


## Over the finish line: it just rounds off the turn it's in.
func end_rush() -> void:
	_rush = 0.0
	_spin = minf(_spin, fmod(_spin, 1.0))


func _rush_tick(delta: float) -> void:
	var R: Dictionary = Tune.RACE_SKILL.RUSH
	_rush = maxf(0.0, _rush - delta)
	_rush_k = move_toward(_rush_k, 1.0 if _rush > 0.0 and mode == "fly" else 0.0, delta / (0.12 if _rush > 0.0 else 0.25))
	_spin = maxf(0.0, _spin - delta / _spin_s)
	for i in _streaks.size():
		var s := _streaks[i]
		s.visible = _rush_k > 0.02
		if s.visible:
			var q: Array = _streak_at[i]
			q[2] = fmod(q[2] + delta * q[3], 1.0)
			var size: float = _model.scale.x
			var long := sin(q[2] * PI)   # (each one stretches out as it goes by, and thins away)
			s.position = Vector3(cos(q[0]) * q[1] * size, 0.75 * size + sin(q[0]) * q[1] * 0.85 * size, lerpf(1.6, -2.6, q[2]) * size)
			s.scale = Vector3(0.075, 0.075, 1.9 * long + 0.05) * size * Vector3(_rush_k, _rush_k, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_rush_tick(delta)
	_hop = maxf(0.0, _hop - delta * 2.4)
	lunge = maxf(0.0, lunge - delta * 3.0)
	trip = maxf(0.0, trip - delta * 1.5)
	_blink = maxf(0.0, _blink - delta)
	if _t > _next_blink:
		_blink = 0.13
		_next_blink = _t + randf_range(2.0, 5.0)
	var moving := mode in ["run", "swim", "fly", "push", "climb"]
	var legs_go := speed * (0.6 if winded else 1.0)
	_stride += delta * (9.0 if mode == "run" else 6.0) * legs_go * (1.25 if boosting else 1.0)
	var swing := sin(_stride) * (0.75 if moving else 0.0)

	var lift := 0.0
	var pitch := 0.0
	var roll := 0.0
	var bob := absf(sin(_stride)) * 0.08 if mode in ["run", "push"] else 0.0
	match mode:
		"swim":
			lift = -0.42 + sin(_t * 3.0) * 0.04
			pitch = -0.08
			swing *= 0.8
			roll = sin(_t * 2.6) * 0.05
		"fly":
			lift = sin(_t * 2.2) * 0.12
			pitch = 0.12 + Tune.RACE_SKILL.RUSH.DIVE * _rush_k
		"push":
			pitch = 0.18 + lunge * 0.25
		"climb":
			pitch = -1.35   # nose up the wall
		"cheer":
			lift = absf(sin(_t * 5.0)) * 0.35
		"nap":   # curled low, breathing slowly
			lift = -0.18 + sin(_t * 1.6) * 0.02
			pitch = 0.22
	if boosting and mode in ["run", "swim", "push"]:
		pitch += 0.14
	lift += sin(_hop * PI) * 0.7
	if teeter:   # arms-out wobble on the edge
		roll += sin(_t * 9.0) * 0.18
		pitch -= 0.15 + sin(_t * 4.5) * 0.08
	var splay := 0.0
	var squash := 0.0
	_act_tick(delta)
	if _act != "" or _lean != 0.0:
		pitch += _lean
		lift += absf(sin(_lean)) * 0.45 * _model.scale.x   # (leaning, its low feet stay on the ground)
	if _act == "knock":
		var air := knock_time(_act_hard)
		var u := _act_t / air
		if u < 1.0:
			lift += Tune.BONK.HEIGHT * _act_hard * 4.0 * u * (1.0 - u)
			splay = sin(minf(u * 1.5, 1.0) * PI * 0.5) * 0.55
		else:
			squash = Tune.BONK.SQUASH * minf(_act_hard, 1.0) * maxf(0.0, sin(minf((_act_t - air) / 0.2, 1.0) * PI))
	if trip > 0.0:   # a stumble: nose down, a wobble
		pitch += sin(trip * PI) * 0.45
		roll += sin(trip * 18.0) * 0.12 * trip
	_pivot.position = Vector3(0, lift + bob, lunge * 0.3)
	_pivot.rotation = Vector3(pitch, 0, roll)
	_pivot.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
	if _rush_k > 0.0:   # stretched out, slim and fast
		var st: float = Tune.RACE_SKILL.RUSH.STRETCH * _rush_k
		_pivot.scale *= Vector3(1.0 - st * 0.4, 1.0 - st * 0.4, 1.0 + st)
	if _spin > 0.0:   # a barrel roll round its middle (not its feet), easing out of the last turn
		var turn := TAU * (_spin if _spin > 1.0 else _spin * _spin * (3.0 - 2.0 * _spin))
		var mid := Vector3(0, 0.75 * _model.scale.x, 0)
		var roll_by := Basis(Vector3.BACK, turn)
		_pivot.basis = roll_by * _pivot.basis
		_pivot.position = roll_by * (_pivot.position - mid) + mid
	_show_head()

	# Legs: running strides; tucked back in flight; paddling in water.
	for leg in LEGS:
		var front: bool = leg.begins_with("LegF")
		var a: float = swing if (leg == "LegFL" or leg == "LegBR") else -swing
		if mode == "fly":
			a = (0.9 if not front else 0.5) + 0.35 * _rush_k
		elif mode == "stand" or mode == "cheer":
			a = 0.0
		elif mode == "nap":
			a = 0.9 if front else -0.7   # legs tucked
		if splay > 0.0:   # knocked off its feet: legs flung forward
			a = -splay if front else -splay * 0.6
		_set_part(leg, Basis(Vector3.RIGHT, a))
	# Wings: flapping hard in flight, a flutter when boosting, resting otherwise.
	var flap := 0.0
	if mode == "fly":
		flap = sin(_t * (26.0 if boosting else 18.0) * (0.7 if winded else 1.0)) * 0.9
	elif mode == "cheer" or boosting:
		flap = sin(_t * 20.0) * 0.5
	else:
		flap = sin(_t * 2.0) * 0.05
	for w in _wings:
		var side := 1.0 if w.begins_with("WingR") else -1.0
		# (flying fast: swept back and held there, just trembling)
		_set_part(w, Basis(Vector3.UP, side * Tune.RACE_SKILL.RUSH.SWEEP * _rush_k) * Basis(Vector3.BACK, side * lerpf(flap, 0.12 + sin(_t * 40.0) * 0.06, _rush_k)))
	# Tail wags; the ball turns into a heart for a winner.
	if _parts.has("Tail"):
		var wag := sin(_t * (14.0 if mode == "cheer" else 5.0)) * (0.5 if mode == "cheer" else 0.15)
		_set_part("Tail", Basis(Vector3.UP, wag))
	if _parts.has("TailHeart") and _parts.has("TailBall"):
		_parts.TailHeart.visible = _heart > 0.0
		_parts.TailBall.visible = _heart <= 0.0
		if _heart > 0.0:
			var k := 1.0 + 0.1 * maxf(0.0, sin(_t * TAU * 2.4))
			_parts.TailHeart.transform = Transform3D(_rest.TailHeart.basis.scaled(Vector3.ONE * k), _rest.TailHeart.origin)
	var closed := _blink > 0.0 or mode == "cheer" or mode == "nap" or (boosting and mode != "fly")
	var ouch := dazed > 0.0 and _parts.has("SquintL")
	for e in ["EyeL", "EyeR"]:
		_set_part(e, Basis.from_scale(Vector3(1, 0.15 if closed else 1.0, 1)))
		if _parts.has(e):
			_parts[e].visible = not ouch
	for e in ["SquintL", "SquintR", "Wobble"]:
		if _parts.has(e):
			_parts[e].visible = ouch
			if ouch:
				_set_part(e, Basis())
	var glow := 0.25 + 0.15 * sin(_t * 18.0) if boosting else 0.0
	for mi in _skin:
		Look.param(mi, "flash", glow)
	_zzz.visible = mode == "nap"
	if _zzz.visible:
		_zzz.position.y = 1.3 + fmod(_t * 0.5, 1.0) * 0.4
	_sweat.visible = winded
	if winded:
		_sweat.position.y = 1.6 + fmod(_t, 0.8) * 0.3
	_puff.visible = boosting and mode in ["run", "push"] and fmod(_t, 0.3) < 0.15


func _set_part(n: String, rot: Basis) -> void:
	if _parts.has(n):
		var r: Transform3D = _rest[n]
		var t := Transform3D(r.basis * rot, r.origin)
		if _head != 0.0 and not n.begins_with("Leg") and n != "Tail":
			t = _with_head(t)
		_parts[n].transform = t


## The head's angle, on the body and what it's wearing (their swing shapes:
## make_models.py's SWING), and on the horns and face.
var _head_shown := 0.0

func _show_head() -> void:
	if _head == _head_shown:
		return
	_head_shown = _head
	var a: float = sin(_head) / _swing_cfg.A
	var b: float = (1.0 - cos(_head)) / _swing_cfg.B
	var body := _parts.get("Body") as MeshInstance3D
	if body and body.mesh:
		for k in [["swing_a", a], ["swing_b", b]]:
			var i := body.find_blend_shape_by_name(k[0])
			if i >= 0:
				body.set_blend_shape_value(i, k[1])
	Gear.set_shape(_gear, "swing_a", a)
	Gear.set_shape(_gear, "swing_b", b)
	for h in ["HornL", "HornR", "HornNose", "Frown"]:
		if _parts.has(h):
			_set_part(h, Basis())
	if _head == 0.0:   # (back at rest: the face too, even if it isn't redrawn)
		for e in ["SquintL", "SquintR", "Wobble"]:
			if _parts.has(e):
				_set_part(e, Basis())


## Where a part fixed to the head goes as the head turns.
func _with_head(t: Transform3D) -> Transform3D:
	var w := _head_weight(t.origin)
	if w <= 0.0:
		return t
	var pv := _swing_pivot()
	var turn := Basis(Vector3.RIGHT, _head)
	var p := t.origin.lerp(turn * (t.origin - pv) + pv, w)
	return Transform3D(Basis(Vector3.RIGHT, _head * w) * t.basis, p)
