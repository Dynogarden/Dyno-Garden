extends Node
## The game's shared state (autoload "Game"): coins, the fruit basket, the
## dinos and the garden's fruit, plus saving. Saves are JSON in Godot's user
## folder (Project > Open User Data Folder), every few seconds and on quit,
## with the newest few kept as backups each time the game opens.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal message(text: String)
signal trained(d: DinoData, stat: String, leveled: int)
signal basket_changed
signal coins_changed
signal eggs_changed

var save_path := "user://save.json"
var BACKUP_DIR := "user://backups"

var coins := 0
var basket := {"apple": 2, "peach": 1}   # fruit id -> how many ("hugeApple" for huge ones)
var garden_id := "orchard"               # the garden you're in (Tune.GARDENS)
var visited := {}                        # gardens you've been in since the game opened
var gardens := {}                        # id -> {"dinos": Array[DinoData], "decor": [...], "eggs": [...]}
var box: Array[DinoData] = []            # the Dino Box: dinos stored away, in no garden
var dinos: Array[DinoData] = []          # (the shown garden's: these three point into gardens[garden_id])
var decor := []                          # placed things: {"id", "x", "z", "rot"} (+ "growth", "huge" for plants)
var storage := []                        # bought or put away, not placed (same entries)
var wardrobe: Array = []           # accessories owned: "kind:color" (Gear)
var visitors: Array[DinoData] = [] # copies of friends' dinos, to race against (visitors.gd), newest first
var post := ""                   # a dino code that came in the page's link, not opened yet
var records := {}                # the best time anyone's run each race in: Cups.time_key -> {"time", "id", "who"}
var minigames := {}              # garden minigames: id -> {"day", "today" (today's best), "best" (ever)}
var unlocks: Array = []            # things opened for good (patterned bandanas)
var book := Book.empty()         # your scrapbook: what you've found, grown and seen (Book)
var eggs := []                           # eggs in the garden: an egg (see Eggs) + "x", "z", "left" (seconds), "rocks"
var shop := {"eggs": [], "restock_at": 0.0}   # eggs on sale (each with "sold"), and when they're restocked
var passing_on := false                  # Settings → Extras: dinos without a strong bond don't come back at the end of their life
var year_min: float = Tune.LIFE.YEAR_MIN # how many minutes a dino year is (testing: --years=fast)
var muted := false
var music_on := true                      # ⚙️ Settings: background music
var fast_grow := false                    # testing: babies grow up in minutes
var saved_at := 0.0                      # unix time of the last save (for catching up)
var loaded_away := 0.0                   # seconds the game was closed (set by load)

var _save_timer := 0.0
var hold_saves := false                  # a race or bout is on: writing the save would make it stutter (it's saved at the end)


func _ready() -> void:
	# The test server's script check (tools/check_scripts.tscn, --check) never reads or writes a save.
	if OS.get_cmdline_user_args().has("--check"):
		save_path = ""
	_claim()
	# Test runs from the command line (--shot=...) never touch your real save.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot"):
			save_path = "user://test_save.json"
			BACKUP_DIR = "user://test_backups"
			DirAccess.remove_absolute(save_path)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--load=") and save_path.ends_with("test_save.json"):
			# Testing: start from a copy of a save file (it saves to the test save).
			DirAccess.copy_absolute(a.trim_prefix("--load="), ProjectSettings.globalize_path(save_path))
	if OS.get_cmdline_user_args().has("--years=fast"):
		year_min = 0.5
	load_game()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--garden=") and save_path.ends_with("test_save.json"):
			# Testing: start in this garden (its dinos; --bring=N moves the first N orchard dinos there).
			var id := a.trim_prefix("--garden=")
			if Tune.GARDENS.has(id) and id != garden_id:
				var n := 0
				for b in OS.get_cmdline_user_args():
					if b.begins_with("--bring="):
						n = int(b.trim_prefix("--bring="))
				for d in dinos.duplicate().slice(0, n):
					move_dino(d, id)
				garden_id = id
				_bind()
		if (a == "--track" or a.begins_with("--practice")) and save_path.ends_with("test_save.json"):   # testing: every garden's race track
			for gid in Tune.PRACTICE.PRICE:
				if not has_track(gid):
					unlocks.append("track_" + gid)
		if a.begins_with("--hole=") and save_path.ends_with("test_save.json"):   # testing: this many dinos down the hole already
			for i in int(a.trim_prefix("--hole=")):
				pit.append(DinoData.hatch(["blob", "triceratops", "swim_dino", "run_dino", "flyno"][i % 5], Tune.COLORS.values()[(i * 3 + 1) % Tune.COLORS.size()].hex, ["Bean", "Mochi", "Tater", "Nibs", "Bloop"][i % 5]))
	_web_hooks()


