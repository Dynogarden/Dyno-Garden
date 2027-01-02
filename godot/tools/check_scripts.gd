extends Node
## Loads every game script once and quits with code 1 if any has a mistake
## (a typo, a missing name). The test server (tools/test_server.py) runs it
## before each web build, because Godot exports broken scripts without a word.
## It's a scene so the game's autoloads (Game, Tune, Sfx...) are there, and
## --check keeps Game from reading or writing any save:
##     godot --headless --path godot res://tools/check_scripts.tscn -- --check

func _ready() -> void:
	var bad: Array[String] = []
	for dir: String in ["res://scripts", "res://player"]:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var path: String = dir + "/" + f
			var s := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
			if s == null or not s.can_instantiate():
				bad.append(path)
	if bad.is_empty():
		print("SCRIPTS OK")
		get_tree().quit(0)
	else:
		print("SCRIPTS BROKEN: ", ", ".join(bad))
		get_tree().quit(1)
