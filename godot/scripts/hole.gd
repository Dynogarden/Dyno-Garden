class_name Hole
extends Node3D
## The small hole in every garden. A dino dropped on it falls in, and that's
## the last you hear of it: the hole groans, and it's bigger. The game never
## says a word about any of it (the owner's joke: no commentary at all until
## the "Psst!"). Peeking shows only the dark, and noises. After the third one something down there starts rustling, and a peek finds the
## lights on and everyone fine, in a comically big cardboard box (HolePeek).
## That's Dino Storage: from then on it's in the menu, and a tap on any hole
## opens it. All the holes lead to the same place. (Game.pit, Game.hole.)
## Test: --hole=N (N dinos down it already).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const R := 0.72
const RIMS := {   # each garden's: wall, rim lumps (two colors), glow
	"orchard": [Color("#7a5238"), Color("#a9784f"), Color("#8f6240")], "beach": [Color("#b98f58"), Color("#ecd39a"), Color("#dcbd7e")],
	"frost": [Color("#6f8bb0"), Color("#f4f9ff"), Color("#d5e4f5")], "hero": [Color("#8f8a80"), Color("#f3efe4"), Color("#dcd6c6")],
	"neon": [Color("#4a2f8a"), Color("#6a4fc0"), Color("#ff5fc8")],
}
var garden: Node
var _dark: ShaderMaterial
var _rim: Node3D
var _call: Label3D            # "psst": come and look
var _t := 0.0
var _falling := false
var _grow: Node3D             # the pit and its rim, which stretch
var _k := 1.0                 # how big it is now…
var _groan := 0.0             # …and the seconds left of it groaning bigger
var _tap_shape: CylinderShape3D
var wide := 0.0               # held open this wide (times R) while the bronto's up (lift.gd), or 0
var _clear_r := -1.0          # how far out it was last cleared
var _aside := {}              # things out of its way: node -> [where it belongs, how far it's been moved]


## Somewhere free near this garden's spot, the same every time (saved).
static func place(g: Node) -> Vector3:
	var gid := Game.garden_id
	var saved: Dictionary = Game.hole.get("at", {})
	if saved.has(gid):
		var was := Vector3(float(saved[gid][0]), 0, float(saved[gid][1]))
		if _free(gid, was, 0.0):
			return was
	var want: Vector2 = Tune.HOLE.SPOTS[gid]
	var from := Vector3(want.x, 0, want.y)
	var best := from
	var best_d := INF
	for i in 60:
		for k in 60:
			var p := Vector3(-15.0 + k * 0.5, 0, -13.0 + i * 0.5)
			var d := p.distance_to(from)
			if d < best_d and _free(gid, p, 0.3):
				best = p
				best_d = d
	saved[gid] = [best.x, best.z]
	Game.hole["at"] = saved
	return best


static func _free(gid: String, p: Vector3, room: float) -> bool:
	if not GardenMap.on_lawn(p) or not GardenMap.on_ground(p, 1.2) or GardenMap.in_water(p, 1.2) or GardenMap.on_bridge(p, 1.0) or Practice.ground(gid, p, 0.9):
		return false
	for o in Game.decor:
		if Tune.DECOR.has(o.id) and Vector2(p.x - float(o.x), p.z - float(o.z)).length() < float(Tune.DECOR[o.id].get("radius", 0.5)) + R + room:
			return false
	for s in GardenMap.L.get("scenery", []):
		if not s[0] in Game.scenery_taken() and Vector2(p.x - float(s[2]), p.z - float(s[3])).length() < float(s[4]) * 0.8 + R:
			return false
	return true


func setup(g: Node) -> void:
	garden = g
	position = place(g)
	var look: Array = RIMS[Game.garden_id]
	var disc := MeshInstance3D.new()
	disc.mesh = _disc()
	_dark = ShaderMaterial.new()
	_dark.shader = load("res://shaders/hole.gdshader")
	_dark.set_shader_parameter("radius", R)
	_dark.set_shader_parameter("wall", look[0])
	disc.material_override = _dark
	_grow = Node3D.new()
	add_child(_grow)
	_k = _size()
	disc.position.y = 0.045
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grow.add_child(disc)
	# The rim: a ring of soft lumps, no two alike.
	_rim = Node3D.new()
	_grow.add_child(_rim)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(Game.garden_id)
	var n := 15
	for i in n:
		var a := TAU * (i + rnd.randf_range(-0.18, 0.18)) / n
		var s := SphereMesh.new()
		var r := rnd.randf_range(0.15, 0.21)
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 16
		s.rings = 8
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.material_override = Look.flat(look[1] if i % 3 else look[2], 2.4)
		if Game.garden_id == "neon" and i % 3 == 0:
			Look.param(mi, "emit", 0.7)
		mi.position = Vector3(cos(a), 0, sin(a)) * (R + 0.05) + Vector3.UP * 0.02
		mi.rotation.y = -a
		mi.scale = Vector3(0.85, 0.62, 1.25)
		_rim.add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	body.set_meta("hole", true)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R + 0.2
	cyl.height = 0.3
	_tap_shape = cyl
	shape.shape = cyl
	shape.position.y = 0.12
	body.add_child(shape)
	add_child(body)
	_call = Label3D.new()
	_call.font = Ui.title_font()
	_call.text = "Psst!"
	_call.font_size = 72
	_call.pixel_size = 0.006
	_call.outline_size = 26
	_call.outline_modulate = Ui.INK
	_call.modulate = Ui.hot(Ui.LEMON)
	_call.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_call.no_depth_test = true
	add_child(_call)


