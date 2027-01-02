class_name Plant
extends Node3D
## A fruit tree or berry bush. It starts as a seed and grows up in a few stages
## (Tune.PLANT_STAGES; "age", in seconds, is saved until it's grown). Grown, each
## spot on it is empty (null), growing (0 to 1) or ripe (1). A picked spot buds
## again after a while and ripens slowly. 1 in 12 ripen huge. It all goes on
## while the game is closed, too.
## Dug in with the shovel ("dug", saved) it grows a little faster, and watered
## ("wet", until its next stage) a lot (Tune.TOOLS, garden_tool.gd).
## Plants are decor too: bought in the garden shop, moved by holding them.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var entry: Dictionary     # its saved decor entry (id, x, z, shape, size, and age, or growth and huge)
var info: Dictionary
var stage := {}           # how far it's grown (one of Tune.PLANT_STAGES)
var growth := []          # per spot: null, or 0..1
var huge := []            # per spot: ripened huge?
var _spots: Array[Node3D] = []
var _fruit: Array = []    # per spot: the fruit's model (or null)
var _shake := 0.0
var _model: Node3D
var _shadow: Node3D
var _damp: Node3D         # a dark patch of wet ground (where there's no heap of earth to turn dark)
var _tap: CollisionShape3D
var _t := 0.0
var _lifted := false


# ---- What they're called in the Shop and in your things ----
# Your apple seeds, saplings and trees are each kept as a kind of their own:
# "apple_tree:seed", "apple_tree:sapling", "apple_tree" (grown). Any other
# decoration's kind is just its id.

static func kind_of(e: Dictionary) -> String:
	var at := stage_of(e)
	return e.id if at.is_empty() or at.id == "" else "%s:%s" % [e.id, at.id]


static func id_of(kind: String) -> String:
	return kind.get_slice(":", 0)


## The kind you can buy: a plant's seed.
static func for_sale(id: String) -> String:
	return id + ":seed" if Tune.DECOR[id].has("plant") else id


## A new one, just bought.
static func fresh(kind: String) -> Dictionary:
	return {"id": id_of(kind), "age": 0.0} if kind.ends_with(":seed") else {"id": kind}


static func called(kind: String) -> String:
	var cat: Dictionary = Tune.DECOR[id_of(kind)]
	if not cat.has("plant"):
		return cat.label
	for s in Tune.PLANT_STAGES[cat.plant]:
		if s.id == (kind.get_slice(":", 1) if ":" in kind else ""):
			var n: String = s.called % cat.fruit
			return n.left(1).to_upper() + n.substr(1)
	return cat.label


## What one costs (0: not for sale, like a tree that's already grown).
static func price_of(kind: String) -> int:
	var id := id_of(kind)
	return int(Tune.DECOR[id].get("price", 0)) if kind == for_sale(id) else 0


static func about(kind: String) -> String:
	var cat: Dictionary = Tune.DECOR[id_of(kind)]
	if not kind.ends_with(":seed"):
		return cat.get("about", "")
	return "Grows into a%s in about %d minutes." % [("n " if cat.fruit == "apple" else " ") + String(cat.label).to_lower(), roundi(Tune.PLANT_STAGES[cat.plant][-1].from / 60.0 / (Tune.TOOLS.shovel.faster if Game.has_tool("shovel") else 1.0))]


## How far a saved plant has grown ({} if it isn't a plant).
static func stage_of(e: Dictionary) -> Dictionary:
	var cat: Dictionary = Tune.DECOR.get(e.get("id", ""), {})
	if not cat.has("plant"):
		return {}
	var all: Array = Tune.PLANT_STAGES[cat.plant]
	if not e.has("age"):
		return all[-1]
	var at: Dictionary = all[0]
	for s in all:
		if float(e.age) >= s.from:
			at = s
	return at


func setup(e: Dictionary) -> void:
	entry = e
	var cat: Dictionary = Tune.DECOR[e.id]
	info = {"model": e.id, "fruit": cat.fruit, "kind": cat.plant}
	name = info.model
	position = Vector3(float(e.x), 0, float(e.z))
	rotation.y = float(e.get("rot", 0.0))
	_settle_on()
	var body := StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	_tap = CollisionShape3D.new()
	body.add_child(_tap)
	add_child(body)
	_build()


