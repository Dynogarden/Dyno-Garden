class_name Gear
extends RefCounted
## Accessories dinos wear. Every dino model carries all of them as hidden
## parts ("Acc_<kind>", built over that species' body by make_models.py);
## wearing one shows it in its colors. Items are "kind:color" (a color id
## from Tune.COLORS), kept in Game.wardrobe; a dino wears one per slot
## (DinoData.accessories: slot -> item).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const NECK_LINE_PUSH := 0.15   # metres: a bandana's or scarf's ink line sits this far behind it, or bits of it poke out over the neck (most of all on phones held upright, where lines are fattest)

const GROOVES_LINE_PUSH := {"tutu": 0.35, "snail_shell": 0.35}   # …and things with deep grooves of their own, or their line fills those

const NAP_LINE_PUSH := 0.3     # …and further asleep, where the neck is all folds

static var _materials := {}

static var _shelf := {}    # species -> what goes with models/wear/<species>.glb: {"at": its .json, "things": kind -> [[name, mesh, where], …]}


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
			m.next_pass.set_shader_parameter("push_widths", Tune.INK.GEAR_BEHIND)
			m.next_pass.set_shader_parameter("most", Tune.INK.CLOTH)
			_materials["cloth"] = m
		return _materials["cloth"]
	if not _materials.has(two_sided):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toon_gear_two_sided.gdshader" if two_sided else "res://shaders/toon_gear.gdshader")
		if not two_sided:
			m.next_pass = Look.outline(2.6).duplicate()
			m.next_pass.set_shader_parameter("push_widths", Tune.INK.GEAR_BEHIND)
			m.next_pass.set_shader_parameter("most", Tune.INK.GEAR)
		_materials[two_sided] = m
	return _materials[two_sided]


## The looks of what's been worn so far.
static func in_use() -> Array:
	return _materials.values()


## What a dino's bandana or scarf turns into as it lies down: one cut out of its own
## skin, so it folds along with the neck and nothing pokes through (tools/bake_naps.gd).
## It takes the body's shapes like everything else it wears, and `nap` swaps them.
const NAP_FROM := 0.3      # this far curled up, the sleeping one takes over

static func _nap_piece(standing: MeshInstance3D, model: String, over: bool) -> MeshInstance3D:
	var path := "res://models/naps/%s_%s.res" % [model, standing.name.trim_prefix("Acc_")]
	if not ResourceLoader.exists(path):
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Nap"
	mi.mesh = Look.file(path)
	mi.material_override = standing.material_override
	mi.set_meta("standing", standing)
	mi.visible = false
	Look.param(mi, "by_uv", 2.0 if standing.name == "Acc_scarf" else 1.0)
	Look.param(mi, "depth_push", NAP_LINE_PUSH, true)
	standing.get_parent().add_child(mi)
	set_shape([mi], "over", 1.0 if over else 0.0)
	return mi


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
		elif mi.name.begins_with("Acc_") and not mi.has_meta("ride") and not mi.get_parent().name.begins_with("Leg"):   # (trouser legs go with the legs)
			if not mi.has_meta("sits"):
				mi.set_meta("sits", mi.position)
			mi.position = mi.get_meta("sits") + up


