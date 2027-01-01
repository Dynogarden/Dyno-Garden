extends SceneTree
## Builds the race plaza (scripts/plaza.gd): a garden square in Temple Terrace's
## marble, blue and gold among cherry trees, with the Stadium's archway, the
## Colosseum's porch and the golden egg's fountain. Everything that stands still
## is merged into a few painted pieces, and the soft shade in corners, under
## ledges and beneath the trees is worked out here and painted in (`_shade`), so
## all that detail costs a phone next to nothing. Saves models/plaza/square.scn.
## Run again after changing it:
## godot --headless --path godot --script res://tools/bake_plaza.gd -- --check
## Drafts: concepts/calm_arenas/.

const OUT := "res://models/plaza/square.scn"
const GRASS := Color(0.60, 0.86, 0.38)      # the Orchard's (make_models.py THEMES)
const MARBLE := Color("#ece2d0")
const STONE := Color("#ddd0ba")
const DEEP := Color("#c4b49b")
const GOLD := Color("#f6c650")
const BLUE := Color("#5b93d6")              # Temple Terrace's
const ROOF := Color("#f39a72")
const MINT := Color("#7fd8ac")              # the Stadium's
const LEMON := Color("#ffd865")             # the Colosseum's
const MOSS := Color("#7fc45a")
const PAVING := [Color("#e6d8c0"), Color("#dccbb0"), Color("#ecdfca"), Color("#e8cdb8")]
const PETALS := [Color("#f7afc6"), Color("#fbc6d6"), Color("#f39ab6")]
const MID := Vector3(0, 0, 2.2)             # the middle of the paving
const SHADE := Color(0.62, 0.53, 0.62)      # what the darkest corners are multiplied by

var faces: Array = []       # what's being built: [points, color]
var rng := RandomNumberGenerator.new()
var plants := {}            # kind -> where each stands (the game draws them there)


func _initialize() -> void:
	rng.seed = 11
	var top := Node3D.new()
	top.name = "Square"
	var total := 0
	var parts := {}
	for q in [["Stadium", _stadium], ["Colosseum", _colosseum], ["Egg", _egg], ["Set", _square], ["Back", _back]]:
		faces = []
		(q[1] as Callable).call()
		parts[q[0]] = faces
	_grove()
	parts["Lawn"] = _lawn()
	for id in parts:
		var hide := []
		var near := 0.6 if id in ["Stadium", "Colosseum", "Egg"] else 1.2
		if id == "Lawn":
			hide = _proxies()
			near = 9.0
		var mi := MeshInstance3D.new()
		mi.name = id
		mi.mesh = _mesh(parts[id], hide, near, id != "Back", 1.0 if id == "Set" else 0.5)
		top.add_child(mi)
		mi.owner = top
		var n := mi.mesh.get_faces().size() / 3
		total += n
		print(id, " ", n)
	top.set_meta("plants", plants)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/plaza"))
	var pack := PackedScene.new()
	pack.pack(top)
	print("saved: ", error_string(ResourceSaver.save(pack, OUT, ResourceSaver.FLAG_COMPRESS)), ", ", total, " triangles")
	top.free()
	quit()


# ---- Shapes ----

## A flat face, turned so it's seen from the `out` side.
func face(pts: Array, c: Color, out: Vector3) -> void:
	var n := Vector3.ZERO
	for i in range(1, pts.size() - 1):
		n += (pts[i + 1] - pts[0]).cross(pts[i] - pts[0])
	if n.dot(out) < 0.0:
		pts.reverse()
	faces.append([pts, c])


func add(f: Array, at := Vector3.ZERO, turn := 0.0, k := 1.0) -> void:
	faces.append_array(RaceShapes.moved(f, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at)))


## Whatever `build` makes, bent by `how` (point -> point).
func bent(build: Callable, how: Callable) -> void:
	var keep := faces
	faces = []
	build.call()
	for f in faces:
		f[0] = f[0].map(how)
	keep.append_array(faces)
	faces = keep


## A block of stone with its upper edges worn soft (they catch the light).
func stone(size: Vector3, at: Vector3, c: Color, soft := 0.03) -> void:
	var h := size * 0.5
	var y0 := at.y - h.y
	var y1 := at.y + h.y
	var ring := func(y: float, inset: float) -> Array:
		return [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(func(q): return Vector3(at.x + q[0] * (h.x - inset), y, at.z + q[1] * (h.z - inset)))
	var a: Array = ring.call(y0, 0.0)
	var b: Array = ring.call(y1 - soft, 0.0)
	var t: Array = ring.call(y1, soft)
	for i in 4:
		var j := (i + 1) % 4
		var out: Vector3 = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][i]
		face([a[i], a[j], b[j], b[i]], c, out)
		face([b[i], b[j], t[j], t[i]], c.lightened(0.5), out + Vector3.UP)
	face(t.duplicate(), c.lightened(0.12), Vector3.UP)
	face(a.duplicate(), c.darkened(0.1), Vector3.DOWN)


## A ledge along x whose edge is stepped, like a real cornice: rows of [height, how far out].
func ledge(x0: float, x1: float, z0: float, z1: float, y: float, rows: Array, c: Color) -> void:
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var tone := c.lightened(0.25) if b[1] < a[1] - 0.001 else (c if absf(b[1] - a[1]) < 0.001 else c.darkened(0.05))
		var p := func(r: Array, sx: int, sz: int) -> Vector3:
			return Vector3((x1 + r[1]) if sx > 0 else (x0 - r[1]), y + r[0], (z1 + r[1]) if sz > 0 else (z0 - r[1]))
		for q in [[-1, 1, 1, 1, Vector3.BACK], [1, 1, 1, -1, Vector3.RIGHT], [1, -1, -1, -1, Vector3.FORWARD], [-1, -1, -1, 1, Vector3.LEFT]]:
			face([p.call(a, q[0], q[1]), p.call(a, q[2], q[3]), p.call(b, q[2], q[3]), p.call(b, q[0], q[1])], tone, q[4] + Vector3.UP * (0.3 if b[1] < a[1] else -0.3))
	var t: Array = rows[-1]
	face([Vector3(x0 - t[1], y + t[0], z0 - t[1]), Vector3(x1 + t[1], y + t[0], z0 - t[1]), Vector3(x1 + t[1], y + t[0], z1 + t[1]), Vector3(x0 - t[1], y + t[0], z1 + t[1])], c.lightened(0.12), Vector3.UP)
	var u: Array = rows[0]
	face([Vector3(x0 - u[1], y + u[0], z0 - u[1]), Vector3(x1 + u[1], y + u[0], z0 - u[1]), Vector3(x1 + u[1], y + u[0], z1 + u[1]), Vector3(x0 - u[1], y + u[0], z1 + u[1])], c.darkened(0.1), Vector3.DOWN)


