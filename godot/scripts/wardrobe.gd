class_name Wardrobe
extends CanvasLayer
## A dino's wardrobe: a screen of its own (garden.open_wardrobe, from the Wear
## page on its card). The dino turns on a little stand (drag it round) while
## you go through what you own. Each accessory is there once, in its default
## color; tapping it opens all its colors (the ones you don't own locked),
## and a tap on one puts it on, another takes it off. Tabs for where things go, and one for its dragon parts once it has
## any. ❮ ❯ (or up / down) dress the next dino; left / right go through the
## tabs, and Enter or Esc is done. Test: --wardrobe[=head|face|neck|body|back|dragon].

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal leave
signal to_shop

const TABS := {"head": Ui.PINK, "face": Ui.BLUE, "neck": Ui.LEMON, "body": Ui.PURPLE, "back": Ui.PEACH, "dragon": Ui.MINT}
static var last_tab := "head"        # it opens where you left it

var garden: Node
var tab := "head"
var kind := ""                       # the accessory whose colors are open ("": all of them)
var _root: Control
var _back: Control
var _frame: HudParts.Frame
var _title: Label
var _leave: HudParts.StripButton
var _tabs: HFlowContainer
var _box: PanelContainer             # everything you own
var _scroll: ScrollContainer
var _flow: HFlowContainer
var _card: PanelContainer            # the dino
var _name: Label
var _strip: StyleBoxFlat
var _pane: PanelContainer
var _stand: Shop.Stand
var _worn: HBoxContainer             # what it has on: tap to take off
var _built_for := Vector2.ZERO


func setup(g: Node, start := "") -> void:
	garden = g
	tab = start if TABS.has(start) else last_tab
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = Ui.theme()
	add_child(_root)
	_back = Control.new()
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_back)
	_root.add_child(_back)
	_tabs = HFlowContainer.new()
	_tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("h_separation", 4)
	_tabs.add_theme_constant_override("v_separation", 5)
	_root.add_child(_tabs)
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.PAPER, 26, 12, 5), 12, 12))
	_root.add_child(_box)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(_scroll)
	_flow = HFlowContainer.new()
	_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flow.add_theme_constant_override("h_separation", 8)
	_flow.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_flow)
	_build_card()
	_frame = HudParts.Frame.new()
	_root.add_child(_frame)
	_title = Ui.heading("Wardrobe", 30)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	_leave = HudParts.StripButton.new()
	Ui.confirm(_leave)
	_leave.pressed.connect(func(): leave.emit())
	_root.add_child(_leave)
	_layout()
	_show_dino()


## The dino's card: its name between ❮ ❯, the stand, and what it has on.
func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.INK, 28, 13, 0), 7, 7))
	_root.add_child(_card)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 5)
	_card.add_child(all)
	var head := PanelContainer.new()
	_strip = Ui.box(Ui.PINK, 21, 8, 0)
	_strip.corner_radius_bottom_right = 8
	head.add_theme_stylebox_override("panel", Ui.pad(_strip, 8, 4))
	all.add_child(head)
	var line := HBoxContainer.new()
	head.add_child(line)
	for by in [-1, 1]:
		var b := Ui.dot("❮" if by < 0 else "❯", 38)
		b.name = "Prev" if by < 0 else "Next"
		b.visible = garden.dinos.size() > 1
		b.pressed.connect(_step.bind(by))
		if by > 0:
			_name = Ui.heading("", 24)
			_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_name.clip_text = true
			line.add_child(_name)
		line.add_child(b)
	var page := PanelContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ps := Ui.box(Ui.PAPER, 8, 8, 0)
	ps.corner_radius_bottom_right = 22
	page.add_theme_stylebox_override("panel", Ui.pad(ps, 10, 10))
	all.add_child(page)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	page.add_child(col)
	_pane = PanelContainer.new()
	_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_pane)
	_worn = HBoxContainer.new()
	_worn.alignment = BoxContainer.ALIGNMENT_CENTER
	_worn.add_theme_constant_override("separation", 5)
	_worn.custom_minimum_size.y = 46
	col.add_child(_worn)


func _dino() -> Dino:
	return garden.chosen


# ---- Dressing up ----

