class_name Evolved
extends RefCounted
## Second evolutions: a triceratops, a grown blob, a swim dino, a run dino or a flyno leans toward Swim, Fly, Run and Power, each as
## far as DinoData.leaning says (its training since it became one, and its age: Tune.LEANING).
## The skin, horns, legs, tail and clothes carry each as a shape key, "lean_<stat>", with
## "…_curl" and "…_swing" for what it changes about curling up and swinging the head
## (tools/trike_evolutions.py, blob_evolutions.py, swim_evolutions.py, run_evolutions.py and flyno_evolutions.py; the blob's go on top of its "grown"
## shape: grown.gd first, then this). What it grows that it hasn't got at all (crests, gills, a sail,
## armor, a shell, a helmet) are parts named "Evo_<stat>_…", only shown once it leans that way. This sets all that, and
## moves what isn't skin: where the legs, wings and tail ball join, from models/trike_evolutions.json and
## blob_, swim_, run_ and flyno_evolutions.json (written along with the models). A swim dino's, run dino's or flyno's whole head moves
## with its neck, and everything on it: `head`. `who`: which species it is.
## Used by the garden's dinos (dino.gd) and by racers (racer.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const KEYS := ["swim", "fly", "run", "power"]
const LONG_LEGS := 0.45     # on a run dino with Run's or Fly's long legs, the band of color is drawn this much as wide
const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]

const FILES := {"triceratops": "res://models/trike_evolutions.json", "blob": "res://models/blob_evolutions.json", "swim_dino": "res://models/swim_evolutions.json", "run_dino": "res://models/run_evolutions.json", "flyno": "res://models/flyno_evolutions.json"}
const SHOWS_FROM := 0.02     # a part of its own is there from this much of a lean
const SHOWS_LATER := {"Evo_power_Helmet": 0.3, "Evo_power_Knobs": 0.2, "Evo_power_Bumps": 0.2, "Evo_power_TailBumps": 0.2,
	"Evo_fly_Kite": 0.45, "Evo_power_BootFL": 0.4, "Evo_power_BootFR": 0.4, "Evo_power_BootBL": 0.4, "Evo_power_BootBR": 0.4, "Evo_power_Mane": 0.15, "Evo_power_ManeTop": 0.15}   # …these a bit later: under the skin until then, or only specks
const FINE := 8.0            # …and keeps its fine shape from this much further off (Godot goes by its size tucked away)
const RIM_LINE := [-0.014, -100.0]   # the helmet's ink line isn't pushed back into it like the other parts' (depth_push, push_widths)…
const RIM_FROM := [0.30, 0.60]       # …once its rim stands clear of the head: it's drawn in from the first of these leans to the second (sooner, it showed through the skin as a black gash)
const LINE_THICK := 0.025            # (m)
const LINE_GROWS := 0.7              # a run dino's or flyno's new parts get their ink line at its full width from this lean: before that a line as fat as they are hid them
const RUFF_GONE := 0.38      # a flyno's plain fluffy chest shrinks away by this much of a lean, sooner than the rest: its new mane grows in there
const DRAGON_WINGS := 0.4    # a blob's or flyno's dragon wings are big already: they grow this much of what its own would

const FULL_SOON := ["Evo_swim_Brolly", "Evo_fly_Cloud", "Evo_run_Bands", "Evo_power_Mane", "Evo_power_ManeTop"]
const TUCKS_FROM := {"swim": 0.45, "fly": 0.45, "run": 0.45, "power": 0.75}   # from here on a mane folds out over a sweater's collar (Power's is too sparse sooner); till then the plain fluffy chest does
const MANES := ["Evo_swim_Brolly", "Evo_fly_Cloud", "Evo_run_Bands", "Evo_power_Mane"]   # what each flyno has on its chest

static var _at := {}   # species -> what's in its file


static func _numbers(who: String) -> Dictionary:
	if not _at.has(who):
		_at[who] = JSON.parse_string(FileAccess.get_file_as_string(FILES[who]))
	return _at[who]