## A wall with a round archway through it, and its ring of wedge stones.
func arch(x0: float, x1: float, y0: float, y1: float, mid: float, half: float, spring: float, z0: float, z1: float, c: Color, ring := 0.0, ring_c := MARBLE, key := Color.TRANSPARENT, n := 10) -> void:
	var at := func(t: float, r: float) -> Vector2: return Vector2(mid - cos(t * PI) * r, spring + sin(t * PI) * r)
	for s in [[z1, Vector3.BACK], [z0, Vector3.FORWARD]]:
		var z: float = s[0]
		face([Vector3(x0, y0, z), Vector3(mid - half, y0, z), Vector3(mid - half, spring, z), Vector3(x0, spring, z)], c, s[1])
		face([Vector3(mid + half, y0, z), Vector3(x1, y0, z), Vector3(x1, spring, z), Vector3(mid + half, spring, z)], c, s[1])
		face([Vector3(x0, spring, z), Vector3(mid - half, spring, z), Vector3(mid - half, y1, z), Vector3(x0, y1, z)], c, s[1])
		face([Vector3(mid + half, spring, z), Vector3(x1, spring, z), Vector3(x1, y1, z), Vector3(mid + half, y1, z)], c, s[1])
		for i in n:
			var a: Vector2 = at.call(float(i) / n, half)
			var b: Vector2 = at.call(float(i + 1) / n, half)
			face([Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, y1, z), Vector3(a.x, y1, z)], c, s[1])
	for i in n:   # inside the arch
		var a: Vector2 = at.call(float(i) / n, half)
		var b: Vector2 = at.call(float(i + 1) / n, half)
		face([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)], c.darkened(0.04 + 0.04 * (i % 2)), Vector3(mid - a.x, spring - a.y - 0.01, 0))
	for s in [-1.0, 1.0]:
		face([Vector3(mid + s * half, y0, z0), Vector3(mid + s * half, y0, z1), Vector3(mid + s * half, spring, z1), Vector3(mid + s * half, spring, z0)], c.darkened(0.05), Vector3(-s, 0, 0))
	for q in [[x0, Vector3.LEFT], [x1, Vector3.RIGHT]]:
		face([Vector3(q[0], y0, z0), Vector3(q[0], y0, z1), Vector3(q[0], y1, z1), Vector3(q[0], y1, z0)], c, q[1])
	face([Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], c.lightened(0.1), Vector3.UP)
	if ring <= 0.0:
		return
	var m := 9
	for i in m:
		var g := 0.012
		var a := float(i) / m + g
		var b := float(i + 1) / m - g
		var is_key := i == m / 2 and key.a > 0.0
		var out := ring * (1.35 if is_key else 1.0)
		var z := z1 + (0.12 if is_key else 0.06)
		var t: Color = key if is_key else (ring_c if i % 2 else ring_c.darkened(0.05))
		var ia: Vector2 = at.call(a, half)
		var ib: Vector2 = at.call(b, half)
		var oa: Vector2 = at.call(a, half + out)
		var ob: Vector2 = at.call(b, half + out)
		var v := func(p: Vector2, d: float) -> Vector3: return Vector3(p.x, p.y, d)
		face([v.call(ia, z), v.call(ib, z), v.call(ob, z), v.call(oa, z)], t, Vector3.BACK)
		var up := Vector3((oa.x + ob.x) * 0.5 - mid, (oa.y + ob.y) * 0.5 - spring, 0)
		face([v.call(oa, z1), v.call(ob, z1), v.call(ob, z), v.call(oa, z)], t.lightened(0.3), up)
		face([v.call(ia, z1), v.call(ib, z1), v.call(ib, z), v.call(ia, z)], t.darkened(0.08), -up)
		var side := Vector3(oa.x - ob.x, oa.y - ob.y, 0)
		face([v.call(ia, z1), v.call(oa, z1), v.call(oa, z), v.call(ia, z)], t.darkened(0.05), side)
		face([v.call(ib, z1), v.call(ob, z1), v.call(ob, z), v.call(ib, z)], t.darkened(0.05), -side)
	for s in [-1.0, 1.0]:   # a band where the arch begins
		stone(Vector3(ring + 0.1, 0.11, z1 - z0 + 0.18), Vector3(mid + s * (half + ring * 0.5), spring - 0.06, (z0 + z1) * 0.5), ring_c)


## A fluted column with scrolls and a gold band, like Temple Terrace's.
func column(at: Vector3, h: float, r: float, vine := false) -> void:
	stone(Vector3(r * 3.1, 0.09, r * 3.1), at + Vector3(0, 0.045, 0), STONE)
	add(RaceShapes.lathe([[0.09, r * 1.38, MARBLE], [0.14, r * 1.45, MARBLE], [0.19, r * 1.3, STONE], [0.24, r * 1.12, MARBLE]], 12, 0.03), at)
	var n := 20
	var top := h - 0.34
	for i in n:   # the flutes: in and out all round
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		for k in 2:
			var y0: float = [0.24, 0.24 + (top - 0.24) * 0.45][k]
			var y1: float = [0.24 + (top - 0.24) * 0.45, top][k]
			var r0: float = [r, r * 0.98][k]
			var r1: float = [r * 0.98, r * 0.86][k]
			var c := MARBLE if i % 2 else DEEP.lerp(MARBLE, 0.55)
			var wa := 1.03 if i % 2 else 0.93
			var wb := 0.93 if i % 2 else 1.03
			var p := func(t: float, q: float, y: float) -> Vector3: return at + Vector3(cos(t) * q, y, sin(t) * q)
			face([p.call(a, r0 * wa, y0), p.call(b, r0 * wb, y0), p.call(b, r1 * wb, y1), p.call(a, r1 * wa, y1)], c, Vector3(cos(a), 0, sin(a)))
	add(RaceShapes.lathe([[top - 0.01, r * 0.95, GOLD], [top + 0.05, r * 0.95, GOLD], [top + 0.06, r * 0.9, MARBLE], [top + 0.14, r * 1.12, MARBLE]], 12, 0.05), at)
	for s in [-1.0, 1.0]:   # the scrolls
		for z in [-1.0, 1.0]:
			var mid := at + Vector3(s * r * 1.12, top + 0.13, z * r * 1.0)
			_disc(mid, r * 0.52, z * 0.07, MARBLE, STONE)
			_disc(mid + Vector3(0, 0, z * 0.07), r * 0.2, z * 0.03, GOLD, GOLD.darkened(0.1))
	stone(Vector3(r * 3.0, 0.1, r * 2.9), at + Vector3(0, h - 0.05, 0), MARBLE)
	if vine:
		ivy(at, r, h * 0.8, 9.0)


## A flat round thing facing z.
func _disc(at: Vector3, r: float, deep: float, c: Color, side: Color, n := 10) -> void:
	var front := []
	var o := Vector3(0, 0, signf(deep))
	for i in n:
		var p := Vector3(cos(TAU * i / n), sin(TAU * i / n), 0) * r
		var q := Vector3(cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n), 0) * r
		front.append(at + p + Vector3(0, 0, deep))
		face([at + p, at + q, at + q + Vector3(0, 0, deep), at + p + Vector3(0, 0, deep)], side, p + q)
	face(front, c, o)


func ivy(at: Vector3, r: float, h: float, round: float) -> void:
	var n := int(h * 13.0)
	for i in n:
		var t := float(i) / n
		var a := t * round + 0.6
		var o := Vector3(cos(a), 0, sin(a))
		var p := at + o * r * 1.05 + Vector3(0, 0.25 + t * h, 0)
		var s := Vector3(-o.z, 0, o.x)
		var k := rng.randf_range(0.10, 0.16)
		var g := MOSS.lerp(Color("#4f9e4a"), rng.randf())
		var up := Vector3.UP.rotated(o, rng.randf_range(-0.9, 0.9))
		face([p, p + s * k * 0.7 + o * 0.05, p + up * k * 1.3 + o * 0.07, p - s * k * 0.7 + o * 0.05], g, o)
		if i % 11 == 4:
			_blossom(p + o * 0.08, o, 0.09)


## A little five-petaled blossom facing `o`.
func _blossom(at: Vector3, o: Vector3, r: float) -> void:
	var s := o.cross(Vector3.UP if absf(o.y) < 0.9 else Vector3.RIGHT).normalized()
	var u := s.cross(o).normalized()
	for i in 5:
		var a := TAU * i / 5
		var d := s * cos(a) + u * sin(a)
		var w := (s * -sin(a) + u * cos(a)) * r * 0.42
		face([at, at + d * r * 0.7 + w, at + d * r, at + d * r * 0.7 - w], PETALS[i % 2], o)
	face([at + o * 0.01 + s * r * 0.2, at + o * 0.01 + u * r * 0.2, at + o * 0.01 - s * r * 0.2, at + o * 0.01 - u * r * 0.2], GOLD, o)


