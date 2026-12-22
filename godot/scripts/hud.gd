class_name Hud
extends CanvasLayer
## Everything drawn over the garden: coins in the corner, the four menu
## buttons along the bottom (the owner's drawn buttons) with their trays,
## the message line, the dino card, the training note and the petting hand.

var garden: Node
var card: DinoCard
var _root: Control
var _coins: Label
var wallet: PanelContainer
var _status: Label
var _status_t := 0.0
var _menu: HBoxContainer
var _tray: PanelContainer
var _tray_scroll: ScrollContainer
var _tray_box: VBoxContainer
var _tray_open := ""
var _buttons := {}
var _toast: PanelContainer
var _toast_box: VBoxContainer
var _toast_items := {}         # "dinoId:stat" -> seconds left
var _hand: TextureRect
var _hint: Label
var _start_over_armed := 0.0
var _turn_box: HBoxContainer
var _card_parked: Dino = null   # the dino whose bottom card stepped aside for an open tray
var _shop_set := ""                    # which garden's things the shop shows
var decorating := false               # 🪴 Decorate is on: its tray comes back after each thing placed or put away
var _shop_btn: Button
var _deco_btn: Button
var _put_away: PanelContainer
var _cam_pad: HFlowContainer
var _open := Rect2()                 # the open part of the screen (not under the card, the top row or the menu)
var _bottom := 0.0                   # where trays and messages sit on (above the menu, or the card)
var _toast_bottom := 0.0
var _shop_tab := "garden"            # the shop's tab: "garden" (decor), "eggs" (eggs and treats) or "wear" (accessories)
var _race_folds := {}                # races tray: "dino id:level" -> shown open (if you've toggled it)


func setup(g: Node) -> void:
	garden = g
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)

	# Everything is put in place by _layout, every frame, from the room there is.
	# Coins and the garden shop, top left.
	wallet = PanelContainer.new()
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 12)
	wallet.add_child(wrow)
	_coins = Label.new()
	_coins.add_theme_font_size_override("font_size", 22)
	wrow.add_child(_coins)
	_shop_btn = Button.new()
	_shop_btn.text = "🛒 Shop"
	_shop_btn.add_theme_font_size_override("font_size", 20)
	_shop_btn.pressed.connect(toggle_tray.bind("shop"))
	wrow.add_child(_shop_btn)
	_deco_btn = Button.new()
	_deco_btn.text = "🪴 Decorate"
	_deco_btn.tooltip_text = "Place, move and put away decorations; buy new ones"
	_deco_btn.add_theme_font_size_override("font_size", 20)
	_deco_btn.pressed.connect(toggle_tray.bind("decorate"))
	wrow.add_child(_deco_btn)
	_root.add_child(wallet)

	# Camera buttons, top right (the keys, mouse and fingers do the same);
	# they wrap onto more rows when the screen is narrow.
	_cam_pad = HFlowContainer.new()
	_cam_pad.alignment = FlowContainer.ALIGNMENT_END
	_cam_pad.add_theme_constant_override("h_separation", 6)
	_cam_pad.add_theme_constant_override("v_separation", 6)
	_root.add_child(_cam_pad)
	for b in [["⟲", "left", "Turn left (Q)"], ["⟳", "right", "Turn right (E)"], ["▲", "up", "Look from higher (R)"],
			["▼", "down", "Look from lower (F)"], ["＋", "in", "Zoom in (mouse wheel, +)"], ["－", "out", "Zoom out (mouse wheel, -)"],
			["⌂", "home", "The whole garden (H)"]]:
		_cam_pad.add_child(_cam_button(b[0], b[1], b[2]))

	# "Put away": shown while you hold or place a tree or decoration.
	_put_away = PanelContainer.new()
	_put_away.size = Vector2(150, 96)
	_put_away.visible = false
	_put_away.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pa := Label.new()
	pa.text = "📦\nPut away"
	pa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pa.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pa.add_theme_font_size_override("font_size", 22)
	_put_away.add_child(pa)
	_root.add_child(_put_away)
	_put_away.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and garden.picked_item:
			garden.put_away_picked())
	# ⟲ ⟳: hold to turn what's being placed (beside 📦).
	_turn_box = HBoxContainer.new()
	_turn_box.add_theme_constant_override("separation", 8)
	_turn_box.visible = false
	for b in [["⟲", 1], ["⟳", -1]]:
		var tb := Button.new()
		tb.text = b[0]
		tb.tooltip_text = "Hold to turn it (or Q / E, or the mouse wheel)"
		tb.custom_minimum_size = Vector2(60, 60)
		tb.add_theme_font_size_override("font_size", 28)
		tb.focus_mode = Control.FOCUS_NONE
		var dir: int = b[1]
		tb.button_down.connect(func(): garden.item_turn = -dir)
		tb.button_up.connect(func(): garden.item_turn = 0)
		Screen.multi_touch(tb)   # (a second finger can turn what the first is holding)
		_turn_box.add_child(tb)
	_root.add_child(_turn_box)
	_update_coins()
	Game.coins_changed.connect(_update_coins)

	# The message line, above the menu.
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 19)
	_status.add_theme_color_override("font_color", Color("#26343a"))
	_status.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	_status.add_theme_constant_override("outline_size", 8)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_status)
	Game.message.connect(_say)

	# The four menu buttons.
	_menu = HBoxContainer.new()
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override("separation", 6)
	_root.add_child(_menu)
	for b in [["dinos", "btn_blank_blue.png", "Dinos"], ["food", "btn_blank_pink.png", "Food"],
			["gardens", "btn_blank_purple.png", "Gardens"], ["settings", "btn_blank_peach.png", "Settings"]]:
		_menu.add_child(_menu_button(b[0], b[1], b[2]))

	# The tray a menu button opens, just above the buttons. Taller than the
	# room there, it scrolls.
	_tray = PanelContainer.new()
	_tray.visible = false
	_tray_scroll = ScrollContainer.new()
	_tray_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tray.add_child(_tray_scroll)
	_tray_box = VBoxContainer.new()
	_tray_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_box.add_theme_constant_override("separation", 8)
	_tray_scroll.add_child(_tray_box)
	_root.add_child(_tray)
	Game.basket_changed.connect(func(): if _tray_open == "food": _fill_tray("food"))

	# The training note, bottom left.
	_toast = PanelContainer.new()
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box = VBoxContainer.new()
	_toast.add_child(_toast_box)
	_root.add_child(_toast)

	card = DinoCard.new()
	card.visible = false
	card.closed.connect(func(): garden.zoom_out())
	_root.add_child(card)

	# The petting hand.
	_hand = TextureRect.new()
	_hand.texture = load("res://art/ui/hand.png")   # (tools/make_hand.py; the owner's is in backups/ui)
	_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.modulate.a = 0.0
	_root.add_child(_hand)
	Input.set_custom_mouse_cursor(null)

	# The hint by the pointer: what a click there would do.
	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color("#3b2f2a"))
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(1.0, 0.98, 0.92, 0.92)
	hs.border_color = Color("#3b2f2a")
	hs.set_border_width_all(2)
	hs.set_corner_radius_all(10)
	hs.content_margin_left = 9
	hs.content_margin_right = 9
	hs.content_margin_top = 3
	hs.content_margin_bottom = 3
	_hint.add_theme_stylebox_override("normal", hs)
	_hint.visible = false
	_root.add_child(_hint)


