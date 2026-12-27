class_name Gear
extends RefCounted
## Accessories dinos wear. Every dino model carries all of them as hidden
## parts ("Acc_<kind>", built over that species' body by make_models.py);
## wearing one shows it in its colors. Items are "kind:color" (a color id
## from Tune.COLORS), kept in Game.wardrobe; a dino wears one per slot
## (DinoData.accessories: slot -> item).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

static var _materials := {}


## two_sided: cloth wrapped over the body (the sweater) is drawn from both
## sides, with no outline (its edges are the cuffs).
## cloth: open cloth with an ink line (the outfits). The line sits a little
## back, so folds and seams don't draw creases.
static func material(two_sided := false, cloth := false) -> ShaderMaterial:
	if cloth:
		if not _materials.has("cloth"):
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/toon_gear_two_sided.gdshader")
			m.next_pass = Look.outline(2.6).duplicate()
			m.next_pass.set_shader_parameter("depth_push", Look.DINO_LINE_PUSH)
			_materials["cloth"] = m
		return _materials["cloth"]
	if not _materials.has(two_sided):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toon_gear_two_sided.gdshader" if two_sided else "res://shaders/toon_gear.gdshader")
		if not two_sided:
			m.next_pass = Look.outline(2.6)
		_materials[two_sided] = m
	return _materials[two_sided]


## The looks of what's been worn so far.
static func in_use() -> Array:
	return _materials.values()


static var _heads := {}   # models/naps.json: the round shapes of each species' head

## Gets neckwear ready to go under its dino's head when it sleeps
## (shaders/under_head.gdshaderinc). model: which 3D model it's on.
static func _ready_to_nap(mi: MeshInstance3D, model: String, curl: Dictionary, again := false) -> void:   # (again: its dino has grown)
	if _heads.is_empty():
		_heads = JSON.parse_string(FileAccess.get_file_as_string("res://models/naps.json"))
	if not _heads.has(model):   # (the triceratops: its frill covers more, so the model's own sleeping shape tucks the cloth in under it, make_models.py tuck_under)
		mi.remove_meta("naps")
		return
	var own := Look.own(mi)
	if not again and own.next_pass:
		own.next_pass = Look.neck_outline(2.6)
	var up: Vector3 = Grown.move() * float(curl.get("GROWN", 0.0))   # (a grown blob's head)
	var at := PackedVector3Array()
	var size := PackedVector3Array()
	for q in _heads[model]:
		at.append(Vector3(q[0], q[1], q[2]) + up)
		size.append(Vector3(q[3], q[4], q[5]))
	while at.size() < 6:
		at.append(Vector3.ZERO)
		size.append(Vector3.ONE)
	var pitch: Array = curl.get("PITCH_AT", [0.0, 0.0])
	for m: ShaderMaterial in [own, own.next_pass] if own.next_pass else [own]:
		m.set_shader_parameter("nap_at", mi.position)
		m.set_shader_parameter("nap_move", Vector4(curl.TURN, curl.OUT, curl.PIVOT_Y, curl.DROP))
		m.set_shader_parameter("nap_pitch", Vector3(curl.get("PITCH", 0.0), pitch[0], pitch[1]))
		m.set_shader_parameter("nap_count", _heads[model].size())
		m.set_shader_parameter("nap_center", at)
		m.set_shader_parameter("nap_size", size)
		if not again:
			m.set_shader_parameter("nap", 0.0)
	if not again:
		mi.set_meta("naps", 0.0)


## On a blob: everything it wears, for how far grown (0 to 1) and curled up it
## is. Clothes stretch with the body; what's on its head just goes along.
## `fresh` (its curl): it has only just grown, or got dressed.
static func grow(meshes: Array[MeshInstance3D], g: float, curled: float, fresh := {}) -> void:
	var up := Grown.move() * g - Vector3(0, Tune.GROWN.CHIN * g * curled, 0)
	for mi in meshes:
		if not mi.mesh:
			continue
		if mi.find_blend_shape_by_name("grown") >= 0:
			if not fresh.is_empty():
				Grown.shape(mi, "grown", g)
			Grown.shape(mi, "grown_curl", g * curled)
			if not fresh.is_empty() and mi.has_meta("naps"):
				_ready_to_nap(mi, "blob", fresh, true)
		elif mi.name.begins_with("Acc_") and not mi.get_parent().name.begins_with("Leg"):   # (trouser legs go with the legs)
			if not mi.has_meta("sits"):
				mi.set_meta("sits", mi.position)
			mi.position = mi.get_meta("sits") + up


