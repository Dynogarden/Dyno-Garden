class_name Hud
extends CanvasLayer
## Everything drawn over the garden: the black frame with your coins, the
## messages and the colored strip (scripts/hud_parts.gd), Shop and Decorate,
## the level bar, the round menu (scripts/wheel.gd) that opens without
## covering the garden, the trays, the dino card, the training note and the
## petting hand. The look (colors, pills, lettering) is in scripts/ui.gd.

const WHEELS := ["main", "dinos", "food", "gardens", "settings"]   # what the round menu shows; anything else is a tray

var garden: Node
var card: DinoCard
var frame: HudParts.Frame
var wheel: Wheel
var portraits: Portraits
var _root: Control
var _bar: HudParts.LevelBar
var _others_btn: Button               # …and under it, everyone else in this garden
var _wheel_btn: HudParts.WheelButton
var _left: HudParts.StripButton       # the strip's two buttons: what they do changes with what's open
var _right: HudParts.StripButton
var _chip: PanelContainer             # what the wheel is pointing at, in words
var _chip_title: Label
var _chip_note: Label
var _chip_bars := {}
var _chip_prev: Button
var _chip_next: Button
var _visiting := false                # the camera went to the dino being fed (and goes back after)
var _cam_open := false                # phones: the camera buttons are out
var _tray: PanelContainer
var _tray_scroll: ScrollContainer
var _tray_box: VBoxContainer
var _tray_open := ""
var _tray_from := ""                  # where the open tray came from (a wheel, or "card"): Back and Esc go there
var _gains := {}               # training notes, bottom left: "dinoId:stat" -> its HudParts.Gain
var _hand: TextureRect
var _hint: Label
var _start_over_armed := 0.0
var _turn_box: HBoxContainer
var _card_parked: Dino = null   # the dino whose bottom card stepped aside for an open tray or wheel
var _shop_set := ""                    # which garden's things the shop shows
var decorating := false               # 🪴 Decorate is on: its tray comes back after each thing placed or put away
var _shop_btn: Button
var _deco_btn: Button
var _help_btn: Button
var _put_away: PanelContainer
var _cam_pad: HFlowContainer
var _open := Rect2()                 # the open part of the screen (not under the card, the frame or the menu)
var _bottom := 0.0                   # where trays and messages sit on (above the strip, or the card)
var _toast_bottom := 0.0
var _shop_tab := "garden"            # the shop's tab: "garden" (decor), "eggs" (eggs and treats) or "wear" (accessories)


func setup(g: Node) -> void:
	garden = g
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Ui.theme()
	add_child(_root)
	portraits = Portraits.new()
	add_child(portraits)

	# Everything is put in place by _layout, every frame, from the room there is.
	# The shop and decorating, top left.
	_shop_btn = Ui.pill("Shop", Ui.LEMON)
	_shop_btn.pressed.connect(toggle_tray.bind("shop"))
	_root.add_child(_shop_btn)
	_deco_btn = Ui.pill("Decorate", Ui.MINT)
	_deco_btn.tooltip_text = "Place, move and put away decorations; buy new ones"
	_deco_btn.pressed.connect(toggle_tray.bind("decorate"))
	_root.add_child(_deco_btn)
	# ?: how to play, always there (it swells gently until it's been opened once).
	_help_btn = Ui.pill("?", Ui.PEACH)
	_help_btn.tooltip_text = "How to play"
	_help_btn.pressed.connect(toggle_tray.bind("help"))
	_root.add_child(_help_btn)
	# Your dino's level bar, top right (tap it for the card).
	_bar = HudParts.LevelBar.new()
	_bar.pressed.connect(func():
		if garden.chosen:
			close_all()
			garden.focus_dino(garden.chosen))

	_others_btn = Ui.pill("Other dinos", Ui.BLUE)
	_others_btn.tooltip_text = "Pick another dino (or ← →)"
	_others_btn.pressed.connect(open_wheel.bind("dinos"))
	_root.add_child(_others_btn)

	# "Put away": shown while you hold or place a tree or decoration.
	_put_away = PanelContainer.new()
	_put_away.size = Vector2(150, 84)
	_put_away.visible = false
	_put_away.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put_away.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.PINK, 28, 13, 5), 12, 6))
	var pa := VBoxContainer.new()
	pa.alignment = BoxContainer.ALIGNMENT_CENTER
	pa.add_theme_constant_override("separation", -2)
	pa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put_away.add_child(pa)
	var pic := Label.new()
	pic.text = "📦"
	pic.add_theme_font_size_override("font_size", 30)
	pa.add_child(pic)
	pa.add_child(Ui.words("Put away", 16))
	for l: Label in pa.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_put_away)
	_put_away.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and garden.picked_item:
			garden.put_away_picked())
	# ⟲ ⟳: hold to turn what's being placed (beside it).
	_turn_box = HBoxContainer.new()
	_turn_box.add_theme_constant_override("separation", 8)
	_turn_box.visible = false
	for b in [["⟲", 1], ["⟳", -1]]:
		var tb := Ui.dot(b[0], 60)
		tb.set_meta("quiet", true)
		tb.tooltip_text = "Hold to turn it (or Q / E, or the mouse wheel)"
		var dir: int = b[1]
		tb.button_down.connect(func(): garden.item_turn = -dir)
		tb.button_up.connect(func(): garden.item_turn = 0)
		Screen.multi_touch(tb)   # (a second finger can turn what the first is holding)
		_turn_box.add_child(tb)
	_root.add_child(_turn_box)
	Game.coins_changed.connect(_update_coins)

	# The tray (shop, decorations, games…), just above the strip. Taller than
	# the room there, it scrolls.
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
	Game.basket_changed.connect(func():
		if feeding():
			wheel.refresh(_wheel_items("food"))
		card.basket_changed())

	card = DinoCard.new()
	card.visible = false
	card.closed.connect(func(): garden.zoom_out())
	_root.add_child(card)

	# The round menu, and the words for what it's pointing at.
	wheel = Wheel.new()
	wheel.picked.connect(_on_wheel)
	wheel.pointed.connect(_describe)
	wheel.dragged_out.connect(func(id: String): garden.start_tray_drag(id))
	_build_chip()

	# The frame, with the strip's buttons and the menu button on it.
	frame = HudParts.Frame.new()
	_root.add_child(frame)
	_root.add_child(_bar)
	_root.add_child(wheel)
	# Camera buttons (the keys, mouse and fingers do the same): on the strip,
	# or on phones a row that the strip's Camera button brings out.
	_cam_pad = HFlowContainer.new()
	_cam_pad.add_theme_constant_override("h_separation", 5)
	_root.add_child(_cam_pad)
	for b in [["⟲", "left", "Turn left (Q)"], ["⟳", "right", "Turn right (E)"], ["▲", "up", "Look from higher (R)"],
			["▼", "down", "Look from lower (F)"], ["＋", "in", "Zoom in (mouse wheel, +)"], ["－", "out", "Zoom out (mouse wheel, -)"],
			["⌂", "home", "The whole garden (H)"]]:
		_cam_pad.add_child(_cam_button(b[0], b[1], b[2]))
	_left = HudParts.StripButton.new()
	_left.pressed.connect(func(): _strip_act(true))
	_root.add_child(_left)
	_right = HudParts.StripButton.new()
	_right.pressed.connect(func(): _strip_act(false))
	_root.add_child(_right)
	_wheel_btn = HudParts.WheelButton.new()
	_wheel_btn.tooltip_text = "Menu"
	_wheel_btn.button_down.connect(func():
		if not wheel.is_open():
			open_wheel("main")
			wheel.slide_from_button())
	_root.add_child(_wheel_btn)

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
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", Color.WHITE)
	_hint.add_theme_stylebox_override("normal", Ui.shell(13, 5))
	_hint.visible = false
	_root.add_child(_hint)


func theme_of() -> Theme:
	return _root.theme


# ---- Trays ----

