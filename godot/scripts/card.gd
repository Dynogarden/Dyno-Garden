class_name DinoCard
extends Control
## The dino card: a white panel in a black shell, with a band in the dino's
## own color. Up top its name; then the three needs and a row per stat (grade,
## a slanted bar, level, value, and the 8 exp boxes). Pages: Stats, Food
## (feed it right here), About, Wear and Home. Play / Paddle / Fly… along the bottom. It slides in on the
## left beside the dino, or along the bottom when the screen is too narrow
## for that (`fit`, from the HUD's layout), and shrinks to fit short screens.
## Leaving it and the next dino are on the colored strip (hud.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal closed

const W := 344.0

const TEXT := Ui.INK
const SOFT := Ui.SOFT                            # quieter text
const STAT_INFO := {
	"swim": ["🌊", "Swim"], "fly": ["🪽", "Fly"], "run": ["💨", "Run"], "power": ["💪", "Power"], "stamina": ["⏳", "Stamina"],
}
const NEED_INFO := {"affection": ["Love", Ui.PINK], "rest": ["Rest", Ui.PURPLE], "fullness": ["Tummy", Ui.PEACH]}

var dino: Dino
var docked := "side"       # "side" (left, beside the dino) or "bottom" (along the bottom, on narrow screens)
var _panel: PanelContainer
var _band: PanelContainer
var _prev: Button
var _next: Button
var _at := Vector2.ZERO    # where it sits when shown
var _away := Vector2.ZERO  # how far it slides to hide
var _slide := 1.0          # 0 shown … 1 slid away
var _slide_tw: Tween
var _nat_h := 600.0        # its height on the Stats page, unshrunk
var _name: Label
var _pen: Button
var _edit: LineEdit            # the name, while you're typing a new one…
var _renaming: Dino           # …for this dino
var _pill: Label
var _needs := {}           # need -> {"bar", "word"}
var _rows := {}            # stat -> {"grade", "value", "bar", "pips"}
var _stats_page: VBoxContainer
var _needs_grid: GridContainer
var _stats_scroll: ScrollContainer   # the stat rows scroll if the screen's too short for them
var _food_page: ScrollContainer
var _food_flow: HFlowContainer
var _food_note: Label
var _about_page: ScrollContainer
var _wear_page: ScrollContainer
var _wear_box: VBoxContainer
static var _wear_open: Array = []      # the Wear page's sections that are open (the same for every dino)…
static var _wear_kind := {}            # …and in each, the accessory whose colors are showing (slot -> kind)
static var _wear_picked := false       # …once you've opened or closed one: till then, the first is
var _home_page: ScrollContainer
var _home_box: VBoxContainer
var _release_armed := false   # "Let go" needs a second tap
var _about_text: RichTextLabel
var _tabs := {}
var _tick := 0.0
var _t := 0.0