## How deep asleep (0 to 1) the dino wearing these is.
static func nap(meshes: Array[MeshInstance3D], curl: float) -> void:
	var k := snappedf(smoothstep(0.55, 0.97, curl), 0.01)
	var down := snappedf(curl, 0.02)
	for mi in meshes:
		if mi.visible and mi.has_meta("flutter") and mi.get_meta("settle", 0.0) != down:   # (a cape lies down too)
			mi.set_meta("settle", down)
			Look.param(mi, "settle", down, true)
		var both := mi.find_blend_shape_by_name("nap_over") if mi.visible and mi.mesh else -1
		if both >= 0:   # (over a sweater, it needs tucking in further)
			Look.shape(mi, both, curl * mi.get_blend_shape_value(mi.find_blend_shape_by_name("over")))
		if mi.visible and mi.has_meta("naps") and mi.get_meta("naps") != k:
			mi.set_meta("naps", k)
			Look.param(mi, "nap", k, true)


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
	if Tune.ACCESSORIES[kind].get("prize", false):   # (won, never sold: Cups.jacket)
		return false
	return not Tune.ACCESSORIES[kind].get("locked", false) or Game.unlocks.has(kind)


## How to get an item you don't own yet.
static func where_from(it: String) -> String:
	if Tune.ACCESSORIES[kind_of(it)].get("prize", false):
		return "%s to earn the %s one." % [Cups.jacket_from(color_id_of(it)), color_label(it)]
	return "No %s yet. New colors turn up in the Shop." % label(it)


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
	var main := color_of(item(kind, color_id))
	if info.has("trim_else") and _alike(Color(t), main):
		return Color(info.trim_else)
	if t == "self":
		return main.lightened(0.25)
	if t == "same":
		return main.darkened(0.25)
	var tc := Color(t)
	# White stripes on something white would vanish: use a soft gray then.
	if main.get_luminance() > 0.8 and tc.get_luminance() > 0.8:
		return Color("#8d93a1")
	return tc


## Too close to tell apart on a dino? (Then a kind's "trim_else" / "part_else" is used.)
static func _alike(a: Color, b: Color) -> bool:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.42


## Its fixed part (lenses, a pompom…). With "part_pale" (the slick shades'
## gleam) it's a much lighter, less colorful version of the item's own color
## (so it always shows against the frames), except on the colors listed there.
static func part(kind: String, color_id: String) -> Color:
	var info: Dictionary = Tune.ACCESSORIES[kind]
	var c := Color(info.get("part", "#ffffff"))
	if info.has("part_else") and _alike(c, color_of(item(kind, color_id))):
		return Color(info.part_else)
	if not info.has("part_pale") or color_id in info.part_pale:
		return c
	var main := color(color_id)
	return Color.from_hsv(main.h, main.s * Tune.GEAR.PALE[0], lerpf(main.v, 1.0, Tune.GEAR.PALE[1]))


## The color a kind is shown in when it stands for all its colors.
static func default_color(kind: String) -> String:
	var info: Dictionary = Tune.ACCESSORIES[kind]
	return info.get("default", info.get("first", colors(kind)[0]))


## The kinds you own for a slot, in at least one color each.
static func owned_kinds(slot: String) -> Array:
	return Tune.ACCESSORIES.keys().filter(func(k): return Tune.ACCESSORIES[k].slot == slot and not owned_colors(k).is_empty())


## The colors of a kind you own.
static func owned_colors(kind: String) -> Array:
	return colors(kind).filter(func(c): return Game.wardrobe.has(item(kind, c)))


## All of a kind's colors, the ones you own first.
static func mine_first(kind: String) -> Array:
	var own := owned_colors(kind)
	return own + colors(kind).filter(func(c): return not c in own)


