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
static var bridges: Array = []   # each: x, z, half_length, rise, angle (degrees: 0 along x), model
static var loaded := ""

const MAIN := 0
const ISLAND := 1


## Reads a garden's map (models/garden_layout[_<id>].json, from
## make_models.py). Each garden has its own.
static func load_layout(id := "orchard") -> void:
	if loaded == id:
		return
	loaded = id
	var path := "res://models/garden_layout.json" if id == "orchard" else "res://models/garden_layout_%s.json" % id
	L = JSON.parse_string(FileAccess.get_file_as_string(path))
	roam = _pts(L.roam)
	river = _pts(L.get("river", []))
	creek = _pts(L.get("creek", []))
	bridges = L.get("bridges", [])


## The pond: its middle, and its water's half width (x) and depth (z).
## At the beach the sea is the pond: its "middle" is a swimming spot a
## little way out from the shore.
static func pond_center() -> Vector3:
	if has_sea():
		var n := sea_normal()
		var disk: Array = L.disk
		var c := Vector2(float(disk[0]), float(disk[1]))
		var shore := c + n * (float(L.sea.d) - c.dot(n))   # the shore's middle
		var p := shore + n * (float(L.sea.wet) + 3.0)
		return Vector3(p.x, 0, p.y)
	return Vector3(float(L.pond[0]), 0, float(L.pond[1]))


static func pond_radius() -> Vector2:
	if has_sea():
		return Vector2(5.0, 2.5)
	return Vector2(float(L.pond[2]) + 0.2, float(L.pond[3]) + 0.1)   # (the water reaches a little under the rim)


# ---- The beach's sea ----

static func has_sea() -> bool:
	return L.get("sea") != null


static func sea_normal() -> Vector2:
	return Vector2(float(L.sea.n[0]), float(L.sea.n[1])).normalized()


## How far out to sea p is (0 at the waterline; negative on the sand).
static func sea_depth(p: Vector3) -> float:
	return _flat(p).dot(sea_normal()) - float(L.sea.d) - float(L.sea.wet)


## A spot on the sand at the water's edge, near p.
static func shore_near(p: Vector3) -> Vector3:
	var q := _flat(p) - sea_normal() * (sea_depth(p) + 0.5)
	return clamp_to_lawn(Vector3(q.x, 0, q.y))


## A spot out in the sea for a swim: `along` m along the shore from the
## middle and `out` m out from the waterline (kept inside the disk).
static func sea_spot(along: float, out: float) -> Vector3:
	var n := sea_normal()
	var c := pond_center()
	var q := Vector2(c.x, c.z) + Vector2(-n.y, n.x) * along + n * (out - 3.0)   # (c is 3 m out)
	var disk: Array = L.disk
	var mid := Vector2(float(disk[0]), float(disk[1]))
	var r := float(disk[2]) - 2.0
	if q.distance_to(mid) > r:
		q = mid + (q - mid).normalized() * r
	return Vector3(q.x, 0, q.y)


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
	if has_sea():
		return sea_depth(p) > -margin
	var c := pond_center()
	var r := pond_radius()
	var dx := (p.x - c.x) / (r.x + margin)
	var dz := (p.z - c.z) / (r.y + margin)
	var f := pond_wobble(atan2(dz, dx * float(L.get("pond_sx", 1))))
	return dx * dx + dz * dz < f * f


## The nearest way out of the pond from p: a dry spot on its bank, never round
## the back of it, where the cliffs are.
static func bank_near(p: Vector3) -> Vector3:
	var c := pond_center()
	var a0 := atan2(maxf(p.z - c.z, -0.1 * pond_radius().y), p.x - c.x)
	for i in 13:
		var a := a0 + (i + 1) / 2 * (PI / 12.0) * (1.0 if i % 2 else -1.0)
		var dir := Vector3(cos(a), 0, sin(a))
		for k in range(4, 40):
			var q := c + dir * k * 0.2
			if not in_water(q, 0.4):
				if on_lawn(q):
					return q
				break
	return nearest_dry(p, 0.5)


## How much the pond's outline swells (> 1) or dips (< 1) at angle a round
## it (make_models.py's pond_wobble: it isn't a plain oval).
static func pond_wobble(a: float) -> float:
	var f := 1.0
	for w in L.get("pond_wobble", []):
		f += float(w[0]) * sin(float(w[1]) * a + float(w[2]))
	return f


## In the river, its pool or the creek (but not on a bridge).
static func in_stream(p: Vector3, margin := 0.0) -> bool:
	if on_bridge(p):
		return false
	var q := _flat(p)
	if river.size() > 1 and _path_info(q, river)[0] < float(L.river_half) + margin:
		return true
	var pool = L.get("pool")
	if pool and q.distance_to(Vector2(pool[0], pool[1])) < float(pool[2]) + margin:
		return true
	return creek.size() > 1 and _path_info(q, creek)[0] < float(L.creek_half) + margin


## In the little creek that feeds the pond.
static func in_creek(p: Vector3, margin := 0.0) -> bool:
	return creek.size() > 1 and _path_info(_flat(p), creek)[0] < float(L.creek_half) + margin


static func in_water(p: Vector3, margin := 0.0) -> bool:
	return in_pond(p, margin) or in_stream(p, margin)


# ---- Bridges and the island ----

