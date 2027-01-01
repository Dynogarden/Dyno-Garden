extends SceneTree
## Builds the Colosseum's koi pond (scripts/colosseum.gd): a round dock with a lower
## ring to land on, lily pads, grassy banks for the crowd, trees behind. Everything
## that stands still is merged into a few painted pieces, so phones draw it in no
## time, and how far the shore is comes ready-made for the water
## (shaders/pond_water.gdshader). Saves models/arena/pond.scn. Run again after
## changing it:
## godot --headless --path godot --script res://tools/bake_arena.gd -- --check
## Drafts: concepts/calm_arenas/.

const OUT := "res://models/arena/pond.scn"
const GRASS := Color(0.60, 0.86, 0.38)      # the Orchard's (make_models.py THEMES)
const MOSS := Color("#7fc45a")
const STONE := Color("#d8cbb2")
const WOOD := Color("#cf9a68")
const DARK := Color("#8f6142")
const CREAM := Color("#efe3ca")
const PINKS := [Color("#ffb3c8"), Color("#ffe3ec"), Color("#ffd0a8")]
const TONES := [Color("#d6a474"), Color("#cc9766"), Color("#dfb084"), Color("#c99260")]
const LOW_TONES := [Color("#bd8c62"), Color("#b38058"), Color("#c6976c"), Color("#ae7d56")]   # the lower ring's: a shade darker

const R := 3.1                       # the dock (Tune.COLOSSEUM.RING_R)
const TOP := 0.26                    # colosseum.gd MAT_Y…
const LOW := -0.16                   # …and LOW_Y, where a dino out of the ring lands
const RING := Vector2(5.3, 3.95)     # the lower ring's size: longest where they're knocked to
const WATER := -0.66
const ROUND := 2.35                  # how far round the banks go (radians from the back)
const MAP := Rect2(-13, -12, 26, 24) # what the shore map covers
const FAR := 3.0                     # m: as far from the shore as it tells

var faces: Array = []       # the painted set
var lawn: Array = []        # grass (gets the lawn's patches)
var glow: Array = []        # the lamps' light
var wet: Array[Vector3] = []   # what stands in the water: (x, how big round, z)
var seats := []             # {"at", "turn", "block", "front", "sure"}
var rng := RandomNumberGenerator.new()
var plants := {}            # kind -> where each stands (the game draws them there)


func _initialize() -> void:
	rng.seed = 11
	_dock()
	_banks()
	_pond()
	_trees()
	var top := Node3D.new()
	top.name = "Pond"
	var tris := 0
	for q in [["Set", RaceShapes.mesh(faces, false)], ["Lawn", RaceShapes.mesh(lawn, false)], ["Glow", RaceShapes.mesh(glow, false)], ["Koi", RaceShapes.mesh(_koi(), false)]]:
		var mi := MeshInstance3D.new()
		mi.name = q[0]
		mi.mesh = q[1]
		top.add_child(mi)
		mi.owner = top
		tris += (q[1] as Mesh).get_faces().size() / 3
	top.set_meta("seats", seats)
	top.set_meta("plants", plants)
	top.set_meta("shore", _shore())
	top.set_meta("map", MAP)
	top.set_meta("water_y", WATER)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/arena"))
	var pack := PackedScene.new()
	pack.pack(top)
	print("saved: ", error_string(ResourceSaver.save(pack, OUT, ResourceSaver.FLAG_COMPRESS)), ", ", tris, " triangles")
	top.free()
	quit()


# ---- Shapes ----

func add(f: Array, at := Vector3.ZERO, turn := 0.0, k := 1.0) -> void:
	faces.append_array(RaceShapes.moved(f, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at)))