static func box(bg: Color, radius: int, border := Color(0, 0, 0, 0), width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	s.anti_aliasing = true
	return s


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(W, 600)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.PAPER, 34, 14, 6), 6, 6))
	add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	_panel.add_child(outer)

	# The band in its color: ❮ the name ❯ (the previous / next dino, like the
	# arrow keys), and its species and age.
	_band = PanelContainer.new()
	outer.add_child(_band)
	var head := HBoxContainer.new()
	_band.add_child(head)
	_prev = Ui.dot("❮", 36)
	_prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prev.pressed.connect(func(): if dino: dino.garden.step_dino(-1))
	head.add_child(_prev)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	# Its name: tap it (or the pencil) to give it another.
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 0)
	names.add_child(line)
	_name = Ui.heading("", 28)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.mouse_filter = Control.MOUSE_FILTER_STOP
	_name.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_name.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			rename())
	line.add_child(_name)
	_pen = Button.new()
	_pen.focus_mode = Control.FOCUS_NONE
	_pen.custom_minimum_size = Vector2(38, 38)
	_pen.tooltip_text = "Give it another name"
	for st in ["normal", "hover", "pressed"]:
		_pen.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_pen.draw.connect(_draw_pen)
	_pen.pressed.connect(rename)
	Ui.springy(_pen)
	line.add_child(_pen)
	_edit = LineEdit.new()
	_edit.visible = false
	_edit.max_length = DinoData.NAME_MAX
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.custom_minimum_size.y = 40
	_edit.context_menu_enabled = false
	_edit.add_theme_font_override("font", Ui.title_font())
	_edit.add_theme_font_size_override("font_size", 22)
	for k in [["font_color", Ui.INK], ["caret_color", Ui.INK], ["font_selected_color", Color.WHITE], ["selection_color", Ui.INK]]:
		_edit.add_theme_color_override(k[0], k[1])
	for st in ["normal", "focus"]:
		_edit.add_theme_stylebox_override(st, Ui.pad(Ui.box(Ui.PAPER, 16, 7, 4), 8, 2))
	_edit.text_submitted.connect(func(_text): _named(true))
	_edit.gui_input.connect(func(e: InputEvent):
		if e.is_action_pressed("ui_cancel"):
			_edit.accept_event()
			_named(false))
	line.add_child(_edit)
	_pill = Label.new()
	_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pill.add_theme_font_size_override("font_size", 16)
	names.add_child(_pill)
	_next = Ui.dot("❯", 36)
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next.pressed.connect(func(): if dino: dino.garden.step_dino(1))
	head.add_child(_next)

	var room := MarginContainer.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in [["left", 12], ["right", 12], ["top", 9], ["bottom", 10]]:
		room.add_theme_constant_override("margin_" + k[0], k[1])
	outer.add_child(room)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	room.add_child(col)

	# The needs: a word and a bar each, side by side.
	var needs := GridContainer.new()
	needs.columns = 3
	needs.add_theme_constant_override("h_separation", 8)
	col.add_child(needs)
	_needs_grid = needs
	for need in Tune.NEEDS:
		needs.add_child(_need_row(need))

	# What it's wishing for today, and a button that starts it (wishes.gd).
	_wish = PanelContainer.new()
	_wish.visible = false
	col.add_child(_wish)
	var wl := HBoxContainer.new()
	wl.add_theme_constant_override("separation", 8)
	_wish.add_child(wl)
	var cloud := TextureRect.new()
	cloud.texture = load("res://art/ui/thought.webp")
	cloud.custom_minimum_size = Vector2(40, 40)
	cloud.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cloud.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cloud.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wl.add_child(cloud)
	var wt := VBoxContainer.new()
	wt.add_theme_constant_override("separation", -3)
	wt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wl.add_child(wt)
	_wish_text = Ui.note("", 16, Ui.INK)
	wt.add_child(_wish_text)
	_wish_hint = Ui.note("", 14, Color("#5b5166"))
	wt.add_child(_wish_hint)
	_wish_go = Ui.pill("Go", Ui.LEMON, 14)
	_wish_go.custom_minimum_size = Vector2(64, 40)
	_wish_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wish_go.pressed.connect(func(): if dino: dino.garden.wishes.start(dino))
	wl.add_child(_wish_go)

	_stats_scroll = ScrollContainer.new()
	_stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_stats_scroll)
	_stats_page = VBoxContainer.new()
	_stats_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_page.add_theme_constant_override("separation", 6)
	_stats_scroll.add_child(_stats_page)
	for stat in Tune.STATS:
		_stats_page.add_child(_row(stat))

	# Food: everything in the basket; tap one and it eats it right there.
	_food_page = ScrollContainer.new()
	_food_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_food_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_food_page.visible = false
	col.add_child(_food_page)
	var food := VBoxContainer.new()
	food.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	food.add_theme_constant_override("separation", 7)
	_food_page.add_child(food)
	_food_note = Ui.note("", 16)
	food.add_child(_food_note)
	_food_flow = HFlowContainer.new()
	_food_flow.add_theme_constant_override("h_separation", 7)
	_food_flow.add_theme_constant_override("v_separation", 9)
	food.add_child(_food_flow)

	_about_page = ScrollContainer.new()
	_about_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_about_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_about_page.visible = false
	col.add_child(_about_page)
	_about_text = RichTextLabel.new()
	_about_text.bbcode_enabled = true
	_about_text.fit_content = true
	_about_text.mouse_filter = Control.MOUSE_FILTER_PASS
	_about_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_about_text.add_theme_color_override("default_color", TEXT)
	_about_text.add_theme_font_size_override("normal_font_size", 16)
	_about_text.add_theme_font_override("bold_font", Ui.title_font())
	_about_text.add_theme_font_size_override("bold_font_size", 15)
	_about_page.add_child(_about_text)

	# What it's wearing: every accessory you own that fits a slot, as
	# swatches in their color; tap to put on, tap again to take off.
	_wear_page = ScrollContainer.new()
	_wear_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wear_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_wear_page.visible = false
	col.add_child(_wear_page)
	_wear_box = VBoxContainer.new()
	_wear_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wear_box.add_theme_constant_override("separation", 6)
	_wear_page.add_child(_wear_box)

	# Where it lives: move to another garden, store in the Dino Box, let go.
	_home_page = ScrollContainer.new()
	_home_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_home_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_home_page.visible = false
	col.add_child(_home_page)
	_home_box = VBoxContainer.new()
	_home_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_box.add_theme_constant_override("separation", 6)
	_home_page.add_child(_home_box)

	# Page tabs: a five-part switch.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", -3)
	col.add_child(tabs)
	for t in [["Stats", "stats"], ["Food", "food"], ["About", "about"], ["Wear", "wear"], ["Home", "home"]]:
		var b := Button.new()
		b.text = t[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Ui.title_font())
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_show_page.bind(t[1]))
		tabs.add_child(b)
		_tabs[t[1]] = b

	# Care actions, two rows of slanted buttons.
	for list in [[["Play", "play", Ui.MINT], ["Paddle", "paddle", Ui.BLUE], ["Fly", "fly", Ui.PURPLE]],
			[["Games", "games", Ui.LEMON], ["Races", "race", Ui.PEACH], ["Fortune", "fortune", Ui.PINK]]]:
		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 4)
		col.add_child(acts)
		for a in list:
			var b := Ui.pill(a[0], a[2], 14)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 42
			b.pressed.connect(_act.bind(a[1]))
			acts.add_child(b)


# ---- Fitting the screen ----

