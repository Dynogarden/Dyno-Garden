class_name Egg
extends Node3D
## An egg in the garden. It hatches into a baby blob after a while; tap it
## to rock it, and each rock makes it hatch sooner. The baby
## keeps its egg's color, two-tone and finish. Its entry in Game.eggs is
## saved with the seconds left.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal hatched(egg: Egg)

var entry: Dictionary
var _model: Node3D
var _skin: Array[MeshInstance3D] = []
var _rock := 0.0
var _t := 0.0


func setup(e: Dictionary) -> void:
	entry = e
	position = Vector3(float(e.get("x", 0.0)), 0.0, float(e.get("z", 0.0)))
	_model = load("res://models/egg.glb").instantiate()
	_model.scale = Vector3.ONE * 1.35 * Tune.FITS.EGG
	add_child(_model)
	add_child(Look.contact_shadow(Tune.SHADOW.EGG))
	for mi in Look.meshes(_model):
		mi.material_override = Look.skin()
		Look.param(mi, "main_color", Color(e.color))
		var speck: String = e.get("tummy", "")
		Look.param(mi, "tummy_color", Color(speck) if speck != "" else Color(e.color).lightened(0.55))
		Look.param(mi, "finish", Tune.FINISH_IDS.get(e.get("finish", "plain"), 0.0))
		_skin.append(mi)
	if e.has("reborn"):   # somebody on their way back
		var heart := Label3D.new()
		heart.text = "💗"
		heart.font = Ui.title_font()
		heart.font_size = 64
		heart.pixel_size = 0.0038
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		heart.position.y = 0.9
		add_child(heart)
		var tw := heart.create_tween().set_loops()
		tw.tween_property(heart, "position:y", 1.02, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_property(heart, "position:y", 0.9, 0.8).set_trans(Tween.TRANS_SINE)
	# Something to tap.
	var body := StaticBody3D.new()
	body.collision_layer = 32
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 0.8
	shape.shape = cap
	shape.position.y = 0.36
	body.add_child(shape)
	add_child(body)


## A rock: it wobbles, and hatches a little sooner.
func rock() -> void:
	_rock = 1.0
	Sfx.play("hop", randf_range(0.9, 1.1))
	var most: float = Tune.EGGS.HATCH_SECONDS * Tune.EGGS.MAX_SOONER
	var sooner := minf(Tune.EGGS.ROCK_SOONER, most - float(entry.get("sooner", 0.0)))
	if sooner > 0.0:
		entry.sooner = float(entry.get("sooner", 0.0)) + sooner
		entry.left = maxf(0.5, float(entry.left) - sooner)


func _process(delta: float) -> void:
	_t += delta
	_rock = maxf(0.0, _rock - delta * 1.6)
	entry.left = float(entry.left) - delta
	# It shivers more and more as it's about to hatch.
	var close := clampf(1.0 - float(entry.left) / 20.0, 0.0, 1.0)
	var wob := sin(_t * 14.0) * 0.25 * _rock + sin(_t * 22.0) * 0.06 * close * close
	_model.rotation.z = wob
	_model.position.y = absf(sin(_t * 14.0)) * 0.05 * _rock
	if float(entry.left) <= 0.0:
		set_process(false)
		hatched.emit(self)
