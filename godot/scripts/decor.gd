class_name Decor
extends Node3D
## A decoration placed in the garden (a pine, flowers, a rock, a lantern, a
## fence, a cozy nest...). Bought in the garden shop; hold it to pick it up
## and move it. Fruit trees and bushes are Plants instead (they grow fruit).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var entry: Dictionary     # its saved decor entry: {"id", "x", "z", "rot"}
var info: Dictionary      # its line in Tune.DECOR
var user: Node3D          # the dino napping in it (nests)
var _model: Node3D
var _lifted := false
var _wiggle := 0.0
var _light: OmniLight3D   # lanterns only
var _themed := false      # wearing its garden's version (<id>_<garden>.glb)
var _rails: Array[Node3D] = []   # fences: the half rails toward E, N, W, S
# Toys (Tune.TOYS)
var running := false      # treadmill: a dino's on it (the belt moves)
var pace := 1.0           # treadmill: how fast (racing someone on the next one: faster)
var _beat_seen := -1      # boombox: the last beat it bounced to
var _base_scale := Vector3.ONE
var _vel := Vector3.ZERO  # ball: rolling
var _up := 0.0            # ball: how high it's bounced
var _up_v := 0.0
var _spin: Node3D         # ball: the part that rolls
var _belt: Node3D         # treadmill: the stripes that slide
var _belt_x := 0.0
var _mat: Node3D          # trampoline: dips when bounced on
var _dip := 0.0
var _cloud: Node3D        # ...and its cloud, which puffs out as the mat dips
var _orbit: Node3D        # little stars drifting round it
var _halo: MeshInstance3D
var _night := 0.0
var _flick := randf() * 10.0
# Parts that move on the things in pastimes.gd (decor_models.py names them)
var flat_goal := 0.0      # sandcastle: 1 squashed flat, 0 standing
var lean := 0.0           # sled: tipping into a turn
var _flat := 0.0
var _flat_s := 0.0
var _castle: Array = []   # [part, its height off the ground]
var _flag: Node3D
var _snow_head: Node3D
var _head_at := Vector3.ZERO
var _head_y := 0.0
var _head_v := 0.0
var _head_turn := 0.0
var _arms: Array = []
var _wave := 0.0
var _stand: Node3D


## Whether dinos do something with it (toys, nests, music). Only those are
## drawn with an ink line, like the dinos themselves; what's just there to look
## at (pines, rocks, lanterns, grass) has none, so the eye finds what matters.
static func used(i: Dictionary) -> bool:
	return i.has("toy") or i.has("use") or i.has("plant") or i.get("music", false)


func setup(e: Dictionary) -> void:
	entry = e
	info = Tune.DECOR[e.id]
	name = "Decor_" + String(e.id)
	position = Vector3(float(e.x), 0, float(e.z))
	rotation.y = float(e.get("rot", 0.0))
	# Lanterns, fences and nests have a version for each garden (make_models.py
	# build_themed_decor); the Orchard keeps the plain one.
	if info.has("model"):            # drawn with another thing's model
		_model = load("res://models/%s.glb" % _kind().model).instantiate()
	elif info.get("scenery", false):   # a piece of a garden's own scenery
		_model = scenery_piece(String(e.get("piece", "")))
	else:
		var themed := "res://models/%s_%s.glb" % [e.id, Game.garden_id]
		_themed = ResourceLoader.exists(themed)
		_model = load(themed if _themed else "res://models/%s.glb" % e.id).instantiate()
	_model.scale = Vector3.ONE * float(info.get("scale", 1.0)) * fit()   # (Tune.DECOR "scale")
	_base_scale = _model.scale
	add_child(_model)
	if is_fence():
		position = snap(position)
		rotation.y = 0.0   # (its "rot" only says which way a lone piece runs)
		_make_rails()
	Look.dress(_model, float(info.get("line", 2.5)) if used(info) else 0.0, info.get("smooth_line", false))
	if info.has("line_push"):   # (Tune.DECOR "line_push": a line round the outside only)
		for mi in Look.meshes(_model):
			if mi.name == "InkLine":
				mi.material_override = Look.outline_behind(float(info.get("line", 2.5)), info.line_push)
	if not info.has("garden") and not _themed and not info.get("no_snow", false):   # (a garden's own things are made for it already)
		Look.garden_dress(_model)
	if info.has("snow"):   # (powdered with snow in any garden)
		Look.snow(_model, info.snow)
	if info.get("scenery", false):
		for mi in Look.meshes(_model):   # (like the land: no sun shadows, they'd fall out of sight)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not e.id in ["flowers", "nest"] and not info.get("tiny", false):
		add_child(Look.contact_shadow(radius() * Tune.SHADOW.DECOR))
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(0.45, radius() * 0.8)
	cyl.height = (1.2 if e.id in ["flowers", "nest", "rock", "fence"] or info.get("low", false) else 2.8) * maxf(1.0, float(info.get("scale", 1.0)) * 0.5) * fit()
	if info.get("tiny", false):   # (small, so tapping the grass round it still taps the grass)
		cyl.radius = maxf(0.25, radius() * 0.6)
		cyl.height = 0.5
	shape.shape = cyl
	shape.position.y = cyl.height * 0.5
	body.add_child(shape)
	add_child(body)
	if e.id == "lantern":
		_add_glow()
	_spin = _model.find_child("Ball", true, false)
	_belt = _model.find_child("Neon_Belt", true, false)
	_mat = _model.find_child("Mat", true, false)
	_cloud = _model.find_child("Frame", true, false) if _mat and info.get("cloud", false) else null
	_orbit = _model.find_child("Glow_Orbit", true, false)
	_stand = _model.find_child("Stand*", true, false)
	match toy():
		"castle":
			for n in ["Castle", "Plain_CastleBits"]:
				var c: Node3D = _model.find_child(n, true, false)
				if c:
					_castle.append(c)
			_flag = _model.find_child("Flag", true, false)
			if _flag:
				_flag.set_meta("at", _flag.position)
		"snowman":
			_snow_head = _model.find_child("SnowHead", true, false)
			if _snow_head:
				_head_at = _snow_head.position
			_arms = [_model.find_child("ArmL", true, false), _model.find_child("ArmR", true, false)].filter(func(a): return a != null)