func toggle_tray(id: String) -> void:
	if id in WHEELS:
		open_wheel(id)
		return
	if _tray_open == id:
		close_tray()
		return
	_tray_from = ""
	if wheel.is_open():
		_tray_from = wheel.level
		wheel.close()
		_leave_visit()
	_park_card()
	_tray_open = id
	decorating = id == "decorate"
	_lesson = -1
	_drop_scenery()
	if id == "shop" or id == "decorate":
		_shop_set = ""   # (opens on this garden's things)
	_fill_tray(id)
	_tray_scroll.scroll_vertical = 0
	_tray.visible = true


## Scenery can only be picked while decorating: it's let go when that's over.
func _drop_scenery() -> void:
	if garden.picked_item is Decor and garden._just_to_look_at(garden.picked_item):
		garden.unpick_item()


func close_tray() -> void:
	_found = {}
	_tray_open = ""
	decorating = false
	_drop_scenery()
	_tray.visible = false
	_unpark_card()


## Back out of whatever's open, one step at a time: Esc and the strip's
## Back button. True if there was something to back out of.
func back_out() -> bool:
	if wheel.is_open():
		wheel.back()
	elif _tray_open == "help" and _lesson >= 0:
		_open_lesson(-1)
		Sfx.play("close")
	elif _tray_open != "":
		var to := _tray_from
		var chosen: Dino = garden.chosen
		close_tray()
		if to in WHEELS:
			open_wheel(to)
		else:
			Sfx.play("close")
			if to == "card" and chosen and is_instance_valid(chosen):
				garden.focus_dino(chosen)
	elif garden.picked_item:
		garden.unpick_item()
	elif garden.focus:
		garden.zoom_out()
		Sfx.play("close")
	elif _cam_open:
		_cam_open = false
	else:
		return false
	return true


## Closes whatever's open (a tray or the wheel).
func close_all() -> void:
	if wheel.is_open():
		close_wheel()
	close_tray()


## Along the bottom the card and a tray (or the wheel) would sit on each
## other: the card steps aside while it's open, but the camera stays on the
## dino, and it comes back after.
func _park_card() -> void:
	if card.showing() and card.docked == "bottom":
		_card_parked = garden.focus
		hide_card()


func _unpark_card() -> void:
	var parked := _card_parked
	_card_parked = null
	if parked and is_instance_valid(parked) and garden.focus == parked and not card.showing():
		card.show_for(parked)


# ---- The round menu ----

## Opens the wheel (or turns it into another one). Nothing pauses: the
## garden goes on around it.
func open_wheel(id := "main") -> void:
	if _tray_open != "":
		close_tray()
	_cam_open = false
	_park_card()
	if id != "food":
		_leave_visit()
	var at := 0
	if id == "main" and wheel.is_open():   # (back from a smaller wheel: still on it)
		at = maxi(0, WHEELS.find(wheel.level) - 1)
	elif id == "dinos":
		at = maxi(0, garden.dinos.find(garden.chosen))
	elif id == "gardens":
		at = maxi(0, Tune.GARDEN_ORDER.find(Game.garden_id))
	if id == "food" and garden.chosen:   # the camera goes to whoever's being fed
		if not garden.focus:
			_visiting = true
		garden.focus_dino(garden.chosen, false)
	wheel.show_level(id, _wheel_items(id), at)


func close_wheel() -> void:
	wheel.close()
	_leave_visit()
	_unpark_card()


## Done feeding: if the camera only came over for that, it goes back.
func _leave_visit() -> void:
	if _visiting:
		_visiting = false
		if garden.focus and not card.showing():
			garden.zoom_out()


## The Food wheel is open (tapping a dino in the garden picks who to feed).
func feeding() -> bool:
	return wheel != null and wheel.is_open() and wheel.level == "food"


## Feed somebody else: the next dino, or one tapped in the garden.
func feed_who(d: Dino) -> void:
	if card.showing():
		card.show_for(d)
	elif _card_parked:
		_card_parked = d
	garden.focus_dino(d, false)
	Sfx.play("pop")
	wheel.refresh(_wheel_items("food"))


func _wheel_items(id: String) -> Array:
	var out := []
	var pic := func(n: String) -> Texture2D: return load("res://art/ui/wheel/%s.webp" % n)
	match id:
		"main":
			out = [
				{"id": "dinos", "label": "Dinos", "color": Ui.BLUE, "note": "Who shall we visit?"},
				{"id": "food", "label": "Food", "color": Ui.PINK, "pic": pic.call("food"), "note": "Feed someone something tasty."},
				{"id": "gardens", "label": "Gardens", "color": Ui.PURPLE, "pic": pic.call("gardens"), "note": "Hop over to another garden."},
				{"id": "settings", "label": "Settings", "color": Ui.PEACH, "pic": pic.call("settings"), "note": "Sound, saving and help."},
				{"id": "colosseum", "label": "Colosseum", "color": Ui.LEMON, "pic": pic.call("colosseum"), "note": "Bonk your way up four tiers."},
				{"id": "stadium", "label": "Stadium", "color": Ui.MINT, "pic": pic.call("stadium"), "note": "Run, swim, fly and shove for cups."}]
			if garden.dinos.is_empty():
				out[0]["icon"] = "🦕"
			else:   # (somebody else's face: yours is in the middle)
				var other: Array = garden.dinos.filter(func(d): return d != garden.chosen)
				out[0]["pic"] = portraits.of((other[0] if not other.is_empty() else garden.dinos[0]).data)
		"dinos":
			for d in garden.dinos:
				out.append({"id": d.data.id, "label": d.data.name, "color": Ui.pale(Color(d.data.color)), "pic": portraits.of(d.data)})
		"food":
			var ids := Game.basket.keys()
			var kind := func(f: String) -> int: return 3 if f.begins_with("dragon_") else 2 if f.begins_with("dye_") else 1 if f.begins_with("huge") else 0
			ids.sort_custom(func(a, b): return kind.call(a) < kind.call(b) if kind.call(a) != kind.call(b) else a < b)
			for f in ids:
				var base := Game.base_fruit(f)
				var m := {"id": f, "label": _fruit_word(f), "color": _fruit_color(base), "pic": load("res://art/fruit/%s.png" % base),
					"count": Game.basket[f], "note": _fruit_note(f)}
				if garden.chosen and base == garden.chosen.data.favorite:
					m["mark"] = "💖"
				elif f.begins_with("huge"):
					m["mark"] = "✨"
				out.append(m)
		"gardens":
			var cols := {"orchard": Ui.MINT, "beach": Ui.LEMON, "frost": Ui.BLUE, "hero": Ui.PEACH, "neon": Ui.PURPLE}
			for g in Tune.GARDEN_ORDER:
				var info: Dictionary = Tune.GARDENS[g]
				var n: int = Game.gardens[g].dinos.size()
				out.append({"id": g, "label": String(info.label).get_slice(" ", 0), "full": info.label, "color": cols.get(g, Ui.MINT), "picture": pic.call("garden_" + g),
					"note": "You're here!" if g == Game.garden_id else ("Nobody lives here yet." if n == 0 else "%d %s here." % [n, "dino lives" if n == 1 else "dinos live"])})
			if Game.storage_open():   # (hole.gd)
				out.append({"id": "box", "label": "Storage", "full": "Dino Storage", "color": Ui.PINK, "icon": "📦", "count": Game.box.size(), "note": "Dinos you've stored away."})
		"settings":
			out = [
				{"id": "music", "label": "Music", "color": Ui.PURPLE, "icon": "🎵", "off": not Game.music_on, "note": "It's on. Tap to switch it off." if Game.music_on else "It's off. Tap to switch it on."},
				{"id": "sound", "label": "Sound", "color": Ui.BLUE, "icon": "🔇" if Game.muted else "🔊", "off": Game.muted, "note": "It's off. Tap to switch it on." if Game.muted else "It's on. Tap to switch it off."},
				{"id": "saves", "label": "Save", "color": Ui.MINT, "icon": "💾", "note": "Keep a copy of your game, or bring one back."},
				{"id": "help", "label": "Help", "color": Ui.LEMON, "icon": "❔", "note": "How to play, with moving pictures."},
				{"id": "extras", "label": "Extras", "color": Ui.PINK, "icon": "🧪", "note": "Things for testing, and starting over."}]
	return out


