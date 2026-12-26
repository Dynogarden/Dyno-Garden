class_name RaceShapes
## The race island's props in the gardens' style: chunky low poly shapes whose
## bands, facets and shade are painted into them (vertex colors), so a whole buoy
## or flagpole is one piece and costs no more to draw than a plain cylinder.
## Used by tools/bake_raceway.gd (what always stands there) and raceway.gd (flags,
## balloons, hoops, barriers).


## Builds a mesh from faces: [[points…], color]. Normals are averaged where faces
## meet (`round_off`) so the ink line wraps it unbroken, or left flat.
static func mesh(faces: Array, round_off := true) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var sums := {}
	for f in faces:
		var q: Array = f[0]
		var nn := Vector3.ZERO
		for i in range(1, q.size() - 1):
			nn += (q[i + 1] - q[0]).cross(q[i] - q[0])   # (Godot's fronts wind clockwise)
		nn = nn.normalized()
		for i in range(1, q.size() - 1):
			for p: Vector3 in [q[0], q[i], q[i + 1]]:
				v.append(p)
				n.append(nn)
				c.append(f[1])
				var k := Vector3i((p * 500.0).round())
				sums[k] = sums.get(k, Vector3.ZERO) + nn
	if round_off:
		for i in v.size():
			var s: Vector3 = sums[Vector3i((v[i] * 500.0).round())]
			if s.length() > 0.01:
				n[i] = s.normalized()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## A round thing standing up: rows of [height, radius, color of the band above it].
## Every other facet is a touch darker (`tone`), like a painted low poly model.
static func lathe(rows: Array, sides := 8, tone := 0.06, turn := 0.0) -> Array:
	var out := []
	var at := func(i: int, k: int) -> Vector3:
		var a := turn + TAU * k / sides
		return Vector3(cos(a) * rows[i][1], rows[i][0], sin(a) * rows[i][1])
	for i in rows.size() - 1:
		for k in sides:
			var c: Color = rows[i][2]
			c = c.darkened(tone if k % 2 else 0.0)
			if rows[i][1] < 0.002:
				out.append([[at.call(i, k), at.call(i + 1, k + 1), at.call(i + 1, k)], c])
			elif rows[i + 1][1] < 0.002:
				out.append([[at.call(i, k), at.call(i, k + 1), at.call(i + 1, k)], c])
			else:
				out.append([[at.call(i, k), at.call(i, k + 1), at.call(i + 1, k + 1), at.call(i + 1, k)], c])
	for q in [[0, true], [rows.size() - 1, false]]:
		if rows[q[0]][1] > 0.002:
			var ring := []
			for k in sides:
				ring.append(at.call(q[0], sides - k if q[1] else k))
			out.append([ring, (rows[q[0]][2] if q[1] else rows[-1][2])])
	return out


static func moved(faces: Array, t: Transform3D) -> Array:
	return faces.map(func(f): return [f[0].map(func(p): return t * p), f[1]])


static func block(size: Vector3, at: Vector3, c: Color) -> Array:
	var h := size * 0.5
	var out := []
	for ax in 3:
		for s in [-1.0, 1.0]:
			var q := []
			for w in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = s * h[ax]
				p[(ax + 1) % 3] = w[0] * h[(ax + 1) % 3]
				p[(ax + 2) % 3] = w[1] * h[(ax + 2) % 3]
				q.append(p + at)
			if s > 0.0:
				q.reverse()
			out.append([q, c.darkened(0.0 if ax == 1 and s > 0.0 else 0.05)])
	return out


# ---- The props ----

static func buoy(c: Color) -> Array:
	var white := Color("#fffdf6")
	return lathe([[-0.16, 0.36, Color("#d9e6ee")], [-0.02, 0.50, white], [0.22, 0.50, white], [0.30, 0.38, c.darkened(0.14)], [0.38, 0.36, c],
		[0.66, 0.275, white], [0.88, 0.21, c], [1.16, 0.125, c.darkened(0.14)], [1.20, 0.17, Color("#fbdf72")], [1.31, 0.17, Color("#fff0ad")], [1.40, 0.07, Color("#fff0ad")]], 8, 0.07)


## A lily pad with a notch, a turned-up rim and paler veins.
static func pad(r: float, turn: float) -> Array:
	var out := []
	var n := 12
	var g := Color("#5cc46a")
	for i in n:
		var a := turn + 0.24 + (TAU - 0.48) * i / n
		var b := turn + 0.24 + (TAU - 0.48) * (i + 1) / n
		var p := func(t: float, k: float, h: float) -> Vector3: return Vector3(cos(t) * r * k, h, sin(t) * r * k)
		var c := (g if i % 2 else g.lightened(0.14))
		out.append([[Vector3(0, 0.075, 0), p.call(a, 0.86, 0.085), p.call(b, 0.86, 0.085)], c])
		out.append([[p.call(a, 0.86, 0.085), p.call(a, 1.0, 0.15), p.call(b, 1.0, 0.15), p.call(b, 0.86, 0.085)], c.lightened(0.22)])
		out.append([[p.call(b, 1.0, 0.15), p.call(a, 1.0, 0.15), p.call(a, 0.94, -0.02), p.call(b, 0.94, -0.02)], c.darkened(0.25)])
	return out


