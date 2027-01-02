class_name Ui
extends RefCounted
## The look of the interface, in one place: the ink, the menu colors, the
## chunky lettering (fonts/title.ttf, swap the file to change it), slanted
## pill buttons, panels with two big and two small corners, and the theme
## every screen uses.

const INK := Color("#17121f")
const PAPER := Color("#ffffff")
const SOFT := Color("#6f6679")      # quieter writing on white

# The owner's button colors (and two more to go with them)…
const BLUE := Color("#8bd7ea")
const PINK := Color("#f4989a")
const PURPLE := Color("#d799ec")
const PEACH := Color("#eec096")
const MINT := Color("#8fe3b0")
const LEMON := Color("#fbdf72")
# …and the brighter one each turns into when it's picked.
const HOT := {
	BLUE: Color("#2fc4ea"), PINK: Color("#ff6f78"), PURPLE: Color("#c765f2"),
	PEACH: Color("#ffa64d"), MINT: Color("#35d583"), LEMON: Color("#ffcb1f"),
}
const STAT_COLORS := {"swim": BLUE, "fly": PURPLE, "run": MINT, "power": PINK, "stamina": PEACH}
const LEAN := 0.2                   # how far pills and bars slant

static var _title: Font


static func title_font() -> Font:
	if _title == null:
		_title = load("res://fonts/title.ttf")
		var hand := Look.hand_font()
		var all: Array[Font] = [hand]
		all.append_array(hand.fallbacks)
		_title.fallbacks = all
	return _title


## The bright version of a color (one of ours, or any other, like a dino's).
static func hot(c: Color) -> Color:
	if HOT.has(c):
		return HOT[c]
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.35 + 0.1) if c.s > 0.06 else c.s, maxf(c.v, 0.86))


## A soft pastel of any color, for backgrounds.
static func pale(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(c.s, 0.42), 0.95)


# ---- Boxes ----