## Puts up its model, shadow and fruit for how far it's grown.
func _build() -> void:
	for old in [_model, _shadow, _damp]:
		if old:
			remove_child(old)
			old.queue_free()
	_damp = null
	stage = stage_of(entry)
	_model = load("res://models/%s%s.glb" % [info.model, entry.shape if grown() else "_" + String(stage.id)]).instantiate()
	_model.scale = Vector3.ONE * float(entry.size)
	add_child(_model)
	Look.dress_plant(_model)
	Look.garden_dress(_model)   # (fruit are added later, so they stay as they are)
	_shadow = Look.contact_shadow(stage.get("shadow", Tune.SHADOW.TREE if is_tree() else Tune.SHADOW.BUSH))
	add_child(_shadow)
	_spots.clear()
	for n in _model.find_children("Spot_*", "", true, false):
		_spots.append(n)
	_spots.sort_custom(func(a, b): return a.name < b.name)
	var n := _spots.size()
	var g: Array = entry.get("growth", [])
	growth = g.duplicate() if g.size() == n else range(n).map(func(_i): return 1.0)
	var h: Array = entry.get("huge", [])
	huge = h.duplicate() if h.size() == n else range(n).map(func(_i): return false)
	_fruit.clear()
	_fruit.resize(n)
	var r: float = stage.tap[0]
	var tall: float = stage.tap[1]
	if tall > r * 2.0:
		var cap := CapsuleShape3D.new()
		cap.radius = r
		cap.height = tall
		_tap.shape = cap
		_tap.position = Vector3(0, tall * 0.5, 0)
	else:
		var sph := SphereShape3D.new()
		sph.radius = r
		_tap.shape = sph
		_tap.position = Vector3(0, tall - r, 0)
	for m in ["box", "fade"]:   # (measured and faded anew: garden._fade_around_focus)
		if has_meta(m):
			remove_meta(m)
	if entry.has("wet"):
		_dampen(1.0)
	_redraw()


## The shape and size it has for good (saved with it): the shape its garden has
## fewest of. Saves from before trees had shapes get theirs here too.
func _settle_on() -> void:
	var shapes: Array = Tune.PLANT_SHAPES[info.kind]
	if not entry.get("shape") in shapes:
		var start := absi(hash("%s %s" % [Game.garden_id, info.kind]))
		var seen := shapes.map(func(s): return Game.decor.filter(func(o): return o.get("shape") == s and Tune.DECOR.get(o.get("id", ""), {}).get("plant") == info.kind).size())
		var best := 0
		for i in shapes.size():
			var k := (start + i) % shapes.size()
			if i == 0 or seen[k] < seen[best]:
				best = k
		entry.shape = shapes[best]
	var sizes: Array = Tune.PLANT_SHAPES.SIZES
	if not entry.get("size") is float or entry.size < sizes[0] or entry.size > sizes[1]:
		entry.size = snappedf(randf_range(sizes[0], sizes[1]), 0.01)


func is_tree() -> bool:
	return info.kind == "tree"


func grown() -> bool:
	return stage.id == ""


## Big enough to hide behind.
func is_big() -> bool:
	return stage.id in ["", "young"]


## Minutes until it's grown.
func minutes_left() -> int:
	var age: float = entry.get("age", INF)
	var next := _next_from(age)
	var all: float = (next - age) / pace() + (Tune.PLANT_STAGES[info.kind][-1].from - next) / pace(false) if age < INF else 0.0
	return maxi(1, ceili(all / 60.0))


## How many times as fast as usual it grows (until its next stage, if it's been watered).
func pace(wet: bool = entry.has("wet")) -> float:
	return (Tune.PLANT_STAGES.FAST if Game.fast_grow else 1.0) * (Tune.TOOLS.shovel.faster if entry.has("dug") else 1.0) * (Tune.TOOLS.watering_can.faster if wet else 1.0)


## When its next stage begins.
func _next_from(age: float) -> float:
	for s in Tune.PLANT_STAGES[info.kind]:
		if s.from > age:
			return s.from
	return age


# ---- Looked after with the shovel and the watering can ----

