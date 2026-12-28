extends SceneTree
## Makes the bandanas and scarves dinos wear while they lie down and sleep:
## models/naps/<model>_<bandana|scarf>.res (shown by scripts/gear.gd, `nap`).
## Each is cut out of the dino's own skin: the pattern (`KINDS`, `FITS`) is laid out round the
## neck of the standing dino, and that patch of skin is lifted off it a little. So
## it folds wherever the skin folds, and a cheek simply lies on top of it: nothing
## can poke through. Run again after changing a dino's body or how it curls up:
## godot --headless --path godot --script res://tools/bake_naps.gd -- --check
## (add --only=triceratops for just that one)

const FINE := 0.03        # m: the skin is cut into pieces no bigger than this
const EDGE := 0.024       # m: how far in from its edge the cloth is at its full thickness…
const RIM := 0.5          # …and this much of it at the very edge, which then turns down into the skin
const UNDER := -0.015     # m: that's this deep
const REACH := 0.14       # m: closer than this, a cheek (or a fold of skin) presses the cloth flat
const CALM := 8           # rounds of smoothing (cloth doesn't crease as sharply as squashed skin)
const OVER := 0.045       # m: over a sweater it's this much further out
const MODELS := ["blob", "triceratops", "run_dino", "swim_dino", "flyno"]
# half: half the band's width; long: how far its point or end hangs down; thick: how far it's lifted off
# the skin (hang: its point or end); slide: how far round toward the open side its point or knot
# sits (radians); stripe: how wide a stripe is. (Meters.)
const KINDS := {
	"bandana": {"half": 0.045, "long": 0.29, "thick": 0.034, "hang": 0.020, "slide": -0.22, "stripe": 0.0},
	"scarf": {"half": 0.062, "long": 0.36, "thick": 0.050, "hang": 0.036, "slide": -0.42, "stripe": 0.085},
}
# Where on each dino: at: how far up the neck from where it bends (m); dip: how much lower it hangs at the
# throat; out: nothing further from the middle of the neck than this is neck (a frill), but at the throat.
const FIT := {"at": -0.05, "dip": 0.045, "out": 0.62}
const FITS := {"triceratops": {"out": 0.42}, "swim_dino": {"at": 0.12, "dip": 0.0}, "run_dino": {"at": -0.03}}
# Where a second evolution stretches the neck too much for that, asleep, the band sits on other skin: this much
# lower down (m), and this much of its width; and it's wound round the neck there (`_wound`).
const LOWER := {"swim_dino": {"lean_swim": [0.06, 0.8]}}
const AROUND := 0.3       # m: about how far the skin is from the middle of the neck

var plane: Array
var P := {}
var kind := ""
var lower := {}
var spots := []           # every point of the cloth: {src: [3 points of the skin], w: how much of each, at: standing, f: how far in from the edge}
var at := {}
var faces := []           # [three spots, 1 for a scarf's hanging end]
var line := []            # the middle of the band as it lies asleep, all the way round…
var ring := []            # …how far along it each of those points is (m)
var flat := []            # where each point of the cloth is with the cloth laid out flat (_lay_flat)
var skin_ix: PackedInt32Array


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var Tune = load("res://scripts/tune.gd")
	DirAccess.make_dir_recursive_absolute("res://models/naps")
	var only := Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--only=")).map(func(a): return a.trim_prefix("--only="))
	for model: String in MODELS.filter(func(m): return only.is_empty() or m in only):
		var curl: Dictionary = Tune.CURL.duplicate()
		curl.merge(Tune.SPECIES[model].get("curl", {}), true)
		plane = curl.PLANE
		lower = LOWER.get(model, {})
		var root: Node = load("res://models/%s.glb" % model).instantiate()
		var body: MeshInstance3D = root.find_child("Body", true, false)
		for k: String in KINDS:
			kind = k
			P = KINDS[k].merged(FIT).merged(FITS.get(model, {}), true)
			var mesh := _cut(body.mesh)
			ResourceSaver.save(mesh, "res://models/naps/%s_%s.res" % [model, k], ResourceSaver.FLAG_COMPRESS)
		root.free()
	quit()


# ---- The pattern ----

