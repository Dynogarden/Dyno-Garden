extends RefCounted
## DRAFT: two calmer race plazas.
const Tune := preload("res://scripts/tune.gd")
const Calm := preload("res://scripts/calm.gd")
const SAGE := Color("#8ccfae")
const PEACH := Color("#f6c9a4")
var k: Calm


func build(p: Node3D, gx: float, which: String) -> void:
	k = Calm.new(p.get("_set") as Node3D)
	call(which, gx)
	k.done()


## The Stadium's gate: timber posts, a striped awning and a plank sign.
func _stadium(at: Vector3, turn: float) -> void:
	var keep := k.faces
	k.faces = []
	var post := Color("#d9a679")
	for s in [-1.0, 1.0]:
		k.add(RaceShapes.lathe([[0.0, 0.46, Calm.STONE.darkened(0.06)], [0.42, 0.40, Calm.STONE], [0.46, 0.27, post.darkened(0.1)], [1.5, 0.25, Calm.CREAM], [1.75, 0.25, post], [3.2, 0.24, Calm.CREAM], [3.45, 0.24, post], [4.5, 0.24, post]], 8, 0.08), Vector3(s * 1.75, 0, 0))
		k.add(RaceShapes.lathe([[4.5, 0.32, Color("#fbdf72")], [4.62, 0.34, Color("#fff0ad")], [4.9, 0.0, Color("#fff0ad")]], 8, 0.08), Vector3(s * 1.75, 0, 0))
	k.add(RaceShapes.block(Vector3(3.5, 3.6, 0.2), Vector3(0, 1.8, -0.6), Color("#a9dcc0")))
	for i in 7:   # boards on its wall
		k.add(RaceShapes.block(Vector3(0.03, 3.6, 0.02), Vector3(-1.5 + i * 0.5, 1.8, -0.49), Color("#8ec9a8")))
	k.add(RaceShapes.block(Vector3(2.1, 2.7, 0.1), Vector3(0, 1.35, -0.47), Color("#4d5f73")))
	k.add(RaceShapes.block(Vector3(1.7, 2.45, 0.1), Vector3(0, 1.22, -0.44), Color("#a5d9ee")))   # (the island, through the way in)
	k.add(RaceShapes.block(Vector3(1.7, 0.55, 0.1), Vector3(0, 0.95, -0.435), Color("#8fce7a")))
	k.add(RaceShapes.block(Vector3(1.7, 0.75, 0.1), Vector3(0, 0.375, -0.43), Color("#e9bd86")))
	for i in 3:
		k.add(RaceShapes.block(Vector3(0.05, 0.75, 0.1), Vector3(-0.42 + i * 0.42, 0.375, -0.42), Calm.CREAM))
	k.add(RaceShapes.block(Vector3(3.9, 0.95, 0.24), Vector3(0, 4.05, 0.1), post.lightened(0.12)))
	for r in 2:   # a gentle checker, in cream and sage
		for i in 11:
			if (r + i) % 2:
				k.add(RaceShapes.block(Vector3(0.33, 0.33, 0.04), Vector3(-1.65 + i * 0.33, 4.215 - r * 0.33, 0.23), SAGE))
			else:
				k.add(RaceShapes.block(Vector3(0.33, 0.33, 0.04), Vector3(-1.65 + i * 0.33, 4.215 - r * 0.33, 0.23), Calm.CREAM))
	for i in 8:   # the awning
		var x := -1.4 + i * 0.4
		var c := [SAGE, Calm.CREAM][i % 2] as Color
		k.faces.append([[Vector3(x - 0.2, 3.5, -0.4), Vector3(x + 0.2, 3.5, -0.4), Vector3(x + 0.2, 2.98, 0.75), Vector3(x - 0.2, 2.98, 0.75)], c])
		k.faces.append([[Vector3(x - 0.2, 2.98, 0.75), Vector3(x + 0.2, 2.98, 0.75), Vector3(x, 2.68, 0.77)], c.darkened(0.05)])
	_put(keep, at, turn)