## Does this model have second evolutions? (parts: its parts by name)
static func on(parts: Dictionary) -> bool:
	return parts.has("Studs") or parts.has("Evo_power_Armor") or parts.has("Evo_power_Shell") or parts.has("Evo_power_Helmet") or parts.has("Evo_power_Mane")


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


## How far its body reaches: [to the side, front, back] (on the model; a blob's and a swim dino's say how high as well).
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


## Does its head move as it leans (a swim dino's, run dino's or flyno's, on its neck), instead of changing shape?
static func moves_head(who: String) -> bool:
	return who == "swim_dino" or who == "run_dino" or who == "flyno"


## How far a swim dino's, run dino's or flyno's head is from where it is today, curled up this much (0 to 1) and tipped on its neck
## by `tip`: its face, hats and glasses and a dragon's horns go along.
static func head(who: String, lean: Dictionary, curled := 0.0, tip := 0.0) -> Vector3:
	if lean.is_empty() or not moves_head(who):
		return Vector3.ZERO
	var out := _go(who, lean, "head")
	if curled > 0.0:
		out = out.lerp(_go(who, lean, "nap"), curled)
	if tip != 0.0:   # (Swim's long neck swings from low down, so its head goes further)
		var far := _go(who, lean, "lever")
		out += (Basis(Vector3.RIGHT, tip) * far - far) * (1.0 - curled)
	return out


## How far a run dino's little hands are from where they are today.
static func hands(who: String, lean: Dictionary) -> Vector3:
	return (_go(who, lean, "LegFL") + _go(who, lean, "LegFR")) * 0.5 if who == "run_dino" and not lean.is_empty() else Vector3.ZERO


## Asleep, how far a run dino's arms fold in (left, right; 1: as far as today's): its head lies on the right one.
static func fold(who: String, lean: Dictionary) -> Vector2:
	var out := Vector2.ONE
	if who == "run_dino":
		for k: String in lean:
			var a: Array = _numbers(who)[k].fold
			out += (Vector2(a[0], a[1]) - Vector2.ONE) * lean[k]
	return out


## Moves what it wears on its head (`by`: from `head`).
static func move_hats(meshes: Array[MeshInstance3D], by: Vector3) -> void:
	for mi in meshes:
		if is_instance_valid(mi) and mi.visible and _on_head(mi):
			if not mi.has_meta("sits"):
				mi.set_meta("sits", mi.position)
			mi.position = mi.get_meta("sits") + by


static func _on_head(mi: MeshInstance3D) -> bool:
	if mi.has_meta("ride"):   # (it goes along by itself: Gear.ride)
		return false
	if not mi.has_meta("on_head"):
		var n := String(mi.name)
		var hat := n.begins_with("DgHorn") or n.begins_with("DgBud") or n.begins_with("DgWhisker") or n.begins_with("DgFin")
		if n.begins_with("Acc_"):
			for kind in Tune.ACCESSORIES:
				if "Acc_" + Gear.mesh_of(kind) == n:
					hat = Tune.ACCESSORIES[kind].slot in ["head", "face"]
					break
		mi.set_meta("on_head", hat)
	return mi.get_meta("on_head")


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
		elif who != "triceratops" and n == "Tail":
			by[n] = _go(who, lean, "tail")
			rest[n] = Transform3D(rest[n].basis, base[n].origin + by[n])
		elif who == "triceratops" and (n.begins_with("Eye") or n.begins_with("Squint")):   # (a blob's face stays as it is)
			rest[n] = Transform3D(rest[n].basis, base[n].origin + _go(who, lean, "EyeL" if n.ends_with("L") else "EyeR"))
		elif moves_head(who) and Grown.FACE.any(func(q): return n.begins_with(q)):
			by[n] = _go(who, lean, "head")
			rest[n] = Transform3D(rest[n].basis, base[n].origin + by[n])
			if parts.has(n):
				shape(parts[n], lean)   # (a mouth, along a run dino's longer snout)
		elif n.begins_with("Wing"):
			var side := -1.0 if n.begins_with("WingL") else 1.0
			by[n] = _go(who, lean, n.left(5))
			if parts.has("Evo_power_Shell") and parts["Evo_power_Shell"].has_meta("covered") and lean.has("power"):   # (its shell's put away: they're back on its shoulders)
				var a: Array = _numbers(who).power["Bare" + n[4]]
				var b: Array = _numbers(who).power[n.left(5)]
				by[n] += Vector3(a[0] - b[0], a[1] - b[1], a[2] - b[2]) * lean.power
			var up := Vector3(side * 0.52, 0.86, 0.0).normalized()   # (how wings stand: make_models.py wing_place)
			var back := Vector3(side * 0.16, 0.0, -1.0)
			back = (back - up * back.dot(up)).normalized()
			var size := 1.0
			for k: String in lean:
				size += (float(_numbers(who)[k].wing_size) - 1.0) * lean[k]
			if n.ends_with("_dragon") and (who == "blob" or who == "flyno"):
				size = 1.0 + (size - 1.0) * DRAGON_WINGS
			elif who == "flyno":   # (its own have a shape for each: longer, taller, swept back)
				size = 1.0
				shape(parts[n], lean)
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
	if mi.has_meta("tuck"):
		mi.set_meta("curled", curled)
		_press(mi, lean)


