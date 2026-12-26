extends SceneTree
# Grown blob drafts: rows = shapes (now, A, B, C, D), columns = views. JOB: stand|poses|wear
var OUT := "user://"
var J := OS.get_environment("JOB"); var KINDS := Array(OS.get_environment("KINDS").split(","))
var f := 0; var k := 0; var who; var cam; var shots := []; var sheet: Image; var w := 420; var h := 340; var made := {}; var orig
func ss(a: float, b: float, x: float) -> float: var t := clampf((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t)
func ramp(a: float, b: float, x: float) -> float:   # straight in the middle, eased at both ends
	var t := clampf((x - a) / (b - a), 0.0, 1.0); return lerpf(t, t * t * (3.0 - 2.0 * t), 0.6)
func warp(p: Vector3, K: String) -> Vector3:
	var q := p
	var head := ss(0.68, 0.92, p.y)                                             # (the head only moves, never stretches)
	var L: float = {"A": 0.30, "B": 0.10, "C": 0.12, "D": 0.24, "G": 0.25}.get(K, 0.0)
	q.z -= L * ramp(0.12, -0.26, p.z) * (1.0 - head); q.z += L * 0.5
	var leg: float = {"A": 0.02, "B": 0.10, "C": 0.0, "D": 0.07, "G": 0.045}.get(K, 0.0)
	var neck: float = {"A": 0.0, "B": 0.11, "C": 0.03, "D": 0.08, "G": 0.085}.get(K, 0.0)
	q.y += leg * ss(0.05, 0.28, p.y) + neck * ss(0.60, 0.88, p.y) * (ss(-0.12, 0.12, p.z) if p.y < 0.8 else 1.0)
	if K == "G":
		q.x *= 1.0 + 0.10 * (1.0 - ss(0.60, 0.84, p.y))                         # sturdier
		var c0 := Vector3(0, 0.90 + leg + neck, 0.36 + L * 0.5)                  # its head a touch smaller
		q = q.lerp(c0 + (q - c0) * 0.93, ss(0.78, 0.92, p.y))
	if K == "C":
		var b := exp(-pow((p.z + 0.14) / 0.36, 2.0)) * (1.0 - ss(0.72, 0.95, p.y))
		q.x *= 1.0 + 0.40 * b
		if p.y > 0.45: q.y += (p.y - 0.45) * 0.55 * b
	return q
const GS := [[0.0, 0.8, -0.24, 0.062], [0.125, 0.7, -0.13, 0.050], [-0.125, 0.7, -0.13, 0.050], [0.15, 0.7, -0.33, 0.044], [-0.15, 0.7, -0.33, 0.044], [0.04, 0.7, -0.43, 0.034], [0.235, 0.7, -0.235, 0.030], [-0.235, 0.7, -0.235, 0.030]]
const AX := Vector3(0, 0.6, -0.8)
func spine(t: float) -> Vector3: return AX * 0.514 * 1.34 * t + Vector3(0, 0.80, 0.60) * (-0.085 * sin(PI * clampf(t, 0.0, 1.0)))
func tail(p: Vector3) -> Vector3:
	var t := p.dot(AX) / 0.514; var side := p - AX * p.dot(AX)
	return (spine(t) if t > 0.0 else AX * p.dot(AX)) + side * (1.0 + 0.16 * ss(0.0, 0.5, t))
func bead(parent: Node, nm: String, at: Vector3, r: Vector3, c: Color) -> void:
	var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 16; sm.rings = 8
	var ar := sm.get_mesh_arrays(); var col := PackedColorArray(); col.resize(ar[0].size()); col.fill(c); ar[Mesh.ARRAY_COLOR] = col; ar[Mesh.ARRAY_TANGENT] = null
	for i in ar[0].size(): ar[1][i] = (ar[1][i] / r).normalized(); ar[0][i] *= r
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var b := MeshInstance3D.new(); b.name = nm; b.mesh = m; b.position = at; parent.add_child(b); b.owner = parent.owner if parent.owner else parent
func build(K: String) -> PackedScene:
	if made.has(K): return made[K]
	var top: Node3D = orig.instantiate()
	if K != "0":
		var all: Array = top.find_children("*", "MeshInstance3D", true, false); var xf := {}; var done := {}
		for mi in all:
			var t := Transform3D.IDENTITY; var n: Node = mi
			while n != top: t = n.transform * t; n = n.get_parent()
			xf[mi] = t
		for mi in all:
			var n := String(mi.name); var t: Transform3D = xf[mi]; var whole: bool = n == "Body" or n.begins_with("Acc") and mi.get_parent() == top.find_child("Body", true, false).get_parent(); var leg := n.begins_with("Leg")
			if not whole:
				if n in ["TailBall", "TailHeart"]: continue
				if mi.get_parent() != top and xf.has(mi.get_parent()): continue
				mi.position += warp(t.origin, K) - t.origin
				if not leg and not (K == "G" and n == "Tail"): continue
			var key := mi.mesh as ArrayMesh
			var out := ArrayMesh.new(); out.blend_shape_mode = key.blend_shape_mode
			for i in key.get_blend_shape_count(): out.add_blend_shape(key.get_blend_shape_name(i))
			var up := warp(t.origin, K) - t.origin
			var fat := 1.13 if K == "G" else 1.0
			var hard := ""
			for q in ["party_hat", "winter_hat", "earmuffs", "round_glasses", "goggles", "sunglasses", "shades", "headphones", "antennae"]: if q in n: hard = "head"
			if "shell" in n: hard = "back"
			var mid: Vector3 = t * key.get_aabb().get_center()
			var put := func(p: Vector3) -> Vector3:   # hats, glasses and the shell keep their own shape
				if hard == "head": return warp(Vector3(0, 1.0, 0.36), K) + (p - Vector3(0, 1.0, 0.36)) * (0.93 if K == "G" else 1.0)
				if hard == "back": var at := Vector3(0, 0.70, mid.z); return p + warp(at, K) - at
				return warp(p, K)
			var F := func(p: Vector3) -> Vector3: return (t.affine_inverse() * put.call(t * p)) if whole else (tail(p) if n == "Tail" else Vector3(p.x * fat, p.y - up.y * (1.0 - ss(-0.24, -0.05, p.y)), p.z * fat))
			var N := func(p: Vector3, nn: Vector3) -> Vector3:
				var e := 0.004; var c: Vector3 = F.call(p)
				var a: Vector3 = F.call(p + Vector3(e, 0, 0)) - c; var b: Vector3 = F.call(p + Vector3(0, e, 0)) - c; var d: Vector3 = F.call(p + Vector3(0, 0, e)) - c
				return (b.cross(d) * nn.x + d.cross(a) * nn.y + a.cross(b) * nn.z).normalized()
			for si in key.get_surface_count():
				var ar := key.surface_get_arrays(si); var bl := key.surface_get_blend_shape_arrays(si); var rel := key.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
				var V: PackedVector3Array = ar[0]; var NN: PackedVector3Array = ar[1]; var v2 := V.duplicate(); var n2 := NN.duplicate()
				for i in V.size(): v2[i] = F.call(V[i]); n2[i] = N.call(V[i], NN[i])
				var bl2 := []
				for bb in bl:
					var bv: PackedVector3Array = bb[0]; var bn: PackedVector3Array = bb[1]
					for i in V.size():
						var ap: Vector3 = V[i] + bv[i] if rel else bv[i]; var an: Vector3 = NN[i] + bn[i] if rel else bn[i]
						if (ap - V[i]).length() < 1e-5: bv[i] = Vector3.ZERO if rel else v2[i]; bn[i] = Vector3.ZERO if rel else n2[i]; continue
						var rp: Vector3 = F.call(ap); var rn: Vector3 = N.call(ap, an); bv[i] = rp - v2[i] if rel else rp; bn[i] = rn - n2[i] if rel else rn
					var one := []; one.resize(3); one[0] = bv; one[1] = bn; bl2.append(one)
				ar[0] = v2; ar[1] = n2; ar[Mesh.ARRAY_TANGENT] = null
				if K in ["D", "G"] and n == "Body":   # a trail of freckles down its back
					var C: PackedColorArray = ar[Mesh.ARRAY_COLOR]
					for i in V.size():
						if v2[i].y > 0.90 or v2[i].y < 0.60 or n2[i].y < 0.1: continue
						for q in GS if K == "G" else [[0.0, 0.80, 0.02, 0.045], [0.12, 0.74, -0.10, 0.040], [-0.12, 0.74, -0.04, 0.036], [0.02, 0.74, -0.22, 0.050], [-0.15, 0.71, -0.24, 0.044], [0.19, 0.68, -0.26, 0.034], [0.09, 0.74, -0.38, 0.040], [-0.06, 0.74, -0.40, 0.034], [0.21, 0.66, -0.02, 0.028], [-0.21, 0.67, -0.14, 0.026]]:
							var dd := Vector2(v2[i].x - q[0], v2[i].z - q[2]).length()
							C[i].g = maxf(C[i].g, 1.0 - ss(q[3] * 0.85, q[3] * 1.35, dd))
					ar[Mesh.ARRAY_COLOR] = C
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, bl2); out.surface_set_material(si, key.surface_get_material(si))
			mi.mesh = out
			if K == "G" and leg and n.length() == 5:   # toes
				for a in [-0.62, 0.0, 0.62]:
					bead(mi, "Toe%d" % int(a * 10 + 10), Vector3(sin(a) * 0.118 * fat, -t.origin.y - up.y + 0.050, cos(a) * 0.134 * fat), Vector3(0.036, 0.040, 0.030), Color(1, 0, 0))
			if K == "G" and n == "Tail":
				for q in ["TailBall", "TailHeart"]:
					var b: MeshInstance3D = mi.find_child(q, false, false); b.position = tail(b.position) ; b.scale *= 1.22
				var i := 0
				for q in [[0.30, 0.046], [0.55, 0.054], [0.78, 0.060]]:   # nubs along its top
					var r: float = lerpf(0.150, 0.050, q[0]) * 1.12
					bead(mi, "TailNub%d" % i, spine(q[0]) + Vector3(0, 0.80, 0.60) * r, Vector3.ONE * q[1], Color(0, 0, 1)); i += 1
	var pk := PackedScene.new(); pk.pack(top); made[K] = pk; return pk
