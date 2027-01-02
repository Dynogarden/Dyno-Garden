class_name Wishes
extends Node
## Little wishes (Tune.WISHES): now and then a dino has something it would love
## to do today, chosen by its personality. A thought bubble shows it over its
## head, and its card says it in words, with a button that starts it. Make one
## come true and it's overjoyed (coins, love, and now and then a heart fruit).
## Leave it and nothing happens: it's forgotten by tomorrow.
## A wish is DinoData.wish: {"id", "day", "about" (a dino's id or a fruit), "n",
## "done", "party" (granted, but not celebrated yet)}.

const Tune := preload("res://scripts/tune.gd")

static var day_test := ""   # (testing: pretend it's this day)

var garden: Node
var _t := 0.0
var _look := 0.0
var _next := 0.0            # when somebody may think of the next one
var _bubbles := {}          # dino -> {"node", "icon", "until", "next", "for"}
var _said := {}             # dino id -> when its wish was last put into words


func setup(g: Node) -> void:
	garden = g
	_next = Tune.WISHES.FIRST_AFTER


static func today() -> String:
	return day_test if day_test != "" else Time.get_date_string_from_system()


## Its wish for today, granted or not ({} if it has none).
static func of(d: DinoData) -> Dictionary:
	return d.wish if d.wish.get("day", "") == today() and Tune.WISHES.KINDS.has(d.wish.get("id", "")) else {}


## …and only while it's still wishing.
static func open(d: DinoData) -> Dictionary:
	var w := of(d)
	return w if not w.is_empty() and not w.get("done", false) else {}


static func _named(id: String) -> DinoData:
	for o: DinoData in Game.all_dinos():
		if o.id == id:
			return o
	return null


## In words, after its name: "wants to go swimming today".
static func words(w: Dictionary) -> String:
	var text: String = Tune.WISHES.KINDS[w.id].say
	if text.contains("%s"):
		var o := _named(w.get("about", ""))
		text = text % (o.name if o else String(Tune.FRUITS.get(w.get("about", ""), {}).get("label", "friend")))
	return text.replace("a apple", "an apple")


## How to make it come true.
static func hint(w: Dictionary) -> String:
	var text: String = Tune.WISHES.KINDS[w.id].hint
	match String(w.id):
		"miss":
			var o := _named(w.get("about", ""))
			var where := home_of(o) if o else ""
			return "%s lives in %s. Bring them together from the Home page of either one's card." % [o.name if o else "Its friend", "Dino Storage" if where == "box" else ("the " if Tune.GARDENS[where].get("the", false) else "") + Tune.GARDENS[where].label] if where != "" else ""
		"pets":
			var left := maxi(1, int(Tune.WISHES.PETS) - int(w.get("n", 0)))
			return text % left if left > 1 else "One more to go!"
	return text


## Which garden a dino lives in ("box" for Dino Storage, "" for neither).
static func home_of(d: DinoData) -> String:
	for id in Game.gardens:
		if Game.gardens[id].dinos.has(d):
			return id
	return "box" if Game.box.has(d) and Game.storage_open() else ""


# ---- Coming true ----

## Something a dino did because of you. If that's what it was wishing for, the
## wish comes true: returns what to say then ("" otherwise).
static func did(d: DinoData, what: String, about := "") -> String:
	var w := open(d)
	if w.is_empty() or w.id != what or String(w.get("about", "")) != about:
		return ""
	if what == "pets":
		w["n"] = int(w.get("n", 0)) + 1
		if w.n < Tune.WISHES.PETS:
			return ""
	w["done"] = true
	w["party"] = true
	d.wishes += 1
	d.change("affection", Tune.WISHES.AFFECTION)
	d.add_bond(Tune.WISHES.BOND)
	Game.add_coins(Tune.WISHES.COINS)
	var text := "💭 %s's wish came true! +%d coins" % [d.name, Tune.WISHES.COINS]
	if d.wishes % int(Tune.WISHES.TREAT_EVERY) == 0:
		Game.add_fruit("heart")
		text += ", and a heart fruit for wish number %d 💗" % d.wishes
	w["text"] = text
	return text