func theme_of() -> Theme:
	return _root.theme


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = Look.hand_font()
	th.default_font_size = 18
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(1.0, 0.99, 0.97, 0.94)
	panel.border_color = Color("#2b2b2b")
	panel.set_border_width_all(3)
	panel.set_corner_radius_all(16)
	panel.content_margin_left = 14
	panel.content_margin_right = 14
	panel.content_margin_top = 8
	panel.content_margin_bottom = 10
	th.set_stylebox("panel", "PanelContainer", panel)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color("#fff6dc"), "hover": Color("#ffefc0"), "pressed": Color("#f6dc8c"),
			"focus": Color(0, 0, 0, 0), "disabled": Color("#eeeeee")}[state]
		s.border_color = Color("#2b2b2b") if state != "focus" else Color(0, 0, 0, 0)
		s.set_border_width_all(2)
		s.set_corner_radius_all(12)
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 3
		s.content_margin_bottom = 4
		th.set_stylebox(state, "Button", s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		th.set_color(c, "Button", Color("#2b2b2b"))
	th.set_color("font_color", "Label", Color("#2b2b2b"))
	return th


func _menu_button(id: String, pic: String, word: String) -> Control:
	var b := TextureButton.new()
	b.texture_normal = load("res://art/ui/" + pic)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(140, 90)
	b.mouse_entered.connect(func(): b.scale = Vector2.ONE if Screen.touch else Vector2(1.05, 1.05))
	b.mouse_exited.connect(func(): b.scale = Vector2.ONE)
	b.pressed.connect(toggle_tray.bind(id))
	if word != "":
		var l := Label.new()
		l.text = word
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 28)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color("#2b2b2b"))
		l.add_theme_constant_override("outline_size", 9)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	var open := TextureRect.new()
	open.texture = load("res://art/ui/btn_open.png")
	open.set_anchors_preset(Control.PRESET_FULL_RECT)
	open.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	open.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	open.mouse_filter = Control.MOUSE_FILTER_IGNORE
	open.visible = false
	b.add_child(open)
	_buttons[id] = open
	return b


# ---- Trays ----

func toggle_tray(id: String) -> void:
	if _tray_open == id:
		close_tray()
		return
	if card.showing() and card.docked == "bottom":
		# Along the bottom the card and a tray would sit on each other: the card
		# steps aside while the tray is open, but the camera stays on the dino
		# (so you can feed it and watch it eat), and comes back after.
		_card_parked = garden.focus
		hide_card()
	_tray_open = id
	decorating = id == "decorate"
	if id == "shop" or id == "decorate":
		_shop_set = ""   # (opens on this garden's things)
	for k in _buttons:
		_buttons[k].visible = k == id
	_fill_tray(id)
	_tray_scroll.scroll_vertical = 0
	_tray.visible = true


func close_tray() -> void:
	_tray_open = ""
	decorating = false
	_tray.visible = false
	for k in _buttons:
		_buttons[k].visible = false
	var parked := _card_parked
	_card_parked = null
	if parked and is_instance_valid(parked) and garden.focus == parked and not card.showing():
		show_card(parked, garden._card_side)


## Notes in a tray wrap to its width (on a narrow screen they'd run off it).
func _wrap_notes() -> void:
	for c in _tray_box.get_children():
		if c is Label:
			c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _clear_tray() -> void:
	for c in _tray_box.get_children():
		c.queue_free()


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	return l


