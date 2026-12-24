class_name HolePeek
extends Control
## Looking down the hole (hole.gd): pitch dark, and noises,
## and not a word about it. Once three dinos
## are down there the lights come on instead: they're all perfectly fine,
## parked in a garage inside a comically big cardboard box, and Dino Storage is
## open.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const DARK := Color("#050308")
var hud: Node
var _back: Button
var _sheet: HudParts.Sheet
var _view: BoxView
var _veil: ColorRect
var _t := 0.0
var _show := false            # it's the big reveal
var _lit := false


static func open(h: Node) -> HolePeek:
	var p := HolePeek.new()
	p.hud = h
	h.add_child(p)
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = hud._root.theme
	_show = Game.pit.size() >= Tune.HOLE.HOW_MANY
	Music.hush(true)
	Music.ambience("hole")   # (the owner's track, till the lights come on)
	if _show:
		_view = BoxView.new()
		_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_view)
		_view.fill(Game.pit)
		_view.near = 1.0
	_veil = ColorRect.new()
	_veil.color = DARK
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_back = Ui.confirm(Ui.pill("Back", Color("#a59bb8"), 17))
	_back.pressed.connect(close)
	add_child(_back)
	_sheet = HudParts.Sheet.new()
	_sheet.visible = false
	add_child(_sheet)
	if _show:
		_back.visible = false
		_reveal()


