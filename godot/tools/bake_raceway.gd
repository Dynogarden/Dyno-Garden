extends SceneTree
## Builds everything that stands on raceway island (stands, arches, the
## cave, the bridge, buoys…) from simple shapes and merges it into a few
## pieces: models/raceway/sets.scn, colored by vertex colors. Pieces named
## "…_Plain" get no ink line, "…_Glow" shine (scripts/raceway.gd). Run after
## make_raceway.py:
## godot --headless --path godot --script res://tools/bake_raceway.gd -- --check

const DIR := "res://models/raceway/"
const SKILL := {"run": Color("#35c27a"), "power": Color("#f0606a"), "fly": Color("#a45fe0"), "swim": Color("#2aa6e6")}
const INK := Color("#17121f")
const GOLD := Color("#fbdf72")
const M := 1.1
var net := {}
var groups := {}                 # name -> {"v", "n", "c", "i"}
var pivots := {}                 # name -> where that piece's middle is
var foam := PackedVector3Array()  # everything standing in the water: (x, how big round, z), for the foam round it
var group := ""                  # the piece being built
var here := Transform3D.IDENTITY # shapes are placed within this


func _initialize() -> void:
	net = JSON.parse_string(FileAccess.get_file_as_string(DIR + "network.json"))
	_stadium()
	_arches()
	_run_things()
	_power_things()
	_cave()
	_bridge()
	_sky_things()
	_water_things()
	var top := Node3D.new()
	top.name = "Sets"
	var tris := 0
	for k in groups:
		var g: Dictionary = groups[k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g.v
		arr[Mesh.ARRAY_NORMAL] = g.n
		arr[Mesh.ARRAY_COLOR] = g.c
		arr[Mesh.ARRAY_INDEX] = g.i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = k
		mi.mesh = m
		mi.position = pivots.get(k, Vector3.ZERO)
		top.add_child(mi)
		mi.owner = top
		tris += g.i.size() / 3
	top.set_meta("foam", foam)
	var pack := PackedScene.new()
	pack.pack(top)
	print("saved: ", error_string(ResourceSaver.save(pack, DIR + "sets.scn", ResourceSaver.FLAG_COMPRESS)), ", %d pieces, %dk triangles" % [groups.size(), tris / 1000])
	quit()


# ---- Shapes ----

func put(m: Mesh, at: Transform3D, c: Color, flip := false) -> void:
	var a := m.surface_get_arrays(0)
	if not groups.has(group):
		groups[group] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var g: Dictionary = groups[group]
	var t := here * at
	t.origin -= pivots.get(group, Vector3.ZERO)
	var nb := t.basis.inverse().transposed()
	var base: int = g.v.size()
	for q: Vector3 in a[Mesh.ARRAY_VERTEX]:
		g.v.append(t * q)
		g.c.append(c)
	if a[Mesh.ARRAY_COLOR] != null:   # (painted already: race_shapes.gd)
		for i in a[Mesh.ARRAY_COLOR].size():
			g.c[base + i] = a[Mesh.ARRAY_COLOR][i] * c
	for q: Vector3 in a[Mesh.ARRAY_NORMAL]:
		g.n.append((nb * q).normalized() * (-1.0 if flip else 1.0))
	var idx := PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size())) if a[Mesh.ARRAY_INDEX] == null else PackedInt32Array(a[Mesh.ARRAY_INDEX])
	for i in range(0, idx.size(), 3):
		if flip:
			g.i.append_array([base + idx[i], base + idx[i + 2], base + idx[i + 1]])
		else:
			g.i.append_array([base + idx[i], base + idx[i + 1], base + idx[i + 2]])


func shape(faces: Array, at: Vector3, rot := Vector3.ZERO, round_off := true) -> void:
	put(RaceShapes.mesh(faces, round_off), tf(at, rot), Color.WHITE)


func tf(at: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), at)