## The Gardens tray: every garden (tap to go there) and the Dino Box
## (dinos stored away; bring one out into this garden).
func _fill_gardens() -> void:
	_tray_box.add_child(_title("🏡 Gardens"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	_tray_box.add_child(row)
	for id in Tune.GARDEN_ORDER:
		var info: Dictionary = Tune.GARDENS[id]
		var g: Dictionary = Game.gardens[id]
		var b := Button.new()
		var here: bool = id == Game.garden_id
		b.text = "%s %s · %d🦕%s" % [info.icon, info.label, g.dinos.size(), "  (here)" if here else ""]
		b.tooltip_text = info.about
		b.add_theme_font_size_override("font_size", 19)
		b.disabled = here
		b.pressed.connect(func():
			if garden.cocoon_busy():
				_say("Wait for the cocoon to open first. 💙")
				return
			close_tray()
			Game.switch_garden(id))
		row.add_child(b)
	var deco := Button.new()
	deco.text = "🪴 Decorate this garden"
	deco.pressed.connect(toggle_tray.bind("decorate"))
	_tray_box.add_child(deco)
	# The Dino Box.
	_tray_box.add_child(_title("📦 Dino Box (%d)" % Game.box.size()))
	if Game.box.is_empty():
		var l := Label.new()
		l.text = "Dinos you store from their card (🏡 Home) wait here, not getting hungry or older, until you bring them out."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 15)
		_tray_box.add_child(l)
		return
	var brow := HFlowContainer.new()
	brow.add_theme_constant_override("h_separation", 8)
	_tray_box.add_child(brow)
	for d in Game.box:
		var b := Button.new()
		b.text = "  %s ↗  " % d.name
		b.tooltip_text = "Bring %s out into this garden" % d.name
		b.add_theme_font_size_override("font_size", 19)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(d.color).lightened(0.25)
		s.border_color = Color("#2b2b2b")
		s.set_border_width_all(3)
		s.set_corner_radius_all(12)
		s.content_margin_left = 10
		s.content_margin_right = 10
		b.add_theme_stylebox_override("normal", s)
		b.pressed.connect(func():
			if Game.take_out(d):
				garden.bring_out(d)
				_say("%s is back in the garden! 🦕" % d.name)
				_fill_tray("gardens")
			else:
				_say("This garden is full (%d dinos and eggs at most)." % Tune.GARDEN_MAX))
		brow.add_child(b)


func _fill_tray(id: String) -> void:
	_clear_tray()
	_wrap_notes.call_deferred()
	var who: Dino = garden.chosen
	match id:
		"dinos":
			_tray_box.add_child(_title("🦕 Your dinos"))
			var row := HFlowContainer.new()
			row.add_theme_constant_override("h_separation", 8)
			_tray_box.add_child(row)
			for d in garden.dinos:
				var b := Button.new()
				b.text = "  %s  " % d.data.name
				b.add_theme_font_size_override("font_size", 22)
				var s := StyleBoxFlat.new()
				s.bg_color = Color(d.data.color).lightened(0.25)
				s.border_color = Color("#d8a520") if d == who else Color("#2b2b2b")
				s.set_border_width_all(3)
				s.set_corner_radius_all(12)
				s.content_margin_left = 10
				s.content_margin_right = 10
				b.add_theme_stylebox_override("normal", s)
				b.pressed.connect(func():
					close_tray()
					garden.focus_dino(d))
				row.add_child(b)
		"food":
			# A compact pocket of small fruit slots:
			# everyday fruit first, then huge ones, then dye fruit. Tap one to
			# feed the chosen dino, or drag it onto any dino.
			_tray_box.add_child(_title("🍎 Feed %s" % (who.data.name if who else "")))
			var pocket := HFlowContainer.new()
			pocket.add_theme_constant_override("h_separation", 6)
			pocket.add_theme_constant_override("v_separation", 6)
			_tray_box.add_child(pocket)
			var ids := Game.basket.keys()
			ids.sort_custom(func(a, b):
				var ka := (3 if a.begins_with("dragon_") else 2 if a.begins_with("dye_") else (1 if a.begins_with("huge") else 0))
				var kb := (3 if b.begins_with("dragon_") else 2 if b.begins_with("dye_") else (1 if b.begins_with("huge") else 0))
				return ka < kb if ka != kb else a < b)
			for fid in ids:
				pocket.add_child(_fruit_tile(fid, who))
			if ids.is_empty():
				var l := Label.new()
				l.text = "The basket is empty. Tap a tree to send %s to bash it! 🌳" % (who.data.name if who else "a dino")
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_tray_box.add_child(l)
		"gardens":
			_fill_gardens()
		"shop":
			_fill_shop()
		"decorate":
			_fill_decorate()
		"races":
			_fill_races(who)
		"colosseum":
			_fill_colosseum(who)
		"games":
			_fill_games(who)
		"settings":
			_tray_box.add_child(_title("⚙️ Settings"))
			var row := HFlowContainer.new()
			row.add_theme_constant_override("h_separation", 10)
			row.add_theme_constant_override("v_separation", 8)
			_tray_box.add_child(row)
			var snd := Button.new()
			snd.text = "🔇 Sound off" if not Game.muted else "🔊 Sound on"
			snd.pressed.connect(func():
				Game.muted = not Game.muted
				Music.refresh()
				_fill_tray("settings"))
			row.add_child(snd)
			var mus := Button.new()
			mus.text = "🎵 Music off" if Game.music_on else "🎵 Music on"
			mus.pressed.connect(func():
				Game.music_on = not Game.music_on
				Music.refresh()
				_fill_tray("settings"))
			row.add_child(mus)
			var save := Button.new()
			save.text = "💾 Save now"
			save.pressed.connect(func():
				Game.save_game()
				_say("Saved! 💾"))
			row.add_child(save)
			var baby := Button.new()
			baby.text = "🥚 Hatch a baby blob"
			baby.pressed.connect(func():
				close_tray()
				garden.add_baby())
			row.add_child(baby)
			var row2 := HFlowContainer.new()
			row2.add_theme_constant_override("h_separation", 10)
			row2.add_theme_constant_override("v_separation", 8)
			_tray_box.add_child(row2)
			var fast := Button.new()
			fast.text = "⏩ Fast growing: %s" % ("on (3 min)" if Game.fast_grow else "off (1 hour)")
			fast.pressed.connect(func():
				Game.fast_grow = not Game.fast_grow
				_fill_tray("settings"))
			row2.add_child(fast)
			row = row2
			var rich := Button.new()
			rich.text = "🪙 +500 coins (testing)"
			rich.pressed.connect(func(): Game.add_coins(500))
			row.add_child(rich)
			var over := Button.new()
			over.text = "Start over…"
			over.pressed.connect(_start_over.bind(over))
			row.add_child(over)
			var hint := Label.new()
			hint.text = "Tap a dino to pet it · double-tap for its card · hold to pet · drag to carry · ← → or ❮ ❯ pick a dino\nDrag the grass to look around · two fingers: pinch to zoom, twist to turn, slide up or down to tilt\nMouse and keys: right-drag or Q/E/R/F to turn and tilt · wheel or +/- to zoom · WASD to move · H whole garden · Esc zooms out\nTap a tree to bash it · hold a tree or decoration to move it (drop it on 📦 to put it away)"
			hint.add_theme_font_size_override("font_size", 15)
			_tray_box.add_child(hint)


# ---- The garden shop ----

func _fill_shop() -> void:
	_tray_box.add_child(_title("🛒 Shop · 🪙 %d" % Game.coins))
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 6)
	_tray_box.add_child(tabs)
	for t in [["garden", "🌳 Garden"], ["eggs", "🥚 Eggs & treats"], ["wear", "🧣 Accessories"]]:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.button_pressed = _shop_tab == t[0]
		b.pressed.connect(func():
			_shop_tab = t[0]
			_fill_tray("shop"))
		tabs.add_child(b)
	if _shop_tab == "eggs":
		_fill_egg_shop()
		return
	if _shop_tab == "wear":
		_fill_wear_shop()
		return
	_fill_catalog()
	_fill_things()
	var hint := Label.new()
	hint.text = "🪴 Decorate (top left) keeps all this open while you arrange the garden. Tap any tree, bush or decoration in the garden for ⟲ ⟳ (turn it) and 📦 (put it away); hold it to pick it up and move it."
	hint.add_theme_font_size_override("font_size", 14)
	_tray_box.add_child(hint)


# ---- Decorating ----

## The 🪴 Decorate tray: everything you've put away (📦 Your things, tap to
## place one) and every decoration there is, each garden's set a tap away:
## ones you have are placed from your things, ones you don't are marked 🛒
## with their price and bought right here. Decorating stays on: after you
## place something or put it away the tray comes back, until ✓ Done.
func _fill_decorate() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_tray_box.add_child(head)
	var t := _title("🪴 Decorate · 🪙 %d" % Game.coins)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var done := Button.new()
	done.text = "✓ Done"
	done.add_theme_font_size_override("font_size", 18)
	done.pressed.connect(close_tray)
	head.add_child(done)
	if not _fill_things():
		var l := Label.new()
		l.text = "📦 Your things: nothing put away yet. Tap anything in the garden (even a flower clump or a palm) and 📦 to keep it here."
		l.add_theme_font_size_override("font_size", 14)
		_tray_box.add_child(l)
	_fill_catalog()
	var hint := Label.new()
	hint.text = "Tap anything in the garden for ⟲ ⟳ (turn it) and 📦 (put it away); hold it to pick it up and move it."
	hint.add_theme_font_size_override("font_size", 14)
	_tray_box.add_child(hint)


## What's put away, by kind: id -> its entries (oldest first).
func _stored_by_id() -> Dictionary:
	var out := {}
	for e in Game.storage:
		if Tune.DECOR.has(e.id):
			if not out.has(e.id):
				out[e.id] = []
			out[e.id].append(e)
	return out


