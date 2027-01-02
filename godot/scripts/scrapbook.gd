class_name Scrapbook
extends CanvasLayer
## 📔 Your scrapbook: a sticker album that fills itself in as you play (what's
## in it, and how it gets there: scripts/book.gd). Four tabs: every kind of
## dino with what it can evolve into, the rivals who've signed it, plants
## grown from seed and your gardens, and photos of big moments. What you
## haven't found yet is a pale shape with a hint. New stickers slap on the
## first time you see them, and a full page has a prize waiting.
##
## It's one big drawing (`_paper`), made anew only when something changes;
## whatever can be tapped is noted in `_spots` as it's drawn. One open book on
## wide screens, a page at a time on phones held upright.
##
## Test: --scrapbook[=dinos|rivals|garden|memories[,page]] [--found=all|some].

const Tune := preload("res://scripts/tune.gd")

signal leave

const TABS := [["dinos", "Dinos", Ui.MINT], ["rivals", "Rivals", Ui.PINK], ["garden", "Garden", Ui.LEMON], ["memories", "Memories", Ui.BLUE]]
const KIND_COLORS := {"blob": Ui.MINT, "triceratops": Ui.PEACH, "flyno": Ui.PURPLE, "swim_dino": Ui.BLUE, "run_dino": Ui.LEMON}
const RIVAL_COLORS := [Ui.PEACH, Ui.PURPLE, Ui.LEMON, Ui.PINK, Ui.MINT, Ui.BLUE, Ui.PEACH, Ui.MINT]
const WOOD := Color("#e9c79c")
const SHEET := Color("#fffdf8")
const UNKNOWN := Color("#e6e0ec")
const SLAP_S := 0.42            # a new sticker slaps on in this many seconds…
const TURN_S := 0.30            # …and a page turns in this many

var garden: Node
var tab := "dinos"
var page := 0                   # which page of this tab

var _paper: Control
var _frame: HudParts.Frame
var _title: Label
var _leave: HudParts.StripButton
var _spots := []                # what can be tapped: [Rect2, what it does]
var _hover := -1
var _cache := {}
var _tall := false              # a phone held upright: one page at a time
var _short := false             # a phone on its side: less of everything
var _u := 1.0
var _built_for := Vector2.ZERO
var _t := 0.0
var _slaps := {}                # new stickers: id -> when it lands
var _turning := 0.0             # seconds left of a page turning
var _turn_way := 1
var _big := -1                  # the photo held up close
var _press := Vector2.INF


func setup(g: Node, start := "", at := 0) -> void:
	garden = g
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = Ui.theme()
	add_child(root)
	_paper = Control.new()
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.draw.connect(_draw_book)
	_paper.gui_input.connect(_touched)
	root.add_child(_paper)
	_frame = HudParts.Frame.new()
	root.add_child(_frame)
	_title = Ui.heading("Scrapbook", 32)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_title)
	_leave = Ui.confirm(HudParts.StripButton.new())
	_leave.pressed.connect(func():
		Sfx.play("close")
		leave.emit())
	root.add_child(_leave)
	Book.look()
	if start == "":   # (where there's something new to see)
		start = "dinos"
		for id in Game.book["new"]:
			start = _tab_of(id)
	if start == "dinos":
		at = at if at > 0 else _kind_to_show()
	_open(start, at)
	_layout()


## The tab a sticker's on.
static func _tab_of(id: String) -> String:
	if id.begins_with("rival_"):
		return "rivals"
	if id.ends_with(".webp"):
		return "memories"
	return "garden" if Book.PLANTS.any(func(p): return id.begins_with(p)) else "dinos"


## The newest kind of dino, or your chosen dino's own.
func _kind_to_show() -> int:
	for i in Book.KINDS.size():
		for id: String in Game.book["new"]:
			if id.begins_with(Book.KINDS[i]) or i == 0 and id == "baby":
				if not id.begins_with("blueberry"):
					return i
	var d: Dino = garden.chosen if garden and is_instance_valid(garden.chosen) else null
	return maxi(0, Book.KINDS.find(d.data.species)) if d else 0


func _open(to: String, at := 0) -> void:
	tab = to
	page = at
	_big = -1
	_frame.accent = Ui.hot(_color())
	_frame.say(_hello())
	_slaps.clear()
	_paper.queue_redraw()


func _color(of := "") -> Color:
	for t in TABS:
		if t[0] == (tab if of == "" else of):
			return t[2]
	return Ui.MINT


func _hello() -> String:
	if Book.ready(tab):
		return "This page is full! There's a prize for that. 🎁"
	var g := Book.goal(tab)
	match tab:
		"dinos" when g.id == "dinos" and g.have == 0: return "Every kind a baby can grow up to be has a page here."
		"dinos": return "%d of the five kinds found so far." % g.have if g.id == "dinos" else "%d of their %d evolutions found so far." % [g.have, g.of]
		"rivals": return "They sign your book when you beat them one-on-one."
		"garden": return "Everything you've grown from a seed."
	return "Big moments get their picture taken, all by themselves." if Game.book.photos.size() < 4 else "Look how little they were…"


func _pages() -> int:
	match tab:
		"dinos": return Book.KINDS.size()
		"garden": return 2 if _tall else 1
		"memories": return maxi(1, ceili(float(Game.book.photos.size()) / _per_page()))
	return 1


func _per_page() -> int:
	return 4 if _tall else 6


func _turn(by: int) -> void:
	var n := _pages()
	if n < 2:
		return
	page = wrapi(page + by, 0, n)
	_turning = TURN_S
	_turn_way = signi(by)
	_slaps.clear()
	Sfx.play("turn")
	_paper.queue_redraw()


