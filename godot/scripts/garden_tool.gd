class_name GardenTool
extends Node3D
## The shovel or the watering can at work on a plant (Tune.TOOLS, won in the
## Beginner cups): it turns up beside it, digs or pours, and it's gone again.
## What it does for the plant is in plant.gd (dig_in, water).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)
const EARTH := [Color("#8a5c43"), Color("#a8765a"), Color("#6f4636")]
const WATER := [Color("#6fd0ff"), Color("#a9e6ff"), Color("#4fb4f4")]

var _model: Node3D
var _plant: Plant
var _right: Vector3      # the ways the screen goes, along the ground
var _near: Vector3
static var _ball: SphereMesh
static var _paint := {}


static func use(what: String, plant: Plant) -> GardenTool:
	var t := GardenTool.new()
	t.name = "Tool"
	plant.get_parent().add_child(t)
	t._plant = plant
	t._model = load("res://models/%s.glb" % what).instantiate()
	t.add_child(t._model)
	Look.dress_plant(t._model)
	var cam := t.get_viewport().get_camera_3d()
	t._near = cam.global_basis.z if cam else Vector3.BACK
	t._near.y = 0.0
	t._near = t._near.normalized()
	t._right = Vector3.UP.cross(t._near)
	t.rotation.y = atan2(t._near.x, t._near.z)   # (its face to you)
	t.position = plant.position
	t.scale = Vector3.ONE * 0.01
	return t


## In it goes, twice, and the earth flies.
func dig(done: Callable) -> void:
	var at := _plant.position + _right * 0.42 + _near * 0.12
	position = at + Vector3.UP * 0.95
	_model.rotation.z = -0.30
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 1.25, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 2:
		tw.tween_property(self, "position", at + Vector3.DOWN * 0.10 - _right * 0.14, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			Sfx.play("dig", 1.0 + i * 0.12)
			_toss(at - _right * 0.2, 7))
		tw.tween_property(_model, "rotation:z", 0.22, 0.13)
		tw.tween_property(self, "position", at + Vector3.UP * (0.5 if i == 0 else 0.8), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_model, "rotation:z", -0.30, 0.16)
	tw.tween_callback(_done.bind(done))
	_leave(tw)


## It tips over and sprinkles for a moment.
func pour(done: Callable) -> void:
	var tall: float = _plant.stage.tap[1]
	var out := 0.16 if tall < 1.2 else 0.50   # (beside the stem of one that's taller than that)
	var rose := _plant.position + _right * out + _near * (0.10 if tall < 1.2 else 0.45) + Vector3.UP * 1.15
	var tip := 0.62
	var away := Vector2(-0.69, 0.35).rotated(tip)   # (from the middle of the can to where its water comes out)
	position = rose - _right * away.x - Vector3.UP * away.y
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_model, "rotation:z", tip, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Sfx.play("pour"))
	for i in Tune.TOOLS.DROPS:
		tw.tween_callback(_drop.bind(rose))
		tw.tween_interval(Tune.TOOLS.POUR_S / Tune.TOOLS.DROPS)
		if i == int(Tune.TOOLS.DROPS / 3.0):
			tw.tween_callback(_done.bind(done))
	tw.tween_property(_model, "rotation:z", 0.0, 0.2)
	_leave(tw)


## (Unless the plant was taken back or put away meanwhile.)
func _done(what: Callable) -> void:
	if is_instance_valid(_plant):
		what.call()


func _leave(tw: Tween) -> void:
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


## A few crumbs of earth hop out and land round about.
func _toss(at: Vector3, n: int) -> void:
	for i in n:
		var go := _right * randf_range(-0.55, 0.75) + _near * randf_range(-0.2, 0.6)
		_bit(EARTH.pick_random(), randf_range(0.045, 0.085), at, at + go, randf_range(0.35, 0.7), 0.42)


func _drop(from: Vector3) -> void:
	if not is_instance_valid(_plant):
		return
	var side := _right * randf_range(-0.12, 0.12) + _near * randf_range(-0.10, 0.10)
	var to := _plant.position + _right * randf_range(-0.32, 0.25) + _near * randf_range(-0.2, 0.3)
	_bit(WATER.pick_random(), randf_range(0.032, 0.05), from + side, to, 0.10, 0.34)


## One little ball flying from here to there, `high` over the line between.
func _bit(color: Color, r: float, from: Vector3, to: Vector3, high: float, secs: float) -> void:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 1.0
		_ball.height = 2.0
		_ball.radial_segments = 8
		_ball.rings = 4
	if not _paint.has(color):
		_paint[color] = Look.flat(color)
	var b := MeshInstance3D.new()
	b.mesh = _ball
	b.material_override = _paint[color]
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.scale = Vector3(r, r * 1.3, r)
	b.position = from
	get_parent().add_child(b)
	var tw := b.create_tween()
	to.y = 0.03
	tw.tween_method(func(k: float): b.position = from.lerp(to, k) + Vector3.UP * 4.0 * high * k * (1.0 - k), 0.0, 1.0, secs)
	tw.tween_property(b, "scale", Vector3(r * 1.6, 0.005, r * 1.6), 0.09)
	tw.tween_callback(b.queue_free)
