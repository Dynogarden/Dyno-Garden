class_name Evolved
extends RefCounted
## Second evolutions: a triceratops or a grown blob leans toward Swim, Fly, Run and Power, each as
## far as DinoData.leaning says (its training since it became one, and its age: Tune.LEANING).
## The skin, horns, legs, tail and clothes carry each as a shape key, "lean_<stat>", with
## "…_curl" and "…_swing" for what it changes about curling up and swinging the head
## (tools/trike_evolutions.py and blob_evolutions.py; the blob's go on top of its "grown" shape:
## grown.gd first, then this). What a blob grows that it hasn't got at all (crests, gills, a sail,
## armor) are parts named "Evo_<stat>_…", only shown once it leans that way. This sets all that, and
## moves what isn't skin: where the legs, wings and tail ball join, from models/trike_evolutions.json and
## blob_evolutions.json (written along with the models). `who`: which species it is.
## Used by the garden's dinos (dino.gd) and by racers (racer.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const KEYS := ["swim", "fly", "run", "power"]
const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]

const ACCENT_IN := 0.6

const FILES := {"triceratops": "res://models/trike_evolutions.json", "blob": "res://models/blob_evolutions.json"}
const SHOWS_FROM := 0.02     # a part of its own is there from this much of a lean
const FINE := 8.0            # …and keeps its fine shape from this much further off (Godot goes by its size tucked away)
const DRAGON_WINGS := 0.4    # a blob's dragon wings are big already: they grow this much of what its own would

static var _at := {}   # species -> what's in its file


static func _numbers(who: String) -> Dictionary:
	if not _at.has(who):
		_at[who] = JSON.parse_string(FileAccess.get_file_as_string(FILES[who]))
	return _at[who]


## Does this model have second evolutions? (parts: its parts by name)
static func on(parts: Dictionary) -> bool:
	return parts.has("Studs") or parts.has("Evo_power_Armor")


static func _sum(who: String, lean: Dictionary, what: String) -> float:
	var out := 0.0
	for k: String in lean:
		out += float(_numbers(who)[k][what]) * lean[k]
	return out


static func _go(who: String, lean: Dictionary, what: String) -> Vector3:
	var out := Vector3.ZERO
	for k: String in lean:
		var a: Array = _numbers(who)[k][what]
		out += Vector3(a[0], a[1], a[2]) * lean[k]
	return out


## How much taller it stands (on the model): longer legs.
static func lift(who: String, lean: Dictionary) -> float:
	return _sum(who, lean, "lift")


## …and how much higher its horns, frill or crest reach (on the model).
static func taller(who: String, lean: Dictionary) -> float:
	var out := 0.0
	for k: String in lean:
		out += float(Tune.LEANING.TALLER[who][k]) * lean[k]
	return out


## How far its body reaches: [to the side, front, back] (on the model; a blob's says how high as well).
## grown: how far a blob has stretched out.
static func box(who: String, lean: Dictionary, grown := 1.0) -> Array:
	var all := _numbers(who)
	var b: Array = all.box.duplicate()
	for i in b.size():
		if grown < 1.0:
			b[i] = lerpf(all.baby[i], b[i], grown)
		for k: String in lean:
			b[i] += (float(all[k].box[i]) - float(all.box[i])) * lean[k]
	return b