## 📦 Your things: one button per kind you've put away (×N), tap to place
## one. Returns whether there was anything.
func _fill_things() -> bool:
	var mine := _stored_by_id()
	if mine.is_empty():
		return false
	_tray_box.add_child(_title("📦 Your things (tap to place)"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	_tray_box.add_child(row)
	for id in mine:
		var info: Dictionary = Tune.DECOR[id]
		var b := Button.new()
		b.text = "%s %s%s" % [info.icon, info.label, (" ×%d" % mine[id].size()) if mine[id].size() > 1 else ""]
		b.pressed.connect(_place_stored.bind(mine[id][0]))
		row.add_child(b)
	return true


## Each garden's set of decorations (this garden's at first, the others a
## tap away) and the everyday ones: a tile for each, placed from your
## things if you have one (📦 ×N), else marked 🛒 with its price and
## bought with a tap.
func _fill_catalog() -> void:
	var sets := HFlowContainer.new()
	sets.add_theme_constant_override("h_separation", 6)
	sets.add_theme_constant_override("v_separation", 6)
	_tray_box.add_child(sets)
	if _shop_set == "" or not Tune.GARDENS.has(_shop_set):
		_shop_set = Game.garden_id
	var here := _tray_open
	for gid in Tune.GARDEN_ORDER:
		var g: Dictionary = Tune.GARDENS[gid]
		var sb := Button.new()
		sb.text = "%s %s things" % [g.icon, g.label]
		sb.toggle_mode = true
		sb.button_pressed = gid == _shop_set
		sb.add_theme_font_size_override("font_size", 14)
		sb.focus_mode = Control.FOCUS_NONE
		sb.pressed.connect(func():
			_shop_set = gid
			_fill_tray(here))
		sets.add_child(sb)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_tray_box.add_child(grid)
	var ids := []
	for id in Tune.DECOR:
		if Tune.DECOR[id].get("garden", "") == _shop_set:
			ids.append(id)
	for id in Tune.DECOR:
		if not Tune.DECOR[id].has("garden"):
			ids.append(id)
	var mine := _stored_by_id()
	for id in ids:
		var info: Dictionary = Tune.DECOR[id]
		var have: Array = mine.get(id, [])
		var price := int(info.price)
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override("separation", 2)
		grid.add_child(tile)
		var b := Button.new()
		b.custom_minimum_size = Vector2(108, 78)
		b.tooltip_text = info.about
		b.add_theme_font_size_override("font_size", 14)
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(10)
		st.border_color = Color("#2b2b2b")
		st.set_border_width_all(2)
		if not have.is_empty():   # yours: placed from your things
			b.text = "%s\n%s\n📦 ×%d · place" % [info.icon, info.label, have.size()]
			b.pressed.connect(_place_stored.bind(have[0]))
			st.bg_color = Color("#dcf3d2")
		else:   # not yours yet: 🛒 buy it right here
			b.text = "%s\n%s\n🛒 🪙 %d" % [info.icon, info.label, price]
			b.pressed.connect(_buy.bind(id))
			st.bg_color = Color("#fff1cf") if info.has("garden") else Color("#fff6dc")
			if Game.coins < price:
				b.modulate.a = 0.55
		b.add_theme_stylebox_override("normal", st)
		tile.add_child(b)
		if not have.is_empty():   # (and another one, if you like)
			var more := Button.new()
			more.text = "🛒 +1 · 🪙 %d" % price
			more.add_theme_font_size_override("font_size", 12)
			more.modulate.a = 1.0 if Game.coins >= price else 0.55
			more.pressed.connect(_buy.bind(id))
			tile.add_child(more)


## Accessories: a rotating stock (Game.shop_gear) of a few kinds, each in
## one color, swapped for a new pick at every restock (with the eggs), so
## it's worth popping back to see what's in. Bought ones are worn from the
## dino card's 🧣 Wear page.
func _fill_wear_shop() -> void:
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_tray_box.add_child(grid)
	var stock := Game.shop_gear()
	for e in stock:
		var it: String = e.it
		var kind := Gear.kind_of(it)
		if not Tune.ACCESSORIES.has(kind):
			continue
		var info: Dictionary = Tune.ACCESSORIES[kind]
		var price := int(info.price)
		var sold: bool = e.sold or Game.wardrobe.has(it)
		var name := "%s\n%s" % [String(Tune.COLORS[Gear.color_id_of(it)].label).capitalize(), info.label]   # (color on its own line, so long names fit)
		var tile := _shop_tile(null, ("%s\nYours! ✓" % name) if sold else "%s\n🪙 %d" % [name, price],
			sold or Game.coins < price, info.about)
		tile.get_node("Col/Pic").add_child(_gear_swatch(it))
		tile.pressed.connect(_buy_accessory.bind(e))
		grid.add_child(tile)
	if stock.is_empty():
		var l := Label.new()
		l.text = "You own every accessory in every color. Wow! 🧣"
		_tray_box.add_child(l)
	var left := maxi(0, int(float(Game.shop.restock_at) - Time.get_unix_time_from_system()))
	var hint := Label.new()
	hint.text = "New accessories in %d:%02d (each one only in the color shown). Put them on from a dino's card: 🧣 Wear." % [left / 60, left % 60]
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	_tray_box.add_child(hint)


## A round swatch in the item's color with its icon on it.
func _gear_swatch(it: String) -> Control:
	var info: Dictionary = Tune.ACCESSORIES[Gear.kind_of(it)]
	var c := Gear.color(Gear.color_id_of(it))
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(52, 52)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(26)
	sb.border_color = Color("#2b2b2b")
	sb.set_border_width_all(2)
	if info.get("garden", "") == "neon":   # Neon Night things: a glowing rim
		sb.border_color = c.lightened(0.45)
		sb.set_border_width_all(3)
		sb.shadow_color = Color(c.lightened(0.3), 0.8)
		sb.shadow_size = 6
	box.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = info.icon
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 26)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return box


func _buy_accessory(e: Dictionary) -> void:
	var it: String = e.it
	var price := int(Tune.ACCESSORIES[Gear.kind_of(it)].price)
	if e.sold or Game.wardrobe.has(it) or Game.coins < price:
		return
	Game.add_coins(-price)
	Game.wardrobe.append(it)
	e.sold = true
	Sfx.play("coin")
	var who: Dino = garden.chosen
	if who and who.data.accessories.get(Gear.slot_of(it), "") == "":
		who.wear(it)   # the chosen dino tries it on right away if that spot is free
		_say("%s is wearing the %s! 🧣" % [who.data.name, Gear.label(it)])
	else:
		_say("You bought the %s! Put it on from a dino's card (🧣 Wear)." % Gear.label(it))
	Game.save_game()
	_fill_tray("shop")


func _fill_egg_shop() -> void:
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_tray_box.add_child(grid)
	# Heart fruit, always.
	var heart := _shop_tile(load("res://art/fruit/heart.png"), "Heart fruit\n🪙 %d" % Tune.SHOP.HEART_PRICE,
		Game.coins < Tune.SHOP.HEART_PRICE, "Lots of Affection and a burst of hearts. (Breeding will use it too.)")
	heart.pressed.connect(func():
		if Game.coins >= Tune.SHOP.HEART_PRICE:
			Game.add_coins(-Tune.SHOP.HEART_PRICE)
			Game.add_fruit("heart")
			Sfx.play("coin")
			_say("A heart fruit is in the basket. 💗"))
	grid.add_child(heart)
	grid.add_child(_dye_tile())
	grid.add_child(_dragon_tile())
	# This stock of eggs.
	for e in Game.shop_eggs():
		var price := Eggs.price(e)
		var f: Dictionary = Tune.EGGS.FINISHES[e.finish]
		var label := Eggs.color_name(e)
		if e.tummy != "":
			label += "\ntwo-tone"
		if f.label != "":
			label = "%s %s\n%s" % [f.icon, f.label, label]
		var tile := _shop_tile(null, ("Sold!" if e.sold else label + "\n🪙 %d" % price),
			e.sold or Game.coins < price, Eggs.describe(e).capitalize())
		tile.get_node("Col/Pic").add_child(_egg_icon(e))
		tile.pressed.connect(_buy_egg.bind(e))
		grid.add_child(tile)
	var left := maxi(0, int(float(Game.shop.restock_at) - Time.get_unix_time_from_system()))
	var hint := Label.new()
	hint.text = "New eggs in %d:%02d. Bought eggs go in the garden: tap one to rock it and it hatches sooner.%s" % [
		left / 60, left % 60, "" if Game.garden_has_room() else "\n🏡 The garden is full (6 dinos and eggs)."]
	hint.add_theme_font_size_override("font_size", 14)
	_tray_box.add_child(hint)


## Dye fruit: one tile with a button per dye, each a bundle (Tune.DYE).
func _dye_tile() -> Control:
	var D := Tune.DYE
	var box := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	box.add_child(col)
	var title := Label.new()
	title.text = "🎨 Dye fruit · %d for 🪙 %d" % [D.BUNDLE, D.BUNDLE_PRICE]
	title.add_theme_font_size_override("font_size", 16)
	col.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	col.add_child(row)
	for dye in D.ORDER:
		var fid: String = "dye_" + dye
		var b := Button.new()
		b.icon = load("res://art/fruit/%s.png" % fid)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(50, 50)
		b.tooltip_text = "%d %s: each nudges a dino's color a little toward %s" % [D.BUNDLE, Tune.FRUITS[fid].plural, dye]
		b.disabled = Game.coins < D.BUNDLE_PRICE
		b.pressed.connect(func():
			if Game.coins < D.BUNDLE_PRICE:
				return
			Game.add_coins(-D.BUNDLE_PRICE)
			Game.add_fruit(fid, D.BUNDLE)
			Sfx.play("coin")
			_say("%d %s are in the basket. 🎨" % [D.BUNDLE, Tune.FRUITS[fid].plural])
			_fill_tray("shop"))
		row.add_child(b)
	var note := Label.new()
	note.text = "Contains artificial colors.\nEnjoy in moderation."
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color("#7a6a7a"))
	col.add_child(note)
	return box