## How deep asleep (0 to 1) the dino wearing these is.
static func nap(meshes: Array[MeshInstance3D], curl: float) -> void:
	var down := snappedf(curl, 0.02)
	for mi in meshes:
		if mi.visible and mi.has_meta("flutter") and mi.get_meta("settle", 0.0) != down:   # (a cape lies down too)
			mi.set_meta("settle", down)
			Look.param(mi, "settle", down, true)
		var both := mi.find_blend_shape_by_name("nap_over") if mi.visible and mi.mesh else -1
		if both >= 0:   # (over a sweater, it needs tucking in further)
			Look.shape(mi, both, curl * mi.get_blend_shape_value(mi.find_blend_shape_by_name("over")))
		if mi.name == "Ruff" and mi.has_meta("under"):   # (its fluffy chest under a bandana, which is cut from the skin itself now)
			if mi.get_meta("under"):
				mi.visible = curl <= NAP_FROM
			else:   # (a bowtie's band is thin: the fluff comes back over it)
				Look.shape(mi, mi.find_blend_shape_by_name("flat"), 1.0 - down)
		elif mi.has_meta("under") and mi.get_meta("under"):   # (an evolved one's mane does the same)
			if curl > NAP_FROM and mi.visible:
				mi.visible = false
				mi.set_meta("tucked", true)
			elif curl <= NAP_FROM and mi.has_meta("tucked"):
				mi.visible = true
				mi.remove_meta("tucked")
		if mi.has_meta("standing") and is_instance_valid(mi.get_meta("standing")):
			mi.visible = curl > NAP_FROM
			mi.get_meta("standing").visible = not mi.visible
		elif mi.has_meta("mend"):
			mi.visible = curl <= NAP_FROM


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
## who: its species, for what's fitted over the finished dinos.
static func dress(model: Node, worn: Dictionary, on := "", who := "blob") -> Array[MeshInstance3D]:   # (on: which model it is, if it may lie down to sleep)
	var all: Array[MeshInstance3D] = []
	var wearing := {}
	for slot in worn:
		var it: String = worn[slot]
		if it != "" and Tune.ACCESSORIES.has(kind_of(it)):
			wearing[mesh_of(kind_of(it))] = it   # (patterned bandanas share one mesh)
	var thick := wearing.values().any(func(it): return Tune.ACCESSORIES[kind_of(it)].get("over", false))
	_fetch(model, wearing, who)
	for mi in Look.meshes(model):
		if mi.has_meta("standing"):   # (what it slept in before)
			mi.get_parent().remove_child(mi)
			mi.queue_free()
			continue
		if not mi.name.begins_with("Acc_"):
			continue
		var bits := mi.name.trim_prefix("Acc_").split("__")   # (outfits come in pieces: tools/outfits.py)
		var mesh_name := bits[0]
		all.append(mi)
		mi.remove_meta("mend")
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
		if info.get("wear", false):
			Look.param(mi, "own", 1.0)
			Look.param(mi, "by_uv", 1.0 if info.get("pattern", 0) == 2 else 0.0)
			if mi.name.ends_with("__strings"):   # (too fine for an ink line)
				Look.own(mi).next_pass = null
			if mi.has_meta("ride"):
				(mi.get_meta("ride") as Ride).thick = thick
				continue
		if on != "" and mend:
			mi.set_meta("mend", true)
		elif on != "" and info.slot == "neck":
			var nap_piece := _nap_piece(mi, on, thick)
			if nap_piece:
				all.append(nap_piece)
		if info.slot == "neck" and not info.get("cloth", false):
			Look.param(mi, "depth_push", NECK_LINE_PUSH, true)
		elif GROOVES_LINE_PUSH.has(kind):
			Look.param(mi, "depth_push", GROOVES_LINE_PUSH[kind], true)
		if info.get("slot", "") == "body":   # (hems reach the grass: outline.gdshaderinc)
			Look.param(mi, "sole", -mi.position.y, true)
		if info.get("frill", false):   # (a thin sheet: outline_sheet.gdshader)
			var ink := Look.own(mi).next_pass as ShaderMaterial
			if ink:
				ink.shader = load("res://shaders/outline_sheet.gdshader")
				ink.set_shader_parameter("middle", mi.mesh.get_aabb().get_center())
				ink.set_shader_parameter("pleat", _pleat(mi.mesh))
	return all


## The flyno's fluffy chest makes room for clothes: tucked away under a sweater, lying flat under a bandana.
## Returns it (it takes the body's shapes, like gear does), or nothing.
const CHEST_FREE := ["tutu", "swim_ring"]   # clothes that leave the chest bare