# ---- In the garden ----

func _process(delta: float) -> void:
	_t += delta
	_move_bubbles(delta)
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.5
	_reunions()
	for d: Dino in garden.dinos:
		if d.data.wish.get("party", false) and garden.minigame == null and garden.visible and d.action not in ["cocoon", "carried"] and not d.is_asleep():
			_celebrate(d)
		var w := open(d.data)
		if not w.is_empty() and w.id != "miss" and not _possible(d, w.id, String(w.get("about", ""))):   # (its ball's been put away, say)
			d.data.wish = {}
	if _t >= _next and garden.minigame == null:
		_next = _t + (float(Tune.WISHES.NEXT_AFTER) if _somebody() else 4.0)   # (everyone busy: again in a moment)


## Friends who missed each other, together again (in whichever garden).
func _reunions() -> void:
	for id in Game.gardens:
		for d: DinoData in Game.gardens[id].dinos:
			var w := open(d)
			if w.get("id", "") != "miss":
				continue
			var o := _named(w.about)
			var where := home_of(o) if o else ""
			if where == id:
				did(d, "miss", w.about)
			elif where == "":   # (it's gone off somewhere)
				d.wish = {}


func _celebrate(d: Dino) -> void:
	var w := d.data.wish
	w.erase("party")
	d._happy = 5.0
	d._love = 3.0
	d.hop(4.0)
	Sfx.play("cheer")
	Game.say(w.get("text", "💭 %s's wish came true!" % d.data.name))
	w.erase("text")
	garden.float_text(d, "💛", Color("#ffd166"))
	for i in 5:
		garden.color_puff(d.global_position + Vector3(cos(i * TAU / 5.0), 1.0 + 0.3 * (i % 2), sin(i * TAU / 5.0)) * Vector3(0.8, 1.0, 0.8), Ui.hot([Ui.PINK, Ui.LEMON, Ui.BLUE, Ui.MINT, Ui.PURPLE][i]), 5)
	if _bubbles.has(d):
		_bubbles[d].until = 0.0
	Game.save_game()


## Somebody thinks of something it would love to do today: at most OPEN of them
## here at a time, and each dino once a day.
func _somebody() -> bool:
	var wishing := 0
	var free := []
	for d: Dino in garden.dinos:
		if not open(d.data).is_empty():
			wishing += 1
		elif of(d.data).is_empty() and d.action in ["idle", "walk"] and not d.is_asleep() and d.data.cocoon_left <= 0.0:
			free.append([String(d.data.wish.get("day", "")), randf(), d])
	if wishing >= Tune.WISHES.OPEN or free.is_empty():
		return false
	free.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])   # (whoever's gone longest without)
	var d: Dino = free[0][2]
	var w := pick(d)
	if w.is_empty():
		return false
	give(d, w)
	return true


func give(d: Dino, w: Dictionary) -> void:
	d.data.wish = w
	_show(d)
	Game.say("💭 %s %s" % [d.data.name, words(w)])
	_said[d.data.id] = _t


## A wish that suits it, and that can come true here.
func pick(d: Dino) -> Dictionary:
	var had: String = d.data.wish.get("id", "")
	var all := []
	var sum := 0.0
	for id: String in Tune.WISHES.KINDS:
		if id == had:   # (something else than last time)
			continue
		var about := _about(d, id)
		if about == "-" or not _possible(d, id, about):
			continue
		var k: float = Tune.WISHES.ANYONE
		var likes: Dictionary = Tune.WISHES.KINDS[id].likes
		for t in likes:
			k += float(likes[t]) * d.data.lean(t)
		all.append([k, id, about])
		sum += k
	var r := randf() * sum
	for a in all:
		r -= a[0]
		if r <= 0.0:
			return {"id": a[1], "day": today(), "about": a[2], "n": 0, "done": false}
	return {}


