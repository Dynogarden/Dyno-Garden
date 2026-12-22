class_name DinoCard
extends Control
## The dino card: a glassy dark-teal panel with a gold rim. Up top the name and the three needs; then
## a row per stat (name, grade badge, value; level, bar and 8 exp pips).
## Pages: Stats and About. Play / Paddle / Fly along the bottom. It slides
## in on the side of the screen away from the dino, or along the bottom when
## the screen is too narrow for that (`fit`, from the HUD's layout), and
## shrinks to fit short screens.

signal closed

const W := 330.0

# Colors (change the card's look here)
const BG := Color(0.07, 0.19, 0.27, 0.96)       # the panel
const RIM := Color("#f2cd4a")                    # its gold edge
const ROW_BG := Color(1, 1, 1, 0.07)             # each stat row
const TEXT := Color("#f4fbff")
const SOFT := Color("#a9cfdc")                   # quieter text
const PIP_OFF := Color(1, 1, 1, 0.14)
const PIP_ON := Color("#ff8fb1")                 # exp pips filling (pink)
const PIP_MAX := Color("#f2cd4a")                # level 99: all gold
const STAT_INFO := {
	"swim": ["🌊", "Swim", Color("#5bc0f0")],
	"fly": ["🪽", "Fly", Color("#b59cf5")],
	"run": ["💨", "Run", Color("#7fdc7a")],
	"power": ["💪", "Power", Color("#ff8a6b")],
	"stamina": ["⏳", "Stamina", Color("#ffd35c")],
}
const NEED_INFO := {
	"affection": ["💕", Color("#ff8fb1")],
	"rest": ["💤", Color("#8fa8ff")],
	"fullness": ["🍎", Color("#ffb25c")],
}