## A cloth hanging down, with a soft fold and a pointed end.
func cloth(at: Vector3, wide: float, tall: float, c: Color, trim := MARBLE) -> void:
	var n := 6
	for i in n:
		var x0 := lerpf(-0.5, 0.5, float(i) / n) * wide
		var x1 := lerpf(-0.5, 0.5, float(i + 1) / n) * wide
		var z0 := 0.045 * (i % 2)
		var z1 := 0.045 * ((i + 1) % 2)
		var end := func(x: float) -> float: return -tall - wide * 0.42 * (1.0 - absf(x) / wide * 2.0)
		var t := c.lightened(0.10 * (i % 2))
		var e0: float = end.call(x0)
		var e1: float = end.call(x1)
		face([at + Vector3(x0, 0, z0), at + Vector3(x1, 0, z1), at + Vector3(x1, e1 + 0.16, z1), at + Vector3(x0, e0 + 0.16, z0)], t, Vector3.BACK)
		face([at + Vector3(x0, e0 + 0.16, z0), at + Vector3(x1, e1 + 0.16, z1), at + Vector3(x1, e1, z1), at + Vector3(x0, e0, z0)], trim, Vector3.BACK)
	stone(Vector3(wide + 0.12, 0.07, 0.09), at + Vector3(0, 0.02, 0.01), GOLD, 0.02)


func ball(at: Vector3, r: float, c: Color, sides := 10) -> void:
	add(RaceShapes.lathe([[-r, 0.0, c.darkened(0.1)], [-r * 0.6, r * 0.8, c], [0.0, r, c.lightened(0.08)], [r * 0.6, r * 0.8, c.lightened(0.3)], [r, 0.0, c]], sides, 0.03), at)


## A garland of blossoms hanging between two points.
func garland(p: Vector3, q: Vector3, sag: float, n: int, k := 1.0) -> void:
	for i in n:
		var t := (i + 0.5) / n
		var at := p.lerp(q, t) - Vector3.UP * sag * sin(t * PI)
		var g := MOSS.lerp(Color("#5aa84e"), rng.randf())
		for j in 3:
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), sin(a), 0.5).normalized() * 0.13 * k
			var w := Vector3(-sin(a), cos(a), 0) * 0.05 * k
			face([at - d * 0.3, at + d * 0.4 + w, at + d, at + d * 0.4 - w], g, Vector3.BACK)
		if i % 2 == 0:
			_blossom(at + Vector3(0, 0, 0.10 * k), Vector3.BACK, 0.12 * k)


## Little pillars under a rail, along x.
func balustrade(x0: float, x1: float, y: float, z: float, h := 0.5) -> void:
	var n := maxi(2, roundi((x1 - x0) / 0.24))
	stone(Vector3(x1 - x0, 0.07, 0.24), Vector3((x0 + x1) * 0.5, y + 0.035, z), STONE, 0.02)
	stone(Vector3(x1 - x0, 0.09, 0.26), Vector3((x0 + x1) * 0.5, y + h - 0.045, z), MARBLE, 0.03)
	for i in n:
		add(RaceShapes.lathe([[0.0, 0.045, MARBLE], [0.35, 0.085, MARBLE], [0.62, 0.04, MARBLE], [1.0, 0.06, MARBLE]].map(func(q): return [q[0] * (h - 0.16) + 0.07, q[1], q[2]]), 5, 0.05), Vector3(lerpf(x0, x1, (i + 0.5) / n), y, z))


# ---- The Stadium ----

## A marble archway onto the track: columns, a checkered band, a laurel round a
## star, pennants; the Stadium's round outer wall runs off behind.
func _stadium() -> void:
	var W := 2.12
	# What's through the arch: the track running off, its lanes, two hurdles.
	var lane := Color("#f0a583")
	for i in 10:
		var z0 := 0.3 - i * 0.95
		face([Vector3(-0.98, 0.03, z0), Vector3(0.98, 0.03, z0), Vector3(0.98, 0.03, z0 - 0.95), Vector3(-0.98, 0.03, z0 - 0.95)], lane.lightened(0.05 * (i % 2)), Vector3.UP)
		for x in [-0.98, -0.33, 0.33, 0.98]:
			face([Vector3(x - 0.035, 0.04, z0), Vector3(x + 0.035, 0.04, z0), Vector3(x + 0.035, 0.04, z0 - 0.95), Vector3(x - 0.035, 0.04, z0 - 0.95)], MARBLE, Vector3.UP)
	for q in 12:   # the start line
		face([Vector3(-0.98 + (q % 6) * 0.327, 0.05, -0.75 - (q / 6) * 0.2), Vector3(-0.98 + (q % 6 + 1) * 0.327, 0.05, -0.75 - (q / 6) * 0.2), Vector3(-0.98 + (q % 6 + 1) * 0.327, 0.05, -0.95 - (q / 6) * 0.2), Vector3(-0.98 + (q % 6) * 0.327, 0.05, -0.95 - (q / 6) * 0.2)], MARBLE if (q + q / 6) % 2 else MINT.darkened(0.25), Vector3.UP)
	# The wall and its arch.
	stone(Vector3(W * 2 + 0.5, 0.14, 1.75), Vector3(0, 0.06, 0.12), STONE)
	for s in [-1.0, 1.0]:
		stone(Vector3(W - 0.98 + 0.12, 0.34, 0.92), Vector3(s * (W + 0.98) * 0.5, 0.17, -0.2), STONE)
	arch(-W, W, 0.3, 3.24, 0.0, 0.98, 1.72, -0.55, 0.12, MARBLE, 0.30, MARBLE.lerp(MINT, 0.30), GOLD, 14)
	for s in [-1.0, 1.0]:   # medallions beside the arch
		_disc(Vector3(s * 0.98, 2.92, 0.12), 0.17, 0.05, MINT, MARBLE, 12)
		_disc(Vector3(s * 0.98, 2.92, 0.17), 0.08, 0.03, GOLD, GOLD, 8)
	# A column each side on a pedestal, holding up a ledge.
	for s in [-1.0, 1.0]:
		var x: float = s * 1.72
		stone(Vector3(0.72, 0.12, 0.72), Vector3(x, 0.10, 0.52), STONE)
		stone(Vector3(0.60, 0.42, 0.60), Vector3(x, 0.36, 0.52), MARBLE)
		stone(Vector3(0.70, 0.09, 0.70), Vector3(x, 0.60, 0.52), STONE)
		_disc(Vector3(x, 0.36, 0.82), 0.12, 0.03, MINT, MARBLE, 10)
		column(Vector3(x, 0.64, 0.52), 2.60, 0.185, s > 0)
		ledge(x - 0.24, x + 0.24, 0.1, 0.76, 3.24, [[0.0, 0.0], [0.12, 0.0], [0.13, 0.03], [0.40, 0.03]], MARBLE)
		ledge(x - 0.24, x + 0.24, 0.1, 0.76, 3.64, [[0.0, 0.05], [0.06, 0.14], [0.13, 0.14], [0.17, 0.08]], MARBLE)
		_disc(Vector3(x, 3.50, 0.79), 0.09, 0.03, GOLD, GOLD, 8)
	ledge(-W, W, -0.5, 0.12, 3.24, [[0.0, 0.02], [0.10, 0.02], [0.11, 0.05], [0.40, 0.05]], MARBLE)
	ledge(-W, W, -0.5, 0.12, 3.64, [[0.0, 0.07], [0.06, 0.16], [0.13, 0.16], [0.17, 0.10]], MARBLE)
	for i in 14:   # the little teeth under it
		stone(Vector3(0.09, 0.07, 0.08), Vector3(-1.27 + i * 0.195, 3.60, 0.20), MARBLE, 0.015)
	for i in 20:   # the checkered band
		face([Vector3(-1.30 + (i % 20) * 0.13, 3.38, 0.18), Vector3(-1.17 + i * 0.13, 3.38, 0.18), Vector3(-1.17 + i * 0.13, 3.45, 0.18), Vector3(-1.30 + i * 0.13, 3.45, 0.18)], MINT if i % 2 else MARBLE, Vector3.BACK)
		face([Vector3(-1.30 + (i % 20) * 0.13, 3.45, 0.18), Vector3(-1.17 + i * 0.13, 3.45, 0.18), Vector3(-1.17 + i * 0.13, 3.52, 0.18), Vector3(-1.30 + i * 0.13, 3.52, 0.18)], MARBLE if i % 2 else MINT, Vector3.BACK)
	# Above: a low wall with a laurel round a star, balls at its ends.
	stone(Vector3(3.3, 0.62, 0.5), Vector3(0, 4.12, -0.2), MARBLE)
	ledge(-1.65, 1.65, -0.42, 0.02, 4.40, [[0.0, 0.05], [0.05, 0.12], [0.11, 0.12], [0.14, 0.07]], MARBLE)
	for s in [-1.0, 1.0]:
		face([Vector3(s * 0.62, 3.90, 0.06), Vector3(s * 1.5, 3.90, 0.06), Vector3(s * 1.5, 4.32, 0.06), Vector3(s * 0.62, 4.32, 0.06)], MINT.lerp(MARBLE, 0.25), Vector3.BACK)
		face([Vector3(s * 0.67, 3.95, 0.07), Vector3(s * 1.45, 3.95, 0.07), Vector3(s * 1.45, 4.27, 0.07), Vector3(s * 0.67, 4.27, 0.07)], MARBLE, Vector3.BACK)
		garland(Vector3(s * 0.70, 4.24, 0.10), Vector3(s * 1.42, 4.24, 0.10), 0.14, 6, 0.8)
		stone(Vector3(0.34, 0.24, 0.34), Vector3(s * 1.92, 3.92, -0.1), STONE)
		ball(Vector3(s * 1.92, 4.22, -0.1), 0.2, GOLD)
	_disc(Vector3(0, 4.14, 0.05), 0.44, 0.08, MINT.darkened(0.06), MARBLE, 20)
	for i in 10:
		for s in [-1.0, 1.0]:
			var a: float = -PI / 2 + s * (0.25 + i * 0.27)
			var d := Vector3(cos(a), sin(a), 0)
			var t: Vector3 = Vector3(-d.y, d.x, 0) * s
			var p := Vector3(0, 4.14, 0.15) + d * 0.34
			face([p, p + t * 0.07 + d * 0.06, p + t * 0.15 + d * 0.035, p + t * 0.08 - d * 0.025], GOLD if i % 2 else GOLD.lightened(0.25), Vector3.BACK)
	_star(Vector3(0, 4.13, 0.14), 0.21, GOLD, 5)
	for s in [-1.0, 1.0]:   # pennants
		var p := Vector3(s * 1.2, 4.5, -0.2)
		add(RaceShapes.lathe([[0.0, 0.035, MARBLE], [1.15, 0.03, MARBLE]], 6, 0.05), p)
		ball(p + Vector3(0, 1.18, 0), 0.07, GOLD, 6)
		for k in 4:
			var x0 := k * 0.2
			var y0 := 0.06 * sin(k * 1.4)
			var y1 := 0.06 * sin((k + 1) * 1.4)
			for o in [Vector3.BACK, Vector3.FORWARD]:
				face([p + Vector3(x0, 1.10 - k * 0.05 + y0, 0.02), p + Vector3(x0 + 0.2, 1.05 - k * 0.05 + y1, 0.02), p + Vector3(x0 + 0.2, 0.73 + k * 0.05 + y1, 0.02), p + Vector3(x0, 0.68 + k * 0.05 + y0, 0.02)], MINT if k % 2 == 0 else MARBLE, o)
	# The round outer wall behind, one arch after another.
	for s in [-1.0, 1.0]:
		for i in 2:
			_round(3.75, -3.4, s * (0.74 + i * 0.36), 0.36, func():
				arch(-0.68, 0.68, 0.0, 2.3, 0.0, 0.42, 1.35, -0.3, 0.0, MARBLE, 0.15, STONE, MINT)
				ledge(-0.68, 0.68, -0.3, 0.0, 2.3, [[0.0, 0.0], [0.06, 0.09], [0.13, 0.09], [0.16, 0.04]], MARBLE)
				balustrade(-0.68, 0.68, 2.46, -0.13, 0.42)
				stone(Vector3(0.24, 0.56, 0.3), Vector3(-0.68 * s, 2.72, -0.13), MARBLE)
				if i == 0:
					garland(Vector3(-0.62, 2.12, 0.10), Vector3(0.62, 2.12, 0.10), 0.16, 9, 0.9))