## Dragonfruit: one tile, a button per kind (Tune.DRAGON).
func _dragon_tile() -> Control:
	var D := Tune.DRAGON
	var box := PanelContainer.new()
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	box.add_child(col)
	var title := Label.new()
	title.text = "🐉 Dragonfruit · 🪙 %d each" % D.PRICE
	title.add_theme_font_size_override("font_size", 16)
	col.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	for look in D.LOOKS:
		var fid: String = "dragon_" + look
		var b := Button.new()
		b.icon = load("res://art/fruit/%s.png" % fid)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(66, 66)
		b.tooltip_text = "%s: grows a dino into a %s, a little with each one" % [Tune.FRUITS[fid].label.capitalize(), D.LOOKS[look].label]
		b.disabled = Game.coins < D.PRICE
		b.pressed.connect(func():
			if Game.coins < D.PRICE:
				return
			Game.add_coins(-D.PRICE)
			Game.add_fruit(fid)
			Sfx.play("coin")
			_say("A %s is in the basket. 🐉" % Tune.FRUITS[fid].label)
			_fill_tray("shop"))
		row.add_child(b)
	var note := Label.new()
	note.text = "Each bite brings out the dragon.\nMix kinds for a mixed-up dragon!"
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color("#7a6a7a"))
	col.add_child(note)
	return box


## A shop tile: a picture on top (an icon, or added later by the caller
## into the tile's "Pic" box), the words under it.
func _shop_tile(icon: Texture2D, text: String, off: bool, tip: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(130, 128)
	b.tooltip_text = tip
	b.disabled = off
	var col := VBoxContainer.new()
	col.name = "Col"
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 6
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var pic := CenterContainer.new()
	pic.name = "Pic"
	pic.custom_minimum_size = Vector2(0, 54)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pic)
	if icon:
		var t := TextureRect.new()
		t.texture = icon
		t.custom_minimum_size = Vector2(52, 52)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.add_child(t)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 14)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if off:
		l.modulate = Color(1, 1, 1, 0.55)
	col.add_child(l)
	return b


## A little egg picture in its colors (speckles in the tummy color), and
## a ✨ or 💎 for a shiny or jewel finish.
func _egg_icon(e: Dictionary) -> Control:
	var body: Image = load("res://art/ui/egg_body.png").get_image()
	var specks: Image = load("res://art/ui/egg_specks.png").get_image()
	body.convert(Image.FORMAT_RGBA8)
	specks.convert(Image.FORMAT_RGBA8)
	var main := Color(e.color)
	var dot := Color(e.tummy) if e.tummy != "" else main.lightened(0.55)
	for y in body.get_height():
		for x in body.get_width():
			var c := body.get_pixel(x, y)
			var k := specks.get_pixel(x, y).a
			var tinted := Color(c.r * main.r, c.g * main.g, c.b * main.b, c.a)
			body.set_pixel(x, y, tinted.lerp(Color(dot, c.a), k))
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(body)
	t.custom_minimum_size = Vector2(52, 52)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(t)
	if e.finish != "plain":
		var l := Label.new()
		l.text = Tune.EGGS.FINISHES[e.finish].icon
		l.position = Vector2(36, -4)
		l.add_theme_font_size_override("font_size", 18)
		t.add_child(l)
	return holder


func _buy_egg(e: Dictionary) -> void:
	var price := Eggs.price(e)
	if e.sold or Game.coins < price:
		return
	if not Game.garden_has_room():
		_say("The garden is full (6 dinos and eggs). 🏡")
		Sfx.play("no")
		return
	var egg := e.duplicate()
	egg.erase("sold")
	Game.add_coins(-price)
	e.sold = true
	Game.add_egg(egg)
	Sfx.play("coin")
	_say("You bought %s! It's in the garden: tap it to rock it. 🥚" % Eggs.describe(e))
	_fill_tray("shop")