func _show_dino() -> void:
	var d := _dino().data
	_name.text = d.name
	_strip.bg_color = Ui.hot(Ui.pale(Color(d.color)))
	_pane.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.pale(Color(d.color)).lightened(0.45), 22, 9, 0), 0, 0))
	if tab == "dragon" and _grown().is_empty():
		tab = "head"
	_put_on_stand(true)
	_open_tab(tab)
	_frame.say("What should %s wear?" % d.name)


## Up on the stand in what it's wearing now (turned the way it was, unless
## it's somebody new).
func _put_on_stand(new := false) -> void:
	var was := _stand
	_stand = Shop.Stand.new(DinoData.from_dict(_dino().data.to_dict()))
	_stand.mouse_filter = Control.MOUSE_FILTER_STOP
	_stand.mouse_default_cursor_shape = Control.CURSOR_DRAG
	if was:
		if not new:
			_stand.like(was)
		_pane.remove_child(was)
		was.queue_free()
	_pane.add_child(_stand)
	if not new:
		_stand.hop()


func _tap(it: String) -> void:
	var on: bool = _dino().data.accessories.get(Gear.slot_of(it), "") != it
	_dino().wear(it)
	if not on:
		Sfx.play("pop")
	_changed()


func _tap_part(part: String) -> void:
	_dino().toggle_dragon(part)
	_changed()


func _take_all_off() -> void:
	var d := _dino()
	for it in d.data.accessories.values():
		d.wear(it)
	Sfx.play("pop")
	_changed()


func _changed() -> void:
	_put_on_stand()
	_fill()


func _step(by: int) -> void:
	if garden.dinos.size() < 2:
		return
	garden.step_dino(by)
	Sfx.play("turn")
	_show_dino()


func _step_tab(by: int) -> void:
	var ids := _shown_tabs()
	Sfx.play("open")
	_open_tab(ids[posmod(ids.find(tab) + by, ids.size())])


# ---- What you own ----

func _grown() -> Array:
	return Tune.DRAGON.PARTS.filter(func(p): return String(_dino().data.dragon.get(p, "")) != "")


func _shown_tabs() -> Array:
	return TABS.keys().filter(func(t): return t != "dragon" or not _grown().is_empty())


func _open_tab(id: String) -> void:
	if id != tab:
		kind = ""
	tab = id
	last_tab = id
	_frame.accent = Ui.hot(TABS[id])
	_back.queue_redraw()
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	var px := 14 if _frame.tall or Screen.size().y < 560.0 else 17
	for t in _shown_tabs():
		var b := Ui.pill("Dragon" if t == "dragon" else Tune.GEAR.SLOTS[t], Ui.hot(TABS[t]) if t == tab else Ui.PAPER, px)
		b.name = "Tab_" + t
		b.custom_minimum_size.y = px * 2.9
		b.set_meta("quiet", true)
		b.pressed.connect(func():
			if t != tab:
				Sfx.play("open")
				_open_tab(t))
		_tabs.add_child(b)
	_scroll.scroll_vertical = 0
	_fill()


func _fill() -> void:
	for box: Control in [_flow, _worn]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var d := _dino().data
	if tab == "dragon":
		for part in _grown():
			var on: bool = not part in d.dragon_off
			var look: Dictionary = Tune.DRAGON.LOOKS[d.dragon[part]]
			_flow.add_child(_tile(load("res://art/fruit/dragon_%s.png" % d.dragon[part]), "%s %s" % [look.label, String(Tune.DRAGON.PART_LABELS[part]).to_lower()], look.puff, on, _tap_part.bind(part), "Part_" + part))
	else:
		var on: String = d.accessories.get(tab, "")
		if kind != "":
			_flow.add_child(_kind_head())
			for cid in Gear.mine_first(kind):
				var it := Gear.item(kind, cid)
				var called := Gear.color_label(it)
				var b := _gear_tile(it, called.left(1).to_upper() + called.substr(1), on == it, _tap.bind(it), "" if Game.wardrobe.has(it) else "🔒")
				b.name = "It_" + it.validate_node_name()
				_flow.add_child(b)
		else:
			var kinds := Gear.owned_kinds(tab)
			for k in kinds:
				var n := Gear.owned_colors(k).size()
				var b := _gear_tile(Gear.item(k, Gear.default_color(k)), Tune.ACCESSORIES[k].label, on != "" and Gear.kind_of(on) == k, _open_kind.bind(k), "%d color%s" % [n, "" if n == 1 else "s"])
				b.name = "Kind_" + k
				_flow.add_child(b)
			if kinds.is_empty():
				_flow.add_child(_nothing())
	# What it has on, tab by tab.
	var on_now: Array = Tune.GEAR.SLOTS.keys().filter(func(s): return d.accessories.get(s, "") != "")
	for slot in on_now:
		var it: String = d.accessories[slot]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("quiet", true)
		b.icon = garden.hud.portraits.gear(it)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = "Take off the " + Gear.label(it)
		var c := Ui.pale(Gear.color_of(it).lightened(0.2))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Ui.pad(Ui.box(c.lightened(0.2 if st == "hover" else 0.0), 15, 6, 3), 4, 4))
		b.pressed.connect(_tap.bind(it))
		_worn.add_child(b)
	if on_now.is_empty():
		var l := Ui.note("Nothing on. Just a dino.", 16)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_worn.add_child(l)
	elif on_now.size() > 1:
		var b := Ui.pill("All off", Ui.PAPER, 13)
		b.name = "AllOff"
		b.custom_minimum_size.y = 42
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_meta("quiet", true)
		b.pressed.connect(_take_all_off)
		_worn.add_child(b)