var dino: Dino
var side := 1
var docked := "side"       # "side" (beside the dino) or "bottom" (along the bottom, on narrow screens)
var _panel: PanelContainer
var _prev: Button
var _next: Button
var _at := Vector2.ZERO    # where it sits when shown
var _away := Vector2.ZERO  # how far it slides to hide
var _slide := 1.0          # 0 shown … 1 slid away
var _slide_tw: Tween
var _nat_h := 600.0        # its height on the Stats page, unshrunk
var _name: Label
var _pill: Label
var _needs := {}           # need -> {"bar", "icon"}
var _rows := {}            # stat -> {"grade", "badge", "value", "level", "bar", "pips"}
var _stats_page: VBoxContainer
var _needs_grid: GridContainer
var _compact := false      # along the bottom (phones): one line per stat, the needs side by side
var _stats_scroll: ScrollContainer   # the stat rows scroll if the screen's too short for them
var _about_page: ScrollContainer
var _wear_page: ScrollContainer
var _wear_box: VBoxContainer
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

	var panel := PanelContainer.new()
	_panel = panel
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := box(BG, 24, RIM, 3)
	bg.shadow_color = Color(0, 0, 0, 0.25)
	bg.shadow_size = 10
	bg.content_margin_left = 16
	bg.content_margin_right = 16
	bg.content_margin_top = 12
	bg.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", bg)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	# ❮ the name ❯ (the previous / next dino, like the arrow keys), a little
	# pill with species and age, and the close button.
	var head := HBoxContainer.new()
	col.add_child(head)
	_prev = _round_button("❮", 38)
	_prev.pressed.connect(func(): if dino: dino.garden.step_dino(-1))
	head.add_child(_prev)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 34)
	_name.add_theme_color_override("font_color", Color.WHITE)
	_name.add_theme_color_override("font_outline_color", Color("#c8901a"))
	_name.add_theme_constant_override("outline_size", 10)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.clip_text = true
	head.add_child(_name)
	_next = _round_button("❯", 38)
	_next.pressed.connect(func(): if dino: dino.garden.step_dino(1))
	head.add_child(_next)
	var x := _round_button("✕", 40)
	x.pressed.connect(func(): closed.emit())
	head.add_child(x)

	var pill_row := CenterContainer.new()
	col.add_child(pill_row)
	var pill := PanelContainer.new()
	var ps := box(Color(1, 1, 1, 0.1), 10)
	ps.content_margin_left = 10
	ps.content_margin_right = 10
	ps.content_margin_top = 1
	ps.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", ps)
	pill_row.add_child(pill)
	_pill = Label.new()
	_pill.add_theme_font_size_override("font_size", 14)
	_pill.add_theme_color_override("font_color", SOFT)
	pill.add_child(_pill)

	# The needs: an icon and a soft bar each.
	var needs := GridContainer.new()
	needs.columns = 1
	needs.add_theme_constant_override("v_separation", 4)
	needs.add_theme_constant_override("h_separation", 12)
	col.add_child(needs)
	_needs_grid = needs
	for need in Tune.NEEDS:
		needs.add_child(_need_row(need))

	_stats_scroll = ScrollContainer.new()
	_stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_stats_scroll)
	_stats_page = VBoxContainer.new()
	_stats_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_page.add_theme_constant_override("separation", 4)
	_stats_scroll.add_child(_stats_page)
	for stat in Tune.STATS:
		_stats_page.add_child(_row(stat))

	_about_page = ScrollContainer.new()
	_about_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_about_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_about_page.visible = false
	col.add_child(_about_page)
	_about_text = RichTextLabel.new()
	_about_text.bbcode_enabled = true
	_about_text.fit_content = true
	_about_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_about_text.add_theme_color_override("default_color", TEXT)
	_about_text.add_theme_font_size_override("normal_font_size", 16)
	_about_text.add_theme_font_size_override("bold_font_size", 18)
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

	# Page tabs: a two-part switch.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	col.add_child(tabs)
	for t in [["📊 Stats", "stats"], ["🌱 About", "about"], ["🧣 Wear", "wear"], ["🏡 Home", "home"]]:
		var b := Button.new()
		b.text = t[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_show_page.bind(t[1]))
		tabs.add_child(b)
		_tabs[t[1]] = b

	# Care actions.
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 6)
	col.add_child(acts)
	var acts2 := HBoxContainer.new()
	for a in [["▶ Play", "play", Color("#7fdc7a")], ["🌊 Paddle", "paddle", Color("#5bc0f0")], ["🪽 Fly", "fly", Color("#b59cf5")], ["🎮 Games", "games", Color("#8fe3c8")], ["🏁 Races", "race", Color("#ffd166")], ["🏛️ Colosseum", "colosseum", Color("#f0a679")], ["🔮 Fortune", "fortune", Color("#c9a0ff")]]:
		if a[1] == "race":
			acts2.add_theme_constant_override("separation", 6)
			col.add_child(acts2)
			acts = acts2
		var b := Button.new()
		b.text = a[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 36
		b.add_theme_font_size_override("font_size", 17)
		var c: Color = a[2]
		b.add_theme_stylebox_override("normal", box(c, 14, c.darkened(0.35), 2))
		b.add_theme_stylebox_override("hover", box(c.lightened(0.15), 14, c.darkened(0.35), 2))
		b.add_theme_stylebox_override("pressed", box(c.darkened(0.15), 14, c.darkened(0.45), 2))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, Color("#14262e"))
		b.pressed.connect(_act.bind(a[1]))
		acts.add_child(b)


func _round_button(text: String, d: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(d, d)
	b.add_theme_font_size_override("font_size", 17)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, box(Color(1, 1, 1, {"normal": 0.12, "hover": 0.25, "pressed": 0.35}[st]), int(d * 0.5)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(fc, TEXT)
	b.focus_mode = Control.FOCUS_NONE
	return b


# ---- Fitting the screen ----

## Where the card goes on a screen this size (the HUD calls this every
## frame): beside the dino if there's room for it and the dino, otherwise
## along the bottom just above `bottom_at` (the menu). Either way, on a
## short screen it shrinks a little (down to CARD_MIN_SCALE) and then the
## stat rows scroll.
func fit(sz: Vector2, bottom_at: float) -> void:
	var S := Tune.SCREEN
	var m: float = S.MARGIN
	if _stats_scroll.visible:
		_nat_h = maxf(_panel.get_combined_minimum_size().y + _stats_page.get_combined_minimum_size().y, 200.0)
	if sz.x >= W + S.CARD_SIDE_ROOM + 3.0 * m:
		docked = "side"
		_set_compact(false)
		var room := sz.y - 2.0 * m
		var k := clampf(room / _nat_h, S.CARD_MIN_SCALE, 1.0)
		size = Vector2(W, room / k)
		scale = Vector2(k, k)
		_at = Vector2(sz.x - m - W * k if side > 0 else m, m)
		_away = Vector2((W * k + 40.0) * side, 0.0)
	else:
		docked = "bottom"
		_set_compact(true)
		var w := minf(sz.x - 2.0 * m, S.CARD_BOTTOM_W)
		var room := minf(sz.y * S.CARD_BOTTOM_SHARE, bottom_at - m * 1.5 - 60.0)
		var k := clampf(room / _nat_h, S.CARD_MIN_SCALE, 1.0)
		k = minf(k, w / W)
		size = Vector2(w / k, minf(_nat_h, room / k))
		scale = Vector2(k, k)
		_at = Vector2((sz.x - w) * 0.5, bottom_at - m * 0.5 - _nat_h * k)
		_away = Vector2(0.0, sz.y - _at.y + 40.0)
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


func _bar(fill: Color, height: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.3), height / 2))
	b.add_theme_stylebox_override("fill", box(fill, height / 2))
	return b