# ---- Races ----

func _fill_races(who: Dino) -> void:
	if not who:
		_tray_box.add_child(_title("🏁 Races: pick a dino first"))
		return
	var d := who.data
	_tray_box.add_child(_title("🏁 Races for %s" % d.name))
	# Each level folds away; the one this dino is working on starts open
	# (Beginner for a new dino). Tap a level's name to open or close it.
	var working := _working_level(d)
	for lv in Tune.CUPS.LEVELS:
		var key := "%s:%s" % [d.id, lv.id]
		var shown: bool = _race_folds.get(key, lv.id == working)
		var open_cups := 0
		var trophies := 0
		for ev_id in lv.events:
			open_cups += 1 if Cups.cup_open(d, lv.id, ev_id) else 0
			trophies += 1 if Cups.won(d, lv.id, ev_id) >= 5 else 0
		var head := Button.new()
		head.flat = true
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.focus_mode = Control.FOCUS_NONE
		head.add_theme_font_size_override("font_size", 20)
		var sum := "🔒 locked" if open_cups == 0 else "🏆 %d / %d" % [trophies, lv.events.size()]
		head.text = "%s %s %s   ·  %s" % ["▼" if shown else "▶", lv.icon, lv.label, sum]
		head.pressed.connect(func():
			_race_folds[key] = not shown
			_fill_tray(_tray_open))
		_tray_box.add_child(head)
		if not shown:
			continue
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		_tray_box.add_child(row)
		for ev_id in lv.events:
			row.add_child(_cup_box(d, who, lv, ev_id))
	var hint := Label.new()
	hint.text = "Win a race to open the next. Winning a cup's 5th race wins a prize! 🎁  (Races cost a little Rest and Fullness.)"
	hint.add_theme_font_size_override("font_size", 14)
	_tray_box.add_child(hint)


## 🏛️ The Colosseum tray: the four tiers, each five bouts in a row.
func _fill_colosseum(who: Dino) -> void:
	if not who:
		_tray_box.add_child(_title("🏛️ Colosseum: pick a dino first"))
		return
	var d := who.data
	_tray_box.add_child(_title("🏛️ Colosseum for %s" % d.name))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	_tray_box.add_child(row)
	for i in Tune.COLOSSEUM.TIERS.size():
		var t: Dictionary = Tune.COLOSSEUM.TIERS[i]
		var box := PanelContainer.new()
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		box.add_child(col)
		var best := Colosseum.best(d, i)
		var open := Colosseum.tier_open(d, i)
		var name := Label.new()
		name.text = "%s %s%s" % [t.icon, t.label, "  🏆" if best >= 5 else ""]
		name.add_theme_font_size_override("font_size", 17)
		col.add_child(name)
		var info := Label.new()
		info.add_theme_font_size_override("font_size", 13)
		info.text = ("Rivals' Power %d → %d" % [t.scales[0], t.scales[4]]) if open else "🔒 Clear %s first" % Tune.COLOSSEUM.TIERS[i - 1].label
		col.add_child(info)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 3)
		col.add_child(pips)
		for b in 5:
			var p := Label.new()
			p.text = "✓" if b < best else ("🎁" if b == 4 else str(b + 1))
			p.custom_minimum_size = Vector2(26, 26)
			p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(8)
			sb.bg_color = Color("#ffd166") if b < best else (Color("#ffffff") if open else Color("#c9c9c9"))
			sb.border_color = Color("#2b2b2b")
			sb.set_border_width_all(2)
			p.add_theme_stylebox_override("normal", sb)
			p.add_theme_font_size_override("font_size", 13)
			pips.add_child(p)
		var go := Button.new()
		go.text = "🤼 Enter"
		go.disabled = not open
		go.focus_mode = Control.FOCUS_NONE
		go.pressed.connect(func(): garden.start_colosseum(who, i))
		col.add_child(go)
		row.add_child(box)
	var hint := Label.new()
	hint.text = "Bonk your rival out of the ring! Mostly Power; Stamina keeps the bonks strong. Out of stamina? 💤 Power nap, then mash to rest. Five wins in a row clear a tier. 🎁"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	_tray_box.add_child(hint)


## 🎮 Garden minigames (scripts/minigame.gd): one tile per game with today's
## best and the best ever.
func _fill_games(who: Dino) -> void:
	if not who:
		_tray_box.add_child(_title("🎮 Games: pick a dino first"))
		return
	var d := who.data
	_tray_box.add_child(_title("🎮 Games with %s" % d.name))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	_tray_box.add_child(row)
	var today := Time.get_date_string_from_system()
	for id in Tune.MINIGAMES.ORDER:
		var g: Dictionary = Tune.MINIGAMES.GAMES[id]
		var rec: Dictionary = Game.minigames.get(id, {})
		var box := PanelContainer.new()
		box.custom_minimum_size.x = 170
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		box.add_child(col)
		var name := Label.new()
		name.text = "%s %s" % [g.icon, g.label]
		name.add_theme_font_size_override("font_size", 17)
		col.add_child(name)
		var info := Label.new()
		info.add_theme_font_size_override("font_size", 13)
		var stat := String(g.stat)
		info.text = "%s %d\n🎉 Today %d · 🏆 Best %d" % [stat.capitalize(), int(d.stats.get(stat, 0)),
			int(rec.get("today", 0)) if rec.get("day", "") == today else 0, int(rec.get("best", 0))]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(info)
		var go := Button.new()
		go.text = "▶ Play"
		go.focus_mode = Control.FOCUS_NONE
		go.tooltip_text = g.about
		go.pressed.connect(func(): Minigame.begin(garden, who, id))
		col.add_child(go)
		row.add_child(box)
	var hint := Label.new()
	hint.text = "%d seconds each: hold a finger (or the mouse) where %s should go. Grab things quickly in a row for a combo! Points give exp and coins, and beating today's best pays a bonus." % [int(Tune.MINIGAMES.SECONDS), d.name]
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	_tray_box.add_child(hint)


## The level a dino is working on: the first with a cup open but not won
## (Beginner for a new dino).
func _working_level(d: DinoData) -> String:
	for lv in Tune.CUPS.LEVELS:
		for ev_id in lv.events:
			if Cups.cup_open(d, lv.id, ev_id) and Cups.won(d, lv.id, ev_id) < 5:
				return lv.id
	return Tune.CUPS.LEVELS[0].id


