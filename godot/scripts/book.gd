class_name Book
extends RefCounted
## What's in your scrapbook (the screen that shows it: scripts/scrapbook.gd).
## It fills up by itself: `look` notices every kind of dino you have, what
## they evolve into, the rivals you've beaten and the plants you've grown, and
## keeps who was first and when, even once that dino has moved on. Photos of
## big moments are taken by scripts/snaps.gd.
##
## Saved as Game.book: {"got": {id: {"who", "id", "when"}}, "photos": [{"pic",
## "what", "say", "when", "at"}], "prizes": [...], "new": [ids not looked at yet]}.
## An id is also its sticker's name: "flyno", "flyno_run", "rival_burr",
## "apple_tree_sprout" (art/ui/book, made by tools/make_stickers.py).
## The photos themselves are little files beside the save (DIR).

const Tune := preload("res://scripts/tune.gd")

const KINDS := ["blob", "triceratops", "flyno", "swim_dino", "run_dino"]
const TURNS := ["swim", "fly", "run", "power"]
const RIVALS := ["bramble", "thistle", "burr", "nettle", "holly", "edelweiss", "teasel", "sundew"]
const PLANTS := ["apple_tree", "blueberry_bush", "peach_tree", "raspberry_bush"]

static var _pics := {}        # photos already opened: file name -> texture


static func empty() -> Dictionary:
	return {"got": {}, "photos": [], "prizes": [], "new": []}


static func got(id: String) -> Dictionary:
	return Game.book.got.get(id, {})


static func has(id: String) -> bool:
	return Game.book.got.has(id)


static func today() -> String:
	return Time.get_date_string_from_system()


## "January 1" (and the year, once it's another one).
static func day(when: String) -> String:
	var q := when.split("-")
	if q.size() != 3 or not (q[1].is_valid_int() and q[2].is_valid_int()):
		return ""
	var months := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	var s := "%s %d" % [months[clampi(int(q[1]), 1, 12) - 1], int(q[2])]
	return s if when.begins_with(today().left(4)) else "%s, %s" % [s, q[0]]


# ---- Filling itself in ----

## Notices anything that isn't in the book yet. Returns the new ones.
## old: an older save, from before there was a scrapbook (nobody knows when it was).
static func look(old := false) -> Array:
	var out := []
	var when := "" if old else today()
	var all := Game.all_dinos()
	if old:   # (whoever's oldest was probably first)
		all.sort_custom(func(a, b): return a.age_min > b.age_min)
	for d: DinoData in all:
		if d.cocoon_left > 0.0:
			continue
		_add(out, "baby" if d.baby else d.species, d, when)
		var turned := d.leaning()
		for s in turned:
			if turned[s] >= Tune.BOOK.EVOLVED:
				_add(out, "%s_%s" % [d.species, s], d, when)
	for l in Tune.CUPS.LEVELS:
		for ev in l.get("rival", {}):
			var id: String = "rival_" + l.rival[ev]
			if not has(id):
				for d: DinoData in all:
					if Cups.won(d, l.id, ev) > 0:
						_add(out, id, d, when)
	for gid in Game.gardens:
		for e in Game.gardens[gid].decor:
			if e.has("age"):
				out.append_array(grown(String(e.get("id", "")), Plant.stage_of(e).get("id", "seed")))
	return out


## A plant has got this far up from its seed (and so through everything before it).
static func grown(plant: String, stage: String) -> Array:
	var out := []
	if plant in PLANTS:
		for s in stages(plant):
			_add(out, sticker(plant, s), null, today())
			if s == stage:
				break
	return out


static func stages(plant: String) -> Array:
	return Tune.PLANT_STAGES[Tune.DECOR[plant].plant].map(func(s): return s.id)


static func sticker(plant: String, stage: String) -> String:
	return plant if stage == "" else "%s_%s" % [plant, stage]


static func _add(out: Array, id: String, d: DinoData, when: String) -> void:
	if has(id):
		return
	Game.book.got[id] = {"who": d.name if d else "", "id": d.id if d else "", "when": when}
	Game.book["new"].append(id)
	out.append(id)