func box(size: Vector3, c: Color, at: Vector3, rot := Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	put(m, tf(at, rot), c)


func ball(r: float, c: Color, at: Vector3, squash := 1.0, fine := 14) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0 * squash
	m.radial_segments = fine
	m.rings = fine / 2
	put(m, tf(at), c)


func rod(r: float, h: float, c: Color, at: Vector3, rot := Vector3.ZERO, top := -1.0, sides := 12) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if top < 0.0 else top
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	put(m, tf(at, rot), c)


func hoop(r: float, thick: float, c: Color, at: Vector3, rot := Vector3.ZERO) -> void:
	var m := TorusMesh.new()
	m.inner_radius = r - thick
	m.outer_radius = r + thick
	m.rings = 36
	m.ring_segments = 8
	put(m, tf(at, rot), c)


## A place `s` meters along a piece of track, and which way it runs there.
func on(id: String, s: float) -> Vector3:
	var p: Array = net.edges[id].pts
	var t := clampf(s / net.edges[id].m, 0.0, 1.0) * (p.size() - 1)
	var i := mini(int(t), p.size() - 2)
	return Vector3(p[i][0], p[i][1], p[i][2]).lerp(Vector3(p[i + 1][0], p[i + 1][1], p[i + 1][2]), t - i)


func ahead(id: String, s: float) -> Vector3:
	return ((on(id, s + 0.6) - on(id, s - 0.6)) * Vector3(1, 0, 1)).normalized()


func yaw(id: String, s: float) -> float:
	var a := ahead(id, s)
	return atan2(a.x, a.z)


func beside(id: String, s: float, side: float, grounded := false) -> Vector3:
	var a := ahead(id, s)
	var p := on(id, s) + Vector3(-a.z, 0, a.x) * side
	if grounded:
		p.y = ground(p)
	return p


func ground(p: Vector3) -> float:
	var g: Dictionary = net.ground
	var x: float = (p.x - g.x) / g.cell
	var z: float = (p.z - g.z) / g.cell
	var i := clampi(int(x), 0, int(g.nx) - 2)
	var j := clampi(int(z), 0, g.y.size() / int(g.nx) - 2)
	var n := int(g.nx)
	return lerpf(lerpf(g.y[j * n + i], g.y[j * n + i + 1], x - i), lerpf(g.y[(j + 1) * n + i], g.y[(j + 1) * n + i + 1], x - i), z - j)


## Whether that's out of every other road's lanes.
func clear_of(p: Vector3, id: String, room := 4.7) -> bool:
	for o in net.edges:
		if o != id and net.edges[o].pts.any(func(q): return Vector2(q[0] - p.x, q[2] - p.z).length() < room and absf(q[1] - p.y) < 3.0):
			return false
	return true


func fr(id: String, f: float) -> float:
	return f * float(net.edges[id].m)


# ---- The stadium ----

func _stadium() -> void:
	var seats := [Color("#8bd7ea"), Color("#f4989a"), Color("#fbdf72"), Color("#8fe3b0"), Color("#d799ec")]
	var y0 := M
	group = "Floor_Plain"
	rod(7.05, 0.05, Color.WHITE, Vector3(0, y0 + 0.02, 0), Vector3.ZERO, -1.0, 72)
	for i in 48:
		for j in 2:
			if (i + j) % 2:
				var a := TAU * (i + 0.5) / 48.0
				var r := 6.6 - j * 0.8
				box(Vector3(TAU * r / 48.0, 0.06, 0.8), INK, Vector3(cos(a) * r, y0 + 0.022, sin(a) * r), Vector3(0, -a + PI * 0.5, 0))
	rod(5.4, 0.08, Color("#a7e06a"), Vector3(0, y0 + 0.03, 0), Vector3.ZERO, -1.0, 64)
	for i in 60:
		var a := TAU * (i + 0.5) / 60.0
		if absf(wrapf(a, 0.0, PI * 0.5) - PI * 0.25) > PI * 0.25 - 0.36:
			continue   # (the four gates)
		var out := Vector3(cos(a), 0, sin(a))
		var turn := Vector3(0, -a + PI * 0.5, 0)
		var q := int(a / (PI * 0.5))
		for t in 4:
			var r := 14.6 + t * 1.25
			var h := 0.9 + t * 0.8
			group = "Stand%d_Plain" % q
			box(Vector3(TAU * r / 60.0 + 0.16, h, 1.3), seats[(i / 3) % 5].lerp(Color.WHITE, 0.24 * (t % 2)), out * r + Vector3.UP * (y0 + h * 0.5), turn)
			# (who sits here: raceway.gd _fill_stands, with the same rows and gates)
		var r3 := 14.6 + 4 * 1.25
		group = "Stand%d" % q
		box(Vector3(TAU * r3 / 60.0 + 0.16, 4.6, 0.35), Color("#fff8ee"), out * (r3 - 0.4) + Vector3.UP * (y0 + 2.3), turn)
		box(Vector3(TAU * r3 / 60.0 + 0.2, 1.1, 0.42), seats[(i / 3 + 1) % 5], out * (r3 - 0.4) + Vector3.UP * (y0 + 4.1), turn)
		box(Vector3(TAU * r3 / 60.0 + 0.2, 0.5, 0.42), seats[(i / 3 + 1) % 5], out * (r3 - 0.4) + Vector3.UP * (y0 + 0.9), turn)
		if i % 3 == 1:
			rod(0.08, 2.4, Color.WHITE, out * r3 + Vector3.UP * (y0 + 5.6), Vector3.ZERO, -1.0, 8)
			box(Vector3(1.2, 0.68, 0.06), seats[(i / 3 + 2) % 5], out * r3 + Vector3(0.66, y0 + 6.4, 0), Vector3(0, 0.2, 0))
	group = "Podium"
	for q in [[0.0, 1.1, Color("#fbdf72")], [-1.5, 0.75, Color("#e4e8f2")], [1.5, 0.5, Color("#eec096")]]:
		box(Vector3(1.45, q[1], 1.45), q[2], Vector3(q[0], y0 + q[1] * 0.5, 0.0))


func _arch(at: Vector3, turn: float, c: Color, half: float, tall: float) -> void:
	here = Transform3D(Basis(Vector3.UP, turn), at)
	for s in [-1.0, 1.0]:
		var bands := []
		for k in 8:
			bands.append([tall * k / 7.0, 0.32 - 0.008 * k, c if k % 2 == 0 else Color("#fffdf6")])
		shape(RaceShapes.lathe(bands, 8), Vector3(s * half, 0, 0))
		shape(RaceShapes.lathe([[-0.05, 0.62, Color("#6f7f95")], [0.22, 0.62, Color("#8b9bb0")], [0.36, 0.40, Color("#8b9bb0")]], 8), Vector3(s * half, 0, 0))
		shape(RaceShapes.lathe([[-0.22, 0.34, GOLD.darkened(0.12)], [-0.05, 0.52, GOLD], [0.30, 0.52, GOLD.lightened(0.35)], [0.58, 0.24, GOLD.lightened(0.35)]], 8), Vector3(s * half, tall + 0.2, 0))
		var post := here * Vector3(s * half, 0, 0)
		if ground(post) < -0.2:
			foam.append(Vector3(post.x, 0.3, post.z))
	var w := half * 2.0 + 0.5
	box(Vector3(w, 1.3, 0.3), Color.WHITE, Vector3(0, tall - 0.6, 0))
	for i in 12:
		for j in 2:
			if (i + j) % 2:
				box(Vector3(w / 12.0, 0.65, 0.36), INK, Vector3((i - 5.5) * w / 12.0, tall - 0.925 + j * 0.65, 0))
	for i in 9:   # bunting under it
		var x := (i - 4) * (w - 1.0) / 9.0
		var y := tall - 1.27
		var p := (w - 1.0) / 9.0 * 0.46
		var cc: Color = c if i % 2 == 0 else GOLD
		shape([[[Vector3(x - p, y, 0.05), Vector3(x + p, y, 0.05), Vector3(x, y - 0.62, 0.05)], cc], [[Vector3(x + p, y, -0.05), Vector3(x - p, y, -0.05), Vector3(x, y - 0.62, -0.05)], cc.darkened(0.1)]], Vector3.ZERO)
	here = Transform3D.IDENTITY


## A start arch where each area begins, and the stadium's four gates.
func _arches() -> void:
	for z in net.zones:
		var c: Color = SKILL[net.edges[z].skill]
		group = "Start_" + z
		var p := on(z, net.start)
		_arch(p, yaw(z, net.start), c, 4.5, 6.6)
		group = "Gate_" + z
		var id: String = z + "_home"
		for i in range(int(net.edges[id].m / 0.4), 0, -1):   # (where it comes in between the stands)
			var q := on(id, i * 0.4)
			if Vector2(q.x, q.z).length() > 14.2:
				_arch(Vector3(q.x, M, q.z), yaw(id, i * 0.4), c, 4.6, 6.9)
				break


# ---- Run ----

func _run_things() -> void:
	for id in net.edges:
		for s in net.edges[id].get("logs", []):
			group = "Logs_" + id
			here = tf(on(id, s), Vector3(0, yaw(id, s), 0))
			shape(RaceShapes.trunk(0.24, 7.3), Vector3(0, 0.2, 0))
			group = "Moss_Plain"
			shape(RaceShapes.moss(0.24), Vector3(0, 0.2, 0))
			here = Transform3D.IDENTITY


# ---- Power ----

func _power_things() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var climb: Array = net.edges.wall.does[1]
	var foot := on("wall", climb[1])
	var top := on("wall", climb[2])
	var tall := top.y - foot.y
	group = "Wall"
	var deep := Vector2(top.x - foot.x, top.z - foot.z).length() + 1.2
	here = tf(foot, Vector3(0, atan2(top.x - foot.x, top.z - foot.z), 0))   # (its face at the foot of the climb)
	box(Vector3(9.2, tall + 0.04, deep), Color("#a5633f"), Vector3(0, tall * 0.5, deep * 0.5))
	for k in 6:   # (courses of blocks, each its own shade)
		var n := 6
		for i in n + 1:
			var x0 := clampf((i - 0.5 * (k % 2)) * 9.2 / n - 4.6, -4.6, 4.6)
			var x1 := clampf((i + 1 - 0.5 * (k % 2)) * 9.2 / n - 4.6, -4.6, 4.6)
			if x1 - x0 > 0.1:
				var cc := Color("#dd9468").lerp(Color("#c97f57"), fposmod(sin(i * 12.9 + k * 7.7) * 43.7, 1.0))
				box(Vector3(x1 - x0 - 0.09, tall / 6.0 - 0.09, 0.12), cc, Vector3((x0 + x1) * 0.5, tall * (k + 0.5) / 6.0, 0.0))
	box(Vector3(9.5, 0.3, 0.5), Color("#fff1dd"), Vector3(0, tall, 0.1))
	for i in 6:
		for j in 9:
			ball(0.2, [GOLD, Color("#8bd7ea"), Color("#8fe3b0"), Color("#f4989a")][(i + j * 3) % 4],
				Vector3(-3.6 + j * 0.9 + rng.randf_range(-0.2, 0.2), 0.45 + i * (tall - 0.9) / 5.0, -0.08), 1.0, 8)
	here = Transform3D.IDENTITY
	group = "Rubble"
	var lumps := RandomNumberGenerator.new()
	lumps.seed = 5
	for i in 34:
		var s := fr("quarry", rng.randf())
		var p := beside("quarry", s, (1.0 if i % 2 else -1.0) * rng.randf_range(4.8, 7.2), true)
		if p.y > 5.0 and clear_of(p, "quarry", 5.3) and p.distance_to(on("quarry", INF)) > 6.6:
			var big := rng.randf_range(0.4, 0.95)
			shape(RaceShapes.boulder(big, Color("#d9b79a").lerp(Color("#c79d86"), rng.randf()), lumps), p)


# ---- The cave ----

func _cave() -> void:
	var a: float = net.edges.cave.tunnel[0]   # (its doors: clear of the roads beside it)
	var b: float = net.edges.cave.tunnel[1]
	var hill := func(u: float) -> float: return lerpf(a + 5.9, b - 5.9, u)
	var humps := [[0.0, 0.0, 5.6], [0.23, -1.0, 5.7], [0.46, 1.0, 5.8], [0.88, -0.6, 5.7], [1.0, 0.0, 5.5], [0.1, 3.2, 3.2], [0.9, -3.2, 3.3]]
	# Inside: a half pipe seen only from within, so the camera looks in through its back.
	group = "CaveInside_Plain"
	var n := 30
	var sides := 14
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in n + 1:
		var s := lerpf(a, b, float(i) / n)
		var c := on("cave", s)
		var f := ahead("cave", s)
		var side := Vector3(-f.z, 0, f.x)
		for j in sides + 1:
			var t := PI * j / sides
			var bump := 1.0 + 0.05 * sin(j * 2.6 + i * 1.9) + 0.04 * sin(i * 0.9 - j * 1.3)
			var out := side * cos(t) * 5.0 + Vector3.UP * sin(t) * 5.2
			v.append(c + out * bump + Vector3.DOWN * 0.15)
			nn.append(-out.normalized())
	for i in n:
		for j in sides:
			var k := i * (sides + 1) + j
			for q in [[k, k + 1, k + sides + 1], [k + 1, k + sides + 2, k + sides + 1]]:
				var face: Vector3 = (v[q[2]] - v[q[0]]).cross(v[q[1]] - v[q[0]])   # (Godot's front faces wind clockwise)
				if face.dot(nn[q[0]]) < 0.0:
					q = [q[0], q[2], q[1]]
				idx.append_array(q)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	put(m, Transform3D.IDENTITY, Color("#6d5a9c"))
	# Crystals along the walls.
	var cols := [Color("#d799ec"), Color("#8bd7ea"), Color("#f4a8dc")]
	for i in 8:
		for sd in [-1.0, 1.0]:
			var s := lerpf(a + 1.5, b - 1.5, (i + (0.5 if sd > 0.0 else 0.0)) / 8.0)
			var p := beside("cave", s, sd * 4.35)
			group = "CaveCrystals_Glow"
			for k in 3:
				rod(0.3, 1.9 - k * 0.45, cols[(k + i) % 3], p + ahead("cave", s) * (k - 1) * 0.42 + Vector3.UP * 0.6, Vector3(0, i, sd * (0.25 + 0.2 * k)), 0.03, 6)
	# Outside: a grassy hill with crystals on top.
	group = "CaveHill"
	for q in humps:
		var c := beside("cave", hill.call(q[0]), q[1])
		ball(q[2], Color("#e3cda8"), c, 0.98, 22)
	group = "CaveHill_Plain"
	for q in humps:
		var c := beside("cave", hill.call(q[0]), q[1])
		ball(q[2] * 0.86, Color("#a7e06a"), c + Vector3.UP * q[2] * 0.36, 0.86, 22)
	group = "CaveHill_Glow"
	for q in [[0.2, 0.4, 6.2], [0.62, 0.7, 6.4], [1.0, -0.4, 5.9]]:
		var c: Vector3 = beside("cave", hill.call(q[0]), q[1]) + Vector3.UP * q[2]
		for k in 3:
			rod(0.42, 2.2 - k * 0.5, cols[k], c + Vector3((k - 1) * 0.65, 0, k * 0.3), Vector3(0, 0, (1 - k) * 0.4), 0.04, 6)
	group = "CaveHill_Plain"   # (dark doorways from outside; gone with the hill once you're in)
	for q in [[a + 0.12, 0.0], [b - 0.12, 0.0]]:
		here = tf(on("cave", q[0]), Vector3(0, yaw("cave", q[0]), 0))
		rod(4.6, 0.06, Color("#33285a"), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), -1.0, 36)
		here = Transform3D.IDENTITY
	# Its two doorways.
	group = "CaveDoors"
	for q in [[a, 1.0], [b, -1.0]]:
		here = tf(on("cave", q[0]), Vector3(0, yaw("cave", q[0]), 0))
		hoop(4.75, 0.42, Color("#efe3cf"), Vector3(0, 0.0, 0), Vector3(PI * 0.5, 0, 0))
		here = Transform3D.IDENTITY