func _star(at: Vector3, r: float, c: Color, n: int, inner := 0.45) -> void:
	for i in n * 2:
		var a := PI / 2 + PI * i / n
		var b := PI / 2 + PI * (i + 1) / n
		var ra := r if i % 2 == 0 else r * inner
		var rb := r * inner if i % 2 == 0 else r
		face([at + Vector3(0, 0, 0.05), at + Vector3(cos(a) * ra, sin(a) * ra, 0), at + Vector3(cos(b) * rb, sin(b) * rb, 0)], c.lightened(0.3) if i % 2 else c.darkened(0.06), Vector3.BACK)


## Something built along x (0 = the middle), wrapped round a circle behind.
func _round(r: float, z: float, a: float, wide: float, build: Callable) -> void:
	bent(build, func(p: Vector3) -> Vector3:
		var t: float = a + p.x / 0.68 * wide * 0.5
		return Vector3(sin(t) * (r + p.z), p.y, z + cos(t) * (r + p.z)))


# ---- The Colosseum ----

## A temple porch in front of the Colosseum's own round wall, two rows of arches
## high; through the door, the koi pond and its dock.
func _colosseum() -> void:
	var F := 0.48
	for i in 3:
		stone(Vector3(4.9 - i * 0.34, 0.16, 2.9 - i * 0.34), Vector3(0, 0.08 + i * 0.16, 0.1), [STONE, MARBLE, STONE][i], 0.035)
	# The pond inside, with the dock in the middle of it.
	_round_floor(3.2, -3.9, 0.30, Color("#6cc4ee"))
	for i in 9:
		var a := i * 2.4
		var q := Vector3(sin(a) * (1.7 + (i % 3) * 0.45), 0.32, -3.9 + cos(a) * (1.7 + (i % 3) * 0.45))
		face([q, q + Vector3(0.4, 0, 0.03), q + Vector3(0.36, 0, 0.07), q + Vector3(0.02, 0, 0.05)], Color("#e9fbff"), Vector3.UP)
	add(RaceShapes.lathe([[0.30, 1.42, Color("#bd8c62")], [0.42, 1.42, Color("#d9ae7c")], [0.44, 1.30, Color("#dfb084")]], 18, 0.05), Vector3(0, 0, -3.7))
	for q in [[-0.75, -1.75, 0.3], [0.62, -1.6, 0.26], [0.2, -5.6, 0.4], [-1.9, -3.2, 0.34], [2.0, -3.3, 0.34]]:
		add(RaceShapes.pad(q[2], q[0] * 3.0), Vector3(q[0], 0.33, q[1]))
	add(RaceShapes.lotus(0.18, PETALS[0]), Vector3(-0.62, 0.38, -1.78))
	# The back of the porch, its door and lamps.
	arch(-1.95, 1.95, F, 3.0, 0.0, 0.74, 1.72, -0.72, -0.40, Color("#eccfb9"), 0.20, MARBLE, GOLD, 12)
	stone(Vector3(1.0, 0.34, 0.12), Vector3(-1.46, F + 0.17, -0.36), STONE)
	stone(Vector3(1.0, 0.34, 0.12), Vector3(1.46, F + 0.17, -0.36), STONE)
	for s in [-1.0, 1.0]:
		cloth(Vector3(s * 1.36, 2.62, -0.34), 0.42, 0.95, LEMON.lerp(Color("#f7b95c"), 0.35))
	for x in [-1.78, -1.0, 1.0, 1.78]:
		column(Vector3(x, F, 0.92), 2.50, 0.18, x > 1.5)
	# What the columns carry: a blue band with gold squares.
	ledge(-2.05, 2.05, -0.72, 1.16, 2.98, [[0.0, 0.0], [0.13, 0.0], [0.14, 0.03], [0.42, 0.03]], MARBLE)
	for i in 14:
		var x := -1.86 + i * 0.286
		stone(Vector3(0.19, 0.22, 0.03), Vector3(x, 3.255, 1.205), BLUE, 0.01)
		face([Vector3(x - 0.05, 3.20, 1.225), Vector3(x + 0.05, 3.20, 1.225), Vector3(x + 0.05, 3.31, 1.225), Vector3(x - 0.05, 3.31, 1.225)], GOLD, Vector3.BACK)
	for i in 26:
		stone(Vector3(0.08, 0.06, 0.08), Vector3(-2.0 + i * 0.16, 3.405, 1.23), MARBLE, 0.012)
	ledge(-2.05, 2.05, -0.72, 1.16, 3.42, [[0.0, 0.08], [0.05, 0.19], [0.12, 0.19], [0.15, 0.14]], MARBLE)
	# The gable: a blue field with a golden burst, for all the bonking.
	var y := 3.57
	var top := 4.52
	var w := 2.24
	var z := 1.22
	face([Vector3(-w, y, z - 0.1), Vector3(w, y, z - 0.1), Vector3(0, top, z - 0.1)], BLUE, Vector3.BACK)
	_star(Vector3(0, 3.92, z - 0.08), 0.30, GOLD, 12, 0.55)
	_disc(Vector3(0, 3.92, z - 0.08), 0.12, 0.09, GOLD.lightened(0.35), GOLD, 12)
	for s in [-1.0, 1.0]:
		for i in 4:   # a spray of laurel to each side
			var p := Vector3(s * (0.52 + i * 0.22), 3.69 + (3 - i) * 0.03, z - 0.07)
			for u in [-1.0, 1.0]:
				face([p, p + Vector3(s * 0.08, u * 0.07, 0), p + Vector3(s * 0.19, u * 0.075, 0), p + Vector3(s * 0.12, u * 0.01, 0)], GOLD, Vector3.BACK)
		# The sloping edge, and tiles behind it.
		var a := Vector3(s * (w + 0.14), y - 0.02, 0)
		var b := Vector3(0, top + 0.04, 0)
		var n := Vector3(s * (top - y), w, 0).normalized()
		for q in [[0.0, 0.10, z + 0.06, MARBLE], [0.10, 0.17, z + 0.12, MARBLE]]:
			face([a + n * q[0] + Vector3(0, 0, q[2]), b + n * q[0] + Vector3(0, 0, q[2]), b + n * q[1] + Vector3(0, 0, q[2]), a + n * q[1] + Vector3(0, 0, q[2])], q[3], Vector3.BACK)
			face([a + n * q[0] + Vector3(0, 0, q[2]), b + n * q[0] + Vector3(0, 0, q[2]), b + n * q[0] + Vector3(0, 0, z - 0.1), a + n * q[0] + Vector3(0, 0, z - 0.1)], DEEP, -n)
		var rows := 13
		for i in rows:
			var t0 := float(i) / rows
			var t1 := float(i + 1) / rows
			var p0 := a.lerp(b, t0) + n * 0.17
			var p1 := a.lerp(b, t1) + n * 0.17
			var hi := n * 0.07
			var c := ROOF.lightened(0.10 * (i % 2)).darkened(rng.randf_range(0.0, 0.05))
			face([p0 + hi + Vector3(0, 0, z + 0.14), p1 + Vector3(0, 0, z + 0.14), p1 + Vector3(0, 0, -0.8), p0 + hi + Vector3(0, 0, -0.8)], c, n)
			face([p0 + Vector3(0, 0, z + 0.14), p1 + Vector3(0, 0, z + 0.14), p0 + hi + Vector3(0, 0, z + 0.14)], c.darkened(0.12), Vector3.BACK)
			face([p0 + Vector3(0, 0, z + 0.14), p0 + hi + Vector3(0, 0, z + 0.14), p0 + hi + Vector3(0, 0, -0.8), p0 + Vector3(0, 0, -0.8)], c.darkened(0.12), a - b)
		ball(Vector3(s * (w + 0.02), y + 0.24, z), 0.12, GOLD, 8)
	face([Vector3(-w, y, -0.78), Vector3(w, y, -0.78), Vector3(0, top, -0.78)], MARBLE, Vector3.FORWARD)
	stone(Vector3(0.24, 0.16, 0.24), Vector3(0, top + 0.26, z - 0.02), MARBLE)
	add(RaceShapes.lathe([[0.0, 0.05, GOLD], [0.10, 0.13, GOLD], [0.20, 0.13, GOLD.lightened(0.2)], [0.42, 0.0, GOLD]], 8, 0.05), Vector3(0, top + 0.33, z - 0.02))
	# The round wall behind, two rows of arches.
	for s in [-1.0, 1.0]:
		for i in 3:
			_round(3.75, -3.9, s * (0.68 + i * 0.34), 0.34, func():
				stone(Vector3(1.36, 0.42, 0.56), Vector3(0, 0.21, -0.2), STONE)
				arch(-0.68, 0.68, 0.4, 2.0, 0.0, 0.40, 1.25, -0.4, 0.0, MARBLE, 0.13, STONE)
				ledge(-0.68, 0.68, -0.4, 0.0, 2.0, [[0.0, 0.0], [0.05, 0.09], [0.12, 0.09], [0.15, 0.03]], MARBLE)
				arch(-0.68, 0.68, 2.15, 3.55, 0.0, 0.36, 2.92, -0.4, -0.04, MARBLE, 0.12, STONE)
				ledge(-0.68, 0.68, -0.4, -0.04, 3.55, [[0.0, 0.0], [0.05, 0.11], [0.13, 0.11], [0.17, 0.04]], MARBLE)
				for x in [-0.68, 0.68]:
					stone(Vector3(0.16, 1.6, 0.1), Vector3(x, 1.2, 0.03), STONE, 0.02)
					stone(Vector3(0.14, 1.4, 0.1), Vector3(x, 2.85, 0.0), STONE, 0.02)
				if i == 0:
					garland(Vector3(-0.6, 3.42, 0.08), Vector3(0.6, 3.42, 0.08), 0.14, 9, 0.9)
				if i == 1:
					cloth(Vector3(0, 3.42, 0.06), 0.34, 0.6, LEMON))