func _fruit_word(f: String) -> String:
	if f.begins_with("dye_"):
		return f.trim_prefix("dye_").capitalize() + " dye"
	if f.begins_with("dragon_"):
		return {"dragon_pitaya": "Pitaya", "dragon_golden": "Golden", "dragon_moon": "Moon"}.get(f, "Dragon")
	var base := Game.base_fruit(f)
	return ("Huge " if f.begins_with("huge") else "") + ("Heart" if base == "heart" else base.capitalize())


func _fruit_color(base: String) -> Color:
	return {"apple": Ui.PINK, "peach": Ui.PEACH, "blueberry": Ui.BLUE, "raspberry": Ui.PURPLE, "heart": Ui.PINK, "dye_red": Ui.PINK, "dye_yellow": Ui.LEMON,
		"dye_blue": Ui.BLUE, "dye_white": Color("#f1edf5"), "dye_black": Color("#a8a1b3"), "dragon_pitaya": Ui.MINT, "dragon_golden": Ui.LEMON, "dragon_moon": Ui.PURPLE}.get(base, Ui.MINT)


func _fruit_note(f: String) -> String:
	var base := Game.base_fruit(f)
	var info: Dictionary = Tune.FRUITS[base]
	if garden.chosen and base == garden.chosen.data.favorite:
		return "%s's favorite! Extra Stamina." % garden.chosen.data.name
	if info.has("dye"):
		return "Nudges its color toward %s." % info.dye
	if info.has("dragon"):
		return "Grows a %s, bit by bit." % String(Tune.DRAGON.LOOKS[info.dragon].label).to_lower()
	if base == "heart":
		return "A burst of love."
	return "A huge one! Twice as filling." if f.begins_with("huge") else ("Crunchy and filling." if info.fullness >= 20 else "A light snack.")


## A slice was picked (or the middle: "back").
func _on_wheel(level: String, id: String) -> void:
	if id == "back":
		if level == "main":
			close_wheel()
		else:
			open_wheel("main")
		return
	match level:
		"main":
			if id in WHEELS:
				open_wheel(id)
			else:
				garden.open_plaza(id)
		"dinos":
			for d in garden.dinos:
				if d.data.id == id:
					_card_parked = null
					close_wheel()
					garden.focus_dino(d)
		"food":
			if garden.chosen and Game.basket.get(id, 0) > 0:
				garden.chosen.offer(id)
		"gardens":
			if id == "box":
				toggle_tray("box")
			elif id == Game.garden_id:
				close_wheel()
			elif garden.cocoon_busy():
				_say("Wait for the cocoon to open first. 💙")
				Sfx.play("no")
			else:
				Game.switch_garden(id)
		"settings":
			match id:
				"music":
					Game.music_on = not Game.music_on
					Music.refresh()
				"sound":
					Game.muted = not Game.muted
					Music.refresh()
				_:
					toggle_tray(id)
					return
			wheel.refresh(_wheel_items("settings"))


## The words above the wheel: what it's pointing at, big, and a line about
## it. For Food, how full whoever's being fed is; for Dinos, how they're doing.
func _build_chip() -> void:
	_chip = PanelContainer.new()
	_chip.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.INK, 26, 12, 0), 16, 8))
	_chip.visible = false
	_root.add_child(_chip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_chip.add_child(row)
	_chip_prev = _chip_step(-1)
	row.add_child(_chip_prev)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_chip_next = _chip_step(1)
	row.add_child(_chip_next)
	_chip_title = Ui.words("", 26, Color.WHITE)
	_chip_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_chip_title)
	_chip_note = Label.new()
	_chip_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chip_note.add_theme_color_override("font_color", Color("#efe9f5"))
	_chip_note.add_theme_font_size_override("font_size", 18)
	col.add_child(_chip_note)
	for need in DinoCard.NEED_INFO:
		var info: Array = DinoCard.NEED_INFO[need]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var w := Ui.words(info[0], 12, Color.WHITE)
		w.custom_minimum_size.x = 60
		line.add_child(w)
		var bar := HudParts.Bar.new(info[1], 14.0, "", true)
		line.add_child(bar)
		col.add_child(line)
		_chip_bars[need] = [line, bar]


func _chip_step(by: int) -> Button:
	var b := Ui.dot("❮" if by < 0 else "❯", 38)
	b.add_theme_stylebox_override("normal", Ui.box(Color("#3d3350"), 19, 19, 0))
	b.tooltip_text = "Feed somebody else"
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		var i: int = garden.dinos.find(garden.chosen)
		feed_who(garden.dinos[posmod(i + by, garden.dinos.size())]))
	return b


func _describe() -> void:
	var m := wheel.pointing_at()
	var c: Color = Ui.hot(m.color) if not m.is_empty() and m.id != "more" else Ui.hot(Ui.BLUE)
	frame.accent = c
	_chip_title.text = m.get("full", m.get("label", "Nothing here"))
	_chip_title.add_theme_color_override("font_color", c)
	_chip_note.text = m.get("note", "")
	var show := []
	match wheel.level:
		"food":
			show = ["fullness"]
			if m.is_empty():
				_chip_title.text = "Empty basket"
				_chip_note.text = "Tap a tree to bash it! 🌳"
		"dinos":
			show = DinoCard.NEED_INFO.keys()
			for d in garden.dinos:
				if d.data.id == m.get("id", ""):
					var sp: String = Tune.SPECIES.get(d.data.species, {}).get("label", d.data.species)
					_chip_note.text = ("Baby %s" % sp.to_lower() if d.data.baby else sp) + (", asleep 💤" if d.is_asleep() else "")
	_chip_note.visible = _chip_note.text != ""
	for need in _chip_bars:
		_chip_bars[need][0].visible = need in show
	_chip_prev.visible = wheel.level == "food" and garden.dinos.size() > 1
	_chip_next.visible = _chip_prev.visible


func _update_chip() -> void:
	_chip.visible = wheel.is_open()
	if not _chip.visible:
		return
	var who: Dino = garden.chosen
	if wheel.level == "dinos":
		for d in garden.dinos:
			if d.data.id == wheel.pointing_at().get("id", ""):
				who = d
	if who and is_instance_valid(who):
		for need in _chip_bars:
			_chip_bars[need][1].value = who.data.get(need) / Tune.NEED_MAX


# ---- The strip ----

## What the strip's two buttons do right now: [sign, word] each ("" hides one).
func _strip_words() -> Array:
	var none := ["", ""]
	if not garden._placing.is_empty():
		return [["x", "Cancel"], none]
	if wheel.is_open():
		var go: String = {"main": "Open", "dinos": "Visit", "food": "Feed", "gardens": "Go", "settings": "Pick"}[wheel.level]
		return [["back", "Close" if wheel.level == "main" else "Back"], none if wheel.pointing_at().is_empty() else ["go", go]]
	if _tray_open != "":
		return [["back", "Done" if _tray_open == "decorate" else "Close"], none]
	if card.showing():
		return [["back", "Garden"], ["go", "Next"] if garden.dinos.size() > 1 else none]
	if frame.tall:
		return [["cam", "Camera"], ["home", "Home"]]
	return [none, none]


func _strip_act(left: bool) -> void:
	match _strip_words()[0 if left else 1][0]:
		"x": garden.cancel_placing()
		"cam": _cam_open = not _cam_open
		"home":
			if garden.focus:
				garden.zoom_out()
			garden.home_view()
		"back": back_out()
		"go":
			if wheel.is_open():
				wheel.choose()
			else:
				garden.step_dino(1)


# ---- Filling the trays ----

func _clear_tray() -> void:
	for c in _tray_box.get_children():
		c.queue_free()