func _need_row(need: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon := Label.new()
	icon.text = NEED_INFO[need][0]
	icon.custom_minimum_size.x = 24
	icon.add_theme_font_size_override("font_size", 17)
	icon.pivot_offset = Vector2(12, 12)
	row.add_child(icon)
	var bar := _bar(NEED_INFO[need][1], 10)
	bar.max_value = Tune.NEED_MAX
	row.add_child(bar)
	row.tooltip_text = need.capitalize()
	_needs[need] = {"bar": bar, "icon": icon}
	return row


## One stat row: name, grade badge and value; level, bar and 8 exp pips.
func _row(stat: String) -> Control:
	var info: Array = STAT_INFO[stat]
	var panel := PanelContainer.new()
	var bg := box(ROW_BG, 14)
	bg.content_margin_left = 10
	bg.content_margin_right = 10
	bg.content_margin_top = 3
	bg.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", bg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var label := Label.new()
	label.text = "%s %s" % [info[0], info[1]]
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", TEXT)
	top.add_child(label)
	# The grade: a letter on a round colored badge.
	var badge := PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var grade := Label.new()
	grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade.custom_minimum_size = Vector2(22, 0)
	grade.add_theme_font_size_override("font_size", 16)
	grade.add_theme_color_override("font_color", Color.WHITE)
	grade.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	grade.add_theme_constant_override("outline_size", 4)
	badge.add_child(grade)
	top.add_child(badge)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var value := Label.new()
	value.add_theme_font_size_override("font_size", 22)
	value.add_theme_color_override("font_color", Color.WHITE)
	top.add_child(value)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	v.add_child(bottom)
	var level := Label.new()
	level.custom_minimum_size.x = 50
	level.add_theme_font_size_override("font_size", 14)
	level.add_theme_color_override("font_color", RIM)
	bottom.add_child(level)
	var meters := VBoxContainer.new()
	meters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meters.add_theme_constant_override("separation", 4)
	bottom.add_child(meters)
	var bar := _bar(info[2], 8)
	bar.max_value = Tune.STAT_MAX
	meters.add_child(bar)
	var pips_row := HBoxContainer.new()
	pips_row.add_theme_constant_override("separation", 4)
	meters.add_child(pips_row)
	var pips: Array[Panel] = []
	for i in Tune.LEVELING.SECTIONS:
		var p := Panel.new()
		p.custom_minimum_size.y = 6
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pips_row.add_child(p)
		pips.append(p)

	_rows[stat] = {"grade": grade, "badge": badge, "value": value, "level": level, "bar": bar, "pips": pips, "panel": panel,
		"top": top, "bottom": bottom, "spacer": spacer, "meters": meters, "label": label}
	return panel


## Compact (along the bottom, on phones): each stat on one line (name,
## grade, level, bar and exp, value) and the three needs side by side, so
## the card is short and the dino keeps most of the screen.
func _set_compact(on: bool) -> void:
	if on == _compact:
		return
	_compact = on
	_needs_grid.columns = 3 if on else 1
	for stat in _rows:
		var r: Dictionary = _rows[stat]
		var top: HBoxContainer = r.top
		if on:
			r.level.reparent(top, false)
			r.meters.reparent(top, false)
			top.move_child(r.level, 2)
			top.move_child(r.meters, 3)
		else:
			r.level.reparent(r.bottom, false)
			r.meters.reparent(r.bottom, false)
		r.meters.size_flags_vertical = Control.SIZE_SHRINK_CENTER if on else Control.SIZE_FILL
		r.spacer.visible = not on
		r.bottom.visible = not on
		r.level.custom_minimum_size.x = 36 if on else 50
		r.label.add_theme_font_size_override("font_size", 17 if on else 20)
		r.label.custom_minimum_size.x = 112 if on else 0   # (so the grades and bars line up)
		r.value.add_theme_font_size_override("font_size", 18 if on else 22)
		r.value.custom_minimum_size.x = 46 if on else 0
		r.value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _show_page(page: String) -> void:
	_stats_scroll.visible = page == "stats"
	_about_page.visible = page == "about"
	_wear_page.visible = page == "wear"
	_home_page.visible = page == "home"
	if page == "wear":
		_fill_wear()
	if page == "home":
		_release_armed = false
		_fill_home()
	for k in _tabs:
		var on: bool = k == page
		var b: Button = _tabs[k]
		var s := box(RIM if on else Color(1, 1, 1, 0.1), 12)
		s.corner_radius_top_left = 12 if k == "stats" else 0
		s.corner_radius_bottom_left = 12 if k == "stats" else 0
		s.corner_radius_top_right = 12 if k == "home" else 0
		s.corner_radius_bottom_right = 12 if k == "home" else 0
		s.content_margin_top = 3
		s.content_margin_bottom = 4
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, s)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var fc := Color("#14262e") if on else TEXT
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, fc)
	refresh()


