extends SceneTree
## Builds the practice course (scripts/practice.gd) for each garden: one set of
## painted low poly pieces per garden, in its own materials (timber and flowers,
## surfboards and bamboo, candy stripes and snow, marble and gold, neon tubes).
## Every piece is merged into one or two shapes, so phones draw it in no time.
## Saves models/practice/<garden>.scn. Run again after changing it, or
## Tune.PRACTICE's SPOTS or LANE:
## godot --headless --path godot --script res://tools/bake_practice.gd -- --check
##
## A piece is a node ("Gate", "Log", "Pool"…) with up to four shapes under it:
## "Line" (with an ink line), "Plain" (without), "Glow" and "GlowPlain" (they shine).

const WHITE := Color("#fffdf6")
const GOLD := Color("#f5c542")
const PALE_GOLD := Color("#fbdf72")
const SNOW := Color("#f7fbff")
const SHADE_SNOW := Color("#d3e4f6")

var W := 1.9            # the lane
var half := 5.2
var bend := 3.4
var rng := RandomNumberGenerator.new()
var top: Node3D
var bits := {}          # the piece being built: shape name -> faces
var tris := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/practice"))
	W = Tune.PRACTICE.LANE
	for g in Tune.PRACTICE.SPOTS:
		rng.seed = 7
		half = Tune.PRACTICE.SPOTS[g].half
		bend = Tune.PRACTICE.SPOTS[g].bend
		top = Node3D.new()
		top.name = "Course"
		top.set_meta("board_y", 2.85)
		tris = 0
		call("_" + g)
		var pack := PackedScene.new()
		pack.pack(top)
		print(g, ": ", error_string(ResourceSaver.save(pack, "res://models/practice/%s.scn" % g, ResourceSaver.FLAG_COMPRESS)), ", ", tris, " triangles")
		top.free()
	quit()


# ---- Pieces ----

func add(kind: String, f: Array, at := Vector3.ZERO, turn := Vector3.ZERO, k := Vector3.ONE) -> void:
	if not bits.has(kind):
		bits[kind] = []
	bits[kind].append_array(RaceShapes.moved(f, Transform3D(Basis.from_euler(turn) * Basis.from_scale(k), at)))


## What's been added so far becomes a piece.
func piece(title: String) -> void:
	var n := Node3D.new()
	n.name = title
	top.add_child(n)
	n.owner = top
	for kind in bits:
		var mi := MeshInstance3D.new()
		mi.name = kind
		mi.mesh = RaceShapes.mesh(bits[kind], not kind.ends_with("Plain"))
		n.add_child(mi)
		mi.owner = top
		tris += bits[kind].reduce(func(a, f): return a + f[0].size() - 2, 0)
	bits = {}


# ---- Shapes ----

func _toward(q: Array, way: Vector3) -> Array:   # (turned to face `way`)
	if (q[2] - q[0]).cross(q[1] - q[0]).dot(way) < 0.0:
		q = q.duplicate()
		q.reverse()
	return q


## A round bar along the points, its color by the piece of it (`tint`: number -> color).
func tube(pts: Array, r: float, tint: Callable, sides := 6, closed := false) -> Array:
	var rings := []
	var n := pts.size()
	for i in n:
		var a: Vector3 = pts[posmod(i - 1, n)] if closed or i > 0 else pts[0]
		var b: Vector3 = pts[(i + 1) % n] if closed or i < n - 1 else pts[n - 1]
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := side.cross(d)
		var ring := []
		for k in sides:
			var t := TAU * k / sides
			ring.append(pts[i] + (side * cos(t) + up * sin(t)) * r)
		rings.append(ring)
	var out := []
	for i in (n if closed else n - 1):
		var c: Color = tint.call(i)
		var j := (i + 1) % n
		for k in sides:
			var l := (k + 1) % sides
			var q := [rings[i][k], rings[i][l], rings[j][l], rings[j][k]]
			out.append([_toward(q, (q[0] + q[1] + q[2] + q[3]) * 0.25 - (pts[i] + pts[j]) * 0.5), c.darkened(0.06 * (k % 2))])
	if not closed:
		for e in [[0, 1], [n - 1, n - 2]]:
			out.append([_toward(rings[e[0]].duplicate(), pts[e[0]] - pts[e[1]]), tint.call(mini(e[0], n - 2))])
	return out


func arc(r: float, from: float, to: float, n: int) -> Array:   # (standing, facing z)
	return range(n + 1).map(func(i): return Vector3(cos(lerpf(from, to, float(i) / n)), sin(lerpf(from, to, float(i) / n)), 0) * r)


## A checkered cloth across the lane, hanging a little lower in the middle.
func banner(wide: float, high: float, y: float, a: Color, b: Color, sag := 0.1, cols := 9, rows := 2) -> Array:
	var out := []
	var at := func(c: float, r: float, z: float) -> Vector3:
		var x := (c / cols - 0.5) * wide
		return Vector3(x, y - r / rows * high - sag * (1.0 - pow(2.0 * x / wide, 2.0)), z)
	for c in cols:
		for r in rows:
			for z in [0.045, -0.045]:
				out.append([_toward([at.call(c, r, z), at.call(c + 1, r, z), at.call(c + 1, r + 1, z), at.call(c, r + 1, z)], Vector3(0, 0, z)), a if (c + r) % 2 else b])
		for r in [0, rows]:
			out.append([_toward([at.call(c, r, 0.045), at.call(c + 1, r, 0.045), at.call(c + 1, r, -0.045), at.call(c, r, -0.045)], Vector3(0, 1 if r == 0 else -1, 0)), b])
	for c in [0, cols]:
		out.append([_toward([at.call(c, 0, 0.045), at.call(c, rows, 0.045), at.call(c, rows, -0.045), at.call(c, 0, -0.045)], Vector3(-1 if c == 0 else 1, 0, 0)), b])
	return out


## A flat round picture made of bands, from the middle out: [how far out (share
## of `r`: a number, or a function of the angle), color (or a function of the step round)].
func disc(r: float, y: float, bands: Array, n := 72) -> Array:
	var out := []
	var far := func(b: int, i: int) -> float:
		if b < 0:
			return 0.0
		var v: Variant = bands[b][0]
		return (v.call(TAU * i / n) if v is Callable else float(v)) * r
	for b in bands.size():
		for i in n:
			var q := []
			for w in [[b - 1, i], [b, i], [b, i + 1], [b - 1, i + 1]]:
				var a: float = TAU * w[1] / n
				var d: float = far.call(w[0], w[1])
				if q.is_empty() or b > 0 or w[0] == b:
					q.append(Vector3(cos(a) * d, y, sin(a) * d))
			var c: Variant = bands[b][1]
			out.append([_toward(q, Vector3.UP), c.call(i) if c is Callable else c])
	return out


## A flower facing z: petals round a gold heart.
func flower(r: float, c: Color, n := 5) -> Array:
	var out := []
	for i in n:
		var a: float = TAU * i / n + PI * 0.5
		var d := Vector3(cos(a), sin(a), 0)
		var s := Vector3(-d.y, d.x, 0)
		var q := [d * r * 0.15, d * r * 0.6 + s * r * 0.42, d * r, d * r * 0.6 - s * r * 0.42]
		for z in [1.0, -1.0]:
			out.append([_toward(q.map(func(p): return p + Vector3(0, 0, z * r * 0.12)), Vector3(0, 0, z)), c if i % 2 else c.lightened(0.18)])
	return out + RaceShapes.moved(RaceShapes.lathe([[-r * 0.24, r * 0.30, PALE_GOLD], [r * 0.24, r * 0.30, PALE_GOLD]], 6, 0.08), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))


