class_name FortuneTent
extends Control
## The Fortune Teller's tent: a dino has its fortune told. Pick one of
## three face-down tarot cards (Tune.TAROT_DECK); it flips over (maybe
## upside down: reversed) and the teller reads it. One card per lifetime.
## The cards are placeholders (a symbol, numeral and name) until the
## owner draws them.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const BG := Color("#1b1030")
const GOLD := Color("#f2c14e")
const INK := Color("#2a1a3a")
const CARD_SIZE := Vector2(170, 270)

var dino: Dino
var hud: Node
var _cards: Array[Control] = []
var _offer: Array = []
var _picked := false
var _line: Label
var _back: Button
var _reading: VBoxContainer
var _row: HBoxContainer
var _row_box: Control       # holds the cards' row, shrunk to fit the screen (_fit)
var _col: VBoxContainer


static func open(h: Node, d: Dino) -> FortuneTent:
	var t := FortuneTent.new()
	t.hud = h
	t.dino = d
	h.add_child(t)
	return t


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = hud._root.theme
	Music.play("fortune")

	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Twinkling stars and the tent's draped stripes.
	# (Placed by anchors, as shares of the screen, so they stretch with it.)
	for i in 9:
		var drape := ColorRect.new()
		drape.color = Color(0.45, 0.2, 0.55, 0.16 if i % 2 else 0.08)
		drape.anchor_left = i / 9.0
		drape.anchor_right = (i + 1) / 9.0
		drape.anchor_bottom = 1.0
		drape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(drape)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		var s := Label.new()
		s.text = ["✦", "✧", "·", "⋆"][i % 4]
		s.modulate = Color(1, 0.9, 0.6, rng.randf_range(0.25, 0.8))
		s.add_theme_font_size_override("font_size", rng.randi_range(10, 26))
		s.anchor_left = rng.randf()
		s.anchor_right = s.anchor_left
		s.anchor_top = rng.randf()
		s.anchor_bottom = s.anchor_top
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.set_meta("tw", rng.randf() * TAU)
		add_child(s)

	var col := VBoxContainer.new()
	_col = col
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	add_child(col)

	var title := Ui.heading("Fortune teller", 34, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size.x = 700
	_line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_line.add_theme_font_size_override("font_size", 22)
	_line.add_theme_color_override("font_color", Color("#f3e9ff"))
	col.add_child(_line)

	_row_box = Control.new()
	col.add_child(_row_box)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 28)
	_row_box.add_child(_row)

	_reading = VBoxContainer.new()
	_reading.alignment = BoxContainer.ALIGNMENT_CENTER
	_reading.add_theme_constant_override("separation", 6)
	_reading.custom_minimum_size.y = 110
	col.add_child(_reading)

	var back := Ui.pill("Garden", Ui.PURPLE, 18)
	_back = back
	back.custom_minimum_size = Vector2(170, 58)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	col.add_child(back)

	var d := dino.data
	if not d.fortune.is_empty():
		# Already read this life: show its card.
		_line.text = "Ahh, %s… I see your fortune is already written for this life." % d.name
		var c := _make_card(d.fortune.card, d.fortune.get("reversed", false), true)
		_row.add_child(c)
		_show_reading(d.fortune.card, d.fortune.get("reversed", false), false)
		_reading.add_child(_small("One card per lifetime. When %s is reborn, the cards may speak again." % d.name))
		return
	var price: int = Tune.TAROT.PRICE
	_line.text = "Welcome, little %s. The cards know your path…\nChoose one. (A reading is %d 🪙.)" % [d.name, price]
	var deck := Tune.TAROT_DECK.keys()
	deck.shuffle()
	_offer = deck.slice(0, Tune.TAROT.OFFER)
	for id in _offer:
		var c := _make_card(id, false, false)
		_row.add_child(c)
		_cards.append(c)
		var btn := Button.new()   # the whole card is the button
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_pick.bind(c))
		btn.mouse_entered.connect(func(): if not _picked: _lift(c, true))
		btn.mouse_exited.connect(func(): if not _picked: _lift(c, false))
		c.add_child(btn)


func _process(_delta: float) -> void:
	_fit()
	var t := Time.get_ticks_msec() / 1000.0
	for s in get_children():
		if s.has_meta("tw"):
			s.modulate.a = 0.35 + 0.35 * sin(t * 1.5 + float(s.get_meta("tw")))