func _act(what: String) -> void:
	if not dino:
		return
	match what:
		"play": dino.play()
		"paddle": dino.paddle(false)
		"fly": dino.practice_fly()
		"race":
			var g = dino.garden
			g.zoom_out()
			g.hud.toggle_tray("races")
		"colosseum":
			var g = dino.garden
			g.zoom_out()
			g.hud.toggle_tray("colosseum")
		"games":
			var g = dino.garden
			g.zoom_out()
			g.hud.toggle_tray("games")
		"fortune":
			var g = dino.garden
			g.hud.close_tray()
			FortuneTent.open(g.hud, dino)


func show_for(d: Dino, card_side: int) -> void:
	var was_out := showing() and side == card_side
	dino = d
	side = card_side
	_show_page("stats")
	visible = true
	refresh()
	if not was_out:   # slide in from its side (or from below)
		_slide = 1.0
		_slide_to(0.0, 0.3, false)


func hide_card() -> void:
	if not visible:
		return
	_slide_to(1.0, 0.22, true).tween_callback(func(): if dino == null: visible = false)
	dino = null


func _process(delta: float) -> void:
	_t += delta
	if not visible or not dino or not is_instance_valid(dino):
		return
	_tick += delta
	if _tick >= 0.25:
		_tick = 0.0
		refresh()
	# A need running low: its icon throbs.
	for need in Tune.NEEDS:
		var low: bool = dino.data.get(need) < Tune.CARD.LOW_NEED
		_needs[need].icon.scale = Vector2.ONE * (1.0 + 0.15 * absf(sin(_t * 4.0)) if low else 1.0)


func refresh() -> void:
	if not dino or not is_instance_valid(dino):
		return
	_prev.visible = dino.garden.dinos.size() > 1
	_next.visible = _prev.visible
	var d := dino.data
	_name.text = d.name
	var sp: String = Tune.SPECIES.get(d.species, {}).get("label", d.species)
	if dino.action == "cocoon":
		_pill.text = "In a cocoon, evolving… 💙"
	elif d.baby:
		_pill.text = "Baby %s · growing up %d%%" % [sp.to_lower(), int(d.grow * 100)]
	else:
		_pill.text = "%s · %s" % [sp, "asleep 💤" if dino.is_asleep() else "%d min old" % int(d.age_min)]
	if d.dye_tier() > 0:   # a hint, no spoilers
		_pill.text += ["", " · 🎨 feeling a bit… colorful", " · 🎨 feeling very… colorful", " · 🎨 feeling WAY too colorful"][d.dye_tier()]
	for need in Tune.NEEDS:
		_needs[need].bar.value = d.get(need)
	if _stats_scroll.visible:
		for stat in Tune.STATS:
			var r: Dictionary = _rows[stat]
			var g: String = d.grades[stat]
			r.grade.text = g
			r.badge.add_theme_stylebox_override("panel", box(Tune.GRADE_COLORS[g], 11, Color(1, 1, 1, 0.8), 2))
			r.value.text = str(d.stats[stat])
			r.level.text = "Lv %d" % d.levels[stat]
			r.bar.value = d.stats[stat]
			var maxed: bool = d.levels[stat] >= Tune.LEVELING.MAX_LEVEL
			for i in r.pips.size():
				var on: bool = maxed or i < d.exp[stat]
				r.pips[i].add_theme_stylebox_override("panel", box(PIP_MAX if maxed else (PIP_ON if on else PIP_OFF), 3))
	elif _about_page.visible:
		_about_text.text = _about(d)