func _initialize():
	for K in KINDS:
		if J == "stand":
			for y in [1.57, 0.6, 2.6, 0.0]: shots.append([K, y, "stand", "", 60])
		elif J == "poses":
			for m in ["run", "swim", "fly", "nap"]: shots.append([K, 1.2, m, "", 60])
		elif J == "sheet":
			shots.append([K, 1.57, "stand", "", 60]); shots.append([K, 2.25, "stand", "above", 60]); shots.append([K, 1.0, "stand", "sweater:red", 60]); shots.append([K, 1.2, "nap", "", 60])
		elif J == "hero":
			w = 840; h = 680
			shots = [["0", 1.25, "stand", "baby", 60], ["G", 1.25, "stand", "", 60], ["G", 0.55, "stand", "", 60], ["G", 2.35, "stand", "above", 60]]
		elif J == "strip":
			for a in [["#e58fb0", "#fff3c4"], ["#f0c257", ""], ["#7a93d8", "#f6d2e4"], ["#6b4a3a", ""]]: shots.append([K, 1.0, "stand", "", 60, a])
			for a in ["run", "fly", "nap"]: shots.append([K, 1.2, a, "", 60])
			shots.append([K, 1.0, "stand", "overalls:blue", 60])
		elif J == "wear2":
			for a in ["overalls:blue", "snail_shell:brown", "raincoat:yellow", "hero_cape:red", "scarf:red", "tutu:pink", "party_hat:red", "round_glasses:yellow", "earmuffs:blue", "puffer_vest:blue", "swim_ring:red", "bandana:purple"]: shots.append([K, 1.0, "stand", a, 60])
		elif J == "wear":
			for a in ["sweater:red", "overalls:blue", "snail_shell:brown", "raincoat:yellow"]: shots.append([K, 1.0, "stand", a, 60])
	call_deferred("_build")
