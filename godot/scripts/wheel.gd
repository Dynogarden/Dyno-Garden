class_name Wheel
extends Control
## The round menu. It opens over the garden, which stays alive (and
## touchable) all around it: nothing covers the dinos, so you can pick a
## fruit and watch it being eaten. Six slices at first: Dinos, Food,
## Gardens and Settings each turn into a wheel of their own; Stadium and
## Colosseum go to the plaza (scripts/plaza.gd).
##
## Tap a slice, or press the menu button and slide straight onto one and
## let go. The middle goes back. Fruit can also be dragged off the wheel onto
## any dino. Arrow keys and Enter work too.
##
## It only shows choices and says what was picked; the HUD does the rest.

signal picked(level: String, id: String)
signal pointed                   # another slice is being pointed at
signal dragged_out(id: String)   # a fruit pulled off the wheel
signal gone                      # closed

const PER_PAGE := 8              # more things than this: the last slice is "More"
const AT_LEAST := 4              # fewer things than this leave empty places, so slices never get huge
const R_OUT := 277.0             # the slices' edges, in the wheel's own units
const R_IN := 125.0
const R_MID := 102.0
const TWIST := 0.13              # the outer edge is turned a little, like the slanted pills
const REACH := 318.0             # everything the wheel covers

var level := "main"
var spot := Vector2.ZERO         # where its middle goes, and
var radius := 200.0              # how big it is, both from the HUD's layout
var from := Vector2.ZERO         # the menu button it grows out of
var middle_pic: Texture2D        # shown in the middle of the first wheel
var pick := -1

var _all: Array = []             # everything on this level: {id, label, color, pic / icon, count, note, picture}
var _items: Array = []           # what's on this page
var _page := 0
var _blades: Array = []          # each slice's shapes, made once per wheel
var _push := PackedFloat32Array()
var _open := 0.0
var _opening := false
var _spin := 0.0                 # turning in from another wheel
var _down := -2                  # the slice pressed (-1 the middle, -2 nothing)
var _sliding := false            # the finger came from the menu button
var _slid := false               # …and has reached a slice
var _flash := 0.0                # the picked slice blinks


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return visible and _opening


func items() -> Array:
	return _all


func pointing_at() -> Dictionary:
	return _items[pick] if pick >= 0 and pick < _items.size() else {}


## Shows a wheel: opening it, or turning into another one.
func show_level(id: String, list: Array, at := 0) -> void:
	var was := is_open()
	level = id
	_all = list
	_page = at / (PER_PAGE - 1) if list.size() > PER_PAGE else 0
	_deal()
	pick = -1
	for i in _items.size():
		if at < list.size() and _items[i] == list[at]:
			pick = i
	_down = -2
	if was:
		_spin = 1.0
		Sfx.play("turn")
	else:
		_open = 0.0
		_opening = true
		visible = true
		Sfx.play("open")
	_fresh = 0.6
	pointed.emit()
	queue_redraw()


## New numbers on the same wheel (a fruit eaten, music switched off).
func refresh(list: Array) -> void:
	var id: String = pointing_at().get("id", "")
	var n := _items.size()
	_all = list
	_page = clampi(_page, 0, maxi(0, _pages() - 1))
	_deal(n)
	pick = mini(pick, _items.size() - 1)
	for i in _items.size():
		if _items[i].id == id:
			pick = i
	_fresh = 0.6
	pointed.emit()
	queue_redraw()


func close() -> void:
	if not is_open():
		return
	_opening = false
	_sliding = false
	_down = -2
	Sfx.play("close")
	gone.emit()


## The menu button was pressed: a finger that slides from it onto a slice
## and lets go there picks it in one go.
func slide_from_button() -> void:
	_sliding = true
	_slid = false


func _pages() -> int:
	return 1 if _all.size() <= PER_PAGE else ceili(float(_all.size()) / (PER_PAGE - 1))