## Web version: lets the test server's page save the game just before it
## reloads into a newer build (it calls window.funkyDinoSave()).
var _js_save: JavaScriptObject   # kept so the browser can keep calling it
var _js_post: JavaScriptObject

func _web_hooks() -> void:
	if not OS.has_feature("web"):
		return
	_js_save = JavaScriptBridge.create_callback(func(_args: Array) -> void: save_game())
	JavaScriptBridge.get_interface("window").funkyDinoSave = _js_save
	# A friend's dino in the link (…#dino=CODE; DinoCode): kept till the garden's ready.
	_js_post = JavaScriptBridge.create_callback(func(args: Array) -> void: post = str(args[0]))
	JavaScriptBridge.get_interface("window").funkyDinoPost = _js_post
	JavaScriptBridge.eval("""(function () {
		function look() {
			if (location.hash.indexOf('#dino=') !== 0) return;
			var code = location.hash.slice(6, 9000);
			history.replaceState(null, '', location.pathname + location.search);
			window.funkyDinoPost(code);
		}
		window.addEventListener('hashchange', look);
		look();
	})();""", true)
	# Ask the browser not to clear this game away when it tidies up (https only).
	JavaScriptBridge.eval("if (navigator.storage && navigator.storage.persist) navigator.storage.persist();", true)


func _process(delta: float) -> void:
	_save_timer += delta
	if _save_timer >= Tune.SAVE.EVERY and not hold_saves:
		_save_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func _exit_tree() -> void:
	save_game()
	Raceway.forget()   # (kept between visits to the races: Look.file, Look.keep)
	Look.forget()


func say(text: String) -> void:
	message.emit(text)


## Trains a stat and tells the UI (for the exp note and level-up sounds).
func train(d: DinoData, stat: String, sections: int) -> void:
	var leveled := d.train(stat, sections)
	trained.emit(d, stat, leveled)


## Something that shapes who a dino is (Tune.NATURE.FROM); you're told when a
## trait comes to show more. Returns what's said, "" for nothing.
func live(d: DinoData, what: String) -> String:
	var t := d.live(what)
	if t == "":
		return ""
	var text := "%s is growing %s" % [d.name, Tune.NATURE.WORDS[t]]
	say(text)
	return text


func add_fruit(id: String, n := 1) -> void:
	basket[id] = basket.get(id, 0) + n
	if basket[id] <= 0:
		basket.erase(id)
	basket_changed.emit()


func add_coins(n: int) -> void:
	coins += n
	coins_changed.emit()


## Puts an egg in the garden, if there's room (6 dinos and eggs at most).
func add_egg(e: Dictionary) -> bool:
	if dinos.size() + eggs.size() >= 6:
		return false
	var egg := e.duplicate()
	egg["left"] = Tune.EGGS.HATCH_SECONDS
	egg["sooner"] = 0.0
	egg["x"] = randf_range(-3.0, 3.0)
	egg["z"] = randf_range(0.0, 3.0)
	eggs.append(egg)
	eggs_changed.emit()
	return true


## A prize egg: into the shown garden if it has room, else the first other
## garden that does (set down near its spawn). Returns where it went, or ""
## if every garden is full.
func add_egg_anywhere(e: Dictionary) -> String:
	if add_egg(e):
		return garden_id
	for id in Tune.GARDEN_ORDER:
		if id == garden_id or not garden_has_room(id):
			continue
		var egg := e.duplicate()
		egg["left"] = Tune.EGGS.HATCH_SECONDS
		egg["sooner"] = 0.0
		var s: Vector2 = Tune.GARDENS[id].spawn
		egg["x"] = s.x + randf_range(-2.0, 2.0)
		egg["z"] = s.y + randf_range(-1.0, 1.0)
		gardens[id].eggs.append(egg)
		save_game()
		return id
	return ""