func _round_floor(r: float, z: float, y: float, c: Color) -> void:
	face(range(28).map(func(i): return Vector3(sin(TAU * i / 28.0) * r, y, z + cos(TAU * i / 28.0) * r)), c, Vector3.UP)


# ---- The golden egg's fountain ----

func _egg() -> void:
	# A marble basin lined with blue, like Temple Terrace's.
	var n := 20
	for i in n:
		var a := TAU * i / n + 0.012
		var b := TAU * (i + 1) / n - 0.012
		var p := func(t: float, r: float, y: float) -> Vector3: return Vector3(cos(t) * r, y, sin(t) * r)
		var o := Vector3(cos(a), 0, sin(a))
		var c := MARBLE.darkened(0.035 * (i % 2))
		face([p.call(a, 1.72, 0.40), p.call(b, 1.72, 0.40), p.call(b, 1.40, 0.40), p.call(a, 1.40, 0.40)], c.lightened(0.15), Vector3.UP)
		face([p.call(a, 1.78, 0.34), p.call(b, 1.78, 0.34), p.call(b, 1.72, 0.40), p.call(a, 1.72, 0.40)], c.lightened(0.35), o + Vector3.UP)
		face([p.call(a, 1.78, 0.24), p.call(b, 1.78, 0.24), p.call(b, 1.78, 0.34), p.call(a, 1.78, 0.34)], c, o)
		face([p.call(a, 1.40, 0.0), p.call(b, 1.40, 0.0), p.call(b, 1.40, 0.40), p.call(a, 1.40, 0.40)], BLUE.lightened(0.06 * (i % 2)), -o)
	for i in 20:   # (behind the gaps between the blocks)
		var a := TAU * i / 20
		var b := TAU * (i + 1) / 20
		var p := func(t: float, r: float, y: float) -> Vector3: return Vector3(cos(t) * r, y, sin(t) * r)
		face([p.call(a, 1.42, 0.37), p.call(b, 1.42, 0.37), p.call(b, 1.75, 0.37), p.call(a, 1.75, 0.37)], DEEP, Vector3.UP)
		face([p.call(a, 1.42, 0.0), p.call(b, 1.42, 0.0), p.call(b, 1.42, 0.37), p.call(a, 1.42, 0.37)], DEEP, -Vector3(cos(a), 0, sin(a)))
		face([p.call(a, 1.75, 0.24), p.call(b, 1.75, 0.24), p.call(b, 1.75, 0.37), p.call(a, 1.75, 0.37)], DEEP, Vector3(cos(a), 0, sin(a)))
	for k in 4:   # its water, paler toward the rim, with a white edge
		var r0: float = [0.3, 0.85, 1.22, 1.33][k]
		var r1: float = [0.85, 1.22, 1.33, 1.41][k]
		for i in 20:
			var a := TAU * i / 20
			var b := TAU * (i + 1) / 20
			var p := func(t: float, r: float) -> Vector3: return Vector3(cos(t) * r, 0.27, sin(t) * r)
			face([p.call(a, r0), p.call(b, r0), p.call(b, r1), p.call(a, r1)], [Color("#4fa9e6"), Color("#6cc0ee"), Color("#93d8f4"), Color("#f2fdff")][k], Vector3.UP)
	for i in 4:
		var a := TAU * (i + 0.5) / 4
		face(range(10).map(func(q): return Vector3(cos(a) * 1.12 + cos(TAU * q / 10.0) * 0.2, 0.285, sin(a) * 1.12 + sin(TAU * q / 10.0) * 0.2)), Color("#f2fdff"), Vector3.UP)
	add(RaceShapes.lathe([[0.0, 1.84, STONE], [0.07, 1.80, STONE], [0.10, 1.66, MARBLE], [0.24, 1.66, DEEP], [0.24, 1.74, DEEP]], 20, 0.04))
	for i in 20:   # a band of tiles
		var a := TAU * (i + 0.5) / 20
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x) * 0.09
		var p := o * 1.665 + Vector3(0, 0.17, 0)
		face([p - s, p + Vector3(0, 0.055, 0), p + s, p - Vector3(0, 0.055, 0)], [BLUE, GOLD][i % 2], o)
	add(RaceShapes.lathe([[0.0, 0.52, STONE], [0.42, 0.46, STONE], [0.50, 0.32, MARBLE], [0.95, 0.24, MARBLE], [1.12, 0.30, GOLD], [1.18, 0.30, MARBLE], [1.24, 0.42, MARBLE], [1.36, 0.92, MARBLE], [1.46, 0.96, MARBLE], [1.48, 0.86, Color("#6cc0ee")]], 16, 0.035))
	# The egg in a golden nest of leaves, with pale speckles.
	var rows := []
	for i in 11:
		var t := i / 10.0
		var yy := 1.50 + t * 1.75
		var r := 0.76 * pow(sin(PI * pow(t, 0.86)), 0.62) if i > 0 and i < 10 else (0.30 if i == 0 else 0.0)
		rows.append([yy, r, GOLD.darkened(0.06).lerp(Color("#fff0b0"), t * 0.85)])
	add(RaceShapes.lathe(rows, 18, 0.018))
	for i in 12:
		var a := TAU * i / 12
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x)
		var p := o * 0.42 + Vector3(0, 1.48, 0)
		for k in [1.0, -1.0]:
			face([p, p + s * k * 0.15 + o * 0.28 + Vector3(0, 0.20, 0), p + o * 0.40 + Vector3(0, 0.52, 0)], GOLD.lightened(0.12 if k > 0 else 0.0), o - Vector3.UP * 0.4)
			face([p, p + s * k * 0.15 + o * 0.28 + Vector3(0, 0.20, 0), p + o * 0.40 + Vector3(0, 0.52, 0)], GOLD.darkened(0.1), -o + Vector3.UP * 0.4)
	for q in [[1.2, 2.45, 0.13], [1.75, 2.05, 0.10], [1.9, 2.72, 0.09], [1.05, 2.0, 0.07], [0.75, 2.6, 0.08], [2.3, 2.35, 0.12], [1.5, 2.95, 0.06], [0.4, 2.2, 0.1], [2.8, 2.0, 0.08]]:
		var t: float = (q[1] - 1.50) / 1.75
		var r := 0.76 * pow(sin(PI * pow(t, 0.86)), 0.62) + 0.012
		var o := Vector3(cos(q[0]), (t - 0.42) * 0.9, sin(q[0])).normalized()
		var at := Vector3(cos(q[0]) * r, q[1], sin(q[0]) * r)
		var s := o.cross(Vector3.UP).normalized()
		var u := s.cross(o).normalized()
		face(range(8).map(func(i): return at + (s * cos(TAU * i / 8) + u * sin(TAU * i / 8) * 1.15) * float(q[2])), Color("#fff6d2"), o)
	for i in 4:   # water spilling over, in four soft ribbons
		var a := TAU * (i + 0.5) / 4
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x)
		var last := []
		for k in 5:
			var t := k / 4.0
			var p := o * (0.96 + 0.16 * sqrt(t)) + Vector3(0, 1.45 - 1.17 * t * t, 0)
			if not last.is_empty():
				face([last[0], last[1], p + s * 0.13, p - s * 0.13], Color("#d9f6ff") if k % 2 else Color("#b9ebfa"), o + Vector3.UP * 0.2)
			last = [p - s * 0.13, p + s * 0.13]