# ---- The rope bridge ----

func _bridge() -> void:
	group = "Bridge"
	var a := 0.0
	var b := 0.0
	for i in 400:   # (over the gap in the ground)
		var s := fr("bridge", i / 400.0)
		var p := on("bridge", s)
		if p.y - ground(p) > 0.6:
			if a == 0.0:
				a = s
			b = s
	a -= 1.4
	b += 1.4
	var n := int((b - a) / 0.42)
	for i in n + 1:
		var s := lerpf(a, b, float(i) / n)
		box(Vector3(7.7, 0.16, 0.34), Color("#b98350") if i % 2 else Color("#cb9660"), on("bridge", s) + Vector3.DOWN * 0.025, Vector3(0, yaw("bridge", s), sin(i * 1.7) * 0.02))
		for side in [-3.95, 3.95]:
			if i % 5 == 0:
				rod(0.09, 1.5, Color("#8a5f3c"), beside("bridge", s, side) + Vector3.UP * 0.7, Vector3.ZERO, -1.0, 8)
			if i < n:
				var p := beside("bridge", s, side)
				var q := beside("bridge", lerpf(a, b, float(i + 1) / n), side)
				var dip := func(k: int) -> float: return 1.38 - 0.24 * sin(PI * fposmod(k / 5.0, 1.0))
				p.y += dip.call(i)
				q.y += dip.call(i + 1)
				var d := q - p
				put(_rope(d.length()), Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (p + q) * 0.5), Color("#f6e6c4"))