## The Wear page: a row of owned accessories per slot.
func _home_label(text: String, size := 15, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l


## 🏡 Home: which garden it lives in; move it to another (with room),
## store it in the Dino Box, or let it go (two taps; never the last dino).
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
		var b := Button.new()
		var room: bool = Game.garden_has_room(id)
		b.text = "%s %s%s" % [info.icon, info.label, "" if room else "  (full)"]
		b.disabled = busy or not room
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func():
			var who := dino
			if Game.move_dino(who.data, id):
				Game.say("%s went off to %s%s %s! 👋" % [who.data.name, "the " if info.get("the", false) else "", info.icon, info.label])
				g.send_away(who, "👋 " + info.icon))
		_home_box.add_child(b)
	var store := Button.new()
	store.text = "📦 Store in the Dino Box"
	store.tooltip_text = "Stored dinos don't get hungry or older. Bring them out from 🏡 Gardens."
	store.disabled = busy
	store.add_theme_font_size_override("font_size", 15)
	store.pressed.connect(func():
		var who := dino
		Game.store_dino(who.data)
		Game.say("%s is resting in the Dino Box. Bring it out from 🏡 Gardens. 📦" % who.data.name)
		g.send_away(who, "📦"))
	_home_box.add_child(store)
	var last: bool = Game.all_dino_count() <= 1
	var rel := Button.new()
	rel.text = "Tap again to say goodbye to %s for good" % d.name if _release_armed else "🌸 Let %s go…" % d.name
	rel.disabled = busy or last
	rel.add_theme_font_size_override("font_size", 15)
	if _release_armed:
		rel.add_theme_color_override("font_color", Color("#ff8a8a"))
	rel.pressed.connect(func():
		if not _release_armed:
			_release_armed = true
			_fill_home()
			return
		var who := dino
		if Game.release_dino(who.data):
			Game.say("%s waved goodbye and wandered off to new adventures. 🌸" % who.data.name)
			g.send_away(who, "👋🌸"))
	_home_box.add_child(rel)
	if last:
		_home_box.add_child(_home_label("(%s is your only dino, so it stays.)" % d.name, 14, SOFT))


func _fill_wear() -> void:
	for c in _wear_box.get_children():
		c.queue_free()
	if not dino:
		return
	var d := dino.data
	_dragon_row(d)
	if Game.wardrobe.is_empty():
		var l := Label.new()
		l.text = "Nothing to wear yet!\nAccessories are sold in the 🛒 Shop (🧣 tab)."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_color", SOFT)
		l.add_theme_font_size_override("font_size", 15)
		_wear_box.add_child(l)
		return
	for slot in Tune.GEAR.SLOTS:
		var owned := Game.wardrobe.filter(func(it): return Tune.ACCESSORIES.has(Gear.kind_of(it)) and Gear.slot_of(it) == slot)
		if owned.is_empty():
			continue
		var worn: String = d.accessories.get(slot, "")
		var head := Label.new()
		head.text = Tune.GEAR.SLOTS[slot] + ("  ·  " + Gear.label(worn) if worn != "" else "")
		head.add_theme_color_override("font_color", TEXT)
		head.add_theme_font_size_override("font_size", 15)
		_wear_box.add_child(head)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		_wear_box.add_child(flow)
		owned.sort_custom(func(a, b): return Tune.ACCESSORIES.keys().find(Gear.kind_of(a)) * 100 + Tune.COLORS.keys().find(Gear.color_id_of(a)) < Tune.ACCESSORIES.keys().find(Gear.kind_of(b)) * 100 + Tune.COLORS.keys().find(Gear.color_id_of(b)))
		for it in owned:
			var on: bool = it == worn
			var b := Button.new()
			b.text = Tune.ACCESSORIES[Gear.kind_of(it)].icon
			b.tooltip_text = Gear.label(it) + (" (wearing: tap to take off)" if on else "")
			b.custom_minimum_size = Vector2(44, 44)
			b.add_theme_font_size_override("font_size", 20)
			var c := Gear.color(Gear.color_id_of(it))
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, box(c.lightened(0.12 if st == "hover" else 0.0), 12, Color("#ffd166") if on else Color(1, 1, 1, 0.35), 4 if on else 2))
			b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			b.pressed.connect(func():
				dino.wear(it)
				_fill_wear())
			flow.add_child(b)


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
			b.add_theme_stylebox_override(st, box(c.lightened(0.25) if on else Color("#8a93a3"), 12, Color("#ffd166") if on else Color(1, 1, 1, 0.35), 3 if on else 2))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(func():
			if part in d.dragon_off:
				d.dragon_off.erase(part)
			else:
				d.dragon_off.append(part)
			Sfx.play("pop")
			dino.dress()
			dino.apply_colors()
			dino.apply_size()
			Game.save_game()
			_fill_wear())
		flow.add_child(b)