## The Colosseum's: cream columns with ivy, a soft gold roof.
func _colosseum(at: Vector3, turn: float) -> void:
	var keep := k.faces
	k.faces = []
	for i in 3:
		k.add(RaceShapes.block(Vector3(5.0 - i * 0.4, 0.2, 2.4 - i * 0.4), Vector3(0, 0.1 + i * 0.2, 0), Calm.STONE.lightened(0.12 * i)))
	k.add(RaceShapes.block(Vector3(3.8, 3.5, 0.3), Vector3(0, 2.3, -0.75), Color("#f0bfa6")))
	k.add(RaceShapes.block(Vector3(1.7, 2.6, 0.1), Vector3(0, 1.85, -0.57), Color("#4d5f73")))
	k.add(RaceShapes.block(Vector3(1.4, 2.4, 0.1), Vector3(0, 1.8, -0.54), Color("#a5d9ee")))   # (the bouts' own spot, through the way in)
	k.add(RaceShapes.block(Vector3(1.4, 0.45, 0.1), Vector3(0, 1.55, -0.535), Color("#8fce7a")))
	k.add(RaceShapes.block(Vector3(1.4, 0.75, 0.1), Vector3(0, 0.98, -0.53), Color("#52bccb")))
	k.add(RaceShapes.block(Vector3(0.6, 0.6, 0.1), Vector3(0, 0.9, -0.52), Color("#d6a474")))
	for x in [-1.75, -1.05, 1.05, 1.75]:
		k.column(Vector3(x, 0.55, 0.1), 3.4, 0.25, absf(x) > 1.5)
	k.add(RaceShapes.block(Vector3(4.5, 0.42, 1.3), Vector3(0, 4.15, 0), Calm.CREAM))
	k.add(RaceShapes.block(Vector3(4.7, 0.12, 1.45), Vector3(0, 4.42, 0), Calm.STONE))
	var g := Color("#f7d98a")
	var a := [Vector3(-2.4, 4.48, 0.72), Vector3(2.4, 4.48, 0.72), Vector3(0, 5.5, 0.72)]
	k.faces.append([[a[2], a[1], a[0]], Calm.CREAM])
	k.faces.append([[Vector3(0, 5.25, 0.74), Vector3(1.6, 4.6, 0.74), Vector3(-1.6, 4.6, 0.74)], Color("#f3c9b0")])
	for s in [-1.0, 1.0]:
		var q := [Vector3(0, 5.62, 0.8), Vector3(s * 2.6, 4.46, 0.8), Vector3(s * 2.6, 4.46, -0.8), Vector3(0, 5.62, -0.8)]
		if s < 0.0:
			q.reverse()
		k.faces.append([q, g.darkened(0.04 if s > 0 else 0.0)])
		var e := [Vector3(0, 5.62, 0.8), Vector3(0, 5.42, 0.8), Vector3(s * 2.6, 4.28, 0.8), Vector3(s * 2.6, 4.46, 0.8)]
		if s > 0.0:
			e.reverse()
		k.faces.append([e, g.lightened(0.2)])
	_put(keep, at, turn)


func _put(keep: Array, at: Vector3, turn: float) -> void:
	var made := k.faces
	k.faces = keep
	k.add(made, at, turn)


## The golden egg over a little fountain (or on a stand).
func _egg(at: Vector3, wet: bool) -> void:
	k.add(RaceShapes.lathe([[0.0, 1.75, Calm.STONE.darkened(0.06)], [0.42, 1.70, Calm.STONE], [0.50, 1.78, Calm.CREAM], [0.58, 1.72, Calm.CREAM], [0.58, 1.45, Color("#d9cdb4")], [0.30, 1.42, Color("#d9cdb4")]], 14, 0.06), at)
	if wet:
		var m: ShaderMaterial = Look.water().duplicate()
		m.set_shader_parameter("shallow", Color("#9aeee0"))
		m.set_shader_parameter("deep", Color("#3fbccb"))
		m.set_shader_parameter("foam_width", 0.08)
		var p := CylinderMesh.new()
		p.top_radius = 1.46
		p.bottom_radius = 1.46
		p.height = 0.02
		k.show(p, m, at + Vector3(0, 0.46, 0))
	k.add(RaceShapes.lathe([[0.3, 0.62, Calm.STONE], [0.75, 0.42, Calm.CREAM], [1.25, 0.40, Calm.CREAM], [1.35, 0.80, Calm.STONE], [1.5, 0.84, Calm.CREAM], [1.55, 0.6, Calm.CREAM]], 10, 0.07), at)
	var gold := Color("#ffd96a")
	k.add(RaceShapes.lathe([[1.5, 0.45, gold.darkened(0.1)], [1.75, 0.74, gold.darkened(0.04)], [2.15, 0.88, gold], [2.6, 0.80, gold.lightened(0.12)], [3.05, 0.55, gold.lightened(0.25)], [3.35, 0.25, gold.lightened(0.35)], [3.45, 0.0, gold]], 12, 0.05), at)


