extends RefCounted
## DRAFT: calmer sets for the plaza and the Colosseum, in the gardens' style.
## Everything that stands still goes into one painted mesh (RaceShapes), so a
## whole dock with its posts, reeds and stones is drawn in one go.
const Tune := preload("res://scripts/tune.gd")
const GRASS := Color(0.60, 0.86, 0.38)
const MOSS := Color("#7fc45a")
const STONE := Color("#d8cbb2")
const WOOD := Color("#cf9a68")
const DARK := Color("#8f6142")
const CREAM := Color("#efe3ca")
const PINKS := [Color("#ffb3c8"), Color("#ffe3ec"), Color("#ffd0a8")]

var on: Node3D
var faces: Array = []       # flat, painted
var rng := RandomNumberGenerator.new()


func _init(parent: Node3D) -> void:
	on = parent
	rng.seed = 11


func add(f: Array, at := Vector3.ZERO, turn := 0.0, k := 1.0) -> void:
	faces.append_array(RaceShapes.moved(f, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at)))


func show(mesh: Mesh, m: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	on.add_child(mi)
	return mi


func done() -> void:
	show(RaceShapes.mesh(faces, false), Look.scenery(0.0))
	faces = []
	_fuse()


# ---- Ground and water ----

func lawn_look() -> ShaderMaterial:
	var T := Tune.LAWN
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lawn_ground.gdshader")
	for q in [["strokes", T.STROKES], ["field", load("res://models/lawn/field.res")], ["field_size", 30.0], ["levels", T.LEVELS], ["soft", T.SOFT], ["light_mul", T.LIGHT], ["dark_mul", T.DARK], ["deep_mul", T.DEEP]]:
		m.set_shader_parameter(q[0], q[1])
	return m


func water(y: float, r: float, shallow: Color, deep: Color) -> void:
	var m: ShaderMaterial = Look.water().duplicate()
	m.set_shader_parameter("shallow", shallow)
	m.set_shader_parameter("deep", deep)
	m.set_shader_parameter("foam_width", 0.13)
	m.set_shader_parameter("ripple_size", 0.5)
	m.set_shader_parameter("depth_for_deep", 1.1)
	var p := PlaneMesh.new()
	p.size = Vector2(r, r) * 2.0
	var w := show(p, m, Vector3(0, y, 0))
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add(RaceShapes.lathe([[y - 1.7, r, Color("#4aa7a4")], [y - 1.6, r, Color("#4aa7a4")]], 24, 0.0))


## A strip of ground bent round the middle: its top and the bank in front.
func bank(r0: float, r1: float, y: float, low: float, a0: float, a1: float, wob := 0.0, front := STONE) -> Array:
	var top := []
	var n := 44
	var edge := func(a: float) -> float: return r0 + wob * (sin(a * 5.0 + r0) * 0.6 + sin(a * 11.0 + 2.0) * 0.4)
	for i in n:
		var a := lerpf(a0, a1, float(i) / n)
		var b := lerpf(a0, a1, float(i + 1) / n)
		var p := func(t: float, r: float, h: float) -> Vector3: return Vector3(sin(t) * r, h, -cos(t) * r)
		var ra: float = edge.call(a)
		var rb: float = edge.call(b)
		top.append([[p.call(a, r1, y), p.call(b, r1, y), p.call(b, rb, y), p.call(a, ra, y)], GRASS])
		var c := front.darkened(0.07 * (i % 2))
		faces.append([[p.call(a, ra + 0.03, y - 0.16), p.call(b, rb + 0.03, y - 0.16), p.call(b, rb + 0.03, low), p.call(a, ra + 0.03, low)], c])
		faces.append([[p.call(a, ra, y), p.call(b, rb, y), p.call(b, rb - 0.05, y - 0.2 - 0.08 * ((i + 1) % 3)), p.call(a, ra - 0.05, y - 0.2 - 0.08 * (i % 3))], Color(0.50, 0.77, 0.34).lightened(0.06 * (i % 2))])   # (grass hanging over)
	return top


func lawn(top: Array) -> void:
	show(RaceShapes.mesh(top, false), lawn_look())


# ---- Things ----

## A round deck of boards, running away from the camera, on piles.
func deck(r: float, y: float, water_y: float, tones: Array, wide := 0.44) -> void:
	var n := ceili(r / wide)
	for i in range(-n, n):
		var x0 := maxf(i * wide + 0.012, -r + 0.02)
		var x1 := minf((i + 1) * wide - 0.012, r - 0.02)
		if x1 - x0 < 0.05:
			continue
		var z0 := sqrt(maxf(0.0, r * r - x0 * x0))
		var z1 := sqrt(maxf(0.0, r * r - x1 * x1))
		var c: Color = tones[posmod(i * 7 + 3, tones.size())]
		# Each board in two or three lengths, a touch different.
		var cuts := [-1.0, rng.randf_range(-0.55, -0.1), rng.randf_range(0.15, 0.6), 1.0]
		for k in 3:
			var t := c.lightened(rng.randf_range(0.0, 0.10)).darkened(rng.randf_range(0.0, 0.05))
			faces.append([[Vector3(x0, y, z0 * cuts[k + 1] - 0.012), Vector3(x0, y, z0 * cuts[k] + 0.012), Vector3(x1, y, z1 * cuts[k] + 0.012), Vector3(x1, y, z1 * cuts[k + 1] - 0.012)], t])
		faces.append([[Vector3(x0 - 0.02, y - 0.03, z0), Vector3(x0 - 0.02, y - 0.03, -z0), Vector3(x1 + 0.02, y - 0.03, -z1), Vector3(x1 + 0.02, y - 0.03, z1)], DARK])
	add(RaceShapes.lathe([[y - 0.24, r + 0.2, DARK], [y - 0.05, r + 0.2, DARK]], 40, 0.0))
	# The hoop of thick timber round it.
	var seg := 28
	for i in seg:
		var a := TAU * i / seg + 0.012
		var b := TAU * (i + 1) / seg - 0.012
		var p := func(t: float, q: float, h: float) -> Vector3: return Vector3(cos(t) * q, h, sin(t) * q)
		var c := Color("#e9c08c").darkened(0.06 * (i % 2))
		var o := r + 0.24
		faces.append([[p.call(a, o, y + 0.03), p.call(b, o, y + 0.03), p.call(b, r - 0.02, y + 0.03), p.call(a, r - 0.02, y + 0.03)], c])
		faces.append([[p.call(a, o + 0.02, y - 0.26), p.call(b, o + 0.02, y - 0.26), p.call(b, o, y + 0.03), p.call(a, o, y + 0.03)], c.darkened(0.2)])
	for i in 14:
		var a := TAU * (i + 0.5) / 14
		add(RaceShapes.lathe([[water_y - 1.2, 0.17, DARK.darkened(0.25)], [water_y + 0.14, 0.17, DARK], [y - 0.1, 0.16, DARK]], 7, 0.1), Vector3(cos(a), 0, sin(a)) * (r + 0.05))


## Short mooring posts joined by a sagging rope, between two angles.
func rope(r: float, y: float, a0: float, a1: float, n: int) -> void:
	var tip := func(i: int) -> Vector3:
		var a := lerpf(a0, a1, float(i) / n)
		return Vector3(cos(a) * r, y, sin(a) * r)
	for i in n + 1:
		add(RaceShapes.lathe([[-0.3, 0.12, WOOD.darkened(0.12)], [0.42, 0.115, CREAM], [0.50, 0.13, CREAM], [0.56, 0.06, CREAM]], 7, 0.08), tip.call(i))
		if i < n:
			line(tip.call(i) + Vector3.UP * 0.34, tip.call(i + 1) + Vector3.UP * 0.34, 0.16, 0.035, Color("#f3deb0"))


func line(p: Vector3, q: Vector3, sag: float, r: float, c: Color) -> void:
	var n := 6
	var at := func(k: int) -> Vector3: return p.lerp(q, float(k) / n) - Vector3.UP * sag * sin(PI * k / n)
	for k in n:
		var a: Vector3 = at.call(k)
		var b: Vector3 = at.call(k + 1)
		var side := (b - a).cross(Vector3.UP).normalized() * r
		var up := Vector3.UP * r
		for w in [[-side, up], [up, side], [side, -up], [-up, -side]]:
			faces.append([[a + w[0], b + w[0], b + w[1], a + w[1]], c.darkened(0.08 * (k % 2))])


## A straight pier of boards from one spot to another.
func pier(p: Vector3, q: Vector3, wide: float, water_y: float, tones: Array) -> void:
	var d := q - p
	var n := roundi(d.length() / 0.42)
	var turn := atan2(d.x, d.z)
	for i in n:
		var c: Color = tones[posmod(i * 5 + 1, tones.size())].lightened(rng.randf_range(0.0, 0.1))
		add(RaceShapes.block(Vector3(wide + rng.randf_range(-0.08, 0.08), 0.12, 0.395), Vector3.ZERO, c), p.lerp(q, (i + 0.5) / n), turn)
	var side := Vector3(cos(turn), 0, -sin(turn)) * wide * 0.44
	for i in 4:
		for s in [-1.0, 1.0]:
			var at: Vector3 = p.lerp(q, (i + 0.4) / 4.0) + side * s
			add(RaceShapes.lathe([[water_y - 1.0, 0.13, DARK], [at.y + 0.30, 0.12, CREAM], [at.y + 0.38, 0.07, CREAM]], 6, 0.1), Vector3(at.x, 0, at.z))


func reeds(at: Vector3, n: int, tall := 1.0) -> void:
	for i in n:
		var p := at + Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.3, 0.3))
		var h := tall * rng.randf_range(0.8, 1.35)
		var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.1, 0.1)) * h
		var g := Color("#5fae55").lightened(rng.randf_range(0.0, 0.22))
		var s := Vector3(0.05, 0, 0.015)
		faces.append([[p - s, p + Vector3(0, h, 0) + lean, p + s], g])
		faces.append([[p + s, p + Vector3(0, h, 0) + lean, p - s], g.darkened(0.12)])
		if i % 3 == 0:   # a cattail
			var t := p + Vector3(0.06, h * 1.02, 0)
			add(RaceShapes.lathe([[0.0, 0.018, g], [h * 1.02, 0.018, Color("#9a6540")], [h * 1.02 + 0.03, 0.065, Color("#a9714a")], [h * 1.02 + 0.30, 0.065, Color("#a9714a")], [h * 1.02 + 0.34, 0.01, g]], 5, 0.1), Vector3(t.x, at.y, t.z))


