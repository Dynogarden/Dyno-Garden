class_name Crowd
extends Node3D
## The audience: tiny dinos of every kind (models/crowd.glb, from
## tools/make_crowd.py) in the stands, watching the race and cheering. They're
## drawn in batches, one per kind and block of seats, and move by themselves in
## the shader (crowd_move.gdshaderinc), so a hundred of them cost about as much
## as one more racer. Your own dinos who aren't racing get the front seats.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var excited := 0.0            # how much they want to cheer (0 to 1): set it any time
var _cheer := 0.0
var _t := 0.0
var _mats: Array[ShaderMaterial] = []
var _rng := RandomNumberGenerator.new()
static var _meshes := {}


func _init() -> void:
	_rng.randomize()
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/crowd.gdshader")
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/crowd_ink.gdshader")
	Look._ink(ink, Tune.CROWD.INK)
	skin.next_pass = ink
	_mats = [skin, ink]


## Seats: {"at": where (its floor), "turn": which way it faces, "block": a
## number per part of the stands, "front": the best seats}. yours: your dinos.
func fill(seats: Array, yours: Array = []) -> void:
	if _meshes.is_empty():
		var models: Node3D = load("res://models/crowd.glb").instantiate()
		for mi in Look.meshes(models):
			_meshes[String(mi.name)] = mi.mesh
		models.free()
	var best := seats.filter(func(s): return s.front)
	best.shuffle()
	var kinds: Array = _meshes.keys()
	for i in seats.size():   # (every kind turns up about as often)
		seats[i].who = kinds[(i + _rng.randi() % 3) % kinds.size()]
		seats[i].color = Eggs.shade(Tune.COLORS.values()[_rng.randi() % Tune.COLORS.size()].hex)
		seats[i].size = Tune.CROWD.SIZE * (_rng.randf_range(0.92, 1.06) if _rng.randf() > Tune.CROWD.BABIES else 0.66)
	for i in mini(yours.size(), best.size()):
		var d: DinoData = yours[i]
		best[i].who = d.species if _meshes.has(d.species) else "blob"
		best[i].color = d.color
		best[i].size = Tune.CROWD.SIZE * d.size()
	var groups := {}
	for s in seats:
		var k := "%s %d" % [s.who, s.block]
		if not groups.has(k):
			groups[k] = []
		groups[k].append(s)
	for k in groups:
		var list: Array = groups[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true   # (all white: without them browsers' renderer loses the models' own colors)
		mm.mesh = _meshes[list[0].who]
		mm.instance_count = list.size()
		for i in list.size():
			var s: Dictionary = list[i]
			var turn: float = s.turn + _rng.randf_range(-0.12, 0.12)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * s.size), s.at))
			var c := Color(s.color)
			c.a = _rng.randf()
			mm.set_instance_custom_data(i, c)
			mm.set_instance_color(i, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mats[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0   # (they hop)
		add_child(mi)


## During a race: only drawn when the stands are near enough to make them out.
func only_near(on: bool) -> void:
	for mi in get_children():
		mi.visibility_range_end = Tune.CROWD.SEEN if on else 0.0


## A moment's excitement (a big bonk), settling down again by itself.
func stir(much: float) -> void:
	_cheer = maxf(_cheer, much)


## What they're watching.
func watch(p: Vector3) -> void:
	for m in _mats:
		m.set_shader_parameter("watch", p)


func _process(delta: float) -> void:
	_cheer = move_toward(_cheer, excited, delta * (2.5 if excited > _cheer else 0.7))
	_t += delta * (1.0 + 1.1 * _cheer)
	for m in _mats:
		m.set_shader_parameter("crowd_t", _t)
		m.set_shader_parameter("cheer", _cheer)
