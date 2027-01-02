class_name HudParts
extends RefCounted
## The drawn pieces round the edge of the screen: the black frame with its
## coin tab and colored strip, the menu button, the level bar with your
## dino's face, and the strip's buttons. The garden's HUD and the plaza both
## use them.


## A curve through a list of [x, y] steps: "L" to a point, "C" a bend (two
## handles and a point), "A" an arc [middle, radius, from, to] in radians.
const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

static func path(steps: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s in steps:
		match s[0]:
			"L":
				out.append(s[1])
			"C":
				var a: Vector2 = out[out.size() - 1]
				for i in range(1, 11):
					out.append(a.bezier_interpolate(s[1], s[2], s[3], i / 10.0))
			"A":
				for i in 15:
					var t: float = lerpf(s[3], s[4], i / 14.0)
					out.append(s[1] + Vector2(cos(t), sin(t)) * s[2])
	return out


static func shape(on: CanvasItem, pts: PackedVector2Array, c: Color, line := 2.0) -> void:
	var clean := PackedVector2Array()
	for p in pts:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > 0.05:
			clean.append(p)
	if clean.size() > 2 and clean[0].distance_to(clean[clean.size() - 1]) < 0.05:
		clean.remove_at(clean.size() - 1)
	on.draw_colored_polygon(clean, c)
	clean.append(clean[0])
	on.draw_polyline(clean, c, line, true)


## A dino's portrait in a round frame. Everything's cut to the circle, wings
## and tail too, and the frame's line (`rim`, from one angle to another) goes
## over them; then just its head, with its hat or horns, may poke out over
## the top (the picture's "head" twin: Portraits.of).
static func face(on: CanvasItem, pic: Texture2D, r: float, side: float, rim := Ui.INK, from := 0.0, to := TAU) -> void:
	var paste := func(pts: PackedVector2Array, tex: Texture2D) -> void:
		var uv := PackedVector2Array()
		var tall := float(tex.get_height()) / tex.get_width()   # (the head's picture is taller, for hats)
		for p in pts:
			uv.append(Vector2(p.x / side + 0.5, (p.y / side + 0.05) / tall + 0.5))
		on.draw_colored_polygon(pts, Color.WHITE, uv, tex)
	var round_ := PackedVector2Array()
	for i in 48:
		round_.append(Vector2.from_angle(TAU * i / 48.0) * r)
	paste.call(round_, pic)
	on.draw_arc(Vector2.ZERO, r + r * 0.02, from, to, 48, rim, maxf(1.6, r * 0.07), true)
	var over := Vector2(cos(0.62), -sin(0.62)) * r * 1.03
	var head: Texture2D = pic.get_meta("head", pic)
	var up := side * (0.05 + 0.5 * head.get_height() / head.get_width())
	paste.call(PackedVector2Array([Vector2(-over.x, over.y), Vector2(-r * 1.05, -up), Vector2(r * 1.05, -up), over]), head)


# ---- The frame ----

class Frame extends Control:
	var accent := Ui.hot(Ui.BLUE)   # the strip's color (it fades to a new one)
	var tall := false               # a phone held upright
	var u := 1.0                    # how big everything is
	var say_right := 0.0            # the message's room ends here
	var _now := Ui.hot(Ui.BLUE)
	var _coins: Label
	var _say: Label
	var _say_t := 0.0
	var _tongue := 0.0              # a long message hangs down below the bar this far
	var _was := []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_coins = Ui.words("0", 20)
		_coins.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_coins)
		_say = Label.new()
		_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_say.add_theme_color_override("font_color", Color.WHITE)
		_say.add_theme_constant_override("line_spacing", -2)
		_say.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_say)

	func _ready() -> void:
		Game.message.connect(say)
		Game.coins_changed.connect(func(): _coins.text = str(Game.coins))
		_coins.text = str(Game.coins)

	func say(text: String) -> void:
		_say.text = text
		_say_t = 7.0

	func saying() -> bool: return _say_t > 0.5

	func side() -> float: return (9.0 if tall else 16.0) * u
	func top() -> float: return (58.0 if tall else 50.0) * u
	func tongue() -> float: return _tongue
	func strip_top() -> float: return size.y - ((16.0 + 74.0) if tall else (14.0 + 52.0)) * u
	func strip_mid() -> float: return strip_top() + (35.0 if tall else 26.0) * u

	## The part of the screen inside the frame, above the strip.
	func inside() -> Rect2:
		return Rect2(side(), top(), size.x - 2.0 * side(), strip_top() - top())

	func fit(sz: Vector2) -> void:
		size = sz
		tall = sz.x / sz.y < 0.95
		u = clampf(sz.x / 390.0, 0.9, 1.7) if tall else clampf(minf(sz.y / 720.0, sz.x / 1000.0), 0.8, 1.0)

	func _tab() -> Vector2:   # where the coin tab's slope starts and ends
		var more := maxf(0.0, _coins.get_combined_minimum_size().x - (46.0 if tall else 90.0) * u)
		return Vector2((112.0 if tall else 172.0) * u + more, (142.0 if tall else 226.0) * u + more)

	func _process(delta: float) -> void:
		_now = _now.lerp(accent, 1.0 - exp(-9.0 * delta))
		var px := int((17.0 if tall else 24.0) * u)
		if _coins.get_theme_font_size("font_size") != px:
			_coins.add_theme_font_size_override("font_size", px)
			_say.add_theme_font_size_override("font_size", int((15.0 if tall else 18.0) * u))
		_coins.size = Vector2.ZERO
		_coins.position = Vector2((50.0 if tall else 72.0) * u, ((44.0 if tall else 33.0) * u) - _coins.size.y * 0.5)
		_say_t = maxf(0.0, _say_t - delta)
		_say.modulate.a = clampf(_say_t, 0.0, 1.0)
		var x := _tab().y + 6.0 * u
		_say.position = Vector2(x, 6.0 * u)
		_say.size = Vector2(maxf((say_right if say_right > 0.0 else size.x - side() - 10.0 * u) - x, 80.0), 0.0)
		var need := _say.get_line_count() * _say.get_line_height() + 10.0 * u - top() if _say_t > 0.0 else 0.0
		_tongue = lerpf(_tongue, maxf(0.0, need), 1.0 - exp(-14.0 * delta))
		if _tongue < 0.3 and need <= 0.0:
			_tongue = 0.0
		var is_now := [_now, size, u, _tongue, _coins.text, say_right]
		if is_now != _was:
			_was = is_now
			queue_redraw()

	func _draw() -> void:
		var s := side()
		var w := size.x
		var h := size.y
		var r := (30.0 if tall else 42.0) * u
		var tab := (30.0 if tall else 15.0) * u
		var t := _tab()
		var bot := h - (16.0 if tall else 14.0) * u
		var bh := (74.0 if tall else 52.0) * u
		# White behind the coins, the colored strip, then the black frame over both.
		var low := top() + (8.0 if tall else 14.0) * u
		var pen := Pen.new()
		pen.shape(PackedVector2Array([Vector2.ZERO, Vector2(t.y + 30 * u, 0), Vector2(t.y + 30 * u, top()), Vector2(t.y, top()),
			Vector2(t.x, low), Vector2(0, low)]), Ui.PAPER)
		pen.rect(Rect2(0, bot - bh, w, bh + 9.0), _now)
		var pts := HudParts.path([
			["L", Vector2(s, tab + r)], ["C", Vector2(s, tab + r * 0.4), Vector2(s + r * 0.4, tab), Vector2(s + r, tab)],
			["L", Vector2(t.x - 12 * u, tab)], ["C", Vector2(t.x - 4 * u, tab), Vector2(t.x, tab), Vector2(t.x + 8 * u, tab + 7 * u)],
			["L", Vector2(t.y - 8 * u, top() - 7 * u)], ["C", Vector2(t.y, top()), Vector2(t.y + 4 * u, top()), Vector2(t.y + 12 * u, top())],
			["L", Vector2(w - s - r, top())], ["C", Vector2(w - s - r * 0.4, top()), Vector2(w - s, top() + r * 0.4), Vector2(w - s, top() + r)],
			["L", Vector2(w - s, bot - bh)], ["C", Vector2(w - s, bot - 14 * u), Vector2(w - s - r * 0.6, bot), Vector2(w - s - r * 1.5, bot)],
			["L", Vector2(s + r * 1.5, bot)], ["C", Vector2(s + r * 0.6, bot), Vector2(s, bot - 14 * u), Vector2(s, bot - bh)],
			["L", Vector2(s, tab + r)]])
		var c := size * 0.5
		for i in pts.size() - 1:   # (from the hole's edge outward, all the way round)
			var a := pts[i]
			var b := pts[i + 1]
			if a.distance_to(b) > 0.05:
				pen.fill(PackedVector2Array([a, b, c + (b - c) * 3.0, c + (a - c) * 3.0]), Ui.INK)
		pen.line(pts, Ui.INK, 3.0)
		pen.done(self)
		if _tongue > 0.0:
			var m := Ui.box(Ui.INK, int(18 * u), int(18 * u), 0)
			m.corner_radius_top_left = 0
			m.corner_radius_top_right = 0
			draw_style_box(m, Rect2(_say.position.x - 14 * u, top() - 4.0, _say.size.x + 22 * u, _tongue + 8.0))
		# The coin.
		var at := Vector2((36.0 if tall else 52.0) * u, (44.0 if tall else 33.0) * u)
		var cr := (10.0 if tall else 13.5) * u
		HudParts.coin(self, at, cr)


