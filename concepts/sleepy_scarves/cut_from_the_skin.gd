extends RefCounted
# Cuts a scarf / bandana out of the sleeping skin: every bit of skin inside the pattern (laid
# out on the awake dino, round its neck) is lifted off it a little, thicker away from the edges.
const FINE := 0.014
var pl; var K
var P := {}
var V := []       # welded: [awake, asleep, normal, mask]
var I := PackedInt32Array()
var at := {}
func rd(t): return clampf(t, 0.0, 1.0)
# awake point (Godot model space) -> [round the neck (rad, 0 = throat), up the neck (m), how far out]
func where(p: Vector3) -> Vector3:
	var b := Vector3(p.x, -p.z, p.y)      # Blender axes
	var q := b - Vector3(0, pl[0], pl[1])
	var ax := Vector3(0, pl[2], pl[3]).normalized()
	var t := q.dot(ax)
	var r := q - ax * t
	var fr := Vector3(0, -ax.z, ax.y)     # toward the throat
	return Vector3(atan2(r.x, r.dot(fr)), t, r.length())
func mask(p: Vector3) -> float:           # > 0 inside the cloth, metres from its edge
	var w := where(p)
	var a: float = wrapf(w.x - P.slide, -PI, PI)
	var mid: float = P.at - P.dip * (0.5 + 0.5 * cos(a))
	var v: float = mid - w.y              # down from the middle of the band
	var u: float = a * P.r
	var f: float = P.hw - absf(v)
	if P.kind == "bandana":
		f = maxf(f, minf(v + P.hw, (P.long - v) * 0.62 - absf(u) * 0.75) if absf(a) < 1.6 else -1.0)
	else:
		f = maxf(f, minf(minf(v + P.hw, P.long - v), P.hw * 1.05 - absf(u)) if absf(a) < 1.6 else -1.0)
	if w.z > P.out: f = minf(f, P.out - w.z)
	return f
func swap(dino, item: String) -> void:
	var kind: String = item.get_slice(":", 0)
	pl = dino._curl_cfg.PLANE
	P = {"kind": kind, "slide": K_SLIDE, "at": -0.05, "dip": 0.03, "hw": 0.045 if kind == "bandana" else 0.065, "long": 0.27 if kind == "bandana" else 0.34, "r": 0.3, "out": 0.62, "calm": 6, "thick": 0.028 if kind == "bandana" else 0.05}
	P.merge(TWEAK.get(dino.data.species, {}), true)
	var body: MeshInstance3D = dino._body_mesh
	var mesh: ArrayMesh = body.mesh
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var base: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var pos := base.duplicate(); var nor := bn.duplicate()
		var sh := mesh.surface_get_blend_shape_arrays(s)
		for b in sh.size():
			var k := body.get_blend_shape_value(b)
			if absf(k) < 0.001: continue
			var sv: PackedVector3Array = sh[b][Mesh.ARRAY_VERTEX]; var sn: PackedVector3Array = sh[b][Mesh.ARRAY_NORMAL]
			for i in base.size():
				if mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					pos[i] += (sv[i] - base[i]) * k; nor[i] += (sn[i] - bn[i]) * k
				else:
					pos[i] += sv[i] * k; nor[i] += sn[i] * k
		for i in range(0, ix.size(), 3):
			var a := [base[ix[i]], base[ix[i+1]], base[ix[i+2]]]
			if maxf(maxf(mask(a[0]), mask(a[1])), mask(a[2])) < -0.08: continue
			var q := [pos[ix[i]], pos[ix[i+1]], pos[ix[i+2]]]
			var m := [nor[ix[i]].normalized(), nor[ix[i+1]].normalized(), nor[ix[i+2]].normalized()]
			tris += _split(st, a, q, m, 0)
	if tris == 0: print("nothing cut ", dino.data.species); return
	_smooth()
	for i in I:
		st.set_color(V[i][4]); st.set_smooth_group(0); st.add_vertex(V[i][1])
	st.index(); st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	for g in dino._gear:
		if g.visible and String(g.name) == "Acc_" + kind:
			g.visible = false
			mi.material_override = load("res://scripts/gear.gd").material(false).duplicate()
			var old: ShaderMaterial = g.material_override
			for nm in ["main_color", "trim_color", "part_color", "part_glass", "pattern", "glow", "pulse"]:
				mi.material_override.set_shader_parameter(nm, old.get_shader_parameter(nm))
			var line = load("res://scripts/look.gd").outline(2.6).duplicate()
			line.set_shader_parameter("depth_push", 0.3)
			mi.material_override.next_pass = line
	body.get_parent().add_child(mi); mi.transform = body.transform
	print(dino.data.species, " ", kind, " ", mi.mesh.get_surface_count(), " tris ", tris)
