class_name FruitLook
extends RefCounted
## A fruit's 3D model, dressed in the cartoon look. Huge ones are bigger
## and shine; growing ones are smaller and greener (see Plant).

static func make(base: String, huge := false) -> Node3D:
	var path := "res://models/fruit_%s.glb" % base
	if not ResourceLoader.exists(path):
		path = "res://models/fruit_apple.glb"
	var holder := Node3D.new()
	var m: Node3D = load(path).instantiate()
	holder.add_child(m)
	Look.dress(m, 2.2)
	var shine: Dictionary = Tune.FRUIT_SHINE.get(base, {})
	for mi in Look.meshes(m):
		Look.param(mi, "gloss", shine.get("gloss", 0.0))
		Look.param(mi, "sheen", shine.get("sheen", 0.0))
	if huge:
		m.scale = Vector3.ONE * Tune.HUGE.SCALE
		set_glow(holder, 0.35)
	var info: Dictionary = Tune.FRUITS.get(base, {})
	if info.has("dye"):   # dye fruit (until drawn): the apple's shape, glossy, in the dye's color
		for mi in Look.meshes(m):
			Look.param(mi, "use_vertex_color", false)
			Look.param(mi, "albedo", info.color)
			Look.param(mi, "gloss", 0.8)
	return holder


static func set_tint(root: Node, tint: Color) -> void:
	for mi in Look.meshes(root):
		Look.param(mi, "tint", tint)


static func set_glow(root: Node, glow: float) -> void:
	for mi in Look.meshes(root):
		Look.param(mi, "glow", glow)