func _step_tab(by: int) -> void:
	var i := 0
	while TABS[i][0] != tab:
		i += 1
	_pick_tab(TABS[wrapi(i + by, 0, TABS.size())][0], by)


func _pick_tab(to: String, way := 0) -> void:
	if to == tab and _big < 0:
		return
	if way == 0:
		var ids := TABS.map(func(t): return t[0])
		way = 1 if ids.find(to) > ids.find(tab) else -1
	_open(to, _kind_to_show() if to == "dinos" else 0)
	_turning = TURN_S
	_turn_way = way
	Sfx.play("turn")


# ---- Fitting the screen ----

func _process(delta: float) -> void:
	_t += delta
	_layout()
	var moving := _turning > 0.0 or Book.ready(tab)
	_turning = maxf(0.0, _turning - delta)
	for id in _slaps:
		if _t > _slaps[id] - 0.02 and _t - delta <= _slaps[id] + SLAP_S:
			moving = true
			if _t - delta <= _slaps[id] + SLAP_S * 0.45 and _t > _slaps[id] + SLAP_S * 0.45:
				Sfx.play("pop", randf_range(0.95, 1.2))
	if moving:
		_paper.queue_redraw()


func _layout() -> void:
	var sz := Screen.size()
	_frame.fit(sz)
	_u = _frame.u
	_tall = _frame.tall
	_short = not _tall and sz.y < 640.0
	_leave.set_to("back", "Garden", _u)
	var mid := _frame.strip_mid()
	_leave.position = Vector2(24.0 * _u if _tall else sz.x - 44.0 * _u - _leave.size.x, mid - _leave.size.y * 0.5)
	Ui.px(_title, int((26.0 if _tall else 32.0) * _u))
	_title.size = Vector2.ZERO
	_title.position = Vector2(sz.x - 28.0 * _u - _title.size.x if _tall else 52.0 * _u, mid - _title.size.y * 0.5)
	if sz != _built_for:
		_built_for = sz
		page = mini(page, _pages() - 1)
		_paper.queue_redraw()


# ---- Tapping ----

func _touched(e: InputEvent) -> void:
	if e is InputEventMouseMotion and not Screen.touch:
		var now := _spot_at(e.position)
		if now != _hover:
			_hover = now
			_paper.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if now >= 0 else Control.CURSOR_ARROW
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if e.pressed:
		_press = e.position
		return
	if _press == Vector2.INF:
		return
	var went: Vector2 = e.position - _press
	_press = Vector2.INF
	if absf(went.x) > 60.0 and absf(went.x) > absf(went.y) * 1.5 and _big < 0:   # (a swipe turns the page)
		_turn(1 if went.x < 0.0 else -1)
		return
	if went.length() > 30.0:
		return
	var at := _spot_at(e.position)
	if at >= 0:
		(_spots[at][1] as Callable).call()


func _spot_at(p: Vector2) -> int:
	for i in range(_spots.size() - 1, -1, -1):   # (the last drawn is on top)
		if (_spots[i][0] as Rect2).has_point(p):
			return i
	return -1


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		Sfx.play("close")
		if _big >= 0:
			_look_at(-1)
		else:
			leave.emit()
	elif e.is_action_pressed("ui_right") or e.is_action_pressed("ui_left"):
		var by := 1 if e.is_action_pressed("ui_right") else -1
		if _big >= 0:
			_look_at(wrapi(_big + by, 0, Game.book.photos.size()))
		elif _pages() > 1:
			_turn(by)
		else:
			_step_tab(by)
	elif e.is_action_pressed("ui_down"):
		_step_tab(1)
	elif e.is_action_pressed("ui_up"):
		_step_tab(-1)
	else:
		return
	get_viewport().set_input_as_handled()


func _look_at(i: int) -> void:
	_big = i
	_paper.queue_redraw()


func _prize() -> void:
	var said := Book.take_prize(tab)
	if said == "":
		return
	if said.begins_with("!"):
		Sfx.play("no")
		_frame.say(said.substr(1))
		return
	Sfx.play("cheer")
	Music.sting("well_done")
	_frame.say(said)
	_paper.queue_redraw()


# ---- Little drawing helpers ----

func _tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else Ui.blank()
	return _cache[path]


func _sticker(id: String, ghost := false) -> Texture2D:
	return _tex("res://art/ui/book/%s%s.webp" % [id, "_ghost" if ghost else ""])


## Words in the hand font (wrapped and as tall as they come out, if there's a width).
func _words(s: String, at: Vector2, px: float, c: Color, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var f := Look.hand_font()
	if w <= 0.0:
		_paper.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), c)
		return 0.0
	_paper.draw_multiline_string(f, at, s, align, w, int(px), -1, c)
	return f.get_multiline_string_size(s, align, w, int(px)).y


## …on one line, smaller if it has to be.
func _fitted(s: String, at: Vector2, px: float, c: Color, w: float) -> void:
	var f := Look.hand_font()
	px = minf(px, w * 100.0 / maxf(1.0, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x))
	_paper.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, int(px), c)


func _heading(s: String, at: Vector2, px: float, c: Color, w: float) -> void:
	var f := Ui.title_font()
	px = minf(px, w * 100.0 / maxf(1.0, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x))
	_paper.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, int(px), int(px * 0.34), Ui.INK)
	_paper.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, int(px), c)


func _box(r: Rect2, c: Color, round_ := 14.0, line := 0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(round_))
	s.set_border_width_all(line)
	s.border_color = Ui.INK
	s.anti_aliasing_size = 0.8
	_paper.draw_style_box(s, r)


func _straight() -> void:
	_paper.draw_set_transform(Vector2.ZERO)


