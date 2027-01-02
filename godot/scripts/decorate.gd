extends Control
## Decorate (the button top left; README "Decorate"), from the draft in
## concepts/decorate_menu/: a slim strip along the bottom with tabs and one row of
## things to swipe through, so the garden stays in view. Pick one and it stays in
## hand to put down as many as you like (the strip shrinks to a bar), tap a thing
## in the garden and its buttons come up beside it, and Undo takes things back.
## What it does to the garden is in garden.gd ("Placing and moving things").

const Tune := preload("res://scripts/tune.gd")
const TABS := [["mine", "My things", Ui.PINK], ["plants", "Plants", Ui.MINT], ["toys", "Toys", Ui.LEMON], ["cozy", "Cozy", Ui.PEACH], ["special", "Specials", Ui.PURPLE]]
const PLANTS := ["flowers", "pine_tree", "little_pine", "rock"]   # (besides what grows fruit)
const TILE := Vector2(78, 92)
const TAP_S := 0.22          # the turn buttons: let go sooner than this for one step, hold for a smooth turn
const STEP := 45.0           # degrees a tap turns something (a fence: 90)

var garden: Node             # (scripts/garden.gd)
var tab := ""
var picking := false         # something in the garden is picked: its buttons are out
var _look := ""              # how the strip's laid out now: "tall", "wide" or "short"
var _strip: PanelContainer
var _box: BoxContainer
var _tabs: GridContainer
var _scroll: ScrollContainer
var _row: HBoxContainer
var _empty: Label
var _arrows: Array[Button] = []
var _bar: PanelContainer     # while something's in hand
var _bar_pic: TextureRect
var _bar_name: Label
var _bar_note: Label
var _pop: PanelContainer     # a picked thing's buttons
var _another: Control
var _water: Control        # (only for a growing plant that could do with it)
var _undo: Button
var _turn := 0               # a turn button's held: which way
var _turn_s := 0.0
var _owed := 0.0             # degrees still to turn after a tap


func _init(g: Node) -> void:
	garden = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# The strip.
	_strip = _panel(9, 6)
	_box = BoxContainer.new()
	_strip.add_child(_box)
	_tabs = GridContainer.new()
	_box.add_child(_tabs)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(line)
	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for q in [["<", -1], [">", 1]]:   # (for a mouse; fingers swipe)
		var a := Ui.dot(q[0], 34)
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		a.pressed.connect(_slide.bind(q[1]))
		_arrows.append(a)
	line.add_child(_arrows[0])
	line.add_child(_scroll)
	line.add_child(_arrows[1])
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 7)
	_row.custom_minimum_size.y = TILE.y
	_scroll.add_child(_row)

	# The bar: what's in hand, how many are left, and turning it.
	_bar = _panel(10, 6)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	_bar.add_child(r)
	_bar_pic = TextureRect.new()
	_bar_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bar_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bar_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bar_pic.custom_minimum_size = Vector2(54, 54)
	r.add_child(_bar_pic)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(words)
	_bar_name = Ui.words("", 17)
	_bar_note = Ui.note("", 14)
	_bar_note.autowrap_mode = TextServer.AUTOWRAP_OFF
	for l: Label in [_bar_name, _bar_note]:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(l)
	for q in [["⟲", 1], ["⟳", -1]]:
		r.add_child(_turner(q[0], q[1], 44))

	# A picked thing's buttons.
	_pop = _panel(8, 6)
	var p := HBoxContainer.new()
	p.add_theme_constant_override("separation", 5)
	_pop.add_child(p)
	p.add_child(_named(_turner("⟲", 1, 44), "Turn"))
	p.add_child(_named(_dot("✋", func(): garden.move_picked()), "Move"))
	_another = _named(_dot("＋", _take_another), "Another")
	p.add_child(_another)
	_water = _named(_dot("💧", func(): garden.water(garden.picked_item)), "Water")
	p.add_child(_water)
	p.add_child(_named(_dot("📦", func(): garden.put_away_picked()), "Put away"))

	_undo = Ui.pill("Undo", Ui.PAPER, 14)
	_undo.tooltip_text = "Take back the last thing you did (Ctrl + Z)"
	_undo.pressed.connect(func(): garden.undo())
	add_child(_undo)
	for c: Control in [_strip, _bar, _pop, _undo]:
		c.visible = false