func _title(text: String) -> Label:
	return Ui.words(text, 21)


## A row of slanted tabs: [id, words, color] each.
func _tab_row(list: Array, now: String, picked: Callable, px := 14) -> HFlowContainer:
	var row := _flow(4)
	for t in list:
		var on: bool = t[0] == now
		var b := Ui.pill(t[1], Ui.hot(t[2]) if on else Color.WHITE, px)
		b.custom_minimum_size.y = px * 2.9
		b.pressed.connect(picked.bind(t[0]))
		row.add_child(b)
	return row


func _flow(gap := 8, middle := false) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", gap)
	f.add_theme_constant_override("v_separation", 8)
	if middle:
		f.alignment = FlowContainer.ALIGNMENT_CENTER
	return f


## A small heading with a line about it, and a row of tiles under them.
func _shelf(title: String, about := "") -> HFlowContainer:
	_tray_box.add_child(Ui.words(title, 16))
	if about != "":
		_tray_box.add_child(Ui.note(about))
	var f := _flow()
	_tray_box.add_child(f)
	return f


## 📦 Dino Storage: dinos stored away; bring one out into this garden.
func _fill_box() -> void:
	_tray_box.add_child(_title("Dino Storage"))
	var view := HolePeek.BoxView.new()   # the box itself, and who's in it
	view.custom_minimum_size = Vector2(0, 200)
	view.close_up = true
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.fill(Game.box)
	_tray_box.add_child(view)
	if Game.box.is_empty():
		_tray_box.add_child(Ui.note("Nobody's in here. Dinos you store (drop one down the hole, or use Home on its card) wait here, not getting hungry or older, until you bring them out.", 16))
		return
	_tray_box.add_child(Ui.note("Tap a dino to bring it out into this garden."))
	var row := _flow()
	_tray_box.add_child(row)
	for d in Game.box:
		var b := Ui.tile(portraits.of(d), d.name, {"tag": "Bring out", "color": Ui.pale(Color(d.color)), "w": 124.0})
		b.pressed.connect(func():
			if Game.take_out(d):
				garden.bring_out(d)
				_say("%s is back in the garden! 🦕" % d.name)
				_fill_tray("box")
			else:
				_say("This garden is full (%d dinos and eggs at most)." % Tune.GARDEN_MAX))
		row.add_child(b)


func _fill_tray(id: String) -> void:
	_clear_tray()
	match id:
		"box":
			_fill_box()
		"shop":
			_fill_shop()
		"decorate":
			_fill_decorate()
		"games":
			_fill_games(garden.chosen)
		"saves":
			_fill_saves()
		"extras":
			_fill_extras()
		"help":
			_fill_help()


## Things for testing, and starting over.
## Your game as a file: save it, load one, or go back to a backup.
var _found := {}              # a save that was opened (or picked from the backups), waiting for a yes

func _fill_saves() -> void:
	if not _found.is_empty():
		_ask_about_save()
		return
	_tray_box.add_child(_title("Your game"))
	Game.save_game()
	_tray_box.add_child(Ui.note("Saved! It saves by itself every few seconds. Your dinos live %s, though. Keep a file somewhere safe now and then, or take it to another device to carry on there." % (
		"in this browser, on this device" if OS.has_feature("web") else "on this computer")))
	var row := _flow(6)
	_tray_box.add_child(row)
	var save := Ui.pill("Save to a file", Ui.MINT, 15)
	save.custom_minimum_size.y = 50
	save.pressed.connect(func():
		Game.save_game()
		SaveBox.save(Game.save_text(), func(ok: bool):
			if ok:
				Sfx.play("pop")
				Game.say("Your game's saved to a file! 💾")))
	row.add_child(save)
	var open := Ui.pill("Load from a file", Ui.BLUE, 15)
	open.custom_minimum_size.y = 50
	open.pressed.connect(func():
		SaveBox.open(func(text: String):
			if text != "":
				_look_at_save(text)))
	row.add_child(open)
	var list: Array = Game.backups().slice(0, 10)
	if list.is_empty():
		return
	_tray_box.add_child(Ui.words("Backups", 16))
	_tray_box.add_child(Ui.note("Kept by themselves each time the game opens: the newest, and one from each day before. Tap one to see what's in it."))
	var old := _flow(6)
	_tray_box.add_child(old)
	for b in list:
		var p := Ui.pill(_ago(b.when), Color.WHITE, 13)
		p.custom_minimum_size.y = 44
		p.pressed.connect(func(): _look_at_save(FileAccess.get_file_as_string(b.path)))
		old.add_child(p)


func _look_at_save(text: String) -> void:
	var c := Game.check_save(text)
	if c.ok:
		_found = c
		Sfx.play("open")
	else:
		Sfx.play("no")
		Game.say(c.why)
	_fill_tray("saves")


## Who's in the save that was picked, and whether to play it.
func _ask_about_save() -> void:
	var c := _found
	_tray_box.add_child(_title("Play this game?"))
	var names: Array = c.names.slice(0, 8)
	var who := ", ".join(names) + (" and %d more" % (c.names.size() - 8) if c.names.size() > 8 else "")
	_tray_box.add_child(Ui.note("%s · %d coins · saved %s" % [who, c.coins, _ago(c.when) if c.when > 0.0 else "a while ago"], 17, Ui.INK))
	_tray_box.add_child(Ui.note("It takes the place of the game you're playing now, which is kept in the backups."))
	var row := _flow(6)
	_tray_box.add_child(row)
	var yes := Ui.pill("Play this one", Ui.MINT, 15)
	yes.custom_minimum_size.y = 50
	yes.pressed.connect(func():
		var text: String = c.text
		_found = {}
		if not Game.switch_to(text):
			Game.say("That save couldn't be opened. Nothing's changed."))
	row.add_child(Ui.confirm(yes))
	var no := Ui.pill("Keep mine", Ui.BLUE, 15)
	no.custom_minimum_size.y = 50
	no.pressed.connect(func():
		_found = {}
		_fill_tray("saves"))
	row.add_child(no)


func _ago(when: float) -> String:
	var s := maxf(0.0, Time.get_unix_time_from_system() - when)
	if s < 90.0:
		return "just now"
	for q in [[3600.0, 60.0, "minute"], [86400.0, 3600.0, "hour"], [INF, 86400.0, "day"]]:
		if s < q[0]:
			var n := int(s / q[1])
			return "%d %s%s ago" % [n, q[2], "" if n == 1 else "s"]
	return ""


func _fill_extras() -> void:
	_tray_box.add_child(_title("Extras"))
	var row := _flow(6)
	_tray_box.add_child(row)
	var add := func(text: String, color: Color, tapped: Callable) -> Button:
		var b := Ui.pill(text, color, 14)
		b.custom_minimum_size.y = 48
		b.pressed.connect(tapped)
		row.add_child(b)
		return b
	add.call("Hatch a baby blob", Ui.MINT, func():
		close_tray()
		garden.add_baby())
	add.call("Fast growing: %s" % ("on" if Game.fast_grow else "off"), Ui.LEMON if Game.fast_grow else Color.WHITE, func():
		Game.fast_grow = not Game.fast_grow
		_fill_tray("extras"))
	add.call("Passing on: %s" % ("on" if Game.passing_on else "off"), Ui.PURPLE if Game.passing_on else Color.WHITE, func():
		Game.passing_on = not Game.passing_on
		_fill_tray("extras"))
	add.call("+500 coins", Ui.PEACH, func(): Game.add_coins(500))
	var over: Button = add.call("Start over…", Ui.PINK, func(): pass)
	over.pressed.connect(_start_over.bind(over))
	_tray_box.add_child(Ui.note("Fast growing: babies grow up in 3 minutes instead of an hour. Passing on: when it's off, every dino is born again at the end of its long life. When it's on, only the ones with a strong bond and a good friend come back. Starting over wipes this save (it's kept in the backups)."))