func _put(t: Texture2D, mid: Vector2, fit: Vector2, c := Color.WHITE) -> void:   # (round its middle, as big as fits)
	var s := t.get_size() * minf(fit.x / t.get_width(), fit.y / t.get_height())
	_paper.draw_texture_rect(t, Rect2(mid - s * 0.5, s), false, c)


func _tape(mid: Vector2, w: float, a: float, c: Color) -> void:
	_paper.draw_set_transform(mid, a)
	_paper.draw_rect(Rect2(-w * 0.5, -w * 0.15, w, w * 0.30), Color(c, 0.78))
	for i in 3:
		_paper.draw_rect(Rect2(-w * 0.5 + w * (0.14 + 0.28 * i), -w * 0.15, w * 0.1, w * 0.30), Color(1, 1, 1, 0.3))
	_straight()


## How far a new sticker is from landing: 0 not there yet … 1 on the page. Seen now, it's not new any more.
func _landed(id: String) -> float:
	if id in Game.book["new"]:
		Game.book["new"].erase(id)
		var last := _t + TURN_S
		for o in _slaps.values():
			last = maxf(last, o + 0.16)
		_slaps[id] = last
	return clampf((_t - _slaps[id]) / SLAP_S, 0.0, 1.0) if _slaps.has(id) else 1.0


## One sticker: found, or only its shape.
func _entry(id: String, mid: Vector2, s: float, a: float) -> void:
	var k := _landed(id) if Book.has(id) else 0.0
	_paper.draw_set_transform(mid, a)
	if k < 1.0:
		_put(_sticker(id, true), Vector2.ZERO, Vector2(s, s) * 0.97)
		if not Book.has(id):
			var f := Ui.title_font()
			_paper.draw_string_outline(f, Vector2(-s * 0.5, s * 0.10), "?", HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.26), 8, Color.WHITE)
			_paper.draw_string(f, Vector2(-s * 0.5, s * 0.10), "?", HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.26), Color("#a397b3"))
	if k > 0.0:
		var high := pow(1.0 - minf(k / 0.45, 1.0), 2.0)   # (down it comes, and gives a little)
		var grow := 1.0 + 0.75 * high - (0.07 * sin(PI * (k - 0.45) / 0.55) if k > 0.45 else 0.0)
		_paper.draw_set_transform(mid, a + 0.35 * high, Vector2.ONE * grow)
		_put(_sticker(id, true), Vector2(3, 7) * (1.0 + 4.0 * high), Vector2(s, s) * 1.02, Color(0, 0, 0, 0.17))
		_put(_sticker(id), Vector2.ZERO, Vector2(s, s), Color(1, 1, 1, minf(1.0, k * 5.0)))
	_straight()


func _tag(s: String, mid: Vector2, px: float, c: Color) -> void:
	var f := Ui.title_font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x + px * 1.5
	var r := Rect2(mid - Vector2(w, px * 1.75) * 0.5, Vector2(w, px * 1.75))
	_box(r, c, px * 0.85, 3 if px > 13 else 2)
	_paper.draw_string(f, Vector2(r.position.x, mid.y + px * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, w, int(px), Ui.INK)


## How full this tab is, and what a full one wins (then: the button for it).
func _progress(r: Rect2) -> void:
	var g := Book.goal(tab)
	var f := Ui.title_font()
	var px := clampf(r.size.y * 0.36, 11.0, 17.0)
	var c := Ui.hot(_color())
	if Book.ready(tab):
		var beat := 0.5 + 0.5 * sin(_t * 5.0)
		_box(r.grow(2.0 * beat), c.lerp(Color.WHITE, 0.25 * beat), 16, 4)
		_fit_title("Take your prize: %s!" % g.prize.word, r, px * 1.1, Ui.INK)
		_spots.append([r, _prize])
		return
	_box(r, Ui.INK, 16)
	if Book.taken(g.id):
		_fit_title("Full page! You won %s" % g.prize.word, r, px, Color.WHITE)
		return
	var s := "%d of %d" % [g.have, g.of]
	_paper.draw_string(f, Vector2(r.position.x + 16, r.get_center().y + px * 0.38), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), Color.WHITE)
	var x := r.position.x + 26 + f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	var prize := "Full page: %s" % g.prize.icon if _tall or r.size.x < 380.0 else "Full page: %s %s" % [g.prize.word, g.prize.icon]
	if g.id == "evolved":
		prize = prize.replace("Full page", "All of them")
	var pw := Look.hand_font().get_string_size(prize, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 1.15)).x
	var w: float = (r.end.x - pw - 24 - x) / g.of
	var gap := minf(5.0, w * 0.3)
	for i in g.of:
		_box(Rect2(x + i * w, r.get_center().y - px * 0.42, w - gap, px * 0.84), c if i < g.have else Color("#4b4356"), minf(5.0, (w - gap) * 0.5))
	_words(prize, Vector2(r.end.x - pw - 14, r.get_center().y + px * 0.38), px * 1.15, Color.WHITE)


func _fit_title(s: String, r: Rect2, px: float, c: Color) -> void:
	var f := Ui.title_font()
	px = minf(px, (r.size.x - 24.0) * 100.0 / f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x)
	_paper.draw_string(f, Vector2(r.position.x, r.get_center().y + px * 0.38), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(px), c)


# ---- The book ----