func garden_has_room(id := "") -> bool:
	var g: Dictionary = gardens.get(id if id != "" else garden_id, {})
	if g.is_empty():
		return true
	return g.dinos.size() + g.eggs.size() < Tune.GARDEN_MAX


## Points dinos / decor / eggs at the shown garden's.
func _bind() -> void:
	for id in Tune.GARDEN_ORDER:
		if not gardens.has(id):
			var empty_dinos: Array[DinoData] = []
			gardens[id] = {"dinos": empty_dinos, "decor": Tune.GARDENS[id].decor.map(func(e): return e.duplicate()), "eggs": [], "taken": []}
	# (An early Neon Night put its peach tree in the river: move it to the lawn.)
	if gardens.has("neon"):
		for e in gardens.neon.decor:
			if e.id == "peach_tree" and is_equal_approx(float(e.x), 6.8) and is_equal_approx(float(e.z), -1.8):
				e.x = 3.4
				e.z = -4.4
	# (Neon Night got a treadmill in its front left corner: once, for older saves too.)
	if gardens.has("neon") and not "neon_treadmill" in unlocks:
		unlocks.append("neon_treadmill")
		var has: bool = storage.any(func(e): return e.id == "treadmill") or gardens.neon.decor.any(func(e): return e.id == "treadmill")
		if not has:
			gardens.neon.decor.append({"id": "treadmill", "x": -9.0, "z": 5.4, "rot": 0.0})
	dinos = gardens[garden_id].dinos
	decor = gardens[garden_id].decor
	eggs = gardens[garden_id].eggs


## Goes to another garden (the scene is rebuilt for it). Time there picks
## up where it left off.
func switch_garden(id: String) -> void:
	if id == garden_id or not Tune.GARDENS.has(id) or Loading.up:
		return
	if visited.has(id):
		_move_to(id)
	else:   # (its own looks get ready behind the loading screen)
		var g: Dictionary = Tune.GARDENS[id]
		Loading.over(_move_to.bind(id), "To %s%s!" % ["the " if g.get("the", false) else "", g.label])


func _move_to(id: String) -> void:
	save_game()
	garden_id = id
	_bind()
	loaded_away = 0.0
	save_game()
	get_tree().reload_current_scene()


func all_dino_count() -> int:
	var n := box.size()
	for id in gardens:
		n += gardens[id].dinos.size()
	return n


## Each garden's race track, once it's been bought (Tune.PRACTICE.PRICE).
var new_track := false        # just bought: the garden shows it off when it's rebuilt

func all_dinos() -> Array:
	var out: Array = box + pit
	for id in gardens:
		out.append_array(gardens[id].dinos)
	return out


## The shovel and the watering can (Tune.TOOLS), won in the Beginner cups.
func has_tool(id: String) -> bool:
	return id in unlocks


var late_tools := []          # just given for cups won before there were any: the garden tells you


func has_track(gid: String) -> bool:
	return "track_" + gid in unlocks


func buy_track(gid: String) -> void:
	unlocks.append("track_" + gid)
	save_game()
	if gid == garden_id:   # (the scene is rebuilt with it)
		new_track = true
		loaded_away = 0.0
		get_tree().reload_current_scene()


# ---- The hole, and Dino Storage (hole.gd) ----
# Dinos dropped down the hole wait in `pit` (nobody knows what's become of
# them) until you peek in after the third: they're all fine, in a big cardboard
# box, and that box is Dino Storage from then on.
var pit: Array[DinoData] = []
var hole := {}                # "open": the lights are on; "kept": storage was in use before there was a hole; "at": where it is, per garden


func storage_open() -> bool:
	return hole.get("open", false) or hole.get("kept", false)


## Down it goes. False if it's the only dino you'd have left.
func drop_dino(d: DinoData) -> bool:
	if all_dino_count() - box.size() <= 1:
		return false
	dinos.erase(d)
	d.asleep = false
	(box if hole.get("open", false) else pit).append(d)
	save_game()
	return true


