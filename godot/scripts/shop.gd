class_name Shop
extends CanvasLayer
## The shop: a screen of its own (garden.open_shop). Tabs along the top for
## the kinds of things, a list to pick from, and a big card about whatever's
## picked, with the button that buys it. Decorations go into your things
## (Decorate), with "Place it now" to take one straight out to the garden;
## accessories are shown on your chosen dino, but only put on from its card. Up / down go through the list,
## left / right through the tabs, Enter buys and Esc leaves.
## Test: --shop[=eggs|treats|wear|use|decor].

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal leave

const TABS := [["eggs", "Eggs", Ui.LEMON], ["treats", "Treats", Ui.PINK], ["wear", "Accessories", Ui.PURPLE], ["use", "Plants & toys", Ui.MINT], ["decor", "Decorations", Ui.BLUE]]
const HELLO := {
	"eggs": "Fresh eggs! Who could be in there?", "treats": "Something tasty for somebody?", "wear": "One of each, while they last.",
	"use": "Things your dinos will love.", "decor": "Everything for a prettier garden."}
static var last_tab := "eggs"        # it opens where you left it

var garden: Node
var tab := "eggs"
var items: Array = []                # what's in this tab (see _stock); headings are {"head": words}
var picked := ""                     # the picked item's key
var _keep := {}                      # tab -> what was picked there
var _faces: Portraits
var _root: Control
var _back: Control
var _frame: HudParts.Frame
var _title: Label
var _leave: HudParts.StripButton
var _tabs: HFlowContainer
var _list: PanelContainer
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _card: PanelContainer
var _timer: Label                    # "New ones in 4:32"
var _restock := 0.0
var _beside := false                 # the card's picture is beside the words, not above them
var _built_for := Vector2.ZERO


func setup(g: Node, start := "") -> void:
	garden = g
	tab = start if start != "" else last_tab
	_faces = Portraits.new()
	add_child(_faces)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = Ui.theme()
	add_child(_root)
	_back = Control.new()
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_back)
	_root.add_child(_back)
	_tabs = HFlowContainer.new()
	_tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("h_separation", 4)
	_tabs.add_theme_constant_override("v_separation", 5)
	_root.add_child(_tabs)
	_list = PanelContainer.new()
	_list.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.PAPER, 26, 12, 5), 10, 10))
	_root.add_child(_list)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 5)
	_scroll.add_child(_rows)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Ui.INK, 28, 13, 0), 7, 7))
	_root.add_child(_card)
	_frame = HudParts.Frame.new()
	_root.add_child(_frame)
	_title = Ui.heading("Shop", 30)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	_leave = HudParts.StripButton.new()
	_leave.pressed.connect(func(): leave.emit())
	_root.add_child(_leave)
	Game.coins_changed.connect(_refresh)
	_layout()
	_open_tab(tab)


# ---- What's for sale ----

## The things in a tab, in order. Each: "key", "name", "pic" (a texture),
## "color", "price", "about", "buy" (what buying it does); and, where they
## apply, "have" (how many you've got), "done" (a word instead of its price:
## sold, or yours), "note" (why you can't have it now), "wear" (an accessory:
## shown on a dino), "wide" (a picture that fills the card) and "place" (a
## decoration to put in the garden).
func _stock(id: String) -> Array:
	match id:
		"eggs": return _egg_stock()
		"treats": return _treat_stock()
		"wear": return _wear_stock()
	return _garden_stock(id == "use")


func _egg_stock() -> Array:
	var out := [{"head": "On the shelf", "timer": true}]
	var stock := Game.shop_eggs()
	for i in stock.size():
		var e: Dictionary = stock[i]
		var f: Dictionary = Tune.EGGS.FINISHES[e.finish]
		var called := Eggs.color_name(e)
		if f.label != "":
			called = "%s %s" % [f.label, called.to_lower()]
		var words := Eggs.describe(e)
		words = "Somebody new, all curled up inside." if words == "an egg" else words.left(1).to_upper() + words.substr(1) + "!"
		if e.tummy != "":
			words += " Two-tone: its tummy is a different color from its body."
		var it := {"key": "egg%d" % i, "name": called + " egg" + Eggs.tummy_words(e), "pic": _faces.egg(e), "egg": e, "color": Ui.pale(Color(e.color)).lightened(0.25), "price": Eggs.price(e),
			"about": "%s It goes in the garden: tap it to rock it, and it hatches sooner." % words, "buy": _buy_egg.bind(e)}
		if e.finish != "plain":
			it["mark"] = f.icon
		if e.sold:
			it["done"] = "Sold"
		elif not Game.garden_has_room():
			it["note"] = "The garden's full (6 dinos and eggs)."
		out.append(it)
	return out