## A strip of ground bent round the pond: its grassy top goes to the lawn, and
## the bank in front of it (grass hanging over stone) to the set.
func bank(r0: float, r1: float, y: float, low: float, wob := 0.0, front := STONE) -> void:
	var a0 := -ROUND
	var a1 := ROUND
	var n := 56
	var edge := func(a: float) -> float: return _edge(r0, wob, a)
	for i in n:
		var a := lerpf(a0, a1, float(i) / n)
		var b := lerpf(a0, a1, float(i + 1) / n)
		var p := func(t: float, r: float, h: float) -> Vector3: return Vector3(sin(t) * r, h, -cos(t) * r)
		var ra: float = edge.call(a)
		var rb: float = edge.call(b)
		lawn.append([[p.call(a, r1, y), p.call(b, r1, y), p.call(b, rb, y), p.call(a, ra, y)], GRASS])
		var c := front.darkened(0.07 * (i % 2))
		faces.append([[p.call(a, ra + 0.03, y - 0.16), p.call(b, rb + 0.03, y - 0.16), p.call(b, rb + 0.03, low), p.call(a, ra + 0.03, low)], c])
		faces.append([[p.call(a, ra, y), p.call(b, rb, y), p.call(b, rb - 0.05, y - 0.2 - 0.08 * ((i + 1) % 3)), p.call(a, ra - 0.05, y - 0.2 - 0.08 * (i % 3))], Color(0.50, 0.77, 0.34).lightened(0.06 * (i % 2))])   # (grass hanging over)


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


func pad(at: Vector3, r: float, bloom := -1) -> void:
	wet.append(Vector3(at.x, r, at.z))
	add(RaceShapes.pad(r, rng.randf() * TAU), at)
	if bloom >= 0:
		add(RaceShapes.lotus(r * 0.42 + 0.12, PINKS[bloom % 3]), at + Vector3(r * 0.25, 0.08, -r * 0.1))


func _edge(r0: float, wob: float, a: float) -> float:
	return r0 + wob * (sin(a * 5.0 + r0) * 0.6 + sin(a * 11.0 + 2.0) * 0.4)


func block(size: Vector3, at: Vector3, c: Color, turn := 0.0) -> void:
	add(RaceShapes.block(size, Vector3.ZERO, c), at, turn)


## A pile standing in the water.
func pile(x: float, z: float, up: float, r := 0.17) -> void:
	add(RaceShapes.lathe([[WATER - 0.5, r, DARK.darkened(0.25)], [WATER + 0.12, r, DARK], [up, r * 0.94, DARK]], 7, 0.1), Vector3(x, 0, z))
	wet.append(Vector3(x, r, z))


# ---- The dock ----