func light_the_hole() -> void:
	hole["open"] = true
	box.append_array(pit)
	pit.clear()
	save_game()


## Moves a dino from the shown garden to another (if it has room).
func move_dino(d: DinoData, to: String) -> bool:
	if to == garden_id or not garden_has_room(to):
		return false
	dinos.erase(d)
	var s: Vector2 = Tune.GARDENS[to].spawn
	d.pos = s + Vector2(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0))
	d.asleep = false
	gardens[to].dinos.append(d)
	save_game()
	return true


## Puts a dino from the shown garden in the Dino Box.
func store_dino(d: DinoData) -> void:
	dinos.erase(d)
	d.asleep = false
	box.append(d)
	save_game()


## Brings a dino out of the Dino Box into the shown garden.
func take_out(d: DinoData) -> bool:
	if not garden_has_room():
		return false
	box.erase(d)
	var s: Vector2 = Tune.GARDENS[garden_id].spawn
	d.pos = s + Vector2(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0))
	dinos.append(d)
	save_game()
	return true


## Lets a dino go for good (never the very last one).
func release_dino(d: DinoData) -> bool:
	if all_dino_count() <= 1:
		return false
	dinos.erase(d)
	box.erase(d)
	save_game()
	return true


## The shop's eggs, restocked every few minutes (with the accessories).
func shop_eggs() -> Array:
	_restock()
	return shop.eggs


## The accessories on sale: Tune.SHOP.GEAR_SLOTS items, each a different
## kind in one color you don't own yet; a new pick at each restock.
## Each is {"it": "kind:color", "sold": bool}.
func shop_gear() -> Array:
	_restock()
	return shop.gear


func _restock() -> void:
	var now := Time.get_unix_time_from_system()
	if now < float(shop.get("restock_at", 0.0)) and not shop.get("eggs", []).is_empty() and shop.has("gear"):
		return
	shop.eggs = []
	for i in Tune.SHOP.EGG_SLOTS:
		var e := Eggs.roll()
		e["sold"] = false
		shop.eggs.append(e)
	shop.gear = _roll_gear()
	shop.restock_at = now + randf_range(Tune.SHOP.RESTOCK_MIN[0], Tune.SHOP.RESTOCK_MIN[1]) * 60.0


func _roll_gear() -> Array:
	var pool := {}   # kind -> weight (kinds that are open and have a color you don't own)
	var have := wardrobe.map(func(it): return Gear.kind_of(it))
	for kind in Tune.ACCESSORIES:
		if not Gear.unlocked(kind):
			continue
		for cid in Gear.colors(kind):
			if not wardrobe.has(Gear.item(kind, cid)):
				var home: bool = Tune.ACCESSORIES[kind].get("garden", "") == garden_id
				pool[kind] = (Tune.SHOP.GEAR_HOME_WEIGHT if home else 1.0) * (1.0 if kind in have else Tune.SHOP.GEAR_NEW_WEIGHT)
				break
	var out := []
	while out.size() < Tune.SHOP.GEAR_SLOTS and not pool.is_empty():
		var total := 0.0
		for k in pool:
			total += pool[k]
		var r := randf() * total
		var kind: String = pool.keys()[0]
		for k in pool:
			r -= pool[k]
			if r <= 0.0:
				kind = k
				break
		pool.erase(kind)
		var colors := []
		for cid in Gear.colors(kind):
			if not wardrobe.has(Gear.item(kind, cid)):
				colors.append(cid)
		var first: String = Tune.ACCESSORIES[kind].get("first", "")
		if first in colors:   # (its own color before any other)
			colors = [first]
		out.append({"it": Gear.item(kind, colors.pick_random()), "sold": false})
	return out


static func huge_id(id: String) -> String:
	return "huge" + id.capitalize()


static func base_fruit(id: String) -> String:
	return id.substr(4).to_lower() if id.begins_with("huge") else id


# ---- Saving ----

