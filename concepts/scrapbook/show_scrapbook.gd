extends SceneTree
## Concept only: pictures of a scrapbook screen (nothing here works yet).
## godot --path godot --script <this file> --resolution 1280x720 -- --check [--dpr=2]
## with PAGE (dinos, rivals, garden, memories, dreams), STYLE (stickers, photos, journal) and OUT (the picture).

const HERE := "res://../concepts/scrapbook/"
const PAGES := [["dinos", "Dinos"], ["rivals", "Rivals"], ["garden", "Garden"], ["memories", "Memories"], ["dreams", "Dreams"]]
var U: GDScript
var P: GDScript
var page := OS.get_environment("PAGE")
var style := OS.get_environment("STYLE")
var frame: Control
var paper: Control
var title_f: Font
var hand: Font
var cache := {}
var book := Rect2()
var tall := false
var short := false
var u := 1.0
var f := 0
var C := {}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	U = load("res://scripts/ui.gd")
	P = load("res://scripts/hud_parts.gd")
	title_f = U.title_font()
	hand = load("res://scripts/look.gd").hand_font()
	style = "stickers" if style == "" else style
	C = {"nap": U.PURPLE, "true": U.LEMON, "ideas": U.PURPLE, "dinos": U.MINT, "rivals": U.PINK, "garden": U.LEMON, "memories": U.BLUE, "dreams": U.PURPLE}
	root.get_node("Game").coins = 1240
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	var layer := Control.new()
	layer.theme = U.theme()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(layer)
	paper = Control.new()
	paper.draw.connect(_draw)
	layer.add_child(paper)
	frame = P.Frame.new()
	layer.add_child(frame)
	frame.accent = U.hot(C[page])
	frame.visible = not page in ["nap", "true", "ideas"]
	var sz: Vector2 = root.get_node("Screen").size()
	frame.fit(sz)
	paper.size = sz
	tall = frame.tall
	short = not tall and sz.y < 640.0
	u = frame.u
	frame.say({"dinos": "Three of these five found so far!", "rivals": "They sign your book when you beat them.", "garden": "Everything you've ever grown.", "memories": "Look how little they were…", "dreams": "Some dreams take a while."}.get(page, ""))
	var t: Label = U.heading("Scrapbook", int((26.0 if tall else 32.0) * u))
	layer.add_child(t)
	t.visible = frame.visible
	var back = P.StripButton.new()
	back.visible = frame.visible
	layer.add_child(back)
	back.set_to("back", "Garden", u)
	for i in 3:
		await process_frame
	t.position = Vector2(sz.x - 28.0 * u - t.size.x if tall else 52.0 * u, frame.strip_mid() - t.size.y * 0.5)
	back.position = Vector2(24.0 * u if tall else sz.x - 44.0 * u - back.size.x, frame.strip_mid() - back.size.y * 0.5)
	for i in 50:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()


func pic(path: String) -> Texture2D:
	if not cache.has(path):
		var full := ProjectSettings.globalize_path("res://") + "../concepts/scrapbook/" + path
		var im := Image.load_from_file(full)
		im.generate_mipmaps()
		cache[path] = ImageTexture.create_from_image(im)
	return cache[path]


# ---- Little drawing helpers ----

func words(s: String, at: Vector2, px: float, c: Color, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> float:
	var fo := font if font else hand
	if w <= 0.0:
		paper.draw_string(fo, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), c)
		return 0.0
	paper.draw_multiline_string(fo, at, s, align, w, int(px), -1, c)
	return fo.get_multiline_string_size(s, align, w, int(px)).y


func big(s: String, at: Vector2, px: float, c: Color, w: float) -> void:
	var dark: Color = U.INK
	paper.draw_string_outline(title_f, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, int(px), int(px * 0.34), dark)
	paper.draw_string(title_f, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, int(px), c)


func box(r: Rect2, c: Color, round_ := 14, line := 0, edge := Color.BLACK) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(round_))
	s.set_border_width_all(line)
	s.border_color = U.INK if edge == Color.BLACK else edge
	s.anti_aliasing_size = 0.8
	paper.draw_style_box(s, r)


func turned(at: Vector2, a: float) -> void:
	paper.draw_set_transform(at, a)


func straight() -> void:
	paper.draw_set_transform(Vector2.ZERO)


func put(t: Texture2D, mid: Vector2, fit: Vector2, c := Color.WHITE) -> void:   # (round its middle, as big as fits)
	var k := minf(fit.x / t.get_width(), fit.y / t.get_height())
	var s := Vector2(t.get_width(), t.get_height()) * k
	paper.draw_texture_rect(t, Rect2(mid - s * 0.5, s), false, c)


func tape(mid: Vector2, w: float, a: float, c: Color) -> void:
	paper.draw_set_transform(mid, a)
	paper.draw_rect(Rect2(-w * 0.5, -w * 0.15, w, w * 0.30), Color(c, 0.78))
	for i in 3:
		paper.draw_rect(Rect2(-w * 0.5 + w * (0.14 + 0.28 * i), -w * 0.15, w * 0.1, w * 0.30), Color(1, 1, 1, 0.3))
	straight()