## Fits the tent to the screen (every frame): the words wrap to its width,
## and the cards shrink when the screen is too narrow or too short for them.
func _fit() -> void:
	var sz := Screen.size()
	var room := sz.x - 2.0 * Tune.SCREEN.MARGIN
	_line.custom_minimum_size.x = minf(700.0, room)
	for c in _reading.get_children():
		if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF:
			c.custom_minimum_size.x = minf(640.0, room)
	var need := _row.get_combined_minimum_size()
	var others := _col.get_combined_minimum_size().y - _row_box.custom_minimum_size.y
	var k := clampf(minf(room / maxf(need.x, 1.0), (sz.y - 24.0 - others) / maxf(need.y, 1.0)), 0.35, 1.0)
	_row.size = need
	_row.scale = Vector2(k, k)
	_row_box.custom_minimum_size = need * k
	_row.position = Vector2((_row_box.size.x - need.x * k) * 0.5, 0.0)


func _input(e: InputEvent) -> void:
	# The tent has your full attention: no garden keys meanwhile.
	if e is InputEventKey and e.pressed:
		if e.is_action_pressed("ui_cancel"):
			close()
		elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not e.echo:
			Screen.confirm()
		get_viewport().set_input_as_handled()


func close() -> void:
	Music.play(Game.garden_id)
	if hud.card and hud.card.visible:
		hud.card.refresh()
	queue_free()


# ---- The cards ----

## A tarot card: its back (deep purple, gold moons and stars) and its face
## (the placeholder: color band, numeral, symbol, name). face_up shows the face.
func _make_card(id: String, reversed: bool, face_up: bool) -> Control:
	var info: Dictionary = Tune.TAROT_DECK[id]
	var holder := Control.new()
	holder.custom_minimum_size = CARD_SIZE
	holder.pivot_offset = CARD_SIZE * 0.5
	holder.set_meta("id", id)

	var back := PanelContainer.new()
	back.name = "Back"
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("#3b1f5e")
	bs.border_color = GOLD
	bs.set_border_width_all(5)
	bs.set_corner_radius_all(14)
	bs.corner_radius_top_left = 34
	bs.corner_radius_bottom_right = 34
	back.add_theme_stylebox_override("panel", bs)
	var bl := Label.new()
	bl.text = "✦\n☾ ✧ ☽\n✦"
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bl.add_theme_font_size_override("font_size", 34)
	bl.add_theme_color_override("font_color", GOLD)
	back.add_child(bl)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(back)

	var face := PanelContainer.new()
	face.name = "Face"
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.pivot_offset = CARD_SIZE * 0.5
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color("#fff6e3")
	fs.border_color = Ui.INK
	fs.set_border_width_all(5)
	fs.set_corner_radius_all(14)
	fs.corner_radius_top_left = 34
	fs.corner_radius_bottom_right = 34
	fs.content_margin_top = 8
	fs.content_margin_bottom = 8
	face.add_theme_stylebox_override("panel", fs)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fv := VBoxContainer.new()
	fv.alignment = BoxContainer.ALIGNMENT_CENTER
	face.add_child(fv)
	var num := Ui.words(info.n, 18)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(num)
	var art := PanelContainer.new()   # where the owner's card art will go
	var ast := StyleBoxFlat.new()
	ast.bg_color = info.color.lightened(0.35)
	ast.border_color = Ui.INK
	ast.set_border_width_all(4)
	ast.set_corner_radius_all(60)
	art.add_theme_stylebox_override("panel", ast)
	art.custom_minimum_size = Vector2(120, 120)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var icon := Label.new()
	icon.text = info.icon
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 64)
	art.add_child(icon)
	fv.add_child(art)
	var nm := Ui.words(info.name, 15)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fv.add_child(nm)
	face.rotation = PI if reversed else 0.0
	holder.add_child(face)

	back.visible = not face_up
	face.visible = face_up
	return holder


func _lift(c: Control, up: bool) -> void:
	var tw := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE * (1.07 if up else 1.0), 0.15)


## Turns a card over (squash to nothing sideways, swap sides, open again).
func _flip(c: Control, reversed: bool) -> void:
	c.get_node("Face").rotation = PI if reversed else 0.0
	var tw := c.create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale:x", 0.0, 0.18)
	tw.tween_callback(func():
		c.get_node("Back").visible = false
		c.get_node("Face").visible = true)
	tw.tween_property(c, "scale:x", c.scale.y, 0.18)