static func swing(mi: Node, lean: Dictionary, a: float, b := 0.0) -> void:
	_set_all(mi, lean, "_swing", a)
	if lean.has("swim"):
		_set_all(mi, lean, "_swingb", b)   # (…and the swing_b shape's: Swim's long neck)


static func _set_all(mi: Node, lean: Dictionary, what: String, by: float) -> void:
	if mi is MeshInstance3D and mi.mesh:
		if mi.name == "Ruff":
			var all := 0.0
			for k: String in lean:
				all += lean[k]
			by *= minf(1.0 / RUFF_GONE, 1.0 / maxf(all, 0.001))
			if mi.get_meta("tuck", "") == "tuck":   # (folded over a collar it stays whole till the new mane takes its place there: shrinking, it was a few loose scraps)
				by = 0.0
			elif what == "":
				mi.set_meta("left", maxf(0.0, 1.0 - all / RUFF_GONE))
		var own := String(mi.name).get_slice("_", 1) if mi.name in FULL_SOON else ""
		for k: String in KEYS:
			var i: int = mi.find_blend_shape_by_name("lean_" + k + what)
			if i >= 0:
				Look.shape(mi, i, (_soon_full(lean, k) if k == own else float(lean.get(k, 0.0))) * by)


## How far a flyno's new mane has grown in: sooner than the rest, so its chest is never half bare.
static func _soon_full(lean: Dictionary, k: String) -> float:
	return pow(float(lean.get(k, 0.0)), 0.6)


## What it wears and grows (dragon parts too), for how it leans and how far it's curled up.
static func wear(who: String, meshes: Array[MeshInstance3D], lean: Dictionary, curled: float) -> void:
	for mi in meshes:
		if not is_instance_valid(mi) or not mi.mesh:
			continue
		shape(mi, lean)
		curl(mi, lean, curled)
		if mi.name == "Acc_snail_shell" and who != "blob":   # (a hard thing: it only moves)
			if not mi.has_meta("sits"):
				mi.set_meta("sits", mi.position)
			mi.position = mi.get_meta("sits") + _go(who, lean, "shell")
		if mi.name.begins_with("Acc_") and mi.visible and not mi.has_meta("ride"):
			Look.param(mi, "sole", -mi.position.y - lift(who, lean), true)