## A point on the standing dino: [round the neck (radians, 0 = the throat), up along it, out from its middle].
func _where(p: Vector3) -> Vector3:
	var q := Vector3(p.x, -p.z - plane[0], p.y - plane[1])   # (the models' own axes: z up, facing -y)
	var up := Vector3(0, plane[2], plane[3]).normalized()
	var t := q.dot(up)
	var r := q - up * t
	return Vector3(atan2(r.x, r.dot(Vector3(0, -up.z, up.y))), t, r.length())


## …and on the cloth: [along the band from the knot (radians), down from the band's middle (m)].
func _on(p: Vector3) -> Vector2:
	var w := _where(p)
	return Vector2(wrapf(w.x - P.slide, -PI, PI), P.at - P.dip * (0.5 + 0.5 * cos(w.x)) - w.y)


## How far in from the cloth's edge a point is (minus: outside it).
func _inside(p: Vector3) -> float:
	var c := _on(p)
	var u := c.x * AROUND
	var f: float = P.half - absf(c.y)
	if absf(c.x) < 1.6:
		if kind == "bandana":
			f = maxf(f, minf(c.y + P.half, (P.long - c.y) * 0.62 - absf(u) * 0.72))
		else:
			f = maxf(f, minf(minf(c.y + P.half, P.long - c.y), 0.066 + 0.03 * clampf(c.y, 0.0, 1.0) - absf(u)))
	var w := _where(p)
	return minf(f, lerpf(FIT.out, P.out, smoothstep(0.7, 1.3, absf(w.x))) - w.z)   # (a frill is at the sides and back: the chest may stick out)


## The middle of the band as it lies asleep.
func _measure(stand: PackedVector3Array, sleep: PackedVector3Array) -> void:
	const N := 32
	var sums := []
	for i in N:
		sums.append([Vector3.ZERO, 0])
	for i in stand.size():
		var c := _on(stand[i])
		if absf(c.y) < P.half and _where(stand[i]).z < P.out:
			var s: Array = sums[int(roundf(fposmod(c.x, TAU) / TAU * N)) % N]
			s[0] += sleep[i]
			s[1] += 1
	line = []
	for i in N:
		var j := 0
		while sums[posmod(i + j, N)][1] == 0:   # (all frill on that side: the nearest neck there is)
			j = -j if j > 0 else 1 - j
		line.append(sums[posmod(i + j, N)][0] / sums[posmod(i + j, N)][1])
	for go in 3:
		line = range(N).map(func(i): return line[i] * 0.5 + (line[i - 1] + line[(i + 1) % N]) * 0.25)
	ring = [0.0]
	for i in N:
		ring.append(ring[-1] + line[i].distance_to(line[(i + 1) % N]))


## Where each point is with the cloth laid out flat, going by how it lies asleep: [how far
## along the band from the knot, how far down from its middle] (m). So the shader's stripes
## come out straight across and as wide as each other, and its dots round.
func _lay_flat(calm: Array, near: Array) -> void:
	var n := line.size()
	flat = []
	for i in spots.size():
		var p: Vector3 = calm[1][i]
		var c := _on(spots[i].at)
		var g := int(roundf(fposmod(c.x, TAU) / TAU * n))
		var best := INF
		var got := Vector2.ZERO
		for k in range(g - 4, g + 4):
			var a: Vector3 = line[posmod(k, n)]
			var b: Vector3 = line[posmod(k + 1, n)]
			var on := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			var d := p.distance_to(a.lerp(b, on))
			if d < best:
				best = d
				got = Vector2(lerpf(ring[posmod(k, n)], ring[posmod(k, n) + 1], on) + floorf(float(k) / n) * ring[-1], d * signf(c.y))
		flat.append(got)
	for go in 30:   # (what hangs down needs more of it: which bit of the band is nearest changes suddenly there)
		flat = range(flat.size()).map(func(i):
			if go >= 6 and _on(spots[i].at).y < P.half:
				return flat[i]
			var sum: Vector2 = flat[i]
			for j: int in near[i]:
				sum += Vector2(flat[i].x + wrapf(flat[j].x - flat[i].x, -ring[-1] / 2, ring[-1] / 2), flat[j].y)
			return sum / (near[i].size() + 1))