## Opens an accessory's colors ("": back to all the accessories).
func _open_kind(k: String) -> void:
	kind = k
	Sfx.play("open" if k != "" else "close")
	_scroll.scroll_vertical = 0
	_fill()


## Above an accessory's colors: the way back, and what it is.
func _kind_head() -> Control:
	var line := HBoxContainer.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.custom_minimum_size.x = maxf(200.0, _box.size.x - 44.0)   # (a row of its own)
	line.add_theme_constant_override("separation", 10)
	var b := Ui.dot("❮", 44)
	b.name = "AllKinds"
	b.set_meta("quiet", true)
	b.pressed.connect(_open_kind.bind(""))
	line.add_child(b)
	var l := Ui.heading(Tune.ACCESSORIES[kind].label, 20)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(l)
	return line


## A tile for an accessory in one color. tag: under its name ("🔒": you don't own that color yet).
func _gear_tile(it: String, called: String, on: bool, tapped: Callable, tag: String) -> Button:
	var locked := tag == "🔒"
	var opts := {"color": Ui.pale(Gear.color_of(it).lightened(0.2)), "w": 104.0, "off": locked}
	if on or tag != "":
		opts["tag"] = "On" if on else tag
	var b := Ui.tile(Ui.blank(), called, opts)
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # (so a finger can drag the list)
	b.custom_minimum_size = Vector2(104, 148)
	b.set_meta("quiet", true)
	if on:
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Ui.box(Ui.hot(TABS[tab]), 22, 10, 4))
	garden.hud.portraits.gear_soon(it, b.find_child("Pic", true, false), "texture")
	b.pressed.connect(_not_yet.bind(it) if locked else tapped)
	return b


func _not_yet(it: String) -> void:
	Sfx.play("no")
	_frame.say("No %s yet. New colors turn up in the Shop." % Gear.label(it))


func _tile(pic: Texture2D, called: String, c: Color, on: bool, tapped: Callable, id: String) -> Button:
	var b := Ui.tile(pic, called, {"color": c, "w": 104.0, "tag": "On" if on else "Off"} if on else {"color": c, "w": 104.0})
	b.name = id
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # (so a finger can drag the list)
	b.custom_minimum_size = Vector2(104, 148)
	b.set_meta("quiet", true)
	if on:
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Ui.box(Ui.hot(TABS[tab]), 22, 10, 4))
	b.pressed.connect(tapped)
	return b


## An empty tab: where to get something for it.
func _nothing() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	var l := Ui.note("Nothing for the %s yet!" % String(Tune.GEAR.SLOTS[tab]).to_lower(), 19)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	var b := Ui.pill("Look in the Shop", Ui.LEMON, 16)
	b.name = "ToShop"
	b.custom_minimum_size.y = 46
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): to_shop.emit())
	col.add_child(b)
	return col


# ---- Fitting the screen ----

func _process(_delta: float) -> void:
	_layout()