func stones(r: float, y: float, a0: float, a1: float, n: int, wob := 0.0) -> void:
	for i in n:
		var a := lerpf(a0, a1, (i + rng.randf_range(0.1, 0.9)) / n)
		var q := r + wob * (sin(a * 5.0 + r) * 0.6 + sin(a * 11.0 + 2.0) * 0.4) - 0.1
		add(RaceShapes.boulder(rng.randf_range(0.2, 0.46), Color("#c9cdd2").lerp(STONE, rng.randf()), rng), Vector3(sin(a) * q, y, -cos(a) * q))


func pad(at: Vector3, r: float, bloom := -1) -> void:
	add(RaceShapes.pad(r, rng.randf() * TAU), at)
	if bloom >= 0:
		add(RaceShapes.lotus(r * 0.42 + 0.12, PINKS[bloom % 3]), at + Vector3(r * 0.25, 0.08, -r * 0.1))


## A koi seen from above, just under the surface: an outline of flat shapes.
func koi(at: Vector3, turn: float, k: float, kind: int, tide: Color) -> void:
	var skin: Color = [Color("#ff8b4a"), Color("#fff4e8"), Color("#ffc94d"), Color("#fff4e8")][kind % 4]
	var spot: Color = [Color("#fff4e8"), Color("#ff6f4d"), Color("#fff1cf"), Color("#4d566b")][kind % 4]
	var bend := 0.16 if kind % 2 else -0.16
	var prof := [[-0.62, 0.0], [-0.52, 0.13], [-0.30, 0.20], [-0.02, 0.20], [0.28, 0.13], [0.52, 0.055]]
	var out := []
	var mid := func(z: float) -> float: return bend * maxf(0.0, z + 0.1) * (z + 0.1) * 2.2
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		var c := (spot if i in [1, 3] else skin)
		var xa: float = mid.call(a[0])
		var xb: float = mid.call(b[0])
		for s in [-1.0, 1.0]:
			var q := [Vector3(xa, 0.05, a[0]), Vector3(xa + s * a[1], 0, a[0]), Vector3(xb + s * b[1], 0, b[0]), Vector3(xb, 0.05, b[0])]
			if s < 0.0:
				q.reverse()
			out.append([q, (skin if (s > 0.0) == (i == 3) else c)])
	var tx: float = mid.call(0.5)
	for s in [-1.0, 1.0]:
		for q in [[Vector3(tx, 0, 0.5), Vector3(tx + s * 0.22 + bend, 0, 0.92), Vector3(tx + bend * 0.7, 0, 0.74)], [Vector3(s * 0.16, -0.01, -0.28), Vector3(s * 0.42, -0.01, -0.12), Vector3(s * 0.18, -0.01, -0.06)]]:
			if s > 0.0:
				q.reverse()
			out.append([q, skin.lightened(0.35)])
			var w: Array = q.duplicate()
			w.reverse()
			out.append([w, skin.lightened(0.35)])
		out.append([[Vector3(s * 0.10 - 0.03, 0.04, -0.47), Vector3(s * 0.10 + 0.03, 0.04, -0.47), Vector3(s * 0.10 + 0.03, 0.04, -0.41), Vector3(s * 0.10 - 0.03, 0.04, -0.41)], Color("#2b2533")])
	for f in out:
		f[1] = (f[1] as Color).lerp(tide, 0.2)
	add(out, at, turn, k)