func _treat_stock() -> Array:
	var out := [{"head": "Special fruit"}]
	out.append(_fruit("heart", Tune.SHOP.HEART_PRICE, 1, "Pure love: lots of Affection and a burst of hearts. And maybe, one day, an egg…"))
	for look in Tune.DRAGON.LOOKS:
		out.append(_fruit("dragon_" + look, Tune.DRAGON.PRICE, 1, "Grows a dino into a %s, a little with each one." % String(Tune.DRAGON.LOOKS[look].label).to_lower()))
	out.append({"head": "Dye fruit"})
	for dye in Tune.DYE.ORDER:
		out.append(_fruit("dye_" + dye, Tune.DYE.BUNDLE_PRICE, Tune.DYE.BUNDLE, "%d in a bundle. Each one nudges a dino's color a little toward %s. Contains artificial colors. Enjoy in moderation." % [Tune.DYE.BUNDLE, dye]))
	return out


func _fruit(fid: String, price: int, n: int, about: String) -> Dictionary:
	var called: String = Tune.FRUITS[fid].label
	return {"key": fid, "name": called.left(1).to_upper() + called.substr(1) + (" ×%d" % n if n > 1 else ""),
		"pic": load("res://art/fruit/%s.png" % fid), "color": garden.hud._fruit_color(fid), "price": price, "about": about, "have": int(Game.basket.get(fid, 0)),
		"buy": func():
			Game.add_fruit(fid, n)
			_thanks("%s in the basket. 🧺" % ("%d %s are" % [n, Tune.FRUITS[fid].plural] if n > 1 else "The %s is" % called))}


func _wear_stock() -> Array:
	var out := [{"head": "In today", "timer": true}]
	for e in Game.shop_gear():
		var id: String = e.it
		if not Tune.ACCESSORIES.has(Gear.kind_of(id)) or Tune.ACCESSORIES[Gear.kind_of(id)].get("prize", false):   # (prizes are never for sale)
			continue
		var info: Dictionary = Tune.ACCESSORIES[Gear.kind_of(id)]
		var shade := Gear.color_label(id)
		var it := {"key": id, "name": "%s %s" % [shade.left(1).to_upper() + shade.substr(1), String(info.label).to_lower()], "pic": _faces.gear(id),
			"color": Ui.pale(Gear.color_of(id).lightened(0.2)), "price": int(info.price), "about": info.about,
			"wear": id, "buy": _buy_gear.bind(e)}
		if e.sold or Game.wardrobe.has(id):
			it["done"] = "Yours!"
		out.append(it)
	if out.size() == 1:
		out[0] = {"head": "You own every accessory in every color. Wow!"}
	return out


## Decorations: the ones dinos use (plants, nests, toys, and each garden's
## race track), or the ones that are just to look at, this garden's own first.
func _garden_stock(used: bool) -> Array:
	var out := []
	var ids := Tune.DECOR.keys().filter(func(id): return not Tune.DECOR[id].get("scenery", false) and not Tune.DECOR[id].get("prize", false) and Decor.used(Tune.DECOR[id]) == used)
	var here := func(g: String) -> Array: return ids.filter(func(id): return Tune.DECOR[id].get("garden", "") == g)
	var add := func(head: String, list: Array) -> void:
		if not list.is_empty():
			out.append({"head": head})
			for id in list:
				out.append(_thing(id))
	if used:
		add.call("Seeds to plant", ids.filter(func(id): return Tune.DECOR[id].has("plant")))
		add.call("Toys and beds", ids.filter(func(id): return not Tune.DECOR[id].has("plant")))
		out.append({"head": "Race tracks"})
		for gid in _gardens():
			if Tune.PRACTICE.PRICE.has(gid):
				out.append(_track(gid))
		return out
	add.call("For %s" % _garden_name(Game.garden_id), here.call(Game.garden_id))
	add.call("For anywhere", here.call(""))
	for gid in _gardens():
		if gid != Game.garden_id:
			add.call("For %s" % _garden_name(gid), here.call(gid))
	return out


