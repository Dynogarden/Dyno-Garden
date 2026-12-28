class_name Evolved
extends RefCounted
## A triceratops's second evolutions: it leans toward Swim, Fly, Run and Power, each as far
## as DinoData.leaning says (its training since it became one, and its age: Tune.LEANING).
## The skin, horns, legs, tail and clothes carry each as a shape key, "lean_<stat>", with
## "…_curl" and "…_swing" for what it changes about curling up and swinging the head
## (tools/trike_evolutions.py). This sets those, and moves what isn't skin: where the
## legs, wings and tail ball join, from models/trike_evolutions.json (written along with
## the model). Used by the garden's dinos (dino.gd) and by racers (racer.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const KEYS := ["swim", "fly", "run", "power"]
const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]

const ACCENT_IN := 0.6

static var _at := {}   # models/trike_evolutions.json


static func _numbers() -> Dictionary:
	if _at.is_empty():
		_at = JSON.parse_string(FileAccess.get_file_as_string("res://models/trike_evolutions.json"))
	return _at


## How far it leans toward anything at all (0: today's triceratops).
static func any(lean: Dictionary) -> bool:
	return not lean.is_empty()


static func _sum(lean: Dictionary, what: String) -> float:
	var out := 0.0
	for k: String in lean:
		out += float(_numbers()[k][what]) * lean[k]
	return out


static func _go(lean: Dictionary, what: String) -> Vector3:
	var out := Vector3.ZERO
	for k: String in lean:
		var a: Array = _numbers()[k][what]
		out += Vector3(a[0], a[1], a[2]) * lean[k]
	return out


## How much taller it stands (on the model): longer legs.
static func lift(lean: Dictionary) -> float:
	return _sum(lean, "lift")


## …and how much higher its horns and frill reach (on the model).
static func taller(lean: Dictionary) -> float:
	var out := 0.0
	for k: String in lean:
		out += float(Tune.LEANING.TALLER[k]) * lean[k]
	return out


## How far its body reaches: [to the side, front, back] (on the model).
static func box(lean: Dictionary) -> Array:
	var b: Array = _numbers().box.duplicate()
	for k: String in lean:
		for i in 3:
			b[i] += (float(_numbers()[k].box[i]) - float(_numbers().box[i])) * lean[k]
	return b


## Puts each part's resting place where it goes (`base`: where parts rest on today's;
## wings keep the size they have in `rest`). Gives how far each has moved.
static func place(parts: Dictionary, base: Dictionary, rest: Dictionary, lean: Dictionary) -> Dictionary:
	var by := {}
	for n: String in base:
		if n in LEGS:
			by[n] = _go(lean, n)
			rest[n] = Transform3D(rest[n].basis, base[n].origin + by[n])
		elif n == "TailBall" or n == "TailHeart":
			rest[n] = Transform3D(rest[n].basis, base[n].origin + _go(lean, "ball"))
		elif n.begins_with("Eye") or n.begins_with("Squint"):
			rest[n] = Transform3D(rest[n].basis, base[n].origin + _go(lean, "EyeL" if n.ends_with("L") else "EyeR"))
		elif n.begins_with("Wing"):
			var side := -1.0 if n.begins_with("WingL") else 1.0
			by[n] = _go(lean, n.left(5))
			var up := Vector3(side * 0.52, 0.86, 0.0).normalized()   # (how wings stand: make_models.py wing_place)
			var back := Vector3(side * 0.16, 0.0, -1.0)
			back = (back - up * back.dot(up)).normalized()
			var size := 1.0
			for k: String in lean:
				size += (float(_numbers()[k].wing_size) - 1.0) * lean[k]
			rest[n] = Transform3D(Basis(up.cross(back), _sum(lean, "wing_lean")) * rest[n].basis * Basis.from_scale(Vector3.ONE * size), base[n].origin + by[n])
	for n in ["Tail", "HornL", "HornR", "HornNose"] + LEGS:
		if parts.has(n):
			shape(parts[n], lean)
			for c in parts[n].get_children():
				shape(c, lean)   # (a dragon's spines along its tail, trouser legs)
	return by


## One mesh's shapes: standing, and what changes as it curls up (0 to 1) and as its
## head swings (the swing_a shape's value).
static func shape(mi: Node, lean: Dictionary) -> void:
	_set_all(mi, lean, "", 1.0)


static func curl(mi: Node, lean: Dictionary, curled: float) -> void:
	_set_all(mi, lean, "_curl", curled)


static func swing(mi: Node, lean: Dictionary, a: float) -> void:
	_set_all(mi, lean, "_swing", a)


static func _set_all(mi: Node, lean: Dictionary, what: String, by: float) -> void:
	if mi is MeshInstance3D and mi.mesh:
		for k: String in KEYS:
			var i: int = mi.find_blend_shape_by_name("lean_" + k + what)
			if i >= 0:
				Look.shape(mi, i, float(lean.get(k, 0.0)) * by)


## What it wears and grows (dragon parts too), for how it leans and how far it's curled up.
static func wear(meshes: Array[MeshInstance3D], lean: Dictionary, curled: float) -> void:
	for mi in meshes:
		if not is_instance_valid(mi) or not mi.mesh:
			continue
		shape(mi, lean)
		curl(mi, lean, curled)
		if mi.name == "Acc_snail_shell":   # (a hard thing: it only moves)
			if not mi.has_meta("sits"):
				mi.set_meta("sits", mi.position)
			mi.position = mi.get_meta("sits") + _go(lean, "shell")
		if mi.name.begins_with("Acc_") and mi.visible:
			Look.param(mi, "sole", -mi.position.y - lift(lean), true)


## The skin's own: the webbing between its spines and toes comes in as it leans toward Swim,
## and the scales on its frill are only there if it leans toward Power.
static func skin(mi: MeshInstance3D, lean: Dictionary, high: float) -> void:   # high: where the part rests
	if mi.name == "Studs":
		mi.visible = float(lean.get("power", 0.0)) > 0.02
		# (Half grown, they're the color of the rim they come out of; later only their tips are.)
		Look.param(mi, "accent_in", lerpf(-6.0, 0.0, smoothstep(0.6, 1.0, float(lean.get("power", 0.0)))))
	elif mi.name == "Body" or mi.name.begins_with("Leg"):
		Look.param(mi, "grown", smoothstep(0.1, 0.8, float(lean.get("swim", 0.0))))
		var low := -high - lift(lean)   # (its ink line knows where the grass is)
		if mi.name == "Body":
			Look.param(mi, "accent_in", ACCENT_IN * float(lean.get("power", 0.0)))   # (its thick frill keeps more of the main color)
		Look.param(mi, "sole", low, true)


## A small part's points as it leans (its horns: how far they reach).
static func points(mi: MeshInstance3D, lean: Dictionary) -> PackedVector3Array:
	var out: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var was := out.duplicate()
	var shapes: Array = mi.mesh.surface_get_blend_shape_arrays(0) if not lean.is_empty() else []
	for i in shapes.size():
		var k := String(mi.mesh.get_blend_shape_name(i)).trim_prefix("lean_")
		if lean.has(k):
			var to: PackedVector3Array = shapes[i][Mesh.ARRAY_VERTEX]
			for j in out.size():
				out[j] += (to[j] - was[j]) * lean[k]
	return out


## Its sleepy curl (Tune.CURL's names): longer legs have further to lie down.
static func lie(c: Dictionary, lean: Dictionary) -> Dictionary:
	var out := c.duplicate()
	out.SINK = c.SINK + lift(lean)
	return out
