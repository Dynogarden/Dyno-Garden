class_name Decor
extends Node3D
## A decoration placed in the garden (a pine, flowers, a rock, a lantern, a
## fence, a cozy nest...). Bought in the garden shop; hold it to pick it up
## and move it. Fruit trees and bushes are Plants instead (they grow fruit).

var entry: Dictionary     # its saved decor entry: {"id", "x", "z", "rot"}
var info: Dictionary      # its line in Tune.DECOR
var user: Node3D          # the dino napping in it (nests)
var _model: Node3D
var _lifted := false
var _wiggle := 0.0


func setup(e: Dictionary) -> void:
	entry = e
	info = Tune.DECOR[e.id]
	name = "Decor_" + String(e.id)
	position = Vector3(float(e.x), 0, float(e.z))
	rotation.y = float(e.get("rot", 0.0))
	_model = load("res://models/%s.glb" % e.id).instantiate()
	add_child(_model)
	Look.dress(_model, float(info.get("line", 2.5)))
	if not e.id in ["flowers", "nest"]:
		add_child(Look.contact_shadow(float(info.radius) * Tune.SHADOW.DECOR))
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(0.45, float(info.radius) * 0.8)
	cyl.height = 1.2 if e.id in ["flowers", "nest", "rock", "fence"] else 2.8
	shape.shape = cyl
	shape.position.y = cyl.height * 0.5
	body.add_child(shape)
	add_child(body)


func radius() -> float:
	return float(info.radius)


func set_lifted(on: bool) -> void:
	_lifted = on
	if not on:
		_model.position.y = 0.0


func move_to(p: Vector3) -> void:
	position = Vector3(p.x, 0, p.z)
	entry.x = snappedf(p.x, 0.01)
	entry.z = snappedf(p.z, 0.01)


## A tap: a little wiggle.
func wiggle() -> void:
	_wiggle = 1.0


func _process(delta: float) -> void:
	if _lifted:
		_model.position.y = 0.4 + sin(Time.get_ticks_msec() / 120.0) * 0.06
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 2.0)
		_model.rotation.z = sin(_wiggle * 30.0) * 0.06 * _wiggle