func _draw_book() -> void:
	_spots.clear()
	_hover = -1
	var sz := Screen.size()
	var room := _frame.inside()
	var c := _color()
	# The table it lies on.
	_paper.draw_rect(Rect2(Vector2.ZERO, sz), WOOD)
	for i in int(sz.y / 92.0) + 2:
		_paper.draw_rect(Rect2(0, i * 92.0, sz.x, 3), WOOD.darkened(0.10))
		for k in 3:
			var y := i * 92.0 + 30 + 17 * k
			_paper.draw_line(Vector2(sz.x * (0.05 + 0.36 * k + 0.07 * (i % 3)), y), Vector2(sz.x * (0.24 + 0.36 * k + 0.07 * (i % 3)), y), WOOD.darkened(0.05), 3.0)
	# Its dividers, one for each part, behind the cover.
	var m := (10.0 if _tall else 50.0) * _u
	var th := (38.0 if _tall else (34.0 if _short else 46.0)) * _u
	var wide := minf(room.size.x - 2 * m, 1240.0)
	var book := Rect2(room.get_center().x - wide * 0.5, room.position.y + 12.0 * _u + th, wide, room.size.y - 26.0 * _u - th)
	if book.size.y > 760.0 and not _tall:
		book.position.y += (book.size.y - 760.0) * 0.5
		book.size.y = 760.0
	var tw := book.size.x * (1.0 if _tall else 0.66) / TABS.size()
	var tpx := 12.0 * _u if _tall else (13.0 if _short else 17.0 * _u)
	for i in TABS.size():
		var on: bool = TABS[i][0] == tab
		var r := Rect2(book.position.x + (4.0 if _tall else 34.0) + i * (tw - (2 if _tall else 0)), book.position.y - th + (0.0 if on else 8.0 * _u), tw - (4.0 if _tall else 8.0), th + 30)
		_box(r, Ui.hot(TABS[i][2]) if on else (TABS[i][2] as Color).lerp(Color.WHITE, 0.25), 14, 4)
		_paper.draw_string(Ui.title_font(), Vector2(r.position.x, r.position.y + th * 0.5 + tpx * 0.42), TABS[i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(tpx), Ui.INK)
		var news: bool = Book.ready(TABS[i][0]) or Game.book["new"].any(func(id): return _tab_of(id) == TABS[i][0])
		if news and not on:   # (something new in here)
			_paper.draw_circle(Vector2(r.end.x - 12, r.position.y + 6), 8.0, Ui.INK, true, -1, true)
			_paper.draw_circle(Vector2(r.end.x - 12, r.position.y + 6), 5.0, Ui.hot(Ui.PINK), true, -1, true)
		_spots.append([Rect2(r.position - Vector2(0, 6), Vector2(r.size.x, th + 6)), _pick_tab.bind(TABS[i][0])])
	_box(Rect2(book.position + Vector2(6, 9), book.size), Color(0, 0, 0, 0.18), 22)
	_box(book, Ui.hot(c), 22, 5)
	var inner := book.grow(-9.0 if _tall else -13.0)
	var half := inner.size.x * (1.0 if _tall else 0.5)
	for k in (1 if _tall else 2):
		for q in 3:   # (a few pages deep)
			_box(Rect2(inner.position.x + k * half + (q - 2) * (3 if k == 0 else -3), inner.position.y, half, inner.size.y), SHEET.darkened(0.06 * (2 - q)), 12)
		_dots(Rect2(inner.position.x + k * half, inner.position.y, half, inner.size.y), c)
	var L := Rect2(inner.position, Vector2(half, inner.size.y)).grow_individual(-20, -14, -26 if not _tall else -20, -14)
	var R := L
	if not _tall:
		R = Rect2(inner.position + Vector2(half, 0), Vector2(half, inner.size.y)).grow_individual(-26, -14, -20, -14)
		_spine(inner)
	# Turning on: at the book's sides, or along the bottom of a single page.
	var n := _pages()
	if n > 1 and not (_tall and tab == "dinos"):
		var d := (17.0 if _tall or _short else 21.0) * _u
		if _tall:
			L.size.y -= 44.0 * _u
			R = L
			var y := L.end.y + 24.0 * _u
			_arrow(Vector2(L.get_center().x - 62.0 * _u, y), d, -1)
			_arrow(Vector2(L.get_center().x + 62.0 * _u, y), d, 1)
			_fitted("%d of %d" % [page + 1, n], Vector2(L.get_center().x - 40.0 * _u, y + 6.0 * _u), 16.0 * _u, Ui.SOFT, 80.0 * _u)
		else:
			_arrow(Vector2(book.position.x - 1.0, book.get_center().y), d, -1)
			_arrow(Vector2(book.end.x + 1.0, book.get_center().y), d, 1)
	match tab:
		"dinos": _dinos(L, R)
		"rivals": _rivals(L, R)
		"garden": _garden_page(L, R)
		"memories": _memories(L, R)
	if _turning > 0.0:
		_turned_page(inner, half, c)
	if _big >= 0 and _big < Game.book.photos.size():
		_photo_up_close(sz)


func _dots(r: Rect2, c: Color) -> void:
	var tint := Ui.hot(c).lerp(Color.WHITE, 0.6)
	var pen := PackedVector2Array()
	for j in int(r.size.y / 24.0):
		for i in int(r.size.x / 24.0):
			var p := r.position + Vector2(i + 0.5, j + 0.5) * 24.0
			pen.append(p - Vector2(1.4, 0))
			pen.append(p + Vector2(1.4, 0))
	_paper.draw_multiline(pen, tint, 2.8)


func _spine(inner: Rect2) -> void:
	var x := inner.get_center().x
	for i in 9:
		_paper.draw_rect(Rect2(x - 18 + i * 2, inner.position.y, 36 - i * 4, inner.size.y), Color(0, 0, 0, 0.012))
	for i in 6:   # rings through both pages
		_box(Rect2(x - 20, inner.position.y + inner.size.y * (0.09 + 0.164 * i), 40, 11), Color("#e9e4f0"), 6, 3)


func _arrow(at: Vector2, r: float, way: int) -> void:
	_paper.draw_circle(at, r, Ui.INK, true, -1, true)
	var k := r * 0.36
	_paper.draw_polyline(PackedVector2Array([at + Vector2(-k * 0.55 * way, -k), at + Vector2(k * 0.55 * way, 0), at + Vector2(-k * 0.55 * way, k)]), Color.WHITE, r * 0.2, true)
	_spots.append([Rect2(at - Vector2(r, r) * 1.35, Vector2(r, r) * 2.7), _turn.bind(way)])


## A page on its way over: a blank sheet swinging across the spine.
func _turned_page(inner: Rect2, half: float, c: Color) -> void:
	var k := 1.0 - _turning / TURN_S
	k = k * k * (3.0 - 2.0 * k)
	if _tall:   # (it slides away)
		var x := -_turn_way * k * (inner.size.x + 20.0)
		var r := Rect2(inner.position.x + x, inner.position.y, inner.size.x, inner.size.y).intersection(inner)
		if r.size.x > 4.0:
			_box(r, SHEET, 12)
			_dots(r, c)
			_paper.draw_rect(Rect2(r.end.x - 4 if _turn_way > 0 else r.position.x, r.position.y, 4, r.size.y), Color(0, 0, 0, 0.12))
		return
	var w := half * cos(k * PI) * _turn_way
	var mid := inner.get_center().x
	var r := Rect2(minf(mid, mid + w), inner.position.y, absf(w), inner.size.y)
	_paper.draw_rect(Rect2(mid if _turn_way > 0 == (k < 0.5) else mid - half, inner.position.y, half, inner.size.y), Color(0, 0, 0, 0.06 * sin(k * PI)))
	_box(r, SHEET.darkened(0.10 * sin(k * PI)), 12)
	_spine(inner)


# ---- Dinos ----

func _dinos(L: Rect2, R: Rect2) -> void:
	var kind: String = Book.KINDS[page]
	var c: Color = KIND_COLORS[kind]
	var info: Dictionary = Tune.BOOK.KINDS[kind]
	var id := "baby" if kind == "blob" and not Book.has("blob") and Book.has("baby") else kind
	var known := Book.has(id)
	var title := ("Baby" if id == "baby" else String(Tune.SPECIES[kind].label)) if known else "???"
	var said: String = info.about if known else info.hint
	var who := Book.got(id)
	var first := ""
	if known and String(who.get("who", "")) != "":
		var day := Book.day(who.when)
		first = "%s was your first%s." % [who.who, ", on " + day if day != "" else ""]
	if _tall:
		_heading(title, L.position + Vector2(0, 26 * _u), 24 * _u, Ui.hot(c), L.size.x)
		var s := minf(L.size.x * 0.42, L.size.y * 0.21)
		_entry(id, Vector2(L.position.x + s * 0.52, L.position.y + 38 * _u + s * 0.5), s, -0.05)
		var x := L.position.x + s * 1.12
		_words(said + (" " + first if first != "" else ""), Vector2(x, L.position.y + 62 * _u), 15.5 * _u, Ui.INK, L.end.x - x)
		_four(kind, Rect2(L.position.x, L.position.y + 44 * _u + s, L.size.x, L.size.y - 44 * _u - s - 102 * _u), 12.5 * _u)
		_kinds(Rect2(L.position.x, L.end.y - 88 * _u, L.size.x, 44 * _u))
		_progress(Rect2(L.position.x, L.end.y - 36 * _u, L.size.x, 36 * _u))
		return
	var px := 20.0 if _short else 34.0
	_heading(title, L.position + Vector2(0, px * 1.15), px, Ui.hot(c), L.size.x)
	var s := minf(L.size.x * 0.66, L.size.y * (0.46 if _short else 0.52))
	_entry(id, Vector2(L.get_center().x, L.position.y + px * 1.6 + s * 0.5), s, -0.05)
	var y := L.position.y + px * 1.6 + s + (14 if _short else 30)
	_words(said + ("" if _short or first == "" else "\n" + first), Vector2(L.position.x, y), 14 if _short else 19, Ui.INK, L.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var kh := 34.0 if _short else 58.0
	_kinds(Rect2(L.position.x, L.end.y - kh, L.size.x, kh))
	var ph := 28.0 if _short else 42.0
	_four(kind, Rect2(R.position, R.size - Vector2(0, ph + 8)), 11.0 if _short else 15.0)
	_progress(Rect2(R.position.x, R.end.y - ph, R.size.x, ph))


## Its four second evolutions.
func _four(kind: String, r: Rect2, px: float) -> void:
	for i in 4:
		var stat: String = Book.TURNS[i]
		var id := "%s_%s" % [kind, stat]
		var found := Book.has(id)
		var under: String = Book.got(id).who if found else Tune.BOOK.TURNS[stat]
		var c := Ui.hot(Ui.STAT_COLORS[stat]) if found else UNKNOWN
		var ink := Ui.INK if found else Ui.SOFT
		var turn: float = [0.05, -0.04, -0.05, 0.05][i]
		var cell := Rect2(r.position + Vector2(i % 2, i / 2) * r.size * 0.5, r.size * 0.5)
		if _short:   # (beside their names)
			var s := minf(cell.size.x * 0.55, cell.size.y * 0.97)
			var x := cell.position.x + s
			_entry(id, Vector2(x - s * 0.5, cell.get_center().y), s, turn)
			_tag(stat, Vector2(x + (cell.size.x - s) * 0.5, cell.get_center().y - px), px, c)
			_words(under, Vector2(x, cell.get_center().y + px * 1.1), px * 1.15, ink, cell.size.x - s, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var s := minf(cell.size.x * 0.94, cell.size.y - px * (2.9 if _tall else 3.3))
		_entry(id, Vector2(cell.get_center().x, cell.position.y + 4 + s * 0.5), s, turn)
		var y := cell.position.y + s + px * 1.35
		_tag(stat, Vector2(cell.get_center().x, y), px, c)
		_fitted(under, Vector2(cell.position.x, y + px * 2.0), px * 1.15, ink, cell.size.x)


## The five kinds of dino: tap one to turn to its page.
func _kinds(r: Rect2) -> void:
	var d := r.size.y
	var n := Book.KINDS.size()
	var gap := minf(d * 0.32, (r.size.x - d * n) / (n - 1.0))
	var x := r.get_center().x - (d * n + gap * (n - 1)) * 0.5 + d * 0.5
	for i in n:
		var kind: String = Book.KINDS[i]
		var at := Vector2(x + i * (d + gap), r.get_center().y)
		_paper.draw_circle(at, d * 0.5, Ui.INK, true, -1, true)
		_paper.draw_circle(at, d * 0.5 - 3, Color.WHITE if i == page else Ui.pale(KIND_COLORS[kind]), true, -1, true)
		_put(_sticker(kind, not Book.has(kind)), at, Vector2(d, d) * 0.76)
		if i == page:
			_paper.draw_arc(at, d * 0.5 + 3, 0, TAU, 40, Ui.hot(KIND_COLORS[kind]), 4, true)
		else:
			_spots.append([Rect2(at - Vector2(d, d) * 0.55, Vector2(d, d) * 1.1), func(): _turn(i - page)])
		if Game.book["new"].any(func(id): return id.begins_with(kind) and id != kind and i != page):
			_paper.draw_circle(at + Vector2(d, -d) * 0.34, 7.0, Ui.INK, true, -1, true)
			_paper.draw_circle(at + Vector2(d, -d) * 0.34, 4.5, Ui.hot(Ui.PINK), true, -1, true)


# ---- Rivals ----

func _rivals(L: Rect2, R: Rect2) -> void:
	var ph := (34.0 * _u) if _tall else (28.0 if _short else 42.0)
	var px := 13.0 * _u if _tall else (11.0 if _short else 15.0)
	var hp := 24.0 * _u if _tall else (19.0 if _short else 30.0)
	for side in 2:
		var r := L if side == 0 else R
		if _tall:
			r = Rect2(L.position.x, L.position.y + side * (L.size.y - ph) * 0.5, L.size.x, (L.size.y - ph) * 0.5)
		_heading(["Rivals", "Top rivals"][side], r.position + Vector2(0, hp * 1.15), hp, [Ui.hot(Ui.PINK), Ui.hot(Ui.LEMON)][side], r.size.x)
		var g := Rect2(r.position + Vector2(0, hp * 1.5), r.size - Vector2(0, hp * 1.5 + (0.0 if _tall else ph + 8)))
		for i in 4:
			_rival(side * 4 + i, Rect2(g.position + Vector2(i % 2, i / 2) * g.size * 0.5, g.size * 0.5), px)
	_progress(Rect2(R.position.x, R.end.y - ph, R.size.x, ph))


func _rival(n: int, cell: Rect2, px: float) -> void:
	var who: String = Book.RIVALS[n]
	var id := "rival_" + who
	var s := minf(cell.size.x * 0.9, cell.size.y - px * 3.3)
	if _short:   # (beside their names)
		s = minf(cell.size.x * 0.5, cell.size.y * 0.96)
		_entry(id, Vector2(cell.position.x + s * 0.5, cell.get_center().y), s, 0.04)
		cell = Rect2(cell.position.x + s, cell.get_center().y - s - px * 1.9, cell.size.x - s, cell.size.y)
	else:
		_entry(id, Vector2(cell.get_center().x, cell.position.y + s * 0.5), s, [0.05, -0.05, -0.04, 0.04][n % 4])
	var under := Vector2(cell.position.x, cell.position.y + s + px * 3.1)
	if not Book.has(id):
		var told := _how(who)
		_tag(told[0], Vector2(cell.get_center().x, cell.position.y + s + px * 1.2), px, UNKNOWN)
		_fitted(told[1], under, px * 1.1, Ui.SOFT, cell.size.x)
		return
	# Signed, with a wobbly line under it.
	var f := Look.hand_font()
	var name_: String = Tune.CUPS.CAST[who].NAME
	var pen := (RIVAL_COLORS[n] as Color).darkened(0.45)
	_paper.draw_set_transform(Vector2(cell.get_center().x, cell.position.y + s + px * 1.2), -0.05)
	var w := f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 2.0)).x
	_paper.draw_string(f, Vector2(-w * 0.5, px * 0.4), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 2.0), pen)
	var line := PackedVector2Array()
	for q in 13:
		line.append(Vector2(-w * 0.55 + w * 1.1 * q / 12.0, px * 0.85 + sin(q * 1.25) * px * 0.16))
	_paper.draw_polyline(line, pen, 2.0, true)
	_straight()
	_fitted("“%s”" % Tune.BOOK.SIGNED[who], under, px * 1.1, Ui.SOFT, cell.size.x)


