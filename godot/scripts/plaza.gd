class_name Plaza
extends Node3D
## The race plaza: a sunny square with
## the Stadium's checkered gate on one side and the Colosseum's columns on
## the other, a golden egg in between, and your dinos hanging about. Pick a
## gate, then a cup (or a tier), and Enter. Your chosen dino stands in front;
## the round buttons beside its name (or ↑ ↓, W S) swap it for another;
## ← → (A D) go along the cups, one level after the next, and 1 to 5 pick one
## of a cup's races. Opened from the round menu or a dino's card
## (garden.open_plaza); races and bouts come back here when they're done.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal leave

const GATES := {
	"stadium": {"label": "Stadium", "color": Ui.MINT, "say": "Win a cup, five races at a time."},
	"colosseum": {"label": "Colosseum", "color": Ui.LEMON, "say": "Win five bouts in a row to clear a tier."},
}
const VISITORS := [["blob", "yellow"], ["flyno", "pink"], ["blob", "lightGreen"], ["run_dino", "orange"], ["swim_dino", "blue"]]   # they fill the square when you have few dinos

var which := "stadium"            # the gate that's picked
var level_id := "beginner"        # the Stadium's level…
var event_id := "run"             # …and its cup
var race_n := 0                   # …and which of its five races
var tier := 0                     # the Colosseum's tier

var garden: Node
var _cam: Camera3D
var _set: Node3D                  # the square itself (built again if a phone is turned)
var _crowd: Array[Racer] = []
var _me: Racer
var _over := ""                   # the ticket the mouse is over (its event)
var _keyed := false               # the arrow keys picked last: the mouse resting on a ticket doesn't count till it moves
var _met := {}                    # rivals who've been out: name -> the Racer
var _rival := ""                  # who's out in front of the gate now ("" nobody)
var _rival_hop := 0.0
var _rival_name: Label3D
var _gate_at := {}                # where each gate's sign hangs (3D)
var _wide := true
var _look := 0.0                  # the camera leans toward the picked gate (-1 to 1)
var _hop := 0.0
var _t := 0.0

var _ui: CanvasLayer
var _root: Control
var _frame: HudParts.Frame
var _signs := {}
var _who: HBoxContainer
var _who_name: Label
var _left: HudParts.StripButton
var _right: HudParts.StripButton
var _sheet: VBoxContainer
var _scroll: ScrollContainer
var _faces: Portraits
var _picked: Button               # the picked ticket
var _swap: Array[Button] = []     # the two buttons beside its name