## A water lily: two rings of petals round a gold heart.
static func lotus(r: float, c: Color) -> Array:
	var out := []
	for ring in 2:
		var n := 8 - ring * 2
		for i in n:
			var a := TAU * (i + 0.5 * ring) / n
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x)
			var up := 0.34 + 0.34 * ring
			var out_k := 1.0 - 0.38 * ring
			var root := Vector3(0, 0.04, 0)
			var mid := d * r * 0.62 * out_k + Vector3.UP * r * up * 0.5
			var tip := d * r * out_k + Vector3.UP * r * up * 1.15
			var tone := c.lightened(0.30 * ring)
			for q in [[root, mid - s * r * 0.26, tip, tone], [root, tip, mid + s * r * 0.26, tone.darkened(0.08)]]:
				out.append([[q[0], q[1], q[2]], q[3]])
				out.append([[q[2], q[1], q[0]], q[3].darkened(0.1)])
	return out + lathe([[0.02, r * 0.2, Color("#ffd75e")], [r * 0.42, r * 0.22, Color("#ffe88f")], [r * 0.52, r * 0.1, Color("#ffe88f")]], 6)


## A log lying across the track (along x): bark in facets, cut ends with rings,
## a snapped branch and a little moss.
static func trunk(r: float, long: float) -> Array:
	var bark := Color("#8e5c3c")
	var pale := Color("#f0cd98")
	var side := lathe([[-long * 0.5, r * 1.06, bark.darkened(0.12)], [-long * 0.5 + 0.12, r * 1.02, bark], [-long * 0.17, r * 0.96, bark.lightened(0.07)], [long * 0.2, r * 1.0, bark], [long * 0.5 - 0.12, r * 1.03, bark.darkened(0.12)], [long * 0.5, r * 1.06, pale]], 9, 0.13, 0.35)
	for f in side:
		if f[0].size() > 4:
			f[1] = pale
	for e in [-1.0, 1.0]:   # the rings of its cut ends
		side += lathe([[e * long * 0.5 - 0.012, r * 0.62, Color("#c98f5b")], [e * long * 0.5 + 0.012, r * 0.62, Color("#c98f5b")]], 9, 0.0)
		side += lathe([[e * long * 0.5 - 0.02, r * 0.36, pale], [e * long * 0.5 + 0.02, r * 0.36, pale]], 9, 0.0)
	var out := moved(side, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	return out


## Moss for a log's top (drawn with no ink line, which would swallow it).
static func moss(r: float) -> Array:
	var out := []
	for q in [[-2.7, 0.5], [-1.9, 0.28], [1.1, 0.42], [3.05, 0.3]]:
		out += moved(lathe([[-0.03, q[1], Color("#6fae3e")], [0.035, q[1] * 0.8, Color("#8fcf4e")], [0.055, q[1] * 0.35, Color("#8fcf4e")]], 7, 0.08), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.30 * r / q[1] / 0.2 * 1.3)), Vector3(q[0], r * 0.93, 0)))
	return out


static func flagpole() -> ArrayMesh:
	var w := Color("#fffdf6")
	return mesh(lathe([[0.0, 0.15, Color("#6f7f95")], [0.10, 0.15, Color("#8b9bb0")], [0.17, 0.075, w], [2.42, 0.065, Color("#f5c542")], [2.46, 0.125, Color("#fbdf72")], [2.60, 0.125, Color("#fff0ad")], [2.69, 0.03, Color("#fff0ad")]], 7, 0.06))


## A swallow-tailed pennant with a fold in it (along -x… its pole at x 0), in
## shades of whatever color it's tinted.
static func pennant() -> ArrayMesh:
	var out := []
	var rows := [[0.0, 0.50, 0.0], [0.42, 0.45, 0.10], [0.86, 0.40, -0.05], [1.36, 0.34, 0.07]]
	for i in 3:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var c: Color = [Color(1, 1, 1), Color(0.86, 0.86, 0.90), Color(1, 1, 1)][i]
		var q := []
		if i < 2:
			q = [[Vector3(a[0], a[1], a[2]), Vector3(b[0], b[1], b[2]), Vector3(b[0], -b[1], b[2]), Vector3(a[0], -a[1], a[2])]]
		else:   # (its two tails)
			var v := Vector3(1.04, 0.0, 0.0)
			q = [[Vector3(a[0], a[1], a[2]), Vector3(b[0], b[1], b[2]), v, Vector3(a[0], 0, a[2])], [Vector3(a[0], 0, a[2]), v, Vector3(b[0], -b[1], b[2]), Vector3(a[0], -a[1], a[2])]]
		for f in q:
			var back: Array = f.map(func(p): return p - Vector3(0, 0, 0.05))
			back.reverse()
			out.append([f, c])
			out.append([back, c.darkened(0.12)])
	return mesh(out)


