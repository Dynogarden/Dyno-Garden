class_name DinoFace
extends RefCounted
## The face a dino hatches with (DinoData.face: {"eyes", "mouth"}). Most have
## the usual round eyes and no mouth; one with a trait that really stands out
## often shows it (Tune.FACES): sleepy, always cheerful, shy or bold eyes, a
## little v or ^, a smile, a frown or a squiggle. Dinos from before there were
## faces get theirs when their save is opened, from the personality they have by
## now. {} is the usual one (the rivals and other racers). Models: tools/make_faces.py, one file per kind of
## dino, so a dino keeps its face when it evolves. Used by the garden's dinos
## (dino.gd) and by racers (racer.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const OTHER := {"caret": "vee", "frown": "smile"}   # cheered up, a frown turns into…
var beaming := false   # always-cheerful eyes: shut in a smile already, so only sleep closes them
var _mouths := {}      # the mouths it can show: name -> node
var _mouth := ""       # …its own
var _set: Callable     # the dino's own way of putting a part in place (part, turn)


## `who`: a dino from before there were faces, by its id: it always comes out
## with the same one, whichever copy of its save is opened.
static func roll(traits: Dictionary, who := "") -> Dictionary:
	var luck := RandomNumberGenerator.new()
	if who != "":
		luck.seed = hash(who)
	var F: Dictionary = Tune.FACES
	var top := 0.0
	for t in Tune.TRAITS:
		top = maxf(top, float(traits.get(t, 0.3)))
	var clear := smoothstep(F.STANDS_OUT[0], F.STANDS_OUT[1], top - _middle(traits))
	var eyes := _pick(F.EYES, traits, luck) if luck.randf() < lerpf(F.EYES_CHANCE[0], F.EYES_CHANCE[1], clear) else "round"
	var fits: Dictionary = F.MOUTHS.duplicate()
	for m in F.EYES[eyes].get("never", []):   # (beaming eyes over a frown make no sense)
		fits.erase(m)
	return {"eyes": eyes, "mouth": _pick(fits, traits, luck) if luck.randf() < lerpf(F.MOUTH_CHANCE[0], F.MOUTH_CHANCE[1], clear) else "none"}


static func _middle(traits: Dictionary) -> float:
	var sum := 0.0
	for t in Tune.TRAITS:
		sum += float(traits.get(t, 0.3))
	return sum / Tune.TRAITS.size()


## One of `kinds`, likelier the more its traits stand out from the dino's others.
static func _pick(kinds: Dictionary, traits: Dictionary, luck: RandomNumberGenerator) -> String:
	var mid := _middle(traits)
	var odds := {}
	var total := 0.0
	for k in kinds:
		var w: float = kinds[k].odds
		for t in kinds[k].get("traits", {}):
			w += kinds[k].traits[t] * maxf(0.0, float(traits.get(t, 0.3)) - mid) * Tune.FACES.LEAN
		odds[k] = w
		total += w
	var at := luck.randf() * total
	for k in odds:
		at -= odds[k]
		if at <= 0.0 and odds[k] > 0.0:
			return k
	return kinds.keys()[0]


## What's special about it, in words: "sleepy eyes and a smile" ("" for the usual face).
static func words(face: Dictionary) -> String:
	var out := []
	if face.get("eyes", "round") != "round":
		out.append(Tune.FACES.EYES[face.eyes].label)
	if face.get("mouth", "none") != "none":
		out.append(Tune.FACES.MOUTHS[face.mouth].label)
	return " and ".join(out)


## A saved face, or {} if there's none, or one this game doesn't know.
static func checked(f: Variant) -> Dictionary:
	if f is Dictionary and Tune.FACES.EYES.has(f.get("eyes", "")) and Tune.FACES.MOUTHS.has(f.get("mouth", "")):
		return {"eyes": f.eyes, "mouth": f.mouth}
	return {}


## Puts its face on its model. Its eyes take the place of the round ones in
## the dino's tables of parts, so they blink and close like any others.
static func fit(model: Node3D, parts: Dictionary, rests: Array, d: DinoData, set_part: Callable) -> DinoFace:
	var out := DinoFace.new()
	out._set = set_part
	var path := "res://models/face_%s.glb" % Dino.model_name(d)
	if d.face.is_empty() or (d.face.eyes == "round" and d.face.mouth == "none") or not ResourceLoader.exists(path):
		return out
	var root: Node3D = load(path).instantiate()
	model.add_child(root)
	out._mouth = d.face.mouth
	out.beaming = d.face.eyes == "cheerful"
	var keep := {}
	if d.face.eyes != "round":
		for side in ["L", "R"]:
			keep["Eye" + String(d.face.eyes).capitalize() + side] = "Eye" + side
	for m in [d.face.mouth, OTHER.get(d.face.mouth, "none")]:
		if m != "none":
			keep["Mouth" + String(m).capitalize()] = "Mouth_" + m
	for mi in Look.meshes(root):
		if not keep.has(String(mi.name)):
			mi.free()
			continue
		mi.material_override = Look.eye()
		var as_part: String = keep[String(mi.name)]
		if as_part.begins_with("Eye"):
			if parts.has(as_part):
				parts[as_part].visible = false
		else:
			mi.material_override = Look.flat(Color("#0d0a14"))   # (plain ink, no shine)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			out._mouths[as_part.trim_prefix("Mouth_")] = mi
		parts[as_part] = mi
		for r in rests:
			r[as_part] = mi.transform
	return out


## Every frame: its own mouth, turned up when it's happy, or none for now
## (hidden: another face is on, like the >~< one).
func show(happy: bool, hidden := false) -> void:
	var now: String = OTHER.get(_mouth, _mouth) if happy else _mouth
	for m in _mouths:
		var on: bool = m == now and not hidden
		_mouths[m].visible = on
		if on:
			_set.call("Mouth_" + m, Basis())
