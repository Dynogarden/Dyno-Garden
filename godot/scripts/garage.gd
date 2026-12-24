class_name Garage
extends Node3D
## Dino Storage: the box down the hole (hole_peek.gd) has been done up as a
## parking garage. It's dark; every stored dino dozes in its own bay between
## painted lines, and a spotlight comes on over the one you've picked, which
## wakes up and shows itself off. ❮ ❯ (or tapping a dino) goes along the bays,
## dragging turns the dino round, and Bring out sends it up into the garden
## you're in. Opened from the menu (Gardens), a hole, or garden.open_storage;
## its numbers are Tune.GARAGE. Test: --garage[=N] (N dinos to fill it with).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal leave

var garden: Node
var at := 0                       # the bay that's picked
var _cam: Camera3D
var _set: Node3D                  # the lines, lamps and pillars (built again when a dino leaves)
var _in := {}                     # bay -> the Racer asleep in it
var _spot: SpotLight3D
var _spill: OmniLight3D           # a little of its light on the cardboard behind
var _beam: MeshInstance3D
var _pool: MeshInstance3D
var _lamps := {}                  # bay -> its lamp's bulb (hanging with the rest of it from a hook, so it can swing)
var _nums := {}                   # bay -> its painted number
var _lit := 0.0                   # the spotlight, 0 to 1 (it flickers on)
var _x := 0.0                     # where along the bays the camera is
var _t := 0.0
var _show_t := 0.0                # since the light came on
var _turned := NAN                # dragged round to here
var _drag := {}
var _closed_for := -1             # how many were left when they last moved along
var _busy := false                # somebody's on the way out
var lift: Lift = null             # …and this is how
var pit: MeshInstance3D           # the hole his lid covers
var fill: OmniLight3D             # so you can see his face
var bronto: Bronto                # under the picked bay: its floor is taped to his head

var _ui: CanvasLayer
var _root: Control
var _frame: HudParts.Frame
var _title: Label
var _leave: HudParts.StripButton
var _panel: PanelContainer
var _strip: StyleBoxFlat
var _name: Label
var _about: Label
var _count: Label
var _rows := {}
var _stats: VBoxContainer
var _out: Button


func setup(g: Node) -> void:
	garden = g
	at = maxi(0, Game.box.size() - 1)   # (whoever was put away last)
	_x = _bay_x(at)
	_cam = Camera3D.new()
	_cam.near = 0.4
	add_child(_cam)
	_cam.make_current()
	var G: Dictionary = Tune.GARAGE
	var back := DirectionalLight3D.new()   # just enough, from behind, to find their edges in the dark
	back.rotation_degrees = Vector3(-38, 160, 0)
	back.light_color = G.DARK_LIGHT
	back.light_energy = Look.light(G.DARK)
	add_child(back)
	_spot = SpotLight3D.new()
	_spot.light_color = G.SPOT_COLOR
	_spot.spot_range = 9.0
	_spot.spot_angle = 27.0
	_spot.spot_angle_attenuation = 0.6
	_spot.spot_attenuation = 0.5
	add_child(_spot)
	_spill = OmniLight3D.new()
	_spill.light_color = G.SPOT_COLOR
	_spill.omni_range = 5.5
	add_child(_spill)
	# The hole under the picked bay's lid and the light on whoever comes up it
	# (lift.gd) are there all along: things that turn up later make phones stop
	# to get ready for them. So are the lights, turned right down.
	fill = OmniLight3D.new()
	fill.light_color = Color("#fff0d8")
	fill.omni_range = 7.0
	fill.omni_attenuation = 0.8
	fill.light_energy = 0.0
	add_child(fill)
	pit = MeshInstance3D.new()
	var pq := PlaneMesh.new()
	pq.size = Vector2.ONE * float(Tune.LIFT.LID)
	pit.mesh = pq
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/hole.gdshader")
	pm.set_shader_parameter("square", true)
	pm.set_shader_parameter("radius", Tune.LIFT.LID * 0.5)
	pm.set_shader_parameter("wall", Tune.LIFT.CARD)
	pit.material_override = pm
	add_child(pit)
	var c := CylinderMesh.new()
	c.top_radius = 0.2
	c.bottom_radius = G.POOL
	c.height = G.LAMP_Y
	c.radial_segments = 40
	c.cap_top = false
	c.cap_bottom = false
	_beam = _glow(c, false)
	var q := PlaneMesh.new()
	q.size = Vector2(G.POOL, G.POOL) * 2.3
	_pool = _glow(q, true)
	bronto = Bronto.new()
	add_child(bronto)
	_build()
	_build_ui()
	_pick(at, false)