func _dock() -> void:
	# The top: boards running away from the camera, each in three lengths.
	var wide := 0.44
	var n := ceili(R / wide)
	for i in range(-n, n):
		var x0 := maxf(i * wide + 0.012, -R + 0.02)
		var x1 := minf((i + 1) * wide - 0.012, R - 0.02)
		if x1 - x0 < 0.05:
			continue
		var z0 := sqrt(maxf(0.0, R * R - x0 * x0))
		var z1 := sqrt(maxf(0.0, R * R - x1 * x1))
		var cuts := [-1.0, rng.randf_range(-0.55, -0.1), rng.randf_range(0.15, 0.6), 1.0]
		for k in 3:
			var t: Color = TONES[posmod(i * 7 + 3, 4)].lightened(rng.randf_range(0.0, 0.10)).darkened(rng.randf_range(0.0, 0.05))
			faces.append([[Vector3(x0, TOP, z0 * cuts[k + 1] - 0.012), Vector3(x0, TOP, z0 * cuts[k] + 0.012), Vector3(x1, TOP, z1 * cuts[k] + 0.012), Vector3(x1, TOP, z1 * cuts[k + 1] - 0.012)], t])
	add(RaceShapes.lathe([[TOP - 0.06, R + 0.05, DARK], [TOP - 0.03, R + 0.05, DARK]], 40, 0.0))   # (dark between them)
	_hoop(func(a: float, out: float) -> Vector3: return Vector3(cos(a), 0, sin(a)) * (R - 0.02 + 0.24 * out), TOP + 0.025, TOP - 0.17, 30, Color("#e9c08c"))
	add(RaceShapes.lathe([[LOW - 0.02, R + 0.10, DARK.darkened(0.1)], [TOP - 0.15, R + 0.12, DARK]], 30, 0.12))   # (its side, down to the lower ring)
	# A lotus inlaid in the middle.
	for i in 8:
		var a := TAU * i / 8
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		var y := Vector3.UP * (TOP + 0.010)
		faces.append([[y + d * 0.16, y + d * 0.42 - s * 0.15, y + d * 0.78, y + d * 0.42 + s * 0.15], Color("#ffe2cf") if i % 2 else Color("#ffd0bd")])
	# The lower ring: boards fanning out from under it.
	var m := 56
	var rim := func(a: float, out: float) -> Vector3: return Vector3(cos(a) * (RING.x - 0.26 + 0.26 * out), 0, sin(a) * (RING.y - 0.26 + 0.26 * out))
	for i in m:
		var a := TAU * i / m + 0.004
		var b := TAU * (i + 1) / m - 0.004
		var y := Vector3.UP * LOW
		var c: Color = LOW_TONES[posmod(i * 7 + 2, 4)].lightened(rng.randf_range(0.0, 0.10))
		faces.append([[y + rim.call(a, 0.05), y + rim.call(b, 0.05), y + Vector3(cos(b), 0, sin(b)) * R, y + Vector3(cos(a), 0, sin(a)) * R], c])
	faces.append([range(40).map(func(i): return Vector3(cos(TAU * i / 40.0) * (RING.x - 0.05), LOW - 0.02, sin(TAU * i / 40.0) * (RING.y - 0.05))), DARK])
	for i in 40:   # (dark behind its rim, so no water shows between the blocks)
		var p := func(t: int, h: float) -> Vector3: return Vector3(cos(TAU * t / 40.0) * (RING.x - 0.05), h, sin(TAU * t / 40.0) * (RING.y - 0.05))
		faces.append([[p.call(i, LOW - 0.17), p.call(i + 1, LOW - 0.17), p.call(i + 1, LOW - 0.02), p.call(i, LOW - 0.02)], DARK])
	_hoop(rim, LOW + 0.025, LOW - 0.2, 40, Color("#d9ae7c"))
	for i in 18:
		var a := TAU * (i + 0.5) / 18
		pile(cos(a) * (RING.x - 0.16), sin(a) * (RING.y - 0.16), LOW - 0.1)
	# A rope round the back (the front and the ends stay open).
	var tip := func(i: int) -> Vector3:
		var a := lerpf(-2.62, -0.52, i / 8.0)
		return Vector3(cos(a) * (RING.x - 0.12), LOW, sin(a) * (RING.y - 0.12))
	for i in 9:
		if i == 4:
			continue   # (the way to the pier)
		add(RaceShapes.lathe([[0.0, 0.12, WOOD.darkened(0.12)], [0.42, 0.115, CREAM], [0.50, 0.13, CREAM], [0.56, 0.06, CREAM]], 7, 0.08), tip.call(i))
		if i not in [3, 8]:
			line(tip.call(i) + Vector3.UP * 0.34, tip.call(i + 1) + Vector3.UP * 0.34, 0.16, 0.035, Color("#f3deb0"))
	pier(Vector3(0, LOW - 0.03, -RING.y + 0.1), Vector3(0, 0.0, -9.7), 1.5, WATER, TONES)


## A hoop of thick timber: its top and outer side, in blocks.
func _hoop(at: Callable, y: float, low: float, n: int, wood: Color) -> void:
	for i in n:
		var a := TAU * i / n + 0.010
		var b := TAU * (i + 1) / n - 0.010
		var c := wood.darkened(0.06 * (i % 2))
		var p := func(t: float, out: float, h: float) -> Vector3: return at.call(t, out) + Vector3.UP * h
		faces.append([[p.call(a, 1.0, y), p.call(b, 1.0, y), p.call(b, 0.0, y), p.call(a, 0.0, y)], c])
		faces.append([[p.call(a, 1.0, low), p.call(b, 1.0, low), p.call(b, 1.0, y), p.call(a, 1.0, y)], c.darkened(0.2)])


# ---- The pond and its banks ----

func _banks() -> void:
	bank(9.3, 11.7, 0.0, WATER - 0.4, 0.5, Color("#c9bb9e"))
	bank(11.6, 14.0, 0.95, -0.1, 0.25)
	bank(13.9, 24.0, 1.9, 0.8, 0.25)
	for i in 38:   # stones along the shore
		var a := lerpf(-ROUND, ROUND, (i + rng.randf_range(0.1, 0.9)) / 38.0)
		if absf(sin(a)) < 0.11 and cos(a) > 0.0:
			continue
		var r := _edge(9.3, 0.5, a) - 0.12
		var big := rng.randf_range(0.2, 0.46)
		add(RaceShapes.boulder(big, Color("#c9cdd2").lerp(STONE, rng.randf()), rng), Vector3(sin(a) * r, WATER + 0.08, -cos(a) * r))
		wet.append(Vector3(sin(a) * r, big, -cos(a) * r))
	for q in [[10.5, 0.0, 17, true], [12.8, 0.95, 20, false]]:
		for i in q[2]:
			var a := lerpf(-1.35, 1.35, (i + 0.5 + rng.randf_range(-0.2, 0.2)) / q[2])
			if absf(a) > 0.17 or q[1] > 0.0:
				_seat(Vector3(sin(a) * q[0], q[1], -cos(a) * q[0]), 0, q[3], false)