func _bunting(gx: float, y: float) -> void:
	var cols := [SAGE, PEACH, Color("#f3e2a0"), Color("#b9c8ee"), Color("#f4bccb")]
	for s in [-1.0, 1.0]:
		var a := Vector3(s * (gx - 1.7), y, -2.2)
		var b := Vector3(0, y - 0.7, -4.0)
		k.line(a, b, 0.6, 0.02, Calm.CREAM)
		for i in 7:
			var t := (i + 0.5) / 7.0
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.6, 0)
			var c: Color = cols[i % 5]
			var q := [p + Vector3(-0.2, 0, 0.03), p + Vector3(0.2, 0, 0.03), p + Vector3(0, -0.46, 0.05)]
			k.faces.append([q, c])


## Pale paving stones in rings, grass between them.
func _paving(mid: Vector3, r: float) -> void:
	var ring := 0
	var q := 0.7
	k.add(RaceShapes.lathe([[0.0, 0.62, PEACH], [0.05, 0.60, PEACH]], 10, 0.05), mid)
	while q < r:
		var n := int(TAU * q / 0.95)
		for i in n:
			var a0 := TAU * (i + (ring % 2) * 0.5) / n + 0.035 / q
			var a1 := TAU * (i + 1 + (ring % 2) * 0.5) / n - 0.035 / q
			var c: Color = [Color("#f4e8d2"), Color("#eadcc3"), Color("#f7efe0"), Color("#efdcc8")][k.rng.randi() % 4]
			if ring % 3 == 1:
				c = c.lerp(PEACH, 0.45)
			var p := func(a: float, w: float, h: float) -> Vector3: return mid + Vector3(cos(a) * w, h, sin(a) * w)
			var e := q + 0.76
			var am := (a0 + a1) * 0.5
			k.faces.append([[p.call(a0, e, 0.05), p.call(am, e + 0.02, 0.05), p.call(a1, e, 0.05), p.call(a1, q, 0.05), p.call(am, q, 0.05), p.call(a0, q, 0.05)], c])
			k.faces.append([[p.call(a0, e + 0.03, -0.02), p.call(a1, e + 0.03, -0.02), p.call(a1, e, 0.05), p.call(a0, e, 0.05)], c.darkened(0.16)])
		q += 0.83
		ring += 1


func _behind(up: float, pink := false) -> void:
	var i := 0
	for q in [[-12.0, -9.5, 1.25], [-8.8, -12.5, 1.2], [-4.6, -15.0, 1.3], [0.0, -17.0, 1.35], [4.8, -15.2, 1.3], [9.0, -12.4, 1.2], [12.2, -9.2, 1.25], [-16.5, -12.0, 1.4], [16.8, -12.0, 1.4]]:
		k.tree(["peach_tree", "apple_tree"][i % 2], Vector3(q[0], up, q[1]), q[2], i * 1.3, (["#8a5c6a", "", "#83606b"] if pink else ["", "#5c8040", ""])[i % 3], 0.9)
		i += 1
	for q in [[-10.4, -9.6], [-6.8, -12.6], [-2.2, -14.6], [2.4, -14.6], [7.0, -12.6], [10.5, -9.4]]:
		k.bush(Vector3(q[0], up, q[1]), 1.15)
	k.hills([[-30, -9, -46, 19, Color("#b4e0cf")], [0, -12, -54, 22, Color("#cbeadd")], [30, -9, -46, 19, Color("#b4e0cf")]])