static func float_ring() -> ArrayMesh:
	var w := Color("#fffdf6")
	return mesh(lathe([[-0.16, 0.36, Color("#d9e6ee")], [-0.02, 0.50, w], [0.16, 0.50, Color("#ff8a72")], [0.26, 0.42, w], [0.32, 0.2, w]], 8, 0.05))


## A balloon with a shine, its knot and a bit of string (tinted by its color).
static func balloon() -> ArrayMesh:
	var a := Color(0.80, 0.80, 0.86)
	var b := Color(0.92, 0.92, 0.95)
	var f := lathe([[-0.72, 0.10, a], [-0.50, 0.34, a], [-0.16, 0.57, b], [0.18, 0.62, Color.WHITE], [0.48, 0.45, Color.WHITE], [0.70, 0.0, Color.WHITE]], 10, 0.05)
	f += lathe([[-0.86, 0.14, a], [-0.70, 0.04, a]], 6)
	f += lathe([[-1.75, 0.012, b], [-0.84, 0.016, b]], 3, 0.0)
	return mesh(f)


## A hoop to fly through (facing along z): blocks of its color, a paler one
## between, and chunky white clasps.
static func hoop(r: float, thick: float, c: Color) -> ArrayMesh:
	var out := []
	var n := 40
	var m := 6
	var at := func(i: int, k: int, fat: float) -> Vector3:
		var a := TAU * i / n
		var b := TAU * k / m
		var q := r + cos(b) * thick * fat
		return Vector3(cos(a) * q, sin(a) * q, sin(b) * thick * fat)
	for i in n:
		var clasp := i % 5 == 0
		var col: Color = Color("#fffdf6") if clasp else (c if (i / 5) % 2 else c.lightened(0.28))
		var fat := 1.5 if clasp else 1.0
		for k in m:
			out.append([[at.call(i, k, fat), at.call(i, k + 1, fat), at.call(i + 1, k + 1, fat), at.call(i + 1, k, fat)], col.darkened(0.07 * (k % 2) + 0.05 * (i % 2 if not clasp else 0))])
		if clasp:
			for e in [0, 1]:
				var ring := []
				for k in m:
					ring.append(at.call(i + e, k if e else m - k, fat))
				out.append([ring, col])
	return mesh(out)


## The bar across a shut way: planks on two posts with feet.
static func barrier() -> ArrayMesh:
	var red := Color("#f0606a")
	var w := Color("#fffdf6")
	var f := []
	for q in [-1.0, 1.0]:
		f += moved(lathe([[0.0, 0.40, Color("#6f7f95")], [0.12, 0.40, Color("#8b9bb0")], [0.20, 0.18, w], [1.42, 0.16, red], [1.48, 0.24, red], [1.60, 0.24, red.lightened(0.2)], [1.72, 0.08, red.lightened(0.2)]], 8), Transform3D(Basis.IDENTITY, Vector3(q * 3.4, 0, 0)))
	var out := mesh(f)
	return out


## A boulder: a lumpy ball in flat facets, sunlit on top.
static func boulder(r: float, c: Color, rng: RandomNumberGenerator) -> Array:
	var rows := []
	var n := 7
	for q in [[-0.25, 0.86], [0.18, 1.0], [0.56, 0.80], [0.78, 0.46]]:
		var ring := []
		for k in n:
			var a: float = TAU * (k + 0.35 * float(q[0])) / n
			var w := r * float(q[1]) * rng.randf_range(0.84, 1.12)
			ring.append(Vector3(cos(a) * w, r * (float(q[0]) + rng.randf_range(-0.05, 0.05)), sin(a) * w))
		rows.append(ring)
	var out := []
	for i in 3:
		for k in n:
			var j := (k + 1) % n
			var tone: Color = [c.darkened(0.16), c, c.lightened(0.16)][i]
			tone = tone.darkened(0.09 * ((k + i) % 2))
			out.append([[rows[i][k], rows[i][j], rows[i + 1][j]], tone])
			out.append([[rows[i][k], rows[i + 1][j], rows[i + 1][k]], tone.lightened(0.05)])
	out.append([rows[3], c.lightened(0.30)])
	return out
