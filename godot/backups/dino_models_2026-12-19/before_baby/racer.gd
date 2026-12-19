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
var _puff: Label3D
var _heart := 0.0


func setup(d: DinoData) -> void:
	data = d
	_pivot = Node3D.new()
	add_child(_pivot)
	var sp: Dictionary = Tune.SPECIES.get(d.species, Tune.SPECIES.blob)
	_model = load("res://models/%s.glb" % sp.get("model", d.species)).instantiate()
	_pivot.add_child(_model)
	_model.scale = Vector3.ONE * sp.get("scale", 1.0) * d.size()
	for node in _model.find_children("*", "Node3D", true, false):
		_parts[node.name] = node
		_rest[node.name] = node.transform
	var gear := Gear.dress(_model, d.accessories)
	for mi in Look.meshes(_model):
		if mi.name.begins_with("Acc_"):
			continue
		if mi.name.begins_with("Eye"):
			mi.material_override = Look.eye()
		else:
			mi.material_override = Look.skin()
			_skin.append(mi)
	if _parts.has("TailHeart"):
		_parts.TailHeart.visible = false
	var main := Color(d.color)
	for mi in _skin:
		mi.set_instance_shader_parameter("main_color", main)
		mi.set_instance_shader_parameter("tummy_color", Color(d.tummy if d.tummy != "" else Tune.DEFAULT_TUMMY))
		mi.set_instance_shader_parameter("accent_color", main.lerp(Tune.ACCENT_COOL, Tune.ACCENT_PALE))
		mi.set_instance_shader_parameter("finish", Tune.FINISH_IDS.get(d.finish, 0.0))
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
	_sweat = _label("💦", 48)
	_sweat.position = Vector3(0.45, 1.6, 0)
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


func _process(delta: float) -> void:
	_t += delta
	_hop = maxf(0.0, _hop - delta * 2.4)
	lunge = maxf(0.0, lunge - delta * 3.0)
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
			pitch = 0.12
		"push":
			pitch = 0.18 + lunge * 0.25
		"climb":
			pitch = -1.35   # nose up the wall
		"cheer":
			lift = absf(sin(_t * 5.0)) * 0.35
	if boosting and mode in ["run", "swim", "push"]:
		pitch += 0.14
	lift += sin(_hop * PI) * 0.7
	_pivot.position = Vector3(0, lift + bob, lunge * 0.3)
	_pivot.rotation = Vector3(pitch, 0, roll)

	# Legs: running strides; tucked back in flight; paddling in water.
	for leg in LEGS:
		var front: bool = leg.begins_with("LegF")
		var a: float = swing if (leg == "LegFL" or leg == "LegBR") else -swing
		if mode == "fly":
			a = 0.9 if not front else 0.5
		elif mode == "stand" or mode == "cheer":
			a = 0.0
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
		_set_part(w, Basis(Vector3.BACK, flap if w.begins_with("WingR") else -flap))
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
	var closed := _blink > 0.0 or mode == "cheer" or (boosting and mode != "fly")
	for e in ["EyeL", "EyeR"]:
		_set_part(e, Basis.from_scale(Vector3(1, 0.15 if closed else 1.0, 1)))
	var glow := 0.25 + 0.15 * sin(_t * 18.0) if boosting else 0.0
	for mi in _skin:
		mi.set_instance_shader_parameter("flash", glow)
	_sweat.visible = winded
	if winded:
		_sweat.position.y = 1.6 + fmod(_t, 0.8) * 0.3
	_puff.visible = boosting and mode in ["run", "push"] and fmod(_t, 0.3) < 0.15


func _set_part(n: String, rot: Basis) -> void:
	if _parts.has(n):
		var r: Transform3D = _rest[n]
		_parts[n].transform = Transform3D(r.basis * rot, r.origin)