static func chest(parts: Dictionary, worn: Dictionary) -> Array[MeshInstance3D]:
	var ruff := parts.get("Ruff") as MeshInstance3D
	var flat := ruff.find_blend_shape_by_name("flat") if ruff else -1
	if flat < 0:
		return []
	var on := String(worn.get("body", "")).get_slice(":", 0)
	ruff.visible = on == "" or on in CHEST_FREE
	if ruff.visible:
		ruff.remove_meta("covered")
	else:
		ruff.set_meta("covered", true)   # (evolved.gd shows it again only without this)
	Look.shape(ruff, flat, 1.0 if worn.get("neck", "") != "" else 0.0)
	if ruff.visible and worn.get("neck", "") != "":
		ruff.set_meta("under", not kind_of(worn.neck).contains("bowtie"))
	else:
		ruff.remove_meta("under")
	return [ruff]


# ---- Fitted over the finished dinos (tools/make_wear.py: Tune.ACCESSORIES "wear") ----

## A solid piece (a hat, a bow, the backpack): it's never bent, it goes wherever the
## bit of skin it sits on goes, for each of the body's shapes.
class Ride:
	var at := []            # where it is on the plain body: [x, y, z, and how it's turned: an axis as long as the angle]
	var keys := []          # [the shape's place in the body's list, how much that adds to `at`, its size then]
	var spin := Vector3.ZERO
	var over := Vector3.ZERO
	var under := 0.0        # how far below its knot the dino's tummy is (balloons)
	var thick := false      # a sweater's under it
	var hides := 0         # the head spikes a hat goes over: a bit for each (under_hat.gdshaderinc)
	var told: Material      # …and the skin that knows
	var turned := 0.0
	var pose := Transform3D.IDENTITY
	var was := []

	## Where it is now, as far as each shape goes at the moment.
	func place(body: MeshInstance3D) -> Transform3D:
		var now := keys.map(func(k): return body.get_blend_shape_value(k[0]))
		now.append(thick)
		if now != was:
			was = now
			var a := at.duplicate()
			var size := 1.0
			for i in keys.size():
				if now[i] != 0.0:
					for j in 6:
						a[j] += keys[i][1][j] * now[i]
					size *= lerpf(1.0, keys[i][2], now[i])
			var turn := Vector3(a[3], a[4], a[5])
			var b := Basis(turn.normalized(), turn.length()) if turn.length() > 0.0001 else Basis()
			pose = Transform3D(b.scaled(Vector3.ONE * size), Vector3(a[0], a[1], a[2]) + (b * over if thick else Vector3.ZERO))
		return pose


static func _on_shelf(who: String) -> Dictionary:
	if not _shelf.has(who):
		var things := {}
		var root: Node = load("res://models/wear/%s.glb" % who).instantiate()
		for mi in Look.meshes(root):
			var kind := mi.name.trim_prefix("Acc_").get_slice("__", 0)
			if not things.has(kind):
				things[kind] = []
			things[kind].append([String(mi.name), mi.mesh, mi.transform])
		root.free()
		_shelf[who] = {"things": things, "at": JSON.parse_string(FileAccess.get_file_as_string("res://models/wear/%s.json" % who))}
	return _shelf[who]


## The crest feathers that hats modeled along with the dino go over (the others' are worked out by make_wear.py).
## Which is which: accents.py, `tag`: down the middle, front to back, 4 6 5 3 2, and one to each side, 1 and 7.
const HAT_OVER := {"flyno": {"winter_hat": [1, 2, 3, 4, 5, 6, 7], "flying_cap": [1, 2, 3, 4, 5, 6, 7], "party_hat": [4, 6], "lily_pad": [1, 3, 4, 5, 6, 7]}}