## Something lumpy and rounded: a clump of leaves, a stone, a heap of snow.
func lump(r: float, c: Color) -> Array:
	return RaceShapes.boulder(r, c, rng)


func snowcap(r: float, high := 0.6) -> Array:   # (a soft cap of snow, r across)
	return RaceShapes.lathe([[-0.05, r * 0.86, SHADE_SNOW], [0.0, r * 1.05, SNOW], [r * high * 0.55, r * 0.92, SNOW], [r * high, r * 0.45, SNOW]], 8, 0.03, rng.randf() * TAU)


func snowball(r: float) -> Array:
	return RaceShapes.lathe([[-r * 0.92, r * 0.42, SHADE_SNOW], [-r * 0.5, r * 0.88, SNOW], [0.0, r, SNOW], [r * 0.5, r * 0.86, SNOW], [r * 0.88, r * 0.45, SNOW]], 9, 0.02)


## A post with stripes winding up it.
func candy(r: float, high: float, a: Color, b: Color) -> Array:
	var out := []
	var n := 8
	var rows := roundi(high / (r * 1.1))
	for i in rows:
		for k in n:
			var p := func(w: int, h: int) -> Vector3: return Vector3(cos(TAU * w / n + h * 0.35) * r, high * h / rows, sin(TAU * w / n + h * 0.35) * r)
			var q := [p.call(k, i), p.call(k + 1, i), p.call(k + 1, i + 1), p.call(k, i + 1)]
			out.append([_toward(q, (q[0] + q[2]) * Vector3(1, 0, 1)), a if (k / 2) % 2 else b])
	out.append([_toward(range(n).map(func(k): return Vector3(cos(TAU * k / n + rows * 0.35) * r, high, sin(TAU * k / n + rows * 0.35) * r)), Vector3.UP), b])
	return out


## Bamboo: pale rings where it's jointed.
func bamboo(r: float, high: float, c: Color) -> Array:
	var rows := []
	var n := maxi(2, roundi(high / 0.48))
	for i in n:
		var y := high * i / n
		rows.append([y, r * 1.18, c.lightened(0.3)])
		rows.append([y + 0.05, r, c.darkened(0.05 * (i % 2))])
	rows.append([high, r * 0.98, c.lightened(0.3)])
	return RaceShapes.lathe(rows, 7, 0.07)


## A marble column: fluted, on a foot, with a gold top.
func column(r: float, high: float) -> Array:
	var m := Color("#f3eee4")
	return RaceShapes.lathe([[0.0, r * 1.5, m], [0.09, r * 1.5, Color("#ddd5c6")], [0.13, r * 1.12, m], [high * 0.5, r, m], [high - 0.2, r * 0.94, PALE_GOLD], [high - 0.15, r * 1.2, GOLD], [high - 0.08, r * 1.5, PALE_GOLD], [high, r * 1.5, PALE_GOLD]], 12, 0.10)


## A timber post: roughly hewn, a bit uneven.
func timber(r: float, high: float, c: Color) -> Array:
	return RaceShapes.lathe([[0.0, r * 1.15, c.darkened(0.14)], [0.16, r * 1.02, c], [high * 0.45, r * 0.96, c.lightened(0.07)], [high * 0.8, r * 1.03, c], [high, r * 0.98, c.lightened(0.28)]], 7, 0.11, rng.randf() * TAU)


## A length of something round lying across the lane (its shape built standing up).
func across(f: Array, long: float, y: float) -> Array:
	return RaceShapes.moved(f, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(long * 0.5, y, 0)))


# ---- The loop ----

func length() -> float:
	return 4.0 * half + TAU * bend


## The same loop as practice.gd's `at`, round its middle.
func at(s: float, side := 0.0) -> Vector3:
	s = fposmod(s, length())
	var r := bend - side
	var turn := PI * bend
	if s < 2.0 * half:
		return Vector3(-half + s, 0, r)
	s -= 2.0 * half
	if s < turn:
		return Vector3(half + sin(s / bend) * r, 0, cos(s / bend) * r)
	s -= turn
	if s < 2.0 * half:
		return Vector3(half - s, 0, -r)
	s -= 2.0 * half
	return Vector3(-half - sin(s / bend) * r, 0, -cos(s / bend) * r)


## A flat patch of the lane from s0 to s1 and side a to b, bent with it.
func patch(s0: float, s1: float, a: float, b: float, y: float, c: Color) -> Array:
	return [[_toward([at(s0, a), at(s1, a), at(s1, b), at(s0, b)].map(func(v): return v + Vector3.UP * y), Vector3.UP), c]]


func strip(a: float, b: float, y: float, tint: Callable, n := 120) -> Array:   # (all the way round)
	var out := []
	for i in n:
		out += patch(length() * i / n, length() * (i + 1) / n, a, b, y, tint.call(i))
	return out


## A road or kerb for the race island's own shaders: UV is meters across and along.
func ribbon(title: String, a: float, b: float, y: float, every := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 132
	# (Stretched a hair so the blocks or dashes come out even all the way round.)
	var k := roundf(length() / every) * every / length() if every > 0.0 else 1.0
	for i in n:
		var s0 := length() * i / n
		var s1 := length() * (i + 1) / n
		var q := [[s0, a], [s1, a], [s1, b], [s0, b]]
		if (at(s1, b) - at(s0, a)).cross(at(s1, a) - at(s0, a)).y < 0.0:
			q.reverse()
		for j in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(0, 0, 0, 1))
			st.set_uv(Vector2(q[j][1], q[j][0] * k))
			st.add_vertex(at(q[j][0], q[j][1]) + Vector3.UP * y)
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = st.commit()
	top.add_child(mi)
	mi.owner = top
	tris += n * 2


## The start line: two rows of squares across the lane.
func start_line(a: Color, b: Color, y: float, kind := "Plain") -> void:
	for r in 2:
		for c in 8:
			var x := (c / 8.0 - 0.5) * W
			add(kind, patch(0.4 + (r - 1) * W / 8.0, 0.4 + r * W / 8.0, x, x + W / 8.0, y, a if (r + c) % 2 else b))


# ---- What they share ----

const SACK := [[-2.11, 0.16], [-2.04, 0.33], [-1.86, 0.43], [-1.62, 0.45], [-1.38, 0.43], [-1.14, 0.415], [-0.92, 0.37], [-0.80, 0.25], [-0.74, 0.12]]

## The bag that's bonked: a plump sack hanging from a rope (no face on it: the owner's
## wish). `tint`: which row, which facet -> color.
func bag(tint: Callable, rope: Color, shine := false) -> void:
	var kind := "Glow" if shine else "Line"
	var f := RaceShapes.lathe(SACK.map(func(q): return [q[0], q[1], WHITE]), 12, 0.0, PI / 12.0)
	for i in (SACK.size() - 1) * 12:
		f[i][1] = tint.call(i / 12, i % 12)
	f[-2][1] = tint.call(0, 0)
	f[-1][1] = rope
	add(kind, f)
	add("Line", tube([Vector3(0, -0.78, 0), Vector3(0, -0.4, 0), Vector3(0, 0, 0)], 0.035, func(_i): return rope))
	add("Line", RaceShapes.lathe([[-0.80, 0.27, rope], [-0.72, 0.27, rope]], 9, 0.1))