## One thing in the book, in this style: found (its picture) or not yet (its shadow).
func entry(id: String, mid: Vector2, s: float, a: float, found: bool, tint: Color) -> void:
	match style:
		"photos":
			s *= 0.90
			var w := s * 0.92
			var h := s * 1.02
			paper.draw_set_transform(mid, a)
			if found:
				paper.draw_rect(Rect2(-w * 0.5 + 4, -h * 0.5 + 6, w, h), Color(0, 0, 0, 0.22))
				paper.draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color("#fffdf7"))
				var inner := Rect2(-w * 0.44, -h * 0.45, w * 0.88, h * 0.78)
				paper.draw_rect(inner, U.pale(tint).lerp(tint, 0.35))
				paper.draw_circle(Vector2(0, inner.end.y - s * 0.10), s * 0.24, Color(1, 1, 1, 0.35))
				put(pic("photos/%s.png" % id) if FileAccess.file_exists(ProjectSettings.globalize_path("res://") + "../concepts/scrapbook/photos/%s.png" % id) else pic("cut/%s.png" % id), inner.get_center() + Vector2(0, s * 0.01), inner.size * 0.9)
				straight()
				tape(mid + Vector2(0, -h * 0.5).rotated(a), s * 0.34, a + 0.12, tint)
			else:
				var r := Rect2(-w * 0.44, -h * 0.45, w * 0.88, h * 0.86)
				paper.draw_rect(r, Color(1, 1, 1, 0.13))
				for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:   # photo corners, waiting for it
					var q: Vector2 = r.get_center() + r.size * 0.5 * c
					paper.draw_colored_polygon(PackedVector2Array([q, q - Vector2(c.x * s * 0.15, 0), q - Vector2(0, c.y * s * 0.15)]), Color("#4a3a33"))
				put(pic("cut/%s_shade.png" % id), Vector2.ZERO, Vector2(s, s) * 0.66, Color("#4a3a33", 0.5))
				straight()
		"journal":
			paper.draw_set_transform(mid, a * 0.5)
			if found:
				put(pic("cut/%s_shade.png" % id), Vector2(s * 0.03, s * 0.045), Vector2(s, s), Color(tint, 0.45))
				put(pic("photos/%s.png" % id) if FileAccess.file_exists(ProjectSettings.globalize_path("res://") + "../concepts/scrapbook/photos/%s.png" % id) else pic("cut/%s.png" % id), Vector2.ZERO, Vector2(s, s) * 0.92)
			else:
				put(pic("cut/%s_dash.png" % id), Vector2.ZERO, Vector2(s, s), Color("#6d6257"))
				words("?", Vector2(-s * 0.07, s * 0.13), s * 0.3, Color("#6d6257"))
			straight()
		_:
			paper.draw_set_transform(mid, a)
			if found:
				put(pic("cut/%s_shade.png" % id), Vector2(3, 7), Vector2(s, s) * 1.02, Color(U.INK, 0.20))
				put(pic("cut/%s.png" % id), Vector2.ZERO, Vector2(s, s))
			else:
				put(pic("cut/%s_shade.png" % id), Vector2.ZERO, Vector2(s, s) * 0.97, Color("#cfc6da"))
				put(pic("cut/%s_dash.png" % id), Vector2.ZERO, Vector2(s, s) * 0.97, Color("#a397b3"))
				paper.draw_string_outline(title_f, Vector2(-s * 0.5, s * 0.14), "?", HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.26), 8, Color.WHITE)
				paper.draw_string(title_f, Vector2(-s * 0.5, s * 0.14), "?", HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.26), Color("#a397b3"))
			straight()


func ink() -> Color:
	return Color("#fff3e2") if style == "photos" else U.INK


func soft() -> Color:
	return Color("#dcc3ab") if style == "photos" else (Color("#8a7a68") if style == "journal" else U.SOFT)


func tag(s: String, mid: Vector2, px: float, c: Color) -> void:
	var w := title_f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x + px * 1.5
	var r := Rect2(mid - Vector2(w, px * 1.75) * 0.5, Vector2(w, px * 1.75))
	box(r, c, px * 0.85, 3 if px > 13 else 2)
	paper.draw_string(title_f, Vector2(r.position.x, mid.y + px * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, w, int(px), U.INK)


## How full the page is, and what a full one wins.
func progress(r: Rect2, have: int, of: int, prize: String, c: Color) -> void:
	box(r, U.INK, 16)
	var px := clampf(r.size.y * 0.36, 11.0, 17.0)
	var s := "%d of %d" % [have, of]
	paper.draw_string(title_f, Vector2(r.position.x + 16, r.get_center().y + px * 0.38), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), Color.WHITE)
	var x := r.position.x + 26 + title_f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	var pw := hand.get_string_size(prize, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 1.15)).x
	var w := (r.end.x - pw - 24 - x) / of
	for i in of:
		box(Rect2(x + i * w, r.get_center().y - px * 0.42, w - 5, px * 0.84), U.hot(c) if i < have else Color("#4b4356"), 5)
	words(prize, Vector2(r.end.x - pw - 14, r.get_center().y + px * 0.38), px * 1.15, Color.WHITE)


# ---- The book ----