## What it's drawn with.
func model() -> Node3D:
	return _model


func toy() -> String:
	return info.get("toy", "")


## Whoever's on it, by name.
func who() -> String:
	return user.data.name if user is Dino else "Sheepy girl"


## Where a dino's feet go when it gets up on this, in the garden (its middle if it has no spot of its own).
func stand() -> Vector3:
	return _stand.global_position if _stand else global_position


## Sandcastle: patted, it squeezes down a little and springs back.
func pat() -> void:
	_dip = 1.0


## Snowman: his head flies up, turns over, and lands back on.
func pop_head() -> void:
	_head_v = 6.6
	_head_y = 0.01
	_wave = 1.0


func wave() -> void:
	_wave = 1.0


## Sled: back where it stands.
func go_home() -> void:
	position = Vector3(float(entry.x), 0, float(entry.z))
	rotation.y = float(entry.get("rot", 0.0))


func _move_parts(delta: float) -> void:
	_flick += delta
	if not _castle.is_empty():
		if flat_goal > 0.0 and (user == null or not is_instance_valid(user)):   # (left like that: it doesn't stay a heap)
			_flat_s += delta
			if _flat_s > float(Tune.PASTIMES.castle.MENDS_S):
				flat_goal = 0.0
		else:
			_flat_s = 0.0
		_flat = lerpf(_flat, flat_goal, minf(1.0, delta * (18.0 if flat_goal > _flat else 6.0)))
		_dip = maxf(0.0, _dip - delta * 4.0)
		var h := 1.0 - 0.78 * _flat - 0.05 * sin(_dip * PI)
		for c in _castle:
			c.scale = Vector3(1.0 + 0.24 * _flat, h, 1.0 + 0.24 * _flat)
		if _flag:
			var at: Vector3 = _flag.get_meta("at")
			_flag.position = Vector3(at.x, 0.1 + (at.y - 0.1) * h, at.z)
			_flag.rotation = Vector3(0, sin(_flick * 1.7) * 0.35, -1.0 * _flat + sin(_flick * 5.0) * 0.03)
	if _snow_head:
		if _head_y > 0.0 or _head_v > 0.0:
			_head_y += _head_v * delta
			_head_v -= 14.0 * delta
			_head_turn = minf(TAU, _head_turn + delta * TAU / 0.9)
			if _head_y <= 0.0:
				_head_y = 0.0
				_head_v = 0.0
				_head_turn = 0.0
				_dip = 1.0
		_dip = maxf(0.0, _dip - delta * 4.0)
		# (turning over round its middle, not its neck)
		var spin := Basis(Vector3.RIGHT, -_head_turn)
		var mid := Vector3(0, 0.36, 0)
		_snow_head.transform = Transform3D(spin.scaled(Vector3(1.0, 1.0 - 0.14 * sin(_dip * PI), 1.0)), _head_at + Vector3(0, _head_y / maxf(0.1, scale.x), 0) + mid - spin * mid)
		_wave = maxf(0.0, _wave - delta * 0.6)
		for i in _arms.size():
			_arms[i].rotation.z = (sin(_wave * 22.0) * 0.4 * _wave) * (1.0 if i == 0 else -1.0)
	if toy() == "sled":
		_model.rotation.z = lerpf(_model.rotation.z, lean, minf(1.0, delta * 6.0)) if _wiggle <= 0.0 else _model.rotation.z
		if not _lifted and entry.has("x") and (user == null or not is_instance_valid(user)):   # (left halfway: it slides home)
			lean = 0.0
			var home := Vector3(float(entry.x), 0, float(entry.z))
			if position.distance_to(home) > 0.02:
				position = position.move_toward(home, delta * 3.0)
				rotation.y = lerp_angle(rotation.y, float(entry.get("rot", 0.0)), minf(1.0, delta * 4.0))