func _cup_box(d: DinoData, who: Dino, lv: Dictionary, ev_id: String) -> Control:
	var ev: Dictionary = Tune.CUPS.EVENTS[ev_id]
	var box := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	box.add_child(col)
	var open := Cups.cup_open(d, lv.id, ev_id)
	var won := Cups.won(d, lv.id, ev_id)
	var name := Label.new()
	name.text = "%s %s%s" % [ev.icon, ev.label, "  🏆" if won >= 5 else ""]
	name.add_theme_font_size_override("font_size", 17)
	col.add_child(name)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	col.add_child(pips)
	for t in 5:
		var b := Button.new()
		b.custom_minimum_size = Vector2(30, 30)
		b.add_theme_font_size_override("font_size", 14)
		b.focus_mode = Control.FOCUS_NONE
		var can := Cups.race_open(d, lv.id, ev_id, t)
		b.text = "✓" if t < won else ("🎁" if t == 4 else str(t + 1))
		b.disabled = not can
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.bg_color = Color("#ffd166") if t < won else (Color("#ffffff") if can else Color("#c9c9c9"))
		sb.border_color = Color("#2b2b2b")
		sb.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("disabled", sb)
		b.tooltip_text = "Race %d%s" % [t + 1, ("  · prize: " + Cups.prize_text(Cups.prize(lv.id, ev_id))) if t == 4 else ""]
		b.pressed.connect(func(): garden.start_race(who, lv.id, ev_id, t))
		pips.add_child(b)
	if not open:
		var why := Label.new()
		why.text = "🔒 " + Cups.why_locked(lv.id, ev_id)
		why.add_theme_font_size_override("font_size", 12)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size.x = 170
		col.add_child(why)
	return box


func _buy(id: String) -> void:
	var price: int = Tune.DECOR[id].price
	if Game.coins < price:
		_say("Not enough coins yet. 🪙")
		return
	Game.add_coins(-price)
	Sfx.play("pop")
	var keep := _tray_open == "decorate"
	close_tray()
	decorating = keep
	garden.start_placing({"id": id})


func _place_stored(e: Dictionary) -> void:
	Game.storage.erase(e)
	var keep := _tray_open == "decorate"
	close_tray()
	decorating = keep
	garden.start_placing(e)


## Something was just placed or put away: while decorating, the Decorate
## tray comes back (or shows what's changed).
func done_placing() -> void:
	if not decorating:
		return
	if _tray_open == "":
		toggle_tray("decorate")
	elif _tray_open == "decorate":
		_fill_tray("decorate")


func show_put_away(on: bool) -> void:
	_put_away.visible = on
	_put_away.mouse_filter = Control.MOUSE_FILTER_IGNORE   # (dragged onto, not tapped, while holding)
	_turn_box.visible = on and garden.held_item() != null and not garden._placing.is_empty()
	if not on:
		garden.item_turn = 0


## Something tapped in the garden is picked: 📦 (tap to put it away) and ⟲ ⟳.
func show_picked(on: bool) -> void:
	_put_away.visible = on
	_put_away.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_turn_box.visible = on


## The hint by the pointer (empty hides it).
func hover_hint(text: String, screen: Vector2) -> void:
	_hint.visible = text != ""
	if not _hint.visible:
		return
	_hint.text = text
	_hint.size = Vector2.ZERO
	var at := screen + Vector2(18, 20)
	var vp := get_viewport().get_visible_rect().size
	at.x = minf(at.x, vp.x - _hint.get_combined_minimum_size().x - 6)
	at.y = minf(at.y, vp.y - _hint.get_combined_minimum_size().y - 6)
	_hint.position = at


## Whether the pointer is over a button or panel (not the garden).
func pointer_over_ui(_screen: Vector2) -> bool:
	return get_viewport().gui_get_hovered_control() != null


func over_put_away(screen: Vector2) -> bool:
	return _put_away.visible and _put_away.get_global_rect().grow(10).has_point(screen)


func _cam_button(text: String, id: String, tip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(44, 44)
	b.add_theme_font_size_override("font_size", 20)
	b.focus_mode = Control.FOCUS_NONE
	Screen.multi_touch(b)
	if id == "home":
		b.pressed.connect(func():
			if garden.focus:
				garden.zoom_out()
			garden.home_view())
	else:
		b.button_down.connect(func(): garden.cam_keys[id] = true)
		b.button_up.connect(func(): garden.cam_keys.erase(id))
	return b


func _fruit_tile(fid: String, who: Dino) -> Control:
	var base := Game.base_fruit(fid)
	var huge := fid.begins_with("huge")
	var tile := Button.new()
	var side: float = Tune.FOOD_POCKET.SLOT
	tile.custom_minimum_size = Vector2(side, side)
	tile.icon = load("res://art/fruit/%s.png" % base)
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.tooltip_text = ("huge " if huge else "") + Tune.FRUITS[base].label
	for state in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#fbe7a0") if huge else Color("#fff7e6")
		if state == "hover":
			s.bg_color = s.bg_color.lightened(0.3)
		s.border_color = Color("#d8a520") if huge else Color("#e6d2ad")
		s.set_border_width_all(2)
		s.set_corner_radius_all(int(side * 0.3))
		s.set_content_margin_all(side * 0.1)
		tile.add_theme_stylebox_override(state, s)
	var badge := Label.new()   # how many, small in the corner
	badge.text = ("✨" if huge else "") + str(Game.basket[fid])
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override("font_outline_color", Color.WHITE)
	badge.add_theme_constant_override("outline_size", 5)
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	badge.offset_right = -3
	badge.offset_bottom = 1
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(badge)
	if who and base == who.data.favorite:
		var fav := Label.new()
		fav.text = "💖"
		fav.add_theme_font_size_override("font_size", 11)
		fav.position = Vector2(1, -2)
		fav.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(fav)
	# Tap: feed the chosen dino. Press and drag: carry it onto any dino.
	tile.gui_input.connect(_on_tile_input.bind(tile, fid))
	return tile


func _on_tile_input(e: InputEvent, tile: Button, fid: String) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			tile.set_meta("down", e.position)
		else:
			if tile.has_meta("down"):
				tile.remove_meta("down")
				if garden.chosen:
					garden.chosen.feed(fid)
	elif e is InputEventMouseMotion and tile.has_meta("down"):
		if e.position.distance_to(tile.get_meta("down")) > Tune.TOUCH.DRAG_PX:
			tile.remove_meta("down")
			garden.start_tray_drag(fid)


func _start_over(b: Button) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _start_over_armed < 3.0:
		Game.start_over()
	else:
		_start_over_armed = now
		b.text = "Tap again to start over"


# ---- Card ----

func show_card(d: Dino, side: int) -> void:
	close_tray()
	wallet.visible = false   # coins hide while the card is open
	card.show_for(d, side)


func hide_card() -> void:
	card.hide_card()
	wallet.visible = true


# ---- Messages, training note, petting hand ----

func _say(text: String) -> void:
	_status.text = text
	_status.modulate.a = 1.0
	_status_t = 6.0


func _update_coins() -> void:
	_coins.text = "🪙 %d" % Game.coins
	if _tray_open == "shop" or _tray_open == "decorate":
		_fill_tray(_tray_open)


func show_exp(d: DinoData, stat: String) -> void:
	_toast_items["%s:%s" % [d.id, stat]] = [d, stat, 4.0]
	_redraw_toast()


func _redraw_toast() -> void:
	for c in _toast_box.get_children():
		c.queue_free()
	for k in _toast_items:
		var item: Array = _toast_items[k]
		var d: DinoData = item[0]
		var stat: String = item[1]
		var l := Label.new()
		var boxes := "▮".repeat(d.exp[stat]) + "▯".repeat(Tune.LEVELING.SECTIONS - d.exp[stat])
		l.text = "%s · %s Lv %d  %s" % [d.name, stat.capitalize(), d.levels[stat], boxes]
		l.add_theme_font_size_override("font_size", 16)
		_toast_box.add_child(l)
	_toast.visible = not _toast_items.is_empty()


func pat_hand(screen: Vector2) -> void:
	var size := Vector2(84, 64)
	_hand.size = size
	_hand.position = screen - Vector2(size.x * 0.5, size.y * 0.9)
	_hand.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_hand, "position:y", _hand.position.y + 10, 0.1)
	tw.tween_property(_hand, "position:y", _hand.position.y, 0.12)
	tw.tween_property(_hand, "modulate:a", 0.0, 0.35).set_delay(0.25)