## How far a point is from the knot (minus: inside it).
func _in_knot(i: int) -> float:
	return Vector2(wrapf(flat[i].x, -ring[-1] / 2, ring[-1] / 2) / 0.066, (flat[i].y - 0.004) / 0.068).length() - 1.0


# ---- Cutting it out ----

func _cut(skin: ArrayMesh) -> ArrayMesh:
	spots = []
	at = {}
	faces = []
	var stand := _shaped(skin, {})
	var names := range(skin.get_blend_shape_count()).map(func(i): return String(skin.get_blend_shape_name(i)))
	_measure(stand[0], _shaped(skin, {"curl": 1.0})[0])
	skin_ix = skin.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var ix: PackedInt32Array = skin.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var tri := []
		for k in 3:
			var w := Vector3.ZERO
			w[k] = 1.0
			tri.append({"at": stand[0][ix[i + k]], "w": w})
		if tri.any(func(c): return _inside(c.at) > -0.09):
			_split([ix[i], ix[i + 1], ix[i + 2]], tri, 0)

	_turn_down()

	# How each of the body's shapes changes it, worked out afresh for each one.
	var near := []
	for i in spots.size():
		near.append({})
	for i in spots.size():
		if spots[i].has("top"):
			near[i] = near[spots[i].top]   # (it goes along with the edge above it)
	for f in faces:
		if f[0].any(func(i): return spots[i].has("top")):
			continue
		for e in 3:
			near[f[0][e]][f[0][(e + 1) % 3]] = true
			near[f[0][(e + 1) % 3]][f[0][e]] = true
	_lay_flat(_calmed(_shaped(skin, {"curl": 1.0}), near), near)
	var base := _lift(_shaped(skin, {}), near, 0.0)
	var asleep := _lift(_shaped(skin, {"curl": 1.0}), near, 0.0)
	var shapes := {"curl": _less(asleep, base)}
	shapes["over"] = _less(_lift(_shaped(skin, {"curl": 1.0}), near, OVER), asleep)
	for n: String in ["power", "run", "swim", "fly"]:
		if n in names:
			shapes[n] = _less(_lift(_shaped(skin, {"curl": 1.0, n: 1.0}), near, 0.0), asleep)
	var lies := {"curl": 1.0}
	var before := asleep
	if "grown" in names:
		shapes["grown"] = _less(_lift(_shaped(skin, {"grown": 1.0}), near, 0.0), base)
		var both := _lift(_shaped(skin, {"curl": 1.0, "grown": 1.0, "grown_curl": 1.0}), near, 0.0)
		shapes["grown_curl"] = _less(_less(both, asleep), shapes.grown)
		lies = {"curl": 1.0, "grown": 1.0, "grown_curl": 1.0}
		before = both
	for n: String in ["lean_swim", "lean_fly", "lean_run", "lean_power"]:   # (second evolutions, asleep; a blob's go on top of being grown)
		if n in names:
			var own := spots
			if lower.has(n):
				spots = _lowered(stand[0], lower[n][0], lower[n][1])
			shapes[n] = _less(_lift(_shaped(skin, lies.merged({n: 1.0, n + "_curl": 1.0})), near, 0.0, lower.has(n)), before)
			spots = own
	var drop := spots.map(func(s): return _on(s.at).y)   # (how far down the hanging end)
	for go in CALM:
		drop = range(drop.size()).map(func(i): return near[i].keys().reduce(func(sum, j): return sum + drop[j], drop[i]) / (near[i].size() + 1))
	return _build(base, shapes, drop)


