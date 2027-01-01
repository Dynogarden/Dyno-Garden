class_name Plant
extends Node3D
## A fruit tree or berry bush. Each spot on it is empty (null), growing
## (0 to 1) or ripe (1). A picked spot buds again after a while and ripens
## slowly, also while the game is closed. 1 in 12 ripen huge.
## Plants are decor too: bought in the garden shop, moved by holding them.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var entry: Dictionary     # its saved decor entry (id, x, z, growth, huge)
var info: Dictionary
var growth := []          # per spot: null, or 0..1
var huge := []            # per spot: ripened huge?
var _spots: Array[Node3D] = []
var _fruit: Array = []    # per spot: the fruit's model (or null)
var _shake := 0.0
var _model: Node3D
var _t := 0.0
var _lifted := false


func setup(e: Dictionary) -> void:
	entry = e
	var cat: Dictionary = Tune.DECOR[e.id]
	info = {"model": e.id, "fruit": cat.fruit, "kind": cat.plant}
	var saved := e
	name = info.model
	position = Vector3(float(e.x), 0, float(e.z))
	rotation.y = float(e.get("rot", 0.0))
	_settle_on()
	_model = load("res://models/%s%s.glb" % [info.model, entry.shape]).instantiate()
	_model.scale = Vector3.ONE * float(entry.size)
	add_child(_model)
	Look.dress_plant(_model)
	Look.garden_dress(_model)   # (fruit are added later, so they stay as they are)
	add_child(Look.contact_shadow(Tune.SHADOW.TREE if info.kind == "tree" else Tune.SHADOW.BUSH))
	for n in _model.find_children("Spot_*", "", true, false):
		_spots.append(n)
	_spots.sort_custom(func(a, b): return a.name < b.name)
	var n := _spots.size()
	var g: Array = saved.get("growth", [])
	growth = g.duplicate() if g.size() == n else range(n).map(func(_i): return 1.0)
	var h: Array = saved.get("huge", [])
	huge = h.duplicate() if h.size() == n else range(n).map(func(_i): return false)
	_fruit.resize(n)

	var body := StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	if is_tree():
		var cap := CapsuleShape3D.new()
		cap.radius = 1.45
		cap.height = 4.2
		shape.shape = cap
		shape.position = Vector3(0, 2.1, 0)
	else:
		var sph := SphereShape3D.new()
		sph.radius = 0.95
		shape.shape = sph
		shape.position = Vector3(0, 0.5, 0)
	body.add_child(shape)
	add_child(body)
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


func fruit_id() -> String:
	return info.fruit


func ripe_count() -> int:
	return growth.filter(func(g): return g != null and g >= 1.0).size()


## Where a dino stands to bash or forage it (the side facing `from`).
func front_spot(from: Vector3) -> Vector3:
	var reach := 1.55 if is_tree() else 1.25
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


func radius() -> float:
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


## Grows every spot by some seconds (the prototype's growFruit).
func grow(seconds: float) -> void:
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


func shake() -> void:
	_shake = 1.0


func save_state() -> Dictionary:
	entry.growth = growth
	entry.huge = huge
	return entry


func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.0:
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
		var green := 0.0 if ripe else minf(1.0, 0.3 + 1.3 * (1.0 - g))
		FruitLook.set_tint(_fruit[i], Color(1, 1, 1).lerp(Color(0.55, 0.95, 0.45), green))
