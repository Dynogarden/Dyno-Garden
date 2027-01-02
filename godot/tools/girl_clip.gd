extends RefCounted
## How deep a dino goes into sheepy girl while she carries it: every kind of dino, through holding, rocking, back again, the twirl
## and eating. Prints the deepest point (cm in her own size) for each part of her, per pose. With --fixed-fps 30:
##     godot --path . --fixed-fps 30 -- --shot=x.png --wait=9999 --girl=clip [--kinds=blob,flyno/fly] [--every=6]

const PARTS := {
	"head": ["Head", "Horns", "Ears"], "hair": ["Hair"], "body": ["Torso", "Sweater", "Skirt", "Collar", "Neck", "Bow", "Legs"],
	"arms": ["Sleeve", "Hand"],
}
const KINDS := ["baby", "blob", "triceratops", "flyno", "run_dino", "swim_dino", "blob/swim", "blob/fly", "blob/run", "blob/power",
	"triceratops/swim", "triceratops/fly", "triceratops/run", "triceratops/power", "flyno/swim", "flyno/fly", "flyno/run", "flyno/power",
	"run_dino/swim", "run_dino/fly", "run_dino/run", "run_dino/power", "swim_dino/swim", "swim_dino/fly", "swim_dino/run", "swim_dino/power"]
const DIRS := [Vector3(1, 0.03, 0.02), Vector3(-1, 0.02, 0.05), Vector3(0.04, 1, 0.03), Vector3(0.02, -1, 0.05), Vector3(0.03, 0.05, 1), Vector3(0.05, 0.02, -1)]

var girl: Node3D
var her := {}                 # part -> [MeshInstance3D]
var worst := {}
var solid := {}


static func make(d: Dino, kind: String) -> void:
	var q := kind.split("/")
	var baby := q[0] == "baby"
	d.data.species = "blob" if baby else q[0]
	d.data.baby = baby
	d.data.age_min = 0.0 if baby else 3.0 * Game.year_min
	d.data.birthdays = 9
	d.data.align.clear()
	if q.size() > 1:
		d.data.align[q[1]] = 1.0
	d._build_model()
	d.apply_size()


