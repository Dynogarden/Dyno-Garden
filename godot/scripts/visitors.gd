class_name Visitors
extends CanvasLayer
## 💌 Friends' dinos: copies of dinos friends have sent (DinoCode), kept in
## Game.visitors to race against at the Stadium. A card over whatever you're
## at: everyone who's visiting, one of them up close (just arrived, or tapped),
## and where you add a friend's code or send a dino of your own.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal race_them(d: DinoData)     # you tapped Race
signal closed

var you: DinoData                 # the dino you'd race or send
var _veil: ColorRect
var _sheet: HudParts.Sheet
var _faces: Portraits
var _who: DinoData = null         # up close (null: everybody)
var _new := ""                    # what's said about one that's just come
var _said := ""                   # …and about anything else (a code that didn't work)
var _sure := false                # goodbye was tapped once


static func open(over: Node, yours: DinoData, arrived: DinoData = null, news := "") -> Visitors:
	var v := Visitors.new()
	v.you = yours
	v._who = arrived
	v._new = news
	over.get_tree().root.add_child(v)
	return v


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_faces = Portraits.new()
	add_child(_faces)
	_veil = ColorRect.new()
	_veil.color = Color(Ui.INK, 0.42)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.theme = Ui.theme()
	_veil.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			back())
	add_child(_veil)
	_sheet = HudParts.Sheet.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.add_child(_sheet)
	_fill()
	Sfx.play("open")


func _process(_delta: float) -> void:   # (any screen: in the middle, as big as it needs)
	var sz := Screen.size()
	var w := minf(520.0, sz.x - 24.0)
	_sheet.size = Vector2(w, 0.0)
	_sheet.custom_minimum_size.x = w
	_sheet.position = ((sz - _sheet.size) * 0.5).max(Vector2(12.0, 8.0))


## Everything's heard here first while it's open.
func _input(e: InputEvent) -> void:
	if not e is InputEventKey:
		return
	if e.is_action_pressed("ui_cancel"):
		back()
	elif e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		for b in get_tree().get_nodes_in_group("confirm"):
			if is_ancestor_of(b) and not b.disabled:
				b.pressed.emit()
				break
	get_viewport().set_input_as_handled()


func back() -> void:
	Sfx.play("close")
	if _who and _new == "":
		_who = null
		_fill()
	else:
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _button(text: String, color: Color, tapped: Callable) -> Button:
	var b := Ui.pill(text, color, 16)
	b.custom_minimum_size.y = 50
	b.pressed.connect(tapped)
	_sheet.buttons.add_child(b)
	return b


func _fill() -> void:
	for c in _sheet.buttons.get_children():
		_sheet.buttons.remove_child(c)
		c.queue_free()
	for c in _sheet.col.get_children():
		if c != _sheet.said and c != _sheet.buttons:
			_sheet.col.remove_child(c)
			c.queue_free()
	if _who:
		_one(_who)
	else:
		_everyone()


func _everyone() -> void:
	_sheet.head("Friends' dinos", Ui.hot(Ui.PINK))
	var says := []
	if _said != "":
		says.append({"news": _said})
	if Game.visitors.is_empty():
		says.append("Send a friend a copy of one of your dinos, and add the ones they send you. Then race them at the Stadium!")
	_sheet.fill(says)
	if not Game.visitors.is_empty():
		var scroll := ScrollContainer.new()   # (plenty of friends: a page to scroll)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 6)
		scroll.add_child(row)
		for d: DinoData in Game.visitors:
			var b := face_button(d, _faces.of(d))
			b.pressed.connect(func():
				_who = d
				_new = ""
				_said = ""
				_sure = false
				_fill()
				Sfx.play("pick"))
			row.add_child(b)
		_sheet.col.add_child(scroll)
		_sheet.col.move_child(scroll, 1)
		var across := maxi(1, int((minf(520.0, Screen.size().x - 24.0) - 50.0) / 82.0))
		scroll.custom_minimum_size.y = minf(ceilf(Game.visitors.size() / float(across)) * 84.0, clampf(Screen.size().y - 280.0, 84.0, 252.0))
	_button("Add a dino", Ui.MINT, _add)
	if you:
		_button("Send %s" % you.name, Ui.LEMON, func(): send(you))
	_button("Close", Color.WHITE, close)