# ---- The menu button ----

class WheelButton extends BaseButton:
	var _t := 0.0
	var _spin := Spin.new()

	func _init() -> void:
		add_child(_spin)
		focus_mode = Control.FOCUS_NONE
		set_meta("quiet", true)   # (the wheel makes its own sound)
		Ui.springy(self)

	func _process(delta: float) -> void:
		_t += delta * (2.2 if is_hovered() and not Screen.touch else 0.18)
		_spin.rotation = _t   # (it turns as a picture, instead of being drawn anew every frame)
		_spin.position = size * 0.5
		_spin.scale = Vector2.ONE * size.x / 104.0

	func _draw() -> void:
		var k := size.x / 104.0
		draw_set_transform(size * 0.5, 0.0, Vector2.ONE * k)
		var blob := HudParts.path([["L", Vector2(-46, 6)], ["C", Vector2(-46, -34), Vector2(-12, -52), Vector2(20, -43)],
			["C", Vector2(44, -36), Vector2(50, -16), Vector2(46, 8)], ["C", Vector2(42, 34), Vector2(24, 46), Vector2(0, 46)],
			["C", Vector2(-26, 46), Vector2(-42, 32), Vector2(-46, 6)]])
		var pen := Pen.new()
		pen.shape(blob, Ui.INK)
		pen.dot(Vector2.ZERO, 38.0, Color.WHITE)
		pen.done(self)