## A rival who hasn't signed yet: [who it is, if their races are open; how to get there].
func _how(who: String) -> Array:
	var all := Game.all_dinos()
	for l in Tune.CUPS.LEVELS:
		var rivals: Dictionary = l.get("rival", {})
		for ev in rivals:
			if rivals[ev] != who:
				continue
			if all.any(func(d): return Cups.cup_open(d, l.id, ev)):
				return [Tune.CUPS.CAST[who].NAME, "Beat %s once" % Tune.CUPS.CAST[who].NAME]
			var needs: Array = l.get("needs", [])
			if not needs.is_empty():   # (a top rival: after the other one, if you know them yet)
				return ["???", "After %s" % Cups.rival_name(needs[0], ev) if Book.has("rival_" + Cups.rival_id(needs[0], ev)) else "A top %s racer…" % Tune.CUPS.EVENTS[ev].label]
			return ["???", "After the first %s cup" % Tune.CUPS.EVENTS[ev].label]
	return ["???", ""]


# ---- The garden ----

func _garden_page(L: Rect2, R: Rect2) -> void:
	var ph := (34.0 * _u) if _tall else (28.0 if _short else 42.0)
	var hp := 24.0 * _u if _tall else (19.0 if _short else 30.0)
	if _tall:   # (two pages, both with how full it is)
		var bar := Rect2(L.position.x, L.end.y - ph, L.size.x, ph)
		var up := Rect2(L.position, L.size - Vector2(0, ph + 10))
		if page == 0:
			_seeds(up, hp)
		else:
			_places(up, hp)
		_progress(bar)
		return
	_seeds(L, hp)
	_places(Rect2(R.position, R.size - Vector2(0, ph + 8)), hp)
	_progress(Rect2(R.position.x, R.end.y - ph, R.size.x, ph))