func _one(d: DinoData) -> void:
	_sheet.head(d.name, Ui.hot(Ui.PINK), _faces.of(d))
	var says := []
	if _new != "":
		says.append({"news": _new})
	says.append("%s%s, a friend's %s" % ["Baby " if d.baby else "", d.name, Tune.SPECIES[d.species].label])
	var best: Array = Tune.STATS.duplicate()
	best.sort_custom(func(a, b): return d.stats[a] > d.stats[b])
	says.append({"tags": best.slice(0, 3).map(func(s): return [s, str(d.stats[s]), Ui.hot(Ui.STAT_COLORS[s])])})
	if you == null:
		says.append({"small": "Once your first egg hatches, you can race them at the Stadium."})
	_sheet.fill(says)
	if you:
		Ui.confirm(_button("Race %s" % d.name, Ui.MINT, func():
			race_them.emit(d)
			close()))
	if _new != "":
		_button("Later", Color.WHITE, close)
		return
	_button("Really? Tap again" if _sure else "Say goodbye", Ui.PEACH, func():
		if not _sure:
			_sure = true
			_fill()
			return
		Game.visitors.erase(d)
		Game.save_game()
		_said = "%s went home. 👋" % d.name
		_who = null
		_fill())
	_button("Back", Color.WHITE, back)


func _add() -> void:
	SaveBox.ask_code(func(text: String):
		if not is_inside_tree() or text == "":
			return
		var got := welcome(text)
		Sfx.play("cheer" if got.has("dino") else "no")
		_who = got.get("dino")
		_new = got.said if got.has("dino") else ""
		_said = got.said
		_fill())


## A code that's come (pasted, or in a link): the dino joins the visitors.
## {"said"} and, if it worked, {"dino"}.
static func welcome(text: String) -> Dictionary:
	var got: Variant = DinoCode.read(text)
	if got is String:
		return {"said": got}
	var d: DinoData = got
	if Game.all_dinos().any(func(o): return DinoCode.tag(o) == DinoCode.tag(d)):
		return {"said": "That's %s, one of your own! Send the code to a friend. 💌" % d.name}
	for i in Game.visitors.size():
		if Game.visitors[i].id == d.id:
			Game.visitors.remove_at(i)
			Game.visitors.push_front(d)
			Game.save_game()
			return {"said": "%s is back, just as they are now!" % d.name, "dino": d}
	if Game.visitors.size() >= Tune.VISITORS_MOST:
		return {"said": "There's no room for %s: %d friends' dinos are here already. Say goodbye to one first." % [d.name, Game.visitors.size()]}
	Game.visitors.push_front(d)
	Game.save_game()
	return {"said": "%s is here to race! 🏁" % d.name, "dino": d}


## Sends a copy of one of yours.
static func send(d: DinoData) -> void:
	SaveBox.send_code(d.name, DinoCode.message(d), DinoCode.at_home(), func(how: String):
		if how != "":
			Sfx.play("pop")
			Game.say("A copy of %s is ready to paste into a message! 💌" % d.name if how == "copied" else "Off goes a copy of %s! 💌" % d.name))


## A dino's face in a circle with its name under it (the plaza's line-up has
## these too). ring: what's behind it.
static func face_button(d: DinoData, pic: Texture2D, ring := Color.WHITE, extra := Callable()) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(74, 78)
	b.set_meta("quiet", true)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.draw.connect(func():
		var mid := Vector2(37, 32)
		b.draw_circle(mid, 30.0, Ui.INK, true, -1.0, true)
		b.draw_circle(mid, 26.0, ring, true, -1.0, true)
		b.draw_set_transform(mid)
		HudParts.face(b, pic, 26.0, 60.0)
		b.draw_set_transform(Vector2.ZERO)
		if d.guest:   # (a friend's)
			b.draw_circle(Vector2(13, 12), 12.0, Ui.INK, true, -1.0, true)
			b.draw_circle(Vector2(13, 12), 9.5, Ui.hot(Ui.PINK), true, -1.0, true)
			b.draw_string(Look.hand_font(), Vector2(5, 18), "💌", HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		if extra.is_valid():
			extra.call(b, mid)
		var f := Ui.title_font()
		var px := 13
		while px > 8 and f.get_string_size(d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 72.0:
			px -= 1
		b.draw_string_outline(f, Vector2(0, 76), d.name, HORIZONTAL_ALIGNMENT_CENTER, 74, px, 6, Color.WHITE)
		b.draw_string(f, Vector2(0, 76), d.name, HORIZONTAL_ALIGNMENT_CENTER, 74, px, Ui.INK))
	b.ready.connect(func():   # (its picture's been taken by then)
		var tw := b.create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(b.queue_redraw))
	return b