func _rope(l: float) -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(0.08, 0.08, l + 0.04)
	return m


# ---- Fly ----

func _cloud(at: Vector3, s: float) -> void:
	for q in [[0.0, 0.0, 0.0, 1.0], [-1.1, -0.2, 0.2, 0.72], [1.1, -0.15, 0.1, 0.8], [0.45, 0.35, -0.3, 0.75], [-0.5, 0.25, 0.3, 0.65]]:
		ball(q[3] * s, Color.WHITE, at + Vector3(q[0], q[1], q[2]) * s, 1.0, 16)


func _sky_things() -> void:
	group = "Clouds_Plain"
	for q in [["clouds", 0.33, 7.0, 1.6], ["clouds", 0.52, -6.6, 1.9], ["clouds", 0.7, 6.8, 1.4], ["clouds", 0.12, -6.0, 1.2], ["cliffs", 0.26, 7.4, 1.3], ["cliffs", 0.75, -7.2, 1.3], ["cliffs", 0.5, -7.0, 1.5]]:
		_cloud(beside(q[0], fr(q[0], q[1]), q[2]) + Vector3.DOWN * 0.8, q[3])
	var k := 0
	for f in [0.15, 0.45, 0.72]:
		var p := beside("cliffs", fr("cliffs", f), 8.4, true)
		if p.y < 5.0:
			continue
		group = "Windmills"
		var cream := Color("#fff6e4")
		shape(RaceShapes.lathe([[0.0, 0.80, Color("#b9a58e")], [0.35, 0.74, cream], [1.7, 0.62, Color("#f4989a")], [1.95, 0.60, cream], [4.5, 0.40, Color("#e2685e")], [4.62, 0.62, Color("#f0796c")], [5.5, 0.05, Color("#f0796c")]], 8, 0.07), p)
		shape(RaceShapes.block(Vector3(0.55, 0.95, 0.12), Vector3(0, 0.8, 0.70), Color("#8e5c3c")), p, Vector3.ZERO, false)
		shape(RaceShapes.block(Vector3(0.34, 0.4, 0.12), Vector3(0, 3.0, 0.48), Color("#7fb7d6")), p, Vector3.ZERO, false)
		k += 1
		group = "Blades%d" % k
		pivots[group] = p + Vector3(0, 5.0, 0.5)
		here = tf(pivots[group])
		ball(0.42, GOLD, Vector3.ZERO)
		for q in 4:
			var t := q * PI * 0.5
			box(Vector3(0.66, 2.3, 0.08), [Color("#f4989a"), Color("#8bd7ea")][q % 2], Vector3(-sin(t), cos(t), 0) * 1.45, Vector3(0, 0, t))
		here = Transform3D.IDENTITY