## Where the card goes in this part of the screen (the HUD calls this every
## frame): on the left if there's room for it and the dino, otherwise along
## the bottom. Either way, on a short screen it shrinks a little (down to
## CARD_MIN_SCALE) and then the stat rows scroll.
func fit(area: Rect2) -> void:
	var S := Tune.SCREEN
	if _stats_scroll.visible:
		_nat_h = maxf(_panel.get_combined_minimum_size().y + _stats_page.get_combined_minimum_size().y + 4.0, 200.0)
	if area.size.x >= W + S.CARD_SIDE_ROOM:
		docked = "side"
		var k := clampf(area.size.y / _nat_h, S.CARD_MIN_SCALE, 1.0)
		size = Vector2(W, minf(_nat_h + 24.0, area.size.y / k))
		scale = Vector2(k, k)
		_at = area.position
		_away = Vector2(-W * k - 60.0, 0.0)
	else:
		docked = "bottom"
		var w := minf(area.size.x, S.CARD_BOTTOM_W)
		var room: float = area.size.y * S.CARD_BOTTOM_SHARE
		var k := clampf(room / _nat_h, S.CARD_MIN_SCALE, 1.0)
		k = minf(k, w / W)
		size = Vector2(w / k, minf(_nat_h, room / k))
		scale = Vector2(k, k)
		_at = Vector2(area.position.x + (area.size.x - w) * 0.5, area.end.y - size.y * k)
		_away = Vector2(0.0, size.y * k + 200.0)
	position = _at + _away * _slide


## Whether it's out (or sliding out), as opposed to hidden or going away.
func showing() -> bool:
	return visible and dino != null


## The part of the screen it covers when it's out.
func covered() -> Rect2:
	return Rect2(_at, size * scale)


func _slide_to(to: float, secs: float, ease_in: bool) -> Tween:
	if _slide_tw:
		_slide_tw.kill()
	_slide_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN if ease_in else Tween.EASE_OUT)
	_slide_tw.tween_property(self, "_slide", to, secs)
	return _slide_tw


func _need_row(need: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var word := Ui.words(NEED_INFO[need][0], 12)
	v.add_child(word)
	var bar := HudParts.Bar.new(NEED_INFO[need][1], 16.0, "", true)
	v.add_child(bar)
	_needs[need] = {"bar": bar, "word": word}
	return v


## One stat row: its grade in a black circle; a slanted bar with its name
## and level; its value; the 8 exp boxes under the bar.
func _row(stat: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(36, 36)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", Ui.box(Ui.INK, 18, 18, 0))
	row.add_child(badge)
	var grade := Ui.words("", 18, Color.WHITE)
	grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(grade)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var c: Color = Ui.STAT_COLORS[stat]
	var bar := HudParts.Bar.new(c, 27.0, STAT_INFO[stat][1])
	mid.add_child(bar)
	var pips := HudParts.Pips.new(c, Tune.LEVELING.SECTIONS)
	mid.add_child(pips)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", -3)
	side.custom_minimum_size.x = 56
	row.add_child(side)
	var value := Ui.words("0", 17)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	side.add_child(value)
	var level := Ui.words("", 12, SOFT)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	side.add_child(level)
	_rows[stat] = {"grade": grade, "value": value, "bar": bar, "pips": pips, "level": level}
	return row


func _show_page(page: String) -> void:
	_stats_scroll.visible = page == "stats"
	_food_page.visible = page == "food"
	_about_page.visible = page == "about"
	_wear_page.visible = page == "wear"
	_home_page.visible = page == "home"
	if page == "food":
		_fill_food()
	if page == "wear":
		_fill_wear()
	if page == "home":
		_release_armed = false
		_fill_home()
	for k in _tabs:
		var on: bool = k == page
		var b: Button = _tabs[k]
		var s := Ui.box(Ui.INK if on else Ui.PAPER, 0, 0, 3)
		s.corner_radius_top_left = 14 if k == "stats" else 0
		s.corner_radius_bottom_left = 7 if k == "stats" else 0
		s.corner_radius_top_right = 7 if k == "home" else 0
		s.corner_radius_bottom_right = 14 if k == "home" else 0
		Ui.pad(s, 2, 6)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, s)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color.WHITE if on else TEXT)
	refresh()


func _act(what: String) -> void:
	if not dino:
		return
	match what:
		"play": dino.play()
		"paddle": dino.paddle(false)
		"fly": dino.practice_fly()
		"race":
			dino.garden.open_plaza("stadium")
		"games":
			var g = dino.garden
			g.zoom_out()
			g.hud.toggle_tray("games")
			g.hud._tray_from = "card"   # (Back goes to its card)
		"fortune":
			var g = dino.garden
			g.hud.close_tray()
			FortuneTent.open(g.hud, dino)


func show_for(d: Dino) -> void:
	var was_out := showing()
	dino = d
	if was_out:   # (the next dino: still on the same page, so you can feed them all)
		for k in ["stats", "food", "about", "wear", "home"]:
			if {"stats": _stats_scroll, "food": _food_page, "about": _about_page, "wear": _wear_page, "home": _home_page}[k].visible:
				_show_page(k)
				break
	else:
		_show_page("stats")
	visible = true
	refresh()
	if not was_out:   # slide in from the left (or from below)
		_slide = 1.0
		_slide_to(0.0, 0.3, false)


func hide_card() -> void:
	_named(true)
	if not visible:
		return
	_slide_to(1.0, 0.22, true).tween_callback(func(): if dino == null: visible = false)
	dino = null