func _layout() -> void:
	var sz := Screen.size()
	_frame.fit(sz)
	var u := _frame.u
	var room := _frame.inside()
	var mid := _frame.strip_mid()
	_leave.set_to("back", "Done", u)
	_leave.position = Vector2(24.0 * u if _frame.tall else sz.x - 44.0 * u - _leave.size.x, mid - _leave.size.y * 0.5)
	Ui.px(_title, int((28.0 if _frame.tall else 32.0) * u))
	_title.size = Vector2.ZERO
	_title.position = Vector2(sz.x - 30.0 * u - _title.size.x if _frame.tall else 52.0 * u, mid - _title.size.y * 0.5)
	var m := 10.0 * u
	var top := room.position.y + _rail() + 6.0
	var w := minf(room.size.x - 2.0 * m, 1080.0)
	var x := (sz.x - w) * 0.5
	var th := _tabs.get_combined_minimum_size().y + 8.0
	_tabs.size = Vector2(w, 0.0)
	var h := room.end.y - m - top
	if _frame.tall:   # the dino, then the tabs and everything you own under your thumb
		var ch := h * 0.47
		_card.position = Vector2(x, top)
		_card.size = Vector2(w, ch)
		_tabs.position = Vector2(x, top + ch + 8.0)
		_box.position = Vector2(x, top + ch + 8.0 + th)
		_box.size = Vector2(w, h - ch - 8.0 - th)
	else:
		_tabs.position = Vector2(x, top)
		h = minf(h - th, 620.0)
		var bw := w * 0.55
		_box.position = Vector2(x, top + th)
		_box.size = Vector2(bw, h)
		_card.position = Vector2(x + bw + 12.0, top + th)
		_card.size = Vector2(w - bw - 12.0, h)
	if sz != _built_for:
		var first := _built_for == Vector2.ZERO
		_built_for = sz
		_back.queue_redraw()
		if not first:
			_open_tab.call_deferred(tab)   # (its lettering goes by the screen)


func _rail() -> float:
	return (26.0 if _frame.tall or Screen.size().y < 560.0 else 40.0) * _frame.u


## The room: striped wallpaper, a wooden floor, and a rail of hangers along
## the top in the tabs' colors.
func _draw_back() -> void:
	var sz := Screen.size()
	var room := _frame.inside()
	var c: Color = TABS[tab]
	_back.draw_rect(Rect2(Vector2.ZERO, sz), c.lerp(Color.WHITE, 0.6))
	var step := 92.0
	for i in int(sz.x / step) + 1:
		_back.draw_rect(Rect2(i * step, 0, step * 0.5, sz.y), c.lerp(Color.WHITE, 0.7))
	var low := room.end.y - 70.0 * _frame.u
	_back.draw_rect(Rect2(0, low, sz.x, sz.y - low), Color("#d9a06a"))
	_back.draw_rect(Rect2(0, low, sz.x, 9), Color.WHITE)
	_back.draw_line(Vector2(0, low), Vector2(sz.x, low), Ui.INK, 4.0)
	_back.draw_line(Vector2(0, low + 10), Vector2(sz.x, low + 10), Ui.INK, 3.0)
	var h := _rail()
	var y := room.position.y + h * 0.3
	var gap := 58.0 * _frame.u
	var hues := TABS.values()
	for i in int(sz.x / gap) + 1:
		var at := Vector2(i * gap + gap * 0.5, y)
		var line := PackedVector2Array([at + Vector2(0, h * 0.2), at + Vector2(h * 0.42, h * 0.55), at + Vector2(-h * 0.42, h * 0.55), at + Vector2(0, h * 0.2)])
		_back.draw_line(at, at + Vector2(0, h * 0.2), Ui.INK, 3.0, true)
		_back.draw_polyline(line, Ui.INK, 8.0, true)
		_back.draw_polyline(line, Ui.hot(hues[i % hues.size()]), 3.5, true)
	_back.draw_line(Vector2(0, y), Vector2(sz.x, y), Ui.INK, 9.0)
	_back.draw_line(Vector2(0, y), Vector2(sz.x, y), Color("#e8c08a"), 4.0)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if kind != "":   # (first back to all the accessories)
			_open_kind("")
		else:
			Sfx.play("close")
			leave.emit()
	elif e.is_action_pressed("ui_down"):
		_step(1)
	elif e.is_action_pressed("ui_up"):
		_step(-1)
	elif e.is_action_pressed("ui_right"):
		_step_tab(1)
	elif e.is_action_pressed("ui_left"):
		_step_tab(-1)
	else:
		return
	get_viewport().set_input_as_handled()