func run(g: Node3D, shot: Dictionary) -> void:
	girl = g
	for mi: MeshInstance3D in Look.meshes(g._m):
		for p in PARTS:
			if PARTS[p].any(func(n): return String(mi.name).begins_with(n)):
				her[p] = her.get(p, []) + [mi]
	print("HER ", Look.meshes(g._m).map(func(m): return String(m.name)))
	var d: Dino = g.garden.dinos[0]
	for o: Dino in g.garden.dinos.duplicate():
		if o != d:
			o.position = g.garden.clamp_to_lawn(Vector3(-20, 0, 8))
	var every := int(shot.get("every", 6))
	for kind: String in (Array(String(shot.kinds).split(",")) if shot.has("kinds") else KINDS):
		var t0 := Time.get_ticks_msec()
		make(d, kind)
		d.position = g.garden.clamp_to_lawn(g.position + Vector3(0.9, 0, 0))
		worst.clear()
		g._job += 1
		g.state = "free"
		g.snoozing = false
		g._take_up(d)
		if shot.has("where"):   # where its mouth is in her arms, and her hands when she reaches (in her own units)
			await watch(d, "hold", 60, 999)
			var to: Transform3D = (g._m.global_transform * g._upper()).affine_inverse()
			print("WHERE ", kind, " mouth ", to * d.mouth_point(), " nose ", to.basis * d._model.global_transform.basis.z.normalized(), " standing ", d._mouth(), " h ", d.height())
			if kind == "blob":
				for n in ["ArmL", "ArmR"]:
					print("WHERE ", n, " pivot ", g._home[n], " parent ", g._parts[n].get_parent().name)
				for mi: MeshInstance3D in her.arms:
					for r in [0.0, 0.5, 1.0]:
						for q in g._keys["reach" + String(mi.name).right(1)]:
							q[0].set_blend_shape_value(q[1], r)
						for q in g._keys["under" + String(mi.name).right(1)]:
							q[0].set_blend_shape_value(q[1], 0.0)
						var box := AABB(shaped(mi, 200)[0], Vector3.ZERO)
						for v in shaped(mi, 200):
							box = box.expand(v)
						print("WHERE ", mi.name, " reach ", r, " ", mi.transform.origin, " ", box.get_center(), " size ", box.size)
			g._let_go()
			await g.get_tree().process_frame
			continue
		if shot.has("fit"):
			await fit(d, kind)
			g._let_go()
			await g.get_tree().process_frame
			continue
		if shot.has("search"):
			await search(d, kind)
			g._let_go()
			await g.get_tree().process_frame
			continue
		await watch(d, "pick up", 18, every)
		await watch(d, "hold", 105, every)
		g._rock()
		await watch(d, "to rock", 18, every)
		await watch(d, "rock", 45, every)
		g._rocked = g.SLEEPY_AFTER
		await watch(d, "nod off", 45, every)
		g.snoozing = false
		d.lulled = false
		g._rock()
		await watch(d, "to hold", 18, every)
		await watch(d, "hold", 15, every)
		g._twirl()
		await watch(d, "twirl", 80, every)
		Game.add_fruit("apple")
		d.data.fullness = 30.0
		d.feed("apple", true)
		await watch(d, "eat", 75, every)
		g._let_go()
		await g.get_tree().process_frame
		var line := "CLIP %-18s" % kind
		for pose in worst:
			line += " | %s" % pose
			for p in worst[pose]:
				line += " %s %.1f" % [p, worst[pose][p] * 100.0]
		print(line)
		print("  took %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	g.get_tree().quit()


## --fit: how far out each kind has to be for her SPOTS, held and rocked (for FIT in girl.gd).
func fit(d: Dino, kind: String) -> void:
	var out := []
	for what in ["hold", "rock", "sleep"]:
		if what != "hold":
			girl.snoozing = what == "sleep"
			if what == "sleep":
				girl._lull(d)
			else:
				girl._rock()
		await watch(d, what, 50, 999)
		for i in 20:
			await girl.get_tree().process_frame
			if what == "hold":
				girl._t = 5.0   # (a cuddle: her head's furthest down)
		var local := PackedVector3Array()
		for mi: MeshInstance3D in d._skin:
			if mi.is_visible_in_tree():
				local.append_array((d.global_transform.affine_inverse() * mi.global_transform) * shaped(mi, 110))
		var back: Transform3D = girl._m.global_transform * girl._upper()
		var s: float = girl._arm_scale(d)
		var spot: Array = girl.SPOTS["hold" if what == "hold" else "rock"]
		var z := 0.18
		while z < 0.37:
			var t := back * Transform3D(Basis.from_euler(spot[1] * (PI / 180.0)), Vector3(spot[0].x, spot[0].y, z))
			var deep := depths(Transform3D(t.basis.orthonormalized().scaled(Vector3.ONE * s), t.origin) * local)
			if deep.head < 0.006 and deep.hair < 0.01 and deep.body < 0.085:
				break
			z += 0.01
		out.append("%.2f" % z)
	girl.snoozing = false
	print("FIT %s %s" % [kind, " ".join(out)])


## --search: for each way of turning it, how far out it has to be for its head and hers to be clear of each other
## (and the rest no deeper than it is while rocked).
func search(d: Dino, kind: String) -> void:
	await watch(d, "pick up", 60, 999)
	girl._t = 5.0   # (a cuddle: her head's furthest down)
	for i in 20:
		await girl.get_tree().process_frame
		girl._t = 5.0
	var into: Transform3D = (girl._m.global_transform * girl._upper()).affine_inverse()
	var s: float = girl._arm_scale(d)
	var local := PackedVector3Array()
	for mi: MeshInstance3D in d._skin:
		if mi.is_visible_in_tree():
			local.append_array((d.global_transform.affine_inverse() * mi.global_transform) * shaped(mi, 60))
	var back: Transform3D = girl._m.global_transform * girl._upper()
	for pitch in [-45, -35, -25, -15]:
		for yaw in [45, 55, 65, 75]:
			for y in [0.60, 0.56]:
				var best := ""
				for z in [0.19, 0.22, 0.25, 0.28, 0.31]:
					var t := back * Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)), Vector3(-0.015, y, z))
					var w := Transform3D(t.basis.orthonormalized().scaled(Vector3.ONE * s), t.origin)
					var deep := depths(w * local)
					if deep.head < 0.012 and deep.hair < 0.015 and deep.body < 0.085:
						best = "%.2f h%.0f/%.0f/%.0f/%.0f" % [z, deep.head * 100, deep.hair * 100, deep.body * 100, deep.arms * 100]
						break
				if best != "":
					print("FIND %s p%d y%d h%.2f: %s" % [kind, pitch, yaw, y, best])