var _wish: PanelContainer
var _wish_text: Label
var _wish_hint: Label
var _wish_go: Button
var _wish_key := ""

func _show_wish(d: DinoData) -> void:
	var w := Wishes.of(d)
	_wish.visible = not w.is_empty() and _stats_scroll.visible
	if not _wish.visible:
		return
	var done: bool = w.get("done", false)
	var key := "%s|%s|%s|%s|%s" % [d.id, w.id, w.get("about", ""), w.get("n", 0), done]
	if key == _wish_key:
		return
	_wish_key = key
	var said := Wishes.words(w)
	_wish_text.text = "Its wish came true today! 💛" if done else said.left(1).to_upper() + said.substr(1)
	_wish_hint.text = "" if done else Wishes.hint(w)
	_wish_hint.visible = _wish_hint.text != ""
	_wish_go.visible = not done and Wishes.has_button(w)
	_wish.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.pale(Ui.LEMON if not done else Ui.PINK), 18, 8, 3), 8, 4))


var _band_color := ""

func _process(delta: float) -> void:
	_t += delta
	if not visible or not dino or not is_instance_valid(dino):
		return
	_tick += delta
	if _tick >= 0.25:
		_tick = 0.0
		refresh()
	# A need running low: its word blinks.
	for need in Tune.NEEDS:
		var low: bool = dino.data.get(need) < Tune.CARD.LOW_NEED
		Ui.ink(_needs[need].word, Ui.INK.lerp(Color("#ff3b52"), 0.5 + 0.5 * sin(_t * 5.0)) if low else Ui.INK)


# ---- Its name ----

## Another name for this dino: typed right here, or (on phones) in a box of
## the web page's own, which brings up the keyboard.
func rename() -> void:
	if not dino or _edit.visible:
		return
	Sfx.play("tap")
	_renaming = dino
	if NameBox.wanted():
		var who := dino
		NameBox.ask("A new name for %s" % who.data.name, who.data.name, func(text: String):
			if is_instance_valid(who):
				_give_name(who, text))
		return
	_edit.text = dino.data.name
	_edit.visible = true
	_name.visible = false
	_pen.visible = false
	_edit.grab_focus()
	_edit.select_all()


## Done typing: keep it, or not.
func _named(keep: bool) -> void:
	if not _edit.visible:
		return
	_edit.visible = false
	_name.visible = true
	_pen.visible = true
	if keep and is_instance_valid(_renaming):
		_give_name(_renaming, _edit.text)
	else:
		Sfx.play("close")


func _give_name(who: Dino, text: String) -> void:
	var was := who.data.name
	if Game.rename_dino(who.data, text):
		Sfx.play("pop")
		if not who.is_asleep():
			who.hop(2.6)
		Game.say("%s is called %s now! 💛" % [was, who.data.name])
	elif text.strip_edges() != "" and DinoData.clean_name(text) == "":
		Sfx.play("no")
		Game.say("The game doesn't have those letters. Try another name.")
	refresh()
	if _home_page.visible:
		_fill_home()


func _input(e: InputEvent) -> void:   # tapping anywhere else keeps what you typed
	if _edit.visible and e is InputEventMouseButton and e.pressed:
		var at: Vector2 = _edit.get_global_transform_with_canvas().affine_inverse() * e.position
		if not Rect2(Vector2.ZERO, _edit.size).has_point(at):
			_named(true)


func _draw_pen() -> void:
	var c := _pen.size * 0.5
	var along := Vector2(1, -1).normalized()
	var over := Vector2(1, 1).normalized()
	var at := func(a: float, o: float) -> Vector2: return c + along * a + over * o
	for q in [[[[-12, 0], [-6, -4.2], [-6, 4.2]], Color.WHITE], [[[-6, -4.2], [7, -4.2], [7, 4.2], [-6, 4.2]], Color.WHITE if _pen.is_hovered() else Ui.hot(Ui.LEMON)],
			[[[7, -4.2], [11, -4.2], [11, 4.2], [7, 4.2]], Ui.PINK]]:
		var ring := PackedVector2Array()
		for p in q[0]:
			ring.append(at.call(float(p[0]), float(p[1])))
		_pen.draw_colored_polygon(ring, q[1])
		ring.append(ring[0])
		_pen.draw_polyline(ring, Ui.INK, 2.4, true)


