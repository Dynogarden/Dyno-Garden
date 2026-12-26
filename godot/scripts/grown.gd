class_name Grown
extends RefCounted
## The grown blob's own shape: a blob that grew up without a specialty has a
## longer, sturdier body, a bit of neck, and a longer tail curving up, with
## little nubs along its end. Babies slowly stretch toward it
## (DinoData.grown). The models carry it as the "grown" shape key, made by
## make_models.py's grown_at and GROWN (same numbers as Tune.GROWN: keep them
## in step); this moves what isn't part of the skin: legs, wings, eyes,
## mouths, the tail ball, and what's worn on the head. Used by the garden's
## dinos (dino.gd) and by racers (racer.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const MOVES := ["Leg", "Wing", "Eye", "Squint", "Wobble", "Frown", "Mouth_"]   # parts on the body


## How far the head goes. It only moves, so faces and hats keep their shape.
static func move() -> Vector3:
	var G: Dictionary = Tune.GROWN
	return Vector3(0, (G.HEAD_AT[0] + G.LEG + G.NECK) / G.HEAD - G.HEAD_AT[0], (G.HEAD_AT[1] + G.LONG * 0.5) / G.HEAD - G.HEAD_AT[1])


static func _s(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


## Where a point on the baby's body is once it's all grown (model space).
static func at(p: Vector3) -> Vector3:
	var G: Dictionary = Tune.GROWN
	var t := clampf((0.12 - p.z) / 0.38, 0.0, 1.0)
	t = lerpf(t, t * t * (3.0 - 2.0 * t), 0.6)
	var q: Vector3 = Vector3(p.x * (1.0 + (G.WIDE - 1.0) * (1.0 - _s(0.60, 0.84, p.y))),
		p.y + G.LEG * _s(0.05, 0.28, p.y) + G.NECK * _s(0.60, 0.88, p.y) * (_s(-0.12, 0.12, p.z) if p.y < 0.8 else 1.0),
		p.z - G.LONG * t * (1.0 - _s(0.68, 0.92, p.y)) + G.LONG * 0.5) / G.HEAD
	return q.lerp(p + move(), maxf(_s(0.78, 0.92, p.y), _s(0.42, 0.58, p.z) * _s(0.66, 0.76, p.y)))


## The same for a point on the tail, from where the tail joins.
static func tail(p: Vector3) -> Vector3:
	var G: Dictionary = Tune.GROWN
	var ax := Vector3(0, G.TAIL_TO[0], G.TAIL_TO[1])
	var l := ax.length()
	ax /= l
	var n := Vector3(0, -ax.z, ax.y)
	var t := p.dot(ax) / l
	var mid := ax * l * t
	var goes := ax * l * float(G.TAIL[0]) * t - n * float(G.TAIL[1]) * sin(PI * clampf(t, 0.0, 1.0)) if t > 0.0 else mid
	return (goes + (p - mid) * (1.0 + float(G.TAIL[2]) * _s(0.0, 0.5, t))) / G.HEAD


## How much bigger its legs are.
static func legs(g: float) -> Vector3:
	var G: Dictionary = Tune.GROWN
	return Vector3.ONE.lerp(Vector3(G.THICK, (G.HIP + G.LEG) / G.HIP, G.THICK) / G.HEAD, g)


## Puts each part's resting place where it is that far grown (`base`: where
## parts rest on a baby). Gives how far each has moved.
static func place(parts: Dictionary, base: Dictionary, rest: Dictionary, g: float) -> Dictionary:
	var by := {}
	for n: String in base:
		var from: Vector3 = base[n].origin
		if n == "TailBall" or n == "TailHeart":
			rest[n] = Transform3D(base[n].basis.scaled(Vector3.ONE * lerpf(1.0, Tune.GROWN.BALL / Tune.GROWN.HEAD, g)), from.lerp(tail(from), g))
		elif n == "Tail" or MOVES.any(func(q): return n.begins_with(q)):
			by[n] = (at(from) - from) * g
			rest[n] = Transform3D(rest[n].basis, from + by[n])
	if parts.has("Tail"):
		shape(parts["Tail"], "grown", g)
		for c in parts["Tail"].get_children():
			shape(c, "grown", g)   # (a dragon's spines along it)
	return by


static func shape(mi: Node, key: String, value: float) -> void:
	if mi is MeshInstance3D and mi.mesh:
		var i: int = mi.find_blend_shape_by_name(key)
		if i >= 0:
			mi.set_blend_shape_value(i, value)


## The sleepy curl of a dino that far grown (Tune.CURL's names).
static func curl(c: Dictionary, g: float) -> Dictionary:
	var m := move() * g
	var out := c.duplicate()
	out.PIVOT_Y = c.PIVOT_Y - m.z
	out.DROP = c.DROP + Tune.GROWN.CHIN * g
	out.SINK = c.SINK + ((Tune.GROWN.HIP + Tune.GROWN.LEG) / Tune.GROWN.HEAD - Tune.GROWN.HIP) * g
	out.PLANE = c.PLANE.duplicate()
	out.PLANE[0] -= m.z
	out.PLANE[1] += m.y
	out.GROWN = g
	return out
