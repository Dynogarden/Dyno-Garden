class_name Grown
extends RefCounted
## The grown blob's own shape ("Big kid"): a blob that grew up without a
## specialty has a longer body with a rounded back, a bit of neck, legs that
## narrow to the ankle and a longer, curving tail. Babies slowly stretch toward
## it (DinoData.grown). The skin, legs, tail and clothes carry it as their
## "grown" shape key (make_models.py's GROWN); this moves what isn't skin: where
## the legs, wings and tail join, the face, the tail ball, and what's worn on the
## head. How far each goes is in models/grown.json, written along with the model.
## Used by the garden's dinos (dino.gd) and by racers (racer.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const FACE := ["Eye", "Squint", "Wobble", "Frown", "Mouth_"]   # parts on the head
const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]

static var _at := {}   # models/grown.json


static func _to(n: String) -> Vector3:
	var a: Array = _numbers()[n]
	return Vector3(a[0], a[1], a[2])


static func _numbers() -> Dictionary:
	if _at.is_empty():
		_at = JSON.parse_string(FileAccess.get_file_as_string("res://models/grown.json"))
	return _at


## How far the head goes. It only moves, so faces and hats keep their shape.
static func move() -> Vector3:
	return _to("head")


## Puts each part's resting place where it is that far grown (`base`: where
## parts rest on a baby). Gives how far each has moved.
static func place(parts: Dictionary, base: Dictionary, rest: Dictionary, g: float) -> Dictionary:
	var by := {}
	for n: String in base:
		var from: Vector3 = base[n].origin
		if n == "TailBall" or n == "TailHeart":
			rest[n] = Transform3D(base[n].basis.scaled(Vector3.ONE * lerpf(1.0, _numbers().ball_size, g)), from.lerp(_to("ball"), g))
			continue
		var go := ""
		if n == "Tail":
			go = "tail"
		elif n in LEGS:
			go = n
		elif n.begins_with("Wing"):
			go = n.left(5)
		elif FACE.any(func(q): return n.begins_with(q)):
			go = "head"
		if go != "":
			by[n] = _to(go) * g
			rest[n] = Transform3D(rest[n].basis, from + by[n])
	for n in ["Tail"] + LEGS:
		if parts.has(n):
			shape(parts[n], "grown", g)
			for c in parts[n].get_children():
				shape(c, "grown", g)   # (a dragon's spines along its tail, trouser legs)
	return by


## Shows its freckles, and sets its ink line a little further back: up close, bits
## of the line round its legs came through its chest.
static func skin(mi: MeshInstance3D, g: float) -> void:
	Look.param(mi, "grown", g)
	var m := Look.own(mi)
	if m and m.next_pass is ShaderMaterial:
		m.next_pass.set_shader_parameter("depth_push", lerpf(Look.DINO_LINE_PUSH, Tune.GROWN.LINE, g))


static func shape(mi: Node, key: String, value: float) -> void:
	if mi is MeshInstance3D and mi.mesh:
		var i: int = mi.find_blend_shape_by_name(key)
		if i >= 0:
			mi.set_blend_shape_value(i, value)


## How many times longer its legs are (from hip to ground, on the model).
static func taller(g: float) -> float:
	var h: Array = _numbers().hips
	return lerpf(1.0, h[1] / h[0], g)


## The sleepy curl of a dino that far grown (Tune.CURL's names).
static func curl(c: Dictionary, g: float) -> Dictionary:
	var m := move() * g
	var h: Array = _numbers().hips
	var out := c.duplicate()
	out.PIVOT_Y = c.PIVOT_Y - m.z
	out.DROP = c.DROP + Tune.GROWN.CHIN * g
	out.SINK = c.SINK + (h[1] - h[0]) * g
	out.PLANE = c.PLANE.duplicate()
	out.PLANE[0] -= m.z
	out.PLANE[1] += m.y
	out.GROWN = g
	return out
