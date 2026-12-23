class_name HolePeek
extends Control
## Looking down the hole (hole.gd): pitch dark, and noises,
## and not a word about it. Once three dinos
## are down there the lights come on instead: they're all perfectly fine, in
## a comically big cardboard box, and Dino Storage is open.

const DARK := Color("#050308")
var hud: Node
var _back: Button
var _sheet: HudParts.Sheet
var _view: BoxView
var _veil: ColorRect
var _t := 0.0
var _noise := 0.6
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
	if _show:
		_view = BoxView.new()
		_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_view)
		_view.fill(Game.pit)
		_view.near = 1.0
		_view.lamp(0.0)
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


## The dark, a little too long; a click; and there they are.
func _reveal() -> void:
	await get_tree().create_timer(3.9).timeout
	if not is_inside_tree():
		return
	_lit = true
	Sfx.play("click")
	_veil.color.a = 0.0
	for k in [1.0, 0.15, 0.9, 0.3, 1.0]:   # (an old bulb, flickering on)
		_view.lamp(k)
		await get_tree().create_timer(0.07).timeout
		if not is_inside_tree():
			return
	_view.hello()
	Music.sting("win")
	var who: Array = Game.pit.map(func(d): return d.name)
	Game.light_the_hole()
	# …and back, and back, until you can see how big that box is.
	await get_tree().create_timer(1.7).timeout
	if not is_inside_tree():
		return
	Sfx.play("whoosh", 0.7)
	create_tween().tween_property(_view, "near", 0.0, 2.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(3.6).timeout
	if not is_inside_tree():
		return
	_sheet.head("They're completely fine", Ui.hot(Ui.LEMON))
	_sheet.fill(["%s and %s have been down here the whole time, in a cardboard box the size of… well. It goes on for a while." % [", ".join(who.slice(0, -1)), who[-1]],
		{"news": "📦 Dino Storage is open!"},
		{"small": "Drop a dino down any hole to store it: it won't get hungry or older. Tap the hole to bring one back, or look in the menu under Gardens."}])
	var go := Ui.confirm(Ui.pill("Dino Storage", Ui.MINT, 18))
	go.custom_minimum_size = Vector2(190, 54)
	go.pressed.connect(func():
		close()
		hud.toggle_tray("box"))
	var done := Ui.pill("Back up", Ui.BLUE, 18)
	done.custom_minimum_size = Vector2(150, 54)
	done.pressed.connect(close)
	_sheet.buttons.add_child(go)
	_sheet.buttons.add_child(done)
	_sheet.visible = true
	create_tween().tween_method(_view.look_low, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	Sfx.play("open")


func close() -> void:
	if _show and not _sheet.visible:
		return   # (not in the middle of it)
	Music.hush(false)
	queue_free()


func _exit_tree() -> void:
	Music.hush(false)


func _process(delta: float) -> void:
	_t += delta
	var sz := Screen.size()
	_back.size = Vector2(240, 58)
	_back.position = Vector2((sz.x - 240.0) * 0.5, sz.y - 58.0 - 44.0)
	if _sheet.visible:
		var w := minf(600.0, sz.x - 24.0)
		_sheet.size = Vector2(w, 0)
		_sheet.position = Vector2((sz.x - w) * 0.5, sz.y - _sheet.get_combined_minimum_size().y - 18.0)
	if not _lit:
		_noise -= delta
		if _noise <= 0.0:
			Sfx.play(["drone", "drip", "growl", "drip"].pick_random(), randf_range(0.85, 1.1))
			_noise = randf_range(1.1, 2.0)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## The box and whoever's in it, seen from above: for the reveal, and small at
## the top of the Dino Storage tray. The box is so big that its bottom fills
## the picture, whatever the picture's shape (it's folded to fit: _fold), and
## the dinos in the middle of it look tiny. There's always room for more.
class BoxView extends SubViewportContainer:
	const MOST := 10          # dinos shown (the tiles under it have everyone)
	const TILT := [0.70, 1.06]   # how steeply it looks down (radians): right by the dinos, and from the top
	var close_up := false     # (the tray's: a little nearer)
	var near := 0.0           # 1: right by the dinos … 0: the whole box
	var _vp: SubViewport
	var _shade: MeshInstance3D
	var _env: Environment
	var _cam: Camera3D
	var _sun: DirectionalLight3D
	var _card: Node3D
	var _who: Array[Racer] = []
	var _t := 0.0
	var _hi := 0.0
	var _low := 0.0           # moved up to leave room for a card along the bottom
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
		var we := WorldEnvironment.new()
		_env = Environment.new()
		_env.background_mode = Environment.BG_COLOR
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color("#ffe6c4")
		we.environment = _env
		_vp.add_child(we)
		_sun = DirectionalLight3D.new()   # (the bulb's light, for the cartoon shading)
		_sun.rotation_degrees = Vector3(-58, -24, 0)
		_sun.shadow_enabled = true
		_sun.directional_shadow_max_distance = 60.0
		_vp.add_child(_sun)
		_cam = Camera3D.new()
		_cam.fov = 30.0
		_vp.add_child(_cam)
		_card = Node3D.new()
		_vp.add_child(_card)
		_put(_vp, _cube(Vector3(90, 1, 90)), Vector3(0, -0.6, 0), Color("#6b4632"))   # (the earth it stands on)
		_things()
		lamp(1.0)

	func _put(to: Node, m: Mesh, at: Vector3, c: Color, line := 0.0, turn := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Look.flat(c, line)
		mi.position = at
		mi.rotation = turn
		to.add_child(mi)
		return mi

	func _cube(sz: Vector3) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = sz
		return b

	func _round(r: float, h: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = h
		c.radial_segments = 40
		return c

	## What they've made themselves at home with: a rug, a lamp and snacks.
	func _things() -> void:
		_put(_vp, _round(2.5, 0.03), Vector3(0, 0.075, 0.1), Color("#8bd7ea"), 2.0)
		_put(_vp, _round(1.95, 0.03), Vector3(0, 0.09, 0.1), Color("#fff6e2"))
		_put(_vp, _round(1.4, 0.03), Vector3(0, 0.105, 0.1), Color("#f4989a"))
		_put(_vp, _round(0.05, 1.5), Vector3(-2.9, 0.8, -1.0), Color("#17121f"))
		_put(_vp, _round(0.3, 0.08), Vector3(-2.9, 0.08, -1.0), Color("#4b4159"), 2.0)
		var hat := _round(0.45, 0.42)
		hat.top_radius = 0.24
		_shade = _put(_vp, hat, Vector3(-2.9, 1.7, -1.0), Color("#fbdf72"), 2.4)
		for q in [[Vector3(2.9, 0.12, 0.9), 0.5, "#ff6f78"], [Vector3(3.35, 0.12, 0.25), -0.7, "#35d583"], [Vector3(-2.7, 0.12, 1.5), 1.9, "#c765f2"]]:   # (snack wrappers)
			_put(_vp, _cube(Vector3(0.42, 0.1, 0.58)), q[0], Color(q[2]), 2.0, Vector3(0, q[1], 0.12))

	## The cardboard: as wide and deep as the picture's shape needs, its walls
	## just inside the edges, the flaps going off over them.
	func _fold(wide: float) -> void:
		_fold_for = wide
		for c in _card.get_children():
			_card.remove_child(c)
			c.queue_free()
		var card := Color("#d2a16a")
		var inside := Color("#c08f5a")
		var high := _view_h(0.0, wide)
		var w := high * wide * 0.86
		var d := high * 1.02
		var h := high * 0.16
		var t := 0.12
		_put(_card, _cube(Vector3(w, t, d)), Vector3(0, 0, 0), inside)
		_put(_card, _cube(Vector3(w, 0.02, high * 0.05)), Vector3(0, 0.065, 0), inside.lightened(0.16))   # tape along the seam
		_put(_card, _cube(Vector3(w, h, t)), Vector3(0, h * 0.5, -d * 0.5), inside.darkened(0.06), 2.6)
		_put(_card, _cube(Vector3(w, h, t)), Vector3(0, h * 0.5, d * 0.5), inside.darkened(0.2), 2.6)
		for s in [-1.0, 1.0]:
			_put(_card, _cube(Vector3(t, h, d)), Vector3(s * w * 0.5, h * 0.5, 0), inside.darkened(0.12), 2.6)
			_put(_card, _cube(Vector3(high * 0.4, t, d * 0.99)), Vector3(s * (w * 0.5 + high * 0.19), h - high * 0.05, 0), card.lightened(0.06), 2.6, Vector3(0, 0, -s * 0.28))
			_put(_card, _cube(Vector3(w * 0.99, t, high * 0.4)), Vector3(0, h - high * 0.05, s * (d * 0.5 + high * 0.19)), card.lightened(0.1), 2.6, Vector3(s * 0.28, 0, 0))
		var l := Label3D.new()   # (on the far wall)
		l.text = "TOTALLY EMPTY"
		l.font = Look.hand_font()
		l.font_size = 120
		l.pixel_size = minf(h * 0.62 / 120.0, w * 0.8 / 900.0)
		l.outline_size = 0
		l.modulate = Color("#4a2f1c")
		l.position = Vector3(0, h * 0.5, -d * 0.5 + t)
		l.rotation.z = 0.012
		_card.add_child(l)
		_ink_k = -1.0

	## How many metres of the box's bottom the picture is tall.
	func _view_h(n: float, wide: float) -> float:
		var far := 8.5 if close_up else 19.0 * pow(maxf(1.0, 1.5 / wide), 0.55)   # (a tall phone sees further down, so they look just as small)
		return lerpf(far, 4.6, n)

	func _aim(wide: float) -> void:
		var high := _view_h(near, wide)
		if wide < 1.0:   # (a tall picture: wide enough for the three of them, close up)
			high = lerpf(high, maxf(high, 5.2 / wide), near)
		var off := high * 0.5 / tan(deg_to_rad(_cam.fov * 0.5))
		var to := Vector3(0, 0.85 * near, high * 0.27 * _low)
		var tilt: float = lerpf(TILT[1], TILT[0], near)
		_cam.look_at_from_position(to + Vector3(0, sin(tilt), cos(tilt)) * off, to)

	func look_low(k: float) -> void:
		_low = k

	## Who's in it: round the rug, and further out as it fills up.
	func fill(all: Array) -> void:
		for r in _who:
			r.queue_free()
		_who.clear()
		var some := all.slice(-MOST)
		var n := some.size()
		for i in n:
			var r := Racer.new()
			_vp.add_child(r)
			r.setup(some[i])
			if n <= 3:
				r.position = Vector3((i - (n - 1) * 0.5) * 1.6, 0.12, -0.35 if i % 2 else 0.25)
				r.rotation.y = (i - (n - 1) * 0.5) * -0.25
			else:
				var a := TAU * i / minf(n, 6.0) + (0.5 if i >= 6 else 0.0)
				r.position = Vector3(sin(a) * (1.75 if i < 6 else 3.9), 0.12, cos(a) * (1.35 if i < 6 else 2.9))
				r.rotation.y = randf_range(-0.7, 0.7)
			r.rotation.x = -0.34   # (leaning back to look up at you)
			r.position.y += 0.16
			_who.append(r)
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

	func lamp(k: float) -> void:
		var web := Look.light(1.0)
		_sun.light_energy = 0.8 * k * web
		_env.ambient_light_energy = lerpf(0.0, 0.42, k) * (0.62 if web < 1.0 else 1.0)
		_env.background_color = Color("#3a2318") * k
		Look.param(_shade, "emit", 0.9 * k)

	func hello() -> void:
		_hi = 2.6

	func _process(delta: float) -> void:
		_t += delta
		_hi = maxf(0.0, _hi - delta)
		for i in _who.size():
			_who[i].mode = "cheer" if _hi > 0.0 or fmod(_t + i * 2.3, 9.0) < 1.0 else "stand"
		if size.y < 8.0:
			return
		var wide := size.x / size.y
		if absf(wide - _fold_for) > 0.02:
			_fold(wide)
		var ink := clampf(wide / 1.5, 0.3, 1.0) * lerpf(0.72, 1.0, near)
		if absf(ink - _ink_k) > 0.03:
			_ink(ink)
		_aim(wide)