func _build():
	orig = load("res://models/blob.glb"); root.set_meta("keep", orig)
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = 1; e.background_color = Color("#efe9f7"); e.ambient_light_source = 2; e.ambient_light_color = Color("#fff4ea"); e.ambient_light_energy = 0.42; env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -32, 0); sun.light_energy = 0.82; world.add_child(sun)
	cam = Camera3D.new(); cam.fov = 18.0; world.add_child(cam); cam.make_current()
	sheet = Image.create(w * 4, h * ceili(shots.size() / 4.0), false, Image.FORMAT_RGB8); _next()
func _next():
	if who: who.queue_free()
	var s: Array = shots[k]; var T = load("res://scripts/tune.gd"); var pk := build(s[0]); pk.take_over_path("res://models/blob.glb")
	var d = load("res://scripts/dino_data.gd").new(); d.species = "blob"; d.color = "#7fb7a6"; d.accessories = {}
	for q in ["run", "swim", "power", "stamina"]: d.stats[q] = 100
	d.stats.fly = 40
	if s.size() > 5: d.color = s[5][0]; d.tummy = s[5][1]
	if ":" in s[3]: d.accessories[T.ACCESSORIES[s[3].split(":")[0]].slot] = s[3]
	who = load("res://scripts/racer.gd").new(); root.add_child(who); who.setup(d); who.mode = s[2]; who.rotation.y = s[1]; who._next_blink = 99.0
	if s[3] == "baby": who.scale = Vector3.ONE * 0.6
	cam.look_at_from_position(Vector3(0, 5.2, 6.6) if s[3] == "above" else Vector3(0, 1.9, 8.2), Vector3(0, 0.82, 0)); f = 0
func _process(_d):
	if who == null: return false
	f += 1
	if f >= shots[k][4]:
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(w, h, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(k % 4 * w, k / 4 * h)); k += 1
		if k >= shots.size(): sheet.save_png(OUT + J + ".png"); quit(); return true
		_next()
	return false