## Gives a dino its pieces of what it's wearing (and takes back what it no longer is).
static func _fetch(model: Node, wearing: Dictionary, who: String) -> void:
	for mi in Look.meshes(model):
		if mi.has_meta("wear"):
			mi.get_parent().remove_child(mi)
			mi.queue_free()
	var body := model.find_child("Body", true, false) as MeshInstance3D
	if body:
		var hides := 0
		for kind: String in wearing:
			for k: int in HAT_OVER.get(who, {}).get(kind, []):
				hides |= 1 << k
		Look.param(body, "hat_hides", hides, true)
	for kind: String in wearing:
		if not Tune.ACCESSORIES[kind_of(wearing[kind])].get("wear", false):
			continue
		var shelf := _on_shelf(who)
		for t: Array in shelf.things.get(kind, []):
			var mi := MeshInstance3D.new()
			mi.name = t[0]
			mi.mesh = t[1]
			mi.transform = t[2]
			mi.set_meta("wear", true)
			if shelf.at.has(t[0]):
				var info: Dictionary = shelf.at[t[0]]
				var r := Ride.new()
				r.at = info.rest
				for k: String in info.keys:
					var i := body.find_blend_shape_by_name(k)
					if i >= 0:
						r.keys.append([i, info["keys"][k], float(info.get("size", {}).get(k, 1.0))])
				if info.has("spin"):
					r.spin = Vector3(info.spin[0], info.spin[1], info.spin[2])
				if info.has("over"):
					r.over = Vector3(info.over[0], info.over[1], info.over[2])
				r.under = info.get("under", 0.0)
				r.hides = int(info.get("hides", 0))
				mi.set_meta("ride", r)
			body.get_parent().add_child(mi)


## Every frame: solid pieces go along with the skin they sit on, and the propeller,
## the key and the balloons do their thing (Tune.WEAR). going: how fast it's on its way
## (0 to 1); still: how fast asleep.
static func ride(meshes: Array[MeshInstance3D], delta: float, going := 0.0, still := 0.0) -> void:
	for mi in meshes:
		if not mi.has_meta("ride") or not mi.visible:
			continue
		var r: Ride = mi.get_meta("ride")
		var body: MeshInstance3D = mi.get_parent().get_node("Body")
		var t := r.place(body)
		if r.hides and r.told != Look.own(body):
			r.told = Look.own(body)
			Look.param(body, "hat_hides", r.hides, true)
		if r.spin != Vector3.ZERO:
			var fast: Array = Tune.WEAR.SPIN[mi.name.trim_prefix("Acc_")]
			r.turned = fmod(r.turned + delta * lerpf(fast[0], fast[1], going) * (1.0 - still), TAU)
			t.basis *= Basis(r.spin, r.turned)
		elif r.under > 0.0 and mi.is_inside_tree():
			t = _afloat(t, r, mi.get_parent(), going)
		if mi.transform != t:
			mi.transform = t


## Balloons always pull straight up, whichever way up the dino is. They trail behind as
## it goes, and sway a little. (On its back in the pond, they're tied on over its tummy.)
static func _afloat(t: Transform3D, r: Ride, on: Node3D, going: float) -> Transform3D:
	var W: Dictionary = Tune.WEAR.BALLOONS
	var up := (on.global_basis.orthonormalized().inverse() * Vector3.UP).normalized()
	var now := Time.get_ticks_msec() / 1000.0 + float(on.get_instance_id() % 97)
	var sway := Basis(Vector3.RIGHT, -W.TRAIL * going + sin(now * 1.3) * W.SWAY) * Basis(Vector3.BACK, sin(now * 0.9 + 1.0) * W.SWAY)
	var stand := Basis(Quaternion(Vector3.UP, up)) if up.y > -0.999 else Basis(Vector3.BACK, PI)
	return Transform3D((stand * sway).scaled(Vector3.ONE * t.basis.get_scale().x), t.origin - Vector3(0, r.under * smoothstep(0.2, -0.6, up.y), 0))


## Which way a frill's pleats go up and down, and how far, worked out from how high on
## its pleat each point says it is (its color's alpha: outfits.py, the tutu).
static func _pleat(mesh: Mesh) -> Vector3:
	if not _pleats.has(mesh):
		var a := mesh.surface_get_arrays(0)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var sum := Vector3.ZERO
		var n := 0.0
		for i in at.size():
			var h := colors[i].a - 0.5
			if h < 0.48:
				sum += at[i] * h
				n += h * h
		_pleats[mesh] = sum / n if n > 0.0 else Vector3.ZERO
	return _pleats[mesh]

static var _pleats := {}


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
