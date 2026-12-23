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


## Old saves: an item under the name it has now ("aviator_goggles:red" became
## "swim_goggles:red").
const RENAMED := {"aviator_goggles": "swim_goggles"}

static func renamed(it: String) -> String:
	var kind := it.get_slice(":", 0)
	return it.replace(kind + ":", RENAMED[kind] + ":") if RENAMED.has(kind) else it


static func kind_of(it: String) -> String:
	return it.get_slice(":", 0)


static func color_id_of(it: String) -> String:
	return it.get_slice(":", 1)


## The model part a kind is drawn with (Acc_<mesh>).
static func mesh_of(kind: String) -> String:
	return Tune.ACCESSORIES[kind].get("mesh", kind)


## Is this kind for sale yet? (Patterned bandanas open with Bramble's rival races.)
static func unlocked(kind: String) -> bool:
	return not Tune.ACCESSORIES[kind].get("locked", false) or Game.unlocks.has(kind)


static func slot_of(it: String) -> String:
	return Tune.ACCESSORIES[kind_of(it)].slot


## The colors a kind comes in: its own ("looks"), then the dino palette.
static func colors(kind: String) -> Array:
	var out: Array = Tune.ACCESSORIES[kind].get("looks", {}).keys()
	for cid in Tune.COLORS:
		if not cid in out:
			out.append(cid)
	return out


static func _own_look(kind: String, color_id: String) -> Dictionary:
	return Tune.ACCESSORIES.get(kind, {}).get("looks", {}).get(color_id, {})


## "cream and coral", "light green"…
static func color_label(it: String) -> String:
	var own := _own_look(kind_of(it), color_id_of(it))
	return own.label if own.has("label") else String(Tune.COLORS[color_id_of(it)].label)


## An item's main color.
static func color_of(it: String) -> Color:
	var own := _own_look(kind_of(it), color_id_of(it))
	return Color(own.main) if own.has("main") else color(color_id_of(it))


## Fabric colors: the dino palette, a bit richer so they stand out on a dino.
static func color(color_id: String) -> Color:
	var c := Color(Tune.COLORS[color_id].hex)
	return Color.from_hsv(c.h, minf(1.0, c.s * Tune.GEAR.RICHER), minf(1.0, c.v * 1.04))


static func trim(kind: String, color_id: String) -> Color:
	var info: Dictionary = Tune.ACCESSORIES[kind]
	var own := _own_look(kind, color_id)
	if own.has("trim"):
		return Color(own.trim)
	var t: String = info.get("trim", "same")
	if t == "self":
		return color(color_id).lightened(0.25)
	if t == "same":
		return color(color_id).darkened(0.25)
	var tc := Color(t)
	# White stripes on something white would vanish: use a soft gray then.
	if color(color_id).get_luminance() > 0.8 and tc.get_luminance() > 0.8:
		return Color("#8d93a1")
	return tc


static func label(it: String) -> String:
	return "%s %s" % [color_label(it), Tune.ACCESSORIES[kind_of(it)].label.to_lower()]


## Shows the worn accessories on a dino model (and hides the rest).
## Returns every accessory mesh, so their shape keys can follow the body's.
static func dress(model: Node, worn: Dictionary) -> Array[MeshInstance3D]:
	var all: Array[MeshInstance3D] = []
	var wearing := {}
	for slot in worn:
		var it: String = worn[slot]
		if it != "" and Tune.ACCESSORIES.has(kind_of(it)):
			wearing[mesh_of(kind_of(it))] = it   # (patterned bandanas share one mesh)
	for mi in Look.meshes(model):
		if not mi.name.begins_with("Acc_"):
			continue
		var mesh_name := mi.name.trim_prefix("Acc_")
		all.append(mi)
		mi.visible = wearing.has(mesh_name)
		var on_top := mi.find_blend_shape_by_name("over")   # (neckwear goes over a sweater)
		if on_top >= 0:
			mi.set_blend_shape_value(on_top, 1.0 if wearing.has("sweater") else 0.0)
		if not mi.visible:
			continue
		var kind := kind_of(wearing[mesh_name])
		var info: Dictionary = Tune.ACCESSORIES[kind]
		var cid := color_id_of(wearing[mesh_name])
		mi.material_override = material(info.get("wrap", false))
		Look.param(mi, "main_color", Color(info.base) if info.has("base") else color_of(wearing[mesh_name]))
		Look.param(mi, "trim_color", trim(kind, cid))
		Look.param(mi, "part_color", Color(info.get("part", "#ffffff")))
		Look.param(mi, "part_glass", 1.0 if info.get("glass", false) else 0.0)
		Look.param(mi, "pattern", float(info.get("pattern", 0)))
		Look.param(mi, "glow", Vector3(info.get("glow_main", 0.0), info.get("glow_trim", 0.0), info.get("glow_part", 0.0)))
		Look.param(mi, "pulse", Tune.GEAR_PULSE)
	return all


## Copies a blend shape's value onto every accessory mesh that has it.
static func set_shape(meshes: Array[MeshInstance3D], key: String, value: float) -> void:
	for mi in meshes:
		if mi.mesh:
			var i := mi.find_blend_shape_by_name(key)
			if i >= 0:
				mi.set_blend_shape_value(i, value)