# ---- Fitting the screen ----

## Puts everything where it fits on this screen. Runs every frame, so
## turning a phone or resizing the window rearranges things at once. The
## same rules at every size: the card sits beside the dino when there's room
## (else along the bottom, above the menu), the menu buttons share the open
## width, the coins and camera buttons share the top (the camera buttons
## wrap onto more rows), and trays and messages fill the open space
## between; a tray taller than that scrolls.
func _layout() -> void:
	var sz := Screen.size()
	var S := Tune.SCREEN
	var m: float = S.MARGIN
	var gap := 6.0
	var menu_w := func(width: float) -> float:
		return clampf((width - 2.0 * m - 3.0 * gap) / 4.0, S.MENU_MIN_W, S.MENU_W)
	# The card, and the open part of the screen it leaves.
	var bw: float = menu_w.call(sz.x)
	var menu_top := sz.y - m * 0.5 - bw * 90.0 / 140.0
	card.fit(sz, menu_top)
	var open := Rect2(Vector2.ZERO, sz)
	if card.showing():
		var r := card.covered()
		if card.docked == "bottom":
			open.size.y = r.position.y
		elif card.side > 0:
			open.size.x = r.position.x
		else:
			open = Rect2(r.end.x, 0.0, sz.x - r.end.x, sz.y)
	# The menu buttons, sharing the open width along the bottom.
	if card.docked == "side" or not card.showing():
		bw = menu_w.call(open.size.x)
	var bh := bw * 90.0 / 140.0
	for b: Control in _menu.get_children():
		b.custom_minimum_size = Vector2(bw, bh)
		b.pivot_offset = Vector2(bw, bh) * 0.5
	_menu.size = Vector2.ZERO
	_menu.position = Vector2(open.position.x + (open.size.x - _menu.size.x) * 0.5, sz.y - m * 0.5 - bh)
	# The top row: coins and shop on the left, camera buttons on the right.
	wallet.position = Vector2(open.position.x + m, m)
	var narrow := sz.x < 700.0   # (phones held upright: just the icons)
	var shop_text := "🛒" if narrow else "🛒 Shop"
	if _shop_btn.text != shop_text:
		_shop_btn.text = shop_text
		_deco_btn.text = "🪴" if narrow else "🪴 Decorate"
	var left := open.position.x + m + (wallet.size.x + m if wallet.visible else 0.0)
	_cam_pad.position = Vector2(left, m)
	_cam_pad.size = Vector2(maxf(open.end.x - m - left, 50.0), 0.0)
	var top := maxf(_cam_pad.position.y + _cam_pad.get_combined_minimum_size().y, m + (wallet.size.y if wallet.visible else 0.0)) + m
	_bottom = _menu.position.y - m * 0.5
	if card.showing() and card.docked == "bottom":
		_bottom = card.covered().position.y - m * 0.5
	_open = Rect2(open.position.x, top, open.size.x, maxf(_bottom - top, 0.0))
	# The message line at the bottom of the open space, the training note above it.
	var status_h := _status.get_line_height() * 2.0 + 4.0   # (two lines)
	_status.size = Vector2(minf(S.STATUS_W, open.size.x - 2.0 * m), status_h)
	_status.position = Vector2(open.position.x + (open.size.x - _status.size.x) * 0.5, _bottom - status_h)
	_toast_bottom = _bottom - status_h - 4.0
	if _toast.visible:
		_toast.size = Vector2.ZERO
		_toast.position = Vector2(open.position.x + m, _toast_bottom - _toast.size.y)
	# 📦 and ⟲ ⟳ in the open space's bottom right corner, above the message line.
	var above := _bottom - status_h
	_put_away.position = Vector2(open.end.x - m - _put_away.size.x, above - _put_away.size.y)
	_turn_box.size = Vector2.ZERO
	_turn_box.position = Vector2(_put_away.position.x - 10.0 - _turn_box.size.x, above - _turn_box.size.y - 18.0)
	if _put_away.visible:
		_toast_bottom = minf(_toast_bottom, _put_away.position.y - 4.0)
	# The open tray: as wide as fits, as tall as its contents up to the room there is.
	if _tray.visible:
		var tw := minf(S.TRAY_W, open.size.x - 2.0 * m)
		var pad := _tray.get_theme_stylebox("panel").get_minimum_size().y
		var room := maxf(_bottom - top - pad, 60.0)
		var want := minf(_tray_box.get_combined_minimum_size().y, room)
		_tray_scroll.custom_minimum_size.y = want
		_tray.size = Vector2(tw, 0.0)
		_tray.position = Vector2(open.position.x + (open.size.x - tw) * 0.5, _bottom - _tray.size.y)
		# The message line and training note sit just above the open tray, not behind it.
		_status.position.y = _tray.position.y - status_h
		if garden.focus:   # (a dino zoomed in on is framed above the tray)
			_open.size.y = maxf(_status.position.y - _open.position.y, 80.0)
		_toast_bottom = _status.position.y - 4.0
		if _toast.visible:
			_toast.position.y = _toast_bottom - _toast.size.y


## The open part of the screen (not under the card, the top row or the
## menu): the camera frames a zoomed-in dino in its middle.
func open_space() -> Rect2:
	return _open if _open.size.x > 0.0 else Rect2(Vector2.ZERO, Screen.size())


func _process(delta: float) -> void:
	_layout()
	if _status_t > 0.0:
		_status_t -= delta
		if _status_t < 1.0:
			_status.modulate.a = maxf(0.0, _status_t)
	var changed := false
	for k in _toast_items.keys():
		_toast_items[k][2] -= delta
		if _toast_items[k][2] <= 0.0:
			_toast_items.erase(k)
			changed = true
	if changed:
		_redraw_toast()