## The mat's slab, under its picture.
func slab(r: float, side: Color, kind := "Line") -> void:
	add(kind, RaceShapes.lathe([[0.0, r, side], [0.075, r, side.lightened(0.15)], [0.1, r * 0.97, side.lightened(0.15)]], 40, 0.0))


func mat_r() -> float:   # (practice.gd's _mat_r)
	return minf(bend - W * 0.5 - 0.25, 1.9)


## Stones, shells, snowballs… round the pool.
func pool_ring(n: int, r: float, make: Callable) -> void:
	for i in n:
		var a: float = TAU * i / n
		add("Line", make.call(i), Vector3(cos(a) * r, 0.05, sin(a) * r), Vector3(0, rng.randf() * TAU, 0), Vector3(1.0, rng.randf_range(1.35, 1.6), 1.0))


func _pool_floor(c: Color) -> void:
	add("Plain", disc(1.12, 0.03, [[1.0, c]], 24))
	add("Water", disc(1.10, 0.26, [[1.0, WHITE]], 24))


# ---- Pip Orchard: timber, leaves, apples and flowers ----

func _orchard() -> void:
	var wood := Color("#b9835a")
	var leaf := Color("#6cbb47")
	var red := Color("#ee5a55")
	var pinks := [Color("#ff9fc0"), WHITE, Color("#ffd45e"), Color("#9cc8ff")]
	ribbon("Road", -W * 0.5, W * 0.5, 0.034, 4.4)
	ribbon("Kerb", W * 0.5, W * 0.5 + 0.15, 0.036, 2.6)
	ribbon("Kerb2", -W * 0.5 - 0.15, -W * 0.5, 0.036, 2.6)
	start_line(Color("#3a3040"), WHITE, 0.042)
	piece("Track")

	var x := W * 0.5 + 0.12
	for side in [-1.0, 1.0]:
		add("Line", timber(0.14, 2.45, wood), Vector3(side * x, 0, 0))
		for k in 3:
			var a: float = TAU * k / 3.0 + side
			add("Line", lump(0.15, Color("#b9b2a6")), Vector3(side * x + cos(a) * 0.17, 0.02, sin(a) * 0.17))
		add("Line", lump(0.33, leaf), Vector3(side * x, 2.42, 0))
		add("Line", lump(0.22, leaf.lightened(0.08)), Vector3(side * (x - 0.26), 2.36, 0.08))
		for q in [[0.10, 2.44, 0.30], [-0.24, 2.36, -0.22], [0.27, 2.36, -0.10]]:
			add("Line", RaceShapes.lathe([[-0.085, 0.04, red.darkened(0.1)], [-0.05, 0.085, red], [0.03, 0.095, red.lightened(0.08)], [0.08, 0.05, red.lightened(0.16)]], 7, 0.05), Vector3(side * (x + q[0]), q[1], q[2]))
	add("Line", across(timber(0.10, W + 0.6, wood), W + 0.6, 2.28))
	add("Line", banner(W - 0.02, 0.46, 2.2, Color("#3a3040"), WHITE))
	piece("Gate")

	add("Line", RaceShapes.trunk(0.15, W * 0.86), Vector3(0, 0.15, 0))
	for q in [[-0.5, 0.2], [0.42, 0.26]]:
		add("Plain", RaceShapes.lathe([[-0.02, q[1], Color("#6fae3e")], [0.025, q[1] * 0.75, Color("#8fcf4e")], [0.04, q[1] * 0.3, Color("#8fcf4e")]], 7, 0.08), Vector3(q[0], 0.282, 0), Vector3.ZERO, Vector3(1, 1, 0.45))
	add("Line", flower(0.12, pinks[0]), Vector3(0.12, 0.34, -0.03), Vector3(-1.1, 0, 0))
	piece("Log")

	_pool_floor(Color("#2f7fd6"))
	pool_ring(15, 1.17, func(i): return lump([0.25, 0.21, 0.28][i % 3], [Color("#c9c2b5"), Color("#b5afa5"), Color("#d8d0c0")][i % 3]))
	add("Plain", RaceShapes.pad(0.26, 0.6), Vector3(0.74, 0.25, 0.28), Vector3.ZERO, Vector3(1, 0.4, 1))
	add("Plain", RaceShapes.pad(0.2, 2.6), Vector3(-0.76, 0.25, -0.3), Vector3.ZERO, Vector3(1, 0.4, 1))
	add("Plain", RaceShapes.lotus(0.17, Color("#ff9fc0")), Vector3(0.70, 0.275, 0.26))
	for q in [[1.32, 0.75], [-1.38, 0.55], [-0.9, -1.2]]:
		for k in 5:   # tufts by the stones
			var a: float = TAU * k / 5.0
			add("Plain", RaceShapes.lathe([[0.0, 0.035, leaf.darkened(0.12)], [0.36 - 0.05 * (k % 3), 0.0, leaf]], 3, 0.1), Vector3(q[0] + cos(a) * 0.06, 0, q[1] + sin(a) * 0.06), Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4))
	piece("Pool")

	add("Line", tube(arc(0.86, 0.0, TAU, 40).slice(0, 40), 0.08, func(i): return leaf if (i / 2) % 2 else leaf.lightened(0.12), 7, true))
	for i in 8:   # flowers all round, on both faces
		var a: float = TAU * (i + 0.5) / 8.0
		for z in [-1.0, 1.0]:
			add("Plain", flower(0.19 if i % 2 else 0.16, pinks[i % 4]), Vector3(cos(a) * 0.86, sin(a) * 0.86, z * 0.085), Vector3(0, 0, a))
	piece("Hoop")
	for side in [-1.0, 1.0]:
		add("Line", timber(0.062, 1.86, wood), Vector3(side * 0.94, 0, 0))
		add("Line", lump(0.13, Color("#b9b2a6")), Vector3(side * 0.94, 0.0, 0.05))
		add("Line", lump(0.12, leaf), Vector3(side * 0.96, 1.78, 0))
	piece("Posts")

	x = W * 0.5 + 0.1
	for side in [-1.0, 1.0]:
		add("Line", timber(0.11, 2.66, wood), Vector3(side * x, 0, 0))
		add("Line", tube([Vector3(side * x, 1.95, 0), Vector3(side * (x - 0.42), 2.46, 0)], 0.055, func(_i): return wood.lightened(0.1)))
		add("Line", lump(0.17, Color("#b9b2a6")), Vector3(side * x, 0.0, 0.1))
	add("Line", across(timber(0.10, W + 0.75, wood), W + 0.75, 2.5))
	add("Line", tube(arc(0.13, 0, TAU, 8).slice(0, 8).map(func(p): return Vector3(0, 2.5 + p.y, p.x)), 0.035, func(_i): return Color("#f1dcae"), 5, true))
	piece("Frame")
	var sack := Color("#e8c892")
	bag(func(r, k): return (Color("#f4989a") if r in [1, 5] else sack).darkened(0.05 * ((r + k) % 2)), Color("#c99a5e"))
	add("Line", RaceShapes.block(Vector3(0.19, 0.22, 0.05), Vector3.ZERO, Color("#8fcf5e")), Vector3(0.23, -1.72, -0.38), Vector3(0, -0.55, 0.15))
	for k in 7:   # straw poking out on top
		var a: float = TAU * k / 7.0
		add("Line", RaceShapes.lathe([[0.0, 0.035, Color("#f2cf62")], [0.24, 0.0, PALE_GOLD]], 3, 0.1), Vector3(cos(a) * 0.1, -0.74, sin(a) * 0.1), Vector3(sin(a) * 0.7, 0, -cos(a) * 0.7))
	piece("Bag")

	var r := mat_r()
	slab(r, Color("#d9b382"))
	var petal := func(k: float) -> Callable: return func(a): return k * (0.80 + 0.20 * absf(cos(a * 4.0)))
	add("Plain", disc(r * 0.97, 0.105, [[0.22, func(i): return GOLD.darkened(0.04 * (i % 2))], [0.27, Color("#e39a3a")], [petal.call(0.55), func(i): return Color("#ffd1e0") if (i / 9) % 2 else Color("#ffc2d6")], [petal.call(0.80), func(i): return Color("#ff9fc0") if (i / 9) % 2 else Color("#f98fb3")],
		[0.90, Color("#8fcf5e")], [0.95, WHITE], [1.0, Color("#6cbb47")]]))
	piece("Mat")