func _about(d: DinoData) -> String:
	var t := "[b]Personality[/b]\n"
	for trait_name in Tune.TRAITS:
		var v: float = d.traits.get(trait_name, 0.0)
		var n := roundi(v * 5)
		t += "%s  [color=#f2cd4a]%s[/color][color=#4a6f7c]%s[/color]\n" % [trait_name.capitalize(), "●".repeat(n), "●".repeat(5 - n)]
	t += "\n[b]⭐ Talents[/b]\n"
	for stat in Tune.STATS:
		var g: String = d.grades[stat]
		var gain: Array = Tune.LEVELING.GAIN[g]
		t += "%s %s  [color=#%s][b]%s[/b][/color]  [color=#a9cfdc]+%d–%d a level[/color]\n" % [
			STAT_INFO[stat][0], STAT_INFO[stat][1], Tune.GRADE_COLORS[g].to_html(false), g, gain[0], gain[1]]
	var steps := roundi(d.dance / 20.0)
	t += "💃 Dancing  [color=#f2cd4a]%s[/color][color=#4a6f7c]%s[/color]  [color=#a9cfdc]%s[/color]\n" % ["●".repeat(steps), "●".repeat(5 - steps),
		["two left feet", "finding the beat", "has some moves", "a good dancer", "a great dancer", "a dancing star"][mini(5, int(d.dance / 18.0))]]
	t += "\n💖 Favorite fruit: %s\n" % Tune.FRUITS[d.favorite].label
	if d.dragon_count() > 0:
		t += "🐉 Dragon: %s [color=#a9cfdc](%d of %d)[/color]\n" % [d.dragon_words(), d.dragon_count(), Tune.DRAGON.FULL]
	t += "\n[b]🔮 Fortune[/b]  [color=#a9cfdc](life %d)[/color]\n" % d.lives
	if d.fortune.is_empty():
		t += "[color=#a9cfdc]Not read yet: tap 🔮 Fortune below.[/color]\n"
	else:
		var info: Dictionary = Tune.TAROT_DECK.get(d.fortune.card, {})
		var rev: bool = d.fortune.get("reversed", false)
		t += "%s %s%s\n[color=#a9cfdc]%s[/color]\n" % [info.get("icon", "🃏"), info.get("name", "?"),
			" (reversed)" if rev else "", FortuneTent.describe(d.fate())]
		if d.echoes() > 0:
			t += "[color=#ffd166]✨ Drawn in %d earlier %s too: gifts grow by another %d%%[/color]\n" % [d.echoes(), "life" if d.echoes() == 1 else "lives", roundi(Tune.TAROT.STACK * d.echoes() * 100.0)]
	if d.fortunes.size() > 1:   # every earlier life's card
		t += "[color=#a9cfdc]Past lives: %s[/color]\n" % ", ".join(d.fortunes.slice(0, -1).map(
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
		var hearts := clampi(roundi((v + 20.0) / 24.0), 0, 5)
		var rival := "  [color=#ff9a4a]🔥 Rivals[/color]" if d.rivalry(o) >= Tune.TOYS.GROUP.get("RIVAL_AT", 30.0) else ""
		t += "%s  [color=#f06292]%s[/color][color=#4a6f7c]%s[/color]  [color=#a9cfdc]%s[/color]%s\n" % [
			o.name, "♥".repeat(hearts), "♥".repeat(5 - hearts), DinoData.friend_level(v), rival]
	if others.is_empty():
		t += "[color=#a9cfdc]No one else in the garden yet.[/color]\n"
	return t
