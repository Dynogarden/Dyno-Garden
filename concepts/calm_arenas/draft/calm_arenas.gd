extends RefCounted
## DRAFT: three calmer places to hold bouts.
const Tune := preload("res://scripts/tune.gd")
const Calm := preload("res://scripts/calm.gd")
const R := 3.1
const TOP := 0.25
const BACK := 1.95
var c: Node3D
var k: Calm
var seats := []


func build(col: Node3D, which: String) -> void:
	c = col
	k = Calm.new(col)
	var dusk := which.ends_with("_dusk")
	_light(dusk)
	call(which.trim_suffix("_dusk"), dusk)
	k.done()
	col._crowd = Crowd.new()
	col.add_child(col._crowd)
	col._crowd.fill(seats, Cups.family(col.player))
	col._crowd.excited = Tune.CROWD.IDLE
	col._crowd.watch(Vector3(0, 0.8, 0))


func _light(dusk: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = Look.light(0.72 if dusk else 0.88)
	sun.light_color = Color("#ffc9a8") if dusk else Color("#fff6e8")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	c.add_child(sun)
	c._cam = Camera3D.new()
	c._cam.fov = 42.0
	c._cam.far = 300.0
	c.add_child(c._cam)
	c._cam.make_current()
	var env: Environment = c.get_world_3d().environment
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = Color("#6a6fc4") if dusk else Color("#86c8ee")
	sky.sky_horizon_color = Color("#ffc7b5") if dusk else Color("#e4f5f3")
	sky.ground_horizon_color = sky.sky_horizon_color
	if dusk:
		env.ambient_light_color = Color("#cfc4f4")


func _seat(p: Vector3, block := 0, front := false) -> void:
	seats.append({"at": p, "turn": atan2(-p.x, -p.z), "block": block, "front": front})


## Somebody here and there along a curved step.
func _row(r: float, y: float, n: int, a0: float, a1: float, much: float, front := false) -> void:
	for i in n:
		if k.rng.randf() < much:
			var a := lerpf(a0, a1, (i + 0.5 + k.rng.randf_range(-0.2, 0.2)) / n)
			_seat(Vector3(sin(a) * r, y, -cos(a) * r), 0, front)


## A: a round dock in a koi pond; the crowd sits on the banks and on lily pads.
func koi(dusk: bool) -> void:
	var W := -0.62
	var deep := Color("#3f5fb0") if dusk else Color("#2fb2c4")
	k.water(W, 30.0, Color("#b99fe0") if dusk else Color("#9aeee0"), deep)
	var wood := [Color("#d6a474"), Color("#cc9766"), Color("#dfb084"), Color("#c99260")]
	k.deck(R, TOP, W, wood)
	k.rope(R + 0.42, TOP, -2.75, -0.39, 7)   # (round the back: the front stays open, for falling in)
	k.pier(Vector3(0, TOP - 0.05, -3.3), Vector3(0, 0.0, -9.6), 1.5, W, wood)
	# A lotus inlaid in the middle.
	for i in 8:
		var a := TAU * i / 8
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		var y := Vector3.UP * (TOP + 0.012)
		k.faces.append([[y + d * 0.16, y + d * 0.42 - s * 0.15, y + d * 0.78, y + d * 0.42 + s * 0.15], Color("#ffe2cf") if i % 2 else Color("#ffd0bd")])
	# Banks behind, in two soft steps.
	var top := k.bank(9.3, 11.7, 0.0, W - 0.8, -1.75, 1.75, 0.5, Color("#dccfb4"))
	top += k.bank(11.6, 14.0, 0.95, -0.1, -1.75, 1.75, 0.25)
	top += k.bank(13.9, 24.0, 1.9, 0.8, -1.75, 1.75, 0.25)
	k.lawn(top)
	k.stones(9.25, W + 0.08, -1.5, 1.5, 30, 0.5)
	_row(10.5, 0.0, 15, -1.15, 1.15, 0.55, true)
	_row(12.8, 0.95, 18, -1.1, 1.1, 0.55)
	# Lily pads big enough to sit on.
	for q in [[-5.4, -4.5, 0.95], [5.5, -4.7, 1.0], [-7.4, -2.6, 0.85], [7.5, -2.9, 0.9], [-3.4, -6.4, 0.8], [3.3, -6.5, 0.85]]:
		k.pad(Vector3(q[0], W, q[1]), q[2])
		_seat(Vector3(q[0], W + 0.09, q[1]), 1, true)
	for q in [[-4.9, 2.3, 0.55, 0], [-5.7, 1.4, 0.4, -1], [4.9, 2.6, 0.6, 1], [5.9, 1.6, 0.42, -1], [-2.9, 4.6, 0.5, 1], [2.6, 4.9, 0.46, 0], [3.4, 4.5, 0.3, -1], [-6.4, -0.7, 0.4, 2], [6.5, -0.6, 0.45, 0], [-4.3, -3.0, 0.35, -1], [4.5, -3.0, 0.38, -1], [-1.9, 5.3, 0.3, -1], [-2.1, -7.6, 0.4, 1], [2.3, -7.8, 0.4, 2], [-1.55, 4.6, 0.5, 0], [1.75, 5.0, 0.55, 1], [0.7, 5.7, 0.3, -1], [-2.3, 3.9, 0.3, -1]]:
		k.pad(Vector3(q[0], W, q[1]), q[2], q[3])
	for q in [[-3.7, 3.4, 0.7, 1.0, 0], [-1.0, 4.5, 2.2, 0.95, 1], [1.2, 4.1, -1.0, 0.9, 2], [4.2, 3.7, 2.5, 1.05, 0], [-5.3, 0.1, 0.1, 0.9, 3], [5.4, 0.3, 3.0, 0.95, 1], [-4.8, -1.6, 2.4, 0.8, 0], [5.2, -1.7, 0.6, 0.85, 2]]:
		k.koi(Vector3(q[0], W + 0.02, q[1]), q[2], q[3] * 0.85, q[4], deep)
	for q in [[-8.3, -3.9, 9], [8.4, -4.0, 9], [-6.7, -6.3, 7], [6.9, -6.4, 8], [-1.9, -8.9, 5]]:
		k.reeds(Vector3(q[0], W, q[1]), q[2], 1.15)
	k.lamp(Vector3(-1.3, 0.0, -9.6), 1.15, true)
	k.lamp(Vector3(1.3, 0.0, -9.6), 1.15, true)
	if dusk:   # little lights afloat
		for q in [[-4.3, 1.2], [4.4, 1.0], [-6.2, -3.9], [6.3, -3.6], [-2.4, -5.0], [2.2, -5.1], [-3.4, 4.1], [3.9, 3.2]]:
			var m := Look.flat(Color("#ffd98f"))
			m.set_shader_parameter("emit", 1.0)
			k.show(RaceShapes.mesh(RaceShapes.lathe([[0.05, 0.15, Color.WHITE], [0.34, 0.18, Color.WHITE], [0.36, 0.1, Color.WHITE]], 6), false), m, Vector3(q[0], W, q[1]))
			k.add(RaceShapes.lathe([[-0.04, 0.3, Calm.WOOD], [0.06, 0.32, Calm.WOOD]], 6), Vector3(q[0], W, q[1]))
	_trees(["#8a5c6a", "", "#83606b", "", "#8a5c6a", "#7d5863"], dusk)


func _trees(leaf: Array, dusk := false, up := 1.85) -> void:
	var i := 0
	for q in [[-11.0, -14.5, 1.15], [-7.4, -18.5, 1.25], [-3.4, -20.0, 1.2], [3.8, -20.0, 1.25], [7.6, -18.2, 1.2], [11.2, -14.3, 1.15], [-14.5, -10.0, 1.15], [14.8, -9.6, 1.15], [-15.5, -17.0, 1.4], [15.5, -17.0, 1.4], [0.2, -23.0, 1.4]]:
		k.tree(["peach_tree", "apple_tree"][i % 2], Vector3(q[0], up, q[1]), q[2], i * 1.3, leaf[i % leaf.size()], 0.9)
		i += 1
	for q in [[-9.2, -16.5], [-5.2, -16.0], [5.4, -16.2], [9.4, -16.6], [-13.0, -12.5], [13.2, -12.2]]:
		k.bush(Vector3(q[0], up, q[1]), 1.15)
	var far := Color("#9a93d6") if dusk else Color("#b4e0cf")
	k.hills([[-26, -11, -48, 18, far], [0, -14, -56, 20, far.lightened(0.18)], [27, -11, -48, 17, far], [-52, -11, -40, 18, far.lightened(0.1)], [52, -11, -40, 18, far.lightened(0.1)]])


## B: the Colosseum kept, but as a mossy garden ruin.
func temple(_dusk: bool) -> void:
	var top := []
	var g := RaceShapes.lathe([[-0.02, 11.0, Calm.GRASS], [0.0, 11.0, Calm.GRASS]], 40, 0.0)
	for f in g:
		top.append(f)
	k.lawn(top)
	# The ring: pale marble with inlaid bands.
	k.add(RaceShapes.lathe([[0.0, R + 0.42, Calm.STONE], [0.16, R + 0.40, Calm.STONE.lightened(0.3)], [0.20, R + 0.30, Calm.CREAM], [TOP, R + 0.05, Calm.CREAM]], 36, 0.05))
	for q in [[R + 0.02, Color("#86bfae")], [R - 0.22, Color("#eadfc8")], [1.35, Color("#e6bb9d")], [1.12, Color("#eadfc8")], [0.5, Color("#86bfae")], [0.34, Color("#eadfc8")]]:
		k.add(RaceShapes.lathe([[TOP - 0.05, q[0], q[1]], [TOP + 0.002 * (4.0 - q[0]), q[0], q[1]]], 36, 0.0))
	for i in 18:   # (joints between the slabs)
		var a := TAU * i / 18
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.016
		var y := Vector3.UP * (TOP + 0.012)
		k.faces.append([[y + d * 1.4 - s, y + d * 1.4 + s, y + d * 2.84 + s, y + d * 2.84 - s], Color("#cdbd9f")])
	# Grass-topped steps of stone to sit on.
	var tops := k.bank(8.6, 10.3, 0.62, -0.1, -1.9, 1.9, 0.06)
	tops += k.bank(10.2, 11.9, 1.35, 0.5, -1.9, 1.9, 0.06)
	tops += k.bank(11.8, 13.5, 2.08, 1.2, -1.9, 1.9, 0.06)
	tops += k.bank(13.4, 24.0, 2.8, 2.0, -1.9, 1.9, 0.06)
	k.lawn(tops)
	_row(9.5, 0.62, 13, -1.2, 1.2, 0.5, true)
	_row(11.1, 1.35, 15, -1.2, 1.2, 0.5)
	_row(12.7, 2.08, 17, -1.2, 1.2, 0.5)
	for i in 9:
		var a := lerpf(-1.1, 1.1, i / 8.0)
		var tall: float = [3.4, 3.4, 1.7, 3.4, 3.4, 3.4, 3.4, 1.3, 3.4][i]
		k.column(Vector3(sin(a) * 14.3, 2.8, -cos(a) * 14.3), tall, 0.36, i % 2 == 0)
		if i in [0, 3, 4, 5]:   # beams where two stand whole
			var b := lerpf(-1.1, 1.1, (i + 0.5) / 8.0)
			k.add(RaceShapes.block(Vector3(4.6, 0.42, 0.75), Vector3(0, 0.2, 0), Calm.CREAM), Vector3(sin(b) * 14.3, 6.2, -cos(b) * 14.3), -b)
			k.cloth(Vector3(sin(b) * 13.8, 6.15, -cos(b) * 13.8), -b, [Color("#7fc7b8"), Color("#f2a99b"), Color("#a9b8e8")][i % 3], 1.0, 1.5)
	for q in [[-5.3, -3.9, 2.5, true], [5.4, -4.0, 2.5, true], [-7.4, -0.9, 1.25, false], [7.5, -1.0, 2.2, true], [-2.3, -6.6, 1.0, false], [2.4, -6.6, 2.3, true]]:
		k.column(Vector3(q[0], 0, q[1]), q[2], 0.3, q[3])
	for q in [[-6.6, -4.9], [6.8, -4.6], [-3.4, -6.9], [3.7, -7.0]]:
		k.bush(Vector3(q[0], 0, q[1]), 0.8)
	for q in [[-5.6, 1.6], [5.7, 1.4], [-4.9, 3.4], [4.8, 3.7], [-6.8, -1.8], [6.9, -1.6], [-4.4, -4.6], [4.6, -4.5], [0.4, -6.0]]:
		k.flowers(Vector3(q[0], 0, q[1]), 7, 0.55)
	for q in [["Plants", -7.3, -3.6], ["Plants_004", 7.4, -3.5], ["Plants_005", -6.6, 0.7], ["Plants_010", 6.7, 0.5]]:
		k.bit("hero", q[0], Vector3(q[1], 0, q[2]), 1.1)
	_trees(["", "#4f7d52", "", "#5c8040"], false, 2.75)


## C: a giant tree stump in a quiet clearing.
func stump(_dusk: bool) -> void:
	k.lawn(RaceShapes.lathe([[-0.02, 24.0, Calm.GRASS], [0.0, 24.0, Calm.GRASS]], 40, 0.0))
	var bark := Color("#a87650")
	k.add(RaceShapes.lathe([[-0.05, R + 0.75, bark.darkened(0.15)], [0.06, R + 0.45, bark], [0.18, R + 0.26, bark.lightened(0.12)], [TOP, R + 0.2, Color("#c79a6c")]], 26, 0.13))
	var tones := [Color("#f0d2a2"), Color("#e6c290")]
	var q := R + 0.06
	var i := 0
	while q > 0.2:   # its rings, a little wobbly
		var f := RaceShapes.lathe([[TOP - 0.04, q, tones[i % 2]], [TOP + 0.0015 * i, q, tones[i % 2]]], 30, 0.0)
		for w in f:
			w[0] = w[0].map(func(p): return p * Vector3(1.0 + 0.02 * sin(atan2(p.z, p.x) * 3.0 + q), 1, 1.0 + 0.02 * cos(atan2(p.z, p.x) * 2.0 + q)))
		k.add(f)
		q -= [0.16, 0.42, 0.13, 0.34][i % 4]
		i += 1
	for a in [0.35, 1.0, 1.75, 2.5, 3.4, 4.3, 5.2, 5.9]:   # roots
		var root := RaceShapes.lathe([[0.0, 0.62, bark], [0.35, 0.40, bark.lightened(0.05)], [0.95, 0.26, bark], [1.15, 0.16, bark.lightened(0.05)]], 7, 0.12)
		root = RaceShapes.moved(root, Transform3D(Basis.from_scale(Vector3(1, 0.42, 1)) * Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO))
		k.add(root, Vector3(cos(a), 0, sin(a)) * (R + 0.2), -a)
	# Logs to sit on.
	for w in [[-6.6, -4.4, 0.95], [6.7, -4.3, -0.95], [-2.6, -7.4, 0.32], [2.7, -7.5, -0.30], [-7.8, -8.0, 0.75], [7.8, -8.0, -0.75], [0.0, -10.2, 0.0]]:
		var at := Vector3(w[0], 0.42, w[1])
		k.add(RaceShapes.trunk(0.45, 4.2), at, w[2])
		var along := Vector3(cos(w[2]), 0, -sin(w[2]))
		for n in 3:
			if k.rng.randf() < 0.85:
				_seat(at + along * (n - 1) * 1.25 + Vector3.UP * 0.42, 0, w[1] > -8.0)
	for w in [[-4.5, 2.2, 0.5], [-4.9, 1.7, 0.32], [4.7, 2.4, 0.55], [5.1, 1.8, 0.35], [-4.6, -2.7, 0.42], [4.9, -2.5, 0.45], [-9.0, -4.5, 0.8], [9.2, -4.4, 0.8]]:   # toadstools
		var cap := Color("#f2958a") if int(w[0] * 10) % 2 else Color("#f6c58a")
		k.add(RaceShapes.lathe([[0.0, 0.26, Calm.CREAM], [0.7, 0.2, Color("#f3dcc4")], [0.72, 0.62, cap.darkened(0.06)], [0.9, 0.6, cap], [1.15, 0.4, cap.lightened(0.12)], [1.3, 0.0, cap]], 9, 0.06), Vector3(w[0], 0, w[1]), 0.0, w[2] * 1.5)
	for w in [[-6.2, 0.6], [6.0, 0.4], [-3.6, 4.4], [3.3, 4.7], [0.2, -5.4], [-8.5, -1.4], [8.6, -1.5]]:
		k.flowers(Vector3(w[0], 0, w[1]), 8, 0.7)
	for w in [["Plants", -5.6, -1.0], ["Plants_004", 5.9, -1.2], ["Plants_005", -8.3, -6.2], ["Plants_010", 8.4, -6.3], ["Plants_002", 0.0, -8.3]]:
		k.bit("hero", w[0], Vector3(w[1], 0, w[2]), 1.4)
	var n := 0   # the forest: near trees and far ones
	for w in [[-8.6, -10.5, 1.2], [-4.6, -13.0, 1.3], [0.2, -14.6, 1.25], [4.9, -12.8, 1.3], [8.8, -10.4, 1.2], [-11.5, -6.8, 1.2], [11.8, -6.6, 1.2], [-9.5, -17.0, 1.7], [-3.0, -19.5, 1.7], [3.4, -19.5, 1.7], [9.4, -17.0, 1.7], [-15.5, -13.0, 1.7], [15.5, -13.0, 1.7]]:
		k.tree(["apple_tree", "peach_tree"][n % 2], Vector3(w[0], 0, w[1]), w[2], n * 1.7, "#456f55" if n > 6 else ["", "#557a3c"][n % 2], 0.8)
		n += 1
	for w in [[-6.5, -11.6], [-2.2, -12.6], [2.5, -12.5], [6.8, -11.5], [-10.4, -8.6], [10.5, -8.4]]:
		k.bush(Vector3(w[0], 0, w[1]), 1.2)
	k.hills([[-26, -11, -48, 18, Color("#a9dcb4")], [0, -13, -56, 20, Color("#bfe6c4")], [27, -11, -48, 17, Color("#a9dcb4")]])