# ---- Sunny Shores: surfboards, bamboo, rope and shells ----

## A surfboard standing on its tail (its broad side facing x).
func surfboard(high: float, wide: float, a: Color, b: Color) -> Array:
	var out := []
	var n := 12
	var w := func(t: float) -> float: return wide * pow(sin(PI * clampf(0.10 + t * 0.86, 0.0, 1.0)), 0.62)
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var c: Color = b if i in [2, 8, 9] else a
		for s in [-1.0, 1.0]:
			for z in [[-1.0, -0.09], [-0.09, 0.09], [0.09, 1.0]]:
				var q := [Vector3(s * 0.05, t0 * high, z[0] * w.call(t0)), Vector3(s * 0.05, t0 * high, z[1] * w.call(t0)), Vector3(s * 0.05, t1 * high, z[1] * w.call(t1)), Vector3(s * 0.05, t1 * high, z[0] * w.call(t1))]
				for p in 4:   # (thinner towards its rails)
					q[p].x *= 0.45 if absf(q[p].z) > w.call(t0 if p < 2 else t1) * 0.5 else 1.0
				out.append([_toward(q, Vector3(s, 0, 0)), WHITE if z[1] - z[0] < 0.3 else c])
			var e := [Vector3(0.0225, t0 * high, s * w.call(t0)), Vector3(-0.0225, t0 * high, s * w.call(t0)), Vector3(-0.0225, t1 * high, s * w.call(t1)), Vector3(0.0225, t1 * high, s * w.call(t1))]
			out.append([_toward(e, Vector3(0, 0, s)), c.darkened(0.1)])
	for t in [0.0, 1.0]:
		var q := [Vector3(0.0225, t * high, w.call(t)), Vector3(0.05, t * high, 0), Vector3(0.0225, t * high, -w.call(t)), Vector3(-0.0225, t * high, -w.call(t)), Vector3(-0.05, t * high, 0), Vector3(-0.0225, t * high, w.call(t))]
		out.append([_toward(q, Vector3(0, t * 2.0 - 1.0, 0)), a])
	return out


func starfish(r: float, c: Color) -> Array:   # (lying flat)
	var out := []
	for i in 10:
		var p := func(k: int) -> Vector3: return Vector3(cos(TAU * k / 10.0), 0, sin(TAU * k / 10.0)) * r * (1.0 if k % 2 == 0 else 0.45)
		var hub := Vector3(0, r * 0.28, 0)
		out.append([_toward([hub, p.call(i), p.call(i + 1)], Vector3.UP), c if i % 2 else c.lightened(0.16)])
		out.append([_toward([Vector3(0, -0.02, 0), p.call(i), p.call(i + 1)], Vector3.DOWN), c])
	return out


## A scallop shell lying on its back edge, ribs fanning out.
func shell(r: float, c: Color) -> Array:
	var out := []
	for i in 8:
		var p := func(k: int, h: float) -> Vector3:
			var a: float = PI * (0.08 + 0.84 * k / 8.0)
			return Vector3(cos(a), 0, sin(a)) * r * (1.0 if k % 2 else 0.92) + Vector3(0, h, 0)
		out.append([_toward([Vector3(0, 0.02, 0), p.call(i, 0.03), p.call(i + 1, 0.03)].map(func(v): return v + Vector3(0, 0.10 * r * 3.0 * v.length(), 0)), Vector3.UP), c if i % 2 else c.lightened(0.2)])
	return out


func rope_round(at_y: float, r: float, turns := 3) -> Array:
	var out := []
	for i in turns:
		out += RaceShapes.lathe([[at_y + i * 0.055, r, Color("#f1dcae")], [at_y + i * 0.055 + 0.05, r, Color("#f1dcae")]], 8, 0.12, i * 0.4)
	return out


