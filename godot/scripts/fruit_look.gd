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
	if huge:
		m.scale = Vector3.ONE * Tune.HUGE.SCALE
		set_glow(holder, 0.35)
	return holder


static func set_tint(root: Node, tint: Color) -> void:
	for mi in Look.meshes(root):
		mi.set_instance_shader_parameter("tint", tint)


static func set_glow(root: Node, glow: float) -> void:
	for mi in Look.meshes(root):
		mi.set_instance_shader_parameter("glow", glow)
