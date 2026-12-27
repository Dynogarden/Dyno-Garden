class_name Dragon
extends RefCounted
## The dragon parts a dino has grown from dragonfruit (Tune.DRAGON,
## DinoData.dragon): horns, spines, a tail tip and wings, each in the look
## of the fruit that grew it (so looks can be mixed). The models come from
## tools/make_dragons.py, one file per look and dino, loaded only when
## worn. Used by the garden's dinos (dino.gd) and by racers (racer.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var keyed: Array[MeshInstance3D] = []   # parts on the body: they take its shapes (Gear.set_shape)
var skins: Array[MeshInstance3D] = []   # parts in the dino's own color (the wings' bones)
var wings := false                      # it has "WingL_dragon" / "WingR_dragon" now
var wing_size := 1.0


## Which model parts belong to each grown part.
static func part_of(n: String) -> String:
	if n.begins_with("DgHorn") or n.begins_with("DgWhisker") or n.begins_with("DgBud"):
		return "horns"
	if n.begins_with("Dg"):
		return "spines"
	if n.begins_with("Tail"):
		return "tail"
	return "wings"


## Puts the dino's grown parts on its model, taking off any it had.
## parts / rests: the dino's own tables of model parts and where each
## rests (rests: one or more; dino.gd keeps two).
static func fit(model: Node3D, parts: Dictionary, rests: Array, d: DinoData) -> Dragon:
	var out := Dragon.new()
	_take_off(model, parts, rests)
	var by_look := {}
	for part in Tune.DRAGON.PARTS:
		var look := d.dragon_look(part)
		if look != "":
			if not by_look.has(look):
				by_look[look] = []
			by_look[look].append(part)
	if by_look.is_empty():
		return out
	var tail: Node3D = parts.get("Tail")
	for look in by_look:
		var path := "res://models/dragon_%s_%s.glb" % [look, Dino.model_name(d)]
		if not ResourceLoader.exists(path):
			continue
		var root: Node3D = load(path).instantiate()
		root.set_meta("dragon", true)
		model.add_child(root)
		for q in root.find_children("*", "Node3D", true, false):
			if not is_instance_valid(q):   # (went with the wing it was on)
				continue
			var n: Node3D = q
			if n.name in ["Dragon", "OnTail"] or String(n.name).begins_with("Wing") and not String(n.name).ends_with("_dragon"):
				continue   # (just holders; a wing's pieces go with the wing)
			var nm := String(n.name)
			var part := part_of(nm)
			var keep: bool = part in by_look[look]
			if part == "horns" and not nm.begins_with("DgWhisker"):   # little buds first
				keep = keep and (nm.begins_with("DgBud") != d.dragon_horns_grown())
			elif nm.begins_with("DgWhisker"):
				keep = keep and d.dragon_horns_grown()
			elif nm.begins_with("DgFin"):   # (earmuffs and headphones sit there)
				keep = keep and not Gear.kind_of(d.accessories.get("head", "")) in Tune.DRAGON.NO_FINS_WITH
			elif part == "spines" and d.accessories.get("back", "") != "":   # (a shell sits there)
				keep = false
			if not keep:
				n.free()
				continue
			if part == "tail" and tail:   # rides on the tail
				var at: Transform3D = rests[0]["Tail"].affine_inverse() * n.transform
				n.get_parent().remove_child(n)
				tail.add_child(n)
				n.transform = at
				n.set_meta("dragon", true)
				if nm.begins_with("TailTip") and parts.has("TailBall"):   # in the ball's place
					var plain: Node3D = parts["TailBall"]
					plain.visible = false
					n.set_meta("plain_ball", plain)
					n.set_meta("plain_rest", rests.map(func(r): return r["TailBall"]))
					_register(parts, rests, "TailBall", n)
			elif part == "wings":
				out.wings = true
				_register(parts, rests, nm, n)
		_dress(root, out)
	if tail:
		for n in tail.get_children():
			if n.has_meta("dragon"):
				_dress(n, out)
	if parts.has("HornL") and d.dragon_look("horns") != "":   # the triceratops swaps its own brow horns
		parts["HornL"].visible = false
		parts["HornR"].visible = false
	out.wing_size = d.dragon_wing_size()
	return out


static func _register(parts: Dictionary, rests: Array, key: String, n: Node3D) -> void:
	parts[key] = n
	for r in rests:
		r[key] = n.transform


static func _dress(root: Node, out: Dragon) -> void:
	for mi in Look.meshes(root):
		mi.set_meta("dragon", true)
		var n := String(mi.name)
		if n.begins_with("WingBones"):
			mi.material_override = Look.skin()
			out.skins.append(mi)
		else:
			mi.material_override = Look.scenery(0.0 if n.begins_with("WingStars") else (1.4 if n.begins_with("DgWhisker") else 2.6))
		Look.fine_line(mi)
		if n.begins_with("Dg"):
			out.keyed.append(mi)


static func _take_off(model: Node3D, parts: Dictionary, rests: Array) -> void:
	var tip: Node3D = parts.get("TailBall")
	if tip and tip.has_meta("plain_ball"):
		parts["TailBall"] = tip.get_meta("plain_ball")
		parts["TailBall"].visible = true
		var was: Array = tip.get_meta("plain_rest")
		for i in rests.size():
			rests[i]["TailBall"] = was[i]
	for side in ["L", "R"]:
		var key: String = "Wing%s_dragon" % side
		parts.erase(key)
		for r in rests:
			r.erase(key)
	for h in ["HornL", "HornR"]:
		if parts.has(h):
			parts[h].visible = true
	var old: Array[Node] = model.get_children()
	if parts.has("Tail"):
		old.append_array(parts["Tail"].get_children())
	for n in old:
		if n.has_meta("dragon"):
			n.get_parent().remove_child(n)
			n.queue_free()