func _gardens() -> Array:   # (this one first)
	var out := [Game.garden_id]
	for g in Tune.GARDENS:
		if g != Game.garden_id:
			out.append(g)
	return out


func _garden_name(gid: String) -> String:
	return ("the " if Tune.GARDENS[gid].get("the", false) else "") + String(Tune.GARDENS[gid].label)


func _mine(kind: String) -> Array:
	return garden.stored(kind)


func _thing(id: String) -> Dictionary:
	var info: Dictionary = Tune.DECOR[id]
	var kind := Plant.for_sale(id)   # (a fruit tree or bush: its seed)
	var called := Plant.called(kind)
	return {"key": kind, "name": called, "pic": Ui.thing_pic(kind, Game.garden_id), "color": Hud.GARDEN_COLORS.get(info.get("garden", ""), Ui.MINT), "price": int(info.price),
		"about": Plant.about(kind), "have": _mine(kind).size(), "place": kind,
		"buy": func():
			Game.storage.append(Plant.fresh(kind))
			_thanks("The %s is yours! %s it now, or later from Decorate." % [called.to_lower(), "Plant" if info.has("plant") else "Place"])}


func _track(gid: String) -> Dictionary:
	var it := {"key": "track_" + gid, "name": "%s race track" % String(Tune.GARDENS[gid].label), "pic": load("res://art/ui/things/race_track_%s.webp" % gid), "wide": true,
		"color": Hud.GARDEN_COLORS.get(gid, Ui.MINT), "price": int(Tune.PRACTICE.PRICE[gid]),
		"about": "Laps, rings, a pool and a sparring mat, on %s's front lawn. Dinos train on it by themselves, too." % _garden_name(gid), "buy": _buy_track.bind(gid)}
	if Game.has_track(gid):
		it["done"] = "Yours!"
	elif gid == Game.garden_id and garden.cocoon_busy():
		it["note"] = "Wait for the cocoon to open first. 💙"
	return it


# ---- Buying ----

func _item() -> Dictionary:
	for it in items:
		if picked != "" and it.get("key", "") == picked:
			return it
	return {}


func _buy() -> void:
	var it := _item()
	if it.is_empty() or it.has("done"):
		return
	if it.has("note"):
		_no(it.note)
		return
	if Game.coins < int(it.price):
		_no("That's %d more coins than you have. 🪙" % (int(it.price) - Game.coins))
		return
	Game.coins -= int(it.price)
	it.buy.call()
	Game.coins_changed.emit()   # (everything's drawn again with what's changed)
	Game.save_game()


func _no(why: String) -> void:
	_frame.say(why)
	Sfx.play("no")


func _thanks(words: String) -> void:
	_frame.say(words)
	Sfx.play("coin")


func _buy_egg(e: Dictionary) -> void:
	var egg := e.duplicate()
	egg.erase("sold")
	e.sold = true
	Game.add_egg(egg)
	_thanks("It's waiting in the garden! Tap it to rock it. 🥚")


func _buy_gear(e: Dictionary) -> void:
	var id: String = e.it
	Game.wardrobe.append(id)
	e.sold = true
	var called := Gear.label(id)   # (nobody puts it on by themselves: dressing up is the player's to do)
	_thanks("The %s %s yours! Dress somebody up from their card (Wear)." % [called, "are" if called.ends_with("s") else "is"])


func _buy_track(gid: String) -> void:
	_thanks("%s has a race track now! 🏁 Go and see it (menu: Gardens)." % String(Tune.GARDENS[gid].label))
	if gid == Game.garden_id:   # (the garden's built again with it: off we go to look)
		leave.emit.call_deferred()
		Game.buy_track.call_deferred(gid)
	else:
		Game.buy_track(gid)