func _beach() -> void:
	var cane := Color("#e0b866")
	var sea := Color("#35c1e6")
	var coral := Color("#ff8a6b")
	var tones := [Color("#d9ab78"), Color("#cf9f6c"), Color("#e3b988"), Color("#d4a470")]
	var n := roundi(length() / 0.36)
	add("Plain", strip(-W * 0.5 - 0.02, W * 0.5 + 0.02, 0.02, func(_i): return Color("#94694a")))
	for i in n:   # a boardwalk
		var s0 := length() * i / n + 0.018
		var s1 := length() * (i + 1) / n - 0.018
		var c: Color = tones[rng.randi() % 4]
		var a: float = -W * 0.5 - rng.randf_range(0.02, 0.12)
		var b: float = W * 0.5 + rng.randf_range(0.02, 0.12)
		add("Plain", patch(s0, s1, a, b, 0.045, c))
		for e in [a + 0.13, b - 0.17]:   # (nails)
			add("Plain", patch((s0 + s1) * 0.5 - 0.02, (s0 + s1) * 0.5 + 0.02, e, e + 0.04, 0.05, Color("#8a6448")))
	start_line(Color("#2a93c4"), WHITE, 0.056)
	for q in [[0.18, -1.32, 0.13, 0], [0.31, 1.3, 0.11, 1], [0.52, -1.36, 0.12, 1], [0.66, -1.3, 0.13, 0], [0.80, 1.34, 0.12, 1], [0.93, -1.33, 0.12, 0]]:   # washed up beside it
		add("Plain", starfish(q[2], coral) if q[3] else shell(q[2], Color("#ffd3c2")), at(q[0] * length(), q[1]) + Vector3.UP * 0.02, Vector3(0, q[0] * 20.0, 0))
	piece("Track")

	var x := W * 0.5 + 0.14
	for side in [-1.0, 1.0]:
		add("Line", surfboard(2.62, 0.30, [sea, coral][int(side > 0)], [Color("#ffd45e"), WHITE][int(side > 0)]), Vector3(side * (x + 0.05), 0.0, 0))
		add("Plain", RaceShapes.lathe([[0.0, 0.46, Color("#f3d9a0")], [0.09, 0.32, Color("#f8e4b4")], [0.15, 0.12, Color("#f8e4b4")]], 9, 0.05), Vector3(side * x, 0, 0))
	add("Line", across(bamboo(0.06, W + 0.42, cane), W + 0.42, 2.2))
	add("Line", banner(W - 0.02, 0.44, 2.14, Color("#2a93c4"), WHITE, 0.12))
	for side in [-1.0, 1.0]:
		add("Line", RaceShapes.moved(rope_round(-0.08, 0.085), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)), Vector3(side * (x - 0.15), 2.2, 0))
	piece("Gate")

	var drift := Color("#c9ab8b")   # driftwood
	add("Line", across(RaceShapes.lathe([[0.0, 0.10, drift.darkened(0.1)], [0.1, 0.145, drift], [0.6, 0.15, drift.lightened(0.1)], [1.1, 0.135, drift], [W * 0.86, 0.10, Color("#ecd9bd")]], 7, 0.12, 0.3), W * 0.86, 0.14))
	add("Line", tube([Vector3(0.36, 0.2, 0), Vector3(0.5, 0.36, 0.05)], 0.04, func(_i): return drift.lightened(0.1), 5))
	add("Line", starfish(0.14, coral), Vector3(-0.32, 0.27, 0.0), Vector3(0, 0.3, 0))
	piece("Log")

	_pool_floor(Color("#1f8fce"))
	pool_ring(17, 1.17, func(i): return lump([0.23, 0.2, 0.25][i % 3], [Color("#f0dcb4"), Color("#e6cb9d"), Color("#f7ead0")][i % 3]))
	add("Line", starfish(0.2, coral), Vector3(1.06, 0.29, 0.34), Vector3(0.2, 0.5, -0.3))
	add("Line", shell(0.2, Color("#ffb7a3")), Vector3(-1.1, 0.27, 0.1), Vector3(0, 1.8, 0))
	var float_y := 0.31   # a swimming ring bobbing at the side
	add("Line", tube(range(16).map(func(i): return Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0)) * 0.2), 0.075, func(i): return coral if (i / 2) % 2 else WHITE, 6, true), Vector3(0.72, float_y, -0.32))
	piece("Pool")

	add("Line", ring_hoop(0.86, 0.10, coral))
	for i in 4:   # the rope looped round it
		var a: float = TAU * i / 4.0
		add("Line", tube(range(7).map(func(k): return Vector3(cos(a + k * TAU / 24.0), sin(a + k * TAU / 24.0), 0) * (0.98 + 0.10 * sin(PI * k / 6.0))), 0.022, func(_i): return Color("#f1dcae"), 5))
	piece("Hoop")
	for side in [-1.0, 1.0]:
		add("Line", bamboo(0.06, 1.95, cane), Vector3(side * 1.0, 0, 0))
		add("Line", rope_round(1.76, 0.088, 3), Vector3(side * 1.0, 0, 0))
		add("Plain", RaceShapes.lathe([[0.0, 0.24, Color("#f3d9a0")], [0.08, 0.13, Color("#f8e4b4")], [0.1, 0.05, Color("#f8e4b4")]], 8, 0.05), Vector3(side * 1.0, 0, 0))
	piece("Posts")

	x = W * 0.5 + 0.1
	for side in [-1.0, 1.0]:
		add("Line", bamboo(0.085, 2.72, cane), Vector3(side * x, 0, 0))
		add("Line", rope_round(2.41, 0.125, 3), Vector3(side * x, 0, 0))
		add("Plain", RaceShapes.lathe([[0.0, 0.36, Color("#f3d9a0")], [0.09, 0.2, Color("#f8e4b4")], [0.12, 0.08, Color("#f8e4b4")]], 9, 0.05), Vector3(side * x, 0, 0))
	add("Line", across(bamboo(0.075, W + 0.7, cane), W + 0.7, 2.5))
	piece("Frame")
	bag(func(r, k): return ([WHITE, sea, sea, WHITE, WHITE, WHITE, coral, WHITE][r] as Color).darkened(0.04 * (k % 2)), Color("#f1dcae"))
	piece("Bag")

	var r := mat_r()
	slab(r, Color("#f1dcae"))
	add("Plain", disc(r * 0.97, 0.105, [[0.24, sea], [0.30, WHITE], [0.84, func(i): return [Color("#ffd45e"), Color("#fff1cf"), coral, Color("#fff1cf")][(i / 3) % 4]], [0.90, WHITE], [1.0, sea]]))
	add("Plain", starfish(r * 0.17, Color("#ffd45e")), Vector3(0, 0.108, 0))
	piece("Mat")


func ring_hoop(r: float, thick: float, c: Color) -> Array:   # (raceway's hoop, as faces)
	var out := []
	var n := 40
	var m := 6
	var p := func(i: int, k: int, fat: float) -> Vector3:
		var q := r + cos(TAU * k / m) * thick * fat
		return Vector3(cos(TAU * i / n) * q, sin(TAU * i / n) * q, sin(TAU * k / m) * thick * fat)
	for i in n:
		var col: Color = WHITE if (i / 5) % 2 else c
		for k in m:
			out.append([[p.call(i, k, 1.0), p.call(i, k + 1, 1.0), p.call(i + 1, k + 1, 1.0), p.call(i + 1, k, 1.0)], col.darkened(0.06 * (k % 2))])
	return out


# ---- Frosty Field: candy stripes, ice and snow ----