## How to play (how_to.gd): a tile for each lesson, and the lesson that's open.
var _lesson := -1

func _fill_help() -> void:
	if not Game.unlocks.has("how_to"):   # (the ? has been noticed)
		Game.unlocks.append("how_to")
		_help_btn.scale = Vector2.ONE
	if _lesson >= 0:
		_fill_lesson()
		return
	_tray_box.add_child(_title("How to play"))
	_tray_box.add_child(Ui.note("Tap one to see how it's done."))
	var row := _flow(8, true)
	_tray_box.add_child(row)
	for i in HowTo.LESSONS.size():
		var q: Array = HowTo.LESSONS[i]
		var b := Ui.tile(HowTo.still(i), q[1], {"color": q[2], "w": 132.0})
		b.pressed.connect(_open_lesson.bind(i))
		row.add_child(b)


func _open_lesson(i: int) -> void:
	_lesson = i
	_fill_tray("help")
	_tray_scroll.scroll_vertical = 0


func _fill_lesson() -> void:
	var q: Array = HowTo.LESSONS[_lesson]
	var n := HowTo.LESSONS.size()
	var top := HBoxContainer.new()
	_tray_box.add_child(top)
	var name := _title(q[1])
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(Ui.words("%d of %d" % [_lesson + 1, n], 14, Ui.SOFT))
	# Side by side where it's wide and short (a phone held sideways, a computer).
	var room := minf(Tune.SCREEN.TRAY_SIDE_W, Screen.size().x * 0.5) if garden.focus else minf(Tune.SCREEN.TRAY_W, Screen.size().x) - 60.0
	var beside := room > 580.0
	var body: BoxContainer = HBoxContainer.new() if beside else VBoxContainer.new()
	body.add_theme_constant_override("separation", 14 if beside else 10)
	_tray_box.add_child(body)
	var clip := HowTo.Clip.new(_lesson)
	var w := clampf(minf(room * 0.56, (Screen.size().y - 230.0) * 1.6), 230.0, 440.0) if beside else minf(room - 12.0, 440.0)
	clip.custom_minimum_size = Vector2(w, w * HowTo.PIC.y / HowTo.PIC.x)
	clip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	clip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(clip)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 9)
	body.add_child(col)
	var says := HowTo.words(q)
	for i in says.size():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		col.add_child(line)
		var dot := Ui.words(str(i + 1), 15)
		dot.custom_minimum_size = Vector2(34, 34)
		dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("normal", Ui.box(Ui.hot(q[2]), 17, 17, 3))
		line.add_child(dot)
		var l := Ui.note(says[i], 18, Ui.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(l)
	var row := _flow(6, true)
	_tray_box.add_child(row)
	for m in [["All lessons", Color.WHITE, -1], ["Next", Ui.MINT, _lesson + 1]]:
		if m[2] >= n:
			continue
		var b := Ui.pill(m[0], m[1], 16)
		b.custom_minimum_size = Vector2(130, 48)
		b.pressed.connect(_open_lesson.bind(m[2]))
		row.add_child(b)
		if m[2] > 0:
			Ui.confirm(b)


# ---- The garden shop ----

const GARDEN_COLORS := {"orchard": Ui.MINT, "beach": Ui.LEMON, "frost": Ui.BLUE, "hero": Ui.PEACH, "neon": Ui.PURPLE}

func _fill_shop() -> void:
	var tabs := _tab_row([["garden", "Garden", Ui.MINT], ["eggs", "Eggs & treats", Ui.LEMON], ["wear", "Accessories", Ui.PINK]], _shop_tab, func(t: String):
		_shop_tab = t
		_fill_tray("shop")
		_tray_scroll.scroll_vertical = 0, 15)
	_tray_box.add_child(tabs)
	if _shop_tab == "eggs":
		_fill_egg_shop()
	elif _shop_tab == "wear":
		_fill_wear_shop()
	else:
		_fill_catalog()
		_fill_things()
		_tray_box.add_child(Ui.note("Decorate (top left) keeps all this open while you arrange the garden."))


# ---- Decorating ----

## The Decorate tray: everything you've put away (tap to place one) and
## every decoration there is, each garden's set a tap away: ones you have are
## placed from your things, ones you don't show their price and are bought
## right here. Decorating stays on: after you place something or put it away
## the tray comes back, until Done.
func _fill_decorate() -> void:
	_tray_box.add_child(_title("Decorate"))
	_tray_box.add_child(Ui.note("Tap anything in the garden to turn it or put it away. Hold it to pick it up and move it."))
	_fill_things()
	_fill_catalog()


## What's put away, by kind: id -> its entries (oldest first).
func _stored_by_id() -> Dictionary:
	var out := {}
	for e in Game.storage:
		if Tune.DECOR.has(e.id):
			if not out.has(e.id):
				out[e.id] = []
			out[e.id].append(e)
	return out


## Your things: one tile per kind you've put away, tap to place one.
func _fill_things() -> void:
	var mine := _stored_by_id()
	if mine.is_empty():
		return
	var row := _shelf("Your things")
	for id in mine:
		var b := Ui.tile(Ui.thing_pic(id, Game.garden_id), Tune.DECOR[id].label, {"tag": "Place", "count": "×%d" % mine[id].size(), "color": Ui.PINK, "w": 100.0})
		b.pressed.connect(_place_stored.bind(mine[id][0]))
		row.add_child(b)


## Each garden's set of decorations (this garden's at first, the others a
## tap away) and the everyday ones: a tile for each, placed from your things
## if you have one (×N), else bought with a tap.
func _fill_catalog() -> void:
	if _shop_set == "" or not Tune.GARDENS.has(_shop_set):
		_shop_set = Game.garden_id
	var here := _tray_open
	var sets := []
	for gid in Tune.GARDEN_ORDER:
		sets.append([gid, String(Tune.GARDENS[gid].label).get_slice(" ", 0), GARDEN_COLORS.get(gid, Ui.MINT)])
	_tray_box.add_child(_tab_row(sets, _shop_set, func(g: String):
		_shop_set = g
		_fill_tray(here), 13))
	if here == "shop":
		_fill_track(_shop_set)
	var mine := _stored_by_id()
	var shelves := [["For %s%s" % ["the " if Tune.GARDENS[_shop_set].get("the", false) else "", Tune.GARDENS[_shop_set].label], func(info): return info.get("garden", "") == _shop_set, GARDEN_COLORS.get(_shop_set, Ui.MINT)],
		["For anywhere", func(info): return not info.has("garden"), Ui.MINT]]
	for q in shelves:
		var ids := Tune.DECOR.keys().filter(func(id): return q[1].call(Tune.DECOR[id]))
		if ids.is_empty():
			continue
		var row := _shelf(q[0])
		for id in ids:
			var info: Dictionary = Tune.DECOR[id]
			var have: Array = mine.get(id, [])
			var opts := {"tip": info.about, "color": q[2], "w": 100.0}
			if have.is_empty():
				opts["price"] = int(info.price)
				opts["off"] = Game.coins < int(info.price)
			else:
				opts["tag"] = "Place"
				opts["count"] = "×%d" % have.size()
			var b := Ui.tile(Ui.thing_pic(id, Game.garden_id), info.label, opts)
			b.pressed.connect(_buy.bind(id) if have.is_empty() else _place_stored.bind(have[0]))
			row.add_child(b)


## A garden's race track: the big thing to save up for.
func _fill_track(gid: String) -> void:
	if not Tune.PRACTICE.PRICE.has(gid) or Game.has_track(gid):
		return
	var price: int = Tune.PRACTICE.PRICE[gid]
	var g: Dictionary = Tune.GARDENS[gid]
	var color: Color = GARDEN_COLORS.get(gid, Ui.MINT)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 138)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Ui.box({"normal": Ui.PAPER, "hover": color.lightened(0.6), "pressed": color}[st], 26, 11, 4))
	Ui.springy(b)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var frame_pic := PanelContainer.new()
	frame_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_pic.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame_pic.add_theme_stylebox_override("panel", Ui.box(color, 18, 7, 0))
	frame_pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(frame_pic)
	var pic := TextureRect.new()
	pic.texture = load("res://art/ui/things/race_track_%s.webp" % gid)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_pic.add_child(pic)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.25
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var name := Ui.words("%s race track" % String(g.label).get_slice(" ", 0), 16)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(name)
	col.add_child(Ui.note("Laps, rings, a pool and a sparring mat on the front lawn. Dinos train on it by themselves, too.", 14))
	var tag := Ui.price_tag(price, "", Game.coins < price)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(tag)
	for c in col.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(func():
		if not _can_pay(price):
			return
		if gid == Game.garden_id and garden.cocoon_busy():
			_say("Wait for the cocoon to open first. 💙")
			Sfx.play("no")
			return
		Game.add_coins(-price)
		Sfx.play("coin")
		if gid != Game.garden_id:
			_say("%s has a race track now! 🏁 Go and see it (menu: Gardens)." % g.label)
		Game.buy_track(gid)
		if gid != Game.garden_id:
			_fill_tray("shop"))
	_tray_box.add_child(b)


