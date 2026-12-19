class_name GardenMap
extends RefCounted
## Where things are in the garden: the lawn dinos may walk on, the water
## (pond, river, plunge pool, creek), the island across the river and the
## bridge that reaches it. The shapes come from models/garden_layout.json,
## written by tools/make_models.py along with the land itself, so the game
## and the models always agree.

static var L := {}
static var roam := PackedVector2Array()
static var river := PackedVector2Array()
static var creek := PackedVector2Array()
static var bridge := {}

const MAIN := 0
const ISLAND := 1


static func load_layout() -> void:
	if not L.is_empty():
		return
	L = JSON.parse_string(FileAccess.get_file_as_string("res://models/garden_layout.json"))
	roam = _pts(L.roam)
	river = _pts(L.river)
	creek = _pts(L.creek)
	bridge = L.bridge


static func _pts(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in a:
		out.append(Vector2(p[0], p[1]))
	return out


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Distance from p to a path, and which side of it p is on (+ left, - right).
static func _path_info(p: Vector2, pts: PackedVector2Array) -> Array:
	var best := INF
	var sign := 1.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_to(q)
		if d < best:
			best = d
			var ab := b - a
			var ap := p - a
			sign = 1.0 if ab.x * ap.y - ab.y * ap.x >= 0.0 else -1.0
	return [best, sign]


# ---- Water ----

static func in_pond(p: Vector3, margin := 0.0) -> bool:
	var c: Vector3 = Tune.POND.CENTER
	var r: Vector2 = Tune.POND.RADIUS
	var dx := (p.x - c.x) / (r.x + margin)
	var dz := (p.z - c.z) / (r.y + margin)
	return dx * dx + dz * dz < 1.0


## In the river, its pool or the creek (but not on the bridge).
static func in_stream(p: Vector3, margin := 0.0) -> bool:
	if on_bridge(p):
		return false
	var q := _flat(p)
	if _path_info(q, river)[0] < float(L.river_half) + margin:
		return true
	var pool: Array = L.pool
	if q.distance_to(Vector2(pool[0], pool[1])) < float(pool[2]) + margin:
		return true
	return _path_info(q, creek)[0] < float(L.creek_half) + margin


static func in_water(p: Vector3, margin := 0.0) -> bool:
	return in_pond(p, margin) or in_stream(p, margin)


# ---- The bridge and the island ----

static func on_bridge(p: Vector3, margin := 0.0) -> bool:
	return absf(p.z - float(bridge.z)) < 0.95 + margin and absf(p.x - float(bridge.x)) < float(bridge.half_length) + margin


## How high the ground is: the bridge arches up over the river.
static func ground_height(p: Vector3) -> float:
	if not on_bridge(p):
		return 0.0
	var u := (p.x - float(bridge.x)) / float(bridge.half_length)
	return float(bridge.rise) * (1.0 - u * u) + 0.06


## Which side of the river: the main lawn or the island.
static func side(p: Vector3) -> int:
	if on_bridge(p):
		return ISLAND if p.x > float(bridge.x) else MAIN
	return ISLAND if _path_info(_flat(p), river)[1] < 0.0 else MAIN


## Where a dino steps onto the bridge from each side.
static func bridge_end(s: int) -> Vector3:
	var off := float(bridge.half_length) + 0.35
	return Vector3(float(bridge.x) + (off if s == ISLAND else -off), 0, float(bridge.z))


# ---- The lawn ----

static func on_lawn(p: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(_flat(p), roam)


## The nearest point inside the lawn's edge.
static func clamp_to_lawn(p: Vector3) -> Vector3:
	var q := _flat(p)
	if Geometry2D.is_point_in_polygon(q, roam):
		return Vector3(p.x, 0, p.z)
	var best := q
	var best_d := INF
	for i in roam.size():
		var c := Geometry2D.get_closest_point_to_segment(q, roam[i], roam[(i + 1) % roam.size()])
		if c.distance_to(q) < best_d:
			best_d = c.distance_to(q)
			best = c
	# A little way in from the edge.
	var center := Vector2(0, -2)
	best = best.move_toward(center, 0.15)
	return Vector3(best.x, 0, best.y)


## The nearest dry spot on the lawn (somewhere a dino set down in the river
## climbs out to).
static func nearest_dry(p: Vector3, margin := 0.4) -> Vector3:
	var start := clamp_to_lawn(p)
	if not in_water(start, margin):
		return start
	for r in range(1, 30):
		var radius := r * 0.3
		var best := Vector3.INF
		for k in 16:
			var a := k / 16.0 * TAU
			var q := start + Vector3(cos(a), 0, sin(a)) * radius
			if on_lawn(q) and not in_water(q, margin):
				if best == Vector3.INF or q.distance_to(p) < best.distance_to(p):
					best = q
		if best != Vector3.INF:
			return best
	return Vector3(0, 0, 2)