func _deal(had := -1) -> void:
	if _pages() == 1:
		_items = _all.duplicate()
	else:
		_items = _all.slice(_page * (PER_PAGE - 1), (_page + 1) * (PER_PAGE - 1))
		_items.append({"id": "more", "label": "More", "color": Ui.PAPER, "icon": "➕", "note": "Turn to the next %s." % ("fruit" if level == "food" else "page")})
	if had != _items.size():
		_cut()


# ---- Shapes ----

func _step() -> float:
	return TAU / maxi(_items.size(), AT_LEAST)


func _at(r: float, a: float) -> Vector2:
	return Vector2(sin(a), -cos(a)) * r


func _cut() -> void:
	_blades.clear()
	_push.resize(_items.size())
	_push.fill(0.0)
	var n := maxi(_items.size(), AT_LEAST)
	for i in n:
		var gap := 0.085 + 0.12 / n
		var a0 := i * _step() - _step() * 0.5 + gap
		var a1 := i * _step() + _step() * 0.5 - gap
		var pts := PackedVector2Array()
		var turns := maxi(4, int(40.0 / n))
		for k in turns + 1:
			pts.append(_at(256.0, lerpf(a0, a1, float(k) / turns) + TWIST))
		for k in turns + 1:
			pts.append(_at(146.0, lerpf(a1, a0, float(k) / turns)))
		var grow := func(by: float) -> PackedVector2Array:
			var out := Geometry2D.offset_polygon(pts, by, Geometry2D.JOIN_ROUND)
			return out[0] if out.size() > 0 else pts
		_blades.append({"shell": grow.call(21.0), "rim": grow.call(14.0), "core": grow.call(8.5), "dir": _at(1.0, i * _step() + TWIST * 0.55)})


func _fill(pts: PackedVector2Array, c: Color) -> void:
	draw_colored_polygon(pts, c)
	var edge := pts.duplicate()   # (a thin soft line smooths the edge: polygons alone are jagged)
	edge.append(pts[0])
	draw_polyline(edge, c, 2.0, true)