# ---- The square ----

func _square() -> void:
	_paving()
	for s in [-1.0, 1.0]:   # flower tubs and lamps
		_tub(Vector3(s * 6.35, 0, 1.0))
		_tub(Vector3(s * 5.2, 0, 6.2))
		lamp(Vector3(s * 7.5, 0, -0.8))
		_tub(Vector3(s * 2.0, 0, -6.6))
	# A low marble wall round the back with a rail along it.
	for i in 42:
		var a := lerpf(-2.16, 2.16, (i + 0.5) / 42)
		_round_at(11.4, a, 1.18, func():
			stone(Vector3(1.20, 0.62, 0.42), Vector3(0, 0.28, 0), [MARBLE, STONE][i % 2], 0.04)
			face([Vector3(-0.6, 0.18, 0.215), Vector3(0.6, 0.18, 0.215), Vector3(0.6, 0.24, 0.215), Vector3(-0.6, 0.24, 0.215)], DEEP, Vector3.BACK)
			balustrade(-0.60, 0.60, 0.59, 0.0, 0.48)
			if i % 4 == 1:
				stone(Vector3(0.36, 0.62, 0.36), Vector3(0.60, 0.88, 0), MARBLE)
				ball(Vector3(0.60, 1.34, 0), 0.17, MARBLE)
			if i % 4 == 3:
				garland(Vector3(-1.7, 1.0, 0.2), Vector3(0.5, 1.0, 0.2), 0.28, 13, 1.25))
	for e in [-2.19, 2.19]:   # a post at each end
		_round_at(11.4, e, 0.6, func():
			stone(Vector3(0.62, 0.16, 0.62), Vector3(0, 0.08, 0), STONE)
			stone(Vector3(0.50, 1.10, 0.50), Vector3(0, 0.70, 0), MARBLE)
			stone(Vector3(0.62, 0.10, 0.62), Vector3(0, 1.29, 0), STONE)
			ball(Vector3(0, 1.56, 0), 0.24, MARBLE))
	# Columns standing about behind it, some in ivy.
	for q in [[-9.6, -8.6, 1.0, true], [-6.2, -11.6, 1.0, false], [6.2, -11.6, 1.0, true], [9.6, -8.6, 1.0, false], [-12.2, -4.4, 0.9, false], [12.2, -4.4, 0.9, true]]:
		column(Vector3(q[0], 0.35, q[1]), 3.6 * q[2], 0.27, q[3])
	# Fallen petals.
	for i in 230:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 10.5
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r * 0.85 + 0.4)
		p.y = 0.075 if Vector2(p.x - MID.x, p.z - MID.z).length() < 6.4 else 0.03
		var t := rng.randf() * TAU
		var d := Vector3(cos(t), 0, sin(t)) * rng.randf_range(0.06, 0.10)
		var s := Vector3(-d.z, 0.0, d.x) * 0.6
		face([p - d, p + s, p + d + Vector3(0, 0.03, 0), p - s], PETALS[i % 3], Vector3.UP)