## What a sticker's called, for the news.
static func called(id: String) -> String:
	if id.begins_with("rival_"):
		return String(Tune.CUPS.CAST[id.trim_prefix("rival_")].NAME)
	if id == "baby":
		return "your first baby"
	for p in PLANTS:
		if id.begins_with(p):
			return Plant.called(p if id == p else "%s:%s" % [p, id.trim_prefix(p + "_")]).to_lower()
	for s in TURNS:
		if id.ends_with("_" + s):
			return "a %s %s" % [s.capitalize(), String(Tune.SPECIES[id.trim_suffix("_" + s)].label).to_lower()]
	return "the %s" % String(Tune.SPECIES[id].label).to_lower() if Tune.SPECIES.has(id) else id


## A dino has another name now.
static func renamed(d: DinoData) -> void:
	for id in Game.book.got:
		if String(Game.book.got[id].get("id", "")) == d.id:
			Game.book.got[id].who = d.name


# ---- Full pages ----

## What can be filled, and what that wins: {"id", "have", "of", "prize"}.
## The Dinos page has two: every kind, and then every second evolution.
static func goal(page: String) -> Dictionary:
	var ids := []
	var id := page
	match page:
		"dinos":
			ids = KINDS
			if taken("dinos"):
				id = "evolved"
				ids = []
				for k in KINDS:
					for s in TURNS:
						ids.append("%s_%s" % [k, s])
		"rivals":
			ids = RIVALS.map(func(r): return "rival_" + r)
		"garden":
			for p in PLANTS:
				for s in stages(p):
					ids.append(sticker(p, s))
		_:
			return {}
	return {"id": id, "have": ids.filter(has).size(), "of": ids.size(), "prize": Tune.BOOK.PRIZES[id]}


static func taken(id: String) -> bool:
	return id in Game.book.prizes


static func ready(page: String) -> bool:
	var g := goal(page)
	return not g.is_empty() and g.have >= g.of and not taken(g.id)


## Takes a full page's prize. Returns what to say ("" if there was none), or
## why not yet ("!…").
static func take_prize(page: String) -> String:
	if not ready(page):
		return ""
	var g := goal(page)
	var p: Dictionary = g.prize
	var said := ""
	if p.has("egg"):
		var egg := Eggs.roll(p.egg)
		var went := Game.add_egg_anywhere(egg)
		if went == "":
			return "!Every garden is full! Make room for one more, and come back for your egg."
		said = "%s! It's waiting %s. 🥚" % [Eggs.describe(egg), "in the garden" if went == Game.garden_id else "in %s %s" % [Tune.GARDENS[went].icon, Tune.GARDENS[went].label]]
	for id in p.get("things", []):
		Game.storage.append(Plant.fresh(Plant.for_sale(id)))
	if p.has("said"):
		said = p.said
	Game.book.prizes.append(g.id)
	Game.save_game()
	return said


# ---- Photos ----

## Where they're kept: beside the save (test runs have their own).
static func dir() -> String:
	return "" if Game.save_path.is_empty() else "user://test_photos" if Game.save_path.ends_with("test_save.json") else "user://photos"


## Is this moment worth a photo? Big ones always are; the little everyday ones
## once in a while.
static func wants(what: String) -> bool:
	if dir() == "":
		return false
	var M: Dictionary = Tune.BOOK.MOMENTS[what]
	if M.get("always", false):
		return true
	var now := Time.get_unix_time_from_system()
	for p in Game.book.photos:
		var ago := now - float(p.get("at", 0.0))
		var big: bool = Tune.BOOK.MOMENTS.get(p.get("what", ""), {}).get("always", false)
		if p.get("what", "") == what and ago < Tune.BOOK.AGAIN_DAYS * 86400.0 or not big and ago < Tune.BOOK.GAP_MIN * 60.0:
			return false
	return true


static func add_photo(img: Image, what: String, say: String) -> void:
	if dir() == "" or img == null or img.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(dir())
	var at := Time.get_unix_time_from_system()
	var name := "p%d_%d.webp" % [int(at), randi() % 100000]
	if img.save_webp(dir() + "/" + name, true, Tune.BOOK.PHOTO_QUALITY) != OK:
		return
	Game.book.photos.append({"pic": name, "what": what, "say": say, "when": today(), "at": at})
	Game.book["new"].append(name)
	while Game.book.photos.size() > Tune.BOOK.PHOTOS:
		drop(_least())