func new_game() -> void:
	coins = Tune.SHOP.START_COINS
	basket = {"apple": 2, "peach": 1}
	minigames = {}
	records = {}
	gardens = {}
	box = []
	pit = []
	hole = {}
	garden_id = "orchard"
	_bind()   # (every garden fresh, with its starting decorations)
	storage = []
	wardrobe = []
	unlocks = []
	book = Book.empty()
	shop = {"eggs": [], "restock_at": 0.0}
	var colors := Tune.COLORS.keys()
	colors.erase("teal")
	var c1: String = colors.pick_random()
	colors.erase(c1)
	var c2: String = colors.pick_random()
	if save_path.ends_with("test_save.json") and not OS.get_cmdline_user_args().has("--starteggs"):
		# Test runs start with two dinos, grown up already: most tests need some.
		for q in [["blob", c1, "Pip", Vector2(-1.6, 1.2)], ["triceratops", c2, "Clover", Vector2(1.8, 0.8)]]:
			var d := DinoData.hatch(q[0], Tune.COLORS[q[1]].hex, q[2])
			d.face = {"eyes": "round", "mouth": "none"}
			d.pos = q[3]
			dinos.append(d)
		return
	# Two eggs, about to hatch: who's in them is a surprise.
	for i in 2:
		eggs.append({"color": Tune.COLORS[[c1, c2][i]].hex, "tummy": "", "finish": "plain", "starter": true,
			"left": Tune.STARTER_EGGS[i], "sooner": 0.0, "x": [-3.2, -0.8][i], "z": [0.4, -0.1][i]})


## A name for a new dino that nobody else has (once they've all been used, any).
func fresh_name() -> String:
	var taken := {}
	for d in box + pit:
		taken[d.name] = true
	for id in gardens:
		for d in gardens[id].dinos:
			taken[d.name] = true
	var free: Array = Tune.NAMES.filter(func(n): return not taken.has(n))
	return (free if not free.is_empty() else Tune.NAMES).pick_random()


## The shown garden's own scenery pieces that have been moved or put away
## (they're ordinary decor entries now; make_models.py names).
func scenery_taken() -> Array:
	var g: Dictionary = gardens[garden_id]
	if not g.has("taken"):
		g["taken"] = []
	return g.taken


## Gives a dino another name, wherever the old one was written down too: its
## children's family line, eggs, and its records. False if that's no name.
func rename_dino(d: DinoData, text: String) -> bool:
	var to := DinoData.clean_name(text)
	if to == "" or to == d.name:
		return false
	var was := d.name
	d.name = to
	var all: Array = box + pit
	var eggs_too: Array = []
	for id in gardens:
		all.append_array(gardens[id].dinos)
		eggs_too.append_array(gardens[id].eggs)
	var same := false
	for o in all:
		same = same or o != d and o.name == was
		for p in o.parents:
			if p.get("id", "") == d.id:
				p.name = to
	for e in eggs_too:
		for p in e.get("parents", []):
			if p.get("id", "") == d.id:
				p.name = to
	for k in records:
		if records[k].get("id", "") == d.id:
			records[k].who = to
	Book.renamed(d)
	var lap: Dictionary = minigames.get("lap", {})
	if lap.get("id", "") == d.id or not lap.has("id") and lap.get("who", "") == was and not same:
		lap["who"] = to
	save_game()
	return true


