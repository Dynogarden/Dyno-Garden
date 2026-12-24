class_name Bronto
extends Node3D
## The enormous bronto who lives under Dino Storage, with a square of the
## garage's floor taped to his head: the parking bay you're looking at IS his
## head's lid (garage.gd keeps him under whichever bay is picked, and all the
## tape's underneath, so nothing shows). When somebody's brought out he lifts them up to the
## garden (lift.gd). Only ever a big head and a ridiculously long neck: his
## body is never shown (the owner's rule). This is only the puppet; it stands
## at the lid's top. Model: tools/make_bronto.py. Numbers: Tune.LIFT.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var top: Node3D                  # what's stiff when he bows: eyes, tape, lid, passenger
var _head: Node3D                # everything, turning
var _eyes: Array[Node3D] = []
var _bends: Array[MeshInstance3D] = []
var _number: TextMesh
var _painted: MeshInstance3D
var awake := false               # on his way up or down (lift.gd)
var _rested := 0
var _mats: Array[ShaderMaterial] = []   # for showing down a hole


func _ready() -> void:
	var L: Dictionary = Tune.LIFT
	_head = Node3D.new()
	add_child(_head)
	top = Node3D.new()
	_head.add_child(top)
	var model: Node3D = load("res://models/bronto.glb").instantiate()
	_head.add_child(model)
	for mi in Look.meshes(model):
		var nm := String(mi.name)
		if nm.begins_with("Eye"):
			mi.material_override = Look.eye()
			_eyes.append(mi)
			mi.reparent(top)
		elif nm.begins_with("Tape"):
			mi.material_override = Look.flat(L.TAPE, 1.6)
			mi.material_override.set_shader_parameter("sunk_up", 0.03)
			mi.reparent(top)
		else:
			mi.material_override = Look.skin()
			Look.param(mi, "main_color", L.BUMPS if nm == "Ridge" else L.SKIN)
			Look.param(mi, "tummy_color", L.PALE)
			_bends.append(mi)
	var G: Dictionary = Tune.GARAGE
	var s: float = L.LID
	_slab(Vector3(s, 0.16, s), Vector3(0, -0.092, 0), L.CARD, 3.0)
	_slab(Vector3(s, 0.012, s), Vector3(0, -0.006, 0), G.FLOOR, 0.0, 0.012)
	for x in [-0.5, 0.5]:   # (his bit of the lines)
		_slab(Vector3(0.11, 0.004, s), Vector3(x * G.BAY, 0.002, 0), G.LINE, 0.0, 0.024)
	_number = TextMesh.new()   # (a real mesh, so it goes down the hole with the rest)
	_number.font = Ui.title_font()
	_number.font_size = 64
	_number.pixel_size = 0.62 / 64.0
	_number.depth = 0.002
	_painted = MeshInstance3D.new()
	_painted.mesh = _number
	_painted.material_override = Look.flat(G.LINE)
	_painted.material_override.set_shader_parameter("sunk_up", 0.024)
	_painted.rotation.x = -PI * 0.5
	top.add_child(_painted)
	_mats = Sunk.dress(self)
	rest(0)


func _slab(s: Vector3, p: Vector3, c: Color, line := 0.0, over := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = s
	mi.mesh = q
	mi.material_override = Look.flat(c, line)
	mi.material_override.set_shader_parameter("sunk_up", over)
	mi.position = p
	top.add_child(mi)


## A parking bay again, and nobody's there.
func rest(bay: int) -> void:
	_number.text = "%02d" % (bay + 1)
	_painted.position = Vector3(0, 0.012, 1.4 - Tune.LIFT.LID_Z)
	rotation = Vector3.ZERO
	pose(0.0)
	in_hole(Vector3.ZERO, 0.0)
	_rested = 0


## Under the floor nobody sees him: after a few frames (so he's ready) he isn't drawn.
func _process(_delta: float) -> void:
	_rested += 1
	for mi in _bends:
		mi.visible = _rested < 4 or awake




## turn: which way he faces; bow: 0 upright … 1 head right down; shut: eyes.
func pose(turn: float, bow := 0.0, shut := 0.0) -> void:
	_head.rotation.y = turn
	var a := 1.0 - absf(bow * 2.0 - 1.0) if bow < 1.0 else 0.0
	var b := maxf(0.0, bow * 2.0 - 1.0)
	for mi in _bends:
		for k in [["bow1", a], ["bow2", b]]:
			var i := mi.find_blend_shape_by_name(k[0])
			if i >= 0:
				mi.set_blend_shape_value(i, k[1])
	var half := _bent(Tune.LIFT.BOW * 0.5)   # (the same in-betweens as the shape keys make)
	top.transform = _mix(Transform3D.IDENTITY, half, bow * 2.0) if bow < 0.5 else _mix(half, _bent(Tune.LIFT.BOW), bow * 2.0 - 1.0)
	for e in _eyes:
		e.scale = Vector3(1, lerpf(1.0, 0.12, shut), 1)


## What a full bow of this many radians does to his head.
func _bent(angle: float) -> Transform3D:
	var L: Dictionary = Tune.LIFT
	var r: float = (L.HEAD_Y - L.BEND_Y) / angle
	var tilt := Basis(Vector3.RIGHT, angle)
	return Transform3D(tilt, Vector3(0, L.BEND_Y + r * sin(angle), r * (1.0 - cos(angle))) - tilt * Vector3(0, L.HEAD_Y, 0))


func _mix(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.x.lerp(b.basis.x, k), a.basis.y.lerp(b.basis.y, k), a.basis.z.lerp(b.basis.z, k)), a.origin.lerp(b.origin, k))


## Where a passenger stands, `ahead` m towards the front edge.
func seat(ahead := -float(Tune.LIFT.LID_Z)) -> Vector3:
	return top.global_transform * Vector3(0, 0, ahead)


## Which hole he's coming up through: its middle, and how wide (from there).
func in_hole(p: Vector3, r: float, square := false) -> void:
	Sunk.at(_mats, p, r, square)