## Something built along x, set on a circle round the square, facing its middle.
func _round_at(r: float, a: float, _wide: float, build: Callable) -> void:
	var t := Transform3D(Basis(Vector3.UP, -a), Vector3(sin(a) * r, 0, -cos(a) * r))
	bent(build, func(p: Vector3) -> Vector3: return t * p)


## Pale marble in rings, laid like Temple Terrace's bridges and bell shrine.
func _paving() -> void:
	var p := func(a: float, r: float, h: float) -> Vector3: return MID + Vector3(cos(a) * r, h, sin(a) * r)
	var tile := func(a0: float, a1: float, r0: float, r1: float, y: float, c: Color) -> void:
		var am := (a0 + a1) * 0.5
		face([p.call(a0, r0, y), p.call(a0, r1, y), p.call(am, r1 * 1.002, y), p.call(a1, r1, y), p.call(a1, r0, y), p.call(am, r0 * 1.002, y)], c, Vector3.UP)
	add(RaceShapes.lathe([[-0.05, 6.42, DEEP], [0.03, 6.36, DEEP]], 48, 0.0), MID)   # (what shows between the stones)
	# A sun in the middle.
	face(range(20).map(func(i): return p.call(TAU * i / 20.0, 0.42, 0.055)), GOLD.lightened(0.15), Vector3.UP)
	for i in 16:
		var a := TAU * i / 16
		tile.call(a + 0.03, a + TAU / 16 - 0.03, 0.46, 0.62, 0.055, BLUE.lightened(0.18))
		tile.call(a + 0.015, a + TAU / 16 - 0.015, 0.66, 1.72, 0.055, Color("#eac2a8") if i % 2 else PAVING[2])
	var rings := [[1.76, 2.38], [2.42, 3.04], [3.08, 3.70], [4.06, 4.66], [4.70, 5.30], [5.34, 5.94]]
	for k in rings.size():
		var r0: float = rings[k][0]
		var n := int(TAU * r0 / 0.92)
		for i in n:
			var g := 0.02 / r0
			var o := 0.5 * (k % 2)
			tile.call(TAU * (i + o) / n + g, TAU * (i + 1 + o) / n - g, r0, rings[k][1], 0.05, (PAVING[rng.randi() % 4] as Color).darkened(rng.randf_range(0.0, 0.03)))
	for i in 72:   # a blue and gold band
		var a := TAU * i / 72
		tile.call(a + 0.004, a + TAU / 72 - 0.004, 3.74, 4.02, 0.055, BLUE.lightened(0.22) if i % 2 else MARBLE)
		if i % 2:
			var q: Vector3 = p.call(a + TAU / 144, 3.88, 0.062)
			face([q + Vector3(0.07, 0, 0), q + Vector3(0, 0, 0.07), q - Vector3(0.07, 0, 0), q - Vector3(0, 0, 0.07)], GOLD, Vector3.UP)
	for i in 40:   # the edge: long stones, worn soft
		var a := TAU * i / 40 + 0.003
		var b := TAU * (i + 1) / 40 - 0.003
		var c := MARBLE.darkened(0.04 * (i % 2))
		tile.call(a, b, 5.98, 6.34, 0.09, c)
		face([p.call(a, 6.34, 0.09), p.call(b, 6.34, 0.09), p.call(b, 6.42, 0.03), p.call(a, 6.42, 0.03)], c.lightened(0.2), Vector3(cos(a), 1, sin(a)))
		face([p.call(a, 6.42, 0.03), p.call(b, 6.42, 0.03), p.call(b, 6.42, -0.05), p.call(a, 6.42, -0.05)], c.darkened(0.08), Vector3(cos(a), 0, sin(a)))
		face([p.call(a, 5.98, 0.09), p.call(b, 5.98, 0.09), p.call(b, 5.98, 0.03), p.call(a, 5.98, 0.03)], c.darkened(0.08), -Vector3(cos(a), 0, sin(a)))


## A marble tub of blossoms.
func _tub(at: Vector3) -> void:
	add(RaceShapes.lathe([[0.0, 0.34, STONE], [0.08, 0.34, STONE], [0.12, 0.22, MARBLE], [0.20, 0.24, MARBLE], [0.50, 0.46, BLUE.lightened(0.1)], [0.58, 0.48, MARBLE], [0.68, 0.52, MARBLE], [0.70, 0.44, Color("#8a6a4e")]], 12, 0.03), at)
	for i in 16:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.42
		var p := at + Vector3(cos(a) * r, 0.70 + (0.42 - r) * 0.7, sin(a) * r)
		var o := Vector3(cos(a) * r * 1.5, 0.7, sin(a) * r * 1.5).normalized()
		var g := MOSS.lerp(Color("#4f9e4a"), rng.randf())
		for k in 2:
			var d := Vector3(cos(a + k * 1.7 - 0.8), 0.7, sin(a + k * 1.7 - 0.8)) * 0.24
			var s := d.cross(Vector3.UP).normalized() * 0.09
			for u in [1.0, -1.0]:
				face([p - Vector3(0, 0.12, 0), p + d * 0.5 + s, p + d, p + d * 0.5 - s], g.darkened(0.0 if u > 0 else 0.15), Vector3.UP * u)
		_blossom(p + o * 0.12, (o + Vector3(0, 0, 0.6)).normalized(), 0.14)


## A lamp post in marble and gold.
func lamp(at: Vector3) -> void:
	add(RaceShapes.lathe([[0.0, 0.30, STONE], [0.10, 0.30, STONE], [0.14, 0.18, MARBLE], [0.34, 0.12, MARBLE], [1.62, 0.085, GOLD], [1.68, 0.085, MARBLE], [1.72, 0.24, MARBLE], [1.80, 0.24, MARBLE]], 10, 0.05), at)
	add(RaceShapes.lathe([[1.80, 0.17, Color("#ffe6a8")], [2.02, 0.22, Color("#fff3cd")], [2.24, 0.18, Color("#ffe6a8")]], 8, 0.03), at)
	add(RaceShapes.lathe([[2.24, 0.30, BLUE.darkened(0.05)], [2.30, 0.28, BLUE], [2.46, 0.08, GOLD], [2.52, 0.08, GOLD], [2.62, 0.0, GOLD]], 8, 0.06), at)


# ---- Far off ----