## Who or what a wish is about ("" if it isn't about anything, "-" if there's
## nobody and nothing for it).
func _about(d: Dino, id: String) -> String:
	match id:
		"pal", "miss":
			var best := ""
			var most: float = Tune.WISHES.PAL_AT
			for o: DinoData in Game.all_dinos():
				var here: bool = garden.dinos.any(func(x): return x.data == o)
				if o == d.data or home_of(o) == "" or here != (id == "pal"):
					continue
				var v := d.data.friendship(o) + randf() * 15.0
				if v > most:
					most = v
					best = o.id
			return best if best != "" else "-"
		"fruit":
			var some := []
			for f in ["apple", "peach", "blueberry", "raspberry"]:
				if Game.basket.get(f, 0) > 0 or garden.plants.any(func(p): return p.grown() and p.fruit_id() == f):
					some.append(f)
			if d.data.favorite in some and randf() < 0.5:
				return d.data.favorite
			return some.pick_random() if not some.is_empty() else "-"
	return ""


func _possible(d: Dino, id: String, about: String) -> bool:
	match id:
		"tree": return garden.plants.any(func(p): return p.is_tree() and p.grown())
		"dress": return not Game.wardrobe.is_empty()
		"fetch": return toy("ball") != null
		"bounce": return toy("bounce") != null
		"run": return toy("run") != null
		"castle", "snowman", "sled", "lounge": return toy(id) != null
		"dance": return garden.music_spot() != null
		"lap": return garden.practice != null
		"tend": return garden.plants.any(func(p): return not p.grown())
		"cards": return d.data.fortune.is_empty() and Game.coins >= Tune.TAROT.PRICE
		"decor": return not Game.storage.is_empty() or Game.coins >= Tune.WISHES.DECOR_COINS
		"pal": return garden.dinos.any(func(o): return o != d and o.data.id == about)
	return true


func toy(kind: String) -> Decor:
	for dc in garden.decor:
		if dc.toy() == kind and not dc.has_meta("held"):
			return dc
	return null


## The card's button: off it goes. False if this one's up to you (the hint says how).
func start(d: Dino) -> bool:
	var w := open(d.data)
	if w.is_empty():
		return false
	var hud: Node = garden.hud
	match String(w.id):
		"swim": d.paddle(false)
		"fly": d.practice_fly()
		"play": d.play()
		"game", "cards", "race": hud.card._act({"game": "games", "cards": "fortune", "race": "race"}[w.id])
		"tree":
			if not d._ready_to_train("bash a tree"):
				return true
			var best: Plant = null
			for p: Plant in garden.plants:
				if p.is_tree() and p.grown() and (best == null or p.position.distance_to(d.position) < best.position.distance_to(d.position)):
					best = p
			if best:
				d.raid(best, true)
		"fruit":
			if Game.basket.get(w.about, 0) + Game.basket.get(Game.huge_id(w.about), 0) <= 0:
				Game.say("No %s in your basket yet. Tap the plants they grow on! 🌳" % Tune.FRUITS[w.about].plural)
			else:
				hud.card._show_page("food")
		"dress": hud.card._show_page("wear")
		"miss":
			Game.say(hint(w))
			hud.card._show_page("home")
		"pal":
			if d._ready_to_train("say hello"):
				for o: Dino in garden.dinos:
					if o.data.id == w.about:
						d.go_see(o)   # (even if it's busy with some little thing)
		"bounce", "run", "castle", "snowman", "sled", "lounge": d.play_with_toy(toy(w.id), true)
		"dance":
			if d._ready_to_train("dance"):
				d.dance(garden.music_spot(), false, true)
		"lap": garden.practice.use(d, "lap", true)
		"tend":
			if d._ready_to_train("help"):
				var p: Plant = garden.care.nearest(d)
				if p:
					garden.care.tend(d, p, true)
				else:
					Game.say("The plants %s can get to have just been looked after. Try again in a little while. 🌱" % d.data.name)
		"decor":
			garden.zoom_out()
			hud.toggle_tray("decorate")
		_:
			Game.say(hint(w))
			return false
	return true


## Whether the card has a button for it (some wishes are for your own hands).
static func has_button(w: Dictionary) -> bool:
	return not w.id in ["pets", "fetch"]


# ---- The thought bubble ----