func _disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		for v in [Vector3.ZERO, Vector3(cos(TAU * i / 40.0), 0, sin(TAU * i / 40.0)) * R, Vector3(cos(TAU * (i + 1) / 40.0), 0, sin(TAU * (i + 1) / 40.0)) * R]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()


## The middle of the dark disc.
func opening() -> Vector3:
	return global_position + Vector3(0, 0.045 * _grow.scale.y, 0)


## Nothing grows over it, at any size: the grass stops at its rim, little
## flowers and stones on it tuck away, and while it's held wide open bigger
## things are nudged back (and go back after).
func _clear() -> void:
	var r := (R + 0.26) * _k   # (out to the rim's far side)
	if absf(r - _clear_r) < 0.004 and Engine.get_process_frames() % 30 != 0:
		return
	_clear_r = r
	if garden.lawn:
		garden.lawn.open_ground(position, r + 0.34)
	for it: Node3D in garden.items() + garden.eggs:
		if it.has_meta("held"):
			continue
		var out := Vector2(it.position.x - position.x, it.position.z - position.z)
		if out.length() > 6.0 and not _aside.has(it):
			continue
		if it is Decor and it.info.get("tiny", false):
			var gap: float = out.length() - r - it.radius() * 0.55
			it.scale = Vector3.ONE * clampf(1.0 + gap * 4.0, 0.001, 1.0)
			continue
		var was: Array = _aside.get(it, [it.position, Vector3.ZERO])
		if not it.position.is_equal_approx(was[0] + was[1]):   # (somebody's moved it since)
			was = [it.position, Vector3.ZERO]
		var home: Vector3 = was[0]
		var from := Vector3(home.x - position.x, 0, home.z - position.z)
		var most: float = it.radius() if it.has_method("radius") else 0.5
		var push := maxf(0.0, r + most * 0.8 - from.length()) if wide > 0.0 else 0.0
		var by := from.normalized() * push
		it.position = home + by
		if push > 0.0:
			_aside[it] = [home, by]
		else:
			_aside.erase(it)


## Before the bronto comes up: dinos standing there step back (a sleeping one
## too), off where the passenger's going to land, and out of the way of a
## camera looking from `yaw`.
func make_way(land: Vector3, yaw: float) -> void:
	var L: Dictionary = Tune.LIFT
	var to := Vector3(sin(yaw), 0, cos(yaw))
	var in_view := func(p: Vector3) -> bool: return (p - position).dot(to) > 0.5 and absf((p - position).cross(to).y) < 3.0
	for d: Dino in garden.dinos:
		var gap := Vector2(d.position.x - position.x, d.position.z - position.z).length()
		if gap > L.ROOM and d.position.distance_to(land) > 1.6 and not in_view.call(d.position):
			continue
		if not d.is_asleep() and d.action != "cocoon":
			d.cancel()
		for i in 24:
			var a := atan2(d.position.x - position.x, d.position.z - position.z) + (i + 1) / 2 * 0.4 * (1 if i % 2 else -1)
			var p := position + Vector3(sin(a), 0, cos(a)) * (float(L.ROOM) + 0.4 + 0.2 * (i % 3))
			if p.distance_to(land) > 1.7 and not in_view.call(p) and GardenMap.on_lawn(p) and not GardenMap.in_water(p, 0.4) and not garden.blocked(p, 0.4) \
					and not garden.dinos.any(func(o): return o != d and o.position.distance_to(p) < 1.2):
				d.position = Vector3(p.x, d.position.y, p.z)
				break


## Everyone about turns to look.
func stare() -> void:
	for d: Dino in garden.dinos:
		if d.is_free() and not d.is_asleep():
			d.cancel()
			d._face_toward(position)
			d.hop(1.4)
			d._next_think = d._t + randf_range(5.0, 7.0)


## Its usual self again.
func close_up() -> void:
	wide = 0.0
	_k = _size()
	_grow.scale = Vector3.ONE * _k
	_clear_r = -1.0
	_clear()


func radius() -> float:
	return R * _k + 0.15


## How big it should be: each dino down there has stretched it, till the
## lights come on.
func _size() -> float:
	return 1.0 if Game.hole.get("open", false) else 1.0 + Tune.HOLE.GROWS * mini(Game.pit.size(), Tune.HOLE.HOW_MANY)