## Off to the garden to put one down.
func _place() -> void:
	var id: String = _item().get("place", "")
	if _mine(id).is_empty():
		return
	leave.emit()
	garden.hud.place_now(id)


# ---- The list ----

func _open_tab(id: String) -> void:
	if picked != "":
		_keep[tab] = picked
	tab = id
	last_tab = id
	_frame.say(HELLO[id])
	_frame.accent = Ui.hot(_tab_color())
	_back.queue_redraw()
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for q in TABS:
		var on: bool = q[0] == tab
		var b := Ui.pill(q[1], Ui.hot(q[2]) if on else Ui.PAPER, _tab_px())
		b.name = "Tab_" + q[0]
		b.custom_minimum_size.y = _tab_px() * 2.9
		b.set_meta("quiet", true)
		b.pressed.connect(func():
			if q[0] != tab:
				Sfx.play("open")
				_open_tab(q[0]))
		_tabs.add_child(b)
	items = _stock(tab)
	_restock = float(Game.shop.restock_at)
	picked = _keep.get(tab, "")
	if _item().is_empty():
		picked = ""
		for it in items:
			if it.has("key"):
				picked = it.key
				break
	_fill_list()
	_fill_card()
	_scroll.scroll_vertical = 0
	_show_row()


func _tab_color() -> Color:
	for q in TABS:
		if q[0] == tab:
			return q[2]
	return Ui.LEMON


func _tab_px() -> int:
	return 14 if _frame.tall or Screen.size().y < 560.0 else 17


## Prices, sold signs and how many you have, after buying something.
func _refresh() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	items = _stock(tab)
	_fill_list()
	_fill_card()


func _fill_list() -> void:
	_timer = null
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for it in items:
		if it.has("head"):
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_rows.add_child(line)
			var l := Ui.words(it.head, 14, Ui.SOFT)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_child(l)
			if it.get("timer", false):
				_timer = Ui.note("", 15)
				_timer.autowrap_mode = TextServer.AUTOWRAP_OFF
				line.add_child(_timer)
		else:
			_rows.add_child(_row(it))


func _row(it: Dictionary) -> Button:
	var on: bool = it.key == picked
	var off: bool = it.has("done")
	var b := Button.new()
	b.name = "Row_" + String(it.key).validate_node_name()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # (so a finger can drag the list)
	b.custom_minimum_size.y = 58
	b.set_meta("quiet", true)
	var c := _tab_color()
	var looks := {"normal": Color("#f4f0f7"), "hover": c.lightened(0.55), "pressed": c}
	for st in looks:
		b.add_theme_stylebox_override(st, Ui.box(Ui.hot(c) if on else looks[st], 20, 9, 4 if on else 0))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var pic := _pic(it, 5.0)
	pic.custom_minimum_size = Vector2(54, 44)
	row.add_child(pic)
	var called := Ui.words(it.name, 15)
	called.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	called.max_lines_visible = 2
	called.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	called.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	called.size_flags_vertical = Control.SIZE_FILL
	called.mouse_filter = Control.MOUSE_FILTER_IGNORE
	called.add_theme_constant_override("line_spacing", -3)
	row.add_child(called)
	if int(it.get("have", 0)) > 0:
		var n := Ui.words("×%d" % it.have, 13, Ui.INK if on else Ui.SOFT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(n)
	row.add_child(_tag(it))
	b.pressed.connect(_pick.bind(it.key))
	return b


func _tag(it: Dictionary) -> Control:
	var off: bool = it.has("done")
	var tag := Ui.price_tag(-1 if off else int(it.price), it.get("done", ""), off or Game.coins < int(it.price))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tag


## A thing's picture on its colored panel.
func _pic(it: Dictionary, edge: float) -> PanelContainer:
	var wide: bool = it.has("wide")
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW if wide else CanvasItem.CLIP_CHILDREN_DISABLED
	var gap := 0.0 if wide else edge
	p.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Color(it.color).lightened(0.35), 16, 7, 0), gap, gap))
	var t := TextureRect.new()
	t.texture = it.pic
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if wide else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(t)
	if it.has("mark"):
		p.add_child(_mark(it.mark, 16))
	return p