## Accessories: a rotating stock (Game.shop_gear) of a few kinds, each in
## one color, swapped for a new pick at every restock (with the eggs), so
## it's worth popping back to see what's in. Bought ones are worn from the
## dino card's Wear page.
func _fill_wear_shop() -> void:
	var stock := Game.shop_gear()
	if stock.is_empty():
		_tray_box.add_child(Ui.note("You own every accessory in every color. Wow! 🧣", 17))
		return
	var row := _shelf("New in %s" % _restock_in(), "Each one only comes in the color shown. Put them on from a dino's card (Wear).")
	for e in stock:
		var it: String = e.it
		var kind := Gear.kind_of(it)
		if not Tune.ACCESSORIES.has(kind):
			continue
		var info: Dictionary = Tune.ACCESSORIES[kind]
		var price := int(info.price)
		var sold: bool = e.sold or Game.wardrobe.has(it)
		var name := "%s %s" % [Gear.color_label(it), info.label]
		var opts := {"tip": info.about, "color": Ui.pale(Gear.color_of(it).lightened(0.2)), "w": 124.0}
		if sold:
			opts["tag"] = "Yours!"
		else:
			opts["price"] = price
			opts["off"] = Game.coins < price
		var b := Ui.tile(portraits.gear(it), name, opts)
		b.pressed.connect(_buy_accessory.bind(e))
		row.add_child(b)


func _restock_in() -> String:
	var left := maxi(0, int(float(Game.shop.restock_at) - Time.get_unix_time_from_system()))
	return "%d:%02d" % [left / 60, left % 60]


func _buy_accessory(e: Dictionary) -> void:
	var it: String = e.it
	var price := int(Tune.ACCESSORIES[Gear.kind_of(it)].price)
	if e.sold or Game.wardrobe.has(it):
		return
	if not _can_pay(price):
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
		_say("You bought the %s! Put it on from a dino's card (Wear)." % Gear.label(it))
	Game.save_game()
	_fill_tray("shop")


## Enough coins? If not, it says so.
func _can_pay(price: int) -> bool:
	if Game.coins >= price:
		return true
	_say("That's %d more coins than you have. 🪙" % (price - Game.coins))
	Sfx.play("no")
	return false


func _fill_egg_shop() -> void:
	var stock := Game.shop_eggs()   # (first: it restocks if it's time)
	var eggs := _shelf("Eggs · new in %s" % _restock_in(), "They go in the garden. Tap one to rock it and it hatches sooner." if Game.garden_has_room() else "The garden is full (6 dinos and eggs).")
	for e in stock:
		var price := Eggs.price(e)
		var f: Dictionary = Tune.EGGS.FINISHES[e.finish]
		var name := Eggs.color_name(e)
		if e.tummy != "":
			name += " two-tone"
		if f.label != "":
			name = "%s %s" % [f.label, name]
		var opts := {"tip": Eggs.describe(e).capitalize(), "color": Ui.pale(Color(e.color)).lightened(0.3), "w": 124.0}
		if e.sold:
			opts["tag"] = "Sold"
		else:
			opts["price"] = price
			opts["off"] = Game.coins < price
		var b := Ui.tile(_egg_icon(e), name, opts)
		b.pressed.connect(_buy_egg.bind(e))
		eggs.add_child(b)
	var treats := _shelf("Treats", "Heart fruit is pure love. Dragonfruit grows a dino into a dragon, a little with each one.")
	treats.add_child(_fruit_tile("heart", Tune.SHOP.HEART_PRICE, 1, Ui.PINK, "Lots of Affection and a burst of hearts, and maybe an egg."))
	for look in Tune.DRAGON.LOOKS:
		treats.add_child(_fruit_tile("dragon_" + look, Tune.DRAGON.PRICE, 1, {"pitaya": Ui.MINT, "golden": Ui.LEMON, "moon": Ui.PURPLE}.get(look, Ui.MINT),
			"Grows a dino into a %s, a little with each one" % Tune.DRAGON.LOOKS[look].label))
	var dyes := _shelf("Dye fruit", "Each nudges a dino's color. Contains artificial colors. Enjoy in moderation.")
	for dye in Tune.DYE.ORDER:
		dyes.add_child(_fruit_tile("dye_" + dye, Tune.DYE.BUNDLE_PRICE, Tune.DYE.BUNDLE, _fruit_color("dye_" + dye), "Each nudges a dino's color a little toward %s" % dye))


## A tile that sells fruit (`n` at a time).
func _fruit_tile(fid: String, price: int, n: int, color: Color, tip: String) -> Button:
	var opts := {"price": price, "off": Game.coins < price, "color": color, "tip": tip, "w": 100.0}
	if n > 1:
		opts["count"] = "×%d" % n
	var b := Ui.tile(load("res://art/fruit/%s.png" % fid), _fruit_word(fid), opts)
	b.pressed.connect(func():
		if not _can_pay(price):
			return
		Game.add_fruit(fid, n)
		Sfx.play("coin")
		_say("%s in the basket. 🧺" % ("%d %s are" % [n, Tune.FRUITS[fid].plural] if n > 1 else "A %s is" % Tune.FRUITS[fid].label))
		Game.add_coins(-price))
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
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(body)
	t.custom_minimum_size = Vector2(72, 72)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if e.finish != "plain":
		var l := Label.new()
		l.text = Tune.EGGS.FINISHES[e.finish].icon
		l.position = Vector2(52, -4)
		l.add_theme_font_size_override("font_size", 22)
		t.add_child(l)
	return t


func _buy_egg(e: Dictionary) -> void:
	var price := Eggs.price(e)
	if e.sold or not _can_pay(price):
		return
	if not Game.garden_has_room():
		_say("The garden is full (6 dinos and eggs). 🏡")
		Sfx.play("no")
		return
	var egg := e.duplicate()
	egg.erase("sold")
	e.sold = true
	Game.add_coins(-price)
	Game.add_egg(egg)
	Sfx.play("coin")
	_say("You bought %s! It's in the garden: tap it to rock it. 🥚" % Eggs.describe(e))
	_fill_tray("shop")