## You petted it, or it's just thought of it: show what's on its mind.
func remind(d: Dino) -> void:
	var w := open(d.data)
	if w.is_empty() or w.id == "pets" and w.n > 0:
		return
	_show(d)
	if _t - float(_said.get(d.data.id, -999.0)) > Tune.WISHES.SAY_GAP:
		_said[d.data.id] = _t
		Game.say("💭 %s %s" % [d.data.name, words(w)])


func _show(d: Dino) -> void:
	var w := open(d.data)
	if w.is_empty():
		return
	var key := "%s|%s" % [w.id, w.about]
	if not _bubbles.has(d):
		var n := Node3D.new()
		garden.add_child(n)
		var cloud := Sprite3D.new()
		cloud.texture = load("res://art/ui/thought.webp")
		cloud.pixel_size = 0.0042
		cloud.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		cloud.no_depth_test = true
		cloud.render_priority = 10
		cloud.layers = Snaps.HIDDEN   # (it isn't in photos)
		n.add_child(cloud)
		n.visible = false
		_bubbles[d] = {"node": n, "icon": null, "until": 0.0, "next": 0.0, "for": "", "k": 0.01}
	var b: Dictionary = _bubbles[d]
	if b["for"] != key:
		b["for"] = key
		if b.icon:
			b.icon.queue_free()
		b.icon = _icon(w)
		b.icon.layers = Snaps.HIDDEN
		b.node.add_child(b.icon)
	b.until = _t + Tune.WISHES.SHOW
	b.next = b.until + randf_range(Tune.WISHES.EVERY[0], Tune.WISHES.EVERY[1])


## What's in the bubble: its friend's face, a fruit, or a little picture.
func _icon(w: Dictionary) -> Node3D:
	var o := _named(w.about) if w.id in ["pal", "miss"] else null
	var pic: Texture2D = garden.hud.portraits.of(o) if o else (load("res://art/fruit/%s.png" % w.about) if w.id == "fruit" else null)
	if pic:
		var s := Sprite3D.new()
		s.texture = pic
		s.pixel_size = (0.62 if o else 0.44) / maxf(pic.get_width(), pic.get_height())
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.no_depth_test = true
		s.render_priority = 11
		s.offset = Vector2(0, 0.1 / s.pixel_size)
		return s
	var l := Label3D.new()
	l.text = Tune.WISHES.KINDS[w.id].icon
	l.font = Look.hand_font()
	l.font_size = 72
	l.outline_size = 0
	l.pixel_size = 0.0054
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 11
	l.offset = Vector2(0, 0.1 / l.pixel_size)
	return l


func _move_bubbles(delta: float) -> void:
	var cam: Camera3D = garden.camera
	for d: Dino in garden.dinos:   # (every so often it crosses its mind again)
		if not open(d.data).is_empty() and (not _bubbles.has(d) or _t > _bubbles[d].next) and not d.is_asleep() and d.action in ["idle", "walk"]:
			_show(d)
	for d in _bubbles.keys():
		var b: Dictionary = _bubbles[d]
		if not is_instance_valid(d) or not d.is_inside_tree():
			b.node.queue_free()
			_bubbles.erase(d)
			continue
		var on: bool = _t < b.until and not d.is_asleep() and d.action != "carried" and garden.minigame == null and (garden.focus == null or garden.focus == d) and not open(d.data).is_empty()
		var k: float = move_toward(b.k, 1.0 if on else 0.01, delta * 5.0)
		b.k = k
		b.node.visible = k > 0.02
		if not b.node.visible:
			continue
		b.node.scale = Vector3.ONE * k
		var size: float = d._model.scale.x
		var by := Vector2(0.42 * size + 0.3, 1.75 * size + 0.42)
		if garden.focus == d:   # (zoomed in there's no room over its head: beside it, and smaller)
			by = Vector2(1.15 * size + 0.1, 1.45 * size)
			b.node.scale *= 0.62
		b.node.global_position = d.global_position + Vector3.UP * (by.y + 0.03 * sin(_t * 2.2)) + cam.global_transform.basis.x * by.x