## A little sign in a picture's corner (a Pearl egg's 🐚).
func _mark(sign: String, px: int) -> Label:
	var l := Label.new()
	l.text = sign
	l.add_theme_font_size_override("font_size", px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pick(key: String) -> void:
	if key == picked:
		return
	picked = key
	Sfx.play("tick")
	_fill_list()
	_fill_card()
	_show_row()


## Up or down the list.
func _step(by: int) -> void:
	var keys := items.filter(func(it): return it.has("key")).map(func(it): return it.key)
	if not keys.is_empty():
		_pick(keys[clampi(keys.find(picked) + by, 0, keys.size() - 1)])


func _step_tab(by: int) -> void:
	var ids := TABS.map(func(q): return q[0])
	Sfx.play("open")
	_open_tab(ids[posmod(ids.find(tab) + by, ids.size())])


func _show_row() -> void:
	await get_tree().process_frame   # (once the list's laid out)
	if not is_inside_tree():
		return
	var row := _rows.get_node_or_null("Row_" + picked.validate_node_name()) as Control
	if row:
		_scroll.ensure_control_visible(row)


# ---- The card ----

func _fill_card() -> void:
	for c in _card.get_children():
		_card.remove_child(c)
		c.queue_free()
	var it := _item()
	_card.visible = not it.is_empty()
	if it.is_empty():
		return
	var small := _beside
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 5)
	_card.add_child(all)
	var head := PanelContainer.new()   # its name, on a colored strip
	var hs := Ui.box(Ui.hot(_tab_color()), 21, 8, 0)
	hs.corner_radius_bottom_right = 8
	head.add_theme_stylebox_override("panel", Ui.pad(hs, 14, 5 if small else 9))
	all.add_child(head)
	var title := Ui.heading(it.name, 18 if small else 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(title)
	var page := PanelContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ps := Ui.box(Ui.PAPER, 8, 8, 0)
	ps.corner_radius_bottom_right = 22
	page.add_theme_stylebox_override("panel", Ui.pad(ps, 12, 10 if small else 13))
	all.add_child(page)
	var body: BoxContainer = HBoxContainer.new() if small else VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	page.add_child(body)
	var pic: Control
	if it.has("wear") or it.has("egg"):   # the real thing, turning round slowly (accessories on your dino)
		pic = PanelContainer.new()
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.add_theme_stylebox_override("panel", Ui.pad(Ui.box(Color(it.color).lightened(0.35), 22, 9, 0), 0, 0))
		pic.add_child(Stand.new(_dressed(it.wear)) if it.has("wear") else Stand.new(null, it.egg))
		if it.has("mark"):
			pic.add_child(_mark(it.mark, 34))
	else:
		pic = _pic(it, 14.0)
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.size_flags_stretch_ratio = 0.8
	if small and it.has("wide"):
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.size_flags_stretch_ratio = 1.0
		pic.custom_minimum_size.y = 112.0
	body.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6 if small else 9)
	body.add_child(col)
	var about := Ui.note(it.about, 15 if small else 18, Ui.INK)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if small else HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(about)
	var side := FlowContainer.ALIGNMENT_BEGIN if small else FlowContainer.ALIGNMENT_CENTER
	var line := HFlowContainer.new()
	line.alignment = side
	line.add_theme_constant_override("h_separation", 10)
	col.add_child(line)
	line.add_child(_tag(it))
	var off: bool = it.has("done")
	var more := ""
	if it.has("note"):
		more = it.note
	elif not off and Game.coins < int(it.price):
		more = "%d more to go" % (int(it.price) - Game.coins)
	elif int(it.get("have", 0)) > 0:
		more = "You have %d" % it.have + (" put away" if it.has("place") else "")
	if more != "":
		var l := Ui.note(more, 15)
		var short := more.length() < 24
		l.autowrap_mode = TextServer.AUTOWRAP_OFF if short else TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 0.0 if short else 160.0
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(l)
	var buttons := HFlowContainer.new()
	buttons.alignment = side
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 5)
	col.add_child(buttons)
	var px := 15 if small else 19
	if not off:
		var can: bool = Game.coins >= int(it.price) and not it.has("note")
		var b := Ui.pill("Buy", Ui.MINT if can else Color("#d9d3de"), px)
		Ui.confirm(b)
		b.name = "Buy"
		b.custom_minimum_size = Vector2(104 if small else 150, px * 2.9)
		b.set_meta("quiet", true)
		b.pressed.connect(_buy)
		buttons.add_child(b)
	if it.has("place") and int(it.have) > 0:
		var b := Ui.pill("Plant it now" if String(it.place).ends_with(":seed") else "Place it now", Ui.LEMON, px)
		b.name = "Place"
		b.custom_minimum_size.y = px * 2.9
		b.pressed.connect(_place)
		buttons.add_child(b)