## Garden minigames (scripts/minigame.gd): a ticket per game with today's
## best and the best ever.
func _fill_games(who: Dino) -> void:
	if not who:
		_tray_box.add_child(_title("Pick a dino first"))
		return
	var d := who.data
	_tray_box.add_child(_title("Games with %s" % d.name))
	var row := _flow()
	_tray_box.add_child(row)
	var today := Time.get_date_string_from_system()
	for id in Tune.MINIGAMES.ORDER:
		var g: Dictionary = Tune.MINIGAMES.GAMES[id]
		var rec: Dictionary = Game.minigames.get(id, {})
		var color: Color = Ui.STAT_COLORS[g.stat]
		var box := PanelContainer.new()
		box.tooltip_text = g.about
		box.custom_minimum_size.x = 208
		box.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.PAPER, 24, 11, 4), 9, 9))
		row.add_child(box)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 9)
		box.add_child(line)
		var pic := PanelContainer.new()
		pic.custom_minimum_size = Vector2(62, 62)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.add_theme_stylebox_override("panel", Ui.box(color, 18, 8, 0))
		line.add_child(pic)
		var icon := Label.new()
		icon.text = g.icon
		icon.add_theme_font_size_override("font_size", 36)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pic.add_child(icon)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(col)
		col.add_child(Ui.words(g.label, 13))
		var t := int(rec.get("today", 0)) if rec.get("day", "") == today else 0
		col.add_child(Ui.note("%s · best %d\nToday %d" % [String(g.stat).capitalize(), int(rec.get("best", 0)), t], 14))
		var go := Ui.pill("Play", color, 14)
		go.custom_minimum_size.y = 40
		go.pressed.connect(func(): Minigame.begin(garden, who, id))
		col.add_child(go)
	if garden.practice:   # the course on the front lawn
		var lap: Dictionary = Game.minigames.get("lap", {})
		_tray_box.add_child(Ui.words("Race track", 16))
		_tray_box.add_child(Ui.note("On the front lawn. Tap a part of it, or drop a dino on it, any time.%s" % (" Best lap: %.1f s, by %s." % [float(lap.best), lap.get("who", "someone")] if lap.has("best") else "")))
		var parts := _flow(4)
		_tray_box.add_child(parts)
		for q in [["lap", "Run a lap", Ui.MINT], ["spar", "Spar", Ui.LEMON], ["swim", "Pool", Ui.BLUE], ["fly", "Rings", Ui.PURPLE], ["power", "Bag", Ui.PINK]]:
			var b := Ui.pill(q[1], q[2], 14)
			b.custom_minimum_size.y = 44
			b.pressed.connect(func():
				close_tray()
				garden.focus_dino(who, false)
				garden.practice.use(who, q[0], true))
			parts.add_child(b)
	elif Tune.PRACTICE.PRICE.has(Game.garden_id):
		_tray_box.add_child(Ui.words("Race track", 16))
		_tray_box.add_child(Ui.note("This garden doesn't have one yet: laps, rings, a pool, a bag to bonk and a mat to spar on. It's in the Shop, for %d coins." % Tune.PRACTICE.PRICE[Game.garden_id]))
	_tray_box.add_child(Ui.note("%d seconds each. %s Hold Boost to go faster, but don't run out of stamina! Quick grabs in a row make a combo. Points give exp and coins, and beating today's best pays a bonus." % [
		int(Tune.MINIGAMES.SECONDS), "Hold a finger where %s should go." % d.name if Screen.touch else "Steer %s with WASD, or point with the mouse." % d.name]))


func _buy(id: String) -> void:
	var price: int = Tune.DECOR[id].price
	if not _can_pay(price):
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


## Whether a spot is on the card, a tray, the wheel or its words: scrolling
## there scrolls that (or nothing), never the garden's view behind it.
func over_panel(screen: Vector2) -> bool:
	if card.showing() and card.covered().has_point(screen):
		return true
	for c: Control in [_tray, _chip, _left, _right, _wheel_btn, _cam_pad]:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(screen):
			return true
	return wheel.is_open() and wheel._has_point(screen - wheel.position)


func over_put_away(screen: Vector2) -> bool:
	return _put_away.visible and _put_away.get_global_rect().grow(10).has_point(screen)


func _cam_button(text: String, id: String, tip: String) -> Button:
	var b := Ui.dot(text)
	b.tooltip_text = tip
	Screen.multi_touch(b)
	if id == "home":
		b.pressed.connect(func():
			if garden.focus:
				garden.zoom_out()
			garden.home_view())
	else:
		b.set_meta("quiet", true)   # (it's held)
		b.button_down.connect(func(): garden.cam_keys[id] = true)
		b.button_up.connect(func(): garden.cam_keys.erase(id))
	return b


func _start_over(b: Button) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _start_over_armed < 3.0:
		Game.start_over()
	else:
		_start_over_armed = now
		b.text = "Tap again to start over"


# ---- Card ----

func show_card(d: Dino) -> void:
	close_all()
	card.show_for(d)


func hide_card() -> void:
	card.hide_card()


# ---- Messages, training note, petting hand ----

func _say(text: String) -> void:
	frame.say(text)


func _update_coins() -> void:
	if _tray_open == "shop" or _tray_open == "decorate":
		_fill_tray(_tray_open)