## Puts each part's resting place where it goes (`base`: where parts rest without it;
## wings keep the size they have in `rest`). Gives how far each has moved.
static func place(who: String, parts: Dictionary, base: Dictionary, rest: Dictionary, lean: Dictionary) -> Dictionary:
	var by := {}
	for n: String in base:
		if n in LEGS:
			by[n] = _go(who, lean, n)
			rest[n] = Transform3D(rest[n].basis, base[n].origin + by[n])
		elif n == "TailBall" or n == "TailHeart":
			rest[n] = Transform3D(rest[n].basis, base[n].origin + _go(who, lean, "ball"))
		elif who == "blob" and n == "Tail":
			by[n] = _go(who, lean, "tail")
			rest[n] = Transform3D(rest[n].basis, base[n].origin + by[n])
		elif who == "triceratops" and (n.begins_with("Eye") or n.begins_with("Squint")):   # (a blob's face stays as it is)
			rest[n] = Transform3D(rest[n].basis, base[n].origin + _go(who, lean, "EyeL" if n.ends_with("L") else "EyeR"))
		elif n.begins_with("Wing"):
			var side := -1.0 if n.begins_with("WingL") else 1.0
			by[n] = _go(who, lean, n.left(5))
			var up := Vector3(side * 0.52, 0.86, 0.0).normalized()   # (how wings stand: make_models.py wing_place)
			var back := Vector3(side * 0.16, 0.0, -1.0)
			back = (back - up * back.dot(up)).normalized()
			var size := 1.0
			for k: String in lean:
				size += (float(_numbers(who)[k].wing_size) - 1.0) * lean[k]
			if who == "blob" and n.ends_with("_dragon"):
				size = 1.0 + (size - 1.0) * DRAGON_WINGS
			rest[n] = Transform3D(Basis(up.cross(back), _sum(who, lean, "wing_lean")) * rest[n].basis * Basis.from_scale(Vector3.ONE * size), base[n].origin + by[n])
	for n in ["Tail", "TailBall", "HornL", "HornR", "HornNose"] + LEGS:
		if parts.has(n):
			shape(parts[n], lean)
			for c in parts[n].get_children():
				shape(c, lean)   # (a dragon's spines along its tail, trouser legs)
	return by


## One mesh's shapes: standing, and what changes as it curls up (0 to 1) and as its
## head swings (the swing_a shape's value).
static func shape(mi: Node, lean: Dictionary) -> void:
	_set_all(mi, lean, "", 1.0)


static func curl(mi: Node, lean: Dictionary, curled: float) -> void:
	_set_all(mi, lean, "_curl", curled)


static func swing(mi: Node, lean: Dictionary, a: float) -> void:
	_set_all(mi, lean, "_swing", a)


static func _set_all(mi: Node, lean: Dictionary, what: String, by: float) -> void:
	if mi is MeshInstance3D and mi.mesh:
		for k: String in KEYS:
			var i: int = mi.find_blend_shape_by_name("lean_" + k + what)
			if i >= 0:
				Look.shape(mi, i, float(lean.get(k, 0.0)) * by)


## What it wears and grows (dragon parts too), for how it leans and how far it's curled up.
static func wear(who: String, meshes: Array[MeshInstance3D], lean: Dictionary, curled: float) -> void:
	for mi in meshes:
		if not is_instance_valid(mi) or not mi.mesh:
			continue
		shape(mi, lean)
		curl(mi, lean, curled)
		if mi.name == "Acc_snail_shell" and who == "triceratops":   # (a hard thing: it only moves)
			if not mi.has_meta("sits"):
				mi.set_meta("sits", mi.position)
			mi.position = mi.get_meta("sits") + _go(who, lean, "shell")
		if mi.name.begins_with("Acc_") and mi.visible:
			Look.param(mi, "sole", -mi.position.y - lift(who, lean), true)


## The skin's own: what comes and goes as it leans. high: where the part rests; grown: how far
## a blob has stretched out.
static func skin(who: String, mi: MeshInstance3D, lean: Dictionary, high: float, grown := 1.0) -> void:
	if who == "blob":
		_blob_skin(mi, lean, high, grown)
	# (A triceratops: the webbing between its spines and toes is there as it leans toward Swim,
	# the scales on its frill only if it leans toward Power.)
	elif mi.name == "Studs":
		mi.visible = float(lean.get("power", 0.0)) > 0.02
		# (Half grown, they're the color of the rim they come out of; later only their tips are.)
		Look.param(mi, "accent_in", lerpf(-6.0, 0.0, smoothstep(0.6, 1.0, float(lean.get("power", 0.0)))))
	elif mi.name == "Body" or mi.name.begins_with("Leg"):
		Look.param(mi, "grown", smoothstep(0.1, 0.8, float(lean.get("swim", 0.0))))
		var low := -high - lift(who, lean)   # (its ink line knows where the grass is)
		if mi.name == "Body":
			Look.param(mi, "accent_in", ACCENT_IN * float(lean.get("power", 0.0)))   # (its thick frill keeps more of the main color)
		Look.param(mi, "sole", low, true)