func _draw() -> void:
	var sz := paper.size
	if page in ["nap", "true", "ideas"]:
		call("_" + page, sz)
		return
	var room: Rect2 = frame.inside()
	var c: Color = C[page]
	# The table it lies on.
	var wood := Color("#e9c79c") if style != "photos" else Color("#8fb7a2")
	paper.draw_rect(Rect2(Vector2.ZERO, sz), wood)
	var plank := 92.0
	for i in int(sz.y / plank) + 2:
		paper.draw_rect(Rect2(0, i * plank, sz.x, 3), wood.darkened(0.10))
		for k in 3:
			paper.draw_line(Vector2(sz.x * (0.05 + 0.36 * k + 0.07 * (i % 3)), i * plank + 30 + 17 * k), Vector2(sz.x * (0.24 + 0.36 * k + 0.07 * (i % 3)), i * plank + 30 + 17 * k), wood.darkened(0.05), 3.0)
	var m := (10.0 if tall else 46.0) * u
	var tabh := (38.0 if tall else (34.0 if short else 46.0)) * u
	book = Rect2(room.position.x + m, room.position.y + 12.0 * u + tabh, room.size.x - 2 * m, room.size.y - 26.0 * u - tabh)
	var covers := {"stickers": U.hot(c), "photos": Color("#a5543f"), "journal": Color("#5f7f6b")}
	# Its dividers, one for each part.
	var tw := book.size.x * (1.0 if tall else 0.74) / PAGES.size()
	var tpx := 11.0 * u if tall else (13.0 if short else 17.0 * u)
	for i in PAGES.size():
		var on: bool = PAGES[i][0] == page
		var r := Rect2(book.position.x + (4.0 if tall else 34.0) + i * (tw - (2 if tall else 0)), book.position.y - tabh + (0.0 if on else 8.0 * u), tw - (4.0 if tall else 8.0), tabh + 30)
		box(r, U.hot(C[PAGES[i][0]]) if on else C[PAGES[i][0]].lerp(Color.WHITE, 0.25), 14, 4)
		paper.draw_string(title_f, Vector2(r.position.x, r.position.y + tabh * 0.5 + tpx * 0.42), PAGES[i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(tpx), U.INK)
	box(Rect2(book.position + Vector2(6, 9), book.size), Color(0, 0, 0, 0.18), 22)
	box(book, covers[style], 22, 5)
	var e := 9.0 if tall else 13.0
	var inner := book.grow(-e)
	var sheet: Color = {"stickers": Color("#fffdf8"), "photos": Color("#6f5346"), "journal": Color("#fbf1dc")}[style]
	var half := inner.size.x * (1.0 if tall else 0.5)
	for k in (1 if tall else 2):
		for q in 3:   # (a few pages deep)
			box(Rect2(inner.position.x + k * half + (q - 2) * (3 if k == 0 else -3), inner.position.y, half, inner.size.y), sheet.darkened(0.06 * (2 - q)), 12)
		_lined(Rect2(inner.position.x + k * half, inner.position.y, half, inner.size.y))
	if not tall:
		for i in 9:   # the fold
			paper.draw_rect(Rect2(inner.get_center().x - 18 + i * 2, inner.position.y, 36 - i * 4, inner.size.y), Color(0, 0, 0, 0.012 if style != "photos" else 0.03))
		for i in 6:   # rings through both pages
			var y := inner.position.y + inner.size.y * (0.09 + 0.164 * i)
			box(Rect2(inner.get_center().x - 20, y, 40, 11), Color("#e9e4f0"), 6, 3)
	var L := Rect2(inner.position, Vector2(half, inner.size.y)).grow_individual(-20, -14, -26 if not tall else -20, -14)
	var R := L
	if not tall:
		R = Rect2(inner.position + Vector2(half, 0), Vector2(half, inner.size.y)).grow_individual(-26, -14, -20, -14)
	match page:
		"dinos": _dinos(L, R)
		"rivals": _rivals(L, R)
		"garden": _garden(L, R)
		"memories": _memories(L, R)
		"dreams": _dreams(L, R)


func _lined(r: Rect2) -> void:
	match style:
		"stickers":
			var step := 24.0
			for j in int(r.size.y / step):
				for i in int(r.size.x / step):
					paper.draw_circle(r.position + Vector2(i + 0.5, j + 0.5) * step, 1.5, U.hot(C[page]).lerp(Color.WHITE, 0.45))
		"journal":
			var step := 26.0
			for j in range(2, int(r.size.y / step)):
				paper.draw_line(Vector2(r.position.x + 14, r.position.y + j * step), Vector2(r.end.x - 14, r.position.y + j * step), Color("#a8c4cf", 0.5), 1.5)


func _dinos(L: Rect2, R: Rect2) -> void:
	var s: float
	if tall:
		var h := L.size.y
		big("Triceratops", L.position + Vector2(0, 26 * u), 24 * u, U.hot(U.PEACH), L.size.x)
		s = minf(L.size.x * 0.42, h * 0.21)
		entry("triceratops", Vector2(L.position.x + s * 0.52, L.position.y + 38 * u + s * 0.5), s, -0.05, true, U.PEACH)
		var x := L.position.x + s * 1.12
		words("A baby that trains Power most grows into one. Bumble was your first, on January 1.", Vector2(x, L.position.y + 62 * u), 15.5 * u, ink(), L.end.x - x)
		R = Rect2(L.position.x, L.position.y + 44 * u + s, L.size.x, L.end.y - L.position.y - 44 * u - s - 102 * u)
		_four(R, 12.5 * u)
		_kinds(Rect2(L.position.x, L.end.y - 88 * u, L.size.x, 44 * u))
		progress(Rect2(L.position.x, L.end.y - 36 * u, L.size.x, 36 * u), 3, 5, "Full page: 🥚", U.MINT)
		return
	var px := 20.0 if short else 34.0
	big("Triceratops", L.position + Vector2(0, px * 1.15), px, U.hot(U.PEACH), L.size.x)
	s = minf(L.size.x * 0.66, L.size.y * (0.46 if short else 0.52))
	entry("triceratops", Vector2(L.get_center().x, L.position.y + px * 1.6 + s * 0.5), s, -0.05, true, U.PEACH)
	var y := L.position.y + px * 1.6 + s + (14 if short else 30)
	words("A baby that trains Power most grows into one." + ("" if short else "\nBumble was your first, on January 1."), Vector2(L.position.x, y), 14 if short else 19, ink(), L.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_kinds(Rect2(L.position.x, L.end.y - (34 if short else 58), L.size.x, 34 if short else 58))
	var ph := 28.0 if short else 42.0
	_four(Rect2(R.position, R.size - Vector2(0, ph + 8)), 11.0 if short else 15.0)
	progress(Rect2(R.position.x, R.end.y - ph, R.size.x, ph), 3, 5, "Full page: a Pearl egg 🥚", U.MINT)


## Its four second evolutions.
func _four(r: Rect2, px: float) -> void:
	var who := [["swim", "Swim", true, "Bumble"], ["fly", "Fly", false, "Loves a good breeze…"], ["run", "Run", true, "Biscuit"], ["power", "Power", false, "Never skips a tree…"]]
	for i in 4:
		var cell := Rect2(r.position + Vector2(i % 2, i / 2) * r.size * 0.5, r.size * 0.5)
		var s := minf(cell.size.x * 0.94, cell.size.y - px * (2.9 if tall else 3.3))
		var c: Color = U.STAT_COLORS[who[i][0]]
		if short:
			s = minf(cell.size.x * 0.55, cell.size.y * 0.97)
			entry("triceratops_" + who[i][0], Vector2(cell.position.x + s * 0.5, cell.get_center().y), s, [0.05, -0.04, -0.05, 0.05][i], who[i][2], c)
			tag(who[i][1], Vector2(cell.position.x + s + (cell.size.x - s) * 0.5, cell.get_center().y - px), px, U.hot(c) if who[i][2] else Color("#e6e0ec"))
			words(who[i][3], Vector2(cell.position.x + s, cell.get_center().y + px * 1.1), px * 1.15, soft() if not who[i][2] else ink(), cell.size.x - s, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		entry("triceratops_" + who[i][0], Vector2(cell.get_center().x, cell.position.y + 4 + s * 0.5), s, [0.05, -0.04, -0.05, 0.05][i], who[i][2], c)
		var y := cell.position.y + s + px * 1.35
		tag(who[i][1], Vector2(cell.get_center().x, y), px, U.hot(c) if who[i][2] else Color("#e6e0ec"))
		words(who[i][3], Vector2(cell.position.x, y + px * 2.0), px * 1.15, soft() if not who[i][2] else ink(), cell.size.x, HORIZONTAL_ALIGNMENT_CENTER)


## The five kinds of dino: tap one to turn to its page.
func _kinds(r: Rect2) -> void:
	var ids := ["blob", "triceratops", "flyno", "swim_dino", "run_dino"]
	var cols := [U.MINT, U.PEACH, U.PURPLE, U.BLUE, U.LEMON]
	var d := r.size.y
	var gap := minf(d * 0.32, (r.size.x - d * 5) / 4.0)
	var x := r.get_center().x - (d * 5 + gap * 4) * 0.5 + d * 0.5
	for i in 5:
		var at := Vector2(x + i * (d + gap), r.get_center().y)
		paper.draw_circle(at, d * 0.5, U.INK, true, -1, true)
		paper.draw_circle(at, d * 0.5 - 3, Color.WHITE if i == 1 else U.pale(cols[i]), true, -1, true)
		var known := i != 3
		if known:
			put(pic("photos/%s.png" % ids[i]), at, Vector2(d, d) * 0.72)
		else:
			put(pic("cut/%s_shade.png" % ids[i]), at, Vector2(d, d) * 0.72, Color("#a397b3"))
		if i == 1:
			paper.draw_arc(at, d * 0.5 + 3, 0, TAU, 40, U.hot(U.PEACH), 4, true)


func _rivals(L: Rect2, R: Rect2) -> void:
	var who := [["bramble", "Bramble", true, "…fine. You win.", U.PEACH], ["thistle", "Riff", true, "Lucky wind.", U.PURPLE], ["burr", "Burr", true, "Again! AGAIN!", U.LEMON], ["nettle", "Nettle", false, "Beat Nettle once", U.PINK],
		["holly", "Holly", true, "Well raced!", U.MINT], ["edelweiss", "Edelweiss", false, "After Riff", U.BLUE], ["teasel", "Teasel", false, "After Burr", U.PEACH], ["sundew", "Sundew", false, "After Nettle", U.MINT]]
	var ph := (34.0 * u) if tall else (28.0 if short else 42.0)
	var px := 13.0 * u if tall else (11.0 if short else 15.0)
	var hp := 24.0 * u if tall else (19.0 if short else 30.0)
	for side in 2:
		var r := L if side == 0 else R
		if tall:
			r = Rect2(L.position.x, L.position.y + side * (L.size.y - ph) * 0.5, L.size.x, (L.size.y - ph) * 0.5)
		big(["Rivals", "Top rivals"][side], r.position + Vector2(0, hp * 1.15), hp, [U.hot(U.PINK), U.hot(U.LEMON)][side], r.size.x)
		var g := Rect2(r.position + Vector2(0, hp * 1.5), r.size - Vector2(0, hp * 1.5 + (0.0 if tall else ph + 8)))
		for i in 4:
			var w: Array = who[side * 4 + i]
			var cell := Rect2(g.position + Vector2(i % 2, i / 2) * g.size * 0.5, g.size * 0.5)
			var s := minf(cell.size.x * 0.9, cell.size.y - px * 3.3)
			if short:   # (beside their names)
				s = minf(cell.size.x * 0.5, cell.size.y * 0.96)
				entry("rival_" + w[0], Vector2(cell.position.x + s * 0.5, cell.get_center().y), s, 0.04, w[2], w[4])
				cell = Rect2(cell.position.x + s, cell.get_center().y - s - px * 1.9, cell.size.x - s, cell.size.y)
			else:
				entry("rival_" + w[0], Vector2(cell.get_center().x, cell.position.y + s * 0.5), s, [0.05, -0.05, -0.04, 0.04][i], w[2], w[4])
			if w[2]:   # (signed)
				paper.draw_set_transform(Vector2(cell.get_center().x, cell.position.y + s + px * 1.2), -0.05)
				var n := String(w[1])
				var fw := hand.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 2.0)).x
				var pen: Color = Color(w[4]).darkened(0.45) if style != "photos" else Color(w[4])
				paper.draw_string(hand, Vector2(-fw * 0.5, px * 0.4), n, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * 2.0), pen)
				var line := PackedVector2Array()
				for q in 13:
					line.append(Vector2(-fw * 0.55 + fw * 1.1 * q / 12.0, px * 0.85 + sin(q * 1.25) * px * 0.16))
				paper.draw_polyline(line, pen, 2.0, true)
				straight()
				words("“%s”" % w[3], Vector2(cell.position.x, cell.position.y + s + px * 3.1), px * 1.1, soft(), cell.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				tag("???", Vector2(cell.get_center().x, cell.position.y + s + px * 1.2), px, Color("#e6e0ec"))
				words(w[3], Vector2(cell.position.x, cell.position.y + s + px * 3.1), px * 1.1, soft(), cell.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	progress(Rect2(R.position.x, R.end.y - ph, R.size.x, ph), 4, 8, "Full page: 🏆", U.PINK)


func _garden(L: Rect2, R: Rect2) -> void:
	var ph := 28.0 if short else 42.0
	var hp := 19.0 if short else 30.0
	big("Grown from seed", L.position + Vector2(0, hp * 1.15), hp, U.hot(U.MINT), L.size.x)
	var rows := [["apple_tree", "Apple tree", ["_seed", "_sprout", "_sapling", "_young", ""], 5, "Biscuit sang to it a lot."], ["blueberry_bush", "Blueberry bush", ["_seed", "_sprout", "_little", ""], 4, "The first one you planted."],
		["peach_tree", "Peach tree", ["_seed", "_sprout", "_sapling", "_young", ""], 2, "Still growing!"], ["raspberry_bush", "Raspberry bush", ["_seed", "_sprout", "_little", ""], 0, "Seeds are in the Shop."]]
	var h := (L.size.y - hp * 1.6) / 4.0
	for j in 4:
		var q: Array = rows[j]
		var y := L.position.y + hp * 1.6 + j * h
		box(Rect2(L.position.x, y, L.size.x, h - 8), [Color("#eafaf0"), Color("#eaf3fb"), Color("#fff1e6"), Color("#fdeaf0")][j], 14)
		words(q[1], Vector2(L.position.x + 12, y + h * 0.27), h * 0.19, U.INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
		words(q[4], Vector2(L.position.x + 12, y + h * 0.48), h * 0.145, U.SOFT, L.size.x * 0.25)
		var n: int = q[2].size()
		var x0 := L.position.x + L.size.x * 0.30
		var w := (L.end.x - x0 - 6) / 5.0
		for i in n:
			var k := 0.74 + 0.30 * i / (n - 1.0)
			entry(q[0] + q[2][i], Vector2(x0 + w * (i + 0.5 + (5 - n) * 0.5), y + (h - 8) * 0.5), minf(w * 1.12, h * 0.9) * k, 0.04 * (1 if i % 2 else -1), i < q[3], U.MINT)
	big("Places you've made", R.position + Vector2(0, hp * 1.15), hp, U.hot(U.LEMON), R.size.x)
	var g := [["orchard", "Orchard", "12 things · 4 dinos", true], ["beach", "Sunny Shores", "7 things · 2 dinos", true], ["frost", "Frosty Field", "3 things · 1 dino", true], ["hero", "Temple Terrace", "Nobody lives here yet", true], ["neon", "Neon Night", "Nobody lives here yet", true]]
	var area := Rect2(R.position + Vector2(0, hp * 1.6), R.size - Vector2(0, hp * 1.6 + ph + 8))
	for i in 5:
		var col := i % 3 if i < 3 else (i - 3) % 2
		var cw := area.size.x / 3.0
		var at := Vector2(area.position.x + (col + 0.5 + (0.0 if i < 3 else 0.5)) * cw, area.position.y + area.size.y * (0.19 if i < 3 else 0.69))
		var d := minf(cw * 0.86, area.size.y * 0.32)
		paper.draw_set_transform(at, [0.04, -0.03, 0.05, -0.04, 0.03][i])
		paper.draw_rect(Rect2(-d * 0.5 + 3, -d * 0.5 + 6, d, d * 1.08), Color(U.INK, 0.18))
		paper.draw_rect(Rect2(-d * 0.5, -d * 0.5, d, d * 1.08), Color.WHITE)
		var tp := "res://art/ui/wheel/garden_%s.webp" % g[i][0]
		if not cache.has(tp):
			cache[tp] = load(tp)
		var tx: Texture2D = cache[tp]
		var ts := tx.get_size()
		var ss := minf(ts.x, ts.y)
		paper.draw_texture_rect_region(tx, Rect2(-d * 0.45, -d * 0.45, d * 0.9, d * 0.9), Rect2((ts - Vector2(ss, ss)) * 0.5, Vector2(ss, ss)))
		straight()
		tape(at + Vector2(0, -d * 0.5), d * 0.32, 0.1 - 0.05 * i, [U.MINT, U.LEMON, U.BLUE, U.PEACH, U.PURPLE][i])
		words(g[i][1], at + Vector2(-cw * 0.5, d * 0.5 + (16 if short else 30)), 13 if short else 18, U.INK, cw, HORIZONTAL_ALIGNMENT_CENTER)
		words(g[i][2], at + Vector2(-cw * 0.5, d * 0.5 + (28 if short else 50)), 11 if short else 14, U.SOFT, cw, HORIZONTAL_ALIGNMENT_CENTER)
	progress(Rect2(R.position.x, R.end.y - ph, R.size.x, ph), 11, 18, "Full page: 🌱", U.LEMON)


func _memories(L: Rect2, R: Rect2) -> void:
	var px := 15.0 * u if tall else (12.0 if short else 18.0)
	var shots := [["huddle", "Everybody's noses!", "January 1"], ["birthday", "Bumble turns one", "January 3"], ["sing", "A song for the apple tree", "January 1"], ["castle", "First castle at Sunny Shores", "January 4"], ["nap", "All tired out", "January 2"], ["frost", "Matching hats", "January 5"]]
	var at_ := [Vector2(0.30, 0.27), Vector2(0.79, 0.33), Vector2(0.38, 0.77), Vector2(0.70, 0.27), Vector2(0.21, 0.33), Vector2(0.62, 0.77)]
	for side in (1 if tall else 2):
		var r := L if side == 0 else R
		for i in (4 if tall else 3):
			var q: Array = shots[side * 3 + i]
			var d: float = minf(r.size.x * 0.47, r.size.y * 0.36) if tall else minf(r.size.x * 0.5, r.size.y * 0.42) * (1.0 if i == 0 else 0.86)
			var at: Vector2 = r.position + (Vector2(r.size.x * (0.25 + 0.5 * (i % 2)), r.size.y * (0.22 + 0.48 * (i / 2)) + (i % 2) * 24 * u) if tall else at_[side * 3 + i] * r.size)
			var a: float = [-0.05, 0.06, 0.03, 0.05, -0.06, -0.03][side * 3 + i]
			paper.draw_set_transform(at, a)
			paper.draw_rect(Rect2(-d * 0.5 + 4, -d * 0.58 + 7, d, d * 1.2), Color(U.INK, 0.2))
			paper.draw_rect(Rect2(-d * 0.5, -d * 0.58, d, d * 1.2), Color.WHITE)
			paper.draw_texture_rect_region(pic("moments/%s.png" % q[0]), Rect2(-d * 0.455, -d * 0.535, d * 0.91, d * 0.86), Rect2(20, 60, 860, 812))
			var fit := minf(px, d * 0.92 / maxf(1.0, hand.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0))
			paper.draw_string(hand, Vector2(-d * 0.5, d * 0.45), q[1], HORIZONTAL_ALIGNMENT_CENTER, d, int(fit), U.INK)
			paper.draw_string(hand, Vector2(-d * 0.5, d * 0.56), q[2], HORIZONTAL_ALIGNMENT_CENTER, d, int(px * 0.78), U.SOFT)
			straight()
			tape(at + Vector2(0, -d * 0.58).rotated(a), d * 0.3, a + (0.12 if i % 2 else -0.1), [U.PINK, U.LEMON, U.MINT, U.BLUE, U.PURPLE, U.PEACH][side * 3 + i])


## A dream: a cloud with what it's about in it. bright: it came true.
func cloud(mid: Vector2, s: Vector2, c: Color, edge: Color, line := 4.0) -> void:
	var puffs := [[-0.33, 0.06, 0.30], [0.33, 0.06, 0.30], [-0.14, -0.14, 0.36], [0.17, -0.12, 0.34], [-0.10, 0.17, 0.30], [0.13, 0.18, 0.29], [0.0, 0.02, 0.38]]
	for pass_ in 2:
		for q in puffs:
			paper.draw_set_transform(mid + Vector2(q[0], q[1]) * s, 0.0, Vector2(s.x / s.y * 0.72, 1.0))
			paper.draw_circle(Vector2.ZERO, q[2] * s.y + (line if pass_ == 0 else 0.0), edge if pass_ == 0 else c, true, -1, true)
	straight()


func star(mid: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(mid + Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.5))
	paper.draw_colored_polygon(pts, c)
	pts.append(pts[0])
	paper.draw_polyline(pts, U.INK, maxf(2.0, r * 0.16), true)


func _dreams(L: Rect2, R: Rect2) -> void:
	var px := 15.0 * u if tall else (12.0 if short else 18.0)
	var hp := 24.0 * u if tall else (19.0 if short else 30.0)
	var ph := 34.0 * u if tall else (28.0 if short else 42.0)
	# The one you're helping with now.
	if tall:
		R = Rect2(L.position.x, L.position.y + L.size.y * 0.52, L.size.x, L.size.y * 0.48)
		L = Rect2(L.position, Vector2(L.size.x, L.size.y * 0.5))
	big("Pip's dream", L.position + Vector2(0, hp * 1.15), hp, U.hot(U.PURPLE), L.size.x)
	var steps := [["Swim in every garden's water", true], ["Win a swim race", true], ["Win the Beginner swim cup", false]]
	var sh := px * 2.3
	var low := L.end.y - sh * 3 - 6
	var pic_h := low - L.position.y - hp * 1.5
	var mid := Vector2(L.position.x + L.size.x * 0.62, L.position.y + hp * 1.5 + pic_h * (0.47 if tall else 0.40))
	var cs := Vector2(minf(L.size.x * 0.66, pic_h * (1.7 if tall else 1.25)), pic_h * (0.86 if tall else 0.70))
	cloud(mid, cs, Color("#f1e9ff"), U.INK, 4.0)
	entry("swim_dino", mid + Vector2(-cs.x * 0.02, cs.y * 0.02), cs.y * 0.74, 0.0, true, U.BLUE)
	star(mid + Vector2(cs.x * 0.27, -cs.y * 0.24), cs.y * 0.10, U.LEMON)
	star(mid + Vector2(-cs.x * 0.27, -cs.y * 0.16), cs.y * 0.07, U.LEMON)
	var ds := pic_h * 0.46
	entry("blob", Vector2(L.position.x + ds * 0.55, low - ds * 0.56), ds, -0.03, true, U.MINT)
	for q in [[0.98, 0.95, 0.045], [1.12, 1.10, 0.03]]:
		paper.draw_circle(Vector2(L.position.x + ds * q[0], low - ds * q[1]), pic_h * q[2] + 3, U.INK, true, -1, true)
		paper.draw_circle(Vector2(L.position.x + ds * q[0], low - ds * q[1]), pic_h * q[2], Color("#f1e9ff"), true, -1, true)
	if not tall:
		words("“To be the best swimmer in the whole pond.”", Vector2(L.position.x + ds * 1.12, low - px * 1.5), px * 1.05, ink(), L.end.x - L.position.x - ds * 1.12, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var y := low + 6 + i * sh
		box(Rect2(L.position.x, y, L.size.x, sh - 5), Color("#f3ecfb") if steps[i][1] else Color("#f6f4f8"), 12)
		var at := Vector2(L.position.x + sh * 0.55, y + (sh - 5) * 0.5)
		paper.draw_circle(at, sh * 0.29, U.INK, true, -1, true)
		paper.draw_circle(at, sh * 0.29 - 3, U.hot(U.MINT) if steps[i][1] else Color.WHITE, true, -1, true)
		if steps[i][1]:
			paper.draw_polyline(PackedVector2Array([at + Vector2(-0.12, 0.0) * sh, at + Vector2(-0.03, 0.10) * sh, at + Vector2(0.14, -0.10) * sh]), U.INK, maxf(2.5, sh * 0.08), true)
		words(steps[i][0], Vector2(L.position.x + sh * 1.15, at.y + px * 0.36), px, U.INK)
		if i == 2:
			paper.draw_string(hand, Vector2(L.end.x - 130 * (px / 18.0), at.y + px * 0.36), "3 of 5 races", HORIZONTAL_ALIGNMENT_RIGHT, 120 * (px / 18.0), int(px * 0.9), U.SOFT)
	# Everybody's.
	big("Everybody's dreams", R.position + Vector2(0, hp * 1.15), hp, U.hot(U.LEMON), R.size.x)
	var all := [["pearl", "Posy", "Best friends with someone", "Came true!", 1.0], ["flyno", "Kiwi", "Taste every kind of fruit", "4 of 7", 0.57], ["triceratops", "Biscuit", "Champion of the Colosseum", "1 of 4", 0.25],
		["run_dino", "Dash", "Catch 30 stars in Star Dash", "Best: 22", 0.73], ["baby", "Button", "Too little to say yet", "", 0.0], ["opal", "Mochi", "Grow a tree from a seed", "Came true!", 1.0]]
	var g := Rect2(R.position + Vector2(0, hp * 1.55), R.size - Vector2(0, hp * 1.55 + (0.0 if tall else ph + 6)))
	var cols := 3 if tall else 2
	var rows := 2 if tall else 3
	for i in 6:
		var w: Array = all[i]
		var cell := Rect2(g.position + Vector2(i % cols, i / cols) * g.size / Vector2(cols, rows), g.size / Vector2(cols, rows)).grow(-4)
		var yes: bool = w[4] >= 1.0
		box(cell, Color("#fff6d6") if yes else Color("#f5effc"), 16, 3 if yes else 0, U.hot(U.LEMON))
		if tall:
			entry(w[0], Vector2(cell.get_center().x, cell.position.y + cell.size.y * 0.30), cell.size.y * 0.5, 0.0, true, U.PURPLE)
			words(w[2], Vector2(cell.position.x + 3, cell.position.y + cell.size.y * 0.70), px * 0.78, U.INK, cell.size.x - 6, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var s := minf(cell.size.y * 0.86, cell.size.x * 0.40)
			entry(w[0], Vector2(cell.position.x + s * 0.55, cell.get_center().y), s, 0.0, true, U.PURPLE)
			var x := cell.position.x + s * 1.12
			words(w[1], Vector2(x, cell.position.y + px * 1.3), px * 1.1, U.INK)
			words(w[2], Vector2(x, cell.position.y + px * 2.45), px * 0.84, U.SOFT, cell.end.x - x - 4)
			if yes:
				words(w[3], Vector2(x, cell.end.y - px * 0.55), px * 0.9, Color("#b07a00"))
			elif w[3] != "":
				var bar := Rect2(x, cell.end.y - px * 1.15, cell.end.x - x - 12, px * 0.6)
				box(bar, U.INK, 6)
				box(Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4) * w[4], bar.size.y - 4)), U.hot(U.PURPLE), 4)
		if yes:
			star(Vector2(cell.end.x - 10, cell.position.y + 10), px * 0.7, U.LEMON)
	if not tall:
		progress(Rect2(R.position.x, R.end.y - ph, R.size.x, ph), 2, 6, "dreams came true ⭐", U.PURPLE)


# ---- Dreams in the garden ----

## Asleep: the dream floats over it, and that's how you find out.
func _nap(sz: Vector2) -> void:
	paper.draw_texture_rect(pic("moments/bg_nap.png"), Rect2(Vector2.ZERO, sz), false)
	var mid := sz * (Vector2(0.50, 0.335) if tall else Vector2(0.56, 0.335))
	var s := Vector2(sz.x * 0.86, sz.y * 0.27) if tall else Vector2(500, 285)
	for q in [[0.10, 0.60, 0.060], [0.13, 0.72, 0.038]] if not tall else [[0.02, 0.60, 0.060], [0.04, 0.70, 0.038]]:
		paper.draw_circle(mid + Vector2(q[0], q[1]) * s, s.y * q[2] + 4, U.INK, true, -1, true)
		paper.draw_circle(mid + Vector2(q[0], q[1]) * s, s.y * q[2], Color("#efe6ff"), true, -1, true)
	cloud(mid, s, Color("#efe6ff"), U.INK, 5.0)
	# In it: itself, as it would love to be.
	var w := s.y * 1.05
	var pool := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		pool.append(mid + Vector2(0, s.y * 0.20) + Vector2(cos(a) * w * 0.62, sin(a) * s.y * 0.15))
	paper.draw_colored_polygon(pool, U.hot(U.BLUE).lerp(Color.WHITE, 0.2))
	entry("swim_dino", mid + Vector2(-w * 0.10, s.y * 0.0), s.y * 0.60, 0.04, true, U.BLUE)
	for i in 3:
		var y := mid.y + s.y * (0.20 + 0.045 * i)
		paper.draw_arc(Vector2(mid.x - w * 0.34 + w * 0.30 * i, y), s.y * 0.05, PI * 1.1, PI * 1.9, 10, Color.WHITE, 3.0, true)
	paper.draw_string(hand, mid + Vector2(w * 0.26, s.y * 0.08), "🏆", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s.y * 0.27))
	star(mid + Vector2(-w * 0.50, -s.y * 0.18), s.y * 0.05, U.LEMON)
	star(mid + Vector2(w * 0.38, -s.y * 0.22), s.y * 0.06, U.LEMON)
	star(mid + Vector2(w * 0.10, -s.y * 0.36), s.y * 0.04, U.LEMON)


func _true(sz: Vector2) -> void:
	paper.draw_texture_rect(pic("moments/bg_true.png"), Rect2(Vector2.ZERO, sz), false)
	var k := (sz.x / 390.0) if tall else 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 110:   # confetti
		var at := Vector2(rng.randf_range(0.03, 0.97) * sz.x, rng.randf_range(0.10, 0.84) * sz.y)
		if absf(at.x - sz.x * 0.5) < sz.x * 0.16 and at.y > sz.y * 0.4:
			continue
		paper.draw_set_transform(at, rng.randf() * TAU)
		paper.draw_rect(Rect2(-6, -3.5, 12, 7), U.hot([U.PINK, U.LEMON, U.BLUE, U.MINT, U.PURPLE][i % 5]))
	straight()
	# The news, in the game's own kind of card.
	var w := sz.x * 0.9 if tall else 452.0
	var h := 250.0 * k if tall else 300.0
	var r := Rect2(Vector2(sz.x * 0.05, sz.y * 0.125) if tall else Vector2(sz.x - w - 42, 168), Vector2(w, h))
	box(Rect2(r.position + Vector2(0, 8), r.size), Color(0, 0, 0, 0.25), 26)
	box(r, U.INK, 26)
	var head := Rect2(r.position + Vector2(7, 7), Vector2(w - 14, 56 * k))
	box(head, U.hot(U.LEMON), 20)
	big("A dream came true!", Vector2(head.position.x, head.get_center().y + 11 * k), 24 * k, Color.WHITE, head.size.x)
	var body := Rect2(r.position.x + 7, head.end.y + 5, w - 14, r.end.y - head.end.y - 12)
	box(body, Color.WHITE, 16)
	var d := body.size.y * 0.80   # the photo that goes in the book
	var at := Vector2(body.position.x + d * 0.62, body.get_center().y + 2)
	paper.draw_set_transform(at, -0.06)
	paper.draw_rect(Rect2(-d * 0.5 + 3, -d * 0.55 + 6, d, d * 1.1), Color(U.INK, 0.2))
	paper.draw_rect(Rect2(-d * 0.5, -d * 0.55, d, d * 1.1), Color("#fff3c4"))
	paper.draw_rect(Rect2(-d * 0.45, -d * 0.50, d * 0.9, d * 0.80), U.hot(U.BLUE).lerp(Color.WHITE, 0.45))
	put(pic("photos/blob.png"), Vector2(0, -d * 0.10), Vector2(d, d) * 0.70)
	paper.draw_string(hand, Vector2(-d * 0.5, d * 0.46), "Pip, champion!", HORIZONTAL_ALIGNMENT_CENTER, d, int(d * 0.12), U.INK)
	straight()
	tape(at + Vector2(-d * 0.02, -d * 0.55), d * 0.3, 0.05, U.PINK)
	star(at + Vector2(d * 0.44, -d * 0.48), d * 0.11, U.LEMON)
	var x := at.x + d * 0.66
	var ww := body.end.x - x - 10
	words("Pip is the best swimmer in the whole pond.", Vector2(x, body.position.y + 32 * k), 17 * k, U.INK, ww)
	var y := body.position.y + (92 if tall else 100) * k
	for q in [["Swim grade up!", U.BLUE], ["A golden photo", U.LEMON], ["300 coins", U.PEACH]]:
		box(Rect2(x, y, ww, 27 * k), U.hot(q[1]).lerp(Color.WHITE, 0.55), 10)
		words(q[0], Vector2(x + 12 * k, y + 19 * k), 16 * k, U.INK)
		y += 31 * k


## What each personality might dream of.
func _ideas(sz: Vector2) -> void:
	paper.draw_rect(Rect2(Vector2.ZERO, sz), Color("#dccdf3"))
	for i in 60:
		paper.draw_circle(Vector2(fmod(i * 197.0, sz.x), fmod(i * 131.0, sz.y)), 3.0, Color(1, 1, 1, 0.5))
	big("What would they dream of?", Vector2(0, 62), 38, U.hot(U.PURPLE), sz.x)
	var all := [["pearl", "Friendly", U.PINK, ["Be somebody's best friend", "Dance with five friends at once"]], ["blob_swim", "Curious", U.BLUE, ["Live a while in every garden", "Taste every kind of fruit"]],
		["run_dino", "Playful", U.LEMON, ["Beat the best score in a minigame", "Fifty bounces on a trampoline"]], ["baby", "Shy", U.PURPLE, ["Trust you completely", "A quiet nest beside a friend's"]],
		["flyno", "Brave", U.PEACH, ["Win a cup", "Leap off the Waterfall Slide"]], ["triceratops_power", "Bossy", U.MINT, ["Champion of the Colosseum", "Wear the little crown"]]]
	var g := Rect2(38, 92, sz.x - 76, sz.y - 176)
	for i in 6:
		var q: Array = all[i]
		var cell := Rect2(g.position + Vector2(i % 3, i / 3) * g.size / Vector2(3, 2), g.size / Vector2(3, 2)).grow(-9)
		box(cell, Color.WHITE, 24, 4)
		entry(q[0], cell.position + Vector2(cell.size.x * 0.24, cell.size.y * 0.60), cell.size.y * 0.66, 0.0, true, q[2])
		tag(q[1], cell.position + Vector2(cell.size.x * 0.24, 28), 18, U.hot(q[2]))
		for k in 2:
			var mid := cell.position + Vector2(cell.size.x * 0.70, cell.size.y * (0.28 + 0.45 * k))
			var cs := Vector2(cell.size.x * 0.46, cell.size.y * 0.38)
			cloud(mid, cs, q[2].lerp(Color.WHITE, 0.62), U.INK, 3.0)
			var n: float = hand.get_multiline_string_size(q[3][k], HORIZONTAL_ALIGNMENT_CENTER, cs.x * 0.86, 16).y
			words(q[3][k], mid + Vector2(-cs.x * 0.43, -n * 0.5 + 16), 16, U.INK, cs.x * 0.86, HORIZONTAL_ALIGNMENT_CENTER)
	box(Rect2(47, sz.y - 76, sz.x - 94, 54), U.INK, 18)
	words("No time limit, and nothing happens if you leave it. Personality only makes some dreams likelier.", Vector2(60, sz.y - 43), 19, Color.WHITE, sz.x - 120, HORIZONTAL_ALIGNMENT_CENTER)