## Your chosen dino (or a blob, if there's nobody) with an accessory on.
func _dressed(id: String) -> DinoData:
	var d: DinoData
	if garden.chosen and is_instance_valid(garden.chosen):
		d = DinoData.from_dict(garden.chosen.data.to_dict())
	else:
		d = DinoData.hatch("blob", Tune.COLORS.yellow.hex, "")
	d.accessories = d.accessories.duplicate()
	d.accessories[Gear.slot_of(id)] = id
	return d


## A dino (or an egg) on a little round stand, turning so you can see it from all sides.
class Stand extends SubViewportContainer:
	var _what: Node3D
	var _t := 0.0
	var _turned := NAN   # (dragged round to here: it stays there)

	func _init(d: DinoData, egg := {}) -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color("#fff2ea")
		we.environment.ambient_light_energy = 0.62
		vp.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-46, -30, 0)
		sun.light_energy = Look.light(1.1)
		vp.add_child(sun)
		var k := d.size() if d else 0.62
		var c := CylinderMesh.new()
		c.top_radius = 0.95 * k
		c.bottom_radius = 1.0 * k
		c.height = 0.14
		c.radial_segments = 48
		var disc := MeshInstance3D.new()
		disc.mesh = c
		disc.position.y = -0.07
		disc.material_override = Look.flat(Color.WHITE, 2.6)
		vp.add_child(disc)
		if d:
			var who := Racer.new()
			vp.add_child(who)
			who.setup(d)
			who.mode = "stand"
			_what = who
		else:
			_what = Portraits.egg_model(egg)
			vp.add_child(_what)
		var cam := Camera3D.new()
		cam.fov = 33.0 if d else 28.0
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0, 1.75 * k, 5.6 * k), Vector3(0, (1.05 if d else 0.8) * k, 0))   # (room for tall hats)

	func _process(delta: float) -> void:
		_t += delta
		_what.rotation.y = _way()

	func _way() -> float:
		return 0.5 + sin(_t * 0.7) * 1.25 if is_nan(_turned) else _turned   # (never its back for long)

	func _gui_input(e: InputEvent) -> void:   # (only where it's asked for: Wardrobe)
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turned = _way() + e.relative.x * 0.014
			accept_event()

	## Turned the way another one was.
	func like(o: Stand) -> void:
		_t = o._t
		_turned = o._turned
		_what.rotation.y = _way()

	## A happy little hop.
	func hop() -> void:
		var tw := create_tween()
		tw.tween_property(_what, "position:y", 0.2, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_what, "position:y", 0.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# ---- Fitting the screen ----

func _process(_delta: float) -> void:
	_layout()
	if _timer:
		var left := maxi(0, int(float(Game.shop.restock_at) - Time.get_unix_time_from_system()))
		_timer.text = "New ones in %d:%02d  " % [left / 60, left % 60]
		if left <= 0:
			Game.shop_eggs()   # (it restocks when it's time)
	if float(Game.shop.restock_at) != _restock:   # new stock's in
		_open_tab(tab)
		_frame.say("New stock's in! ✨")


func _layout() -> void:
	var sz := Screen.size()
	_frame.fit(sz)
	var u := _frame.u
	var room := _frame.inside()
	var mid := _frame.strip_mid()
	_leave.set_to("back", "Garden", u)
	_leave.position = Vector2(24.0 * u if _frame.tall else sz.x - 44.0 * u - _leave.size.x, mid - _leave.size.y * 0.5)
	Ui.px(_title, int((28.0 if _frame.tall else 32.0) * u))
	_title.size = Vector2.ZERO
	_title.position = Vector2(sz.x - 30.0 * u - _title.size.x if _frame.tall else 52.0 * u, mid - _title.size.y * 0.5)
	var m := 10.0 * u
	var top := room.position.y + _awning() + 6.0
	var w := minf(room.size.x - 2.0 * m, 1080.0)
	var x := (sz.x - w) * 0.5
	_tabs.size = Vector2(w, 0.0)
	_tabs.position = Vector2(x, top)
	top += _tabs.get_combined_minimum_size().y + 8.0
	var h := room.end.y - m - top
	var was := _beside
	if _frame.tall:   # the list, and the card under it
		_beside = true
		var ch := clampf(h * 0.42, 210.0, 340.0)
		_list.position = Vector2(x, top)
		_list.size = Vector2(w, h - ch - 8.0)
		_card.position = Vector2(x, top + h - ch)
		_card.size = Vector2(w, ch)
	else:
		_beside = h < 380.0
		var lw := w * 0.47
		h = minf(h, 620.0)
		_list.position = Vector2(x, top)
		_list.size = Vector2(lw, h)
		_card.position = Vector2(x + lw + 12.0, top)
		_card.size = Vector2(w - lw - 12.0, h)
	if sz != _built_for:
		_built_for = sz
		_back.queue_redraw()
		if not items.is_empty():
			_open_tab.call_deferred(tab)   # (its lettering goes by the screen)
	elif was != _beside and not items.is_empty():
		_fill_card()


func _awning() -> float:
	return (30.0 if _frame.tall or Screen.size().y < 560.0 else 44.0) * _frame.u


## The shop itself: a striped wall, shelves, a wooden counter, and an awning
## in the tab's color.
func _draw_back() -> void:
	var sz := Screen.size()
	var room := _frame.inside()
	var c := _tab_color()
	_back.draw_rect(Rect2(Vector2.ZERO, sz), c.lerp(Color.WHITE, 0.55))
	var step := 74.0
	var lean := sz.y * 0.35
	for i in int((sz.x + lean) / step) + 2:
		var x := i * step - lean
		_back.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + step * 0.5, 0), Vector2(x + step * 0.5 + lean, sz.y), Vector2(x + lean, sz.y)]), c.lerp(Color.WHITE, 0.66))
	var low := room.end.y - 46.0 * _frame.u
	for k in [0.45, 0.8]:   # shelves
		var y := lerpf(room.position.y, low, k)
		_back.draw_rect(Rect2(0, y, sz.x, 12), Color("#c98f5e"))
		_back.draw_rect(Rect2(0, y + 12, sz.x, 5), Color("#8f5f3b"))
	_back.draw_rect(Rect2(0, low, sz.x, sz.y - low), Color("#d9a06a"))   # the counter
	_back.draw_rect(Rect2(0, low + 10, sz.x, sz.y - low), Color("#b97c4b"))
	_back.draw_line(Vector2(0, low), Vector2(sz.x, low), Ui.INK, 4.0)
	# The awning: scallops, one white, one colored.
	var ah := _awning()
	var top := room.position.y - 4.0
	var n := maxi(7, int(room.size.x / 84.0) | 1)
	var sw := room.size.x / n
	for i in n:
		var a := room.position.x + i * sw
		var pts := PackedVector2Array([Vector2(a, top), Vector2(a + sw, top)])
		for k in 13:
			var t := PI * k / 12.0
			pts.append(Vector2(a + sw * 0.5 + cos(t) * sw * 0.5, top + ah * 0.52 + sin(t) * ah * 0.48))
		_back.draw_colored_polygon(pts, Color.WHITE if i % 2 else Ui.hot(c))
		pts.append(pts[0])
		_back.draw_polyline(pts, Ui.INK, 4.0, true)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		Sfx.play("close")
		leave.emit()
	elif e.is_action_pressed("ui_down", true):
		_step(1)
	elif e.is_action_pressed("ui_up", true):
		_step(-1)
	elif e.is_action_pressed("ui_right"):
		_step_tab(1)
	elif e.is_action_pressed("ui_left"):
		_step_tab(-1)
	else:
		return
	get_viewport().set_input_as_handled()