func _frost() -> void:
	var red := Color("#ef5f6c")
	var ice := Color("#a6dcf5")
	var blue := Color("#7d93ee")
	var wood := Color("#a5765a")
	ribbon("Road", -W * 0.5, W * 0.5, 0.034, 4.4)
	start_line(Color("#5a78c8"), WHITE, 0.042)
	var n := 110
	for side in [-1.0, 1.0]:   # snow shoveled up along both edges
		var e := []
		for i in n:
			e.append([0.07 + 0.045 * sin(i * 1.7) * sin(i * 0.61 + side) + rng.randf_range(0.0, 0.02), 0.20 + 0.05 * sin(i * 1.1 + side)])
		for i in n:
			var s0 := length() * i / n
			var s1 := length() * (i + 1) / n
			var q0: Array = e[i]
			var q1: Array = e[(i + 1) % n]
			var row := func(s: float, q: Array) -> Array: return [at(s, side * (W * 0.5 - 0.03)) + Vector3.UP * 0.02, at(s, side * (W * 0.5 + 0.06)) + Vector3.UP * q[0], at(s, side * (W * 0.5 + q[1])) + Vector3.UP * 0.01]
			var a: Array = row.call(s0, q0)
			var b: Array = row.call(s1, q1)
			for k in 2:
				add("Plain", [[_toward([a[k], b[k], b[k + 1], a[k + 1]], Vector3.UP), (SHADE_SNOW if k == 0 else SNOW).darkened(0.02 * (i % 2))]])
	piece("Track")

	var x := W * 0.5 + 0.14
	for side in [-1.0, 1.0]:
		add("Line", candy(0.13, 2.34, red, WHITE), Vector3(side * x, 0, 0))
		add("Line", snowball(0.23), Vector3(side * x, 2.44, 0))
		add("Plain", snowball(0.32), Vector3(side * x, 0.0, 0.02), Vector3.ZERO, Vector3(1.1, 0.55, 1.1))
	add("Line", across(timber(0.085, W + 0.2, wood), W + 0.2, 2.2))
	add("Line", tube(range(9).map(func(i): return Vector3((i / 8.0 - 0.5) * (W - 0.05), 2.30 + 0.02 * sin(i * 2.3), 0)), 0.085, func(i): return SNOW if i % 2 else SNOW.darkened(0.03), 7))
	add("Line", banner(W - 0.02, 0.44, 2.14, Color("#5a78c8"), WHITE, 0.06))
	for i in 7:   # icicles
		add("Line", RaceShapes.lathe([[0.0, 0.0, ice], [0.14 + 0.09 * (i % 3), 0.045, ice.lightened(0.4)]].map(func(q): return q), 5, 0.1), Vector3((i - 3) * W / 7.4, 1.50 - 0.09 * (i % 3) + 0.012 * absf(i - 3.0), 0))
	piece("Gate")

	add("Line", RaceShapes.trunk(0.15, W * 0.86), Vector3(0, 0.15, 0))
	add("Line", tube(range(8).map(func(i): return Vector3((i / 7.0 - 0.5) * W * 0.7, 0.26 + 0.02 * sin(i * 1.9), 0.0)), 0.10, func(i): return SNOW if i % 2 else SNOW.darkened(0.03), 7))
	piece("Log")

	_pool_floor(Color("#3f8fd8"))
	for i in 13:   # an ice hole: chunks of ice and heaps of snow
		var a: float = TAU * i / 13.0
		var here := Vector3(cos(a), 0, sin(a)) * 1.18
		if i % 3 == 0:
			add("Line", RaceShapes.lathe([[0.0, 0.24, ice.darkened(0.08)], [0.30, 0.21, ice.lightened(0.25)], [0.42, 0.10, ice.lightened(0.45)]], 5, 0.10), here, Vector3(0.1, a, 0.12))
		else:
			add("Line", snowball(0.27 + 0.03 * (i % 2)), here + Vector3.UP * 0.13, Vector3(0, a, 0), Vector3(1.0, 0.85, 1.0))
	add("Line", RaceShapes.lathe([[0.0, 0.2, ice.lightened(0.3)], [0.05, 0.19, SNOW]], 6, 0.03), Vector3(0.76, 0.245, 0.22))
	add("Line", RaceShapes.lathe([[0.0, 0.14, ice.lightened(0.3)], [0.05, 0.13, SNOW]], 5, 0.03), Vector3(-0.74, 0.245, -0.34))
	piece("Pool")

	add("Line", ring_hoop(0.86, 0.085, Color("#8fd0f2")))
	add("Line", tube(arc(0.94, PI * 0.18, PI * 0.82, 12), 0.085, func(i): return SNOW if i % 2 else SNOW.darkened(0.03), 7))
	for i in 3:
		add("Line", RaceShapes.lathe([[0.0, 0.0, ice], [0.15 + 0.06 * (i % 2), 0.04, ice.lightened(0.4)]], 5, 0.1), Vector3((i - 1) * 0.3, 0.55 - 0.05 * absf(i - 1.0) - 0.03 * (i % 2), 0))
	piece("Hoop")
	for side in [-1.0, 1.0]:
		add("Line", candy(0.06, 1.82, red, WHITE), Vector3(side * 0.96, 0, 0))
		add("Line", snowcap(0.11), Vector3(side * 0.97, 1.86, 0))
		add("Plain", snowball(0.2), Vector3(side * 0.96, 0.0, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	piece("Posts")

	x = W * 0.5 + 0.1
	for side in [-1.0, 1.0]:
		add("Line", timber(0.11, 2.62, wood), Vector3(side * x, 0, 0))
		add("Line", tube([Vector3(side * x, 1.95, 0), Vector3(side * (x - 0.42), 2.46, 0)], 0.055, func(_i): return wood.lightened(0.1)))
		add("Line", snowcap(0.16), Vector3(side * x, 2.64, 0))
		add("Plain", snowball(0.3), Vector3(side * x, 0.0, 0), Vector3.ZERO, Vector3(1.1, 0.55, 1.1))
	add("Line", across(timber(0.10, W + 0.7, wood), W + 0.7, 2.5))
	add("Line", tube(range(9).map(func(i): return Vector3((i / 8.0 - 0.5) * (W - 0.25), 2.60 + 0.02 * sin(i * 1.7), 0)), 0.085, func(i): return SNOW if i % 2 else SNOW.darkened(0.03), 7))
	piece("Frame")
	var knit := func(r, k):   # like the winter hat
		if r in [2, 5]:
			return red if k % 2 else WHITE
		if r in [1, 6]:
			return WHITE if k % 2 else blue
		return blue.lightened(0.06 * (k % 2))
	bag(knit, Color("#f7f2e6"))
	add("Line", snowball(0.14), Vector3(0, -0.74, 0))   # (with a bobble)
	piece("Bag")

	var r := mat_r()
	slab(r, Color("#cfe6f7"))
	add("Plain", disc(r * 0.97, 0.105, [[0.84, func(i): return ice.lightened(0.12 if (i / 6) % 2 else 0.2)], [0.90, blue], [1.0, SNOW]]))
	for i in 6:   # a snowflake
		var turn := TAU * i / 6.0
		var arm := func(q: Array) -> void: add("Plain", [[_toward(q.map(func(p): return Vector3(p.x, 0.11, p.y) * Vector3(r, 1, r)), Vector3.UP), WHITE]], Vector3.ZERO, Vector3(0, turn, 0))
		arm.call([Vector2(0, -0.035), Vector2(0.70, -0.035), Vector2(0.74, 0), Vector2(0.70, 0.035), Vector2(0, 0.035)])
		for q in [[0.30, 0.20], [0.50, 0.15]]:
			for s in [-1.0, 1.0]:
				arm.call([Vector2(q[0], 0), Vector2(q[0] + q[1] * 0.8, s * q[1]), Vector2(q[0] + q[1] * 0.8 + 0.06, s * (q[1] - 0.03)), Vector2(q[0] + 0.09, 0)])
	piece("Mat")


# ---- Temple Terrace: marble, blue and gold ----

func leaf(long: float, wide: float, c: Color) -> Array:   # (a laurel leaf along y)
	var out := []
	for s in [-1.0, 1.0]:
		for z in [1.0, -1.0]:
			out.append([_toward([Vector3(0, 0, 0.035 * z), Vector3(s * wide, long * 0.45, 0), Vector3(0, long, 0.01 * z)], Vector3(s * 0.2, 0, z)), c if s > 0 else c.lightened(0.2)])
	return out


func _hero() -> void:
	var marble := Color("#f3eee4")
	var blue := Color("#4f8fe0")
	var stones := [Color("#efe5d2"), Color("#e7dac3"), Color("#f5eddd"), Color("#ebdfca")]
	top.set_meta("board_y", 3.12)
	add("Plain", strip(-W * 0.5, W * 0.5, 0.02, func(_i): return Color("#c9b99c")))
	var n := roundi(length() / 0.66)
	for i in n:   # flagstones, every other row shifted
		var s0 := length() * i / n + 0.014
		var s1 := length() * (i + 1) / n - 0.014
		var cuts := [-W * 0.5, -W * 0.17, W * 0.17, W * 0.5] if i % 2 else [-W * 0.5, -W * 0.33, 0.0, W * 0.33, W * 0.5]
		for k in cuts.size() - 1:
			add("Plain", patch(s0, s1, cuts[k] + 0.014, cuts[k + 1] - 0.014, 0.036, stones[rng.randi() % 4]))
	for side in [-1.0, 1.0]:   # a border: gold, then blue and white blocks
		add("Plain", strip(side * W * 0.5, side * (W * 0.5 + 0.05), 0.04, func(_i): return GOLD))
		add("Plain", strip(side * (W * 0.5 + 0.05), side * (W * 0.5 + 0.17), 0.04, func(i): return blue if (i / 2) % 2 else WHITE, 176))
	start_line(blue.darkened(0.25), WHITE, 0.046)
	piece("Track")

	var x := W * 0.5 + 0.16
	for side in [-1.0, 1.0]:
		add("Line", column(0.13, 2.14), Vector3(side * x, 0, 0))
	var wide := W + 0.76
	add("Line", RaceShapes.block(Vector3(wide, 0.20, 0.42), Vector3(0, 2.24, 0), marble))
	for i in 11:
		for z in [1.0, -1.0]:
			add("Plain", RaceShapes.block(Vector3(0.12, 0.10, 0.02), Vector3((i - 5) * wide / 11.6, 2.24, z * 0.215), blue if i % 2 else GOLD))
	var roof := [Vector3(-wide * 0.54, 2.34, 0), Vector3(wide * 0.54, 2.34, 0), Vector3(0, 2.78, 0)]
	for z in [0.25, -0.25]:
		add("Line", [[_toward(roof.map(func(p): return p + Vector3(0, 0, z)), Vector3(0, 0, z)), marble]])
		add("Plain", [[_toward([Vector3(-wide * 0.36, 2.385, z * 1.02), Vector3(wide * 0.36, 2.385, z * 1.02), Vector3(0, 2.68, z * 1.02)], Vector3(0, 0, z)), blue]])
		add("Plain", RaceShapes.moved(RaceShapes.lathe([[-0.01, 0.085, PALE_GOLD], [0.01, 0.085, PALE_GOLD]], 8, 0.05), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.485, z * 1.04))))
	add("Line", [[_toward([roof[0] + Vector3(0, 0, 0.25), roof[1] + Vector3(0, 0, 0.25), roof[1] - Vector3(0, 0, 0.25), roof[0] - Vector3(0, 0, 0.25)], Vector3.DOWN), marble]])
	for side in [0, 1]:   # rows of tiles
		for k in 7:
			var a: Vector3 = roof[side].lerp(roof[2], k / 7.0)
			var b: Vector3 = roof[side].lerp(roof[2], (k + 1) / 7.0)
			add("Line", [[_toward([a + Vector3(0, 0, 0.25), b + Vector3(0, 0, 0.25), b - Vector3(0, 0, 0.25), a - Vector3(0, 0, 0.25)], Vector3(side * 2 - 1, 1, 0)), blue.lightened(0.10) if k % 2 else blue]])
	add("Line", banner(W - 0.06, 0.40, 2.12, blue.darkened(0.25), WHITE, 0.08))
	piece("Gate")

	var flute := RaceShapes.lathe([[0.0, 0.17, PALE_GOLD], [0.1, 0.17, marble], [0.13, 0.145, marble], [W * 0.86 - 0.13, 0.145, PALE_GOLD], [W * 0.86 - 0.1, 0.17, PALE_GOLD], [W * 0.86, 0.17, marble]], 12, 0.12)
	add("Line", across(flute, W * 0.86, 0.165))
	piece("Log")

	_pool_floor(Color("#3f8be0"))
	for q in [[1.02, 1.36, 0.0, 0.34, marble], [0.98, 1.42, 0.34, 0.44, Color("#fbf7ee")]]:   # a marble basin
		for i in 16:
			var c: Color = (q[4] as Color).darkened(0.05 * (i % 2))
			var p := func(r: float, k: int, y: float) -> Vector3: return Vector3(cos(TAU * k / 16.0) * r, y, sin(TAU * k / 16.0) * r)
			var out := Vector3(cos(TAU * (i + 0.5) / 16.0), 0, sin(TAU * (i + 0.5) / 16.0))
			add("Line", [[_toward([p.call(q[1], i, q[2]), p.call(q[1], i + 1, q[2]), p.call(q[1], i + 1, q[3]), p.call(q[1], i, q[3])], out), c],
				[_toward([p.call(q[0], i, q[2]), p.call(q[0], i + 1, q[2]), p.call(q[0], i + 1, q[3]), p.call(q[0], i, q[3])], -out), c.darkened(0.08)],
				[_toward([p.call(q[0], i, q[3]), p.call(q[0], i + 1, q[3]), p.call(q[1], i + 1, q[3]), p.call(q[1], i, q[3])], Vector3.UP), c]])
			if q[2] == 0.0:
				add("Plain", [[_toward([p.call(1.375, i, 0.12), p.call(1.375, i + 1, 0.12), p.call(1.375, i + 1, 0.23), p.call(1.375, i, 0.23)], out), blue if i % 2 else GOLD]])
	add("Plain", RaceShapes.lotus(0.16, Color("#ffd9e6")), Vector3(0.7, 0.26, 0.22))
	add("Plain", RaceShapes.lotus(0.12, WHITE), Vector3(-0.68, 0.26, -0.3))
	piece("Pool")

	add("Line", tube(arc(0.86, 0.0, TAU, 36).slice(0, 36), 0.05, func(i): return GOLD.darkened(0.05 * (i % 2)), 6, true))
	for side in [-1.0, 1.0]:   # a laurel wreath, open at the top
		for i in 11:
			var a: float = -PI * 0.5 + side * (0.22 + i * 0.255)
			for z in [-1.0, 1.0]:
				add("Plain", leaf(0.30, 0.085, PALE_GOLD if i % 2 else Color("#eab02e")), Vector3(cos(a), sin(a), 0) * 0.86 + Vector3(0, 0, z * 0.04), Vector3(z * 0.35, 0, a + (0.0 if side > 0 else PI) + z * side * 0.42))
	add("Line", lump(0.10, blue), Vector3(0, -0.92, 0))
	piece("Hoop")
	for side in [-1.0, 1.0]:
		add("Line", column(0.07, 1.86), Vector3(side * 0.96, 0, 0))
	piece("Posts")

	x = W * 0.5 + 0.13
	for side in [-1.0, 1.0]:
		add("Line", column(0.12, 2.4), Vector3(side * x, 0, 0))
		add("Line", RaceShapes.lathe([[2.6, 0.13, PALE_GOLD], [2.68, 0.13, GOLD], [2.78, 0.05, PALE_GOLD]], 8, 0.06), Vector3(side * x, 0, 0))
	add("Line", RaceShapes.block(Vector3(W + 0.72, 0.2, 0.32), Vector3(0, 2.5, 0), marble))
	for i in 11:
		for z in [1.0, -1.0]:
			add("Plain", RaceShapes.block(Vector3(0.11, 0.09, 0.02), Vector3((i - 5) * 0.225, 2.5, z * 0.165), blue if i % 2 else GOLD))
	piece("Frame")
	var silk := func(r, k):
		if r in [1, 6]:
			return GOLD.lightened(0.12 * (k % 2))
		if r == 2:
			return WHITE if k % 2 else blue.darkened(0.12)
		return blue.lightened(0.05 * (k % 2))
	bag(silk, GOLD)
	piece("Bag")

	var r := mat_r()
	slab(r, marble)
	add("Plain", disc(r * 0.97, 0.105, [[0.26, GOLD], [0.30, Color("#e39a3a")], [func(a): return 0.36 + 0.30 * absf(fposmod(a * 12.0 / TAU, 1.0) * 2.0 - 1.0), func(i): return PALE_GOLD if (i / 3) % 2 else GOLD], [0.74, WHITE], [0.79, blue], [0.91, func(i): return blue if (i / 2) % 2 else WHITE], [0.96, blue], [1.0, GOLD]]))
	piece("Mat")