func _panel(x: float, y: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.PAPER, 22, 10, 4), x, y))
	add_child(p)
	return p


func _dot(text: String, act: Callable) -> Button:
	var b := Ui.dot(text, 44)
	b.pressed.connect(act)
	return b


## Hold it to turn what's in hand (or picked) smoothly; tap it for one step.
func _turner(text: String, dir: int, d: float) -> Button:
	var b := Ui.dot(text, d)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.set_meta("quiet", true)
	b.tooltip_text = "Tap for a step, or hold to turn (also Q / E or the mouse wheel)"
	b.button_down.connect(func():
		_turn = dir
		_turn_s = 0.0)
	b.button_up.connect(func():
		if _turn != 0 and _turn_s < TAP_S:
			_step(_turn)
		_let_go())
	Screen.multi_touch(b)   # (a second finger can turn what the first is holding)
	return b


func _step(dir: int) -> void:
	var it: Node3D = garden.held_item()
	if it is Decor and it.is_fence():
		garden.turn_item(it, dir * PI * 0.5)
	elif it:
		_owed += dir * STEP


func _let_go() -> void:
	_turn = 0
	garden.item_turn = 0


func _named(b: Button, word: String) -> Control:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 1)
	c.custom_minimum_size.x = 58
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(b)
	var l := Ui.words(word, 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c


func _process(delta: float) -> void:
	if not visible:
		return
	if _turn != 0:
		_turn_s += delta
		if _turn_s >= TAP_S:
			garden.item_turn = -_turn
	if _owed != 0.0:
		var it: Node3D = garden.held_item()
		if it == null:
			_owed = 0.0
		else:
			var by := clampf(_owed, -540.0 * delta, 540.0 * delta)
			_owed -= by
			garden.turn_item(it, deg_to_rad(by))
	if _undo.visible:
		_undo.disabled = not garden.can_undo()
	for i in 2:
		var bar := _scroll.get_h_scroll_bar()
		var more := bar.max_value - bar.page - 1.0
		_arrows[i].visible = not Screen.touch and more > 0.0
		_arrows[i].disabled = _scroll.scroll_horizontal <= 0 if i == 0 else _scroll.scroll_horizontal >= more
		_arrows[i].modulate.a = 0.3 if _arrows[i].disabled else 1.0
	_follow()


func _unhandled_key_input(e: InputEvent) -> void:
	if _undo.is_visible_in_tree() and e is InputEventKey and e.pressed and e.keycode == KEY_Z and e.is_command_or_control_pressed():
		garden.undo()
		get_viewport().set_input_as_handled()


# ---- The strip ----

func open() -> void:
	if tab == "" or (tab == "mine" and Game.storage.is_empty()):
		tab = "plants" if Game.storage.is_empty() else "mine"
	refresh()
	_scroll.scroll_horizontal = 0


## Which things a tab holds, in order (fruit trees and bushes as seeds: Plant.kind_of).
static func things(of: String) -> Array:
	var all := Tune.DECOR.keys().filter(func(id): return not Tune.DECOR[id].get("scenery", false) and not Tune.DECOR[id].get("prize", false))
	match of:
		"mine":
			var out := []
			for e in Game.storage:
				if Tune.DECOR.has(e.id) and Plant.kind_of(e) not in out:
					out.append(Plant.kind_of(e))
			return out
		"special":   # (each garden's own, this garden's first)
			var out := []
			for gid in [Game.garden_id] + Tune.GARDEN_ORDER.filter(func(o): return o != Game.garden_id):
				out.append_array(all.filter(func(id): return Tune.DECOR[id].get("garden", "") == gid))
			return out
	return all.filter(func(id): return _kind(id) == of).map(func(id): return Plant.for_sale(id))


static func _kind(id: String) -> String:
	var info: Dictionary = Tune.DECOR[id]
	if info.get("toy", "") in ["ball", "bounce", "run"]:
		return "toys"   # (a garden's own treadmill is in both)
	if info.has("garden"):
		return "special"
	return "plants" if info.has("plant") or id in PLANTS else "cozy"


func refresh() -> void:
	for c in _tabs.get_children() + _row.get_children():
		c.hide()
		c.queue_free()
	var color := Ui.PINK
	var px := 14 if _look == "wide" else (11 if _look == "short" else 12)
	for t in TABS:
		if t[0] == tab:
			color = t[2]
		var b := Ui.pill(t[1], Ui.hot(t[2]) if t[0] == tab else Color.WHITE, px)
		b.custom_minimum_size.y = 30.0 if _look == "short" else 36.0
		b.pressed.connect(func():
			tab = t[0]
			refresh()
			_scroll.scroll_horizontal = 0)
		_tabs.add_child(b)
	var ids := things(tab)
	var set_of := ""
	for id in ids:
		var gid: String = Tune.DECOR[Plant.id_of(id)].get("garden", "")
		if tab == "special":
			color = Hud.GARDEN_COLORS.get(gid, Ui.MINT)
			if gid != set_of:
				set_of = gid
				_row.add_child(_sign(String(Tune.GARDENS[gid].label), color))
		_row.add_child(_tile(id, color))
	if ids.is_empty():
		var n := Ui.note("Nothing put away right now. Tap something in the garden, then Put away, and it waits for you here.", 15)
		n.custom_minimum_size = Vector2(290, TILE.y)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_row.add_child(n)
	_fill_bar()


## Whose things come next on the Specials tab.
func _sign(text: String, color: Color) -> Control:
	var l := Ui.words(text.replace(" ", "\n"), 11)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", Ui.pad(Ui.box(color, 14, 6, 0), 8, 4))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


## A slim tile: the picture, the name, and the price or how many you have.
func _tile(id: String, color: Color) -> Button:
	var have: int = garden.stored(id).size()
	var price := Plant.price_of(id)
	var off: bool = have == 0 and Game.coins < price
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = TILE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # (so a swipe that starts on it moves the row)
	b.tooltip_text = Plant.about(id)
	var c := color.lightened(0.35) if not off else Color("#e1dce6")
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Ui.box({"normal": c, "hover": c.lightened(0.35), "pressed": Ui.hot(color)}[st], 18, 8, 4))
	Ui.springy(b)
	var pic := TextureRect.new()
	pic.texture = Ui.thing_pic(id, Game.garden_id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate.a = 0.55 if off else 1.0
	pic.position = Vector2(8, 4)
	pic.size = Vector2(TILE.x - 16.0, 47)
	b.add_child(pic)
	var l := Ui.words(Plant.called(id).replace("berry bush", "berries"), 10)
	var wide := Ui.title_font().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	if wide > TILE.x - 10.0:   # (a long name: a little smaller)
		l.scale = Vector2.ONE * (TILE.x - 10.0) / wide
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(maxf(wide, TILE.x) + 4.0, 24.0)
	l.position = Vector2(TILE.x * 0.5, 59.5) - l.size * l.scale * 0.5
	b.add_child(l)
	var tag := Ui.price_tag(-1, "×%d" % have) if have > 0 else Ui.price_tag(price, "", off)
	tag.scale = Vector2(0.84, 0.84)
	b.add_child(tag)
	tag.ready.connect(func():   # (its real size is only known in the menu, with the menu's lettering)
		tag.reset_size()
		tag.position = Vector2((TILE.x - tag.size.x * 0.84) * 0.5, 69))
	b.pressed.connect(func(): garden.take_in_hand(id))
	return b


func _slide(dir: int) -> void:
	create_tween().tween_property(_scroll, "scroll_horizontal", _scroll.scroll_horizontal + int(dir * _scroll.size.x * 0.75), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ---- What's in hand, and what's picked ----

func _fill_bar() -> void:
	var p: Dictionary = garden._placing
	if p.is_empty():
		return
	var id := Plant.kind_of(p.entry)
	_bar_pic.texture = Ui.thing_pic(id, Game.garden_id)
	_bar_name.text = Plant.called(id)
	var left: int = garden.stored(id).size()
	var price := Plant.price_of(id)
	if p.get("moving", false):
		_bar_note.text = "Tap its new spot" if Screen.touch else "Click its new spot"
	elif left > 0 and price > 0:
		_bar_note.text = "%d left, then %d each" % [left, price]
	elif left > 0:
		_bar_note.text = "%d left" % left
	else:
		_bar_note.text = "%d coins each" % price if price > 0 else ""


func _take_another() -> void:
	var it: Node3D = garden.picked_item
	if it and is_instance_valid(it):
		garden.take_in_hand(it.entry.id, float(it.entry.get("rot", 0.0)))


func show_picked(on: bool) -> void:
	picking = on
	if not on:
		_let_go()
		_owed = 0.0
	elif garden.picked_item:
		_another.visible = not Tune.DECOR[garden.picked_item.entry.id].get("scenery", false) and not Tune.DECOR[garden.picked_item.entry.id].get("prize", false)
		_pop.reset_size()


## The picked thing's buttons stay right above it (or as near as fits).
func _follow() -> void:
	var it: Node3D = garden.picked_item
	_pop.visible = picking and it != null and is_instance_valid(it) and garden._placing.is_empty()
	if not _pop.visible:
		return
	var dry: bool = it is Plant and it.thirsty()
	if _water.visible != dry:
		_water.visible = dry
		_pop.reset_size()
	if not it.has_meta("box"):
		var b := Look.box_of(it)
		it.set_meta("box", AABB(b.position - it.global_position, b.size))
	var box: AABB = it.get_meta("box")
	var top: Vector2 = garden.camera.unproject_position(it.global_position + Vector3(0, box.end.y, 0))
	var foot: Vector2 = garden.camera.unproject_position(it.global_position)
	var room: Rect2 = garden.hud.open_space().grow(-8.0)
	var s := _pop.size
	var y := top.y - s.y - 8.0
	if y < room.position.y and foot.y + 12.0 + s.y <= room.end.y:
		y = foot.y + 12.0   # (no room above it: under it)
	var at := Vector2(clampf(top.x - s.x * 0.5, room.position.x, maxf(room.end.x - s.x, room.position.x)), clampf(y, room.position.y, maxf(room.end.y - s.y, room.position.y)))
	var hud: Hud = garden.hud
	for c: Control in [hud._bar, hud._others_btn, hud._shop_btn, hud._deco_btn, hud._help_btn]:   # (never under the buttons up there)
		if c.is_visible_in_tree() and c.get_global_rect().intersects(Rect2(at, s)):
			at.y = c.get_global_rect().end.y + 6.0
	_pop.position = at


# ---- Fitting the screen (hud._layout) ----

## Lays it out in the open part of the garden, its bottom at `bottom`.
## Returns how much of the height it takes (0: nothing's out).
func fit(open: Rect2, bottom: float, on: bool, holding: bool) -> float:
	var tall: bool = garden.hud.frame.tall
	var look := "tall" if tall else ("short" if open.size.y < 420.0 else "wide")
	var in_hand: bool = not garden._placing.is_empty()
	if look != _look:
		_look = look
		_box.vertical = look != "short"
		_box.add_theme_constant_override("separation", 6 if look != "short" else 10)
		_tabs.columns = 2 if look == "short" else TABS.size()
		_tabs.add_theme_constant_override("h_separation", 4 if look != "wide" else 8)
		_tabs.add_theme_constant_override("v_separation", 3)
		_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if on:
			refresh()
	_strip.visible = on and not in_hand and not holding
	_bar.visible = in_hand
	var takes := 0.0
	if _strip.visible:
		var w := open.size.x - 14.0
		if look == "wide":
			w = clampf(_row.get_combined_minimum_size().x + 34.0, minf(640.0, w), w)
		_strip.size = Vector2(w, 0.0)
		_strip.position = Vector2(open.get_center().x - w * 0.5, bottom - _strip.size.y)
		takes = _strip.size.y + 6.0
	if _bar.visible:
		var w := minf(open.size.x - 14.0, 400.0)
		_bar.size = Vector2(w, 0.0)
		_bar.position = Vector2(open.get_center().x - w * 0.5, bottom - _bar.size.y)
		takes = _bar.size.y + 6.0
	_undo.visible = on
	if on:
		var u: float = garden.hud.frame.u
		Ui.px(_undo, int((15.0 if tall else 17.0) * u))
		_undo.size = Vector2((92.0 if tall else 104.0) * u, 42.0 * u)
		var mid: float = garden.hud.frame.strip_mid()
		_undo.position = Vector2(Screen.size().x - 24.0 * u - _undo.size.x if tall else garden.hud._left.position.x - 14.0 * u - _undo.size.x, mid - _undo.size.y * 0.5)
	return takes


## How tall the strip is (the camera lifts the lawn above it).
func lift() -> float:
	return _strip.size.y


## Whether a spot on the screen is on any of it.
func covers(screen: Vector2) -> bool:
	for c: Control in [_strip, _bar, _pop, _undo]:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(screen):
			return true
	return false