func _pick(c: Control) -> void:
	if _picked:
		return
	var price: int = Tune.TAROT.PRICE
	if Game.coins < price:
		_line.text = "The spirits ask %d 🪙 for a reading… come back when your purse is heavier. (You have %d.)" % [price, Game.coins]
		Sfx.play("no")
		return
	_picked = true
	Game.add_coins(-price)
	var id: String = c.get_meta("id")
	var reversed := randf() < float(Tune.TAROT.REVERSED_CHANCE)
	for k in _cards:
		for b in k.get_children():
			if b is Button:
				b.queue_free()
	Sfx.play("pop")
	_flip(c, reversed)
	var d := dino.data
	d.receive_fortune(id, reversed)
	Wishes.did(d, "cards")
	Game.save_game()
	_line.text = "The card is turning…"
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	Sfx.play("level")
	var tw := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE * 1.12, 0.3)
	_show_reading(id, reversed, true)
	# The other cards turn over too, faded: what might have been.
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	for k in _cards:
		if k != c:
			_flip(k, false)
			k.create_tween().tween_property(k, "modulate:a", 0.35, 0.4)


func _show_reading(id: String, reversed: bool, fresh: bool) -> void:
	for ch in _reading.get_children():
		ch.queue_free()
	Ui.confirm(_back)   # (nothing left to choose: Enter goes home)
	var info: Dictionary = Tune.TAROT_DECK[id]
	var side: Dictionary = info["rev" if reversed else "up"]
	var d := dino.data
	if fresh:
		_line.text = "%s drew %s%s!" % [d.name, info.name, " (reversed)" if reversed else ""]
	var say := Label.new()
	say.text = "“%s”" % side.say
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	say.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	say.add_theme_font_size_override("font_size", 24)
	say.add_theme_color_override("font_color", GOLD)
	_reading.add_child(say)
	_reading.add_child(_small(FortuneTent.describe(side)))
	if d.echoes() > 0:   # the same card in an earlier life: its gifts grow
		_reading.add_child(_small("✨ This card found %s again! It's drawn it in %d earlier %s, so its gifts grow by another %d%%." % [
			d.name, d.echoes(), "life" if d.echoes() == 1 else "lives", roundi(Tune.TAROT.STACK * d.echoes() * 100.0)]))
	if reversed:
		_reading.add_child(_small("Upside down: a quirk, a little good with a little bother."))


func _small(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(640.0, Screen.size().x - 2.0 * Tune.SCREEN.MARGIN)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color("#d9c8f0"))
	return l


## A card side's effects in plain words ("Fly grade +1 · Run training -15%").
static func describe(side: Dictionary) -> String:
	var bits := []
	if side.has("grade"):
		bits.append("%s grade +1" % String(side.grade).capitalize())
	if side.get("weakest", false):
		bits.append("weakest grade +1")
	var e: Dictionary = side.get("exp", {})
	for k in e:
		var pct := roundi((float(e[k]) - 1.0) * 100.0)
		bits.append("%s training %s%d%%" % ["All" if k == "all" else String(k).capitalize(), "+" if pct > 0 else "", pct])
	var dr: Dictionary = side.get("drain", {})
	var words := {"fullness": "gets hungry", "rest": "gets tired", "affection": "gets lonely"}
	for k in dr:
		var pct := roundi(absf(float(dr[k]) - 1.0) * 100.0)
		bits.append("%s %d%% %s" % [words.get(k, k), pct, "slower" if float(dr[k]) < 1.0 else "faster"])
	if side.has("friend"):
		var pct := roundi(absf(float(side.friend) - 1.0) * 100.0)
		bits.append("friendships grow %d%% %s" % [pct, "faster" if float(side.friend) > 1.0 else "slower"])
	if side.has("coins"):
		bits.append("race coins +%d%%" % roundi((float(side.coins) - 1.0) * 100.0))
	if side.has("luck"):
		bits.append("race coins ×%.2f to ×%.2f" % [side.luck[0], side.luck[1]])
	var tr: Dictionary = side.get("traits", {})
	for k in tr:
		bits.append("more %s" % k)
	return " · ".join(bits)