## Everything you own for a slot, kind by kind.
static func owned(slot: String) -> Array:
	var out := Game.wardrobe.filter(func(it): return Tune.ACCESSORIES.has(kind_of(it)) and slot_of(it) == slot)
	var place := func(it: String) -> int: return Tune.ACCESSORIES.keys().find(kind_of(it)) * 100 + colors(kind_of(it)).find(color_id_of(it))
	out.sort_custom(func(a, b): return place.call(a) < place.call(b))
	return out


static func label(it: String) -> String:
	return "%s %s" % [color_label(it), Tune.ACCESSORIES[kind_of(it)].label.to_lower()]


## Shows the worn accessories on a dino model (and hides the rest).
## Returns every accessory mesh, so their shape keys can follow the body's.
static func dress(model: Node, worn: Dictionary, on := "", curl := {}) -> Array[MeshInstance3D]:   # (on: which model it is, curl: how it sleeps)
	var all: Array[MeshInstance3D] = []
	var wearing := {}
	for slot in worn:
		var it: String = worn[slot]
		if it != "" and Tune.ACCESSORIES.has(kind_of(it)):
			wearing[mesh_of(kind_of(it))] = it   # (patterned bandanas share one mesh)
	var thick := wearing.values().any(func(it): return Tune.ACCESSORIES[kind_of(it)].get("over", false))
	for mi in Look.meshes(model):
		if not mi.name.begins_with("Acc_"):
			continue
		var bits := mi.name.trim_prefix("Acc_").split("__")   # (outfits come in pieces: tools/outfits.py)
		var mesh_name := bits[0]
		all.append(mi)
		mi.visible = wearing.has(mesh_name) and not (bits.size() > 1 and worn.get(bits[1], "") != "")   # (a collar makes room for a scarf, a hood for a cape)
		var mend := bits.size() > 1 and bits[1] == "mend"   # (the patch on Bramble's bandana)
		if mend and mi.visible:
			mi.visible = Tune.ACCESSORIES[kind_of(wearing[mesh_name])].get("mended", false)
		var on_top := mi.find_blend_shape_by_name("over")   # (neckwear goes over a sweater)
		if on_top >= 0:
			Look.shape(mi, on_top, 1.0 if thick else 0.0)
		if not mi.visible:
			continue
		var kind := kind_of(wearing[mesh_name])
		var info: Dictionary = Tune.ACCESSORIES[kind]
		var cid := color_id_of(wearing[mesh_name])
		mi.material_override = material(mend or info.get("wrap", false), info.get("cloth", false))
		if info.get("flutters", false):
			mi.set_meta("flutter", 0.0)
			Look.param(mi, "loose", 1.0, true)
		Look.param(mi, "main_color", Color(info.base) if info.has("base") else color_of(wearing[mesh_name]))
		Look.param(mi, "trim_color", trim(kind, cid))
		Look.param(mi, "part_color", part(kind, cid))
		Look.param(mi, "part_glass", 1.0 if info.get("glass", false) else 0.0)
		Look.param(mi, "pattern", 0.0 if mend else float(info.get("pattern", 0)))
		Look.param(mi, "glow", Vector3(info.get("glow_main", 0.0), info.get("glow_trim", 0.0), info.get("glow_part", 0.0)))
		Look.param(mi, "pulse", Tune.GEAR_PULSE)
		if on != "" and info.slot == "neck":
			_ready_to_nap(mi, on, curl)
	return all


## Loose cloth (the cape): 0 stirring in the breeze, 1 streaming out behind.
static func flutter(meshes: Array[MeshInstance3D], amount: float) -> void:
	var k := snappedf(clampf(amount, 0.0, 1.0), 0.02)
	for mi in meshes:
		if mi.visible and mi.has_meta("flutter") and mi.get_meta("flutter") != k:
			mi.set_meta("flutter", k)
			Look.param(mi, "flutter", k, true)


## Copies a blend shape's value onto every accessory mesh that has it.
static func set_shape(meshes: Array[MeshInstance3D], key: String, value: float) -> void:
	for mi in meshes:
		if mi.mesh:
			var i := mi.find_blend_shape_by_name(key)
			if i >= 0:
				Look.shape(mi, i, value)
