class_name Lawn
extends Node3D
## The painted lawn of the grassy gardens (Tune.LAWN.GARDENS), from the
## owner's grass sketch: patches of lighter and darker green, with blades
## standing up along their far edges. The patches and where the blades grow
## are worked out ahead of time (tools/bake_lawn.gd → models/lawn/). Blades
## keep off the practice course and out from under decorations (mow).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const DIR := "res://models/lawn/"
var garden: Node
var _blades: ShaderMaterial
var _lots: Array[MultiMesh] = []
var _grown: Array[PackedFloat32Array] = []   # each lot's clumps as baked (16 numbers each), for growing back
var _mown := ""                 # what they're keeping clear of, last time
var _look_s := 0.0


## The lawn's painted patches of green for other places (the Colosseum's banks).
static func look() -> ShaderMaterial:
	var T := Tune.LAWN
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lawn_ground.gdshader")
	for q in [["strokes", T.STROKES], ["field", load("res://models/lawn/field.res")], ["field_size", 30.0], ["levels", T.LEVELS], ["soft", T.SOFT], ["light_mul", T.LIGHT], ["dark_mul", T.DARK], ["deep_mul", T.DEEP]]:
		m.set_shader_parameter(q[0], q[1])
	return m


static func here() -> bool:
	return Game.garden_id in Tune.LAWN.GARDENS and ResourceLoader.exists(DIR + Game.garden_id + ".scn")


## Dresses the land's ground and plants the blades.
func setup(g: Node, land: Node3D) -> void:
	garden = g
	var T: Dictionary = Tune.LAWN.merged(Tune.LAWN.LOOKS.get(Game.garden_id, {}), true)
	var ground := ShaderMaterial.new()
	ground.shader = load("res://shaders/lawn_ground.gdshader")
	ground.set_shader_parameter("strokes", T.STROKES)
	var blades := ShaderMaterial.new()
	blades.shader = load("res://shaders/lawn_blades.gdshader")
	blades.set_shader_parameter("tip_light", T.TIPS)
	blades.set_shader_parameter("sway", T.SWAY)
	if T.has("KEY"):
		ground.set_shader_parameter("grass_key", T.KEY)
	if T.has("TIP_GLOW"):
		blades.set_shader_parameter("tip_glow", T.TIP_GLOW)
	for m: ShaderMaterial in [ground, blades]:
		m.set_shader_parameter("field", load(DIR + "field.res"))
		m.set_shader_parameter("field_size", T.SIZE)
		m.set_shader_parameter("levels", T.LEVELS)
		m.set_shader_parameter("soft", T.SOFT)
		m.set_shader_parameter("light_mul", T.LIGHT)
		m.set_shader_parameter("dark_mul", T.DARK)
		m.set_shader_parameter("deep_mul", T.DEEP)
	for mi in Look.meshes(land):
		if String(mi.name) == "Ground":
			mi.material_override = ground
	var planted: Node3D = load(DIR + Game.garden_id + ".scn").instantiate()
	for lot in planted.get_children():
		var nums: PackedFloat32Array = lot.get_meta("nums")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = lot.get_meta("clump")
		mm.instance_count = nums.size() / 16
		mm.buffer = nums
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = blades
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_lots.append(mm)
		_grown.append(nums)
	planted.free()
	_blades = blades


## No blades over the hole, however wide it is just now (hole.gd says, as it
## grows; the shader leaves them out).
func open_ground(at: Vector3, r: float) -> void:
	_blades.set_shader_parameter("hole", Vector3(at.x, at.z, r))


func _process(delta: float) -> void:
	_look_s -= delta
	if _look_s <= 0.0:
		_look_s = 0.5
		_mow()


## Takes the blades out from under things (a nest, a fence…) and off the
## practice course, and lets them grow back where something has moved away.
func _mow() -> void:
	var spots: Array[Vector3] = []   # x, z, radius squared
	for d: Decor in garden.decor:
		if not d.info.get("tiny", false):
			var r: float = d.radius() * Tune.LAWN.CLEAR
			spots.append(Vector3(snappedf(d.position.x, 0.05), snappedf(d.position.z, 0.05), r * r))
	for p in garden.plants:
		if not p.grown():   # (its soil, inside the ring of pebbles)
			spots.append(Vector3(snappedf(p.position.x, 0.05), snappedf(p.position.z, 0.05), 0.4))
	var now := str(spots)
	if now == _mown:
		return
	_mown = now
	for k in _lots.size():
		var nums := _grown[k].duplicate()
		for i in range(0, nums.size(), 16):
			var p := Vector3(nums[i + 3], 0, nums[i + 11])
			var clear: bool = garden.practice != null and garden.practice.covers(p, 0.1)
			for s in spots:
				if clear:
					break
				clear = (p.x - s.x) * (p.x - s.x) + (p.z - s.y) * (p.z - s.y) < s.z
			if clear:   # (shrunk to nothing)
				nums[i] = 0.0
				nums[i + 5] = 0.0
				nums[i + 10] = 0.0
		_lots[k].buffer = nums