## The skin's own: what comes and goes as it leans. high: where the part rests; grown: how far
## a blob has stretched out.
static func skin(who: String, mi: MeshInstance3D, lean: Dictionary, high: float, grown := 1.0) -> void:
	if who == "blob":
		_blob_skin(mi, lean, high, grown)
	elif moves_head(who):
		_neck_skin(who, mi, lean, high)
	# (A triceratops: the webbing between its spines and toes is there as it leans toward Swim,
	# the scales on its frill only if it leans toward Power.)
	elif mi.name == "Studs":
		mi.visible = float(lean.get("power", 0.0)) > 0.02
		# (Half grown, they're the color of the rim they come out of; later only their tips are.)
		Look.param(mi, "accent_in", lerpf(-6.0, 0.0, smoothstep(0.6, 1.0, float(lean.get("power", 0.0)))))
	elif mi.name == "Body" or mi.name.begins_with("Leg"):
		Look.param(mi, "grown", smoothstep(0.1, 0.8, float(lean.get("swim", 0.0))))
		var low := -high - lift(who, lean)   # (its ink line knows where the grass is)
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


## A swim dino's, run dino's or flyno's: the parts it has grown show, and its speckles make way for Swim's dots, Run's stripes or Power's
## shell (a run dino's for its feathers too). Power's helmet has an ink line round its rim, like a hat. A flyno's plain chest
## goes once its new mane covers it, its tail gets rings (Run), its wings colored tips (Fly), and the pale patch above Power's and Run's manes goes.
static func _neck_skin(who: String, mi: MeshInstance3D, lean: Dictionary, high: float) -> void:
	var n := String(mi.name)
	var on_it := mi.get_parent() as MeshInstance3D   # (the ones on its tail)
	if n.begins_with("Evo_"):
		mi.lod_bias = FINE
		mi.visible = float(lean.get(n.get_slice("_", 1), 0.0)) > float(SHOWS_LATER.get(n, SHOWS_FROM) if who != "swim_dino" else SHOWS_FROM) and not mi.has_meta("covered")
		if n in MANES:
			_show_mane(mi, lean)
		if (who == "run_dino" or who == "flyno") and n != "Evo_power_Helmet":
			var big := clampf(float(lean.get(n.get_slice("_", 1), 0.0)) / LINE_GROWS, 0.0, 1.0)
			Look.param(mi, "most", 100.0 if big >= 1.0 else big * LINE_THICK, true)
		if n == "Evo_power_Helmet":
			var much: float = lean.get("power", 0.0)
			var line := smoothstep(RIM_FROM[0], RIM_FROM[1], much)
			Look.param(mi, "depth_push", lerpf(Look.DINO_LINE_PUSH, RIM_LINE[0], line), true)   # (at first only round the outside of its head, then all along the rim)
			Look.param(mi, "push_widths", RIM_LINE[1] if line >= 1.0 else 0.0, true)
			Look.param(mi, "accent_in", 0.99 * (1.0 - smoothstep(0.3, 0.7, much)))   # (…and its top takes its color as it rises)
	elif n == "Body":
		Look.param(mi, "fades", minf(1.0, 1.4 * (float(lean.get("swim", 0.0)) + float(lean.get("run", 0.0)) + float(lean.get("power", 0.0)) + (float(lean.get("fly", 0.0)) if who == "run_dino" else 0.0))))
		Look.param(mi, "later", Vector2(_soon(lean, "swim"), _soon(lean, "run")))
	if who == "flyno":
		if n == "Body":
			Look.param(mi, "bib_off", smoothstep(0.05, 0.4, float(lean.get("power", 0.0)) + float(lean.get("run", 0.0))))
		elif n == "Tail":
			var ringed := _soon(lean, "run")
			Look.param(mi, "rings", ringed)
			Look.param(mi, "accent_in", 0.99 * ringed)   # (…in place of its fade and band)
			Look.param(mi, "band_wide", maxf(0.01, 1.0 - ringed))
		elif n.begins_with("Wing"):
			Look.param(mi, "later", Vector2(_soon(lean, "fly"), 0.0))
		elif n == "Ruff":
			var all := 0.0
			for k: String in lean:
				all += lean[k]
			mi.visible = not KEYS.any(func(k): return float(lean.get(k, 0.0)) > TUCKS_FROM[k]) if mi.get_meta("tuck", "") == "tuck" else all < RUFF_GONE
			mi.remove_meta("tucked")
	if who == "run_dino" and n.begins_with("LegB"):   # (long legs would stretch the band round its ankles)
		Look.param(mi, "band_wide", lerpf(1.0, LONG_LEGS, clampf(float(lean.get("run", 0.0)) + float(lean.get("fly", 0.0)), 0.0, 1.0)))
	if n == "Body" or n.begins_with("Leg") or n.begins_with("Evo_"):
		Look.param(mi, "sole", -high - (on_it.position.y if on_it else 0.0) - lift(who, lean), true)