func setup(g: Node, gate: String, cup := "") -> void:
	garden = g
	which = gate
	_first_open()
	if cup != "":
		level_id = cup.get_slice("_", 0)
		event_id = cup.get_slice("_", 1)
	race_n = _next_race()
	_wide = Screen.size().x / Screen.size().y >= 0.95
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -30, 0)
	sun.light_energy = Look.light(0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	_build()
	_build_ui()
	_fill()


func environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Ui.BLUE
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff2ea")
	e.ambient_light_energy = Look.light(0.5)
	return e


func _dino() -> DinoData:
	return garden.chosen.data


## The level this dino is working on, its first cup not won yet, and its tier.
func _first_open() -> void:
	var d := _dino()
	level_id = Tune.CUPS.LEVELS[0].id
	event_id = Tune.CUPS.LEVELS[0].events[0]
	for lv in Tune.CUPS.LEVELS:
		var found := false
		for ev in lv.events:
			if not found and lv.id != "custom" and Cups.cup_open(d, lv.id, ev) and Cups.won(d, lv.id, ev) < 5:
				level_id = lv.id
				event_id = ev
				found = true
		if found:
			break
	tier = 0
	for i in Tune.COLOSSEUM.TIERS.size():
		if Colosseum.tier_open(d, i):
			tier = i


func _next_race() -> int:
	return mini(Cups.won(_dino(), level_id, event_id), 4)


# ---- The square ----

func _mesh(p: Node3D, m: Mesh, at: Vector3, col: Color, line := 2.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Look.flat(col, line)
	mi.position = at
	p.add_child(mi)
	return mi


func _box(p: Node3D, s: Vector3, at: Vector3, col: Color, line := 2.6) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return _mesh(p, b, at, col, line)


func _drum(p: Node3D, r0: float, r1: float, h: float, at: Vector3, col: Color, line := 2.6) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = 32
	c.rings = 1
	return _mesh(p, c, at, col, line)


func _orb(p: Node3D, r: float, at: Vector3, col: Color, squash := 1.0, line := 2.6) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = 2.0 * r * squash
	s.radial_segments = 28
	s.rings = 14
	return _mesh(p, s, at, col, line)


func _wedge(p: Node3D, s: Vector3, at: Vector3, col: Color, line := 2.6) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = s
	return _mesh(p, m, at, col, line)


func _build() -> void:
	if _set:
		_set.queue_free()
	_set = Node3D.new()
	add_child(_set)
	var v := _set
	var gx := 4.6 if _wide else 3.0
	# Clouds, hills, sand.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		for k in 3:
			_orb(v, rng.randf_range(1.4, 2.5), Vector3(-24.0 + i * 8.0 + k * 1.9, 13.5 + (i % 3) * 3.4 + sin(k * 2.0) * 0.5, -34), Color.WHITE, 0.75, 0.0)
	for i in 8:
		_orb(v, 7.5, Vector3(-28 + i * 8.0, -3.4 + (i % 2) * 1.0, -24), [Color("#a5e6a0"), Color("#8fdc9a")][i % 2], 1.0, 2.0)
	_drum(v, 40, 40, 0.4, Vector3(0, -0.22, 0), Color("#f7dfae"), 0.0)
	# Rings on the ground, like a big target.
	for q in [[6.2, Ui.PINK], [5.2, Color("#fff6ea")], [4.2, Ui.BLUE], [3.1, Color("#fff6ea")], [2.0, Ui.PURPLE]]:
		_drum(v, q[0], q[0], 0.06 + (6.5 - q[0]) * 0.006, Vector3(0, 0, 2.6), q[1], 2.0 if q[0] > 6.0 else 0.0)
	_stadium_gate(v, gx)
	_colosseum_gate(v, gx)
	# The golden egg on its stand.
	_drum(v, 1.25, 1.1, 0.5, Vector3(0, 0.25, -4.2), Color("#fff6ea"))
	_drum(v, 0.8, 0.9, 0.9, Vector3(0, 0.9, -4.2), Ui.PURPLE)
	_orb(v, 0.95, Vector3(0, 2.5, -4.2), Color("#ffd23f"), 1.28)
	for q in [[-0.4, 2.8, 0.2], [0.35, 2.2, 0.25], [0.15, 3.1, 0.16], [-0.3, 2.0, 0.15]]:
		_orb(v, q[2], Vector3(q[0], q[1], -3.42), Color("#fff3b8"), 1.0, 0.0)
	# Bunting from post to post.
	var cols := [Ui.PINK, Ui.BLUE, Color("#ffd23f"), Ui.PURPLE, Ui.MINT, Ui.PEACH]
	for side in [-1.0, 1.0]:
		var p0 := Vector3(side * (gx - 1.9), 4.9, -2.2)
		var p1 := Vector3(0, 4.3, -4.0)
		for i in 9:
			var t := (i + 0.5) / 9.0
			_wedge(v, Vector3(0.4, 0.46, 0.05), p0.lerp(p1, t) - Vector3(0, sin(t * PI) * 0.7, 0), cols[i % 6], 2.2).rotation.z = PI
	for q in [[-gx - 4.2, -4.5, "peach_tree"], [gx + 4.4, -4.8, "apple_tree"]]:
		var m: Node3D = load("res://models/%s.glb" % q[2]).instantiate()
		Look.dress_plant(m, 2.4)
		m.position = Vector3(q[0], 0, q[1])
		m.scale = Vector3.ONE * 1.25
		v.add_child(m)
	_met.clear()
	_rival = ""
	_rival_name = Label3D.new()
	_rival_name.font = Ui.title_font()
	_rival_name.font_size = 80
	_rival_name.pixel_size = 0.0062
	_rival_name.outline_size = 28
	_rival_name.outline_modulate = Ui.INK
	_rival_name.modulate = Ui.hot(Ui.LEMON)
	_rival_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rival_name.no_depth_test = true
	_rival_name.visible = false
	v.add_child(_rival_name)
	_gate_at = {"stadium": Vector3(-gx, 5.6, -2.6), "colosseum": Vector3(gx, 5.9, -2.6)}
	_gather(gx)


## The Stadium: striped posts and a checkered banner.
func _stadium_gate(v: Node3D, gx: float) -> void:
	var a := Node3D.new()
	a.position = Vector3(-gx, 0, -2.6)
	a.rotation.y = 0.3
	v.add_child(a)
	_box(a, Vector3(3.6, 4.2, 0.4), Vector3(0, 2.1, -0.75), Color("#57cf8e"))
	_box(a, Vector3(2.3, 3.0, 0.42), Vector3(0, 1.5, -0.7), Color("#2b2533"))
	for k in 5:
		_box(a, Vector3(2.25 - k * 0.32, 0.1, 0.1), Vector3(0, 0.12 + k * 0.34, -0.44), [Color("#ffcf8f"), Color.WHITE][k % 2], 0.0)
	for s in [-1.0, 1.0]:
		for k in 7:
			_drum(a, 0.34, 0.34, 0.66, Vector3(s * 1.72, 0.33 + k * 0.66, 0), [Ui.BLUE, Color.WHITE][k % 2])
		_orb(a, 0.46, Vector3(s * 1.72, 4.95, 0), Color("#ffd23f"))
	_box(a, Vector3(4.02, 1.005, 0.18), Vector3(0, 4.165, 0.31), Color.WHITE, 2.6)
	for r in 3:
		for c in 12:
			if (r + c) % 2:
				_box(a, Vector3(0.335, 0.335, 0.2), Vector3(-1.84 + c * 0.335, 4.5 - r * 0.335, 0.32), Color("#2b2533"), 0.0)


## The Colosseum: steps, columns and a golden roof.
func _colosseum_gate(v: Node3D, gx: float) -> void:
	var b := Node3D.new()
	b.position = Vector3(gx, 0, -2.6)
	b.rotation.y = -0.3
	v.add_child(b)
	for k in 3:
		_box(b, Vector3(5.0 - k * 0.4, 0.2, 2.4 - k * 0.4), Vector3(0, 0.1 + k * 0.2, 0), [Color("#e2d0a6"), Color("#efdfba")][k % 2])
	_box(b, Vector3(3.8, 3.6, 0.4), Vector3(0, 2.3, -0.75), Color("#e98a6b"))
	_box(b, Vector3(1.7, 2.6, 0.42), Vector3(0, 1.8, -0.7), Color("#2b2533"))
	for x in [-1.75, -1.1, 1.1, 1.75]:
		_drum(b, 0.27, 0.23, 3.3, Vector3(x, 2.2, 0.1), Color("#fff6e2"))
		_box(b, Vector3(0.66, 0.18, 0.66), Vector3(x, 3.9, 0.1), Color("#f3e3bd"))
	_box(b, Vector3(4.5, 0.5, 1.3), Vector3(0, 4.25, 0), Color("#f3e3bd"))
	_wedge(b, Vector3(4.8, 1.0, 1.3), Vector3(0, 5.0, 0), Color("#ffd23f"))
	_orb(b, 0.3, Vector3(0, 5.0, 0.66), Ui.PINK)


# ---- Who's here ----

func _place(d: DinoData, at: Vector3, turn: float, mode := "stand") -> Racer:
	var r := Racer.new()
	_set.add_child(r)
	r.setup(d)
	r.mode = mode
	r.position = at
	r.rotation.y = turn
	return r


## Your dino in front, the garden's others about the square, and visitors
## where there's room.
func _gather(gx: float) -> void:
	_crowd.clear()
	var k := minf(1.0, gx / 4.6)
	var spots := [[-3.6, 1.6, 1.1], [3.3, 1.3, -0.9], [-1.9, -0.9, 0.5], [2.0, -1.2, -0.6], [5.2, 2.7, -1.4]]
	var guests: Array = Game.dinos.filter(func(d): return d != _dino())
	for q in VISITORS:
		var d := DinoData.new()
		d.species = q[0]
		d.color = Tune.COLORS[q[1]].hex
		guests.append(d)
	for i in spots.size():
		_crowd.append(_place(guests[i], Vector3(spots[i][0] * k, 0.05, spots[i][1]), spots[i][2], "cheer" if i in [1, 2] else "stand"))
	_put_me()


func _put_me() -> void:
	if _me:
		_me.queue_free()
	_me = _place(_dino(), Vector3(0, 0.05, 4.4), PI)
	_hop = 1.0


# ---- The rival ----

## In the rival levels, whoever you'd race comes out in front of the Stadium:
## the one whose ticket the mouse is over, else the picked one. Ones your dino
## can't race yet are only a shadow (who they are is a surprise). Thistle's
## shades stay on till he's fond of you, as in the races.
func _show_rival() -> void:
	var ev := _over if _over != "" and not _keyed else event_id
	var id := Cups.rival_id(level_id, ev) if which == "stadium" else ""
	var known := id != "" and Cups.cup_open(_dino(), level_id, ev)
	var now := id if known or id == "" else id + "?"
	if now == _rival:
		return
	_rival = now
	for k in _met:
		_met[k].visible = k == now
	for i in [0, 2]:   # (whoever stands there makes room)
		if i < _crowd.size():
			_crowd[i].visible = id == ""
	_rival_name.visible = id != ""
	if id == "":
		return
	if not _met.has(now):
		var r := _place(Cups.rival(id), Vector3.ZERO, 0.0)
		_met[now] = r
		if not known:
			for mi in Look.meshes(r):
				mi.material_override = Look.flat(Color("#2b2440"))
				mi.set_surface_override_material(0, null)
	var who: Racer = _met[now]
	if known and who.data.look != "" and Cups.likes(id, _dino()):
		who.like_you()
	_rival_name.text = Tune.CUPS.CAST[id].NAME if known else "?"
	_rival_hop = 1.0
	Sfx.play("hop")


func _stand_rival(delta: float) -> void:
	_rival_hop = move_toward(_rival_hop, 0.0, delta * 2.4)
	if not _met.has(_rival):
		return
	var who: Racer = _met[_rival]
	var at := Vector3(-2.7, 0.05, 3.5) if _wide else Vector3(-1.9, 0.05, 3.6)
	who.position = at + Vector3(0, sin(_rival_hop * PI) * 0.8, 0)
	who.scale = Vector3.ONE * 1.15   # (the star of the moment)
	who.rotation.y = 0.55 + sin(_t * 0.7) * 0.18   # (toward your dino and you)
	_rival_name.position = at + Vector3(0, 2.6 * who.data.build + 0.3 + sin(_t * 2.2) * 0.05, 0)


func _process(delta: float) -> void:
	_t += delta
	_show_rival()
	_stand_rival(delta)
	var sz := Screen.size()
	var wide := sz.x / sz.y >= 0.95
	if wide != _wide:
		_wide = wide
		_build()
		_fill()
	_layout()
	var to := -1.0 if which == "stadium" else 1.0
	_look = lerpf(_look, to, 1.0 - exp(-4.0 * delta))
	_hop = move_toward(_hop, 0.0, delta * 2.2)
	if _me:   # it turns to the gate that's picked, with a little hop
		_me.rotation.y = lerp_angle(_me.rotation.y, PI - to * 0.55, 1.0 - exp(-7.0 * delta))
		_me.position.y = 0.05 + sin(_hop * PI) * 0.7
	# The camera frames the square in the room above the tickets.
	_cam.fov = 38.0 if _wide else 43.0
	var from := Vector3(_look * 0.8, 3.7, 14.2) if _wide else Vector3(_look * 0.4, 4.4, 17.5)
	var at := Vector3(_look * 0.5, 2.35, 0) if _wide else Vector3(_look * 0.25, 2.6, 0)
	var room := _frame.inside()
	var top := room.position.y
	var end := _scroll.position.y + (24.0 if _wide else 0.0)
	var share := clampf((end - top) / sz.y, 0.3, 1.0)
	var back := clampf((0.78 if _wide else 0.68) / share, 1.0, 1.4)
	from = at + (from - at) * back
	_cam.look_at_from_position(from, at)
	# (tipped down a little, so the square sits in the middle of that room)
	_cam.rotate_object_local(Vector3.RIGHT, atan(((top + end) * 0.5 / sz.y - 0.5) * 2.0 * tan(deg_to_rad(_cam.fov) * 0.5)))
	for id in _signs:   # the signs hang on their gates
		var s: Button = _signs[id]
		var p := _cam.unproject_position(_gate_at[id])
		var half := room.get_center().x   # (side by side, however close the gates are)
		p.x = minf(p.x, half - s.size.x * 0.5 - 10.0) if id == "stadium" else maxf(p.x, half + s.size.x * 0.5 + 10.0)
		s.position = Vector2(clampf(p.x - s.size.x * 0.5, room.position.x + 12.0, room.end.x - s.size.x - 12.0), maxf(p.y - s.size.y * 0.7, top + 8.0))


# ---- The buttons ----

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Ui.theme()
	_ui.add_child(_root)
	for id in GATES:
		var b := Ui.pill(GATES[id].label, GATES[id].color, 20)
		b.set_meta("quiet", true)
		b.pressed.connect(_pick_gate.bind(id))
		_root.add_child(b)
		_signs[id] = b
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(_scroll)
	_sheet = VBoxContainer.new()
	_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet.add_theme_constant_override("separation", 8)
	_scroll.add_child(_sheet)
	_frame = HudParts.Frame.new()
	_root.add_child(_frame)
	# Who's going: ❮ the name ❯.
	_who = HBoxContainer.new()
	_who.add_theme_constant_override("separation", 10)
	_who.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(_who)
	for by in [-1, 1]:
		var b := Ui.dot("❮" if by < 0 else "❯", 40)
		b.tooltip_text = "Take somebody else"
		b.visible = garden.dinos.size() > 1
		b.pressed.connect(_step.bind(by))
		_swap.append(b)
		_who.add_child(b)
		if by < 0:
			_who_name = Ui.heading("", 26)
			_who_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_who_name.custom_minimum_size.x = 120
			_who.add_child(_who_name)
	_left = HudParts.StripButton.new()
	_left.pressed.connect(func(): leave.emit())
	_root.add_child(_left)
	_right = HudParts.StripButton.new()
	_right.pressed.connect(enter)
	_root.add_child(_right)
	_frame.say(GATES[which].say)


func _layout() -> void:
	var sz := Screen.size()
	_frame.fit(sz)
	var u := _frame.u
	for i in 2:   # (they point the way the keys do, or sideways for a finger)
		var sign: String = "❮❯"[i] if Screen.touch else "▲▼"[i]
		if _swap[i].text != sign:
			_swap[i].text = sign
			_swap[i].tooltip_text = "Take somebody else" + Screen.key_hint(["↑ or W", "↓ or S"][i])
	var room := _frame.inside()
	var mid := _frame.strip_mid()
	_left.set_to("back", "Garden", u)
	_right.set_to("go", "Enter", u)
	if _frame.tall:
		_left.position = Vector2(24.0 * u, mid - _left.size.y * 0.5)
	_right.position = Vector2(sz.x - (24.0 if _frame.tall else 44.0) * u - _right.size.x, mid - _right.size.y * 0.5)
	if not _frame.tall:
		_left.position = Vector2(_right.position.x - 16.0 * u - _left.size.x, _right.position.y)
	var w := minf(room.size.x - 20.0, 1120.0)
	var h := minf(_sheet.get_combined_minimum_size().y, room.size.y * (0.52 if _frame.tall else 0.58))
	_scroll.size = Vector2(w, h)
	_scroll.position = Vector2((sz.x - w) * 0.5, room.end.y - h - 10.0)
	_who.size = Vector2.ZERO
	_who.position = Vector2((sz.x - _who.size.x) * 0.5 if _frame.tall else _scroll.position.x, _scroll.position.y - _who.size.y + (44.0 if not _frame.tall and _room_beside() else -8.0))
	for id in _signs:
		var s: Button = _signs[id]
		Ui.px(s, int((14.0 if _frame.tall else 20.0) * u))
		s.size = Vector2((166.0 if _frame.tall else 236.0) * u, (50.0 if _frame.tall else 66.0) * u)


## Is there room for who's going beside the row of levels?
func _room_beside() -> bool:
	if which == "colosseum" or _sheet.get_child_count() == 0:
		return false
	var row := 0.0
	for b: Control in _sheet.get_child(0).get_children():
		row += b.get_combined_minimum_size().x + 6.0
	return (_scroll.size.x - row) * 0.5 > _who.size.x + 8.0


func _pick_gate(id: String) -> void:
	if id != which:
		which = id
		_hop = 1.0
		Sfx.play("open")
		_frame.say(GATES[id].say)
	else:
		Sfx.play("tap")
	_fill()


func _step(by: int) -> void:
	var list: Array = garden.dinos
	garden.choose(list[posmod(list.find(garden.chosen) + by, list.size())])
	_first_open()
	race_n = _next_race()
	Sfx.play("pop")
	_crowd_again()
	_fill()


## Swapping who's in front: the one that was there joins the others.
func _crowd_again() -> void:
	for r in _crowd:
		r.queue_free()
	for k in _met:   # (how they feel about you depends on who you are)
		_met[k].queue_free()
	_met.clear()
	_rival = "~"
	_gather(4.6 if _wide else 3.0)


## ← → (A D): the next race along, on into the next level after a level's last
## (or the next of the Colosseum's tiers), round and round.
func _step_course(by: int) -> void:
	if which == "colosseum":
		tier = posmod(tier + by, Tune.COLOSSEUM.TIERS.size())
	else:
		var all := []
		for lv in Tune.CUPS.LEVELS:
			for ev in lv.events:
				if ev != "family" or not Cups.others(_dino()).is_empty():
					all.append([lv.id, ev])
		var to: Array = all[posmod(all.find([level_id, event_id]) + by, all.size())]
		level_id = to[0]
		event_id = to[1]
		race_n = _next_race()
	_keyed = true
	Sfx.play("tap")
	_fill()
	await get_tree().process_frame   # (small windows scroll: keep the picked ticket in sight)
	if is_instance_valid(_picked) and _picked.is_inside_tree():
		_scroll.ensure_control_visible(_picked)


func enter() -> void:
	var d: Dino = garden.chosen
	if which == "stadium":
		if not Cups.race_open(d.data, level_id, event_id, race_n):
			_frame.say("🔒 " + Cups.why_locked(level_id, event_id))
			Sfx.play("no")
			return
		if event_id == "family" and Cups.pals(d.data).is_empty():
			_frame.say("Everyone else is too sleepy or too hungry to race just now.")
			Sfx.play("no")
			return
		garden.start_race(d, level_id, event_id, race_n)
	else:
		if not Colosseum.tier_open(d.data, tier):
			_frame.say("🔒 Clear %s first." % Tune.COLOSSEUM.TIERS[tier - 1].label)
			Sfx.play("no")
			return
		garden.start_colosseum(d, tier)


## 💌 Friends' dinos, over the plaza.
func friends(arrived: DinoData = null, news := "") -> void:
	var v := Visitors.open(self, _dino(), arrived, news)
	v.closed.connect(func(): _fill())
	v.race_them.connect(race_friend)


## Straight to the friendly race, with this one lined up.
func race_friend(o: DinoData) -> void:
	_pick_gate("stadium")
	level_id = "custom"
	event_id = "family"
	race_n = 0
	var ids: Array = Game.minigames.get("raceway", {}).get("pals", []).filter(func(id): return id != o.id)
	Cups.pick_pals([o.id] + ids.slice(0, 3))
	_fill()


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.relative.length() > 0.5:
		_keyed = false


func _unhandled_input(e: InputEvent) -> void:
	var key: int = e.keycode if e is InputEventKey and e.pressed and not e.echo and not e.is_command_or_control_pressed() else KEY_NONE
	if e.is_action_pressed("ui_cancel"):
		leave.emit()
	elif key in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:   # your dinos…
		if garden.dinos.size() > 1:
			_step(1 if key in [KEY_DOWN, KEY_S] else -1)
	elif key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:   # …and the races
		_step_course(1 if key in [KEY_RIGHT, KEY_D] else -1)
	elif which == "stadium" and level_id != "custom" and key >= KEY_1 and key <= KEY_5:
		if key - KEY_1 > _next_race():   # (not opened yet)
			Sfx.play("no")
		else:
			race_n = key - KEY_1
			Sfx.play("tap")
			_fill()
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		enter()
	else:
		return
	get_viewport().set_input_as_handled()


# ---- The tickets ----

func _fill() -> void:
	_over = ""
	for c in _sheet.get_children():
		_sheet.remove_child(c)
		c.queue_free()
	var d := _dino()
	var hot := Ui.hot(GATES[which].color)
	_frame.accent = hot
	_who_name.text = d.name
	for id in _signs:
		Ui.color_pill(_signs[id], hot if id == which else Color("#d9d3de"))
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	if which == "colosseum":
		_sheet.add_child(grid)
		grid.columns = 4 if _wide else 2
		for i in Tune.COLOSSEUM.TIERS.size():
			var t: Dictionary = Tune.COLOSSEUM.TIERS[i]
			var open := Colosseum.tier_open(d, i)
			var best := Colosseum.best(d, i)
			var note := "Rivals' Power %d to %d" % [t.scales[0], t.scales[4]] if open else "🔒 Clear %s first" % Tune.COLOSSEUM.TIERS[i - 1].label
			grid.add_child(_ticket(t.label, note, open, i == tier, best, best if best < 5 else -1, func(_n):
				tier = i
				_fill()))
		return
	# The Stadium: a button per level, then its cups.
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	_sheet.add_child(row)
	var lv := Cups.level(level_id)
	for l in Tune.CUPS.LEVELS:
		var b := Ui.pill(l.label, hot if l.id == level_id else Color.WHITE, 15)
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(func():
			level_id = l.id
			event_id = l.events[0]
			for ev in l.events:   # (its first cup that isn't won yet)
				if Cups.cup_open(d, l.id, ev) and Cups.won(d, l.id, ev) < 5:
					event_id = ev
					break
			race_n = _next_race()
			_fill())
		row.add_child(b)
	if level_id == "custom":   # flip the turntables on the island itself
		var own := Cups.own_course()
		var now := Raceway.route(own.start, Cups.own_ways(own))
		_sheet.add_child(grid)
		grid.columns = 2 if _wide else 1
		var family := Cups.others(d)
		grid.add_child(_ticket("Race the rivals", "Pick a start and flip the turntables: 60 different races. Last time: %s, %d m." % [Raceway.title(now), roundi(Raceway.long(now) - float(Raceway.net().start) + 1.6)],
			true, event_id == "free", -1, -1, func(_n):
				event_id = "free"
				_fill()))
		grid.add_child(_ticket("Race dinos you know", "%s and up to four of your other dinos, or friends' dinos." % d.name if not family.is_empty() else "🔒 You need another dino, or a friend's. Tap to add one.",
			not family.is_empty(), event_id == "family", -1, -1, func(_n):
				if family.is_empty():
					friends()
					return
				event_id = "family"
				_fill()))
		for t in grid.get_children():
			t.custom_minimum_size.y = 74
		if event_id == "family" and not _wide:   # (what's picked on top, next to the faces)
			grid.move_child(grid.get_child(1), 0)
		if event_id == "family":
			_sheet.add_child(_line_up(d, family))
			_sheet.move_child(_sheet.get_child(-1), 1)
		else:
			_add_times(Cups.time_key("custom", "free", 0, now))
		var mail := Ui.pill("💌  Friends' dinos", Ui.PINK, 15)   # (send one, add one: visitors.gd)
		mail.custom_minimum_size = Vector2(0, 46)
		mail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mail.pressed.connect(friends)
		_sheet.add_child(mail)
		_sheet.move_child(mail, 1)
		return
	_sheet.add_child(grid)
	grid.columns = lv.events.size() if _wide else mini(2, lv.events.size())
	for ev in lv.events:
		var open := Cups.cup_open(d, lv.id, ev)
		var won := Cups.won(d, lv.id, ev)
		var picked: bool = ev == event_id
		var note: String = "🔒 " + Cups.why_locked(lv.id, ev).trim_suffix(" to open it.")
		if open:
			note = "Race %d of 5 · %s" % [race_n + 1, Raceway.title(Cups.course(lv.id, ev, race_n))] if picked else ("Cup won! 🏆" if won >= 5 else "%d of 5 won" % won)
			if picked and race_n == 4 and won < 5 and not Cups.prize(lv.id, ev).is_empty():
				note += " · 🎁 " + Cups.prize_text(Cups.prize(lv.id, ev), Cups.jacket(lv.id, ev))
		var ticket := _ticket(Tune.CUPS.EVENTS[ev].label if not lv.has("rival") else "%s · %s" % [Cups.rival_name(lv.id, ev), Tune.CUPS.EVENTS[ev].label], note, open, picked, won, race_n if picked else -1, func(n: int):
			event_id = ev
			race_n = clampi(n, 0, _next_race()) if n >= 0 else _next_race()
			_fill())
		grid.add_child(ticket)
		if lv.has("rival"):   # (the mouse over it: a look at who that is)
			ticket.mouse_entered.connect(func():
				if not Screen.touch:
					_over = ev)
			ticket.mouse_exited.connect(func():
				if _over == ev:
					_over = "")
	if Cups.cup_open(d, level_id, event_id):
		_add_times(Cups.time_key(level_id, event_id, race_n, []))


## Who's lining up: a face for each of your other dinos; tap to put them in
## the race or take them out (four at most, one at least).
func _line_up(d: DinoData, family: Array) -> Control:
	if not _faces:
		_faces = Portraits.new()
		add_child(_faces)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	var inside := Cups.pals(d)
	for o: DinoData in family.filter(func(x): return not x.guest).slice(0, 24) + Game.visitors:
		var tired := Cups.too_tired(o)
		var on := o in inside
		var b := Visitors.face_button(o, _faces.of(o), Ui.hot(Ui.MINT) if on else (Color.WHITE if tired == "" else Color("#cfc9d6")), func(c: Button, mid: Vector2):
			if on:
				c.draw_circle(Vector2(60, 12), 11.0, Ui.INK, true, -1.0, true)
				c.draw_polyline(PackedVector2Array([Vector2(55, 12), Vector2(59, 16), Vector2(66, 8)]), Color.WHITE, 3.0, true)
			if tired != "":
				c.draw_circle(mid, 26.0, Color(1, 1, 1, 0.55), true, -1.0, true)
				c.draw_string(Look.hand_font(), Vector2(44, 20), "💤" if tired == "too sleepy" else "🍎", HORIZONTAL_ALIGNMENT_LEFT, -1, 20))
		b.tooltip_text = "%s (a friend's dino)" % o.name if o.guest else (o.name if tired == "" else "%s is %s to race" % [o.name, tired])
		b.pressed.connect(func():
			var ids := Cups.pals(d).map(func(x): return x.id)
			if tired != "":
				_frame.say("%s is %s to race just now." % [o.name, tired])
				Sfx.play("no")
				return
			if o.id in ids:
				if ids.size() == 1:
					Sfx.play("no")
					_frame.say("Somebody has to race %s!" % d.name)
					return
				ids.erase(o.id)
				Sfx.play("close")
			elif ids.size() >= 4:
				Sfx.play("no")
				_frame.say("The track has five lanes: take somebody out first.")
				return
			else:
				ids.append(o.id)
				Sfx.play("pick")
			Cups.pick_pals(ids)
			_fill())
		row.add_child(b)
	return row


## How your dino's best time in the picked race compares, between the levels
## and the tickets.
func _add_times(k: String) -> void:
	var t := HudParts.Times.new()
	_sheet.add_child(t)
	_sheet.move_child(t, 1)
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.custom_minimum_size.x = minf(560.0, Screen.size().x - 60.0)
	t.show_times(_dino(), k)


## A ticket: a name, a line about it and five boxes, black once won. Tap it
## to pick it (or one of its boxes, for a race you've already opened).
func _ticket(title: String, note: String, open: bool, picked: bool, won: int, at: int, tapped: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pale: Color = GATES[which].color
	for st in ["normal", "hover", "pressed"]:
		var bg := Ui.hot(pale) if picked and open else (Color("#e4e0e8").lerp(Ui.hot(pale), 0.45 if picked else 0.0) if not open else (Color.WHITE if st == "normal" else pale.lightened(0.5)))
		b.add_theme_stylebox_override(st, Ui.box(bg, 24, 11, 5))
	b.pressed.connect(func(): tapped.call(-1))
	if picked:
		_picked = b
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in [["left", 18], ["right", 12], ["top", 10], ["bottom", 12]]:
		pad.add_theme_constant_override("margin_" + k[0], k[1])
	b.add_child(pad)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 3)
	pad.add_child(col)
	var ink := Ui.INK if open else Color("#6b6475")
	var name := Ui.words(title, 19, ink)
	name.clip_text = true
	col.add_child(name)
	var l := Label.new()
	l.text = note
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", ink)
	col.add_child(l)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	col.add_child(row)
	for i in 5 if won >= 0 else 0:
		var p := Button.new()
		p.custom_minimum_size = Vector2(30, 26)
		p.focus_mode = Control.FOCUS_NONE
		p.add_theme_font_override("font", Ui.title_font())
		p.add_theme_font_size_override("font_size", 13)
		p.text = str(i + 1)
		var sb := Ui.box(ink if i < won else (Color.WHITE if open else Color("#d3cdd9")), 9, 4, 3, Color.WHITE if i == at and i < won else ink)
		Ui.pad(sb, 2, 1)
		if i == at:
			sb.set_expand_margin_all(3)
		for st in ["normal", "hover", "pressed"]:
			p.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			p.add_theme_color_override(c, Color.WHITE if i < won else ink)
		if which == "stadium" and open and i <= won:
			p.pressed.connect(func(): tapped.call(i))
		else:
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(p)
	pad.minimum_size_changed.connect(func(): b.custom_minimum_size.y = pad.get_combined_minimum_size().y)
	b.custom_minimum_size.y = 100
	return b