## The photo to let go of when the book's full: the oldest of the everyday
## ones, or of whatever there's most of.
static func _least() -> int:
	var many := {}
	for p in Game.book.photos:
		many[p.what] = int(many.get(p.what, 0)) + 1
	var best := 0
	var most := -1
	for i in Game.book.photos.size():
		var w: String = Game.book.photos[i].what
		var n: int = many[w] + (100 if not Tune.BOOK.MOMENTS.get(w, {}).get("always", false) else 0)
		if n > most:   # (they're in order: the oldest comes first)
			most = n
			best = i
	return best


static func drop(i: int) -> void:
	var p: Dictionary = Game.book.photos[i]
	Game.book.photos.remove_at(i)
	Game.book["new"].erase(p.pic)
	_pics.erase(p.pic)
	if _fine(p.pic) and FileAccess.file_exists(dir() + "/" + p.pic):
		DirAccess.remove_absolute(dir() + "/" + p.pic)


## A photo's picture (null if its file is gone).
static func picture(p: Dictionary) -> Texture2D:
	var name := String(p.get("pic", ""))
	if not _pics.has(name):
		_pics[name] = null
		if _fine(name) and dir() != "" and FileAccess.file_exists(dir() + "/" + name):
			var im := Image.new()
			if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(dir() + "/" + name)) == OK:
				im.generate_mipmaps()
				_pics[name] = ImageTexture.create_from_image(im)
	return _pics[name]


static func _fine(name: String) -> bool:   # (a save file could say anything)
	return name.length() < 40 and name.begins_with("p") and name.ends_with(".webp") and name.trim_prefix("p").trim_suffix(".webp").replace("_", "").is_valid_int()


# ---- Saving ----

## The book from a save, with anything that doesn't belong left out.
static func read(from: Variant) -> Dictionary:
	var out := empty()
	if typeof(from) != TYPE_DICTIONARY:
		return out
	var words := func(d: Variant, k: String, most: int) -> String: return str(d.get(k, "")).left(most)
	var g: Variant = from.get("got")
	if typeof(g) == TYPE_DICTIONARY:
		for id in g:
			if ResourceLoader.exists("res://art/ui/book/%s.webp" % id) and typeof(g[id]) == TYPE_DICTIONARY:
				out.got[id] = {"who": words.call(g[id], "who", 24), "id": words.call(g[id], "id", 40), "when": words.call(g[id], "when", 10)}
	var ph: Variant = from.get("photos")
	if typeof(ph) == TYPE_ARRAY:
		for p in ph.slice(0, Tune.BOOK.PHOTOS):
			if typeof(p) == TYPE_DICTIONARY and _fine(str(p.get("pic", ""))):
				out.photos.append({"pic": str(p.pic), "what": words.call(p, "what", 20), "say": words.call(p, "say", 60), "when": words.call(p, "when", 10),
					"at": float(p.at) if typeof(p.get("at")) in [TYPE_FLOAT, TYPE_INT] else 0.0})
	for k in ["prizes", "new"]:
		if typeof(from.get(k)) == TYPE_ARRAY:
			for v in from[k]:
				if typeof(v) == TYPE_STRING and not v in out[k] and (Tune.BOOK.PRIZES.has(v) if k == "prizes" else out.got.has(v) or out.photos.any(func(p): return p.pic == v)):
					out[k].append(v)
	return out


## The photos as text, to go along in a save file…
static func pack() -> Dictionary:
	var out := {}
	for p in Game.book.photos:
		if _fine(p.pic) and FileAccess.file_exists(dir() + "/" + p.pic):
			out[p.pic] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(dir() + "/" + p.pic))
	return out


## …and back out of one.
static func unpack(pics: Variant) -> void:
	if typeof(pics) != TYPE_DICTIONARY or dir() == "":
		return
	DirAccess.make_dir_recursive_absolute(dir())
	var n := 0
	for name in pics:
		if n >= Tune.BOOK.PHOTOS or typeof(pics[name]) != TYPE_STRING or pics[name].length() > 400000 or not _fine(str(name)):
			continue
		var raw := Marshalls.base64_to_raw(pics[name])
		if raw.is_empty() or Image.new().load_webp_from_buffer(raw) != OK:
			continue
		var f := FileAccess.open(dir() + "/" + str(name), FileAccess.WRITE)
		if f:
			f.store_buffer(raw)
			_pics.erase(name)
			n += 1