## The same cloth on other skin of the standing dino: this much lower round its neck, its band this much as wide.
func _lowered(stand: PackedVector3Array, by: float, wide: float) -> Array:
	var up := Vector3(0, plane[2], plane[3]).normalized()
	var ahead := Vector3(0, -up.z, up.y)
	var out := []
	var rows := {}   # (which triangles are how far up the neck, by the centimeter)
	for i in range(0, skin_ix.size(), 3):
		var highs := [0, 1, 2].map(func(k): return _where(stand[skin_ix[i + k]]).y)
		for row in range(floori(highs.min() * 100.0), floori(highs.max() * 100.0) + 1):
			rows.get_or_add(row, PackedInt32Array()).append(i)
	for s: Dictionary in spots:
		var w := _where(s.at)
		var y := _on(s.at).y
		var t: float = w.y - by + (clampf(y, -P.half, P.half)) * (1.0 - wide)
		var mid := up * t + Vector3(0, plane[0], plane[1])
		var way := ahead * cos(w.x) + Vector3(sin(w.x), 0, 0)
		var from := Vector3(mid.x, mid.z, -mid.y)   # (back to the game's axes)
		var to := Vector3(way.x, way.z, -way.y)
		var far := -1.0
		var got: Dictionary = s
		for i: int in rows.get(floori(t * 100.0), PackedInt32Array()):
			var a := stand[skin_ix[i]]
			var b := stand[skin_ix[i + 1]]
			var c := stand[skin_ix[i + 2]]
			var hit = Geometry3D.ray_intersects_triangle(from, to, a, b, c)
			if hit != null and from.distance_to(hit) > far and from.distance_to(hit) < P.out:
				far = from.distance_to(hit)
				var k := Geometry3D.get_triangle_barycentric_coords(hit, a, b, c)
				got = s.merged({"src": [skin_ix[i], skin_ix[i + 1], skin_ix[i + 2]], "w": k}, true)
		out.append(got)
	return out


## The body's skin with these shapes on: [points, normals].
func _shaped(skin: ArrayMesh, on: Dictionary) -> Array:
	var arr := skin.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX].duplicate()
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL].duplicate()
	var all := skin.surface_get_blend_shape_arrays(0)
	assert(skin.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED)
	for n: String in on:
		for i in skin.get_blend_shape_count():
			if skin.get_blend_shape_name(i) == n:
				for v in pos.size():
					pos[v] += (all[i][Mesh.ARRAY_VERTEX][v] - arr[Mesh.ARRAY_VERTEX][v]) * float(on[n])
					nor[v] += (all[i][Mesh.ARRAY_NORMAL][v] - arr[Mesh.ARRAY_NORMAL][v]) * float(on[n])
	return [pos, nor]


## Cuts a triangle of skin smaller and smaller, then along the pattern's edges.
func _split(src: Array, tri: Array, deep: int) -> void:
	var big := 0
	for e in range(1, 3):
		if _long(tri, e) > _long(tri, big) + 1e-6:
			big = e
	if _long(tri, big) > FINE and deep < 8:
		var a: Dictionary = tri[big]
		var b: Dictionary = tri[(big + 1) % 3]
		var c: Dictionary = tri[(big + 2) % 3]
		var m := _between(a, b, 0.5)
		_split(src, [a, m, c], deep + 1)
		_split(src, [m, b, c], deep + 1)
		return
	var inside: Array = _divide(tri, func(c): return _inside(c.at))[0]
	if inside.size() < 3:
		return
	if P.stripe <= 0.0:
		_add(src, inside, 0.0)
		return
	var parts := _divide(inside, func(c): return _on(c.at).y - P.half)
	_add(src, parts[1], 0.0)
	_add(src, parts[0], 1.0)


func _long(tri: Array, e: int) -> float:
	return tri[e].at.distance_to(tri[(e + 1) % 3].at)