## Ball: sent rolling (and popped up a little).
func kick(v: Vector3, up := 0.0) -> void:
	v.y = 0.0
	taken()
	_vel = v
	if up > 0.0 and _up <= 0.01:
		_up_v = up
	Sfx.play("hop")


## A dino has it now: it goes where the dino's mouth (or hands) go.
func grab(by: Dino) -> void:
	user = by
	stop()


func let_go(v: Vector3, up: float) -> void:
	user = null
	_vel = v * Vector3(1, 0, 1)
	_up_v = up


## Out of whoever's mouth it was in (you've taken or kicked it).
func taken() -> void:
	var by = user
	user = null
	if by is Dino and is_instance_valid(by):
		by._stop_walk()


func stop() -> void:
	_vel = Vector3.ZERO
	_up_v = 0.0


func velocity() -> Vector3:
	return _vel


func speed() -> float:
	return _vel.length()


## Trampoline: the mat dips as a dino lands.
func squash() -> void:
	_dip = 1.0


func _roll(delta: float) -> void:
	var B: Dictionary = Tune.TOYS.BALL
	if user and is_instance_valid(user):   # (being carried)
		var at: Vector3 = user.ball_point(float(B.RADIUS) * fit())
		move_to(at)
		_up = maxf(0.0, at.y - float(B.RADIUS) * fit())
		if _spin:
			_spin.position.y = float(B.RADIUS) + _up / fit()   # (in its own, scaled, units)
		return
	if _up > 0.0 or _up_v != 0.0:
		_up += _up_v * delta
		_up_v -= 14.0 * delta
		if _up <= 0.0:
			_up = 0.0
			_up_v = -_up_v * 0.45 if absf(_up_v) > 1.5 else 0.0
	if _vel.length() < 0.05:
		_vel = Vector3.ZERO
	else:
		var next := position + _vel * delta
		if not _free_spot(next):   # bounce off: try turning back just across, or just along
			var flip_x := Vector3(-_vel.x, 0, _vel.z)
			var flip_z := Vector3(_vel.x, 0, -_vel.z)
			if _free_spot(position + flip_x * delta):
				_vel = flip_x
			elif _free_spot(position + flip_z * delta):
				_vel = flip_z
			else:
				_vel = -_vel
			_vel *= B.BOUNCE
		else:
			var axis := Vector3.UP.cross(_vel.normalized())
			if _spin:
				_spin.rotate(axis.normalized(), _vel.length() * delta / (float(B.RADIUS) * fit()))
			move_to(next)
		_vel *= exp(-float(B.FRICTION) * delta)
	if _spin:
		_spin.position.y = float(B.RADIUS) + _up / fit()   # (in its own, scaled, units)


func _free_spot(p: Vector3) -> bool:
	if not GardenMap.on_ground(p, 0.4) or GardenMap.in_water(p, 0.25) or GardenMap.on_bridge(p, 0.4):
		return false
	for it in get_parent().items():
		if it == self or Tune.DECOR[it.entry.id].get("walk_over", false):
			continue
		if Vector2(p.x - it.position.x, p.z - it.position.z).length() < it.radius() + 0.3:
			return false
	return true


func is_fence() -> bool:
	return entry.id == "fence"


## A fence piece sits in the middle of a grid cell (Tune.FENCE.CELL).
static func snap(p: Vector3) -> Vector3:
	var c: float = Tune.FENCE.CELL
	return Vector3(roundf(p.x / c) * c, 0.0, roundf(p.z / c) * c)


func cell() -> Vector2i:
	var c: float = Tune.FENCE.CELL
	return Vector2i(roundi(position.x / c), roundi(position.z / c))


