class_name SmallPlants
extends Node3D
## A garden has up to two hundred little flower clumps, grass tufts, leafy
## plants and stones. Each is a piece of its own (you can move them while
## decorating), but drawing them one by one is a lot for a phone. So whenever
## Decorate is closed they're drawn together as one shape (Neon Night: two,
## one of them glowing), and the pieces themselves are hidden.
## The shapes are ready-made by tools/bake_small.gd, because reading them back
## from the graphics chip is slow: run it again after changing scenery_<garden>.glb.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var _garden: Node
var _baked: Resource
var _on := false
var _drawn := []                 # the pieces the shape was made for
var _hidden: Array[Node3D] = []
var _meshes: Array[MeshInstance3D] = []


func setup(garden: Node) -> void:
	_garden = garden
	var path := "res://models/small/%s.res" % Game.garden_id
	if ResourceLoader.exists(path):
		_baked = load(path)


## Draws them together, or each on its own again (while decorating).
func together(on: bool) -> void:
	if on == _on or _baked == null:
		return
	_on = on
	visible = on
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	if not on:
		return
	var here := []
	var pieces: Dictionary = _baked.get_meta("pieces")
	for dc in _garden.decor:
		if dc.entry.get("default", false) and dc.info.get("tiny", false):
			var id := String(dc.entry.piece).get_slice("/", 1)
			if pieces.has(id):
				here.append(id)
				_hidden.append(dc.model())
				dc.model().visible = false
	if here != _drawn:
		_drawn = here
		_make(here, pieces)


func _make(here: Array, pieces: Dictionary) -> void:
	for mi in _meshes:
		mi.queue_free()
	_meshes.clear()
	var kinds: Dictionary = _baked.get_meta("kinds")
	for kind in kinds:
		var from: PackedInt32Array = kinds[kind][Mesh.ARRAY_INDEX]
		var ix := PackedInt32Array()
		for id in here:   # (each piece's part of the list: the ones moved or put away are left out)
			for run in pieces[id]:
				if run[0] == kind:
					ix.append_array(from.slice(run[1], run[2]))
		if ix.is_empty():
			continue
		var all: Array = kinds[kind].duplicate()
		all[Mesh.ARRAY_INDEX] = ix
		var mi := MeshInstance3D.new()
		mi.name = kind   # (Look goes by the name: "Plain…" or "NeonPlain…")
		mi.mesh = ArrayMesh.new()
		mi.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		Look.dress(mi, 0.0)
		_meshes.append(mi)