## Web: the game may get opened a second time, in another tab (a friend's link
## does that). Only the newest one plays on: the older one would save over it
## with what it remembers, so it stops, and offers to carry on from there.
func _claim() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(function () {
			var me = Date.now() + '-' + Math.random(), key = 'funkyDinoPlaying:' + location.pathname;
			try { localStorage.setItem(key, me); } catch (e) { }
			window.funkyDinoMine = function () {
				var now = me;
				try { now = localStorage.getItem(key) || me; } catch (e) { }
				if (now === me) return true;
				if (!document.getElementById('funky-other')) {
					var b = document.createElement('button');
					b.id = 'funky-other';
					b.textContent = 'The game is open in another tab. Tap to play here instead.';
					b.style.cssText = 'position:fixed;inset:0;z-index:60;border:0;padding:30px;background:rgba(23,18,31,.86);color:#fff;font:22px/1.4 system-ui,sans-serif';
					b.onclick = function () { location.reload(); };
					document.body.appendChild(b);
				}
				return false;
			};
			document.addEventListener('visibilitychange', function () { if (!document.hidden) window.funkyDinoMine(); });
			window.addEventListener('focus', function () { window.funkyDinoMine(); });
		})();""", true)


func save_game() -> void:
	if save_path.is_empty():   # (--check)
		return
	if OS.has_feature("web") and not JavaScriptBridge.eval("window.funkyDinoMine()", true):
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(save_text())


## The whole game as text: what a save file holds. whole: with the scrapbook's
## photos in it, for a file to keep or take to another device.
func save_text(whole := false) -> String:
	saved_at = Time.get_unix_time_from_system()
	var gs := {}
	for id in gardens:
		gs[id] = {"dinos": gardens[id].dinos.map(func(d): return d.to_dict()),
			"decor": gardens[id].decor, "eggs": gardens[id].eggs, "taken": gardens[id].get("taken", []), "memorials": gardens[id].get("memorials", [])}
	var data := {
		"version": 3, "savedAt": saved_at, "coins": coins, "basket": basket,
		"storage": storage, "muted": muted, "music": music_on, "fastGrow": fast_grow, "passingOn": passing_on,
		"shop": shop, "wardrobe": wardrobe, "unlocks": unlocks, "minigames": minigames, "records": records, "visitors": visitors.map(func(d): return DinoCode.kept(d)),
		"garden": garden_id, "gardens": gs,
		"box": box.map(func(d): return d.to_dict()), "pit": pit.map(func(d): return d.to_dict()), "hole": hole, "book": book,
	}
	if whole:
		data["pictures"] = Book.pack()
	return JSON.stringify(data, "\t")


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		new_game()
		return
	var text := FileAccess.get_file_as_string(save_path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or not (data.has("dinos") or data.has("gardens")):
		# Keep the broken save safe before starting fresh over it.
		_backup(text, "unreadable")
		new_game()
		return
	_backup(text, "opened")
	coins = int(data.get("coins", 0))
	basket = {}
	for k in data.get("basket", {}):
		basket[k] = int(data.basket[k])
	storage = data.get("storage", [])
	wardrobe = data.get("wardrobe", []).map(func(it): return Gear.renamed(String(it)))
	unlocks = data.get("unlocks", [])
	minigames = data.get("minigames", {})
	records = data.get("records", {})
	book = Book.read(data.get("book"))
	visitors.clear()
	for code in data.get("visitors", []):
		var v: Variant = DinoCode.read(str(code))
		if v is DinoData:
			visitors.append(v)
	shop = data.get("shop", {"eggs": [], "restock_at": 0.0})
	for e in shop.get("gear", []):
		e.it = Gear.renamed(String(e.it))
	gardens = {}
	box = []
	for src in data.get("box", []):
		box.append(DinoData.from_dict(src))
	pit = []
	for src in data.get("pit", []):
		pit.append(DinoData.from_dict(src))
	hole = data.get("hole", {"kept": not box.is_empty()})   # (saves from before the hole: dinos already stored stay within reach)
	if data.has("gardens"):
		for id in data.gardens:
			if not Tune.GARDENS.has(id):
				continue
			var g: Dictionary = data.gardens[id]
			var ds: Array[DinoData] = []
			for src in g.get("dinos", []):
				ds.append(DinoData.from_dict(src))
			gardens[id] = {"dinos": ds, "decor": g.get("decor", []), "eggs": g.get("eggs", []), "taken": g.get("taken", []), "memorials": g.get("memorials", [])}
		garden_id = data.get("garden", "orchard")
		if not Tune.GARDENS.has(garden_id):
			garden_id = "orchard"
		_bind()
	else:
		# A save from before there were several gardens: it all goes in the
		# Orchard (the garden it was).
		var ds: Array[DinoData] = []
		for src in data.get("dinos", []):
			ds.append(DinoData.from_dict(src))
		gardens["orchard"] = {"dinos": ds, "decor": data.get("decor", []), "eggs": data.get("eggs", [])}
		garden_id = "orchard"
		_bind()
	if not data.has("decor") and not data.has("gardens"):
		# A save from before the shop: the starting garden, keeping the fruit
		# that was growing on the four plants.
		gardens.orchard.decor = Tune.STARTING_DECOR.map(func(e): return e.duplicate())
		_bind()
		var old: Array = data.get("plants", [])
		for i in mini(4, old.size()):
			decor[i].merge(old[i], true)
	# Old saves had no coins to spend yet.
	if int(data.get("version", 1)) < 2:
		coins = maxi(coins, Tune.SHOP.START_COINS)
	muted = bool(data.get("muted", false))
	music_on = bool(data.get("music", true))
	fast_grow = bool(data.get("fastGrow", false))
	passing_on = bool(data.get("passingOn", false))
	if all_dino_count() == 0 and not gardens.values().any(func(g): return not g.eggs.is_empty()):   # (the last one may be an egg just now)
		new_game()
	Cups.late_jackets(all_dinos())
	late_tools = Cups.late_tools(all_dinos())
	if not data.has("book"):   # (from before there was a scrapbook: everything you've found already is in it)
		Book.look(true)
	saved_at = float(data.get("savedAt", Time.get_unix_time_from_system()))
	loaded_away = maxf(0.0, Time.get_unix_time_from_system() - saved_at)
	_catch_up(loaded_away)


## Time away: needs drain at a quarter speed and stop at a floor, so you
## come back to hungry dinos, not starving ones. They don't get older meanwhile,
## so they only miss you a little: Love drops by AWAY_LOVE at the most, however long
## you were gone. (Fruit catches up in the
## garden, which knows the plants.)
func _catch_up(seconds: float) -> void:
	var minutes := seconds / 60.0 * Tune.DRAIN.AWAY_SPEED
	for d in dinos:
		for pair in [["fullness", Tune.DRAIN.FULLNESS_PER_MIN], ["rest", d.tire(minutes) / maxf(minutes, 0.001)],
				["affection", Tune.DRAIN.AFFECTION_PER_MIN]]:
			var now: float = d.get(pair[0])
			var least: float = Tune.DRAIN.AWAY_FLOOR
			if pair[0] == "affection":
				least = maxf(Tune.DRAIN.AWAY_LOVE_FLOOR, now - Tune.DRAIN.AWAY_LOVE)
			if now > least:
				d.set(pair[0], maxf(least, now - pair[1] * minutes))


func _backup(text: String, why: String) -> void:
	if save_path.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var name := "%s/save_%d_%s.json" % [BACKUP_DIR, Time.get_unix_time_from_system(), why]
	var f := FileAccess.open(name, FileAccess.WRITE)
	if f:
		f.store_string(text)
	# Keep the newest few and one a day before that (an unreadable save is never dropped).
	var files := Array(DirAccess.get_files_at(BACKUP_DIR)).filter(func(n): return not n.contains("unreadable"))
	files.sort()
	files.reverse()
	var days := []   # (the newest few, and the last one of each of the days before)
	for i in files.size():
		var day := int(float(files[i].split("_")[1]) / 86400.0)
		if i < Tune.SAVE.BACKUPS or not day in days and days.size() < Tune.SAVE.BACKUP_DAYS:
			if not day in days:
				days.append(day)
			continue
		DirAccess.remove_absolute(BACKUP_DIR + "/" + files[i])


# ---- Save files ----

## Is this text a game we can play? {"ok"} and, if so, who's in it ("names"),
## "coins" and when it was saved ("when", unix time); if not, "why".
func check_save(text: String) -> Dictionary:
	var no := func(why: String) -> Dictionary: return {"ok": false, "why": why}
	if text.strip_edges() == "" or text.length() > 8000000:
		return no.call("That file can't be read.")
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return no.call("That's not a Funky Dino World save.")
	var data: Dictionary = json.data
	if not (data.has("dinos") or data.has("gardens")):
		return no.call("That's not a Funky Dino World save.")
	if typeof(data.get("version", 1)) == TYPE_FLOAT and float(data.get("version", 1)) > 3.0:
		return no.call("That save is from a newer version of the game.")
	var kinds := {"coins": TYPE_FLOAT, "basket": TYPE_DICTIONARY, "storage": TYPE_ARRAY, "wardrobe": TYPE_ARRAY, "unlocks": TYPE_ARRAY,
		"minigames": TYPE_DICTIONARY, "records": TYPE_DICTIONARY, "visitors": TYPE_ARRAY, "shop": TYPE_DICTIONARY, "box": TYPE_ARRAY, "pit": TYPE_ARRAY, "hole": TYPE_DICTIONARY, "gardens": TYPE_DICTIONARY, "book": TYPE_DICTIONARY, "pictures": TYPE_DICTIONARY,
		"dinos": TYPE_ARRAY, "decor": TYPE_ARRAY, "eggs": TYPE_ARRAY, "savedAt": TYPE_FLOAT, "garden": TYPE_STRING}
	for k in kinds:
		if data.has(k) and typeof(data[k]) != kinds[k]:
			return no.call("That save is damaged (%s)." % k)
	var places: Array = [data] + data.get("gardens", {}).values()
	var found: Array = data.get("box", []) + data.get("pit", [])
	var eggs_there := 0   # (a new game starts with only eggs)
	for g in places:
		if typeof(g) != TYPE_DICTIONARY:
			return no.call("That save is damaged (gardens).")
		for k in ["dinos", "decor", "eggs"]:
			if typeof(g.get(k, [])) != TYPE_ARRAY or g.get(k, []).any(func(x): return typeof(x) != TYPE_DICTIONARY):
				return no.call("That save is damaged (%s)." % k)
		for e in g.get("decor", []):
			if typeof(e.get("id")) != TYPE_STRING:
				return no.call("That save is damaged (decor).")
		found.append_array(g.get("dinos", []))
		eggs_there += g.get("eggs", []).size()
		for e in g.get("eggs", []):   # (a dino waiting to be born again)
			if typeof(e.get("reborn")) == TYPE_DICTIONARY:
				found.append(e.reborn)
	if found.is_empty() and eggs_there == 0 or found.size() > 400:
		return no.call("There are no dinos in that save.")
	var like: Dictionary = JSON.parse_string(JSON.stringify(DinoData.hatch("blob", "#80a8a0", "Dino").to_dict()))
	for d in found:
		if typeof(d) != TYPE_DICTIONARY or not Tune.SPECIES.has(d.get("species", "blob")) or not Color.html_is_valid(str(d.get("color", "#80a8a0"))):
			return no.call("That save has a dino this game doesn't know.")
		for k in like:
			if d.has(k) and like[k] != null and d[k] != null and typeof(d[k]) != typeof(like[k]):
				return no.call("That save is damaged (a dino's %s)." % k)
	return {"ok": true, "text": text, "names": found.map(func(d): return DinoData.clean_name(str(d.get("name", "Dino")))),
		"coins": int(data.get("coins", 0)), "when": float(data.get("savedAt", 0.0))}


## Plays another game instead of this one (which is kept as a backup).
func switch_to(text: String) -> bool:
	if not check_save(text).ok:
		return false
	save_game()
	_backup(FileAccess.get_file_as_string(save_path), "before_load")
	var data: Dictionary = JSON.parse_string(text)
	if data.has("pictures"):   # (the scrapbook's photos go back beside the save)
		Book.unpack(data.pictures)
		data.erase("pictures")
		text = JSON.stringify(data, "\t")
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(text)
	f.close()
	load_game()
	save_game()
	get_tree().reload_current_scene()
	return true


## The backups there are, newest first: [{"path", "when", "why"}].
func backups() -> Array:
	var out := []
	for n in DirAccess.get_files_at(BACKUP_DIR) if DirAccess.dir_exists_absolute(BACKUP_DIR) else PackedStringArray():
		var bits := n.trim_suffix(".json").split("_", true, 2)
		if bits.size() == 3 and n.ends_with(".json"):
			out.append({"path": BACKUP_DIR + "/" + n, "when": float(bits[1]), "why": bits[2]})
	out.sort_custom(func(a, b): return a.when > b.when)
	return out


func start_over() -> void:
	if FileAccess.file_exists(save_path):
		_backup(FileAccess.get_file_as_string(save_path), "before_start_over")
	new_game()
	save_game()
	get_tree().reload_current_scene()