## A: a garden square.
func square(gx: float) -> void:
	k.lawn(RaceShapes.lathe([[-0.03, 34.0, Calm.GRASS], [0.0, 34.0, Calm.GRASS]], 40, 0.0))
	_paving(Vector3(0, 0, 2.2), 6.0)
	_stadium(Vector3(-gx, 0, -2.6), 0.3)
	_colosseum(Vector3(gx, 0, -2.6), -0.3)
	_egg(Vector3(0, 0, -4.4), true)
	_bunting(gx, 4.6)
	var top := k.bank(12.0, 34.0, 0.7, -0.1, -1.6, 1.6, 0.4)
	k.lawn(top)
	_behind(0.65)
	for q in [[-gx - 3.4, 0.2], [gx + 3.5, 0.0], [-gx - 2.8, 3.6], [gx + 2.9, 3.8], [-2.0, -5.0], [2.1, -5.1], [-gx - 4.6, -3.4], [gx + 4.8, -3.4]]:
		k.flowers(Vector3(q[0], 0, q[1]), 8, 0.6)
	for s in [-1.0, 1.0]:
		k.lamp(Vector3(s * (gx + 2.9), 0, -1.0), 1.35)
		k.bit("hero", "Plants_00%d" % (4 if s > 0 else 5), Vector3(s * (gx + 3.8), 0, -2.2), 1.3)


## B: a landing on the lagoon, to go with the dock.
func landing(gx: float) -> void:
	var W := -0.55
	var deep := Color(0.17, 0.50, 0.88)   # (the Orchard's water)
	k.water(W, 40.0, Color(0.47, 0.80, 0.97), deep)
	var wood := [Color("#d6a474"), Color("#cc9766"), Color("#dfb084"), Color("#c99260")]
	k.on.position.z = 0.0
	var keep := k.faces
	k.faces = []
	k.deck(6.6, 0.02, W, wood, 0.6)
	_put(keep, Vector3(0, 0, 1.4), 0.0)
	# Gates on a grassy shore, right behind.
	var top := k.bank(4.6, 34.0, 0.0, W - 0.8, -1.9, 1.9, 0.5, Color("#dccfb4"))
	k.lawn(top)
	k.stones(4.6, W + 0.05, -1.85, -0.75, 9, 0.5)
	k.stones(4.6, W + 0.05, 0.75, 1.85, 9, 0.5)
	_stadium(Vector3(-gx, 0, -2.9), 0.3)
	_colosseum(Vector3(gx, 0, -2.9), -0.3)
	_egg(Vector3(0, 0, -4.7), true)
	_bunting(gx, 4.6)
	_behind(0.0, true)
	for q in [[-8.4, 2.0, 0.8, 0], [-9.6, 0.4, 0.6, -1], [8.5, 2.2, 0.85, 1], [9.7, 0.6, 0.6, 2], [-7.7, 4.4, 0.5, 1], [7.8, 4.6, 0.55, 0], [-10.6, 3.2, 0.5, 2], [10.8, 3.4, 0.55, -1]]:
		k.pad(Vector3(q[0], W, q[1]), q[2], q[3])
	for q in [[-9.0, 3.4, 0.7, 0], [9.2, 3.3, 2.4, 1], [-7.9, 0.6, 2.0, 1], [8.0, 0.8, 0.5, 0], [-11.0, 1.4, 1.0, 2], [11.0, 1.8, 2.7, 3]]:
		k.koi(Vector3(q[0], W + 0.02, q[1]), q[2], 1.0, q[3], deep)
	for q in [[-7.4, -0.6, 8], [7.5, -0.5, 8]]:
		k.reeds(Vector3(q[0], W, q[1]), q[2], 1.2)
	for s in [-1.0, 1.0]:
		k.lamp(Vector3(s * 5.9, 0.0, 0.4), 1.2)
	for q in [[-gx - 3.2, -3.0], [gx + 3.4, -3.0], [-2.1, -5.2], [2.2, -5.3]]:
		k.flowers(Vector3(q[0], 0, q[1]), 8, 0.6)