## The menu button's colored wheel.
class Spin extends Node2D:
	func _draw() -> void:
		var cols := [Ui.BLUE, Ui.PINK, Ui.PURPLE, Ui.PEACH, Ui.LEMON, Ui.MINT]
		var pen := Pen.new()
		for i in 6:
			var a := i * TAU / 6.0
			var pts := PackedVector2Array([Vector2.ZERO])
			for q in 9:
				var b := a + TAU / 6.0 * q / 8.0
				pts.append(Vector2(sin(b), -cos(b)) * 33.0)
			pen.shape(pts, Ui.hot(cols[i]), 1.0)
		for i in 6:
			var a := i * TAU / 6.0
			pen.line(PackedVector2Array([Vector2.ZERO, Vector2(sin(a), -cos(a)) * 33.0]), Ui.INK, 4.0)
		pen.arc(Vector2.ZERO, 33.0, 0, TAU, 40, Ui.INK, 4.0)
		pen.dot(Vector2.ZERO, 14.0, Ui.INK)
		pen.dot(Vector2.ZERO, 10.0, Color.WHITE)
		pen.done(self)


# ---- The level bar ----

## A round head with your dino's face, running into a long tail that fills
## with exp. It shows the stat trained last (its best one at first).
class LevelBar extends BaseButton:
	var r := 40.0
	var length := 190.0
	var dino: DinoData
	var face: Texture2D
	var stat := ""
	var _fill := 0.0
	var _bump := 0.0
	var _fresh := 1.0
	var _was := ""

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		tooltip_text = "Open its card"
		Ui.springy(self)

	func show_dino(d: DinoData, pic: Texture2D) -> void:
		if d != dino:
			stat = ""
			_fresh = 1.0
		dino = d
		face = pic

	func trained(d: DinoData, s: String) -> void:
		if d == dino:
			stat = s
			_bump = 1.0

	func _stat() -> String:
		if stat != "":
			return stat
		var best: String = Tune.STATS[0]
		for s in Tune.STATS:
			if dino.levels[s] * 8 + dino.exp[s] > dino.levels[best] * 8 + dino.exp[best]:
				best = s
		return best

	func fit(radius: float, tail: float) -> void:
		r = radius
		length = tail
		size = Vector2(length + r + 18.0, r * 2.0 + 24.0)

	func _process(delta: float) -> void:
		if not dino:
			return
		var s := _stat()
		var goal := 1.0 if dino.levels[s] >= Tune.LEVELING.MAX_LEVEL else float(dino.exp[s]) / Tune.LEVELING.SECTIONS
		_fill = lerpf(_fill, goal, 1.0 - exp(-7.0 * delta))
		_bump = move_toward(_bump, 0.0, delta * 2.0)
		_fresh = move_toward(_fresh, 0.0, delta)
		var now := str([dino.name, s, dino.levels[s], dino.exp[s], snappedf(_fill, 0.002), _bump, r, length, dino.color])
		if now != _was or _fresh > 0.0:
			_was = now
			queue_redraw()

	func _draw() -> void:
		if not dino:
			return
		var s := _stat()
		var c := Ui.hot(Ui.STAT_COLORS[s])
		var k := r / 40.0
		draw_set_transform(Vector2(r + 13.0 * k, r + 12.0 * k), 0.0, Vector2.ONE)
		var t := r * 0.22
		var b := r
		var h := b - t
		var e := Vector2(cos(0.55), -sin(0.55)) * r
		var body := func(g: float) -> PackedVector2Array:
			var q := Geometry2D.offset_polygon(HudParts.path([
				["A", Vector2.ZERO, r, PI * 0.5, PI * 2.0 - 0.55],
				["C", e + Vector2(r * 0.26, r * 0.42), Vector2(r * 1.12, t), Vector2(r * 1.6, t)],
				["L", Vector2(length - h * 0.5, t)], ["A", Vector2(length - h * 0.5, (t + b) * 0.5), h * 0.5, -PI * 0.5, PI * 0.5]]), g, Geometry2D.JOIN_ROUND)
			return q[0]
		# The black shell, with a hump behind the name.
		draw_set_transform(Vector2(r + 13.0 * k - 3.0 * k, r + 12.0 * k + 4.0 * k), 0.0, Vector2.ONE)
		HudParts.shape(self, body.call(8.0 * k), Ui.INK)
		draw_set_transform(Vector2(r + 13.0 * k, r + 12.0 * k), 0.0, Vector2.ONE)
		var hump := StyleBoxFlat.new()
		hump.bg_color = Ui.INK
		hump.corner_radius_top_right = int(r * 0.6)
		hump.corner_radius_top_left = int(r * 0.3)
		hump.corner_detail = 10
		draw_style_box(hump, Rect2(r * 0.5, -r - 5.0 * k, length * 0.94 - r * 0.5, r * 1.6))
		var white: PackedVector2Array = body.call(1.5 * k)
		var pen := Pen.new()
		pen.shape(white, Color.WHITE)
		# The fill: the part of the shape left of how far it's got.
		var core: PackedVector2Array = body.call(-1.5 * k)
		pen.dot(Vector2.ZERO, r - 1.0, c)
		var to := r * 0.9 + (length - r * 0.9) * _fill
		var cut := PackedVector2Array([Vector2(-r * 2, -r * 2), Vector2(to + r * 0.12, -r * 2), Vector2(to - r * 0.12, r * 2), Vector2(-r * 2, r * 2)])
		for q in Geometry2D.intersect_polygons(core, cut):
			if q.size() > 2 and _fill > 0.01:
				pen.shape(q, c.lerp(Color.WHITE, _bump * 0.6), 1.0)
		pen.done(self)
		if face:
			var side := r * 2.2 * (1.0 + 0.06 * _bump)
			HudParts.face(self, face, r - 1.0, side, Color.WHITE, PI * 0.5, TAU - 0.55)
		var f := Ui.title_font()
		var px := int(15.0 * k)
		var x := r * 1.22
		var lv := "%s %d" % [s.left(4) if s == "stamina" else s, dino.levels[s]]
		var lw := f.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 0.86)).x
		var room := length * 0.92 - x - lw - 8.0 * k
		var npx := px
		while npx > 8 and f.get_string_size(dino.name, HORIZONTAL_ALIGNMENT_LEFT, -1, npx).x > room:
			npx -= 1
		draw_string(f, Vector2(x, -r * 0.27), dino.name, HORIZONTAL_ALIGNMENT_LEFT, -1, npx, Color.WHITE)
		draw_string(f, Vector2(length * 0.92 - lw, -r * 0.27), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 0.86), c)
		var maxed: bool = dino.levels[s] >= Tune.LEVELING.MAX_LEVEL
		var n := "MAX" if maxed else "%d/%d" % [dino.exp[s], Tune.LEVELING.SECTIONS]
		var nw := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12.0 * k)).x
		draw_string(f, Vector2(length - nw - h * 0.4, (t + b) * 0.5 + 4.2 * k), n, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12.0 * k), Ui.INK)