## A blob's: the parts it has grown show, its freckles make way for Swim's dots or Run's streaks (Power's armor
## sits where they'd be), and Fly colors the tips of its wings and the end of its kite.
static func _blob_skin(mi: MeshInstance3D, lean: Dictionary, high: float, grown: float) -> void:
	var n := String(mi.name)
	if n.begins_with("Evo_"):
		mi.lod_bias = FINE
		var on_it := mi.get_parent() as MeshInstance3D   # (the ones on its tail and legs)
		Look.param(mi, "sole", -high - (on_it.position.y if on_it else 0.0) - lift("blob", lean), true)
		mi.visible = float(lean.get(n.get_slice("_", 1), 0.0)) > SHOWS_FROM and not mi.has_meta("covered")
	elif n == "Body" or n.begins_with("Leg"):
		if n == "Body":
			var plain := 1.0 - minf(1.0, 1.4 * (float(lean.get("swim", 0.0)) + float(lean.get("run", 0.0)) + float(lean.get("power", 0.0))))
			Look.param(mi, "specks", plain)
			Look.param(mi, "grown", grown * plain)
			Look.param(mi, "later", Vector2(_soon(lean, "swim"), _soon(lean, "run")))
		Look.param(mi, "sole", -high - lift("blob", lean), true)
	elif n.begins_with("Wing"):
		Look.param(mi, "later", Vector2(_soon(lean, "fly"), 0.0))
	elif n == "TailBall":
		Look.param(mi, "accent_in", 0.99 * float(lean.get("fly", 0.0)))
		Look.param(mi, "later", Vector2(0.0, _soon(lean, "fly")))


static func _soon(lean: Dictionary, k: String) -> float:
	return smoothstep(0.05, 0.7, float(lean.get(k, 0.0)))


## The parts of its own that sit on the body: they take its curl and swing, like what it wears.
static func on_body(parts: Dictionary) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: String in parts:
		if n == "Studs" or n.begins_with("Evo_") and not parts[n].get_parent() is MeshInstance3D:
			out.append(parts[n])
	return out


## What a blob has grown makes way for what it's wearing in the same spot.
static func make_room(parts: Dictionary, worn: Dictionary, d: DinoData) -> void:
	if d.species != "blob":
		return
	var back: bool = worn.get("back", "") != ""                                   # a shell…
	var spines: bool = d.dragon_look("spines") != "" and not back                 # …a dragon's spines down its back…
	var ball: bool = d.dragon_look("tail") != ""                                  # …or its own kind of tail
	var hide := {"Evo_swim_Sail": back or spines, "Evo_power_Armor": back, "Evo_power_ArmorFront": back or worn.get("body", "") != "", "Evo_swim_TailSail": ball and spines}
	for n: String in hide:
		if parts.has(n):
			if hide[n]:
				parts[n].set_meta("covered", true)
				parts[n].visible = false
			else:
				parts[n].remove_meta("covered")


## A small part's points as it leans (its horns: how far they reach).
static func points(mi: MeshInstance3D, lean: Dictionary) -> PackedVector3Array:
	var out: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var was := out.duplicate()
	var shapes: Array = mi.mesh.surface_get_blend_shape_arrays(0) if not lean.is_empty() else []
	for i in shapes.size():
		var k := String(mi.mesh.get_blend_shape_name(i)).trim_prefix("lean_")
		if lean.has(k):
			var to: PackedVector3Array = shapes[i][Mesh.ARRAY_VERTEX]
			for j in out.size():
				out[j] += (to[j] - was[j]) * lean[k]
	return out


## Its sleepy curl (Tune.CURL's names): longer legs have further to lie down.
static func lie(who: String, c: Dictionary, lean: Dictionary) -> Dictionary:
	var out := c.duplicate()
	out.SINK = c.SINK + lift(who, lean)
	return out