## Layers of hills, pale cliffs and clouds: three soft tones, no more.
func _back() -> void:
	for q in [[60.0, 5.5, 3.2, 3.0, Color("#bfe3d6")], [50.0, 2.6, 2.4, 5.0, Color("#a5d8b2")], [40.0, 0.6, 1.5, 7.0, Color("#93cf88")]]:
		var n := 64
		for i in n:
			var h := func(t: float) -> float: return q[1] + q[2] * (sin(t * q[3] + q[0]) * 0.6 + sin(t * q[3] * 2.3 + 1.0) * 0.4)
			var a := lerpf(-1.5, 1.5, float(i) / n)
			var b := lerpf(-1.5, 1.5, float(i + 1) / n)
			var p := func(t: float, y: float) -> Vector3: return Vector3(sin(t) * q[0], y, -cos(t) * q[0])
			face([p.call(a, -4.0), p.call(b, -4.0), p.call(b, h.call(b)), p.call(a, h.call(a))], q[4], Vector3(0, 0.6, 1))
	for q in [[-26, 17, -52, 1.2], [-9, 21, -54, 0.9], [10, 18.5, -52, 1.1], [27, 21, -50, 1.25], [-40, 22, -46, 1.2], [42, 17, -44, 1.1]]:
		for k in 5:
			var x: float = [-3.6, -1.7, 0.4, 2.3, 4.0][k]
			var r: float = [1.3, 2.0, 2.5, 1.9, 1.2][k]
			add(RaceShapes.lathe([[-0.35 * r, r * 0.75, Color("#e9f4fb")], [0.0, r, Color.WHITE], [r * 0.5, r * 0.85, Color.WHITE], [r * 0.85, r * 0.45, Color.WHITE], [r, 0.0, Color.WHITE]], 12, 0.0), Vector3(q[0] + x * q[3], q[1], q[2]), 0.0, q[3])


## The cherry trees and bushes (drawn by the game: tools/plant_models.py's "grove_…"), in mixed shapes and sizes.
func _grove() -> void:
	for q in [["cherry_windswept", -10.4, -6.4, 1.12, 0.2], ["cherry", -7.4, -9.6, 1.05, 0.5], ["cherry_twin", -3.6, -12.2, 1.2, 0.2], ["cherry_umbrella", 0.4, -13.4, 1.3, 0.1], ["cherry", 4.2, -12.4, 1.1, 2.9], ["cherry_twin", 7.8, -9.6, 1.05, 3.3], ["cherry", 10.8, -6.2, 1.15, -0.3],
			["cherry_umbrella", -13.6, -9.6, 1.4, 0.4], ["cherry_umbrella", 13.8, -9.8, 1.35, 2.9], ["cherry_twin", -12.6, -0.8, 1.05, 2.7], ["cherry_windswept", 12.9, -0.6, 1.1, 3.0], ["cherry", -9.0, -17.0, 1.55, 1.0], ["cherry_windswept", 9.4, -17.0, 1.5, 0.3],
			["cherry_young", -5.6, -10.4, 0.85, 0.4], ["cherry_young", 6.2, -10.8, 0.8, 1.6]]:
		_grow("grove_" + q[0], Vector3(q[1], 0, q[2]), q[3], q[4])
	for q in [["blueberry", -8.8, -5.6, 0.95], ["raspberry", 8.9, -5.4, 1.0], ["raspberry", -9.4, 0.8, 0.8], ["blueberry", 9.5, 0.9, 0.85]]:
		_grow("grove_" + q[0], Vector3(q[1], 0, q[2]), q[3], q[1])


func _grow(kind: String, at: Vector3, k: float, turn: float) -> void:
	if not plants.has(kind):
		plants[kind] = []
	plants[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at))


## The lawn, finer near the square so the shade under the trees reads softly.
func _lawn() -> Array:
	faces = []
	var rs := [5.9]
	while rs[-1] < 17.0:
		rs.append(rs[-1] + 0.8)
	rs += [20.0, 25.0, 32.0, 42.0]
	var n := 72
	for k in rs.size() - 1:
		for i in n:
			var p := func(t: int, r: float) -> Vector3: return Vector3(cos(TAU * t / n) * r, 0, sin(TAU * t / n) * r) + MID * (1.0 if r < 10.0 else clampf((17.0 - r) / 7.0, 0.0, 1.0))
			if maxf(p.call(i, rs[k]).z, p.call(i + 1, rs[k + 1]).z) > 34.0:
				continue   # (behind the camera)
			face([p.call(i, rs[k]), p.call(i + 1, rs[k]), p.call(i + 1, rs[k + 1]), p.call(i, rs[k + 1])], GRASS, Vector3.UP)
	return faces


## Rough stand-ins for what throws shade on the grass but isn't in the pieces.
func _proxies() -> Array:
	faces = []
	for kind in plants:
		for t: Transform3D in plants[kind]:
			var k := t.basis.get_scale().x
			if kind.contains("cherry") or kind.contains("apple"):
				if kind.ends_with("young"):
					k *= 0.65
				ball(t.origin + Vector3(0, 2.6 * k, 0), 1.7 * k, GRASS, 8)
				add(RaceShapes.lathe([[0.0, 0.4 * k, GRASS], [2.0 * k, 0.4 * k, GRASS]], 6), t.origin)
			else:
				ball(t.origin + Vector3(0, 0.6 * k, 0), 0.9 * k, GRASS, 8)
	return faces


# ---- The painted shade ----

## Triangles from faces, big ones cut up a little so the shade can turn soft on
## them, each corner darkened by how much stands close round it.
func _mesh(list: Array, more: Array, near: float, shade: bool, most := 0.5) -> ArrayMesh:
	var solid := PackedVector3Array()
	for f in list + more:
		for i in range(1, f[0].size() - 1):
			solid.append_array([f[0][0], f[0][i], f[0][i + 1]])
	var hits := TriangleMesh.new()
	hits.create_from_faces(solid)
	var rays := []
	for i in 30:   # evenly over the half round, more straight up
		var u := (i + 0.5) / 30.0
		var a := i * 2.39996
		rays.append(Vector3(cos(a) * sqrt(u), sin(a) * sqrt(u), sqrt(1.0 - u)))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tones := []
	var keys := []
	var sums := {}       # a corner and which way it faces -> [how open, all told; how many asked]
	for f in list:
		var q: Array = f[0]
		var nn := Vector3.ZERO
		for i in range(1, q.size() - 1):
			nn += (q[i + 1] - q[0]).cross(q[i] - q[0])
		nn = nn.normalized()
		var tris := []
		for i in range(1, q.size() - 1):
			if shade and more.is_empty():
				_cut(q[0], q[i], q[i + 1], most, tris)
			else:
				tris.append([q[0], q[i], q[i + 1]])
		for t in tris:
			var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
			for p: Vector3 in t:
				v.append(p)
				n.append(nn)
				tones.append(f[1])
				if shade:
					var key := [Vector3i((p * 200.0).round()), Vector3i((nn * 3.0).round())]
					keys.append(key)
					var sum: Array = sums.get_or_add(key, [0.0, 0])
					if sum[1] < 3:   # (three are plenty)
						sum[0] += _open(hits, p + (mid - p).limit_length(0.04) + nn * 0.015, nn, rays, near)
						sum[1] += 1
	var c := PackedColorArray()
	for i in v.size():
		var col: Color = tones[i]
		if shade:
			var dark := SHADE.lerp(Color.WHITE, sums[keys[i]][0] / sums[keys[i]][1])
			col = Color(col.r * dark.r, col.g * dark.g, col.b * dark.b)
		c.append(col)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## How open it is round a spot: 0 shut in, 1 nothing near.
func _open(hits: TriangleMesh, at: Vector3, nn: Vector3, rays: Array, near: float) -> float:
	var s := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized()
	var u := nn.cross(s)
	var shut := 0.0
	for r: Vector3 in rays:
		var d := s * r.x + u * r.y + nn * r.z
		var hit := hits.intersect_segment(at, at + d * near)
		if not hit.is_empty():
			shut += 1.0 - 0.5 * (hit.position as Vector3).distance_to(at) / near
	return clampf(1.06 - shut / rays.size() * 1.2, 0.0, 1.0)


func _cut(a: Vector3, b: Vector3, c: Vector3, most: float, out: Array) -> void:
	var l := [a.distance_to(b), b.distance_to(c), c.distance_to(a)]
	var k := l.find(l.max())
	if l[k] <= most:
		out.append([a, b, c])
		return
	var p: Array = [[a, b, c], [b, c, a], [c, a, b]][k]   # (cut across its longest side)
	var m: Vector3 = (p[0] + p[1]) * 0.5
	_cut(p[0], m, p[2], most, out)
	_cut(m, p[1], p[2], most, out)