# ---- Swim ----

func _water_things() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for q in [["lagoon", 12], ["lagoon_home", 8], ["sea", 12]]:
		group = "Buoys_" + q[0]
		var wet: float = net.edges[q[0]].does[-1][1] if q[0] != "lagoon" else net.edges.lagoon.m - 6.2
		for i in q[1]:
			var s: float = lerpf(3.5 if q[0] == "lagoon" else 7.0, wet - 1.0, float(i) / (q[1] - 1))
			for side in [-4.35, 4.35]:
				var p := beside(q[0], s, side, true)
				if p.y < -0.15 and clear_of(Vector3(p.x, 0.0, p.z), q[0]):
					p.y = 0.0
					foam.append(Vector3(p.x, 0.46, p.z))
					shape(RaceShapes.buoy(Color("#ff7a68") if i % 2 else Color("#ffc94a")), p, Vector3(0, i * 0.7, 0))
	group = "Lilies"
	for i in 26:
		var p := beside("lagoon", fr("lagoon", rng.randf_range(0.08, 0.92)), (1.0 if i % 2 else -1.0) * rng.randf_range(5.3, 7.4), true)
		if p.y < -0.3:
			var wide := rng.randf_range(0.6, 1.1)
			foam.append(Vector3(p.x, wide, p.z))
			shape(RaceShapes.pad(wide, i * 1.9), Vector3(p.x, 0.02, p.z))
			if i % 3 == 0:
				group = "Lotus_Plain"
				shape(RaceShapes.lotus(0.58, Color("#ff9ccb")), Vector3(p.x, 0.10, p.z))
				group = "Lilies"