const _DIRS := [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1)]   # E, N, W, S


func _make_rails() -> void:
	var rail: Node3D = _model.find_child("Rails", true, false)
	if rail == null:
		return
	_rails = [rail]
	for i in range(1, 4):
		var c: Node3D = rail.duplicate()
		rail.get_parent().add_child(c)
		c.rotation.y = i * PI * 0.5
		_rails.append(c)


## Shows the rails toward neighboring fence pieces (`cells`: every fence's
## cell). A piece on its own runs the way it was turned.
func join(cells: Dictionary) -> void:
	if _rails.size() < 4:
		return
	var me := cell()
	var on := []
	var any := false
	for d in _DIRS:
		var n: bool = cells.has(me + d)
		on.append(n)
		any = any or n
	if not any:
		var r := float(entry.get("rot", 0.0))
		var along_x := absf(cos(r)) >= absf(sin(r))
		on = [along_x, not along_x, along_x, not along_x]
	for i in 4:
		_rails[i].visible = on[i]


## The lantern's warm light and soft halo.
func _add_glow() -> void:
	var L: Dictionary = Tune.LANTERN.duplicate()
	if _themed:   # its garden's light: a torch, a brazier, a neon orb...
		L.merge(L.THEMES.get(Game.garden_id, {}), true)
	_light = OmniLight3D.new()
	_light.light_color = L.COLOR
	_light.light_energy = Look.light(L.ENERGY)
	_light.omni_range = L.RANGE
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = false
	_light.position = L.AT
	# The light sits inside the paper: it mustn't light the paper itself
	# (that bleached it to the halo's color, so it looked hollow).
	for mi in Look.meshes(_model):
		mi.layers = 1 << 9   # (none of it: the wood and marble round it bleached too)
	_light.light_cull_mask = ~(1 << 9)
	_model.add_child(_light)
	_halo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * L.HALO * 2.0
	_halo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true   # (grows with the lantern, and flickers)
	m.no_depth_test = false
	m.albedo_texture = _halo_texture()
	m.albedo_color = L.COLOR
	_halo.material_override = m
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.position = L.AT
	_halo.set_meta("no_glow", true)
	_model.add_child(_halo)


static var _halo_tex: Texture2D
static func _halo_texture() -> Texture2D:
	if _halo_tex == null:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.8))
		grad.set_color(1, Color(1, 1, 1, 0.0))
		grad.add_point(0.35, Color(1, 1, 1, 0.35))
		g.gradient = grad
		_halo_tex = g
	return _halo_tex


func radius() -> float:
	return _made_radius() * fit()


## Things made for dinos are as big as suits them (Tune.FITS).
func fit() -> float:
	return Tune.FITS.NEST if String(entry.id).begins_with("nest") else float(Tune.FITS.TOYS.get(toy(), 1.0))


func _made_radius() -> float:
	if info.has("model"):
		return float(_kind().radius)
	return float(entry.get("r", info.radius))


## Its line in Tune.DECOR, or the "little" one in it if this is one of those pieces.
func _kind() -> Dictionary:
	var small: Dictionary = info.get("little", {})
	return small if String(entry.get("piece", "")).get_slice("/", 1) in small.get("pieces", []) else info


## The garden's scenery, one copy each (kept out of the tree).
static var _scenery := {}

## Lets go of the kept scenery (the garden is closing).
static func clear_scenery() -> void:
	for gid in _scenery:
		_scenery[gid].free()
	_scenery.clear()


## A copy of one scenery piece ("<garden>/<name>") at the middle of its node.
static func scenery_piece(piece: String) -> Node3D:
	var gid := piece.get_slice("/", 0)
	if not _scenery.has(gid):
		var path := "res://models/scenery_%s.glb" % gid
		_scenery[gid] = load(path).instantiate() if ResourceLoader.exists(path) else Node3D.new()
	var src: Node3D = _scenery[gid].find_child(piece.get_slice("/", 1), true, false)
	if src == null:   # (the garden was rebuilt without it)
		return Node3D.new()
	var copy: Node3D = src.duplicate()
	copy.position = Vector3.ZERO
	return copy


func set_lifted(on: bool) -> void:
	_lifted = on
	if not on:
		_model.position.y = 0.0


func move_to(p: Vector3) -> void:
	if is_fence():
		p = snap(p)
	position = Vector3(p.x, 0, p.z)
	entry.x = snappedf(p.x, 0.01)
	entry.z = snappedf(p.z, 0.01)