## Where p is along a bridge (x: along the deck, -1..1 end to end; y: across, metres).
static func _on(b: Dictionary, p: Vector3) -> Vector2:
	var a := deg_to_rad(float(b.get("angle", 0.0)))
	var d := Vector2(p.x - float(b.x), p.z - float(b.z))
	var along := d.dot(Vector2(cos(a), sin(a)))
	var across := d.dot(Vector2(-sin(a), cos(a)))
	return Vector2(along / float(b.half_length), across)


static func bridge_at(p: Vector3, margin := 0.0) -> Dictionary:
	for b in bridges:
		var q := _on(b, p)
		if absf(q.y) < 0.95 + margin and absf(q.x) * float(b.half_length) < float(b.half_length) + margin:
			return b
	return {}


static func on_bridge(p: Vector3, margin := 0.0) -> bool:
	return not bridge_at(p, margin).is_empty()


## How high the ground is: bridges arch up over the water.
static func ground_height(p: Vector3) -> float:
	var b := bridge_at(p)
	if b.is_empty():
		return 0.0
	var u := clampf(_on(b, p).x, -1.0, 1.0)
	return float(b.rise) * (1.0 - u * u) + 0.06


## Which side of the river: the main lawn or the island (the back terrace
## in the hero garden). Gardens with no river are all main lawn.
static func side(p: Vector3) -> int:
	if river.size() < 2:
		return MAIN
	var b := bridge_at(p)
	if not b.is_empty():
		return side(_end(b, 1 if _on(b, p).x > 0.0 else -1))   # the side of the end it's nearer
	var s: float = _path_info(_flat(p), river)[1]
	return ISLAND if s * float(L.get("island_sign", -1)) > 0.0 else MAIN


static func _end(b: Dictionary, s: int) -> Vector3:
	var a := deg_to_rad(float(b.get("angle", 0.0)))
	var off := float(b.half_length) + 0.35
	return Vector3(float(b.x) + cos(a) * off * s, 0, float(b.z) + sin(a) * off * s)


## Where a dino steps onto a bridge from side `s`: the bridge whose ends
## make the shortest walk from `from` to `to`.
static func bridge_ends(s: int, from: Vector3, to: Vector3) -> Array:
	var best: Array = []
	var best_d := INF
	for b in bridges:
		var e0 := _end(b, 1)
		var e1 := _end(b, -1)
		if side(e0) == s:
			var t := e0
			e0 = e1
			e1 = t
		# e1 is on side s, e0 on the other.
		var d := from.distance_to(e1) + to.distance_to(e0)
		if d < best_d:
			best_d = d
			best = [e1, e0]
	return best


## Props dinos walk round (pillars, palms, the bell...).
static func in_block(p: Vector3, margin := 0.0) -> bool:
	for b in L.get("blocks", []):
		if Vector2(p.x - float(b[0]), p.z - float(b[1])).length() < float(b[2]) + margin:
			return true
	return false


# ---- The lawn ----

static func on_lawn(p: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(_flat(p), roam) and not in_block(p)


## Ground things can be put down on: anywhere inside the cliffs and on the
## disk, `margin` m in from their edges, out of the sea, not on a prop.
## (Wider than where dinos walk, `roam`, which leaves out some corners so
## their straight walks never cross the river.)
static func on_ground(p: Vector3, margin := 1.0) -> bool:
	var q := _flat(p)
	var cliff := _pts(L.get("cliff", []))
	if cliff.size() < 3 or not Geometry2D.is_point_in_polygon(q, cliff):
		return false
	for i in cliff.size():
		if Geometry2D.get_closest_point_to_segment(q, cliff[i], cliff[(i + 1) % cliff.size()]).distance_to(q) < margin:
			return false
	var disk: Array = L.disk
	if q.distance_to(Vector2(float(disk[0]), float(disk[1]))) > float(disk[2]) - margin:
		return false
	if has_sea() and sea_depth(p) > -margin * 0.5:
		return false
	return not in_block(p)


## How far p is from where dinos walk on its own side of the river (0 on it).
static func lawn_distance(p: Vector3) -> float:
	var q := _flat(p)
	if Geometry2D.is_point_in_polygon(q, roam):
		return 0.0
	return q.distance_to(_flat(lawn_edge_near(p)))


## The nearest point of where dinos walk to p, on p's side of the river
## (so nobody reaches across the water for it).
static func lawn_edge_near(p: Vector3) -> Vector3:
	var q := _flat(p)
	var s := side(p)
	var best := Vector2.INF
	for i in roam.size():
		var a := roam[i]
		var b := roam[(i + 1) % roam.size()]
		for k in 9:   # (a segment can run along both sides: check points along it)
			var c := Geometry2D.get_closest_point_to_segment(q, a.lerp(b, maxf(0.0, k / 8.0 - 0.07)), a.lerp(b, minf(1.0, k / 8.0 + 0.07)))
			var c3 := Vector3(c.x, 0, c.y)
			if side(c3) == s and not in_water(c3, 0.3) and (best == Vector2.INF or c.distance_to(q) < best.distance_to(q)):
				best = c
	if best == Vector2.INF:
		return clamp_to_lawn(p)
	best = best.move_toward(Vector2(0, -2), 0.3)
	return Vector3(best.x, 0, best.y)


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