var _lots := {}             # leaf color -> [[mesh, where]…]: fused in done()

func tree(kind: String, at: Vector3, k: float, turn := 0.0, leaf := "", amount := 0.85) -> void:
	var m: Node3D = load("res://models/%s.glb" % kind).instantiate()
	var t := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at)
	for mi in Look.meshes(m):
		var x := mi.transform
		var up := mi.get_parent()
		while up != null and up != m:
			x = (up as Node3D).transform * x
			up = up.get_parent()
		_keep(mi.mesh, t * x, leaf)
	m.free()


func _keep(mesh: Mesh, t: Transform3D, leaf := "") -> void:
	if not _lots.has(leaf):
		_lots[leaf] = []
	_lots[leaf].append([mesh, t])


## A bit of a garden's scenery, by its piece's name.
func bit(garden: String, piece: String, at: Vector3, k := 1.0, turn := 0.0) -> void:
	var all: Node3D = load("res://models/scenery_%s.glb" % garden).instantiate()
	var mi := all.find_child(piece, true, false) as MeshInstance3D
	if mi:
		var mid := mi.mesh.get_aabb().get_center() * Vector3(1, 0, 1)
		_keep(mi.mesh, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at) * Transform3D(Basis.IDENTITY, -mid))
	else:
		print("no piece ", piece)
	all.free()