# ---- The strip's buttons ----

## A black dot with a sign in it and a word beside it.
class StripButton extends BaseButton:
	var sign := "back"        # "back", "go", "cam", "home" or "x"
	var word := ""
	var u := 1.0

	func _init(s := "back", w := "") -> void:
		focus_mode = Control.FOCUS_NONE
		sign = s
		word = w
		Ui.springy(self)

	func set_to(s: String, w: String, scale_u: float) -> void:
		if s == sign and w == word and scale_u == u and size.x > 1.0:
			return
		sign = s
		word = w
		u = scale_u
		var tw := Ui.title_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * u)).x
		size = Vector2(44.0 * u + tw + 10.0 * u, 46.0 * u)
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(18.0 * u, size.y * 0.5)
		var pen := Pen.new()
		pen.dot(c, 17.0 * u, Ui.INK)
		var w := 3.4 * u
		var line := func(pts: Array) -> void:
			var q := PackedVector2Array()
			for p in pts:
				q.append(c + p * u * 0.86)
			pen.line(q, Color.WHITE, w)
			for p in q:
				pen.dot(p, w * 0.5, Color.WHITE)
		match sign:
			"back": line.call([Vector2(4, -8), Vector2(-4, 0), Vector2(4, 8)])
			"go": line.call([Vector2(-3, -8), Vector2(5, 0), Vector2(-3, 8)])
			"x":
				line.call([Vector2(-6, -6), Vector2(6, 6)])
				line.call([Vector2(6, -6), Vector2(-6, 6)])
			"home":
				line.call([Vector2(-8, 1), Vector2(0, -7), Vector2(8, 1)])
				line.call([Vector2(-5, 2), Vector2(-5, 8), Vector2(5, 8), Vector2(5, 2)])
			"cam":
				pen.arc(c, 7.5 * u, -2.6, 0.1, 14, Color.WHITE, w)
				pen.arc(c, 7.5 * u, 0.55, 3.2, 14, Color.WHITE, w)
				line.call([Vector2(9, -9), Vector2(9, -1), Vector2(3, -2)])
				line.call([Vector2(-9, 9), Vector2(-9, 2), Vector2(-3, 3)])
		pen.done(self)
		draw_string(Ui.title_font(), Vector2(42.0 * u, size.y * 0.5 + 5.4 * u), word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * u), Ui.INK)


# ---- How many new things ----

## A little round badge with a number, on the corner of a button. It pops when the number goes up.
class News extends Control:
	var _n := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func place(at: Vector2, r: float, n: int) -> void:
		visible = n > 0
		position = at
		if r != size.x:
			size = Vector2(r, r)   # (its middle is its corner: r is how big round it is)
			queue_redraw()
		if n == _n:
			return
		if n > _n:
			scale = Vector2.ONE * 1.6
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_n = n
		queue_redraw()

	func _draw() -> void:
		var r := size.x
		if r < 4.0:
			return
		var pen := Pen.new()
		pen.dot(Vector2.ZERO, r, Ui.INK)
		pen.dot(Vector2.ZERO, r - 2.5, Color.WHITE)
		pen.done(self)
		draw_string(Ui.title_font(), Vector2(-r, r * 0.40), str(mini(_n, 99)), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * (1.1 if _n < 10 else 0.9)), Ui.INK)


# ---- A coin ----

class Coin extends Control:
	func _init(d := 18.0) -> void:
		custom_minimum_size = Vector2(d, d)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		HudParts.coin(self, size * 0.5, minf(size.x, size.y) * 0.5)


static func coin(on: CanvasItem, at: Vector2, r: float) -> void:
	var pen := Pen.new()
	pen.dot(at, r, Ui.INK)
	pen.dot(at, r * 0.8, Ui.hot(Ui.LEMON))
	pen.line(PackedVector2Array([at - Vector2(0, r * 0.34), at + Vector2(0, r * 0.34)]), Ui.INK, r * 0.28)
	pen.done(on)


# ---- Stat gains ----