## C: both. The garden square's paving, with a boardwalk round it and the pond at its sides.
func both(gx: float) -> void:
	var W := -0.55
	var deep := Color(0.17, 0.50, 0.88)
	k.water(W, 40.0, Color(0.47, 0.80, 0.97), deep)
	var mid := Vector3(0, 0, 1.6)
	var wood := [Color("#d6a474"), Color("#cc9766"), Color("#dfb084"), Color("#c99260")]
	k.add(RaceShapes.lathe([[W - 0.5, 4.9, Calm.STONE.darkened(0.1)], [-0.02, 4.85, Calm.STONE], [0.03, 4.7, Calm.GRASS]], 40, 0.0), mid)
	_paving(mid, 4.0)
	var n := 64
	for i in n:
		var a := TAU * i / n + 0.004
		var b := TAU * (i + 1) / n - 0.004
		var p := func(t: float, r: float, h: float) -> Vector3: return mid + Vector3(cos(t) * r, h, sin(t) * r)
		var c: Color = wood[posmod(i * 7 + 2, 4)]
		k.faces.append([[p.call(a, 6.7, 0.0), p.call(b, 6.7, 0.0), p.call(b, 4.95, 0.0), p.call(a, 4.95, 0.0)], c])
		if i % 2 == 0:
			var e := TAU * (i + 2) / n - 0.008
			k.faces.append([[p.call(a, 7.0, 0.05), p.call(e, 7.0, 0.05), p.call(e, 6.68, 0.05), p.call(a, 6.68, 0.05)], Color("#e9c08c")])
			k.faces.append([[p.call(a, 7.0, -0.2), p.call(e, 7.0, -0.2), p.call(e, 7.0, 0.05), p.call(a, 7.0, 0.05)], Color("#e9c08c").darkened(0.2)])
	k.add(RaceShapes.lathe([[-0.18, 6.9, Calm.WOOD.darkened(0.35)], [-0.03, 6.9, Calm.WOOD.darkened(0.35)]], 40, 0.0), mid)
	for i in 18:
		var a := TAU * (i + 0.5) / 18
		k.add(RaceShapes.lathe([[W - 0.6, 0.17, Calm.WOOD.darkened(0.3)], [-0.1, 0.17, Calm.WOOD.darkened(0.3)]], 7, 0.1), mid + Vector3(cos(a), 0, sin(a)) * 6.8)
	var top := k.bank(4.6, 34.0, 0.0, W - 0.8, -1.9, 1.9, 0.5, Color("#dccfb4"))
	k.lawn(top)
	k.stones(4.6, W + 0.05, -1.85, -1.1, 6, 0.5)
	k.stones(4.6, W + 0.05, 1.1, 1.85, 6, 0.5)
	_stadium(Vector3(-gx, 0, -2.9), 0.3)
	_colosseum(Vector3(gx, 0, -2.9), -0.3)
	_egg(Vector3(0, 0, -5.4), true)
	_bunting(gx, 4.6)
	_behind(0.0, true)
	for q in [[-8.4, 2.0, 0.8, 0], [-9.6, 0.4, 0.6, -1], [8.5, 2.2, 0.85, 1], [9.7, 0.6, 0.6, 2], [-7.9, 4.6, 0.5, 1], [8.0, 4.8, 0.55, 0], [-10.6, 3.2, 0.5, 2], [10.8, 3.4, 0.55, -1], [-5.6, 7.6, 0.6, 0], [5.4, 7.9, 0.6, 1], [-1.6, 9.4, 0.6, 1], [1.9, 9.7, 0.55, 2]]:
		k.pad(Vector3(q[0], W, q[1]), q[2], q[3])
	for q in [[-9.0, 3.4, 0.7, 0], [9.2, 3.3, 2.4, 1], [-7.9, 0.6, 2.0, 1], [8.0, 0.8, 0.5, 0], [-11.0, 1.4, 1.0, 2], [11.0, 1.8, 2.7, 3], [0.2, 9.2, 1.3, 0]]:
		k.koi(Vector3(q[0], W + 0.02, q[1]), q[2], 1.0, q[3], deep)
	for q in [[-7.8, -0.6, 8], [7.9, -0.5, 8]]:
		k.reeds(Vector3(q[0], W, q[1]), q[2], 1.2)
	for s in [-1.0, 1.0]:
		k.lamp(Vector3(s * 5.9, 0.0, 0.2), 1.2)
	for q in [[-gx - 3.2, -3.0], [gx + 3.4, -3.0], [-2.1, -5.6], [2.2, -5.7]]:
		k.flowers(Vector3(q[0], 0, q[1]), 8, 0.6)