func _seeds(r: Rect2, hp: float) -> void:
	_heading("Grown from seed", r.position + Vector2(0, hp * 1.15), hp, Ui.hot(Ui.MINT), r.size.x)
	var h := (r.size.y - hp * 1.6) / 4.0
	for j in 4:
		var plant: String = Book.PLANTS[j]
		var y := r.position.y + hp * 1.6 + j * h
		_box(Rect2(r.position.x, y, r.size.x, h - 8), [Color("#eafaf0"), Color("#eaf3fb"), Color("#fff1e6"), Color("#fdeaf0")][j], 14)
		var ids := Book.stages(plant)
		var have := ids.filter(func(s): return Book.has(Book.sticker(plant, s))).size()
		var note := "Seeds are in the Shop." if have == 0 else ("Still growing!" if have < ids.size() else "All the way up!")
		var name_: String = Tune.DECOR[plant].label
		var x0 := r.position.x + r.size.x * 0.30
		var top := 0.0
		if _tall:   # (its name on top, the stickers under it)
			var px := clampf(h * 0.15, 15.0, 19.0 * _u)
			_words(name_, Vector2(r.position.x + 14, y + px * 1.3), px, Ui.INK)
			var nw := Look.hand_font().get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 0.85)).x
			_words(note, Vector2(r.end.x - nw - 14, y + px * 1.3), px * 0.85, Ui.SOFT)
			x0 = r.position.x + 8
			top = px * 1.3
		else:
			var px := minf(h * 0.19, 20.0)
			_words(name_, Vector2(r.position.x + 12, y + h * 0.27), px, Ui.INK, r.size.x * 0.28)
			_words(note, Vector2(r.position.x + 12, y + h * 0.27 + px * 1.3), px * 0.78, Ui.SOFT, r.size.x * 0.25)
		var n := ids.size()
		var w := (r.end.x - x0 - 6) / 5.0
		for i in n:
			var k := 0.74 + 0.30 * i / (n - 1.0)
			_entry(Book.sticker(plant, ids[i]), Vector2(x0 + w * (i + 0.5 + (5 - n) * 0.5), y + top + (h - 8 - top) * 0.5), minf(w * 1.12, (h - top) * 0.9) * k, 0.04 * (1 if i % 2 else -1))