func refresh() -> void:
	if not dino or not is_instance_valid(dino):
		return
	if _edit.visible and _renaming != dino:   # (on to another dino)
		_named(true)
	_prev.visible = dino.garden.dinos.size() > 1
	_next.visible = _prev.visible
	var d := dino.data
	if _band_color != d.color:
		_band_color = d.color
		var bg := Ui.box(Ui.pale(Color(d.color)), 0, 0, 0)
		bg.corner_radius_top_left = 28
		bg.corner_radius_top_right = 8
		bg.border_width_bottom = 5
		_band.add_theme_stylebox_override("panel", Ui.pad(bg, 10, 7))
	if _name.text != d.name:
		_name.text = d.name
		var px := 28
		while px > 14 and Ui.title_font().get_string_size(d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > W - 164.0:
			px -= 1
		_name.add_theme_font_size_override("font_size", px)
	var sp: String = Tune.SPECIES.get(d.species, {}).get("label", d.species)
	if dino.action == "cocoon":
		_pill.text = {"": "In a cocoon, evolving… 💙", "reborn": "In a soft pink cocoon… 💗", "pass": "In a quiet gray cocoon… 🩶"}[d.cocoon_kind]
	elif d.baby:
		_pill.text = "Baby %s · growing up %d%%" % [sp.to_lower(), int(d.grow * 100)]
	else:
		_pill.text = "%s · %s" % [sp, "asleep 💤" if dino.is_asleep() else d.age_text() + (" · getting on in years" if d.elder() else "")]
	if d.cozy > 0.0 and not dino.is_asleep() and dino.action != "cocoon":
		_pill.text += " · well rested"
	if d.dye_tier() > 0:   # a hint, no spoilers
		_pill.text += ["", " · 🎨 feeling a bit… colorful", " · 🎨 feeling very… colorful", " · 🎨 feeling WAY too colorful"][d.dye_tier()]
	for need in Tune.NEEDS:
		_needs[need].bar.value = d.get(need) / Tune.NEED_MAX
	_show_wish(d)
	if _stats_scroll.visible:
		for stat in Tune.STATS:
			var r: Dictionary = _rows[stat]
			var g: String = d.grades[stat]
			r.grade.text = g
			r.grade.add_theme_color_override("font_color", Ui.hot(Tune.GRADE_COLORS[g]).lightened(0.12))
			r.value.text = str(d.stats[stat])
			# (a square root, so a young dino's first points already show)
			r.bar.value = maxf(sqrt(float(d.stats[stat]) / Tune.STAT_MAX), 0.03)
			var maxed: bool = d.levels[stat] >= Tune.LEVELING.MAX_LEVEL
			r.level.text = "Max" if maxed else "Lv %d" % d.levels[stat]
			r.pips.on = 8 if maxed else d.exp[stat]
	elif _about_page.visible:
		_about_text.text = _about(d)


## The Food page: a slot per fruit you have. It stays put while the dino
## eats, so you can keep them coming.
func _fill_food() -> void:
	for c in _food_flow.get_children():
		_food_flow.remove_child(c)
		c.queue_free()
	if not dino:
		return
	var hud = dino.garden.hud
	var fruit: Array = hud._wheel_items("food")
	_food_note.text = "Tap something for %s to eat." % dino.data.name if not fruit.is_empty() else "The basket's empty! Send %s to bash a tree: just tap one. 🌳" % dino.data.name
	for m in fruit:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(56, 56)
		b.tooltip_text = "%s: %s" % [m.label, m.note]
		b.icon = m.pic
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Ui.pad(Ui.box({"normal": m.color.lightened(0.45), "hover": m.color, "pressed": Ui.hot(m.color)}[st], 18, 8, 3), 5, 5))
		Ui.springy(b)
		var n := Ui.words(str(m.count), 12, Color.WHITE)
		n.add_theme_stylebox_override("normal", Ui.pad(Ui.box(Ui.INK, 9, 5, 0), 6, 0))
		n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		n.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		n.grow_vertical = Control.GROW_DIRECTION_BEGIN
		n.offset_right = 3
		n.offset_bottom = 3
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
		if m.has("mark"):
			var fav := Label.new()
			fav.text = m.mark
			fav.add_theme_font_size_override("font_size", 16)
			fav.position = Vector2(-3, -6)
			fav.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(fav)
		b.pressed.connect(func(): if dino: dino.offer(String(m.id)))
		_food_flow.add_child(b)


func basket_changed() -> void:
	if showing() and _food_page.visible:
		_fill_food()


## The Wear page: a row of owned accessories per slot.
## A wide button with a picture at its left end.
func _home_button(text: String, pic: Texture2D, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = pic
	b.expand_icon = true
	b.custom_minimum_size.y = 46
	b.add_theme_constant_override("icon_max_width", 54)
	b.add_theme_constant_override("h_separation", 12)
	b.add_theme_font_override("font", Ui.title_font())
	b.add_theme_font_size_override("font_size", 14)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, Ui.pad(Ui.box({"normal": color.lightened(0.45), "hover": color, "pressed": Ui.hot(color), "disabled": Color("#e6e1ea")}[st], 18, 8, 3), 9, 4))
	Ui.springy(b)
	_home_box.add_child(b)
	return b