func watch(d: Dino, pose: String, frames: int, every: int) -> void:
	for i in frames:
		await girl.get_tree().process_frame
		if i % every == 0 and girl.held == d:
			measure(d, pose)


func measure(d: Dino, pose: String) -> void:
	var pts := PackedVector3Array()
	for mi: MeshInstance3D in d._skin:
		if mi.is_visible_in_tree():
			pts.append_array(mi.global_transform * shaped(mi, 170))
	var w: Dictionary = worst.get_or_add(pose, {})
	var deep := depths(pts)
	for p in deep:
		w[p] = maxf(w.get(p, 0.0), deep[p])


func depths(pts: PackedVector3Array) -> Dictionary:
	var around := AABB(pts[0], Vector3.ZERO)
	for q in pts:
		around = around.expand(q)
	var out := {}
	for p in her:
		var deep := 0.0
		for mi: MeshInstance3D in her[p]:
			if not mi.is_visible_in_tree() or not (mi.global_transform * mi.get_aabb()).intersects(around):
				continue
			var t: TriangleMesh = solid.get(mi)
			if t == null:
				t = TriangleMesh.new()
				t.create_from_faces(shaped(mi, 0))
				if p != "arms":   # (her hair hardly moves while she stands)
					solid[mi] = t
			var box := mi.get_aabb()
			var back := mi.global_transform.affine_inverse()
			for q in pts:
				var at := back * q
				if box.has_point(at):
					deep = maxf(deep, depth(t, at))
		out[p] = deep
	return out


## A mesh's points as its shape keys have them now: about `some` of them, or (0) every triangle's corners.
## (Godot's own way of baking them takes seconds.)
var _read := {}

func shaped(mi: MeshInstance3D, some: int) -> PackedVector3Array:
	var key := [mi.mesh, some]
	if not _read.has(key):
		var base := PackedVector3Array()
		var keys: Array[PackedVector3Array] = []
		for n in mi.mesh.get_blend_shape_count():
			keys.append(PackedVector3Array())
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var pick := PackedInt32Array()
			if some == 0:
				pick = a[Mesh.ARRAY_INDEX]
			else:
				for i in range(0, v.size(), maxi(1, v.size() / some)):
					pick.append(i)
			for i in pick:
				base.append(v[i])
			if keys.size() > 0:
				var b: Array = mi.mesh.surface_get_blend_shape_arrays(s)
				for n in keys.size():
					var kv: PackedVector3Array = b[n][Mesh.ARRAY_VERTEX]
					for i in pick:
						keys[n].append(kv[i] - (v[i] if mi.mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else Vector3.ZERO))
		_read[key] = [base, keys]
	var out: PackedVector3Array = _read[key][0].duplicate()
	for n in _read[key][1].size():
		var k := mi.get_blend_shape_value(n)
		if absf(k) > 0.001:
			var by: PackedVector3Array = _read[key][1][n]
			for i in out.size():
				out[i] += by[i] * k
	return out


## 0 outside; inside, how far the nearest way out is.
static func depth(t: TriangleMesh, at: Vector3) -> float:
	var near := INF
	var out := 0
	for k in DIRS.size():
		var dir: Vector3 = DIRS[k].normalized()
		var from := at
		var hits := 0
		while hits < 9:
			var r := t.intersect_ray(from, dir)
			if r.is_empty():
				break
			if hits == 0:
				near = minf(near, at.distance_to(r.position))
			hits += 1
			from = r.position + dir * 0.0004
		if hits % 2 == 1:
			pass
		else:
			out += 1
			if out > 1:
				return 0.0
	return near