## Your gardens, and who lives there.
func _places(r: Rect2, hp: float) -> void:
	_heading("Places you've made", r.position + Vector2(0, hp * 1.15), hp, Ui.hot(Ui.LEMON), r.size.x)
	var area := Rect2(r.position + Vector2(0, hp * 1.6), r.size - Vector2(0, hp * 1.6))
	var cols := 2 if _tall else 3
	var rows := 3 if _tall else 2
	var ids: Array = Tune.GARDEN_ORDER
	for i in ids.size():
		var g: Dictionary = Game.gardens.get(ids[i], {"dinos": [], "decor": []})
		var in_row := mini(cols, ids.size() - (i / cols) * cols)   # (the last row's in the middle)
		var cw := area.size.x / cols
		var ch := area.size.y / rows
		var px := 17.0 * _u if _tall else (13.0 if _short else 18.0)
		var d := minf(cw * 0.86, ch - px * 3.0)
		var at := Vector2(area.position.x + (i % cols + 0.5 + (cols - in_row) * 0.5) * cw, area.position.y + (i / cols) * ch + d * 0.5 + 8)
		_paper.draw_set_transform(at, [0.04, -0.03, 0.05, -0.04, 0.03][i % 5])
		_paper.draw_rect(Rect2(-d * 0.5 + 3, -d * 0.5 + 6, d, d * 1.04), Color(Ui.INK, 0.18))
		_paper.draw_rect(Rect2(-d * 0.5, -d * 0.5, d, d * 1.04), Color.WHITE)
		var tx := _tex("res://art/ui/wheel/garden_%s.webp" % ids[i])
		var side := minf(tx.get_width(), tx.get_height())
		_paper.draw_texture_rect_region(tx, Rect2(-d * 0.45, -d * 0.45, d * 0.9, d * 0.9), Rect2((tx.get_size() - Vector2(side, side)) * 0.5, Vector2(side, side)))
		_straight()
		_tape(at + Vector2(0, -d * 0.5), d * 0.32, 0.1 - 0.05 * i, [Ui.MINT, Ui.LEMON, Ui.BLUE, Ui.PEACH, Ui.PURPLE][i % 5])
		var n: int = g.decor.size()
		var who: int = g.dinos.size()
		var x := at.x - cw * 0.5
		_fitted(Tune.GARDENS[ids[i]].label, Vector2(x, at.y + d * 0.54 + px * 1.15), px, Ui.INK, cw)
		_fitted("Nobody lives here yet" if who == 0 else "%d thing%s · %d dino%s" % [n, "" if n == 1 else "s", who, "" if who == 1 else "s"], Vector2(x, at.y + d * 0.54 + px * 2.1), px * 0.78, Ui.SOFT, cw)