func _seat(p: Vector3, block_n: int, front: bool, sure: bool) -> void:
	seats.append({"at": p, "turn": atan2(-p.x, -p.z), "block": block_n, "front": front, "sure": sure})


func _pond() -> void:
	# Lily pads big enough to sit on…
	for q in [[-6.7, -4.3, 0.95], [6.8, -4.5, 1.0], [-8.0, -1.9, 0.85], [8.1, -2.1, 0.9], [-4.5, -6.7, 0.85], [4.5, -6.8, 0.9]]:
		pad(Vector3(q[0], WATER, q[1]), q[2])
		_seat(Vector3(q[0], WATER + 0.09, q[1]), 1, true, true)
	# …and little ones, some in bloom.
	for q in [[-5.9, 3.0, 0.6, 0], [-7.0, 1.9, 0.42, -1], [6.0, 3.2, 0.62, 1], [7.1, 2.0, 0.44, -1], [-3.9, 4.6, 0.46, 1], [3.8, 4.9, 0.5, 0], [4.9, 4.4, 0.3, -1], [-7.3, 0.1, 0.42, 2], [7.4, 0.2, 0.46, 0], [-1.75, 4.75, 0.42, 2],
			[1.8, 5.0, 0.44, 1], [-2.5, 4.9, 0.25, -1], [1.2, 5.6, 0.25, -1], [-2.0, -7.7, 0.4, 1], [2.2, -7.9, 0.4, 2], [-6.0, -5.8, 0.36, 0], [6.1, -6.0, 0.36, -1], [-7.0, 4.1, 0.5, 1], [7.1, 4.2, 0.5, 2]]:
		pad(Vector3(q[0], WATER, q[1]), q[2], q[3])
	for q in [[-8.4, -3.6, 9], [8.5, -3.7, 9], [-6.6, -6.4, 7], [6.7, -6.5, 8], [-1.9, -8.9, 5], [-8.9, 1.0, 7], [9.0, 1.2, 7]]:
		reeds(Vector3(q[0], WATER, q[1]), q[2], 1.15)
	for s in [-1.0, 1.0]:   # a lamp on each side of the pier
		var at := Vector3(s * 1.3, 0.0, -9.7)
		add(RaceShapes.lathe([[0.0, 0.18, STONE.darkened(0.12)], [0.18, 0.15, WOOD.darkened(0.2)], [1.44, 0.09, WOOD], [1.50, 0.30, WOOD.darkened(0.1)], [1.58, 0.28, WOOD]], 6, 0.08), at)
		add(RaceShapes.lathe([[2.07, 0.41, Color("#7a8fa6")], [2.14, 0.38, Color("#8fa6bd")], [2.39, 0.07, Color("#8fa6bd")], [2.48, 0.0, Color("#8fa6bd")]], 6, 0.08), at)
		glow += RaceShapes.moved(RaceShapes.lathe([[1.58, 0.20, Color("#ffe3a1")], [2.07, 0.24, Color("#fff0c4")]], 6, 0.04), Transform3D(Basis.IDENTITY, at))


## How far the nearest shore, pad, stone or pile is, all over the pond.
func _shore() -> ImageTexture:
	var w := 260
	var h := 240
	var img := Image.create_empty(w, h, false, Image.FORMAT_R8)
	for y in h:
		for x in w:
			var p := MAP.position + Vector2((x + 0.5) / w, (y + 0.5) / h) * MAP.size
			var d := FAR
			var a := atan2(p.x, -p.y)
			if absf(a) < ROUND:
				d = minf(d, _edge(9.3, 0.5, a) - p.length())
			for q in wet:
				d = minf(d, Vector2(p.x - q.x, p.y - q.z).length() - q.y)
			img.set_pixel(x, y, Color(clampf((d + 0.2) / (FAR + 0.2), 0.0, 1.0), 0, 0))
	return ImageTexture.create_from_image(img)