func _fuse() -> void:
	for leaf in _lots:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in _lots[leaf]:
			for i in (q[0] as Mesh).get_surface_count():
				st.append_from(q[0], i, q[1])
		var m := Look.scenery(0.0)
		if leaf != "":
			m = m.duplicate()
			m.set_shader_parameter("leaf_tint", Color(leaf))
			m.set_shader_parameter("leaf_amount", 0.88)
		show(st.commit(), m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func hills(rows: Array) -> void:
	for q in rows:   # [x, y, z, r, color]
		var s := SphereMesh.new()
		s.radius = q[3]
		s.height = q[3] * 2.0
		s.radial_segments = 20
		s.rings = 10
		show(s, Look.flat(q[4])).position = Vector3(q[0], q[1], q[2])


## A lantern on a post, with a warm light heart.
func lamp(at: Vector3, k := 1.0, lit := false) -> void:
	add(RaceShapes.lathe([[0.0, 0.16, STONE.darkened(0.12)], [0.16, 0.13, WOOD.darkened(0.2)], [1.25, 0.08, WOOD], [1.30, 0.26, WOOD.darkened(0.1)], [1.37, 0.24, WOOD]], 6, 0.08), at, 0.0, k)
	add(RaceShapes.lathe([[1.80, 0.36, Color("#7a8fa6")], [1.86, 0.33, Color("#8fa6bd")], [2.08, 0.06, Color("#8fa6bd")], [2.16, 0.0, Color("#8fa6bd")]], 6, 0.08), at, 0.0, k)
	var f := RaceShapes.lathe([[1.37, 0.17, Color("#ffe3a1")], [1.80, 0.21, Color("#fff0c4")]], 6, 0.04)
	var m := Look.flat(Color("#ffe9b0") if not lit else Color("#ffd27a"))
	m.set_shader_parameter("emit", 0.9 if lit else 0.15)
	show(RaceShapes.mesh(f, false), m, at).scale = Vector3.ONE * k


func cloth(at: Vector3, turn: float, c: Color, wide := 0.8, tall := 1.5) -> void:
	var f := []
	var n := 4
	for i in n:
		var x0 := lerpf(-0.5, 0.5, float(i) / n) * wide
		var x1 := lerpf(-0.5, 0.5, float(i + 1) / n) * wide
		var z0 := 0.05 * (i % 2)
		var z1 := 0.05 * ((i + 1) % 2)
		var low0 := -tall - 0.2 * (1.0 - absf(x0) / wide * 2.0)
		var low1 := -tall - 0.2 * (1.0 - absf(x1) / wide * 2.0)
		var t := c.lightened(0.07 * (i % 2))
		for q in [[-tall * 0.82, 0.0, 0.0, t], [low0, low1, -tall * 0.82, CREAM]]:
			var hi: float = q[2]
			var a0: float = q[0]
			var a1: float = q[0] if hi == 0.0 else q[1]
			var w := [Vector3(x0, a0, z0), Vector3(x1, a1, z1), Vector3(x1, hi, z1), Vector3(x0, hi, z0)]
			w.reverse()
			f.append([w, q[3]])
			w = w.duplicate()
			w.reverse()
			f.append([w, (q[3] as Color).darkened(0.1)])
	add(f, at, turn)


func column(at: Vector3, h: float, r: float, vine := false) -> void:
	add(RaceShapes.lathe([[0.0, r * 1.5, STONE], [0.14, r * 1.45, STONE], [0.2, r * 1.1, CREAM], [h * 0.5, r, CREAM], [h - 0.22, r * 0.9, STONE], [h - 0.16, r * 1.35, CREAM], [h, r * 1.45, CREAM]], 10, 0.075), at)
	if vine:
		for i in 26:
			var t := float(i) / 26
			var a := t * 11.0
			var p := at + Vector3(cos(a) * r * 1.08, 0.15 + t * h * 0.86, sin(a) * r * 1.08)
			add(RaceShapes.lathe([[-0.05, 0.02, MOSS], [0.0, 0.13, MOSS.lightened(0.15)], [0.05, 0.03, MOSS]], 5, 0.12), p, a, rng.randf_range(0.75, 1.15))


func flowers(at: Vector3, _n: int, spread: float) -> void:
	bit("orchard", "Plain_Flowers_00%d" % (1 + rng.randi() % 7), at + Vector3.UP * 0.03, 0.75 + spread * 0.3, rng.randf() * TAU)
	bit("orchard", "Plain_Tufts_00%d" % (1 + rng.randi() % 7), at + Vector3(rng.randf_range(-1.2, 1.2), 0, 0.5), 1.1, rng.randf() * TAU)


## A leafy bush without its fruit's ink.
func bush(at: Vector3, k: float, leaf := "") -> void:
	tree(["blueberry_bush", "raspberry_bush"][rng.randi() % 2], at, k, rng.randf() * TAU, leaf, 0.85)