## A box with two big corners and two small ones.
static func box(bg: Color, big := 20, small := 9, line := 4, border := INK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(line)
	s.corner_radius_top_left = big
	s.corner_radius_bottom_right = big
	s.corner_radius_top_right = small
	s.corner_radius_bottom_left = small
	s.corner_detail = 10
	return s


static func pad(s: StyleBox, x: float, y: float) -> StyleBox:
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	return s


## A slanted pill: a black shell with a bright core set a little off-centre.
class Pill extends StyleBox:
	var core := Color.WHITE
	var grow := 0.0          # a hovered pill's shell swells a little

	static func of(c: Color, swell := 0.0) -> Pill:
		var p := Pill.new()
		p.core = c
		p.grow = swell
		p.content_margin_left = 20
		p.content_margin_right = 18
		p.content_margin_top = 8
		p.content_margin_bottom = 8
		return p

	func _draw(ci: RID, rect: Rect2) -> void:
		var r := rect.grow(grow)
		var h := r.size.y
		var shell := StyleBoxFlat.new()
		shell.bg_color = Ui.INK
		shell.skew = Vector2(Ui.LEAN, 0)
		shell.corner_detail = 12
		shell.corner_radius_top_left = int(h * 0.5)
		shell.corner_radius_bottom_right = int(h * 0.5)
		shell.corner_radius_top_right = int(h * 0.3)
		shell.corner_radius_bottom_left = int(h * 0.24)
		shell.draw(ci, r)
		var inner := shell.duplicate() as StyleBoxFlat
		inner.bg_color = core
		inner.border_color = Color.WHITE
		inner.set_border_width_all(maxi(2, int(h * 0.055)))
		var c := Rect2(r.position + Vector2(h * 0.2, h * 0.09), r.size - Vector2(h * 0.3, h * 0.2))
		for k in ["corner_radius_top_left", "corner_radius_bottom_right"]:
			inner.set(k, int(c.size.y * 0.5))
		inner.draw(ci, c)


# ---- Buttons and words ----

## A slanted pill button in the chunky lettering.
static func pill(text: String, color: Color, px := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", title_font())
	b.add_theme_font_size_override("font_size", px)
	color_pill(b, color)
	springy(b)
	return b


## Marks a screen's main button: Enter presses it, like Esc backs out
## (Screen.confirm). Returns it, so it can wrap the button being made.
static func confirm(b: BaseButton) -> BaseButton:
	b.add_to_group("confirm")
	return b


static func color_pill(b: Button, color: Color) -> void:
	b.add_theme_stylebox_override("normal", Pill.of(color))
	b.add_theme_stylebox_override("hover", Pill.of(color.lerp(hot(color), 0.5), 2.0))
	b.add_theme_stylebox_override("pressed", Pill.of(hot(color)))
	b.add_theme_stylebox_override("disabled", Pill.of(Color("#d9d3de")))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_disabled_color", Color("#8d8497"))


## A round black button with a white sign on it (the colored strip's).
static func dot(text: String, d := 38.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(d, d)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", int(d * 0.52))
	for st in ["normal", "hover", "pressed"]:
		var s := box({"normal": INK, "hover": Color("#3d3350"), "pressed": Color("#5a4c74")}[st], int(d * 0.5), int(d * 0.5), 0)
		b.add_theme_stylebox_override(st, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	springy(b)
	return b


## Buttons squash a little when pressed and spring back.
static func springy(b: Control) -> void:
	var to := func(k: float, secs: float) -> void:
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE * k, secs)
	if b is BaseButton:
		b.button_down.connect(func(): to.call(0.92, 0.08))
		b.button_up.connect(func(): to.call(1.0, 0.25))


## Big outlined words.
static func heading(text: String, px: int, fill := Color.WHITE, line := -1) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", title_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", fill)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", int(px * 0.42) if line < 0 else line)
	return l


static func words(text: String, px: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", title_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


## A stylebox for a slanted bar's shell or fill.
static func slant(c: Color, h: float, line := 0) -> StyleBoxFlat:
	var s := box(c, int(h * 0.5), int(h * 0.28), line, Color.WHITE if line > 0 else INK)
	s.skew = Vector2(LEAN, 0)
	return s


# ---- Things to buy, pick and place ----

## A card for one thing: its picture on a colored panel, its name, and a
## black tag along the bottom with its price (or how many you have, or a
## word). `pic` is a texture or a control. Options: "price", "tag" (a word
## instead), "count" (a badge in the corner), "color", "off" (can't now),
## "w" (width).
static func tile(pic: Variant, name: String, opts := {}) -> Button:
	var w: float = opts.get("w", 108.0)
	var c: Color = opts.get("color", LEMON)
	var off: bool = opts.get("off", false)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = opts.get("tip", "")
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, box({"normal": PAPER, "hover": c.lightened(0.6), "pressed": c, "disabled": Color("#e6e1ea")}[st], 22, 10, 4))
	springy(b)
	var pad_all := MarginContainer.new()
	pad_all.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["left", "right", "top", "bottom"]:
		pad_all.add_theme_constant_override("margin_" + k, 7)
	b.add_child(pad_all)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	pad_all.add_child(col)
	var back := PanelContainer.new()   # the picture's colored panel
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.custom_minimum_size = Vector2(0, w * 0.68)
	back.add_theme_stylebox_override("panel", pad(box(c.lightened(0.35) if not off else Color("#d3cdd9"), 16, 6, 0), 3, 3))
	col.add_child(back)
	if pic is Texture2D:
		var t := TextureRect.new()
		t.name = "Pic"
		t.texture = pic
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.modulate.a = 0.5 if off else 1.0
		back.add_child(t)
	elif pic is Control:
		var mid := CenterContainer.new()
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.modulate.a = 0.5 if off else 1.0
		mid.add_child(pic)
		back.add_child(mid)
	var l := words(name, 12, INK if not off else Color("#6b6475"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -3)
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tall := 40.0 if name.length() > 24 else 28.0
	l.custom_minimum_size = Vector2(w - 14.0, tall)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(l)
	if opts.has("price") or opts.has("tag"):
		var t := price_tag(int(opts.get("price", -1)), opts.get("tag", ""), off)
		t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(t)
	if opts.has("count"):
		var n := words(str(opts.count), 13, Color.WHITE)
		n.add_theme_stylebox_override("normal", pad(box(INK, 11, 6, 0), 8, 1))
		n.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		n.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		n.offset_right = 4
		n.offset_top = -5
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
	b.custom_minimum_size = Vector2(w, w * 0.68 + tall + 20.0 + (27.0 if opts.has("price") or opts.has("tag") else 0.0))
	return b


## A black tag: a coin and a price, or a word.
static func price_tag(price: int, word := "", off := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", pad(box(INK if not off else Color("#8d8497"), 12, 6, 0), 9, 2))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	p.add_child(row)
	if price >= 0:
		row.add_child(HudParts.Coin.new(16.0))
	var l := words(word if price < 0 else str(price), 13, Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return p


## A decoration's picture (each garden's own version of it where there is one).
static func thing_pic(id: String, garden := "") -> Texture2D:
	id = id.replace(":", "_")   # (a plant that's growing: Plant.kind_of)
	for p in ["res://art/ui/things/%s_%s.webp" % [id, garden], "res://art/ui/things/%s.webp" % id]:
		if ResourceLoader.exists(p):
			return load(p)
	return load("res://art/ui/wheel/gardens.webp")


## A note in the hand font that wraps.
## A clear picture, for where one's still to come.
static var _clear: ImageTexture

static func blank() -> Texture2D:
	if not _clear:
		_clear = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	return _clear


static func note(text: String, px := 15, color := SOFT) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


## A black panel with soft corners (notes and cards over the game).
static func shell(x := 14.0, y := 8.0) -> StyleBoxFlat:
	return pad(box(INK, 22, 10, 0), x, y)


## A big button that's also a gauge (hold to boost, power nap): a slanted
## black shell whose bright inside fills up with `level`.
class Meter extends StyleBox:
	var level := 1.0
	var color := Color.WHITE

	func _draw(ci: RID, rect: Rect2) -> void:
		var h := rect.size.y
		var r := Rect2(rect.position + Vector2(h * 0.08, 0), rect.size - Vector2(h * 0.16, 0))
		var s := Ui.slant(Ui.INK, h)
		s.draw(ci, r)
		var inner := r.grow(-h * 0.1)
		Ui.slant(Color("#4b4159"), inner.size.y).draw(ci, inner)
		if level > 0.01:
			var f := inner
			f.size.x = maxf(inner.size.x * clampf(level, 0.0, 1.0), inner.size.y * 0.8)
			Ui.slant(color, inner.size.y, 3).draw(ci, f)


static func meter_button(px := 22) -> Button:
	var b := Button.new()
	b.set_meta("quiet", true)
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", title_font())
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_constant_override("outline_size", 9)
	b.add_theme_color_override("font_outline_color", INK)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	var m := Meter.new()
	b.set_meta("meter", m)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, m)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	springy(b)
	return b


## A control's letter size / color, set only if it's a new one: setting it
## makes the engine measure and draw all its words again, even if it's the same.
## (Anything that's set every frame goes through these.)
static func px(c: Control, size: int) -> void:
	if not c.has_theme_font_size_override("font_size") or c.get_theme_font_size("font_size") != size:
		c.add_theme_font_size_override("font_size", size)


static func ink(c: Control, color: Color) -> void:
	if not c.has_theme_color_override("font_color") or c.get_theme_color("font_color") != color:
		c.add_theme_color_override("font_color", color)


static func set_meter(b: Button, level: float, color: Color) -> void:
	var m: Meter = b.get_meta("meter")
	if absf(m.level - level) > 0.002 or m.color != color:
		m.level = level
		m.color = color
		b.queue_redraw()


# ---- The theme ----

static func theme() -> Theme:
	var th := Theme.new()
	th.default_font = Look.hand_font()
	th.default_font_size = 18
	th.set_stylebox("panel", "PanelContainer", pad(box(PAPER, 24, 11, 5), 15, 10))
	var looks := {
		"normal": box(Color("#fff8e6"), 14, 7, 3), "hover": box(Color("#ffeeb8"), 14, 7, 3),
		"pressed": box(HOT[LEMON], 14, 7, 3), "hover_pressed": box(HOT[LEMON], 14, 7, 3),
		"disabled": box(Color("#e6e1ea"), 14, 7, 3, Color("#9a92a4")),
	}
	for st in looks:
		th.set_stylebox(st, "Button", pad(looks[st], 11, 4))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("background", "ProgressBar", box(Color("#e6e1ea"), 8, 4, 2))
	th.set_stylebox("fill", "ProgressBar", box(HOT[MINT], 8, 4, 2))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		th.set_color(c, "Button", INK)
	th.set_color("font_disabled_color", "Button", Color("#8d8497"))
	th.set_color("font_color", "Label", INK)
	th.set_stylebox("panel", "TooltipPanel", pad(box(PAPER, 12, 6, 3), 9, 4))
	th.set_color("font_color", "TooltipLabel", INK)
	# Scroll bars: a slim dark pill.
	for bar in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", bar, pad(box(Color(INK, 0.08), 5, 5, 0), 5, 0))
		for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
			th.set_stylebox(st, bar, box(Color(INK, 0.45 if st == "grabber" else 0.7), 5, 5, 0))
	return th