func _draw() -> void:
	if _open <= 0.0:
		return
	var k := radius / R_OUT
	var t := _open
	var grown := 1.0 + 1.9 * pow(t - 1.0, 3.0) + 0.9 * pow(t - 1.0, 2.0) if _opening else t * t   # (pops a little past full size)
	var c := size * 0.5 + (from - spot) * (1.0 - clampf(t * 1.15, 0.0, 1.0))
	var turned := (1.0 - t) * -1.1 - pow(_spin, 2.0) * 1.2
	var sz := k * maxf(grown, 0.01) * (1.0 - 0.35 * pow(_spin, 2.0))
	var base := Transform2D(turned, Vector2.ONE * sz, 0.0, c)
	var fade := clampf(t * 2.0, 0.0, 1.0)
	modulate.a = fade
	var order := range(_items.size())
	if pick >= 0:
		order.erase(pick)
		order.append(pick)
	for i in range(_items.size(), _blades.size()):   # empty places
		draw_set_transform_matrix(base)
		draw_colored_polygon(_blades[i].core, Color(Ui.INK, 0.3))
	for i in order:
		var m: Dictionary = _items[i]
		var b: Dictionary = _blades[i]
		var p := _push[i]
		var lit: bool = i == pick
		var here := base * Transform2D(0.0, Vector2.ONE * (1.0 + 0.05 * p), 0.0, b.dir * 15.0 * p)
		draw_set_transform_matrix(here * Transform2D(0.0, Vector2(-4, 7)))
		_fill(b.shell, Ui.INK)
		draw_set_transform_matrix(here)
		var col: Color = m.color
		_fill(b.rim, Color.WHITE)
		_fill(b.core, col.lerp(Ui.hot(col), p) if not (lit and _flash > 0.0 and fmod(_flash, 0.16) > 0.08) else Color.WHITE)
		if m.has("picture"):   # (a garden: its photo fills the slice)
			var uv := PackedVector2Array()
			for q in b.core:
				uv.append(Vector2((q.x - b.dir.x * 202.0) / 300.0 + 0.5, (q.y - b.dir.y * 202.0) / 225.0 + 0.5).clamp(Vector2.ZERO, Vector2.ONE))
			draw_polygon(b.core, PackedColorArray([Color.WHITE if not m.get("off", false) else Color(1, 1, 1, 0.45)]), uv, m.picture)
		# The picture and the name stay upright while the wheel turns.
		var many := _items.size() > 6
		var mid: Vector2 = here * (b.dir * 205.0)
		draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE * sz * (1.0 + 0.05 * p), 0.0, mid))
		var side := 84.0 if many else 108.0
		var up := 13.0 if many else 16.0
		var see := Color(1, 1, 1, 0.4 if m.get("off", false) else 1.0)
		if m.has("pic"):
			draw_texture_rect(m.pic, Rect2(-side * 0.5, -side * 0.5 - up, side, side), false, see)
		elif m.has("icon"):
			var f := Look.hand_font()
			var px := int(side * 0.62)
			var w := f.get_string_size(m.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(f, Vector2(-w * 0.5, px * 0.36 - up), m.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, px, see if m.icon != "➕" else Ui.INK)
		var low := 34.0 if m.has("picture") else (42.0 if many else 50.0)
		_name(m.label, Vector2(0, low), 118.0 if many else 158.0, 30.0 if many else 37.0)
		if m.has("count"):
			_badge(str(m.count), Vector2(34, -42 if many else -50), m.get("mark", ""))
	# The middle: a pointer, and close (your dino) or back.
	var aim := _aim
	draw_set_transform_matrix(base * Transform2D(aim, Vector2.ZERO))
	var point: Dictionary = pointing_at()
	var hot: Color = Ui.hot(point.color) if not point.is_empty() and point.id != "more" else Ui.hot(Ui.BLUE)
	if pick >= 0:
		_fill(PackedVector2Array([Vector2(-34, -96), Vector2(0, -136), Vector2(34, -96)]), Ui.INK)
		_fill(PackedVector2Array([Vector2(-20, -98), Vector2(0, -122), Vector2(20, -98)]), hot)
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE * sz * (0.93 if _down == -1 else 1.0), 0.0, c))
	draw_circle(Vector2(-3, 5), R_MID, Ui.INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, R_MID - 14.0, Color.WHITE, true, -1.0, true)
	draw_circle(Vector2.ZERO, R_MID - 22.0, hot, true, -1.0, true)
	if level == "main" and middle_pic:
		HudParts.face(self, middle_pic, R_MID - 22.0, 178.0, Color.WHITE)
	else:
		draw_polyline(PackedVector2Array([Vector2(14, -34), Vector2(-20, 0), Vector2(14, 34)]), Ui.INK, 15.0, true)
		for q in [Vector2(14, -34), Vector2(-20, 0), Vector2(14, 34)]:
			draw_circle(q, 7.5, Ui.INK, true, -1.0, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _name(text: String, at: Vector2, room: float, px: float) -> void:
	var f := Ui.title_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	if w > room:
		px *= room / w
		w = room
	var p := at + Vector2(-w * 0.5, px * 0.33)
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), int(px * 0.42), Ui.INK)
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), Color.WHITE)