## A dino trained: a note slides in at the bottom left (or the one that's
## there fills up some more).
func show_exp(d: DinoData, stat: String, leveled := false) -> void:
	_bar.trained(d, stat)
	var k := "%s:%s" % [d.id, stat]
	if _gains.has(k):
		_gains[k].again()
		return
	while _gains.size() >= 3:   # (the oldest makes room)
		var old: String = _gains.keys()[0]
		_gains[old].queue_free()
		_gains.erase(old)
	var g := HudParts.Gain.new(d, stat)
	g.face = portraits.of(d)
	if leveled:
		g.level_up()
	_root.add_child(g)
	_root.move_child(g, frame.get_index())
	_gains[k] = g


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
## same rules at every size: the frame goes round the edge; the card docks on
## the left when there's room beside it (else along the bottom); the wheel
## opens in the bottom right corner (on phones, along the bottom), and the
## rest of the garden stays open: `open_space` is what's left, and the
## camera frames a zoomed-in dino in the middle of it.
func _layout() -> void:
	var sz := Screen.size()
	var m := 9.0
	frame.fit(sz)
	var u := frame.u
	var tall := frame.tall
	var area := frame.inside()
	var strip := frame.strip_top()
	var busy := _tray_open != "" or wheel.is_open()
	card.fit(area.grow(-6.0))
	var carded := card.showing()
	var open := area
	if carded:
		var r := card.covered()
		if card.docked == "bottom":
			open.size.y = r.position.y - open.position.y
		else:
			open = Rect2(r.end.x, area.position.y, area.end.x - r.end.x, area.size.y)

	# Shop and Decorate, and the level bar (they step aside where they'd be in the way).
	var ph := (46.0 if tall else 56.0) * u
	var x := area.position.x + (8.0 if tall else 18.0) * u
	for q in [[_shop_btn, 112.0 if tall else 160.0, 0], [_deco_btn, 146.0 if tall else 204.0, 1], [_help_btn, 62.0 if tall else 74.0, 2]]:
		var b: Button = q[0]
		b.visible = not carded and garden._placing.is_empty() and not busy
		b.add_theme_font_size_override("font_size", int((14.0 if tall else 18.0) * u))
		b.size = Vector2(q[1] * u, ph)
		b.position = Vector2(x, area.position.y + (20.0 if tall else 18.0) * u + q[2] * (ph + 6.0 * u))
	_help_btn.add_theme_font_size_override("font_size", int((20.0 if tall else 25.0) * u))
	if not Game.unlocks.has("how_to"):
		_help_btn.pivot_offset = _help_btn.size * 0.5
		_help_btn.scale = Vector2.ONE * (1.0 + 0.07 * maxf(0.0, sin(Time.get_ticks_msec() * 0.004)))
	_bar.visible = garden.chosen != null and is_instance_valid(garden.chosen) and not carded and not busy
	if _bar.visible:
		_bar.show_dino(garden.chosen.data, portraits.of(garden.chosen.data))
		_bar.fit((33.0 if tall else 48.0) * u, (158.0 if tall else 290.0) * u)
		_bar.position = Vector2(sz.x - _bar.size.x - (12.0 if tall else 20.0) * u, (area.position.y + frame.tongue() + 8.0 * u) if tall else 14.0 * u)
	_others_btn.visible = _bar.visible and garden.dinos.size() > 1 and garden._placing.is_empty()
	if _others_btn.visible:
		var oh := (38.0 if tall else 44.0) * u
		_others_btn.add_theme_font_size_override("font_size", int((12.0 if tall else 14.0) * u))
		_others_btn.size = Vector2((132.0 if tall else 168.0) * u, oh)
		_others_btn.position = Vector2(sz.x - _others_btn.size.x - (18.0 if tall else 30.0) * u, _bar.position.y + _bar.size.y + (2.0 if tall else 8.0) * u)
	frame.say_right = 0.0 if tall or not _bar.visible else _bar.position.x - 14.0

	# The strip's buttons and the menu button.
	var words := _strip_words()
	var mid := frame.strip_mid()
	var bz := ((80.0 if carded else 112.0) if tall else 128.0) * u   # (smaller under a card, to stay on the strip)
	_wheel_btn.visible = not busy and garden._placing.is_empty()
	_wheel_btn.size = Vector2(bz, bz)
	_wheel_btn.position = Vector2((sz.x - bz) * 0.5 if tall else sz.x - bz - 38.0 * u, (mid - bz * 0.5 if tall and carded else sz.y - bz - (22.0 if tall else 26.0) * u))
	for q in [[_left, words[0]], [_right, words[1]]]:
		q[0].visible = q[1][0] != ""
		if q[0].visible:
			q[0].set_to(q[1][0], q[1][1], u)
	if tall:
		_left.position = Vector2(24.0 * u, mid - _left.size.y * 0.5)
		_right.position = Vector2(sz.x - 24.0 * u - _right.size.x, mid - _right.size.y * 0.5)
	else:
		var end := sz.x - 44.0 * u - (bz + 14.0 * u if _wheel_btn.visible else 0.0)
		_right.position = Vector2(end - _right.size.x, mid - _right.size.y * 0.5)
		if _right.visible:
			end = _right.position.x - 16.0 * u
		_left.position = Vector2(end - _left.size.x, mid - _left.size.y * 0.5)
	# The camera buttons.
	_cam_pad.visible = not tall or (_cam_open and not busy and not carded)
	if _cam_pad.visible:
		_cam_pad.size = Vector2(minf(_cam_pad.get_child_count() * 43.0, area.size.x - 2.0 * m), 0.0)
		_cam_pad.position = Vector2((sz.x - _cam_pad.size.x) * 0.5, _wheel_btn.position.y - 46.0) if tall else Vector2(44.0 * u, mid - 19.0)
	_bottom = strip - m
	if tall and _wheel_btn.visible:
		_bottom = _wheel_btn.position.y - 4.0 - (46.0 if _cam_pad.visible else 0.0)
	if carded and card.docked == "bottom":
		_bottom = card.covered().position.y - m
	var top := open.position.y
	open.size.y = minf(open.end.y, _bottom) - top

	# The wheel, and its words: above it, or beside it where the screen's too short.
	if wheel.visible:
		var reach := Wheel.REACH / Wheel.R_OUT
		wheel.from = _wheel_btn.position + _wheel_btn.size * 0.5
		if tall:
			wheel.radius = minf((area.size.x - 10.0) * 0.5 / reach, sz.y * 0.195)
			wheel.spot = Vector2(sz.x * 0.5, strip + 40.0 * u - wheel.radius * reach)
		else:
			wheel.radius = minf(205.0, (strip - area.position.y - 16.0) * 0.5 / reach)
			wheel.spot = Vector2(area.end.x - 8.0 - wheel.radius * reach, strip - 4.0 - wheel.radius * reach)
	if wheel.is_open():
		var half := wheel.radius * Wheel.REACH / Wheel.R_OUT
		var ring := Rect2(wheel.spot - Vector2(half, half), Vector2(half, half) * 2.0)
		if tall or ring.position.y - area.position.y >= 100.0:
			_chip.size = Vector2(minf(ring.size.x - 20.0, 400.0), 0.0)
			_chip.position = Vector2(ring.get_center().x - _chip.size.x * 0.5, ring.position.y - _chip.size.y - 6.0)
		else:
			_chip.size = Vector2(250.0, 0.0)
			_chip.position = Vector2(ring.position.x - 256.0, strip - _chip.size.y - 10.0)
		if tall:
			open.size.y = _chip.position.y - 6.0 - open.position.y
		else:
			open.size.x = minf(ring.position.x, _chip.position.x) - open.position.x
	_open = open

	# 📦 and ⟲ ⟳ in the open space's bottom right corner.
	var br := Vector2(open.end.x - m, _bottom)
	if not tall and _wheel_btn.visible:
		br.x = minf(br.x, _wheel_btn.position.x - 12.0)
	_put_away.position = br - _put_away.size
	_turn_box.size = Vector2.ZERO
	_turn_box.position = Vector2(_put_away.position.x - 10.0 - _turn_box.size.x, br.y - _turn_box.size.y - 18.0)
	_toast_bottom = _bottom
	if _put_away.visible and tall:
		_toast_bottom = _put_away.position.y - 4.0
	# The open tray: as wide as fits, as tall as its contents up to the room there is.
	if _tray.visible:
		# With a dino zoomed in on, it keeps the dino in view: at the side
		# where there's width for both, else never more than TRAY_SHARE tall.
		var aside: bool = garden.focus != null and not tall and open.size.x >= Tune.SCREEN.TRAY_SIDE_W * 1.1
		var tw := minf(Tune.SCREEN.TRAY_SIDE_W, open.size.x * 0.56) if aside else minf(Tune.SCREEN.TRAY_W, open.size.x - 2.0 * m)
		var pad := _tray.get_theme_stylebox("panel").get_minimum_size().y
		var room := maxf(_bottom - top - pad - 2.0 * m, 60.0)
		if garden.focus and not aside:
			room = minf(room, maxf((_bottom - top) * Tune.SCREEN.TRAY_SHARE - pad, 60.0))
		_tray_scroll.custom_minimum_size.y = minf(_tray_box.get_combined_minimum_size().y, room)
		_tray.size = Vector2(tw, 0.0)
		_tray.position = Vector2(open.position.x + (open.size.x - tw) * 0.5, _bottom - _tray.size.y)
		if aside:
			_tray.position.x = open.end.x - tw - m
			_open.size.x = _tray.position.x - _open.position.x
		elif garden.focus:   # (a dino zoomed in on is framed above the tray)
			_open.size.y = maxf(_tray.position.y - _open.position.y, 80.0)
		_toast_bottom = _tray.position.y - 4.0
	# The training notes, stacked up from the bottom left.
	if wheel.is_open() and tall:
		_toast_bottom = _chip.position.y - 6.0
	var gy := _toast_bottom
	for k in _gains:
		var g: Control = _gains[k]
		g.size = g.custom_minimum_size
		gy -= g.size.y + 5.0
		g.position = Vector2(open.position.x + m, gy)
	# The strip's color: whatever's open (the wheel sets its own, `_describe`).
	if _tray_open != "":
		frame.accent = Ui.hot({"shop": Ui.LEMON, "decorate": Ui.MINT, "games": Ui.LEMON, "box": Ui.PINK, "extras": Ui.PINK, "saves": Ui.MINT}.get(_tray_open, Ui.PEACH))
	elif not busy:
		frame.accent = _strip_tint(Color(card.dino.data.color)) if carded else Ui.hot(Ui.BLUE)


## The strip in a dino's own color, deep enough to stand out from the grass.
func _strip_tint(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 1.5, 0.0, 0.62), 0.84)


## The open part of the screen (not under the card, the frame or the
## wheel): the camera frames a zoomed-in dino in its middle.
func open_space() -> Rect2:
	return _open if _open.size.x > 0.0 else Rect2(Vector2.ZERO, Screen.size())


func _process(delta: float) -> void:
	_layout()
	_update_chip()
	if wheel.is_open() and garden.chosen and is_instance_valid(garden.chosen):
		wheel.middle_pic = portraits.of(garden.chosen.data)
	for k in _gains.keys():
		if _gains[k].left <= 0.0:
			_gains[k].queue_free()
			_gains.erase(k)