# ---- Neon Night: tubes of light ----

func _neon() -> void:
	var pink := Color("#ff62c8")
	var cyan := Color("#6fe8ff")
	var violet := Color("#a078ff")
	var dark := Color("#32276e")
	var night := Color("#241a57")
	add("Plain", strip(-W * 0.5, W * 0.5, 0.03, func(i): return dark if (i / 2) % 2 else dark.lightened(0.05)))
	for side in [-1.0, 1.0]:
		add("GlowPlain", strip(side * (W * 0.5 + 0.0), side * (W * 0.5 + 0.09), 0.04, func(_i): return cyan))
		add("GlowPlain", strip(side * (W * 0.5 - 0.2), side * (W * 0.5 - 0.17), 0.038, func(_i): return pink))
	var n := roundi(length() / 1.7)
	for i in n:   # arrows of light the way they run
		var s := length() * (i + 0.5) / n
		var c := [pink, violet, cyan][i % 3] as Color
		for side in [-1.0, 1.0]:
			var q := [[0.30, 0.0], [0.42, 0.0], [0.08, side * 0.42], [-0.04, side * 0.42]].map(func(p): return at(s + p[0], p[1]) + Vector3.UP * 0.038)
			add("GlowPlain", [[_toward(q, Vector3.UP), c]])
	start_line(night, cyan, 0.044, "GlowPlain")
	piece("Track")

	var x := W * 0.5 + 0.14
	var frame := func(y: float, r: float, inset: float) -> Array: return [Vector3(-x + inset, 0.1, 0), Vector3(-x + inset, y - 0.36, 0), Vector3(-x + inset + 0.36, y, 0), Vector3(x - inset - 0.36, y, 0), Vector3(x - inset, y - 0.36, 0), Vector3(x - inset, 0.1, 0)]
	add("Glow", tube(frame.call(2.56, 0, 0.0), 0.07, func(i): return [pink, pink, violet, pink, pink][i], 6))
	add("Glow", tube(frame.call(2.40, 0, 0.17), 0.04, func(_i): return cyan, 6))
	for side in [-1.0, 1.0]:
		add("Line", RaceShapes.lathe([[0.0, 0.30, night], [0.12, 0.27, violet], [0.17, 0.27, night], [0.24, 0.14, night]], 6, 0.08), Vector3(side * (x - 0.08), 0, 0))
	add("Glow", banner(W - 0.36, 0.42, 2.30, night, Color("#e9fbff"), 0.05))
	piece("Gate")

	add("Glow", across(RaceShapes.lathe([[0.0, 0.09, violet], [W * 0.29, 0.09, pink], [W * 0.57, 0.09, cyan], [W * 0.86, 0.09, cyan]], 8, 0.04), W * 0.86, 0.17))
	for side in [-1.0, 0.0, 1.0]:
		add("Line", RaceShapes.lathe([[0.0, 0.12, night], [0.10, 0.13, dark.lightened(0.15)], [0.29, 0.11, dark.lightened(0.15)]], 6, 0.1), Vector3(side * W * 0.40, 0, 0))
	piece("Log")

	_pool_floor(Color("#5a2fb8"))
	var ring := func(r: float) -> Array: return range(24).map(func(i): return Vector3(cos(TAU * i / 24.0), 0, sin(TAU * i / 24.0)) * r)
	add("Line", RaceShapes.lathe([[0.0, 1.34, night], [0.20, 1.34, dark.lightened(0.12)]], 24, 0.05).slice(0, 24))
	add("Glow", tube(ring.call(1.22), 0.10, func(i): return pink if (i / 3) % 2 else violet, 7, true), Vector3(0, 0.27, 0))
	add("Glow", tube(ring.call(1.18), 0.055, func(_i): return cyan, 6, true), Vector3(0, 0.40, 0))
	piece("Pool")

	add("Glow", tube(arc(0.88, 0.0, TAU, 36).slice(0, 36), 0.06, func(i): return cyan if i < 18 else pink, 6, true))
	add("Glow", tube(arc(0.72, 0.0, TAU, 32).slice(0, 32), 0.025, func(i): return pink if i < 16 else cyan, 5, true))
	for i in 4:
		var a: float = TAU * (i + 0.5) / 4.0
		add("Line", RaceShapes.block(Vector3(0.26, 0.10, 0.13), Vector3.ZERO, night), Vector3(cos(a), sin(a), 0) * 0.82, Vector3(0, 0, a))
	piece("Hoop")
	for side in [-1.0, 1.0]:
		add("Line", RaceShapes.lathe([[0.0, 0.17, night], [0.10, 0.15, dark.lightened(0.12)], [0.14, 0.055, dark.lightened(0.12)], [1.88, 0.055, dark.lightened(0.12)]], 6, 0.08), Vector3(side * 0.97, 0, 0))
		add("Glow", RaceShapes.lathe([[1.55, 0.075, cyan if side > 0 else pink], [1.78, 0.075, WHITE]], 6, 0.0), Vector3(side * 0.97, 0, 0))
	piece("Posts")

	x = W * 0.5 + 0.1
	for side in [-1.0, 1.0]:
		add("Line", RaceShapes.lathe([[0.0, 0.26, night], [0.11, 0.23, violet], [0.15, 0.23, night], [0.2, 0.10, dark.lightened(0.12)], [2.62, 0.10, dark.lightened(0.12)]], 6, 0.08), Vector3(side * x, 0, 0))
		add("Glow", tube([Vector3(side * x, 0.4, 0.12), Vector3(side * x, 2.3, 0.12)], 0.03, func(_i): return cyan, 5))
		add("Glow", tube([Vector3(side * x, 0.4, -0.12), Vector3(side * x, 2.3, -0.12)], 0.03, func(_i): return cyan, 5))
	add("Line", RaceShapes.block(Vector3(W + 0.55, 0.2, 0.2), Vector3(0, 2.52, 0), dark.lightened(0.12)))
	for z in [0.12, -0.12]:
		add("Glow", tube([Vector3(-W * 0.5, 2.52, z), Vector3(W * 0.5, 2.52, z)], 0.035, func(_i): return pink, 5))
	piece("Frame")
	bag(func(r, k): return ([violet, pink, pink, cyan, pink, pink, cyan, violet][r] as Color).darkened(0.05 * (k % 2)), Color("#e9fbff"), true)
	piece("Bag")

	var r := mat_r()
	slab(r, dark)
	add("Plain", disc(r * 0.97, 0.105, [[1.0, func(i): return dark if (i / 6) % 2 else dark.lightened(0.09)]]))
	var star := func(k: float) -> Callable: return func(a): return k * (0.50 + 0.50 * absf(fposmod(a * 5.0 / TAU, 1.0) * 2.0 - 1.0))
	var rings := disc(r, 0.11, [[star.call(0.26), Color("#e9fbff")], [star.call(0.44), pink], [star.call(0.50), dark], [0.60, dark], [0.65, cyan], [0.82, dark], [0.86, violet], [0.92, dark], [0.97, pink]])
	add("GlowPlain", rings.filter(func(f): return f[1] != dark))
	piece("Mat")