## A little note when a dino trains: its face, the stat and level, and the
## exp boxes filling up. A level up turns it bright for a moment.
class Gain extends Control:
	var dino: DinoData
	var stat := ""
	var face: Texture2D
	var left := 4.0           # seconds till it goes
	var _slide := 0.0
	var _glow := 0.0
	var _on := 0.0
	var _level := 0

	func _init(d: DinoData, s: String) -> void:
		dino = d
		stat = s
		_level = d.levels[s]
		_on = maxf(0.0, d.exp[s] - 1.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(232, 48)

	func again() -> void:
		left = 4.0
		if dino.levels[stat] > _level:
			_level = dino.levels[stat]
			level_up()

	func level_up() -> void:
		_glow = 1.0
		_on = 0.0
		left = 5.0

	func _process(delta: float) -> void:
		left -= delta
		_slide = move_toward(_slide, 1.0 if left > 0.25 else 0.0, delta / 0.22)
		_glow = maxf(0.0, _glow - delta * 0.6)
		_on = lerpf(_on, float(dino.exp[stat]), 1.0 - exp(-6.0 * delta))
		queue_redraw()

	func _draw() -> void:
		var x := (1.0 - (1.0 - pow(1.0 - _slide, 3.0))) * -(size.x + 40.0)
		draw_set_transform(Vector2(x, 0))
		var c := Ui.hot(Ui.STAT_COLORS[stat])
		draw_style_box(Ui.box(Ui.INK, 23, 11, 0), Rect2(Vector2.ZERO, size))
		var mid := Vector2(24, 24)
		draw_circle(mid + Vector2.ONE * x * 0.0, 20.0, c, true, -1.0, true)
		if face:
			draw_set_transform(Vector2(x, 0) + mid)
			HudParts.face(self, face, 20.0, 46.0)
			draw_set_transform(Vector2(x, 0))
		var f := Ui.title_font()
		var lv := "Lv %d" % dino.levels[stat]
		if _glow > 0.0:
			lv = "Lv %d!" % dino.levels[stat]
		var lw := f.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(f, Vector2(50, 19), stat, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)
		draw_string(f, Vector2(size.x - lw - 14, 19), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE.lerp(Ui.hot(Ui.LEMON), minf(1.0, _glow * 2.0)))
		var n := Tune.LEVELING.SECTIONS
		var room := size.x - 50.0 - 14.0
		var w := (room - 3.0 * (n - 1)) / n
		for i in n:
			var b := StyleBoxFlat.new()
			b.skew = Vector2(Ui.LEAN, 0)
			b.set_corner_radius_all(3)
			var full := clampf(_on - i, 0.0, 1.0) if _glow <= 0.0 else 1.0
			b.bg_color = Color("#4b4159").lerp(c if _glow <= 0.0 else Ui.hot(Ui.LEMON), full)
			draw_style_box(b, Rect2(50.0 + i * (w + 3.0), 28, w, 11))


# ---- Race pieces ----

## Who's where: a row each, yours lit up.
class Standings extends Control:
	var rows := []            # [name, color, is it you]
	var _was := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_rows(list: Array) -> void:
		rows = list
		var now := str(list)
		if now != _was:
			_was = now
			size = Vector2(168, 14.0 + 28.0 * rows.size())
			queue_redraw()

	func _draw() -> void:
		draw_style_box(Ui.box(Ui.INK, 24, 11, 0), Rect2(Vector2.ZERO, size))
		var f := Ui.title_font()
		var medal := [Ui.hot(Ui.LEMON), Color("#dfe3ee"), Ui.hot(Ui.PEACH), Color("#8d8497")]
		for i in rows.size():
			var y := 7.0 + i * 28.0
			var you: bool = rows[i][2]
			if you:
				draw_style_box(Ui.slant(Color.WHITE, 26), Rect2(8, y + 1, size.x - 16, 26))
			draw_string(f, Vector2(18, y + 20), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ui.INK if you else medal[mini(i, 3)])
			draw_circle(Vector2(46, y + 14), 8.0, Ui.INK if you else Color.WHITE, true, -1.0, true)
			draw_circle(Vector2(46, y + 14), 6.0, Color(rows[i][1]), true, -1.0, true)
			var px := 14
			while px > 8 and f.get_string_size(rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 78.0:
				px -= 1
			draw_string(f, Vector2(60, y + 19), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Ui.INK if you else Color.WHITE)


## "Next: Crystal Cave": what a race comes to next, with an arrow the way it
## turns, in its skill's color. Slides in, and out again.
class Next extends Control:
	var _name := ""
	var _what := ""
	var _color := Color.WHITE
	var _turn := 0.0
	var _on := false
	var _k := 0.0
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(300, 64)

	func tell(name: String, what: String, color: Color, turn: float) -> void:
		_name = name
		_what = what
		_color = color
		_turn = turn
		_on = true

	func done() -> void:
		_on = false

	func _process(delta: float) -> void:
		_t += delta
		_k = move_toward(_k, 1.0 if _on else 0.0, delta * 4.5)
		visible = _k > 0.0
		if visible:
			var f := Ui.title_font()
			size.x = 88.0 + maxf(f.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, Look.hand_font().get_string_size(_what, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
			queue_redraw()

	func _draw() -> void:
		var e := 1.0 - pow(1.0 - _k, 3.0)
		modulate.a = e
		draw_set_transform(Vector2(0, -22.0 * (1.0 - e)))
		draw_style_box(Ui.box(Color.WHITE, 26, 11, 5), Rect2(Vector2.ZERO, size))
		var mid := Vector2(35, size.y * 0.5)
		draw_circle(mid, 24.0, Ui.INK, true, -1.0, true)
		draw_circle(mid, 20.5, _color, true, -1.0, true)
		var pts := PackedVector2Array()
		var go := Vector2.UP.rotated(clampf(_turn, -2.0, 2.0))
		var nudge := go * (1.5 + 1.8 * sin(_t * 8.0))
		for q in [[-4.5, 13], [-4.5, -1], [-12, -1], [0, -15], [12, -1], [4.5, -1], [4.5, 13]]:
			pts.append(mid + nudge + Vector2(q[0], q[1]).rotated(clampf(_turn, -2.0, 2.0)))
		draw_colored_polygon(pts, Color.WHITE)
		pts.append(pts[0])
		draw_polyline(pts, Ui.INK, 2.4, true)
		draw_string(Look.hand_font(), Vector2(68, 24), _what, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Ui.SOFT)
		draw_string(Ui.title_font(), Vector2(68, 48), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ui.INK)


## Someone talking: what they say in a speech bubble, beside it a moving
## portrait poking up out of a round frame (Portraits.live), and under it, on
## its own, what they're doing. Only words they say out loud go in the bubble.
class Says extends VBoxContainer:
	var who: Racer
	var _doing: Label
	var _vp: SubViewport
	var _line: Label
	var _pic: Control

	func _init(vp: SubViewport, color: Color) -> void:
		_vp = vp
		who = vp.get_node("Who")
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 2)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 20)
		add_child(row)
		_doing = Ui.note("", 17)
		_doing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_doing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(_doing)
		var bubble := PanelContainer.new()
		bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bubble.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bubble.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.pale(color), 20, 9, 4), 14, 8))
		bubble.draw.connect(func():   # (its little tail, toward whoever's talking)
			var y := bubble.size.y * 0.5
			var x := bubble.size.x
			HudParts.shape(bubble, PackedVector2Array([Vector2(x - 3, y - 11), Vector2(x + 15, y + 4), Vector2(x - 3, y + 11)]), Ui.INK)
			HudParts.shape(bubble, PackedVector2Array([Vector2(x - 6, y - 6), Vector2(x + 7, y + 3), Vector2(x - 6, y + 6)]), Ui.pale(color)))
		row.add_child(bubble)
		_line = Label.new()
		_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_line.add_theme_font_size_override("font_size", 19)
		bubble.add_child(_line)
		_pic = Control.new()
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.custom_minimum_size = Vector2(92, 92)
		_pic.draw.connect(func():
			var mid := Vector2(46, 50)
			_pic.draw_circle(mid, 41.0, Ui.INK, true, -1.0, true)
			_pic.draw_circle(mid, 36.0, Ui.hot(color), true, -1.0, true)
			_pic.draw_set_transform(mid)
			HudParts.face(_pic, _vp.get_texture(), 36.0, 86.0)
			_pic.draw_set_transform(Vector2.ZERO))
		row.add_child(_pic)

	## said: [their words, what they're doing] (Cups.rival_says).
	func say(said: Array) -> void:
		_line.text = said[0]
		_doing.text = said[1]
		_doing.visible = said[1] != ""

	## A big moment: the picture swells and sparkles fly out from behind it.
	func shine() -> void:
		var mid := _pic.size * 0.5
		_pic.pivot_offset = mid
		var tw := _pic.create_tween()
		tw.tween_property(_pic, "scale", Vector2.ONE * 1.28, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.9)
		tw.tween_property(_pic, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)
		for i in 12:
			var s := Label.new()
			s.text = "✨" if i % 3 else "💜"
			s.add_theme_font_size_override("font_size", 20 if i % 2 else 27)
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_pic.add_child(s)
			var half := s.get_combined_minimum_size() * 0.5
			var d := Vector2.from_angle(TAU * i / 12.0 + 0.2)
			s.position = mid + d * 30.0 - half
			var fly := s.create_tween().set_parallel()
			fly.tween_property(s, "position", mid + d * (62.0 + 16.0 * (i % 2)) - half, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			fly.tween_property(s, "modulate:a", 0.0, 0.5).set_delay(0.55)
			fly.chain().tween_callback(s.queue_free)

	## Stops (or starts) the moving picture: no work for it while it's out of sight.
	func run(on: bool) -> void:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		who.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## A dino's best time in a race beside the best anyone's run it in, and how
## far off it is.
class Times extends PanelContainer:
	var _mine: Array
	var _best: Array
	var _gap: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.INK, 20, 9, 0), 16, 6))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		add_child(row)
		_mine = _column(row, Ui.hot(Ui.MINT))
		_best = _column(row, Ui.hot(Ui.LEMON))
		_gap = Ui.note("", 16, Color.WHITE)
		_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_gap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_gap.size_flags_stretch_ratio = 1.1
		row.add_child(_gap)

	func _column(row: Control, c: Color) -> Array:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var head := Label.new()
		head.add_theme_font_size_override("font_size", 15)
		head.add_theme_color_override("font_color", Color("#cfc8da"))
		head.clip_text = true
		head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(head)
		var time := Ui.words("", 20, c)
		col.add_child(time)
		return [head, time]

	func show_times(d: DinoData, k: String) -> void:
		var mine := float(d.times.get(k, -1.0))
		var rec: Dictionary = Game.records.get(k, {})
		var best := float(rec.get("time", -1.0))
		_mine[0].text = "%s's best" % d.name
		_mine[1].text = HudParts.secs(mine)
		_best[0].text = "Overall best"
		_best[1].text = HudParts.secs(best)
		if best < 0.0:
			_gap.text = "No times yet. Set the first!"
		elif rec.get("id", "") == d.id:
			_gap.text = "%s holds the record! 🏆" % d.name
		elif mine < 0.0:
			_gap.text = "%s's time. Can %s beat it?" % [rec.get("who", "Somebody"), d.name]
		elif mine - best < 0.05:
			_gap.text = "Neck and neck with %s!" % rec.get("who", "the best")
		else:
			_gap.text = "%s is %.1f s ahead" % [rec.get("who", "Somebody"), mine - best]