# ---- Memories ----

const SPOTS := [Vector2(0.30, 0.27), Vector2(0.79, 0.33), Vector2(0.40, 0.77), Vector2(0.70, 0.27), Vector2(0.21, 0.33), Vector2(0.60, 0.77)]

func _memories(L: Rect2, R: Rect2) -> void:
	var px := 15.0 * _u if _tall else (12.0 if _short else 18.0)
	var n: int = Game.book.photos.size()
	var per := _per_page()
	if n == 0:
		_no_photos(L, px)
		return
	for i in per:
		var at := n - 1 - page * per - i   # (the newest first)
		if at < 0:
			break
		var r := L if _tall or i < 3 else R
		var d: float
		var mid: Vector2
		if _tall:
			d = minf(r.size.x * 0.47, r.size.y * 0.36)
			mid = r.position + Vector2(r.size.x * (0.25 + 0.5 * (i % 2)), r.size.y * (0.24 + 0.49 * (i / 2)) + (i % 2) * 20 * _u)
		else:
			d = minf(r.size.x * 0.5, r.size.y * 0.42) * (1.0 if i == 0 else 0.90)
			mid = r.position + SPOTS[i] * r.size
		_photo(at, mid, d, [-0.05, 0.06, 0.03, 0.05, -0.06, -0.03][i], px)
		_spots.append([Rect2(mid - Vector2(d * 0.5, d * 0.58), Vector2(d, d * 1.2)), _look_at.bind(at)])


func _photo(i: int, mid: Vector2, d: float, a: float, px: float) -> void:
	var p: Dictionary = Game.book.photos[i]
	var k := _landed(p.pic)
	if k <= 0.0:
		return
	var high := pow(1.0 - minf(k / 0.45, 1.0), 2.0)
	_paper.draw_set_transform(mid, a + 0.3 * high, Vector2.ONE * (1.0 + 0.6 * high))
	_paper.draw_rect(Rect2(-d * 0.5 + 4, -d * 0.58 + 7, d, d * 1.2), Color(Ui.INK, 0.2))
	_paper.draw_rect(Rect2(-d * 0.5, -d * 0.58, d, d * 1.2), Color.WHITE)
	var hole := Rect2(-d * 0.455, -d * 0.535, d * 0.91, d * 0.86)
	var t := Book.picture(p)
	if t:
		_paper.draw_texture_rect(t, hole, false)
	else:   # (its file got lost: the words are still there)
		_paper.draw_rect(hole, Ui.pale(Ui.BLUE))
		_paper.draw_string(Look.hand_font(), Vector2(hole.position.x, d * 0.02), "📷", HORIZONTAL_ALIGNMENT_CENTER, hole.size.x, int(d * 0.2))
	_fitted(p.say, Vector2(-d * 0.46, d * 0.45), px, Ui.INK, d * 0.92)
	_fitted(Book.day(p.when), Vector2(-d * 0.46, d * 0.56), px * 0.78, Ui.SOFT, d * 0.92)
	_paper.draw_set_transform(Vector2.ZERO)
	if k >= 0.45:
		_tape(mid + Vector2(0, -d * 0.58).rotated(a), d * 0.3, a + (0.12 if i % 2 else -0.1), TAPES[i % TAPES.size()])

const TAPES := [Ui.PINK, Ui.LEMON, Ui.MINT, Ui.BLUE, Ui.PURPLE, Ui.PEACH]


func _no_photos(r: Rect2, px: float) -> void:
	var d := minf(r.size.x * 0.6, r.size.y * 0.45)
	var mid := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.36)
	_paper.draw_set_transform(mid, -0.04)
	_paper.draw_rect(Rect2(-d * 0.5, -d * 0.45, d, d * 0.9), Color(Ui.INK, 0.05))
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:   # photo corners, waiting for one
		var q := Vector2(d * 0.5 * c.x, d * 0.45 * c.y)
		_paper.draw_colored_polygon(PackedVector2Array([q, q - Vector2(c.x * d * 0.15, 0), q - Vector2(0, c.y * d * 0.15)]), Color("#cfc6da"))
	_straight()
	_words("No photos yet. When something big happens, like a birthday or an egg hatching, its picture ends up in here by itself.", Vector2(r.position.x + r.size.x * 0.08, mid.y + d * 0.45 + px * 2.4), px, Ui.SOFT, r.size.x * 0.84, HORIZONTAL_ALIGNMENT_CENTER)


## One photo held up, over everything else. Tap anywhere to put it back.
func _photo_up_close(sz: Vector2) -> void:
	_paper.draw_rect(Rect2(Vector2.ZERO, sz), Color(Ui.INK, 0.62))
	var room := _frame.inside()
	var d := minf(room.size.x * 0.88, room.size.y / 1.2 * 0.92)
	_spots = [[Rect2(Vector2.ZERO, sz), _look_at.bind(-1)]]
	_photo(_big, room.get_center(), d, -0.015, clampf(d * 0.06, 15.0, 30.0))