func _home_label(text: String, size := 15, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l


## 🏡 Home: which garden it lives in; move it to another (with room),
## store it (once Dino Storage is open: hole.gd), or let it go (two taps; never the last dino).
func _fill_home() -> void:
	for c in _home_box.get_children():
		c.queue_free()
	if not dino:
		return
	var d := dino.data
	var g = dino.garden
	var here: Dictionary = Tune.GARDENS[Game.garden_id]
	_home_box.add_child(_home_label("%s lives in %s%s %s." % [d.name, "the " if here.get("the", false) else "", here.icon, here.label], 16))
	var busy := dino.action in ["cocoon", "carried"]
	if busy:
		_home_box.add_child(_home_label("(Not while it's %s.)" % ("in its cocoon" if dino.action == "cocoon" else "being carried"), 14, SOFT))
	_home_box.add_child(_home_label("Move to:", 15, SOFT))
	for id in Tune.GARDEN_ORDER:
		if id == Game.garden_id:
			continue
		var info: Dictionary = Tune.GARDENS[id]
		var room: bool = Game.garden_has_room(id)
		var b := _home_button(info.label + ("" if room else " (full)"), load("res://art/ui/wheel/garden_%s.webp" % id), Hud.GARDEN_COLORS.get(id, Ui.MINT))
		b.disabled = busy or not room
		b.pressed.connect(func():
			var who := dino
			if Game.move_dino(who.data, id):
				Game.say("%s went off to %s%s %s! 👋" % [who.data.name, "the " if info.get("the", false) else "", info.icon, info.label])
				Game.live(who.data, "new_garden")
				g.send_away(who, "👋 " + info.icon))
	var send := _home_button("💌  Send a copy to a friend", null, Ui.LEMON)
	send.tooltip_text = "Your friend can race it. %s stays right here with you." % d.name
	send.disabled = busy
	send.pressed.connect(func(): Visitors.send(dino.data))
	var store := _home_button("Storage", null, Ui.PINK)
	store.visible = Game.storage_open()
	store.text = "📦  Put in Dino Storage"
	store.tooltip_text = "Stored dinos don't get hungry or older. Bring them out from Dino Storage (menu: Gardens, or tap the hole)."
	store.disabled = busy
	store.pressed.connect(func():
		var who := dino
		Game.store_dino(who.data)
		Game.say("%s is resting in Dino Storage. Bring it out from the menu (Gardens), or tap the hole. 📦" % who.data.name)
		g.send_away(who, "📦"))
	var last: bool = Game.all_dino_count() <= 1
	var rel := _home_button("🌸  " + ("Tap again: goodbye for good" if _release_armed else "Let %s go…" % d.name), null, Color.WHITE)
	rel.disabled = busy or last
	if _release_armed:
		rel.add_theme_color_override("font_color", Color("#d8323f"))
	rel.pressed.connect(func():
		if not _release_armed:
			_release_armed = true
			_fill_home()
			return
		var who := dino
		if Game.release_dino(who.data):
			Game.say("%s waved goodbye and wandered off to new adventures. 🌸" % who.data.name)
			g.send_away(who, "👋🌸"))
	if last:
		_home_box.add_child(_home_label("(%s is your only dino, so it stays.)" % d.name, 14, SOFT))


func _fill_wear() -> void:
	for c in _wear_box.get_children():
		_wear_box.remove_child(c)
		c.queue_free()
	if not dino:
		return
	var d := dino.data
	if not Game.wardrobe.is_empty() or not d.dragon.is_empty():   # the big one, with room to turn round (wardrobe.gd)
		var open := Ui.pill("Open the wardrobe", Ui.PURPLE, 15)
		open.name = "OpenWardrobe"
		open.custom_minimum_size.y = 44
		open.pressed.connect(func(): dino.garden.open_wardrobe())
		_wear_box.add_child(open)
	var parts: Array = Tune.GEAR.SLOTS.keys().filter(func(s): return not Gear.owned(s).is_empty())
	if Tune.DRAGON.PARTS.any(func(p): return String(d.dragon.get(p, "")) != ""):
		parts.append("dragon")
	_wear_tabs(d, parts)
	if Game.wardrobe.is_empty():
		if "dragon" in _wear_open:
			_dragon_row(d)
		var l := Label.new()
		l.text = "Nothing to wear yet!\nAccessories are sold in the Shop."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_color", SOFT)
		l.add_theme_font_size_override("font_size", 15)
		_wear_box.add_child(l)
		return
	if not parts.any(func(p): return p in _wear_open):
		_wear_box.add_child(Ui.note("Tap a part to see what there is for it.", 15))
	for slot in Tune.GEAR.SLOTS:
		var owned := Gear.owned(slot)
		if owned.is_empty() or not slot in _wear_open:
			continue
		var worn: String = d.accessories.get(slot, "")
		var open: String = _wear_kind.get(slot, "")
		if open != "" and Gear.owned_colors(open).is_empty():
			open = ""
		var line := HBoxContainer.new()
		_wear_box.add_child(line)
		var head := Label.new()
		head.add_theme_color_override("font_color", TEXT)
		head.add_theme_font_size_override("font_size", 15)
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.clip_text = true
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		_wear_box.add_child(flow)
		if open == "":   # each accessory once, in its default color: a tap opens its colors
			head.text = Tune.GEAR.SLOTS[slot] + ("  ·  " + Gear.label(worn) if worn != "" else "")
			line.add_child(head)
			for k in Gear.owned_kinds(slot):
				var b := _wear_tile(Gear.item(k, Gear.default_color(k)), 56, worn != "" and Gear.kind_of(worn) == k)
				b.name = "Kind_" + k
				b.tooltip_text = "%s: tap for its colors" % Tune.ACCESSORIES[k].label
				b.pressed.connect(_open_kind.bind(slot, k))
				flow.add_child(b)
			continue
		# …its colors take their place, with the way back.
		var back := Ui.dot("❮", 36.0 if Screen.touch else 28.0)
		back.name = "AllKinds_" + slot
		back.tooltip_text = "Back to all of them"
		back.pressed.connect(_open_kind.bind(slot, ""))
		line.add_child(back)
		head.text = " %s%s" % [Tune.ACCESSORIES[open].label, "  ·  " + Gear.color_label(worn) if worn != "" and Gear.kind_of(worn) == open else ""]
		line.add_child(head)
		for cid in Gear.mine_first(open):
			var it := Gear.item(open, cid)
			var mine: bool = Game.wardrobe.has(it)
			var b := _wear_tile(it, 44.0 if Screen.touch else 39.0, it == worn, not mine)
			b.name = "It_" + it.validate_node_name()
			b.tooltip_text = Gear.label(it) + (" (wearing: tap to take off)" if it == worn else ("" if mine else " (not yours yet)"))
			b.pressed.connect(func():
				if not mine:
					Sfx.play("no")
					Game.say(Gear.where_from(it))
					return
				dino.wear(it)
				_fill_wear())
			flow.add_child(b)
	if "dragon" in _wear_open:
		_dragon_row(d)


func _open_kind(slot: String, kind: String) -> void:
	_wear_kind[slot] = kind
	Sfx.play("open" if kind != "" else "close")
	_fill_wear()


## An accessory's little square button: its picture on its own color, a thick
## edge while it's worn, grayed with a padlock if it isn't yours.
func _wear_tile(it: String, side: float, on: bool, locked := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(side, side)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var c := Ui.pale(Gear.color_of(it).lightened(0.2)) if not locked else Color("#dcd7e2")
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, box(c.lightened(0.12 if st == "hover" else 0.0), 12, Ui.INK if on else Color("#cfc7d8"), 5 if on else 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if locked:
		for st in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(st, Color(1, 1, 1, 0.4))
		b.draw.connect(func(): b.draw_string(Look.hand_font(), Vector2(side - 19, side - 5), "🔒", HORIZONTAL_ALIGNMENT_LEFT, -1, 14))
	dino.garden.hud.portraits.gear_soon(it, b, "icon")
	return b


## The Wear page's tabs: tap one to open its section, again to close it. Any
## number can be open. A dot marks where it's wearing something.
func _wear_tabs(d: DinoData, parts: Array) -> void:
	if parts.is_empty():
		return
	if not _wear_picked:
		_wear_open = [parts[0]]
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	_wear_box.add_child(row)
	for part: String in parts:
		var on: bool = part in _wear_open
		var b := Button.new()
		b.name = "Wear_" + part
		b.text = "Dragon" if part == "dragon" else String(Tune.GEAR.SLOTS[part])
		b.tooltip_text = "Tap to close" if on else "Tap to open"
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(54 if part == "dragon" else 41, 40)
		b.add_theme_font_override("font", Ui.title_font())
		b.add_theme_font_size_override("font_size", 12 if parts.size() < 6 else 11)
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st, TEXT)
		var c: Color = Wardrobe.TABS[part]
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Ui.pad(box(Ui.hot(c) if on else (c.lightened(0.45) if st == "hover" else Color.WHITE), 12, Ui.INK, 3), 2, 2))
		if part != "dragon" and d.accessories.get(part, "") != "":
			b.draw.connect(func():
				b.draw_circle(Vector2(b.size.x - 7, 7), 6.0, Ui.INK, true, -1.0, true)
				b.draw_circle(Vector2(b.size.x - 7, 7), 3.6, Color.WHITE, true, -1.0, true))
		b.pressed.connect(func():
			_wear_picked = true
			if on:
				_wear_open.erase(part)
			else:
				_wear_open.append(part)
			_fill_wear())
		row.add_child(b)


## 🐉 The dragon parts it has grown: tap one to tuck it away or bring it back.
func _dragon_row(d: DinoData) -> void:
	var grown: Array = Tune.DRAGON.PARTS.filter(func(p): return String(d.dragon.get(p, "")) != "")
	if grown.is_empty():
		return
	var head := Label.new()
	head.text = "🐉 Dragon parts"
	head.add_theme_color_override("font_color", TEXT)
	head.add_theme_font_size_override("font_size", 15)
	_wear_box.add_child(head)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	_wear_box.add_child(flow)
	for part in grown:
		var on: bool = not part in d.dragon_off
		var c: Color = Tune.DRAGON.LOOKS.get(d.dragon[part], {"puff": Color.GRAY}).puff
		var b := Button.new()
		b.text = Tune.DRAGON.PART_LABELS[part] + (" ✓" if on else "")
		b.tooltip_text = "Tap to tuck away" if on else "Tap to show"
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 16)
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st, Color("#2b2436"))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, box(c.lightened(0.25) if on else Color("#8a93a3"), 12, Ui.INK if on else Color("#cfc7d8"), 4 if on else 2))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(func():
			dino.toggle_dragon(part)
			_fill_wear())
		flow.add_child(b)