static func environment() -> Environment:
	var G: Dictionary = Tune.GARAGE
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = G.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = G.DARK_LIGHT
	e.ambient_light_energy = Look.light(G.AMBIENT)
	return e


static func _bay_x(i: int) -> float:
	return i * float(Tune.GARAGE.BAY)


# ---- The garage ----

func _glow(m: Mesh, pool: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/spot_beam.gdshader")
	mat.set_shader_parameter("color", Tune.GARAGE.SPOT_COLOR)
	mat.set_shader_parameter("pool", pool)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _put(m: Mesh, p: Vector3, col: Color, line := 0.0, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Look.flat(col, line)
	if emit > 0.0:
		mi.material_override.set_shader_parameter("emit", emit)
	mi.position = p
	_set.add_child(mi)
	return mi


func _slab(s: Vector3, p: Vector3, col: Color, line := 0.0, emit := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return _put(b, p, col, line, emit)


func _words(text: String, p: Vector3, px: float, col: Color, flat := false, font: Font = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font if font else Look.hand_font()
	l.font_size = 120
	l.pixel_size = px / 120.0
	l.outline_size = 0
	l.shaded = true
	l.modulate = col
	l.position = p
	if flat:
		l.rotation.x = -PI * 0.5
	_set.add_child(l)
	return l


## The box's cardboard walls, bays for everyone (and a few to spare), and
## a lamp over each.
func _build() -> void:
	if _set:
		_set.queue_free()
	_set = Node3D.new()
	add_child(_set)
	_lamps.clear()
	_nums.clear()
	_in.clear()
	var G: Dictionary = Tune.GARAGE
	var b: float = G.BAY
	var n := maxi(Game.box.size(), 1)
	var from: int = -G.SPARE
	var to: int = n + G.SPARE
	var wide: float = (to - from + 1) * b
	var mid: float = (from + to - 1) * 0.5 * b
	var back := -3.1
	var high := 4.7
	var card := Color("#dfa870")
	var hooks := {}
	_slab(Vector3(wide, 0.2, 16), Vector3(mid, -0.1, 3.0), G.FLOOR)
	_slab(Vector3(wide, high, 0.2), Vector3(mid, high * 0.5, back), card)
	for y in [0.34, 3.5]:   # packing tape along the wall…
		_slab(Vector3(wide, 0.2, 0.02), Vector3(mid, y, back + 0.11), card.lightened(0.25))
	_slab(Vector3(wide, 0.34, 0.03), Vector3(mid, 1.25, back + 0.11), G.BAND)   # …and the level's painted stripe
	_slab(Vector3(wide, 0.05, 0.06), Vector3(mid, 1.47, back + 0.13), G.NEON, 0.0, 1.2)
	_slab(Vector3(wide, 0.2, 16), Vector3(mid, high + 0.1, 3.0), card.darkened(0.45))
	for z in [-1.9, -1.55]:   # pipes along the ceiling
		_slab(Vector3(wide, 0.13, 0.13), Vector3(mid, high - 0.22, z), Color("#6d7488") if z < -1.7 else Color("#a8574f"))
	for i in range(from, to + 1):
		var x := (i - 0.5) * b
		_slab(Vector3(0.11, 0.012, 4.3), Vector3(x, 0.006, -0.35), G.LINE)   # the lines between bays
		if posmod(i, 3) == 0:   # a cardboard post, striped at the bottom
			_slab(Vector3(0.52, high, 0.52), Vector3(x, high * 0.5, back + 0.55), card.lightened(0.04), 2.0)
			for k in 4:
				_slab(Vector3(0.545, 0.2, 0.545), Vector3(x, 0.12 + k * 0.2, back + 0.55), [Color("#ffd23f"), Color("#1c1823")][k % 2])
			_words("%s%d" % [["A", "B", "C", "D"][posmod(i / 3, 4)], 1], Vector3(x, 2.35, back + 0.83), 0.42, G.LINE, false, Ui.title_font())
		if i == to:
			continue
		var cx := i * b
		_slab(Vector3(1.5, 0.16, 0.24), Vector3(cx, 0.08, -2.1), Color("#ffd23f"))   # what your wheels bump into
		for s in [-0.45, 0.0, 0.45]:
			_slab(Vector3(0.2, 0.165, 0.245), Vector3(cx + s, 0.08, -2.1), Color("#1c1823"))
		if i >= 0:
			_nums[i] = _words("%02d" % (i + 1), Vector3(cx, 0.02, 1.4), 0.62, G.LINE, true, Ui.title_font())
		var hat := CylinderMesh.new()
		hat.top_radius = 0.1
		hat.bottom_radius = 0.34
		hat.height = 0.3
		hat.radial_segments = 24
		var hook := Node3D.new()
		hook.position = Vector3(cx, high, G.LAMP_Z)
		hooks[i] = hook
		var bulb := SphereMesh.new()
		bulb.radius = 0.17
		bulb.height = 0.2
		var parts := [_put(hat, Vector3(0, G.LAMP_Y + 0.13 - high, 0), Color("#2b2638"), 1.6),
			_slab(Vector3(0.04, high - G.LAMP_Y, 0.04), Vector3(0, (G.LAMP_Y - high) * 0.5 + 0.2, 0), Color("#1c1823")),
			_put(bulb, Vector3(0, G.LAMP_Y - high, 0), Color("#4b4636"))]
		for part in parts:
			_set.remove_child(part)
			hook.add_child(part)
		_lamps[i] = parts[2]
	for i in range(from, to + 1, 2):   # which way to drive
		_words("→", Vector3(i * b, 0.02, 3.0), 1.2, Color(G.LINE, 0.8), true)
	var said := ["TOTALLY EMPTY", "THIS WAY UP  ↑", "NO HONKING", "FRAGILE"]
	for i in range(from, to):
		if posmod(i, 3) == 1:   # (in the middle, between two posts)
			var l := _words(said[posmod(i / 3, said.size())], Vector3(i * b, 2.5, back + 0.115), 0.74, Color("#3a2010"))
			l.rotation.z = [0.02, -0.03, 0.015, -0.02][posmod(i, 4)]
	Look.fuse(_set)
	for i in hooks:
		_set.add_child(hooks[i])


# ---- Who's in it ----

## Dinos near the light are there; the rest wait till you get near them (one
## a frame, so walking along a full garage stays smooth).
func _park(all_now := false) -> void:
	var see: int = Tune.GARAGE.SEE
	for i in _in.keys():
		if absi(i - at) > see + 2:
			_in[i].queue_free()
			_in.erase(i)
	for off in see * 2 + 1:
		var i := at + (off + 1) / 2 * (1 if off % 2 else -1)
		if i < 0 or i >= Game.box.size() or _in.has(i):
			continue
		var r := Racer.new()
		_set.add_child(r)
		r.setup(Game.box[i])
		r.position = Vector3(_bay_x(i), Tune.LIFT_Y if i == at else 0.0, 0)
		r.rotation.y = _angle(i)
		r.mode = "nap"
		r.set_meta("sunk", Sunk.dress(r))   # (ready to go up the hole)
		r.add_child(Look.contact_shadow(0.95 * Game.box[i].size()))
		_in[i] = r
		if not all_now:
			return


## How it's parked: not all dead straight.
func _angle(i: int) -> float:
	return [0.32, -0.12, 0.2, -0.28][posmod(i, 4)]


func _pick(i: int, moved := true) -> void:
	var old: Racer = _in.get(at)
	if old:
		old.mode = "nap"
		old.position.y = 0.0
	if _lamps.has(at):
		Look.param(_lamps[at], "emit", 0.0)
	at = i
	_show_t = 0.0
	_lit = 0.0
	_turned = NAN
	_park(not moved)
	if _in.has(at):
		_in[at].position.y = Tune.LIFT_Y
		_in[at].visible = true
	for k in _nums:
		_nums[k].visible = k != at   # (that one's on his lid)
	_settle()
	_fill()


func _step(by: int) -> void:
	if _busy or Game.box.size() < 2:
		return
	Sfx.play("tick")
	_pick(posmod(at + by, Game.box.size()))


## Up it goes into the garden, on the bronto's head (lift.gd): the whole ride
## the first time and for the last one down here, a short one otherwise.
func bring_out() -> void:
	if _busy or Game.box.is_empty():
		return
	if not Game.garden_has_room():
		_frame.say("%s is full (%d dinos and eggs at most). Make some room first." % [Tune.GARDENS[Game.garden_id].label, Tune.GARDEN_MAX])
		Sfx.play("no")
		return
	_busy = true
	_out.disabled = true
	_park(true)
	var who: Racer = _in[at]
	_in.erase(at)
	var nm: String = who.data.name
	lift = Lift.new()
	add_child(lift)
	lift.over.connect(_lifted.bind(nm))
	lift.setup(self, who, not Game.hole.get("lifted", false) or Game.box.size() == 1)


func _lifted(nm: String) -> void:
	lift = null
	_busy = false
	_out.disabled = false
	if Game.box.is_empty():
		leave.emit()
		Game.say("%s is back in the garden! 🦕" % nm)
		return
	_frame.say("%s is up in the garden! 🦕" % nm)
	_close_ranks()
	_pick(at)


## Everyone past the bay that's just emptied moves along one. (Nothing's
## built again: that took phones a moment.)
func _close_ranks() -> void:
	if _in.size() > 0 and _closed_for == Game.box.size():
		return
	_closed_for = Game.box.size()
	var was := _in
	_in = {}
	for i: int in was:
		var j := i - 1 if i > at else i
		_in[j] = was[i]
		was[i].position.x = _bay_x(j)
	at = mini(at, Game.box.size() - 1)


## Somebody's gone up: everyone else moves along, and the bay the lid comes
## back to stays empty till it's shut.
func empty_bay() -> void:
	_close_ranks()
	_pick(at)
	_x = _bay_x(at)
	if _in.has(at):
		_in[at].visible = false


## The bronto and the hole he comes up, under the picked bay.
func _settle() -> void:
	bronto.position = bay_at(at)
	bronto.rest(at)
	pit.position = Vector3(bronto.position.x, 0.02, bronto.position.z)
	fill.position = bronto.position + Vector3(-1.6, 1.9, 4.6)


func bay_at(i: int) -> Vector3:
	return Vector3(_bay_x(i), Tune.LIFT_Y, Tune.LIFT.LID_Z)


## The picked bay's lamp, knocked back out of the way (0 to 1).
func nudge_lamp(k: float, sway := 0.0) -> void:
	if _lamps.has(at):
		_lamps[at].get_parent().rotation = Vector3(1.3 * k, 0, (0.12 * k + 0.07 * sway) * sin(_t * 9.0))
	_beam.visible = k < 0.1


# ---- Every frame ----

func _process(delta: float) -> void:
	if not visible:
		return   # (the garden's showing: lift.gd)
	_t += delta
	_layout()
	if not lift:
		_park()
	var G: Dictionary = Tune.GARAGE
	var r: Racer = _in.get(at)
	# The light: a click, a flicker, and it's on.
	var was := _show_t
	_show_t += delta
	if was < G.WAIT and _show_t >= G.WAIT:
		Sfx.play("click")
	var s: float = _show_t - G.WAIT
	_lit = 0.0 if s < 0.0 else (1.0 if s > 0.24 else [1.0, 0.15, 0.85, 0.3][int(s / 0.06) % 4])
	if lift:
		_lit = 1.0
	var web: float = G.WEB if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0
	_spot.light_energy = G.SPOT * _lit * web
	_spill.light_energy = G.SPILL * _lit * web
	var x := _bay_x(at)
	_spot.position = Vector3(x, G.LAMP_Y + 0.6, G.LAMP_Z + 0.5)
	_spot.look_at(Vector3(x, 0.3, -0.1), Vector3.FORWARD)
	_spill.position = Vector3(x, 2.7, -1.3)
	_beam.position = Vector3(x, G.LAMP_Y * 0.5, G.LAMP_Z * 0.5)
	_beam.rotation.x = -atan(G.LAMP_Z / G.LAMP_Y)
	_pool.position = Vector3(x, 0.042, 0)
	_pool.visible = lift == null
	_beam.material_override.set_shader_parameter("strength", G.BEAM * _lit)
	_pool.material_override.set_shader_parameter("strength", G.POOL_LIGHT * _lit)
	if _lamps.has(at):
		Look.param(_lamps[at], "emit", 2.4 * _lit)
	if r and not _busy:
		if s >= 0.24:
			r.mode = "cheer" if s < 1.3 else "stand"
		r.rotation.y = lerp_angle(r.rotation.y, _way(s), 1.0 - exp(-6.0 * delta))
	for i in _in:
		if i != at:
			_in[i].rotation.y = lerp_angle(_in[i].rotation.y, _angle(i), 1.0 - exp(-3.0 * delta))
	if not (lift and lift.full):
		_aim(delta)


func _way(s: float) -> float:
	if not is_nan(_turned):
		return _turned
	return _angle(at) if s < 0.3 else 0.15 + sin((s - 0.3) * 0.55) * 0.75


## The camera slides along the bays, drifting a little, with the dino in
## the middle of the room the panel leaves.
func _aim(delta: float) -> void:
	var G: Dictionary = Tune.GARAGE
	_x = lerpf(_x, _bay_x(at), 1.0 - exp(-5.5 * delta))
	var sz := Screen.size()
	var open := _open()
	_cam.fov = 34.0
	var t := 2.0 * tan(deg_to_rad(_cam.fov) * 0.5)
	var tall: float = G.VIEW.y * (0.78 if _frame.tall else 1.0)
	var dist := maxf(tall / (open.size.y / sz.y * t), G.VIEW.x / (open.size.x / sz.y * t))
	var yaw := sin(_t * 0.23) * 0.13
	var pitch := deg_to_rad(9.0 + sin(_t * 0.17) * 1.5)
	var look := Vector3(_x, tall * 0.36, 0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_cam.look_at_from_position(look + dir * dist, look)
	var off := open.get_center() - sz * 0.5
	_cam.position += (-_cam.basis.x * off.x + _cam.basis.y * off.y) * dist * t / sz.y


func _open() -> Rect2:
	var room := _frame.inside()
	var p := Rect2(_panel.position, _panel.size * _panel.scale)
	if _frame.tall:
		return Rect2(room.position, Vector2(room.size.x, maxf(p.position.y - room.position.y, 80.0)))
	return Rect2(p.end.x, room.position.y, maxf(room.end.x - p.end.x, 80.0), room.size.y)


# ---- The panel ----

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Ui.theme()
	_ui.add_child(_root)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.INK, 28, 13, 0), 7, 7))
	_root.add_child(_panel)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 5)
	_panel.add_child(all)
	var head := PanelContainer.new()
	_strip = Ui.box(Ui.PINK, 21, 8, 0)
	_strip.corner_radius_bottom_right = 8
	head.add_theme_stylebox_override("panel", Ui.pad(_strip, 8, 4))
	all.add_child(head)
	var line := HBoxContainer.new()
	head.add_child(line)
	for by in [-1, 1]:
		var b := Ui.dot("❮" if by < 0 else "❯", 40)
		b.name = "Prev" if by < 0 else "Next"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_meta("quiet", true)
		b.pressed.connect(_step.bind(by))
		if by > 0:
			var mid := VBoxContainer.new()
			mid.add_theme_constant_override("separation", -3)
			mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(mid)
			_name = Ui.heading("", 25)
			_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_name.clip_text = true
			mid.add_child(_name)
			_about = Ui.note("", 15, Ui.INK)
			_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mid.add_child(_about)
		line.add_child(b)
	var page := PanelContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ps := Ui.box(Ui.PAPER, 8, 8, 0)
	ps.corner_radius_bottom_right = 22
	page.add_theme_stylebox_override("panel", Ui.pad(ps, 11, 10))
	all.add_child(page)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	page.add_child(col)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 6)
	col.add_child(_stats)
	for stat in Tune.STATS:
		_stats.add_child(_row(stat))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	col.add_child(foot)
	_count = Ui.words("", 15)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_count)
	_out = Ui.confirm(Ui.pill("Bring out", Ui.MINT, 18))
	_out.name = "BringOut"
	_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_out.custom_minimum_size.y = 52
	_out.pressed.connect(bring_out)
	foot.add_child(_out)
	_frame = HudParts.Frame.new()
	_root.add_child(_frame)
	_title = Ui.heading("Dino Storage", 30)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	_leave = HudParts.StripButton.new()
	_leave.pressed.connect(func(): leave.emit())
	_root.add_child(_leave)
	_frame.accent = Ui.hot(Ui.PURPLE)
	_frame.say("They don't get hungry or older down here." if not Game.box.is_empty() else "Nobody's parked here yet.")
	_layout()