## The dark, a little too long; a click, and there's one of them, asleep in a
## parking bay; click, click; and as the last light comes on so does the music.
func _reveal() -> void:
	await get_tree().create_timer(3.9).timeout
	if not is_inside_tree():
		return
	_lit = true
	Music.end_ambience(0.0)
	Sfx.play("click")
	_veil.color.a = 0.0
	var n := Game.pit.size()
	for i in 3:
		if i > 0:
			Sfx.play("click", 1.0 + 0.08 * i)
		var these: Array = [i] if i < 2 else range(2, n)   # (the last click does for everyone else)
		if i == 2:
			Music.play("garage", 0.05)
		for k in [1.0, 0.15, 0.9, 0.3, 1.0]:   # (an old bulb, flickering on)
			for j in these:
				_view.spot(j, k)
			await get_tree().create_timer(0.06).timeout
			if not is_inside_tree():
				return
		for j in these:
			_view.wake(j)
		if i < 2:
			await get_tree().create_timer(0.55).timeout
			if not is_inside_tree():
				return
	_view.hello()
	Sfx.play("cheer")
	var who: Array = Game.pit.map(func(d): return d.name)
	Game.light_the_hole()
	# …and back, and back, the lights coming on row after row, until you can
	# see how big that box is.
	await get_tree().create_timer(1.7).timeout
	if not is_inside_tree():
		return
	Sfx.play("whoosh", 0.7)
	create_tween().tween_property(_view, "near", 0.0, 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(0.75).timeout
	for r in _view.rows() + 1:
		if not is_inside_tree():
			return
		Sfx.play("click", 0.8 + 0.06 * r)
		for k in [1.0, 0.2, 1.0]:
			_view.row(r, k)
			_view.row(-r, k)
			await get_tree().create_timer(0.05).timeout
			if not is_inside_tree():
				return
		await get_tree().create_timer(0.9 / (_view.rows() + 1)).timeout
	await get_tree().create_timer(1.7).timeout
	if not is_inside_tree():
		return
	_sheet.head("They're completely fine", Ui.hot(Ui.LEMON))
	_sheet.fill(["%s and %s have been down here the whole time, in a parking garage, in a cardboard box the size of… well. It goes on for a while." % [", ".join(who.slice(0, -1)), who[-1]],
		{"news": "📦 Dino Storage is open!"},
		{"small": "Drop a dino down any hole to store it: it won't get hungry or older. Tap the hole to bring one back, or look in the menu under Gardens."}])
	var go := Ui.confirm(Ui.pill("Dino Storage", Ui.MINT, 18))
	go.custom_minimum_size = Vector2(190, 54)
	go.pressed.connect(func():
		close(true)
		hud.garden.open_storage())
	var done := Ui.pill("Back up", Ui.BLUE, 18)
	done.custom_minimum_size = Vector2(150, 54)
	done.pressed.connect(close.bind(false))
	_sheet.buttons.add_child(go)
	_sheet.buttons.add_child(done)
	_sheet.visible = true
	create_tween().tween_method(_view.look_low, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	Sfx.play("open")


func close(to_garage := false) -> void:   # (to_garage: the music goes on, in there)
	if _show and not _sheet.visible:
		return   # (not in the middle of it)
	if _show and not to_garage:
		Music.play(Game.garden_id)
	Music.hush(false)
	queue_free()


func _exit_tree() -> void:
	Music.hush(false)
	Music.end_ambience()


func _process(delta: float) -> void:
	_t += delta
	var sz := Screen.size()
	_back.size = Vector2(240, 58)
	_back.position = Vector2((sz.x - 240.0) * 0.5, sz.y - 58.0 - 44.0)
	if _sheet.visible:
		var w := minf(600.0, sz.x - 24.0)
		_sheet.size = Vector2(w, 0)
		_sheet.position = Vector2((sz.x - w) * 0.5, sz.y - _sheet.get_combined_minimum_size().y - 18.0)
		_view.covered = 1.0 - _sheet.position.y / sz.y
	queue_redraw()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## The box and whoever's in it, seen from above, done up as the parking garage
## it is when you visit (garage.gd, the same colors: Tune.GARAGE): painted
## bays, and it's dark till the lights come on, one over each dino and then row
## after row of empty bays. It's so big that its bottom fills the picture,
## whatever the picture's shape (it's folded to fit: _fold), and the dinos in
## the middle of it look tiny. There's always room for more.
class BoxView extends SubViewportContainer:
	const MOST := 10          # dinos shown
	const TILT := [0.70, 1.06]   # how steeply it looks down (radians): right by the dinos, and from the top
	const BAY := 1.9          # how wide a bay is…
	const ROW := 5.2          # …and from one row of them to the next
	const CELLS := [[-1, 0], [0, 0], [1, 0], [-2, 0], [2, 0], [0, -1], [-1, -1], [1, -1], [-2, -1], [2, -1]]   # who parks where: along, and which row
	const LAMP := 3.6
	var near := 0.0           # 1: right by the dinos … 0: the whole box
	var _vp: SubViewport
	var _env: Environment
	var _cam: Camera3D
	var _sun: DirectionalLight3D
	var _card: Node3D
	var _who: Array[Racer] = []
	var _spots := []          # over each dino: {"light", "beam", "pool", "k"}
	var _rows := {}           # row -> the lights over its empty bays: {"pools", "k"}
	var _t := 0.0
	var _hi := 0.0
	var _low := 0.0           # moved up to leave room for a card along the bottom…
	var covered := 0.5        # …which covers this share of the picture
	var _ink_k := 1.0
	var _fold_for := 0.0

	func _init() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.msaa_3d = Viewport.MSAA_4X
		_vp.size = Vector2i(64, 64)
		add_child(_vp)
		var G: Dictionary = Tune.GARAGE
		var we := WorldEnvironment.new()
		_env = Environment.new()
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = G.BLACK
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = G.DARK_LIGHT
		we.environment = _env
		_vp.add_child(we)
		_sun = DirectionalLight3D.new()   # (what all the lamps together throw about, for the cartoon shading)
		_sun.rotation_degrees = Vector3(-58, -24, 0)
		_vp.add_child(_sun)
		_cam = Camera3D.new()
		_cam.fov = 30.0
		_vp.add_child(_cam)
		_card = Node3D.new()
		_vp.add_child(_card)

	func _put(m: Mesh, at: Vector3, c: Color, line := 0.0, turn := Vector3.ZERO, emit := 0.0) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Look.flat(c, line)
		if emit > 0.0:
			mi.material_override.set_shader_parameter("emit", emit)
		mi.position = at
		mi.rotation = turn
		_card.add_child(mi)
		return mi

	func _cube(sz: Vector3) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = sz
		return b

	func _words(text: String, at: Vector3, px: float, c: Color, font: Font) -> Label3D:
		var l := Label3D.new()
		l.text = text
		l.font = font
		l.font_size = 120
		l.pixel_size = px / 120.0
		l.outline_size = 0
		l.shaded = true
		l.modulate = c
		l.position = at
		_card.add_child(l)
		return l

	func _glow(m: Mesh, pool: bool, at: Vector3, to: Node) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/spot_beam.gdshader")
		mat.set_shader_parameter("color", Tune.GARAGE.SPOT_COLOR)
		mat.set_shader_parameter("pool", pool)
		mat.set_shader_parameter("strength", 0.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at
		to.add_child(mi)
		return mi

	func _pool_mesh() -> PlaneMesh:
		var q := PlaneMesh.new()
		q.size = Vector2(2.35, 2.9)
		return q

	## The cardboard: as wide and deep as the picture's shape needs, its walls
	## just inside the edges, the flaps going off over them, and as many bays
	## as fit on its bottom.
	func _fold(wide: float) -> void:
		_fold_for = wide
		for c in _card.get_children():
			_card.remove_child(c)
			c.queue_free()
		var G: Dictionary = Tune.GARAGE
		var card := Color("#dfa870")
		var high := _view_h(0.0, wide)
		var w := high * wide * 0.86
		var d := high * 1.02
		var h := high * 0.16
		var t := 0.12
		_put(_cube(Vector3(90, 1, 90)), Vector3(0, -0.6, 0), Color("#241a2c"))   # (the earth it stands on)
		_put(_cube(Vector3(w, t, d)), Vector3(0, -t * 0.5, 0), G.FLOOR)
		_put(_cube(Vector3(w, h, t)), Vector3(0, h * 0.5, -d * 0.5), card, 2.6)
		_put(_cube(Vector3(w, h, t)), Vector3(0, h * 0.5, d * 0.5), card.darkened(0.2), 2.6)
		var up := h * 0.24   # the level's painted stripe, with its line of neon, right round the walls
		_put(_cube(Vector3(w, h * 0.13, 0.03)), Vector3(0, up, -d * 0.5 + t * 0.6), G.BAND)
		_put(_cube(Vector3(w, h * 0.024, 0.05)), Vector3(0, up + h * 0.085, -d * 0.5 + t * 0.7), G.NEON, 0.0, Vector3.ZERO, 1.2)
		_put(_cube(Vector3(w, h * 0.09, 0.02)), Vector3(0, h * 0.92, -d * 0.5 + t * 0.6), card.lightened(0.25))   # packing tape
		for s in [-1.0, 1.0]:
			_put(_cube(Vector3(t, h, d)), Vector3(s * w * 0.5, h * 0.5, 0), card.darkened(0.08), 2.6)
			_put(_cube(Vector3(0.03, h * 0.13, d)), Vector3(s * (w * 0.5 - t * 0.6), up, 0), G.BAND)
			_put(_cube(Vector3(0.05, h * 0.024, d)), Vector3(s * (w * 0.5 - t * 0.7), up + h * 0.085, 0), G.NEON, 0.0, Vector3.ZERO, 1.2)
			_put(_cube(Vector3(high * 0.4, t, d * 0.99)), Vector3(s * (w * 0.5 + high * 0.19), h - high * 0.05, 0), card.lightened(0.06), 2.6, Vector3(0, 0, -s * 0.28))
			_put(_cube(Vector3(w * 0.99, t, high * 0.4)), Vector3(0, h - high * 0.05, s * (d * 0.5 + high * 0.19)), card.lightened(0.1), 2.6, Vector3(s * 0.28, 0, 0))
		var l := _words("TOTALLY EMPTY", Vector3(0, h * 0.6, -d * 0.5 + t), minf(h * 0.42, w * 0.105), Color("#3a2010"), Look.hand_font())   # (on the far wall)
		l.rotation.z = 0.012
		_bays(w, d)
		Look.fuse(_card)
		_ink_k = -1.0

	## Row after row of painted bays.
	func _bays(w: float, d: float) -> void:
		var G: Dictionary = Tune.GARAGE
		var dark := Color("#1c1823")
		var side := int((w * 0.5 - BAY * 0.5 - 0.35) / BAY)
		var deep := int((d * 0.5 - 2.3) / ROW)
		var hat := CylinderMesh.new()   # (the lamps over the dinos; the others are out of sight up there)
		hat.top_radius = 0.06
		hat.bottom_radius = 0.2
		hat.height = 0.16
		hat.radial_segments = 20
		var plane := _pool_mesh()
		var taken := CELLS.slice(0, _who.size())
		_rows.clear()
		var n := 0
		for r in range(-deep, deep + 1):
			var z := r * ROW
			var st := SurfaceTool.new()
			for i in range(-side, side + 1):
				var x := i * BAY
				n += 1
				for s in ([-0.5, 0.5] if i == side else [-0.5]):
					_put(_cube(Vector3(0.09, 0.012, 3.3)), Vector3(x + s * BAY, 0.006, z - 0.05), G.LINE)
				_put(_cube(Vector3(1.1, 0.13, 0.19)), Vector3(x, 0.065, z - 1.45), Color("#ffd23f"))   # what your wheels bump into
				for s in [-0.33, 0.0, 0.33]:
					_put(_cube(Vector3(0.15, 0.135, 0.195)), Vector3(x + s, 0.066, z - 1.45), dark)
				_words("%02d" % n, Vector3(x, 0.02, z + 1.15), 0.46, G.LINE, Ui.title_font()).rotation.x = -PI * 0.5
				if [i, r] in taken:
					_put(hat, Vector3(x, LAMP + 0.06, z), Color("#6a6280"))
				else:
					st.append_from(plane, 0, Transform3D(Basis.IDENTITY, Vector3(x, 0.022, z)))
			for i in range(-side + 1, side, 3):   # which way to drive
				var a := _words("→", Vector3(i * BAY, 0.02, z + 2.55), 0.95, G.LINE, Look.hand_font())
				a.rotation.x = -PI * 0.5
			var glow := _glow(st.commit(), true, Vector3.ZERO, _card)
			_rows[r] = {"pools": glow, "k": 0.0}

	## How many metres of the box's bottom the picture is tall.
	func _view_h(n: float, wide: float) -> float:
		var far := 19.0 * pow(maxf(1.0, 1.5 / wide), 0.55)   # (a tall phone sees further down, so they look just as small)
		return lerpf(far, 4.6, n)

	func _aim(wide: float) -> void:
		var high := _view_h(near, wide)
		if wide < 1.35:   # (a tall picture: wide enough for the three of them, close up)
			high = lerpf(high, maxf(high, 6.1 / wide), near)
		var off := high * 0.5 / tan(deg_to_rad(_cam.fov * 0.5))
		var to := Vector3(0, 0.85 * near, high * 0.56 * covered * _low)
		var tilt: float = lerpf(TILT[1], TILT[0], near)
		_cam.look_at_from_position(to + Vector3(0, sin(tilt), cos(tilt)) * off, to)

	func look_low(k: float) -> void:
		_low = k

	## Who's in it: dozing in the middle bays, and further out as it fills up.
	func fill(all: Array) -> void:
		var G: Dictionary = Tune.GARAGE
		for r in _who:
			r.queue_free()
		for s in _spots:
			for k in ["light", "beam", "pool"]:
				s[k].queue_free()
		_who.clear()
		_spots.clear()
		var some := all.slice(-MOST)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.16
		cone.bottom_radius = 0.98
		cone.height = LAMP
		cone.radial_segments = 32
		cone.cap_top = false
		cone.cap_bottom = false
		for i in some.size():
			var r := Racer.new()
			_vp.add_child(r)
			r.setup(some[i])
			var at := Vector3(CELLS[i][0] * BAY, 0, CELLS[i][1] * ROW)
			r.position = at
			r.rotation.y = CELLS[i][0] * -0.22
			r.mode = "nap"
			r.add_child(Look.contact_shadow(0.9 * some[i].size()))
			_who.append(r)
			var light := SpotLight3D.new()
			light.light_color = G.SPOT_COLOR
			light.spot_range = 8.0
			light.spot_angle = 22.0
			light.spot_angle_attenuation = 0.6
			light.spot_attenuation = 0.5
			light.visible = false
			_vp.add_child(light)
			light.look_at_from_position(at + Vector3(0, LAMP + 0.8, 0.9), at + Vector3(0, 0.3, 0), Vector3.FORWARD)
			_spots.append({"light": light, "k": 0.0, "beam": _glow(cone, false, at + Vector3(0, LAMP * 0.5, 0), _vp), "pool": _glow(_pool_mesh(), true, at + Vector3(0, 0.024, 0), _vp)})
		_fold_for = 0.0
		_ink_k = -1.0

	## The ink line goes by the picture's height: on a tall phone it'd come out
	## far too thick.
	func _ink(k: float) -> void:
		_ink_k = k
		for mi in Look.meshes(_vp):
			var m := Look.own(mi)
			if m and m.next_pass is ShaderMaterial:
				if not mi.has_meta("ink"):
					mi.set_meta("ink", float(m.next_pass.get_shader_parameter("width")))
				m.next_pass.set_shader_parameter("width", float(mi.get_meta("ink")) * k)

	## The light over a dino: 0 off … 1 on. It wakes up when it's on for good.
	func spot(i: int, k: float) -> void:
		if i < _spots.size():
			_spots[i].k = k

	func wake(i: int) -> void:
		if i < _who.size():
			_who[i]._hop = 1.0
			_who[i].mode = "cheer"

	## The lights over a row's empty bays (rows count out from the dinos').
	func row(r: int, k: float) -> void:
		if _rows.has(r):
			_rows[r].k = k

	func rows() -> int:
		return _rows.keys().max() if not _rows.is_empty() else 0

	func hello() -> void:
		_hi = 2.6

	func _process(delta: float) -> void:
		_t += delta
		_hi = maxf(0.0, _hi - delta)
		var G: Dictionary = Tune.GARAGE
		var web := Look.light(1.0)
		var on := 0.0
		for i in _who.size():
			var s: Dictionary = _spots[i]
			on += s.k / _who.size()
			s.light.visible = s.k > 0.0
			s.light.light_energy = G.SPOT * s.k * (G.WEB if web < 1.0 else 1.0)
			s.beam.material_override.set_shader_parameter("strength", G.BEAM * s.k * lerpf(0.55, 1.0, near))
			s.pool.material_override.set_shader_parameter("strength", G.POOL_LIGHT * 1.25 * s.k)
			var up: bool = _who[i].mode != "nap"
			if up:
				_who[i].mode = "cheer" if _hi > 0.0 or _who[i]._hop > 0.0 or fmod(_t + i * 2.3, 9.0) < 1.0 else "stand"
			_who[i].rotation.x = lerpf(_who[i].rotation.x, -0.34 if up else 0.0, 1.0 - exp(-7.0 * delta))   # (leaning back to look up at you)
			_who[i].position.y = lerpf(_who[i].position.y, 0.16 if up else 0.0, 1.0 - exp(-7.0 * delta))
		var lit := 0.0
		for r in _rows:
			lit += _rows[r].k / _rows.size()
			_rows[r].pools.material_override.set_shader_parameter("strength", G.POOL_LIGHT * 1.15 * _rows[r].k)
		_sun.light_color = Color(G.DARK_LIGHT).lerp(G.SPOT_COLOR, 0.75 * lit)
		_sun.light_energy = web * (lerpf(0.10, 0.20, on) + 0.34 * lit)
		_env.ambient_light_energy = web * (lerpf(0.10, 0.18, on) + 0.10 * lit)
		if size.y < 8.0:
			return
		var wide := size.x / size.y
		if absf(wide - _fold_for) > 0.02:
			var was := _rows
			_fold(wide)
			for r in _rows:   # (a phone turned round in the middle of it)
				_rows[r].k = was[r].k if was.has(r) else (1.0 if lit > 0.5 else 0.0)
		var ink := clampf(wide / 1.5, 0.3, 1.0) * lerpf(0.72, 1.0, near)
		if absf(ink - _ink_k) > 0.03:
			_ink(ink)
		_aim(wide)