func _between(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	return {"at": a.at.lerp(b.at, k), "w": a.w.lerp(b.w, k)}


func _middle(poly: Array) -> Vector3:
	var m := Vector3.ZERO
	for c in poly:
		m += c.at
	return m / poly.size()


## A shape cut in two along where `f` is 0: [where it's more, where it's less].
func _divide(poly: Array, f: Callable) -> Array:
	var more := []
	var less := []
	for i in poly.size():
		var a: Dictionary = poly[i]
		var b: Dictionary = poly[(i + 1) % poly.size()]
		var fa: float = f.call(a)
		var fb: float = f.call(b)
		if fa >= 0.0:
			more.append(a)
		if fa <= 0.0:
			less.append(a)
		if fa * fb < 0.0:
			var m := _between(a, b, fa / (fa - fb))
			more.append(m)
			less.append(m)
	return [more, less]


func _add(src: Array, poly: Array, part: float) -> void:
	var ids := []
	for c: Dictionary in poly:
		var key := Vector3i((c.at * 1000.0).round())
		if not at.has(key):
			at[key] = spots.size()
			spots.append({"src": src, "w": c.w, "at": c.at, "f": maxf(0.0, _inside(c.at))})
		if ids.is_empty() or ids[-1] != at[key]:
			ids.append(at[key])
	for k in range(1, ids.size() - 1):
		if ids[0] != ids[k] and ids[k] != ids[k + 1] and ids[0] != ids[k + 1]:
			faces.append([[ids[0], ids[k], ids[k + 1]], part])


## Along its edges the cloth turns down into the skin, so it looks as thick as it is.
func _turn_down() -> void:
	var once := {}
	for f in faces:
		for e in 3:
			var a: int = f[0][e]
			var b: int = f[0][(e + 1) % 3]
			if once.has(Vector2i(b, a)):
				once.erase(Vector2i(b, a))
			else:
				once[Vector2i(a, b)] = f[1]
	var low := {}
	for e: Vector2i in once:
		for i in [e.x, e.y]:
			spots[i].f = 0.0
			if not low.has(i):
				low[i] = spots.size()
				spots.append({"src": spots[i].src, "w": spots[i].w, "at": spots[i].at, "f": 0.0, "top": i})
		faces.append([[e.y, e.x, low[e.x]], once[e]])
		faces.append([[e.y, low[e.x], low[e.y]], once[e]])


# ---- Lifting it off the skin ----

## How far off the skin each point may be: not through a cheek that lies there.
func _room(skin: Array, pos: PackedVector3Array, nor: PackedVector3Array) -> PackedFloat32Array:
	const CELL := 0.07
	var cells := {}
	for i in range(0, skin_ix.size(), 3):
		var a: Vector3 = skin[0][skin_ix[i]]
		var b: Vector3 = skin[0][skin_ix[i + 1]]
		var c: Vector3 = skin[0][skin_ix[i + 2]]
		var lo := Vector3i((a.min(b).min(c) / CELL).floor())
		var hi := Vector3i((a.max(b).max(c) / CELL).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var k := Vector3i(x, y, z)
					if not cells.has(k):
						cells[k] = PackedInt32Array()
					cells[k].append(i)
	var out := PackedFloat32Array()
	for i in pos.size():
		var from := pos[i] + nor[i] * 0.004
		var best := REACH
		var room := 1.0
		var seen := {}
		for step in 8:
			var k := Vector3i(((from + nor[i] * REACH * step / 7.0) / CELL).floor())
			for tri: int in cells.get(k, PackedInt32Array()):
				if seen.has(tri):
					continue
				seen[tri] = true
				var a: Vector3 = skin[0][skin_ix[tri]]
				var b: Vector3 = skin[0][skin_ix[tri + 1]]
				var c: Vector3 = skin[0][skin_ix[tri + 2]]
				var hit = Geometry3D.ray_intersects_triangle(from, nor[i], a, b, c)
				if hit == null or from.distance_to(hit) >= best:
					continue
				best = from.distance_to(hit)
				room = best * 0.6
		out.append(room)
	return out


## The patch of skin, smoothed: [as it was, smoothed, which way is out].
func _calmed(skin: Array, near: Array) -> Array:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	for s in spots:
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for k in 3:
			p += skin[0][s.src[k]] * s.w[k]
			n += skin[1][s.src[k]].normalized() * s.w[k]
		pos.append(p)
		nor.append(n.normalized())
	var was := pos.duplicate()
	for go in CALM:
		var np := pos.duplicate()
		var nn := nor.duplicate()
		for i in spots.size():
			var edge: bool = spots[i].f < 0.001
			var sum := Vector3.ZERO
			var turn := nor[i]
			var many := 0
			for j: int in near[i]:
				if edge and spots[j].f >= 0.001:   # (its edge is smoothed along itself)
					continue
				sum += pos[j]
				turn += nor[j]
				many += 1
			if many > 0:
				np[i] = pos[i].lerp(sum / many, 0.55)
				nn[i] = turn.normalized()
		pos = np
		nor = nn
	return [was, pos, nor]


## The patch wound round the sleeping neck itself, as wide as it really is, for where the skin is squeezed or stretched
## too much to follow (a long neck lying down): like `_calmed`.
func _wound(skin: Array, near: Array) -> Array:
	const N := 48
	const STEP := 0.01
	var hull := PackedVector3Array()
	for i in skin_ix:
		hull.append(skin[0][i])
	var whole := TriangleMesh.new()
	whole.create_from_faces(hull)
	# The middle of the band, all the way round, and which way the neck goes there.
	var lies: PackedVector3Array = _calmed(skin, near)[0]
	var sums := range(N).map(func(_i): return [Vector3.ZERO, 0.0])
	for i in spots.size():
		var c := _on(spots[i].at)
		if absf(c.y) < P.half and not spots[i].has("top"):
			var x := fposmod(c.x, TAU) / TAU * N
			for k in range(-2, 3):
				var g := exp(-pow(floorf(x) + k - x, 2.0))
				sums[posmod(int(x) + k, N)][0] += lies[i] * g
				sums[posmod(int(x) + k, N)][1] += g
	var round_it := sums.map(func(q): return q[0] / q[1])
	for go in 12:
		round_it = range(N).map(func(i): return round_it[i] * 0.5 + (round_it[i - 1] + round_it[(i + 1) % N]) * 0.25)
	var evenly := []   # (as far apart as each other, from the knot: the cloth's flat pattern, `flat`, goes round it)
	var long := 0.0
	for i in N:
		long += round_it[i].distance_to(round_it[(i + 1) % N])
	var at_i := 0
	var gone := 0.0
	for k in N:
		while gone + round_it[at_i % N].distance_to(round_it[(at_i + 1) % N]) < long * k / N:
			gone += round_it[at_i % N].distance_to(round_it[(at_i + 1) % N])
			at_i += 1
		var a: Vector3 = round_it[at_i % N]
		var b: Vector3 = round_it[(at_i + 1) % N]
		evenly.append(a.lerp(b, (long * k / N - gone) / a.distance_to(b)))
	round_it = evenly
	var mid: Vector3 = round_it.reduce(func(a, b): return a + b) / N
	var along := Vector3.ZERO
	for i in N:
		along += (round_it[i] - mid).cross(round_it[(i + 1) % N] - mid)
	along = along.normalized()
	var chest := Vector3.ZERO   # (toward its body)
	var many := 0
	for i in spots.size():
		if _on(spots[i].at).y > P.half + 0.05:
			chest += lies[i]
			many += 1
	if along.dot(chest / many - mid) < 0.0:
		along = -along
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	for i in spots.size():
		var c := Vector2(flat[i].x, _on(spots[i].at).y)
		var x: float = fposmod(c.x, ring[-1]) / ring[-1] * N
		var p: Vector3 = round_it[int(x) % N].lerp(round_it[(int(x) + 1) % N], x - floorf(x))
		var n := ((p - mid) - along * (p - mid).dot(along)).normalized()
		var left := absf(c.y)
		var way := along * signf(c.y)
		while true:   # (from the middle of the band down, or up, over the skin)
			var hit := whole.intersect_ray(p + n * 0.13, -n)
			if not hit.is_empty() and hit.position.distance_to(p) < 0.13:
				p = hit.position
				n = n.lerp(hit.normal * signf(hit.normal.dot(n)), 0.12).normalized()
			if left <= 0.0:
				break
			var go := minf(STEP, left)
			way = (way - n * way.dot(n)).normalized()
			p += way * go
			left -= go
		pos.append(p)
		nor.append(n)
	var was := pos.duplicate()
	for go in CALM:
		var np := pos.duplicate()
		var nn := nor.duplicate()
		for i in spots.size():
			var edge: bool = spots[i].f < 0.001
			var sum := Vector3.ZERO
			var turn := nor[i]
			var by := 0
			for j: int in near[i]:
				turn += nor[j]
				if not edge or spots[j].f < 0.001:
					sum += pos[j]
					by += 1
			np[i] = pos[i].lerp(sum / by, 0.5) if by > 0 else pos[i]
			nn[i] = turn.normalized()
		pos = np
		nor = nn
	return [was, pos, nor]


func _lift(skin: Array, near: Array, further: float, wound := false) -> PackedVector3Array:
	var calm := _wound(skin, near) if wound else _calmed(skin, near)
	var was: PackedVector3Array = calm[0]
	var pos: PackedVector3Array = calm[1]
	var nor: PackedVector3Array = calm[2]
	var room := _room(skin, was, nor)
	if wound:
		room.fill(1.0)
	var ups := PackedFloat32Array()
	for i in spots.size():
		var s: Dictionary = spots[i]
		var c := _on(s.at)
		var hangs: float = smoothstep(P.half - 0.012, P.half + 0.012, c.y)   # (the band is a fold, thicker than what hangs from it)
		var up: float = lerpf(P.thick, P.hang, hangs) * lerpf(RIM, 1.0, sqrt(minf(1.0, s.f / EDGE)))
		if P.stripe > 0.0:
			var k := _in_knot(i)
			up += 0.026 * smoothstep(0.02, -0.2, k) + 0.034 * smoothstep(0.0, -1.0, k)
		ups.append(minf(up + further, room[i]))
	for go in 4:   # (pressed flat bit by bit, not all at once)
		var next := ups.duplicate()
		for i in spots.size():
			var sum := 0.0
			for j: int in near[i]:
				sum += ups[j]
			next[i] = minf(ups[i], sum / near[i].size() + 0.006)
		ups = next
	var moves := PackedVector3Array()
	for i in spots.size():
		moves.append(nor[i] * (ups[i] + maxf(0.0, (was[i] - pos[i]).dot(nor[i]))))   # (never under the skin it's cut from)
	for go in 4:   # (deep in a fold it would fray, lifted every which way)
		var next := moves.duplicate()
		for i in spots.size():
			var sum := Vector3.ZERO
			for j: int in near[i]:
				sum += moves[j]
			next[i] = moves[i].lerp(sum / near[i].size(), 0.5)
		moves = next
	for i in spots.size():
		pos[i] += nor[i] * UNDER if spots[i].has("top") else moves[i]
	return pos


func _less(a: PackedVector3Array, b: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in a.size():
		out.append(a[i] - b[i])
	return out


# ---- The model ----

func _normals(pos: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(pos.size())
	for f in faces:
		var n: Vector3 = (pos[f[0][2]] - pos[f[0][0]]).cross(pos[f[0][1]] - pos[f[0][0]])
		for i: int in f[0]:
			out[i] += n
	for i in out.size():
		out[i] = out[i].normalized() if out[i].length() > 1e-9 else Vector3.UP
	return out


func _build(base: PackedVector3Array, shapes: Dictionary, drop: Array) -> ArrayMesh:
	var ids := {}
	var from := []
	var index := PackedInt32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var many := maxf(2.0, roundf(ring[-1] / maxf(P.stripe, 0.01) / 2.0) * 2.0)
	for f in faces:
		var x0: float = flat[f[0][0]].x
		for i: int in f[0]:
			var x: float = x0 + wrapf(flat[i].x - x0, -ring[-1] / 2, ring[-1] / 2)   # (some go on past where the band meets itself)
			var key := Vector3i(i, int(f[1]), int(roundf((x - flat[i].x) / ring[-1])))
			if not ids.has(key):
				ids[key] = from.size()
				from.append(i)
				colors.append(Color(0, 0, 0, 1))
				if P.stripe <= 0.0:   # (meters)
					uvs.append(Vector2(x, -flat[i].y))
				else:   # (which stripe, and how far from the knot; the knot is in the middle of a stripe)
					uvs.append(Vector2(drop[i] / P.stripe if f[1] > 0.5 else x / ring[-1] * many + 0.5, _in_knot(i)))
			index.append(ids[key])
	var pick := func(all: PackedVector3Array) -> PackedVector3Array:
		return PackedVector3Array(from.map(func(i): return all[i]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pick.call(base)
	arr[Mesh.ARRAY_NORMAL] = pick.call(_normals(base))
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var more := []
	for n: String in shapes:
		mesh.add_blend_shape(n)
		var pos := base.duplicate()
		for i in pos.size():
			pos[i] += shapes[n][i]
		var b := []
		b.resize(3)
		b[Mesh.ARRAY_VERTEX] = pick.call(pos)
		b[Mesh.ARRAY_NORMAL] = pick.call(_normals(pos))
		more.append(b)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, more)
	print("%s: %d points, %d triangles, %s" % [kind, from.size(), faces.size(), shapes.keys()])
	return mesh