## The boombox bounces to the beat, and music notes float up off it and
## drift away (Tune.BOOMBOX).
func _groove() -> void:
	var B: Dictionary = Tune.BOOMBOX
	var beat: float = Music.beat
	var on := pow(1.0 - fmod(beat, 1.0), 3.0)
	_model.scale = _base_scale * Vector3(1.0 - B.SQUASH * on, 1.0 + B.STRETCH * on, 1.0 - B.SQUASH * on)
	_model.rotation.z = sin(beat * PI) * B.ROCK
	if int(beat) != _beat_seen:
		_beat_seen = int(beat)
		var every: int = 1 if float(Music.BPM.get(Music.current, 100.0)) < 90.0 else 2
		if _beat_seen % every == 0 and Game.music_on and not Game.muted and not _lifted:
			_note()


func _note() -> void:
	var B: Dictionary = Tune.BOOMBOX
	var l := Label3D.new()
	l.text = B.NOTES.pick_random()
	l.modulate = B.COLORS.pick_random()
	l.outline_modulate = Color(0.12, 0.08, 0.25)
	l.outline_size = 8
	l.font_size = 64
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(l)
	var start := global_position + Vector3(randf_range(-0.4, 0.4), float(B.FROM), randf_range(-0.2, 0.2))
	var drift := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-0.4, 0.4)) * float(B.DRIFT)
	var phase := randf() * TAU
	var c: Color = l.modulate
	var tw := l.create_tween()
	tw.tween_method(func(t: float):
		l.global_position = start + drift * t + Vector3(sin(t * 6.0 + phase) * 0.22, t * float(B.RISE), 0)
		l.modulate = Color(c, (1.0 - t * t) * minf(1.0, t * 6.0))
		l.scale = Vector3.ONE * lerpf(0.7, 1.25, t), 0.0, 1.0, float(B.LIFE))
	tw.tween_callback(l.queue_free)


## A tap: a little wiggle.
func wiggle() -> void:
	_wiggle = 1.0


func _process(delta: float) -> void:
	if _spin and not _lifted:
		_roll(delta)
	if _belt and running:   # the belt slides back under the runner
		_belt_x = fmod(_belt_x + delta * float(Tune.TOYS.TREADMILL.SPEED) * 0.6 * pace, float(Tune.TOYS.TREADMILL.STRIPES))
		_belt.position.x = -_belt_x
	if _mat and _dip > 0.0:
		_dip = maxf(0.0, _dip - delta * 4.0)
		var down := sin(_dip * PI)
		_mat.position.y = -0.12 * down
		if _cloud:
			_cloud.scale = Vector3(1.0 + 0.05 * down, 1.0 - 0.12 * down, 1.0 + 0.05 * down)
	if _orbit:   # (they drift faster while someone's bouncing)
		_flick += delta
		_orbit.rotate_y(delta * (0.9 if user else 0.25))
		_orbit.position.y = 0.05 * sin(_flick * 1.3)
	if toy() in ["castle", "snowman", "sled"]:
		_move_parts(delta)
	if _light:   # a gentle candle flicker
		_flick += delta
		var f: float = 1.0 + Tune.LANTERN.FLICKER * (sin(_flick * 7.0) * 0.5 + sin(_flick * 13.3 + 1.0) * 0.3 + sin(_flick * 2.1) * 0.2)
		var night: float = 1.0 + Tune.DAY.LANTERN_BOOST * Daylight.lantern   # brighter after dark
		_light.light_energy = Look.light(Tune.LANTERN.ENERGY * f * night)
		_halo.scale = Vector3.ONE * (0.95 + 0.05 * f) * (1.0 + 0.25 * Daylight.lantern)
		var cam := get_viewport().get_camera_3d()   # (behind the lantern, whichever side you look from, so it never veils it)
		if cam:
			_halo.global_position = _light.global_position + (_light.global_position - cam.global_position).normalized() * 0.6
		if absf(Daylight.lantern - _night) > 0.03:   # its own light leaves it alone, so after dark it shines a little itself
			_night = Daylight.lantern
			for mi in Look.meshes(_model):
				var n := String(mi.name)
				if mi != _halo and not n.begins_with("Neon"):
					Look.param(mi, "emit", lerpf(0.55, 1.0, _night) if n.begins_with("Glow") else 0.5 * _night)
	if info.get("music", false):
		_groove()
	if _lifted:
		_model.position.y = 0.4 + sin(Time.get_ticks_msec() / 120.0) * 0.06
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 2.0)
		_model.rotation.z = sin(_wiggle * 30.0) * 0.06 * _wiggle