## "21.4 s", or "1:05.2" for a minute or more.
static func secs(t: float) -> String:
	if t < 0.0:
		return "–"
	t = snappedf(t, 0.1)
	return "%.1f s" % t if t < 60.0 else "%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]


## A course at a glance: its pieces side by side in their skills' colors.
class Course extends Control:
	var parts := []           # [meters, color]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := minf(size.x, 520.0)
		var x := (size.x - w) * 0.5
		var h := 20.0
		draw_style_box(Ui.slant(Ui.INK, h), Rect2(x, 3, w, h))
		var all := 0.0
		for p in parts:
			all += p[0]
		var at := x + 7.0
		for p in parts:
			var l: float = (w - 14.0) * p[0] / all
			var k := (h - 8.0) * Ui.LEAN * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(at + k, 7), Vector2(at + l - 2.0 + k, 7), Vector2(at + l - 2.0 - k, h - 1.0), Vector2(at - k, h - 1.0)]), p[1])
			at += l


## How far along everyone is: a slanted track with a checkered end; your
## dino's face rides it.
class Track extends Control:
	var parts := []           # the course's pieces: [meters, color]
	var marks := []           # [0 to 1, color, is it you]
	var face: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var h := 16.0
		var y := size.y - h - 4.0
		var w := size.x
		draw_style_box(Ui.slant(Ui.INK, h), Rect2(0, y, w, h))
		var mine := 0.0
		for m in marks:
			if m[2]:
				mine = m[0]
		var a := 12.0
		var span := w - 40.0
		if not parts.is_empty():   # each piece in its skill's color, bright once you've run it
			var all := 0.0
			for p in parts:
				all += p[0]
			var from := 0.0
			for p in parts:
				var to: float = from + p[0] / all
				draw_rect(Rect2(a + span * from, y + 3, span * (to - from) - 1.5, h - 6.0), Color(p[1]).darkened(0.55))
				if mine > from:
					draw_rect(Rect2(a + span * from, y + 3, span * (minf(to, mine) - from) - 1.5, h - 6.0), Color(p[1]).lightened(0.15))
				from = to
		elif mine > 0.0:
			draw_style_box(Ui.slant(Ui.hot(Ui.MINT), h - 6.0), Rect2(3, y + 3, a + span * mine, h - 6.0))
		for r in 2:
			for c in 4:
				if (r + c) % 2 == 0:
					draw_rect(Rect2(w - 26.0 + c * 5.0 - r * 1.0, y + 3.0 + r * 5.0, 5, 5), Color.WHITE)
		for m in marks:
			if not m[2]:
				var at := Vector2(a + span * m[0], y + h * 0.5)
				draw_circle(at, 9.0, Ui.INK, true, -1.0, true)
				draw_circle(at, 6.5, Color(m[1]), true, -1.0, true)
		for m in marks:
			if m[2]:
				var at := Vector2(a + span * m[0], y + h * 0.5 - 4.0)
				draw_circle(at, 19.0, Ui.INK, true, -1.0, true)
				draw_circle(at, 16.0, Ui.hot(Ui.MINT), true, -1.0, true)
				if face:
					draw_set_transform(at)
					HudParts.face(self, face, 16.0, 37.0)
					draw_set_transform(Vector2.ZERO)