func _row(stat: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(30, 30)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", Ui.box(Ui.INK, 15, 15, 0))
	row.add_child(badge)
	var grade := Ui.words("", 16, Color.WHITE)
	grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(grade)
	var bar := HudParts.Bar.new(Ui.STAT_COLORS[stat], 26.0, DinoCard.STAT_INFO[stat][1])
	row.add_child(bar)
	var value := Ui.words("0", 17)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 52
	row.add_child(value)
	_rows[stat] = {"grade": grade, "bar": bar, "value": value}
	return row


func _fill() -> void:
	var n := Game.box.size()
	_root.find_child("Prev", true, false).visible = n > 1
	_root.find_child("Next", true, false).visible = n > 1
	_stats.visible = n > 0
	_out.visible = n > 0
	if n == 0:
		_name.text = "Empty"
		_about.text = "Every bay's free"
		_count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_count.text = "To park a dino: drop it down the hole, or use Home on its card."
		return
	var d: DinoData = Game.box[at]
	_strip.bg_color = Ui.pale(Color(d.color))
	_name.text = d.name
	var px := 25
	while px > 13 and Ui.title_font().get_string_size(d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > Tune.GARAGE.PANEL_W - 140.0:
		px -= 1
	_name.add_theme_font_size_override("font_size", px)
	var sp: String = Tune.SPECIES.get(d.species, {}).get("label", d.species)
	_about.text = "Baby %s" % sp.to_lower() if d.baby else "%s · %s" % [sp, d.age_text()]
	_count.text = "%d of %d" % [at + 1, n]
	for stat in Tune.STATS:
		var g: String = d.grades[stat]
		var r: Dictionary = _rows[stat]
		r.grade.text = g
		r.grade.add_theme_color_override("font_color", Ui.hot(Tune.GRADE_COLORS[g]).lightened(0.12))
		r.bar.value = maxf(sqrt(float(d.stats[stat]) / Tune.STAT_MAX), 0.03)   # (as on its card)
		r.value.text = str(d.stats[stat])


func _layout() -> void:
	var sz := Screen.size()
	_frame.fit(sz)
	var u := _frame.u
	var room := _frame.inside()
	var mid := _frame.strip_mid()
	_leave.set_to("back", "Garden", u)
	_leave.position = Vector2(24.0 * u if _frame.tall else sz.x - 44.0 * u - _leave.size.x, mid - _leave.size.y * 0.5)
	Ui.px(_title, int((25.0 if _frame.tall else 32.0) * u))
	_title.size = Vector2.ZERO
	_title.position = Vector2(sz.x - 30.0 * u - _title.size.x if _frame.tall else 52.0 * u, mid - _title.size.y * 0.5)
	var m := 12.0 * u
	var w: float = Tune.GARAGE.PANEL_W
	var need := _panel.get_combined_minimum_size().y
	if _frame.tall:
		w = minf(room.size.x - 2.0 * m, 520.0)
		var k := minf(1.0, room.size.y * 0.56 / need)
		_panel.scale = Vector2(k, k)
		_panel.size = Vector2(w / k, need)
		_panel.position = Vector2((sz.x - w) * 0.5, room.end.y - m - need * k)
	else:
		var k := minf(1.0, (room.size.y - 2.0 * m) / need)
		_panel.scale = Vector2(k, k)
		_panel.size = Vector2(w, need)
		_panel.position = Vector2(room.position.x + m, room.position.y + (room.size.y - need * k) * 0.5)


# ---- Fingers, mouse and keys ----

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_drag = {"from": e.position, "moved": false}
		elif not _drag.is_empty():
			if not _drag.moved:
				_tap(e.position)
			_drag = {}
	elif e is InputEventMouseMotion and not _drag.is_empty():
		if not _drag.moved and e.position.distance_to(_drag.from) > 8.0:
			_drag.moved = true
		if _drag.moved and not _busy and _in.has(at):
			_turned = (_in[at].rotation.y if is_nan(_turned) else _turned) + e.relative.x * 0.014
	elif e.is_action_pressed("ui_cancel"):
		Sfx.play("close")
		leave.emit()
	elif e.is_action_pressed("next_dino") or e.is_action_pressed("prev_dino"):
		_step(1 if e.is_action_pressed("next_dino") else -1)
	else:
		return
	get_viewport().set_input_as_handled()


## Whose bay was that?
func _tap(p: Vector2) -> void:
	var hit = Plane(Vector3.BACK, 0.0).intersects_ray(_cam.project_ray_origin(p), _cam.project_ray_normal(p))
	if hit == null or _busy:
		return
	var i := roundi(hit.x / float(Tune.GARAGE.BAY))
	if i == at and _in.has(at):
		_in[at]._hop = 1.0
		Sfx.play("hop")
	elif i >= 0 and i < Game.box.size():
		Sfx.play("tick")
		_pick(i)