## How many there are, on a little black tag (with 💖 for a favorite, ✨ for a huge one).
func _badge(text: String, at: Vector2, mark: String) -> void:
	var f := Ui.title_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var r := Rect2(at - Vector2(w * 0.5 + 10.0, 15.0), Vector2(w + 20.0, 30.0))
	draw_style_box(Ui.box(Ui.INK, 14, 8, 0), r)
	draw_string(f, Vector2(r.position.x + 10.0, at.y + 7.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	if mark != "":
		draw_string(Look.hand_font(), Vector2(-60.0, at.y + 12.0), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)


# ---- Fingers ----

## Which slice is there: -1 the middle, -2 nothing.
func _hit(p: Vector2) -> int:
	var v := (p - size * 0.5) / (radius / R_OUT)
	var d := v.length()
	if d < R_MID + 6.0:
		return -1
	if d > REACH or _items.is_empty():
		return -2
	var i := posmod(roundi((atan2(v.x, -v.y) - TWIST * 0.55) / _step()), maxi(_items.size(), AT_LEAST))
	return i if i < _items.size() else -2


## Only the wheel itself takes touches; the garden round it gets the rest.
func _has_point(p: Vector2) -> bool:
	return _opening and p.distance_to(size * 0.5) < REACH * radius / R_OUT


func _point_at(i: int) -> void:
	if i == pick or i < 0:
		return
	pick = i
	Sfx.play("tick", 0.85 + 0.35 * i / maxf(1.0, _items.size() - 1.0))
	pointed.emit()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			_down = _hit(e.position)
			_point_at(_down)
		elif _down != -2:
			var was := _down
			_down = -2
			var now := _hit(e.position)
			if now == -1 and was == -1:
				back()
			elif now >= 0 and was >= 0:
				choose()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		_point_at(posmod(maxi(pick, 0) + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), maxi(_items.size(), 1)))
	elif e is InputEventMouseMotion:
		var i := _hit(e.position)
		if _down >= 0 and i == -2 and level == "food" and pointing_at().get("id", "more") != "more":
			_down = -2   # pulled off the wheel: carry it to a dino
			dragged_out.emit(String(pointing_at().id))
		elif i >= 0 and (_down >= 0 or (_down == -2 and not Screen.touch)):
			_point_at(i)


func _input(e: InputEvent) -> void:
	if not is_open():
		_sliding = false
		return
	if _sliding:
		if e is InputEventMouseMotion:
			var i := _hit(e.position - position)
			if i >= 0:
				_slid = true
				_point_at(i)
		elif e is InputEventMouseButton and not e.pressed:
			_sliding = false
			if _slid and _hit(e.position - position) >= 0:
				choose()
	if e is InputEventKey and e.pressed and not get_viewport().gui_get_focus_owner() is LineEdit:
		var by: int = {KEY_RIGHT: 1, KEY_DOWN: 1, KEY_LEFT: -1, KEY_UP: -1}.get(e.keycode, 0)
		if by != 0:
			_point_at(posmod(pick + by, maxi(_items.size(), 1)))
		elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not e.echo:
			choose()
		elif e.keycode == KEY_ESCAPE and not e.echo:
			back()
		else:
			return
		get_viewport().set_input_as_handled()


## The slice being pointed at is picked.
func choose() -> void:
	var m := pointing_at()
	if m.is_empty():
		return
	if m.id == "more":
		_page = (_page + 1) % _pages()
		_deal()
		pick = mini(pick, _items.size() - 1)
		_spin = 1.0
		Sfx.play("turn")
		pointed.emit()
		return
	_flash = 0.3
	Sfx.play("pick")
	picked.emit(level, String(m.id))


func back() -> void:
	picked.emit(level, "back")


# ---- Moving ----

var _aim := 0.0                  # where the little pointer points


func _process(delta: float) -> void:
	if not visible:
		return
	var before := [_open, _spin, _flash, _aim, _push.duplicate(), _down, pick]
	size = Vector2.ONE * 2.0 * REACH * radius / R_OUT
	position = spot - size * 0.5
	_open = move_toward(_open, 1.0 if _opening else 0.0, delta / (0.24 if _opening else 0.14))
	_spin = move_toward(_spin, 0.0, delta / 0.26)
	_flash = maxf(0.0, _flash - delta)
	for i in _push.size():
		_push[i] = lerpf(_push[i], 1.0 if i == pick else 0.0, 1.0 - exp(-22.0 * delta))
	if pick >= 0:
		_aim = lerp_angle(_aim, pick * _step() + TWIST * 0.55, 1.0 - exp(-18.0 * delta))
	if not _opening and _open <= 0.0:
		visible = false
	_fresh = maxf(0.0, _fresh - delta)
	if _still != str(before) or _open < 1.0 or _fresh > 0.0:
		_still = str(before)
		queue_redraw()


var _still := ""
var _fresh := 0.0                # keeps drawing for a moment (dino portraits arrive a few frames late)
