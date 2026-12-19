extends Node
## The game's shared state (autoload "Game"): coins, the fruit basket, the
## dinos and the garden's fruit, plus saving. Saves are JSON in Godot's user
## folder (Project > Open User Data Folder), every few seconds and on quit,
## with the newest few kept as backups each time the game opens.

signal message(text: String)
signal trained(d: DinoData, stat: String, leveled: int)
signal basket_changed
signal coins_changed
signal eggs_changed

var save_path := "user://save.json"
const BACKUP_DIR := "user://backups"

var coins := 0
var basket := {"apple": 2, "peach": 1}   # fruit id -> how many ("hugeApple" for huge ones)
var dinos: Array[DinoData] = []
var decor := []                          # placed things: {"id", "x", "z", "rot"} (+ "growth", "huge" for plants)
var storage := []                        # bought or put away, not placed (same entries)
var wardrobe: Array = []           # accessories owned: "kind:color" (Gear)
var eggs := []                           # eggs in the garden: an egg (see Eggs) + "x", "z", "left" (seconds), "rocks"
var shop := {"eggs": [], "restock_at": 0.0}   # eggs on sale (each with "sold"), and when they're restocked
var muted := false
var fast_grow := false                    # testing: babies grow up in minutes
var saved_at := 0.0                      # unix time of the last save (for catching up)
var loaded_away := 0.0                   # seconds the game was closed (set by load)

var _save_timer := 0.0


func _ready() -> void:
	# Test runs from the command line (--shot=...) never touch your real save.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot"):
			save_path = "user://test_save.json"
			DirAccess.remove_absolute(save_path)
	load_game()


func _process(delta: float) -> void:
	_save_timer += delta
	if _save_timer >= Tune.SAVE.EVERY:
		_save_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func _exit_tree() -> void:
	save_game()


func say(text: String) -> void:
	message.emit(text)


## Trains a stat and tells the UI (for the exp note and level-up sounds).
func train(d: DinoData, stat: String, sections: int) -> void:
	var leveled := d.train(stat, sections)
	trained.emit(d, stat, leveled)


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


func garden_has_room() -> bool:
	return dinos.size() + eggs.size() < 6


## The shop's eggs, restocked every few minutes.
func shop_eggs() -> Array:
	var now := Time.get_unix_time_from_system()
	if now >= float(shop.get("restock_at", 0.0)) or shop.get("eggs", []).is_empty():
		shop.eggs = []
		for i in Tune.SHOP.EGG_SLOTS:
			var e := Eggs.roll()
			e["sold"] = false
			shop.eggs.append(e)
		shop.restock_at = now + randf_range(Tune.SHOP.RESTOCK_MIN[0], Tune.SHOP.RESTOCK_MIN[1]) * 60.0
	return shop.eggs


static func huge_id(id: String) -> String:
	return "huge" + id.capitalize()


static func base_fruit(id: String) -> String:
	return id.substr(4).to_lower() if id.begins_with("huge") else id


# ---- Saving ----

func new_game() -> void:
	coins = Tune.SHOP.START_COINS
	basket = {"apple": 2, "peach": 1}
	decor = Tune.STARTING_DECOR.map(func(e): return e.duplicate())
	storage = []
	wardrobe = []
	eggs = []
	shop = {"eggs": [], "restock_at": 0.0}
	var colors := Tune.COLORS.keys()
	colors.erase("teal")
	var c1: String = colors.pick_random()
	colors.erase(c1)
	var c2: String = colors.pick_random()
	# The prototype's starters: one blob and one triceratops, for practice.
	dinos = [
		DinoData.hatch("blob", Tune.COLORS[c1].hex, "Pip"),
		DinoData.hatch("triceratops", Tune.COLORS[c2].hex, "Clover"),
	]
	dinos[0].pos = Vector2(-1.6, 1.2)
	dinos[1].pos = Vector2(1.8, 0.8)


func save_game() -> void:
	saved_at = Time.get_unix_time_from_system()
	var data := {
		"version": 2, "savedAt": saved_at, "coins": coins, "basket": basket,
		"decor": decor, "storage": storage, "muted": muted, "fastGrow": fast_grow,
		"eggs": eggs, "shop": shop, "wardrobe": wardrobe,
		"dinos": dinos.map(func(d): return d.to_dict()),
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		new_game()
		return
	var text := FileAccess.get_file_as_string(save_path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or not data.has("dinos"):
		# Keep the broken save safe before starting fresh over it.
		_backup(text, "unreadable")
		new_game()
		return
	_backup(text, "opened")
	coins = int(data.get("coins", 0))
	basket = {}
	for k in data.get("basket", {}):
		basket[k] = int(data.basket[k])
	decor = data.get("decor", [])
	storage = data.get("storage", [])
	wardrobe = data.get("wardrobe", [])
	eggs = data.get("eggs", [])
	shop = data.get("shop", {"eggs": [], "restock_at": 0.0})
	if not data.has("decor"):
		# A save from before the shop: the starting garden, keeping the fruit
		# that was growing on the four plants.
		decor = Tune.STARTING_DECOR.map(func(e): return e.duplicate())
		var old: Array = data.get("plants", [])
		for i in mini(4, old.size()):
			decor[i].merge(old[i], true)
	# Old saves had no coins to spend yet.
	if int(data.get("version", 1)) < 2:
		coins = maxi(coins, Tune.SHOP.START_COINS)
	muted = bool(data.get("muted", false))
	fast_grow = bool(data.get("fastGrow", false))
	dinos = []
	for src in data.get("dinos", []):
		dinos.append(DinoData.from_dict(src))
	if dinos.is_empty():
		new_game()
	saved_at = float(data.get("savedAt", Time.get_unix_time_from_system()))
	loaded_away = maxf(0.0, Time.get_unix_time_from_system() - saved_at)
	_catch_up(loaded_away)


## Time away: needs drain at a quarter speed and stop at a floor, so you
## come back to hungry dinos, not starving ones. (Fruit catches up in the
## garden, which knows the plants.)
func _catch_up(seconds: float) -> void:
	var minutes := seconds / 60.0 * Tune.DRAIN.AWAY_SPEED
	var floor_v: float = Tune.DRAIN.AWAY_FLOOR
	for d in dinos:
		for pair in [["fullness", Tune.DRAIN.FULLNESS_PER_MIN], ["rest", Tune.DRAIN.REST_PER_MIN],
				["affection", Tune.DRAIN.AFFECTION_PER_MIN]]:
			var now: float = d.get(pair[0])
			if now > floor_v:
				d.set(pair[0], maxf(floor_v, now - pair[1] * minutes))


func _backup(text: String, why: String) -> void:
	if save_path != "user://save.json":
		return
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var name := "%s/save_%d_%s.json" % [BACKUP_DIR, Time.get_unix_time_from_system(), why]
	var f := FileAccess.open(name, FileAccess.WRITE)
	if f:
		f.store_string(text)
	# Keep the newest few (an unreadable save is never dropped).
	var files := Array(DirAccess.get_files_at(BACKUP_DIR)).filter(func(n): return not n.contains("unreadable"))
	files.sort()
	while files.size() > Tune.SAVE.BACKUPS:
		DirAccess.remove_absolute(BACKUP_DIR + "/" + files.pop_front())


func start_over() -> void:
	if FileAccess.file_exists(save_path):
		_backup(FileAccess.get_file_as_string(save_path), "before_start_over")
	new_game()
	save_game()
	get_tree().reload_current_scene()