static func _soon(lean: Dictionary, k: String) -> float:
	return smoothstep(0.05, 0.7, float(lean.get(k, 0.0)))


## The parts of its own that sit on the body: they take its curl and swing, like what it wears.
static func on_body(parts: Dictionary) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: String in parts:
		if n == "Studs" or n.begins_with("Evo_") and not parts[n].get_parent() is MeshInstance3D:
			out.append(parts[n])
	return out


## What it has grown makes way for what it's wearing in the same spot.
static func make_room(parts: Dictionary, worn: Dictionary, d: DinoData) -> void:
	if d.species == "triceratops":
		return
	var back: bool = worn.get("back", "") != ""                                   # a shell…
	var spines: bool = d.dragon_look("spines") != "" and not back                 # …a dragon's spines down its back…
	var ball: bool = d.dragon_look("tail") != ""                                  # …or its own kind of tail
	var hat := String(worn.get("head", "")).get_slice(":", 0)
	var hood := hat in ["winter_hat", "flying_cap"]   # (they go right over a run dino's crests, tuft or helmet)
	var low := hood or hat in ["straw_hat", "propeller_cap", "toadstool", "flower_crown"]   # (…these where its helmet is…)
	var over := hood or hat in ["straw_hat", "propeller_cap", "toadstool", "top_hat", "little_crown"]   # (…and these between its crests)
	var on := String(worn.get("body", "")).get_slice(":", 0)
	var behind := String(worn.get("back", "")).get_slice(":", 0)
	var round_it: bool = on in ["tutu", "swim_ring"]   # (they go right round where a swim dino's shell is)
	var top := low and hat != "flower_crown" or hat in ["party_hat", "lily_pad", "top_hat", "little_crown"]   # (these sit where the middle of a flyno's crest is)
	var hide := {"Evo_swim_Sail": back or spines, "Evo_power_Armor": back, "Evo_power_ArmorFront": back or worn.get("body", "") != "", "Evo_swim_TailSail": ball and spines,
		"Evo_power_Shell": back or round_it, "Evo_run_BackFin": back or spines, "Evo_swim_TailFin": ball and spines,
		"Evo_swim_BackFin": back or spines, "Evo_power_Bumps": back or spines, "Evo_fly_Tuft": hood, "Evo_run_Crests": over, "Evo_power_Helmet": low, "Evo_power_Knobs": low,
		"Evo_swim_SailTop": top, "Evo_run_MohawkTop": top, "Evo_power_Crown": top, "Evo_swim_Ears": hood or hat in ["earmuffs", "headphones"], "Evo_swim_Whiskers": d.dragon_look("horns") == "golden",
		"Evo_run_Mohawk": back or spines, "Evo_power_Plates": back or spines, "Evo_run_TailFuzz": ball and spines, "Evo_power_TailPlates": ball and spines or behind in ["hero_cape", "back_bow"],
		"Evo_power_BootBL": on == "overalls", "Evo_power_BootBR": on == "overalls"}
	for n: String in MANES:
		if parts.has(n):
			tuck(parts[n], worn)
	for n: String in hide:
		if parts.has(n):
			if hide[n]:
				parts[n].set_meta("covered", true)
				parts[n].visible = false
			else:
				parts[n].remove_meta("covered")


