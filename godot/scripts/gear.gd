class_name Gear
extends RefCounted
## Accessories dinos wear. Every dino model carries all of them as hidden
## parts ("Acc_<kind>", built over that species' body by make_models.py);
## wearing one shows it in its colors. Items are "kind:color" (a color id
## from Tune.COLORS), kept in Game.wardrobe; a dino wears one per slot
## (DinoData.accessories: slot -> item).

static var _materials := {}


## two_sided: cloth wrapped over the body (the sweater) is drawn from both
## sides, with no outline (its edges are the cuffs).
static func material(two_sided := false) -> ShaderMaterial:
	if not _materials.has(two_sided):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toon_gear_two_sided.gdshader" if two_sided else "res://shaders/toon_gear.gdshader")
		if not two_sided:
			m.next_pass = Look.outline(2.6)
		_materials[two_sided] = m
	return _materials[two_sided]


static func item(kind: String, color_id: String) -> String:
	return "%s:%s" % [kind, color_id]


static func kind_of(it: String) -> String:
	return it.get_slice(":", 0)


static func color_id_of(it: String) -> String:
	return it.get_slice(":", 1)


static func slot_of(it: String) -> String:
	return Tune.ACCESSORIES[kind_of(it)].slot


## Fabric colors: the dino palette, a bit richer so they stand out on a dino.
static func color(color_id: String) -> Color:
	var c := Color(Tune.COLORS[color_id].hex)
	return Color.from_hsv(c.h, minf(1.0, c.s * Tune.GEAR.RICHER), minf(1.0, c.v * 1.04))


static func trim(kind: String, color_id: String) -> Color:
	var info: Dictionary = Tune.ACCESSORIES[kind]
	var t: String = info.get("trim", "same")
	if t == "same":
		return color(color_id).darkened(0.25)
	var tc := Color(t)
	# White stripes on something white would vanish: use a soft gray then.
	if color(color_id).get_luminance() > 0.8 and tc.get_luminance() > 0.8:
		return Color("#8d93a1")
	return tc


static func label(it: String) -> String:
	return "%s %s" % [Tune.COLORS[color_id_of(it)].label, Tune.ACCESSORIES[kind_of(it)].label.to_lower()]


## Shows the worn accessories on a dino model (and hides the rest).
## Returns every accessory mesh, so their shape keys can follow the body's.
static func dress(model: Node, worn: Dictionary) -> Array[MeshInstance3D]:
	var all: Array[MeshInstance3D] = []
	var wearing := {}
	for slot in worn:
		var it: String = worn[slot]
		if it != "" and Tune.ACCESSORIES.has(kind_of(it)):
			wearing[kind_of(it)] = color_id_of(it)
	for mi in Look.meshes(model):
		if not mi.name.begins_with("Acc_"):
			continue
		var kind := mi.name.trim_prefix("Acc_")
		all.append(mi)
		mi.visible = wearing.has(kind)
		if not mi.visible:
			continue
		var info: Dictionary = Tune.ACCESSORIES[kind]
		var cid: String = wearing[kind]
		mi.material_override = material(info.get("wrap", false))
		mi.set_instance_shader_parameter("main_color", color(cid))
		mi.set_instance_shader_parameter("trim_color", trim(kind, cid))
		mi.set_instance_shader_parameter("part_color", Color(info.get("part", "#ffffff")))
		mi.set_instance_shader_parameter("part_glass", 1.0 if info.get("glass", false) else 0.0)
	return all


## Copies a blend shape's value onto every accessory mesh that has it.
static func set_shape(meshes: Array[MeshInstance3D], key: String, value: float) -> void:
	for mi in meshes:
		if mi.mesh:
			var i := mi.find_blend_shape_by_name(key)
			if i >= 0:
				mi.set_blend_shape_value(i, value)