func _split(st: SurfaceTool, a: Array, q: Array, m: Array, deep: int) -> int:
	var e := [q[0].distance_to(q[1]), q[1].distance_to(q[2]), q[2].distance_to(q[0])]
	var big: int = 0 if e[0] >= e[1] and e[0] >= e[2] else (1 if e[1] >= e[2] else 2)
	if e[big] > FINE and deep < 9:
		var i := big; var j := (big + 1) % 3; var k := (big + 2) % 3
		var ma: Vector3 = (a[i] + a[j]) * 0.5; var mq: Vector3 = (q[i] + q[j]) * 0.5; var mm: Vector3 = (m[i] + m[j]).normalized()
		return _split(st, [a[i], ma, a[k]], [q[i], mq, q[k]], [m[i], mm, m[k]], deep + 1) + _split(st, [ma, a[j], a[k]], [mq, q[j], q[k]], [mm, m[j], m[k]], deep + 1)
	# clip to the pattern's edge, so it's a clean line
	var poly := []
	for i in 3:
		var j := (i + 1) % 3
		var fi := mask(a[i]); var fj := mask(a[j])
		if fi >= 0.0: poly.append([a[i], q[i], m[i], fi])
		if (fi >= 0.0) != (fj >= 0.0):
			var k := fi / (fi - fj)
			poly.append([a[i].lerp(a[j], k), q[i].lerp(q[j], k), m[i].lerp(m[j], k).normalized(), 0.0])
	if poly.size() < 3: return 0
	var id := []
	for c in poly:
		var key: Vector3i = Vector3i(c[0] * 2000.0)
		if not at.has(key):
			at[key] = V.size(); V.append(c)
		id.append(at[key])
	for k in range(1, id.size() - 1):
		if id[0] != id[k] and id[k] != id[k + 1] and id[0] != id[k + 1]:
			I.append_array([id[0], id[k], id[k + 1]])
	return poly.size() - 2
func _smooth() -> void:
	var near := []
	near.resize(V.size())
	for i in V.size(): near[i] = {}
	var uses := {}
	for k in range(0, I.size(), 3):
		for e in 3:
			var x := I[k + e]; var y := I[k + (e + 1) % 3]
			near[x][y] = true; near[y][x] = true
	var pos := PackedVector3Array(); var nor := PackedVector3Array()
	for v in V: pos.append(v[1]); nor.append(v[2])
	for go in P.calm:      # cloth doesn't crease as sharply as squashed skin does
		var np := pos.duplicate(); var nn := nor.duplicate()
		for i in V.size():
			if near[i].is_empty(): continue
			var s := Vector3.ZERO; var sn := Vector3.ZERO
			for j in near[i]:
				s += pos[j]; sn += nor[j]
			np[i] = pos[i].lerp(s / near[i].size(), 0.6); nn[i] = (nor[i] + sn).normalized()
		pos = np; nor = nn
	for i in V.size():
		var f: float = V[i][3]
		var up: float = 0.012 + P.thick * sqrt(rd(f / 0.03))
		# (never under the skin it was cut from)
		up += maxf(0.0, (V[i][1] - pos[i]).dot(nor[i]))
		if f <= 0.0005: up = -0.02
		var w := where(V[i][0]); var ang: float = wrapf(w.x - P.slide, -PI, PI)
		var trim := 0.0
		if P.kind == "scarf":
			var v: float = P.at - P.dip * (0.5 + 0.5 * cos(ang)) - w.y
			var ph := fposmod((v if v > P.hw and absf(ang) < 1.6 else ang * P.r) / 0.24 + 0.25, 1.0)
			trim = clampf(0.5 + (0.25 - absf(ph - 0.25 if ph < 0.75 else ph - 1.25)) * 0.24 / 0.014, 0.0, 1.0)
			up += 0.03 * exp(-(pow(ang * P.r, 2) + pow(v, 2)) / 0.004)
		else:
			trim = clampf(0.5 + (0.012 - f) / 0.01, 0.0, 1.0)
		V[i][1] = pos[i] + nor[i] * up
		V[i].append(Color(trim, 0, 0, 1))
const K_SLIDE := 0.0
const TWEAK := {"triceratops": {"out": 0.42}, "swim_dino": {"at": 0.12, "dip": 0.0}, "run_dino": {"at": -0.03}}