# ---- Little bars ----

## A slanted bar: black shell, bright fill, an optional word on it.
class Bar extends Control:
	var value := 0.0          # 0 to 1
	var color := Ui.BLUE
	var word := ""
	var paper := false        # white inside instead of black (for needs)
	var _v := -1.0
	var _was := []

	func _init(c := Ui.BLUE, h := 26.0, w := "", white := false) -> void:
		color = c
		word = w
		paper = white
		custom_minimum_size.y = h
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_v = value if _v < 0.0 else lerpf(_v, value, 1.0 - exp(-8.0 * delta))
		var now := [snappedf(_v, 0.002), size, color, word]
		if now != _was:
			_was = now
			queue_redraw()

	func _draw() -> void:
		var h := size.y
		var edge := maxf(2.0, h * 0.13)
		var r := Rect2(h * 0.12, 0, size.x - h * 0.24, h)
		draw_style_box(Ui.slant(Ui.INK, h), r)
		var inner := r.grow(-edge)
		if paper:
			draw_style_box(Ui.slant(Color.WHITE, inner.size.y), inner)
		if _v > 0.004:
			var f := inner
			f.size.x = maxf(inner.size.x * clampf(_v, 0.0, 1.0), inner.size.y * 0.9)
			draw_style_box(Ui.slant(Ui.hot(color), inner.size.y, 0 if paper else 2), f)
		if word != "":
			var px := int(h * 0.56)
			var at := Vector2(h * 0.62, h * 0.5 + px * 0.33)
			draw_string_outline(Ui.title_font(), at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(px * 0.5), Ui.INK)
			draw_string(Ui.title_font(), at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)


## The eight exp boxes, slanted.
class Pips extends Control:
	var on := 0
	var total := 8
	var color := Ui.BLUE
	var _was := []

	func _init(c := Ui.BLUE, n := 8, h := 9.0) -> void:
		color = c
		total = n
		custom_minimum_size.y = h
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		var now := [on, size, color, total]
		if now != _was:
			_was = now
			queue_redraw()

	func _draw() -> void:
		var gap := 3.0
		var w := (size.x - 6.0 - gap * (total - 1)) / total
		for i in total:
			var s := StyleBoxFlat.new()
			s.bg_color = Ui.hot(color) if i < on else Color.WHITE
			s.border_color = Ui.INK
			s.set_border_width_all(2)
			s.set_corner_radius_all(2)
			s.skew = Vector2(Ui.LEAN, 0)
			draw_style_box(s, Rect2(3.0 + i * (w + gap), 0, w, size.y))


# ---- Results ----