## It groans, the ground shakes, everyone stops to stare… and it's bigger.
func _stretch() -> void:
	_groan = Tune.HOLE.GROAN_S
	Sfx.play("groan", 0.95)
	Sfx.play("rumble")
	for d: Dino in garden.dinos:
		if d.is_free() and not d.is_asleep():
			d.cancel()
			d._face_toward(position)
			d.hop(1.6)
			d._next_think = d._t + Tune.HOLE.GROAN_S + randf_range(0.5, 1.5)


## Everyone's down there and waiting to be found.
func calling() -> bool:
	return not Game.hole.get("open", false) and Game.pit.size() >= Tune.HOLE.HOW_MANY


func _process(delta: float) -> void:
	_t += delta
	if Game.storage_open() and garden.calm():
		Sunk.warm(garden)   # (only if it's been opened since the game began: garden._join_in)
	var cam: Camera3D = garden.camera
	if _groan > 0.0:   # in slow heaves, not all at once
		_groan = maxf(0.0, _groan - delta)
		var f := 1.0 - _groan / float(Tune.HOLE.GROAN_S)
		var to := _size()
		var from: float = to - Tune.HOLE.GROWS
		_k = lerpf(from, to, clampf(f + sin(f * TAU * 3.0) / (TAU * 3.0), 0.0, 1.0)) + sin(_t * 47.0) * 0.012 * (1.0 - f)
		var quake := 0.035 * sin(PI * f)
		cam.h_offset = sin(_t * 61.0) * quake
		cam.v_offset = sin(_t * 53.0 + 1.0) * quake
		if _groan == 0.0:
			_k = to
			cam.h_offset = 0.0
			cam.v_offset = 0.0
	elif wide > 0.0:
		_k = wide * (1.0 + 0.008 * sin(_t * 47.0) * float(wide < Tune.LIFT.OPEN))
	elif not _falling:
		_k = lerpf(_k, _size(), minf(1.0, delta * 3.0))
	_grow.scale = Vector3(_k, lerpf(1.0, _k, 0.4) if wide > 0.0 else _k, _k)   # (its rim stays low)
	_clear()
	_tap_shape.radius = R * _k + 0.2
	_call.visible = calling() and not _falling
	_call.position.y = 1.15 + absf(sin(_t * 3.4)) * 0.28
	_call.rotation.z = sin(_t * 9.0) * 0.06
	# It rustles while they wait; it opens a little wider for a dino held over it.
	var held: Dino = garden._touch.node if garden._touch.get("mode", "") == "carry" and is_instance_valid(garden._touch.get("node")) else null
	var near := held != null and catches(held.position)
	var k := 1.0 + (0.12 if near else 0.0) + (sin(_t * 31.0) * 0.012 if calling() and fmod(_t, 2.2) < 0.5 else 0.0)
	_rim.scale = _rim.scale.lerp(Vector3(k, 1.0 + (0.5 if near else 0.0), k), minf(1.0, delta * 12.0))
	_dark.set_shader_parameter("light", 0.55 if Game.hole.get("open", false) else 0.0)


func catches(p: Vector3) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < R * _k + 0.35


## A dino's been dropped on it.
func swallow(d: Dino) -> void:
	var nm: String = d.data.name
	var open: bool = Game.hole.get("open", false)
	if not Game.drop_dino(d.data):
		d.position = GardenMap.nearest_dry(position + Vector3(0.4, 0, 1.0).normalized() * (R * _k + 0.9), 0.4)
		d.action = "idle"
		d._shake_no = 1.0
		Sfx.play("no")
		if open:
			Game.say("%s held on tight. (Somebody has to stay up here!)" % nm)
		return
	garden.let_fall(d)
	_falling = true
	d._lift_goal = 0.0
	var tw := d.create_tween()
	d.position = Vector3(position.x, 0.75, position.z)
	Sfx.play("fall")
	tw.tween_property(d, "scale", Vector3(0.7, 1.15, 0.7), 0.18).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(d, "position:y", 0.95, 0.18)
	tw.tween_property(d, "position:y", -3.2, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(d, "rotation:y", d.rotation.y + 5.0, 0.42)
	tw.tween_callback(func(): d.visible = false)
	var n := Game.pit.size()
	if open:
		Game.say("Wheee! %s hopped down into Dino Storage. 📦" % nm)
		get_tree().create_timer(1.3).timeout.connect(func():
			Sfx.play("pop")
			_falling = false)
		return
	get_tree().create_timer(2.0).timeout.connect(func():
		Sfx.play("thud"))
	var grows: bool = n <= Tune.HOLE.HOW_MANY
	get_tree().create_timer(4.0).timeout.connect(func():
		if grows and is_inside_tree():
			_stretch())
	get_tree().create_timer(4.0 + (Tune.HOLE.GROAN_S + 0.5 if grows else 0.0)).timeout.connect(func():
		_falling = false
		if not is_inside_tree():
			return
		if calling():
			Sfx.play("rustle")
			Game.say("…Is something rustling down there? Better take a peek into the hole. 👀"))


func peek() -> void:
	if Game.hole.get("open", false):
		garden.open_storage()
	elif not _falling:
		HolePeek.open(garden.hud)
