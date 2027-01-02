extends Node3D
## DEMO: the signpost sheepy girl sets off from: to the other gardens, the Shop
## and the races. It only stands there while she's out (girl.gd puts it up),
## on the first free spot of SPOTS.

## Where it may stand, from the middle of the garden's usual view.
const SPOTS := [[3.4, 2.6], [-2.6, 3.4], [1.2, 4.4], [4.6, 0.6], [-3.6, 1.0], [0.0, 1.0], [6.0, 3.0], [-5.5, 3.0]]
const WOOD := Color("#b5845c")
const ARROWS := [["Gardens", Ui.MINT, 1.0, 1.98, 0.10], ["Shop", Ui.LEMON, -1.0, 1.55, -0.14], ["Races", Ui.PINK, 1.0, 1.12, -0.06]]   # word, color, which way it points, how high, how it's turned


func setup() -> void:
	var f := []
	f.append_array(RaceShapes.lathe([[0.0, 0.34, Color("#cfc4b4")], [0.10, 0.36, Color("#ddd3c4")], [0.19, 0.27, Color("#e9e0d3")], [0.21, 0.12, Color("#ddd3c4")]], 9, 0.05))
	f.append_array(RaceShapes.lathe([[0.15, 0.105, WOOD.darkened(0.12)], [0.7, 0.09, WOOD], [2.3, 0.08, WOOD.lightened(0.06)], [2.36, 0.115, WOOD.lightened(0.16)], [2.44, 0.10, WOOD.lightened(0.2)], [2.5, 0.0, WOOD.lightened(0.24)]], 9, 0.05))
	_piece(f, Transform3D.IDENTITY)
	for a in ARROWS:
		var at := Transform3D(Basis(Vector3.UP, a[4]) * Basis(Vector3.BACK, 0.05 * a[2]), Vector3(0, a[3], 0.11))
		_piece(_plank(a[2], Ui.hot(a[1])), at)
		var l := Label3D.new()
		l.text = a[0]
		l.font = Ui.title_font()
		l.font_size = 64
		l.pixel_size = 0.0036
		l.outline_size = 0
		l.modulate = Ui.INK
		l.double_sided = false
		l.transform = at * Transform3D(Basis.IDENTITY, Vector3(0.05 * a[2], 0.0, 0.052))
		add_child(l)
	var shade := Look.contact_shadow(0.55)
	add_child(shade)


## A board with a point at one end.
func _plank(way: float, c: Color) -> Array:
	var h := 0.17
	var edge := [Vector2(-0.56 * way, -h), Vector2(0.50 * way, -h), Vector2(0.72 * way, 0), Vector2(0.50 * way, h), Vector2(-0.56 * way, h), Vector2(-0.48 * way, 0)]
	if way < 0.0:
		edge.reverse()
	var out := []
	var front := edge.map(func(p): return Vector3(p.x, p.y, 0.045))
	var back := edge.map(func(p): return Vector3(p.x, p.y, -0.045))
	for q in [[0, 1, 4, 5], [1, 2, 3, 4]] if way > 0.0 else [[5, 0, 1, 4], [4, 1, 2, 3]]:
		out.append([[front[q[3]], front[q[2]], front[q[1]], front[q[0]]], c])
		out.append([[back[q[0]], back[q[1]], back[q[2]], back[q[3]]], c.darkened(0.1)])
	for i in edge.size():
		var j := (i + 1) % edge.size()
		out.append([[front[i], front[j], back[j], back[i]], c.darkened(0.16)])
	return out


func _piece(faces: Array, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = RaceShapes.mesh(faces)
	mi.transform = at
	var mat: ShaderMaterial = Look.scenery(0.0).duplicate()
	mat.next_pass = Look.outline(3.2)
	mi.material_override = mat
	add_child(mi)


## The first spot that's free (garden: for what's in the way).
func put_up(garden: Node) -> void:
	setup()
	var c := Tune.CAMERA
	var own: Array = Tune.GARDENS[Game.garden_id].get("view", [c.TARGET.x, c.YAW, 0.0])
	rotation.y = deg_to_rad(float(own[1]))
	for s in SPOTS:
		var p := Vector3(float(own[0]) + s[0], 0, s[1])
		position = Vector3(p.x, garden.ground_height(p), p.z)
		if _fits(garden, p):
			return
	var mid := position   # (a full garden: the nearest free spot to the middle of the lawn)
	var least := INF
	for x in range(-10, 11):
		for z in range(-4, 7):
			var p := Vector3(float(own[0]) + x, 0, z)
			if p.distance_to(Vector3(float(own[0]), 0, 2.5)) < least and _fits(garden, p):
				least = p.distance_to(Vector3(float(own[0]), 0, 2.5))
				mid = Vector3(p.x, garden.ground_height(p), p.z)
	position = mid


func _fits(garden: Node, p: Vector3) -> bool:
	for dc: Decor in garden.decor:   # (room round whatever she and the dinos play with or dance to)
		if (dc.toy() in ["bounce", "run"] or dc.info.get("music", false)) and Vector2(dc.position.x - p.x, dc.position.z - p.z).length() < dc.radius() + 2.6:
			return false
	return GardenMap.on_lawn(p) and not garden.in_water(p, 0.9) and not garden.blocked(p, 0.7) and not (garden.practice and garden.practice.covers(p, 0.5))


func radius() -> float:
	return 0.35


## Its words fade along with it, when it's in front of her.
func _process(_delta: float) -> void:
	var seen := 1.0 - float(get_meta("fade", 0.0))
	if seen != _seen:
		_seen = seen
		for l: Label3D in find_children("*", "Label3D", true, false):
			l.modulate.a = seen * seen
			l.outline_modulate.a = seen * seen

var _seen := 1.0