## Planted: if you have the shovel, it digs it in.
func dig_in() -> void:
	if grown() or not Game.has_tool("shovel"):
		return
	entry["dug"] = true
	var size := _model.scale
	_model.scale = size * 0.55
	GardenTool.use("shovel", self).dig(func():
		if is_instance_valid(self) and is_instance_valid(_model):
			_model.create_tween().tween_property(_model, "scale", size, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func thirsty() -> bool:
	return not grown() and not entry.has("wet") and Game.has_tool("watering_can")


## The can gives it a good sprinkle, and it grows faster until its next stage.
func water() -> void:
	if not thirsty():
		return
	entry["wet"] = true
	var can := GardenTool.use("watering_can", self)
	can.pour(func():
		if not is_instance_valid(self) or not is_inside_tree() or not entry.has("wet"):
			return
		create_tween().tween_method(_dampen, 0.0, 1.0, 0.6)
		_stretch())


## Up it stretches, happy.
func _stretch() -> void:
	var size := Vector3.ONE * float(entry.size)
	var tw := _model.create_tween()
	tw.tween_property(_model, "scale", size * Vector3(1.07, 0.88, 1.07), 0.16).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_model, "scale", size * Vector3(0.96, 1.10, 0.96), 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_model, "scale", size, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---- …and by the dinos (plant_care.gd) ----

## A dino's been good to it: it grows a little there and then, if it hasn't
## just been looked after. True if it did.
func cared_for() -> bool:
	if grown() or just_cared_for():
		return false
	entry["cared"] = Time.get_unix_time_from_system()
	var was: String = stage.id
	grow(Tune.CARE.GROWS_S)
	if stage.id == was:   # (a new stage makes a show of its own)
		_stretch()
		Sfx.play("pop", 1.3)
		get_parent().float_text(self, "✨", Color("#ffd166"))
	return true


func just_cared_for() -> bool:
	var ago: float = Time.get_unix_time_from_system() - float(entry.get("cared", 0.0))
	return ago >= 0.0 and ago < Tune.CARE.GAP_S


## It leans a little to one side and back (-1 or 1): somebody's singing.
func sway(to: float) -> void:
	var tw := _model.create_tween()
	tw.tween_property(_model, "rotation:z", 0.07 * to, 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_model, "rotation:z", 0.0, 0.4).set_trans(Tween.TRANS_SINE)


## The earth round it is this wet (0 dry … 1).
func _dampen(k: float) -> void:
	if not entry.has("wet"):
		k = 0.0
	var soil := _model.find_child("Soil", true, false) as MeshInstance3D
	if soil:
		Look.param(soil, "albedo", Color.WHITE.lerp(Tune.TOOLS.WET, k))
	elif _damp == null and k > 0.0:
		_damp = Look.contact_shadow(0.72, 0.5)
		add_child(_damp)


func fruit_id() -> String:
	return info.fruit


func ripe_count() -> int:
	return growth.filter(func(g): return g != null and g >= 1.0).size()


## Where a dino stands to bash or forage it (the side facing `from`).
func front_spot(from: Vector3) -> Vector3:
	var reach := 1.08 if is_tree() else 1.0
	var dir := Vector3(from.x - position.x, 0, from.z - position.z)
	if dir.length() < 0.1:
		dir = Vector3.BACK
	dir = dir.normalized()
	var spot := position + dir.normalized() * reach
	if GardenMap.in_water(spot, 0.3) or not GardenMap.on_lawn(spot):
		spot = GardenMap.nearest_dry(spot)
		if GardenMap.side(spot) != GardenMap.side(position):   # (not across the river from it)
			spot = GardenMap.lawn_edge_near(position)
	return spot


## How much of the ground it takes up now.
func radius() -> float:
	return stage.get("room", space())


## How much room it needs once it's grown.
func space() -> float:
	return Tune.DECOR[entry.id].radius


## Picked up to be moved: lifted and wobbling (or set back down).
func set_lifted(on: bool) -> void:
	_lifted = on
	if not on:
		_model.position.y = 0.0


func move_to(p: Vector3) -> void:
	position = Vector3(p.x, 0, p.z)
	entry.x = snappedf(p.x, 0.01)
	entry.z = snappedf(p.z, 0.01)


## Grows it by some seconds: up to its full size first, and then every spot's
## fruit (the prototype's growFruit). `seen`: you're there to see it.
func grow(seconds: float, seen := true) -> void:
	if entry.has("age"):
		seconds = _grow_up(seconds, seen)
	var changed := false
	for i in growth.size():
		var g = growth[i]
		var left := seconds
		if g == null:
			# Buds come at random times, about BUD_SECONDS apart.
			var wait := -log(1.0 - randf()) * Tune.FRUIT_GROWTH.BUD_SECONDS
			if wait > left:
				continue
			left -= wait
			g = 0.0
			changed = true
		if g >= 1.0:
			continue
		var grown := minf(1.0, g + left / Tune.FRUIT_GROWTH.RIPEN_SECONDS)
		if grown >= 1.0:
			huge[i] = randf() < Tune.HUGE.CHANCE
		if floori(grown * 8) != floori(g * 8):
			changed = true
		growth[i] = grown
	if changed:
		_redraw()


## Returns the seconds left over once it's grown.
func _grow_up(seconds: float, seen: bool) -> float:
	var left := seconds
	while left > 0.0 and not stage_of(entry).id == "":   # (a stage at a time: water only lasts until the next)
		var next := _next_from(float(entry.age))
		var need := (next - float(entry.age)) / pace()
		if left < need:
			entry.age = float(entry.age) + left * pace()
			left = 0.0
		else:
			entry.age = next
			entry.erase("wet")
			left -= need
	var at := stage_of(entry)
	if at.id == stage.id:
		return 0.0
	if at.id == "":
		entry.erase("age")
		entry.erase("dug")
		entry.erase("cared")
		var spots := 5 if is_tree() else 3
		entry.growth = range(spots).map(func(_i): return randf() * Tune.PLANT_STAGES.FIRST_FRUIT)
		entry.huge = range(spots).map(func(_i): return false)
	get_parent()._untold.append_array(Book.grown(entry.id, at.id))
	_build()
	if seen:
		_show_off()
	return left


## It's just grown a stage while you're there: up it pops, and a dino may come and see.
func _show_off() -> void:
	var size := _model.scale
	_model.scale = size * 0.6
	_model.create_tween().tween_property(_model, "scale", size, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("level" if grown() else "hop")
	var garden := get_parent()
	garden.float_text(self, "✨", Color("#ffd166"))
	if self in [garden.picked_item, garden._hover_node]:
		garden._set_glow(self, true)
	var what := called(kind_of(entry)).to_lower()
	var a := ("an " if what[0] in "aeiou" else "a ") + what
	if grown():
		Game.say("The %s is all grown up! Its first fruit are on the way. 🎉" % what)
		Snaps.take(garden, "tree", [self], Tune.BOOK.MOMENTS.tree.say % what, 1.2, 4.2 if is_tree() else 1.9)
	else:
		Game.say(("Look, %s is coming up! 🌱" if stage.id == "sprout" else "It's %s now! 🌿") % a)
	await get_tree().create_timer(Tune.PLANT_STAGES.LOOK_S).timeout
	if is_instance_valid(self) and is_inside_tree() and not _lifted:
		garden.nature.placed(self)


## Picks up to `n` ripe fruit off it. Returns [fruit id, world position] pairs.
func take_ripe(n: int) -> Array:
	var out := []
	for i in growth.size():
		if out.size() >= n:
			break
		if growth[i] != null and growth[i] >= 1.0:
			var id: String = Game.huge_id(fruit_id()) if huge[i] else fruit_id()
			out.append([id, _spots[i].global_position])
			growth[i] = null
			huge[i] = false
	_redraw()
	return out


## Picks the ripe fruit nearest to `from` off it: [fruit id, world position], or [] if none is ripe.
func pick(from: Vector3) -> Array:
	var best := -1
	for i in growth.size():
		if growth[i] != null and growth[i] >= 1.0 and (best < 0 or _spots[i].global_position.distance_to(from) < _spots[best].global_position.distance_to(from)):
			best = i
	if best < 0:
		return []
	var out := [Game.huge_id(fruit_id()) if huge[best] else fruit_id(), _spots[best].global_position]
	growth[best] = null
	huge[best] = false
	_redraw()
	return out


func shake() -> void:
	_shake = 1.0


func save_state() -> Dictionary:
	if grown():
		entry.growth = growth
		entry.huge = huge
	return entry


func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.0:
		if not (_lifted and entry.has("age")):   # (it only grows in the ground)
			grow(_t)
		_t = 0.0
	if _lifted:
		_model.position.y = 0.4 + sin(Time.get_ticks_msec() / 120.0) * 0.06
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.0)
		_model.rotation.z = sin(_shake * 40.0) * 0.04 * _shake
		_model.rotation.x = cos(_shake * 33.0) * 0.02 * _shake


## Shows each spot's fruit: smaller and greener while growing.
func _redraw() -> void:
	for i in _spots.size():
		var g = growth[i]
		if g == null:
			if _fruit[i]:
				_fruit[i].queue_free()
				_fruit[i] = null
			continue
		var ripe: bool = g >= 1.0
		var is_huge: bool = ripe and huge[i]
		if _fruit[i] and _fruit[i].get_meta("huge", false) != is_huge:
			_fruit[i].queue_free()
			_fruit[i] = null
		if not _fruit[i]:
			_fruit[i] = FruitLook.make(fruit_id(), is_huge)
			_fruit[i].set_meta("huge", is_huge)
			_spots[i].add_child(_fruit[i])
		var size: float = 0.3 + 0.7 * g
		_fruit[i].scale = Vector3.ONE * size * (1.6 if is_tree() else 1.3)
		FruitLook.set_unripe(_fruit[i], 0.0 if ripe else clampf(1.3 * (1.0 - g), 0.15, 0.94))