## Five hearts for a friendship: empty when they've just met (or don't get
## along), filling from the first to the last, an eighth of a heart at a time
## (tools/make_hearts.py), all full for the very best of friends (100).
func _hearts(v: float) -> String:
	var eighths := floori(clampf(v, 0.0, 100.0) / 100.0 * 40.0)
	var t := ""
	for i in 5:
		t += "[img=22x20,center]res://art/ui/hearts/heart_%d.png[/img]" % clampi(eighths - i * 8, 0, 8)
	return t


func _about(d: DinoData) -> String:
	var t := "[b]Personality[/b]\n"
	for trait_name in Tune.TRAITS:
		var v: float = d.traits.get(trait_name, 0.0)
		var n := roundi(v * 5)
		t += "%s  [color=#ff9f1c]%s[/color][color=#d6cfde]%s[/color]\n" % [trait_name.capitalize(), "●".repeat(n), "●".repeat(5 - n)]
	if d.is_shy():   # (a shy one's trust takes time)
		t += "[color=#6f6679]%s[/color]\n" % ("🌱 Still a little shy of you" if d.trust() < Tune.NATURE.WARY_BELOW else ("💞 Trusts you completely" if d.trust() >= 0.98 else "💛 Warming up to you"))
	t += "[color=#6f6679]How you raise it shapes this: petting makes it friendlier, playing more playful, flying and racing braver, exploring more curious.[/color]\n"
	var special := DinoFace.words(d.face)
	if special != "":
		t += "[color=#6f6679]Has %s[/color]\n" % special
	var move: Dictionary = Tune.SPECIALS[d.species]
	var turning := d.leaning_words()
	if turning != "":
		t += "\n[b]✨ %s[/b]\n[color=#6f6679]What it trains keeps shaping it%s.[/color]\n" % [turning, "" if d.leaning_age() >= 1.0 else ", and it shows more as it gets older"]
	t += "\n[b]💥 Special move[/b]  [color=#6f6679](in races)[/color]\n[b]%s[/b]: [color=#6f6679]%s[/color]\n" % [move.name, move.about]
	t += "\n[b]🐾 Gets about[/b]\n[color=#6f6679]%s, %s and %s[/color]\n" % [Gait.words(d, "run").capitalize().left(1) + Gait.words(d, "run").substr(1), Gait.words(d, "swim"), Gait.words(d, "fly")]
	t += "\n[b]⭐ Talents[/b]\n"
	for stat in Tune.STATS:
		var g: String = d.grades[stat]
		var gain: Array = Tune.LEVELING.GAIN[g]
		t += "%s %s  [color=#%s][b]%s[/b][/color]  [color=#6f6679]+%d–%d a level[/color]\n" % [
			STAT_INFO[stat][0], STAT_INFO[stat][1], Tune.GRADE_COLORS[g].to_html(false), g, gain[0], gain[1]]
	var steps := roundi(d.dance / 20.0)
	t += "💃 Dancing  [color=#ff9f1c]%s[/color][color=#d6cfde]%s[/color]  [color=#6f6679]%s[/color]\n" % ["●".repeat(steps), "●".repeat(5 - steps),
		["two left feet", "finding the beat", "has some moves", "a good dancer", "a great dancer", "a dancing star"][mini(5, int(d.dance / 18.0))]]
	t += "\n💖 Favorite fruit: %s\n" % Tune.FRUITS[d.favorite].label
	if d.wishes > 0:
		t += "💭 Wishes come true: %d\n" % d.wishes
	if d.dragon_count() > 0:
		t += "🐉 Dragon: %s [color=#6f6679](%d of %d)[/color]\n" % [d.dragon_words(), d.dragon_count(), Tune.DRAGON.FULL]
	t += "\n[b]🔮 Fortune[/b]  [color=#6f6679](life %d)[/color]\n" % d.lives
	if d.fortune.is_empty():
		t += "[color=#6f6679]Not read yet: tap Fortune below.[/color]\n"
	else:
		var info: Dictionary = Tune.TAROT_DECK.get(d.fortune.card, {})
		var rev: bool = d.fortune.get("reversed", false)
		t += "%s %s%s\n[color=#6f6679]%s[/color]\n" % [info.get("icon", "🃏"), info.get("name", "?"),
			" (reversed)" if rev else "", FortuneTent.describe(d.fate())]
		if d.echoes() > 0:
			t += "[color=#c77700]✨ Drawn in %d earlier %s too: gifts grow by another %d%%[/color]\n" % [d.echoes(), "life" if d.echoes() == 1 else "lives", roundi(Tune.TAROT.STACK * d.echoes() * 100.0)]
	if d.fortunes.size() > 1:   # every earlier life's card
		t += "[color=#6f6679]Past lives: %s[/color]\n" % ", ".join(d.fortunes.slice(0, -1).map(
			func(f): return Tune.TAROT_DECK.get(f.card, {}).get("icon", "🃏")))
	t += "\n[b]💛 Friends & family[/b]\n"
	if not d.parents.is_empty():
		t += "Parents: %s\n" % " & ".join(d.parents.map(func(p): return p.get("name", "?")))
	var kids := Game.dinos.filter(func(o): return o.parents.any(func(p): return p.get("id", "") == d.id))
	if not kids.is_empty():
		t += "Babies: %s\n" % ", ".join(kids.map(func(o): return o.name))
	var others := Game.dinos.filter(func(o): return o != d)
	others.sort_custom(func(x, y): return d.friendship(x) > d.friendship(y))
	for o in others:
		var v := d.friendship(o)
		var rival := "  [color=#ff9a4a]🔥 Rivals[/color]" if d.rivalry(o) >= Tune.TOYS.GROUP.get("RIVAL_AT", 30.0) else ""
		t += "%s  %s  [color=#6f6679]%s[/color]%s\n" % [o.name, _hearts(v), DinoData.friend_level(v), rival]
	if others.is_empty():
		t += "[color=#6f6679]No one else in the garden yet.[/color]\n"
	return t
