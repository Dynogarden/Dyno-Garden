extends SceneTree
## Joins each garden's little plants and stones (models/scenery_<garden>.glb)
## into one shape, for scripts/small_plants.gd: models/small/<garden>.res.
## Run again after changing a garden's scenery or its layout:
## godot --headless --path godot --script res://tools/bake_small.gd -- --check

func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var Tune = load("res://scripts/tune.gd")
	DirAccess.make_dir_recursive_absolute("res://models/small")
	for gid in Tune.GARDENS:
		var path := "res://models/scenery_%s.glb" % gid
		if not ResourceLoader.exists(path):
			continue
		var file := "res://models/garden_layout.json" if gid == "orchard" else "res://models/garden_layout_%s.json" % gid
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		var root: Node3D = load(path).instantiate()
		var kinds := {}
		var pieces := {}
		for s in layout.get("scenery", []):
			if not Tune.DECOR.get("scn_" + String(s[1]), {}).get("tiny", false):
				continue
			var src: Node3D = root.find_child(String(s[0]), true, false)
			if src == null:
				continue
			var runs := []
			_gather(src, Transform3D(src.basis, Vector3(float(s[2]), 0, float(s[3]))), true, kinds, runs)
			pieces[String(s[0])] = runs
		root.free()
		if pieces.is_empty():
			continue
		var res := Resource.new()
		res.set_meta("kinds", kinds)
		res.set_meta("pieces", pieces)
		ResourceSaver.save(res, "res://models/small/%s.res" % gid, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d pieces, %s" % [gid, pieces.size(), kinds.keys().map(func(k): return "%s %d points" % [k, kinds[k][Mesh.ARRAY_VERTEX].size()])])
	quit()


func _gather(n: Node, at: Transform3D, top: bool, kinds: Dictionary, runs: Array) -> void:
	if n is Node3D and not top:
		at = at * n.transform
	if n is MeshInstance3D:
		var kind := "NeonPlain" if String(n.name).begins_with("NeonPlain") else "Plain"
		assert(kind == "NeonPlain" or not String(n.name).begins_with("Neon"))
		if not kinds.has(kind):
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = PackedVector3Array()
			a[Mesh.ARRAY_NORMAL] = PackedVector3Array()
			a[Mesh.ARRAY_COLOR] = PackedColorArray()
			a[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
			a[Mesh.ARRAY_INDEX] = PackedInt32Array()
			kinds[kind] = a
		var all: Array = kinds[kind]
		var turn := at.basis.inverse().transposed()
		for i in n.mesh.get_surface_count():
			var a: Array = n.mesh.surface_get_arrays(i)
			var from: int = all[Mesh.ARRAY_VERTEX].size()
			var many: int = a[Mesh.ARRAY_VERTEX].size()
			var start: int = all[Mesh.ARRAY_INDEX].size()
			for k in many:
				all[Mesh.ARRAY_VERTEX].append(at * a[Mesh.ARRAY_VERTEX][k])
				all[Mesh.ARRAY_NORMAL].append((turn * a[Mesh.ARRAY_NORMAL][k]).normalized())
				all[Mesh.ARRAY_COLOR].append(a[Mesh.ARRAY_COLOR][k] if a[Mesh.ARRAY_COLOR] else Color.WHITE)
				all[Mesh.ARRAY_TEX_UV].append(a[Mesh.ARRAY_TEX_UV][k] if a[Mesh.ARRAY_TEX_UV] else Vector2.ZERO)
			for x in a[Mesh.ARRAY_INDEX]:
				all[Mesh.ARRAY_INDEX].append(from + x)
			runs.append([kind, start, all[Mesh.ARRAY_INDEX].size()])
	for c in n.get_children():
		_gather(c, at, false, kinds, runs)