## A card over the game, in the menus' style: a black frame, a colored strip
## with its title (and maybe your dino's face), and a white page. What's
## said on it: fill(); its buttons go in `buttons`.
class Sheet extends PanelContainer:
	var title: Label
	var col: VBoxContainer          # the page: put your own things here…
	var said: VBoxContainer         # …what fill() writes…
	var buttons: HFlowContainer     # …and the buttons, last
	var face: Texture2D
	var _strip: Control
	var _color := Ui.hot(Ui.MINT)

	func _init() -> void:
		add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.INK, 28, 13, 0), 7, 7))
		var all := VBoxContainer.new()
		all.add_theme_constant_override("separation", 5)
		add_child(all)
		_strip = Control.new()
		_strip.custom_minimum_size = Vector2(0, 50)
		_strip.draw.connect(_draw_strip)
		_strip.resized.connect(_fit)
		all.add_child(_strip)
		title = Ui.heading("", 25)
		title.set_anchors_preset(Control.PRESET_FULL_RECT)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.clip_text = true
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_strip.add_child(title)
		var page := PanelContainer.new()
		var b := Ui.box(Ui.PAPER, 8, 8, 0)
		b.corner_radius_bottom_right = 22
		b.corner_radius_bottom_left = 8
		page.add_theme_stylebox_override("panel", Ui.pad(b, 14, 12))
		all.add_child(page)
		col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		page.add_child(col)
		said = VBoxContainer.new()
		said.add_theme_constant_override("separation", 9)
		col.add_child(said)
		buttons = HFlowContainer.new()
		buttons.alignment = FlowContainer.ALIGNMENT_CENTER
		buttons.add_theme_constant_override("h_separation", 12)
		buttons.add_theme_constant_override("v_separation", 8)
		col.add_child(buttons)

	## The strip's words (none: no strip) and color.
	func head(text: String, color: Color, who: Texture2D = null) -> void:
		title.text = text
		face = who
		_color = color
		_strip.visible = text != ""
		_fit()

	func _fit() -> void:   # (long names: smaller)
		var room := _strip.size.x - (150.0 if face else 30.0)
		var px := 25
		while px > 14 and room > 60.0 and Ui.title_font().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12.0 > room:
			px -= 1
		title.add_theme_font_size_override("font_size", px)
		title.add_theme_constant_override("outline_size", int(px * 0.42))
		_strip.queue_redraw()

	func _draw_strip() -> void:
		var r := Rect2(Vector2.ZERO, _strip.size)
		var b := Ui.box(_color, 21, 8, 0)
		b.corner_radius_bottom_left = 8
		b.corner_radius_bottom_right = 8
		_strip.draw_style_box(b, r)
		for i in 3:   # (slanted shines at the end, like the pills' lean)
			var x := r.size.x - 34.0 - i * 24.0
			var w := 12.0 - i * 3.0
			var pts := PackedVector2Array([Vector2(x + 9, 7), Vector2(x + 9 + w, 7), Vector2(x - 1 + w, r.size.y - 7), Vector2(x - 1, r.size.y - 7)])
			HudParts.shape(_strip, pts, Color(1, 1, 1, 0.38), 1.5)
		if face:
			_strip.draw_set_transform(Vector2(36, 27))
			_strip.draw_circle(Vector2.ZERO, 26.0, Ui.INK, true, -1.0, true)
			_strip.draw_circle(Vector2.ZERO, 22.0, Ui.pale(_color), true, -1.0, true)
			HudParts.face(_strip, face, 22.0, 52.0)
			_strip.draw_set_transform(Vector2.ZERO)

	## What to say, top to bottom: words (a line in the hand font),
	## {"tags": [[what, how much, color], …]} (black tags side by side),
	## {"news": words} (something opened or won, on a bright strip; "pic": with its picture) or
	## {"small": words} (a quieter line).
	func fill(items: Array) -> void:
		for c in said.get_children():
			said.remove_child(c)
			c.queue_free()
		said.visible = not items.is_empty()
		for it in items:
			if it is String:
				if it != "":
					said.add_child(_words(it, 20, Ui.INK))
			elif it.has("small"):
				said.add_child(_words(it.small, 17, Ui.SOFT))
			elif it.has("news"):
				for t in String(it.news).split("\n", false):
					said.add_child(_news(t, it.get("pic")))
			elif it.has("tags"):
				var row := HFlowContainer.new()
				row.alignment = FlowContainer.ALIGNMENT_CENTER
				row.add_theme_constant_override("h_separation", 8)
				row.add_theme_constant_override("v_separation", 6)
				for q in it.tags:
					row.add_child(_tag(q[0], q[1], q[2]))
				said.add_child(row)

	func _words(t: String, px: int, c: Color) -> Label:
		var l := Ui.note(t, px, c)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return l

	func _tag(what: String, much: String, c: Color) -> Control:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.INK, 16, 7, 0), 14, 4))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		p.add_child(row)
		if what == "coins":
			row.add_child(Coin.new(22.0))
		else:
			row.add_child(Ui.words(what, 14, Color("#cfc8da")))
		row.add_child(Ui.words(much, 21, c))
		return p

	func _news(t: String, pic: Texture2D = null) -> Control:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.LEMON, 16, 7, 3), 12, 5))
		if pic == null:
			p.add_child(_words(t, 19, Ui.INK))
			return p
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		p.add_child(row)
		var r := TextureRect.new()
		r.texture = pic
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		r.custom_minimum_size = Vector2(72, 72)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(r)
		var l := _words(t, 19, Ui.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		return p


## A stat's gain, for a Sheet's tags.
static func exp_tag(stat: String, n: int) -> Array:
	return [stat, "+%d" % n, Ui.hot(Ui.STAT_COLORS[stat])]
