extends SceneTree
## Concept only: snapshots of the real garden for the scrapbook's memories (a test run: its own save).
## godot --path godot --script <this file> --resolution 900x900 -- --shot=none --wait=9999 --hour=12 [--birthday …]
## with OUT (the picture), AT (seconds to wait), FAR (how far the camera stands), WHO (which dinos to frame: "0,1").
var t := 0.0
var left := -1
var planted := false
var posed := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/garden.tscn")


func _process(d: float) -> bool:
	t += d
	var g := current_scene
	if g == null or not g.is_node_ready():
		return false
	if not planted and OS.has_environment("PLANT") and not g.dinos.is_empty():   # (something for them to look after)
		planted = true
		g._add_item({"id": "apple_tree", "x": g.dinos[0].position.x + 1.5, "z": g.dinos[0].position.z + 0.6, "age": 700.0})
	if not posed and OS.has_environment("SPOT") and t > float(OS.get_environment("AT")) - 1.5:   # (side by side, turned our way)
		posed = true
		var at := OS.get_environment("SPOT").split_floats(",")
		for i in g.dinos.size():
			var who = g.dinos[i]
			if OS.has_environment("WEAR"):
				who.data.accessories = {"head": OS.get_environment("WEAR").split(",")[i % 2]}
				who._build_model()
			who.cancel()
			who._next_think = 1e9
			who.position = Vector3(at[0] + (-0.95 if i == 0 else 0.95), 0.0, at[1]) if i < 2 else Vector3(30, 0, 30)
			who._face_toward(Vector3(at[0], 0, at[1] + 1.1))
			who._happy = 9.0
			if OS.has_environment("HOP") and i == 0:
				who.hop(2.0)
	if t > float(OS.get_environment("AT")):
		g.hud.visible = OS.has_environment("HUD")
		if g.hud.visible:
			g.hud.frame.say(OS.get_environment("HUD"))
		g.set_process(false)
		if g.get("_ring"):
			g._ring.visible = false
		var mid := Vector3.ZERO
		var who := OS.get_environment("WHO").split(",", false)
		for i in who:
			mid += g.dinos[int(i)].global_position / who.size()
		mid.x += float(OS.get_environment("SHIFT")) if OS.has_environment("SHIFT") else 0.0
		var far := float(OS.get_environment("FAR"))
		g.camera.v_offset = 0.0
		g.camera.h_offset = 0.0
		g.camera.look_at_from_position(mid + Vector3(0.25, 0.55, 1.0).normalized() * far, mid + Vector3(0, float(OS.get_environment("UP")) if OS.has_environment("UP") else 0.75, 0))
		g.camera.fov = 30.0
		left = 6 if left < 0 else left - 1
		if left == 0:
			root.get_texture().get_image().save_png(OS.get_environment("OUT"))
			quit()
	return false