## Its mane as it leans: under a bandana, or tucked into a sweater (all inside, till there's enough of it: the plain chest stays till then).
static func _show_mane(mane: MeshInstance3D, lean: Dictionary) -> void:
	var k := String(mane.name).get_slice("_", 1)
	var much := float(lean.get(k, 0.0))
	mane.visible = much > (TUCKS_FROM[k] if mane.get_meta("tuck", "") == "tuck" else float(SHOWS_LATER.get(String(mane.name), SHOWS_FROM)))
	mane.remove_meta("tucked")   # (asleep, Gear.nap puts it away again)
	if mane.has_meta("tuck"):
		_press(mane, lean)


## How far its mane is pressed down (its "tuck" says which way). A plain chest ("Ruff"): as much of it as is left.
static func _press(mane: MeshInstance3D, lean: Dictionary) -> void:
	var how: String = mane.get_meta("tuck")
	var much: float = (1.0 if how == "tuck" else mane.get_meta("left", 1.0)) if mane.name == "Ruff" else _soon_full(lean, String(mane.name).get_slice("_", 1))
	if how == "band":   # (asleep, it fluffs up over a thin band again)
		much *= 1.0 - float(mane.get_meta("curled", 0.0))
	Look.shape(mane, mane.find_blend_shape_by_name(how), much)


## The plain one's, curled up this much: a thin band lets it fluff up again.
static func press_ruff(ruff: MeshInstance3D, curled: float) -> void:
	if ruff.has_meta("tuck"):
		ruff.set_meta("curled", curled)
		_press(ruff, {})


## A flyno's chest mane, or a plain one's fluffy chest, makes room for clothes (tools/tuck_manes.py makes these shapes): pressed down only right under a
## bandana ("kerchief") or a scarf, bowtie or cape ("band"), and in a sweater its top row folds out over the collar ("tuck").
static func tuck(mane: MeshInstance3D, worn: Dictionary) -> void:
	var neck: String = worn.get("neck", "")
	var on := String(worn.get("body", "")).get_slice(":", 0)
	var dressed: bool = on != "" and not on in Gear.CHEST_FREE
	var how := ""
	if dressed:
		how = "tuck" if neck == "" else "flat"
	elif neck != "":
		how = "kerchief" if Gear.kind_of(neck).contains("bandana") else "band"
	elif String(worn.get("back", "")).begins_with("hero_cape"):
		how = "band"
	var was: String = mane.get_meta("tuck", "")
	if was != "" and was != how:
		Look.shape(mane, mane.find_blend_shape_by_name(was), 0.0)
	if how != "":
		mane.set_meta("tuck", how)
	else:
		mane.remove_meta("tuck")
	if dressed or neck != "":   # (asleep it's all inside, or makes way for a sleeping bandana, cut from the skin)
		mane.set_meta("under", dressed or not Gear.kind_of(neck).contains("bowtie"))
	else:
		mane.remove_meta("under")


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


## The same for only its underside: what's within `high` of its lowest point (quick, even for a whole body).
static func underside(mi: MeshInstance3D, lean: Dictionary, high: float) -> PackedVector3Array:
	var was: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var low := mi.mesh.get_aabb().end.y
	for v in was:
		low = minf(low, v.y)
	var which := PackedInt32Array()
	var out := PackedVector3Array()
	for i in was.size():
		if was[i].y < low + high:
			which.append(i)
			out.append(was[i])
	var shapes: Array = mi.mesh.surface_get_blend_shape_arrays(0) if not lean.is_empty() else []
	for i in shapes.size():
		var k := String(mi.mesh.get_blend_shape_name(i)).trim_prefix("lean_")
		if lean.has(k):
			var to: PackedVector3Array = shapes[i][Mesh.ARRAY_VERTEX]
			for j in which.size():
				out[j] += (to[which[j]] - was[which[j]]) * lean[k]
	return out


## Its sleepy curl (Tune.CURL's names): longer legs have further to lie down.
static func lie(who: String, c: Dictionary, lean: Dictionary) -> Dictionary:
	var out := c.duplicate()
	out.SINK = c.SINK + lift(who, lean)
	return out