# ---- Trees behind ----

func _trees() -> void:
	# [x, z, size, which (tools/plant_models.py's "grove_…"), turned]: the big ones at the back, little ones in front.
	for q in [[-11.0, -14.5, 0.95, "cherry_windswept", 0.2], [-7.6, -19.6, 1.3, "apple", 0.5], [-3.6, -19.0, 0.95, "cherry", -0.2], [4.0, -19.4, 0.95, "cherry_twin", 0.1], [8.4, -17.8, 0.95, "cherry", 0.3],
			[11.8, -15.0, 1.1, "apple_twin", 0.0], [-14.5, -10.0, 0.9, "apple", 2.6], [14.8, -9.6, 1.0, "cherry", 2.9], [-15.5, -17.0, 1.55, "cherry_umbrella", 0.3], [15.5, -17.0, 1.6, "apple_windswept", 0.1], [0.2, -23.0, 1.5, "apple_umbrella", 0.2],
			[-16.2, -3.6, 1.15, "cherry_twin", 1.2], [16.4, -3.2, 1.0, "apple", 0.8],
			[-7.1, -15.5, 0.85, "cherry_young", 0.4], [1.7, -18.6, 0.75, "apple_young", 1.4], [7.3, -15.2, 0.75, "cherry_young", 0.3], [-1.4, -19.4, 0.9, "cherry_young", 2.2], [9.8, -21.5, 1.35, "apple", 2.0], [-11.8, -20.5, 1.45, "cherry_twin", 0.1],
			[-9.2, -16.5, 1.25, "raspberry", 0.2], [-5.2, -16.0, 0.9, "blueberry", 0.1], [5.4, -16.2, 1.3, "blueberry", 0.0], [9.4, -16.6, 1.15, "raspberry", 0.3], [-13.0, -12.5, 1.3, "blueberry", 0.4], [13.2, -12.2, 1.3, "raspberry", -0.3],
			[-15.0, -6.8, 1.25, "raspberry", 0.9], [15.2, -6.4, 1.1, "blueberry", -0.9], [-2.6, -15.9, 0.65, "raspberry", 0.0], [3.2, -15.9, 0.7, "raspberry", 1.0], [-10.9, -12.4, 0.65, "raspberry", 0.6], [10.6, -12.9, 0.7, "blueberry", 0.2]]:
		_grow("grove_" + q[3], Vector3(q[0], 1.85, q[1]), q[2], q[4])


func _grow(kind: String, at: Vector3, k: float, turn: float) -> void:
	if not plants.has(kind):
		plants[kind] = []
	plants[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at))


# ---- A koi ----

## Seen from above, nose toward -z, 1.5 m long. Colored by what each part is
## (shaders/koi.gdshader paints it): red = skin, green = patches, blue = fins.
func _koi() -> Array:
	var skin := Color(1, 0, 0)
	var patch := Color(0, 1, 0)
	var fin := Color(0, 0, 1)
	var prof := [[-0.62, 0.0], [-0.52, 0.13], [-0.30, 0.20], [-0.02, 0.20], [0.14, 0.17], [0.28, 0.13], [0.40, 0.09], [0.52, 0.055]]
	var out := []
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		for s in [-1.0, 1.0]:
			var q := [Vector3(0, 0.05, a[0]), Vector3(s * a[1], 0, a[0]), Vector3(s * b[1], 0, b[0]), Vector3(0, 0.05, b[0])]
			if s < 0.0:
				q.reverse()
			out.append([q, patch if i == 1 or (i in [3, 4] and s > 0.0) or i == 6 else skin])
	for s in [-1.0, 1.0]:
		for q in [[Vector3(0, 0, 0.5), Vector3(s * 0.22, 0, 0.92), Vector3(0, 0, 0.74)], [Vector3(s * 0.16, -0.01, -0.28), Vector3(s * 0.42, -0.01, -0.10), Vector3(s * 0.18, -0.01, -0.06)]]:
			if s > 0.0:
				q.reverse()
			out.append([q, fin])
		out.append([[Vector3(s * 0.10 - 0.03, 0.05, -0.47), Vector3(s * 0.10 + 0.03, 0.05, -0.47), Vector3(s * 0.10 + 0.03, 0.05, -0.41), Vector3(s * 0.10 - 0.03, 0.05, -0.41)], Color(0, 0, 0)])
	return out
