extends RefCounted
# Draft: clothes asleep. Each point is pinned to the spot of standing skin it sits on, and
# asleep it sits as far off that same spot.
const CELL := 0.08
const SOFT := 0.045      # m: how evenly the cloth follows the skin
const REACH := 0.16      # m: a cheek closer than this presses it flat
const OUT := {"triceratops": 0.44}
const FACES := true
static var cache := {}
var BAKE := false
var DIR := OS.get_cmdline_user_args()[1]   # (where the studio puts its pictures and models)

func shaped(mesh: ArrayMesh, on: Dictionary) -> Array:
	var arr := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX].duplicate()
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL].duplicate()
	var all := mesh.surface_get_blend_shape_arrays(0)
	for n in on:
		var i := -1
		for k in mesh.get_blend_shape_count():
			if mesh.get_blend_shape_name(k) == n: i = k
		if i < 0 or on[n] == 0.0: continue
		for v in pos.size():
			pos[v] += (all[i][0][v] - arr[0][v]) * float(on[n])
			nor[v] += (all[i][1][v] - arr[1][v]) * float(on[n])
	return [pos, nor, arr[Mesh.ARRAY_INDEX]]

func grid(pos: PackedVector3Array, ix: PackedInt32Array, skip := {}) -> Dictionary:
	var cells := {}
	for i in range(0, ix.size(), 3):
		if skip.has(i): continue
		var a := pos[ix[i]]; var b := pos[ix[i + 1]]; var c := pos[ix[i + 2]]
		var lo := Vector3i((a.min(b).min(c) / CELL).floor()); var hi := Vector3i((a.max(b).max(c) / CELL).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var k := Vector3i(x, y, z)
					if not cells.has(k): cells[k] = PackedInt32Array()
					cells[k].append(i)
	return cells

# The nearest point of a triangle, as shares of its corners.
func on_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a; var ac := c - a; var ap := p - a
	var d1 := ab.dot(ap); var d2 := ac.dot(ap)
	if d1 <= 0 and d2 <= 0: return Vector3(1, 0, 0)
	var bp := p - b; var d3 := ab.dot(bp); var d4 := ac.dot(bp)
	if d3 >= 0 and d4 <= d3: return Vector3(0, 1, 0)
	var vc := d1 * d4 - d3 * d2
	if vc <= 0 and d1 >= 0 and d3 <= 0: var t := d1 / (d1 - d3); return Vector3(1 - t, t, 0)
	var cp := p - c; var d5 := ab.dot(cp); var d6 := ac.dot(cp)
	if d6 >= 0 and d5 <= d6: return Vector3(0, 0, 1)
	var vb := d5 * d2 - d1 * d6
	if vb <= 0 and d2 >= 0 and d6 <= 0: var t := d2 / (d2 - d6); return Vector3(1 - t, 0, t)
	var va := d3 * d6 - d5 * d4
	if va <= 0 and d4 - d3 >= 0 and d5 - d6 >= 0: var t := (d4 - d3) / ((d4 - d3) + (d5 - d6)); return Vector3(0, 1 - t, t)
	var s := va + vb + vc
	return Vector3(va, vb, vc) / s

func mix3(arr: PackedVector3Array, ix: PackedInt32Array, i: int, w: Vector3) -> Vector3:
	return arr[ix[i]] * w.x + arr[ix[i + 1]] * w.y + arr[ix[i + 2]] * w.z

# The blob's sweater, measured right.
func sweater(w) -> void:
	if w.data.species != "blob": return
	var mi: MeshInstance3D = w.find_child("Acc_sweater", true, false)
	if not mi or not mi.visible or mi.has_meta("right"): return
	var file := DIR + "/m/blob_right_sweater.res"
	if not FileAccess.file_exists(file):
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		doc.append_from_file(DIR + "/../tree/godot/models/blob.glb", st)
		var r := doc.generate_scene(st)
		var got: MeshInstance3D = r.find_child("Acc_sweater", true, false)
		got.mesh.set_meta("at", got.position); ResourceSaver.save(got.mesh, file); r.free()
	var m: ArrayMesh = ResourceLoader.load(file)
	var had := {}
	for i in mi.mesh.get_blend_shape_count(): had[mi.mesh.get_blend_shape_name(i)] = mi.get_blend_shape_value(i)
	mi.mesh = m; mi.position = m.get_meta("at"); mi.set_meta("right", true)
	for i in m.get_blend_shape_count(): mi.set_blend_shape_value(i, had.get(m.get_blend_shape_name(i), 0.0))

# Asleep a collar settles lower at the throat, clear of the chin: how far down a point slides.
const LOW := -0.065
const OVER := 0.22
const TOP := 0.045
func settle(p: Vector3, plane: Array) -> Vector3:
	var q := Vector3(p.x, -p.z - plane[0], p.y - plane[1]); var up := Vector3(0, plane[2], plane[3]).normalized()
	var t := q.dot(up); var r := q - up * t
	var a := absf(atan2(r.x, r.dot(Vector3(0, -up.z, up.y))))
	var by := maxf(0.0, t - (LOW - OVER)) * (TOP - LOW) / (OVER + TOP - LOW) * (1.0 - smoothstep(0.9, 2.4, a))
	return Vector3(0, up.z, -up.y) * -by

func swap(w) -> void:
	var sp: String = w.data.species
	sweater(w)
	var body: MeshInstance3D = w.find_child("Body", true, false)
	for mi: MeshInstance3D in w.find_children("Acc_*", "MeshInstance3D", true, false):
		if not mi.visible or not mi.mesh or mi.name in ["Acc_scarf", "Acc_bandana"] or mi.get_parent().name.begins_with("Leg"): continue
		var file := DIR + "/m/%s_%s.res" % [sp, mi.name]
		if BAKE:
			ResourceSaver.save(bake(body, mi, sp), file, ResourceSaver.FLAG_COMPRESS)
			continue
		var out: ArrayMesh = ResourceLoader.load(file)
		var n := MeshInstance3D.new(); n.name = "Draft"; n.mesh = out; n.material_override = mi.material_override
		mi.get_parent().add_child(n); n.transform = mi.transform; mi.visible = false

func _nearest(p: Vector3, near: Dictionary, stand: Array, ix: PackedInt32Array) -> Array:
	var c := Vector3i((p / CELL).floor()); var best := INF; var bi := 0; var bw := Vector3.ZERO
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for i: int in near.get(c + Vector3i(x, y, z), PackedInt32Array()):
					var s := on_tri(p, stand[0][ix[i]], stand[0][ix[i + 1]], stand[0][ix[i + 2]])
					var d := p.distance_squared_to(mix3(stand[0], ix, i, s))
					if d < best: best = d; bi = i; bw = s
	var f := mix3(stand[0], ix, bi, bw); var n := mix3(stand[1], ix, bi, bw).normalized(); var h := (p - f).dot(n)
	return [h, p - f - n * h]

# A padded collar bends along its middle, and stays round.
func tube(at, foot, foot2, move, n1, n2, high, press) -> PackedVector3Array:
	const N := 48
	var mid := Vector3.ZERO
	for p in at: mid += p / at.size()
	var up := Vector3.ZERO   # the way the ring faces
	for i in range(0, at.size()): up += (at[i] - mid).cross(at[(i + at.size() / 4) % at.size()] - mid) * 0.0
	up = Vector3(0, 0.95, 0.25).normalized()
	var ex := Vector3.RIGHT; var ey := up.cross(ex).normalized()
	var bin := PackedInt32Array(); var C := []; var F2 := []; var A := []; var B := []; var K := []; var many := []
	for i in N: C.append(Vector3.ZERO); F2.append(Vector3.ZERO); A.append(Vector3.ZERO); B.append(Vector3.ZERO); K.append(0.0); many.append(0)
	for i in at.size():
		var b := posmod(int(round(atan2((at[i] - mid).dot(ey), (at[i] - mid).dot(ex)) / TAU * N)), N)
		bin.append(b); C[b] += at[i]; F2[b] += foot[i] + move[i] + n2[i] * maxf(0.0, (foot2[i] - foot[i] - move[i]).dot(n2[i])); A[b] += n1[i]; B[b] += n2[i]; K[b] += press[i]; many[b] += 1
	var H := []
	for b in N:
		assert(many[b] > 0)
		C[b] /= many[b]; F2[b] /= many[b]; A[b] = A[b].normalized(); B[b] = B[b].normalized(); K[b] /= many[b]
	for go in 6:
		F2 = range(N).map(func(b): return F2[b] * 0.5 + (F2[b - 1] + F2[(b + 1) % N]) * 0.25)
		B = range(N).map(func(b): return (B[b] * 2.0 + B[b - 1] + B[(b + 1) % N]).normalized())
		K = range(N).map(func(b): return minf(K[b], K[b] * 0.5 + (K[b - 1] + K[(b + 1) % N]) * 0.25 + 0.02))
	var C2 := range(N).map(func(b): return F2[b] + B[b] * 0.044 * maxf(K[b], 0.35))
	for go in 3: C2 = range(N).map(func(b): return C2[b] * 0.5 + (C2[b - 1] + C2[(b + 1) % N]) * 0.25)
	var frame := func(P: Array, O: Array, b: int) -> Basis:
		var t: Vector3 = (P[(b + 1) % N] - P[b - 1]).normalized()
		var o: Vector3 = (O[b] - t * O[b].dot(t)).normalized()
		return Basis(t, o, t.cross(o))
	var done := PackedVector3Array()
	for i in at.size():
		var b := bin[i]
		var q: Vector3 = frame.call(C, A, b).inverse() * (at[i] - C[b])
		q.x = 0.0
		var thick := clampf(K[b], 0.55, 1.0)
		done.append(C2[b] + frame.call(C2, B, b) * (q * thick))
	return done

func bake(body: MeshInstance3D, mi: MeshInstance3D, sp: String) -> ArrayMesh:
	var to_body := body.global_transform.affine_inverse() * mi.global_transform
	var on := {}
	for k in body.mesh.get_blend_shape_count():
		on[String(body.mesh.get_blend_shape_name(k))] = body.get_blend_shape_value(k)
	var stand := shaped(body.mesh, {})
	var sleep := shaped(body.mesh, on)
	var ix: PackedInt32Array = stand[2]
	var skip := {}
	if OUT.has(sp):   # (no frill: too far out from the middle of the neck, and high)
		for i in range(0, ix.size(), 3):
			var m: Vector3 = (stand[0][ix[i]] + stand[0][ix[i + 1]] + stand[0][ix[i + 2]]) / 3.0
			var q: Vector3 = m + body.position
			var up := Vector3(0, 0.914, 0.406); var r: Vector3 = q - Vector3(0, 0.82, 0.10); var t := r.dot(up); r -= up * t
			if t > -0.02 and r.length() > OUT[sp]: skip[i] = true
	var key := sp
	if not cache.has(key): cache[key] = [grid(stand[0], ix, skip), grid(sleep[0], ix)]
	var near: Dictionary = cache[key][0]; var asleep: Dictionary = cache[key][1]
	var src := mi.mesh as ArrayMesh
	var arr := src.surface_get_arrays(0)
	var points := {}; var ids := PackedInt32Array(); var at := PackedVector3Array()
	for v: Vector3 in arr[0]:
		var k := Vector3i((v * 5000.0).round())
		if not points.has(k): points[k] = at.size(); at.append(to_body * v)
		ids.append(points[k])
	# Pin every point to the skin.
	var tri := PackedInt32Array(); var wt := PackedVector3Array(); var high := PackedFloat32Array(); var side := PackedVector3Array()
	var foot := PackedVector3Array(); var foot2 := PackedVector3Array(); var n1 := PackedVector3Array(); var n2 := PackedVector3Array()
	var Tune = load("res://scripts/tune.gd")
	var curl: Dictionary = Tune.CURL.duplicate(); curl.merge(Tune.SPECIES[sp].get("curl", {}), true)
	var slid := PackedVector3Array()
	for was in at:
		var p := was + (settle(was, curl.PLANE) if sp != "swim_dino" else Vector3.ZERO)
		slid.append(p)
		var c := Vector3i((p / CELL).floor()); var best := INF; var bi := 0; var bw := Vector3.ZERO
		for reach in [1, 3]:
			for x in range(-reach, reach + 1):
				for y in range(-reach, reach + 1):
					for z in range(-reach, reach + 1):
						for i: int in near.get(c + Vector3i(x, y, z), PackedInt32Array()):
							var s := on_tri(p, stand[0][ix[i]], stand[0][ix[i + 1]], stand[0][ix[i + 2]])
							var d := p.distance_squared_to(mix3(stand[0], ix, i, s))
							if d < best: best = d; bi = i; bw = s
			if best < INF: break
		tri.append(bi); wt.append(bw)
		foot.append(mix3(stand[0], ix, bi, bw)); foot2.append(mix3(sleep[0], ix, bi, bw))
		n1.append(mix3(stand[1], ix, bi, bw).normalized()); n2.append(mix3(sleep[1], ix, bi, bw).normalized())
		high.append((p - foot[-1]).dot(n1[-1]))
		side.append(p - foot[-1] - n1[-1] * high[-1])
	# Cloth follows softly: how far each spot moves, and which way is out, evened out over what's round it.
	var boxes := {}
	for i in at.size():
		var k := Vector3i((at[i] / SOFT).floor() ) 
		if not boxes.has(k): boxes[k] = PackedInt32Array()
		boxes[k].append(i)
	for i in at.size():
		if slid[i] == at[i]: continue
		var h := _nearest(at[i], near, stand, ix)
		high[i] = h[0]; side[i] = h[1]
	var move := PackedVector3Array(); var out := PackedVector3Array()
	for i in at.size():
		var k := Vector3i((at[i] / SOFT).floor()); var sum := Vector3.ZERO; var nn := Vector3.ZERO; var tot := 0.0
		for x in range(-2, 3):
			for y in range(-2, 3):
				for z in range(-2, 3):
					for j: int in boxes.get(k + Vector3i(x, y, z), PackedInt32Array()):
						var g := exp(-at[i].distance_squared_to(at[j]) / (SOFT * SOFT * 0.8))
						sum += (foot2[j] - foot[j]) * g; nn += n2[j] * g; tot += g
		move.append(sum / tot); out.append(nn.normalized())
	var room := PackedFloat32Array()
	for i in at.size():
		var from := foot2[i] + n2[i] * 0.004; var best := REACH; var hit_any := false; var seen := {}
		for step in 8:
			for t: int in asleep.get(Vector3i(((from + n2[i] * REACH * step / 7.0) / CELL).floor()), PackedInt32Array()):
				if seen.has(t): continue
				seen[t] = true
				var h = Geometry3D.ray_intersects_triangle(from, n2[i], sleep[0][ix[t]], sleep[0][ix[t + 1]], sleep[0][ix[t + 2]])
				if h != null and from.distance_to(h) < best: best = from.distance_to(h); hit_any = true
		room.append(best * 0.6 if hit_any else 1.0)
	# Pressed flat bit by bit, not all at once.
	var nbr := []; var press := PackedFloat32Array()
	for i in at.size():
		press.append(clampf(room[i] / maxf(high[i], 0.001), 0.0, 1.0) if high[i] > 0.0 else 1.0)
		var k := Vector3i((at[i] / SOFT).floor()); var l := PackedInt32Array()
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for j: int in boxes.get(k + Vector3i(x, y, z), PackedInt32Array()):
						if at[i].distance_squared_to(at[j]) < SOFT * SOFT * 0.8: l.append(j)
		nbr.append(l)
	for go in 5:
		var next := press.duplicate()
		for i in at.size():
			var sum := 0.0
			for j: int in nbr[i]: sum += press[j]
			next[i] = minf(press[i], sum / nbr[i].size() + 0.05)
		press = next
	for go in 2:
		var next := press.duplicate()
		for i in at.size():
			var sum := 0.0
			for j: int in nbr[i]: sum += press[j]
			next[i] = sum / nbr[i].size()
		press = next
	var done := PackedVector3Array()
	for i in at.size():
		var p := foot[i] + move[i]
		var up := (high[i] * press[i] if high[i] > 0.0 else high[i]) + maxf(0.0, (foot2[i] - p).dot(out[i]))
		done.append(p + out[i] * up + side[i] * press[i])
	# …and the model.
	if String(mi.name).ends_with("vest__neck"):
		done = tube(at, foot, foot2, move, n1, out, high, press)
	var back := to_body.affine_inverse()
	var pos := PackedVector3Array(); var nor := PackedVector3Array(); var sums := {}
	for i in ids: pos.append(back * done[i])
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var fn := PackedVector3Array(); fn.resize(at.size())
	for i in range(0, idx.size(), 3):
		var n := (pos[idx[i + 2]] - pos[idx[i]]).cross(pos[idx[i + 1]] - pos[idx[i]])
		for k in 3: fn[ids[idx[i + k]]] += n
	for i in ids: nor.append(fn[i].normalized())
	var a := []; a.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]: a[k] = arr[k]
	a[0] = pos; a[1] = nor
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	print(mi.name, " ", sp, " ", at.size(), " points; ", mi.mesh.get_surface_count(), " surfaces")
	return m
