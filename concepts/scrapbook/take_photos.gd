extends SceneTree
## Concept only: full-length photos of the dinos (see-through background) for the scrapbook and dino dreams
## drafts. Never touches a save.
## godot --path godot --script <this file> -- --check --out=DIR [--only=evo|rest]

const COLORS := {"baby": "#f6a5b8", "blob": "#7fc4b0", "triceratops": "#f2a65a", "flyno": "#9f9be8", "swim_dino": "#6fb7e0", "run_dino": "#f2cf5b"}
var out := ""
var only := ""
var shots := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--only="): only = a.trim_prefix("--only=")
	_go.call_deferred()


func _dino(sp: String, hex: String, more := {}) -> RefCounted:
	var D: GDScript = load("res://scripts/dino_data.gd")
	var d = D.hatch("blob" if sp == "baby" else sp, hex, "Pip")
	d.baby = sp == "baby"
	d.grow = 0.15 if d.baby else 1.0
	d.age_min = 3.0 * root.get_node("Game").year_min
	d.stats.fly = 40
	d.face = {}
	for k in more:
		d.set(k, more[k])
	return d


func _go() -> void:
	var C: GDScript = load("res://scripts/cups.gd")
	if only != "evo":
		for sp in COLORS:
			shots.append([sp, _dino(sp, COLORS[sp]), ""])
		for f in [["pearl", "shiny", "#f4b6cf"], ["opal", "jewel", "#9fd6e8"]]:
			shots.append([f[0], _dino("blob", f[2], {"finish": f[1]}), ""])
		for r in ["bramble", "thistle", "burr", "nettle", "holly", "edelweiss", "teasel", "sundew"]:
			shots.append(["rival_" + r, C.rival(r), ""])
		shots.append(["dress", _dino("flyno", "#f4a3a0", {"accessories": {"head": "flower_crown:pink"}}), ""])
	if only != "rest":
		for sp in ["blob", "triceratops", "flyno", "swim_dino", "run_dino"]:
			for s in ["swim", "fly", "run", "power"]:
				shots.append(["%s_%s" % [sp, s], _dino(sp, COLORS[sp], {"align": {s: 1.0}}), ""])
	for s in shots:
		await _photo(s[0], s[1], s[2])
	quit()


func _photo(id: String, d: RefCounted, pose: String) -> void:
	var L: GDScript = load("res://scripts/look.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 900)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("#fff2ea")
	we.environment.ambient_light_energy = 0.46
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -30, 0)
	sun.light_energy = L.light(0.95)
	vp.add_child(sun)
	var who = load("res://scripts/racer.gd").new()
	vp.add_child(who)
	who.setup(d)
	who._next_blink = 99.0
	who.rotation.y = 0.75 * (-1.0 if id == "rival_thistle" else 1.0)
	if pose != "":
		who.manner = "playful"
		who.strike(pose)
	var cam := Camera3D.new()
	cam.fov = 28.0 if id in ["rival_thistle", "swim_dino_swim", "flyno_fly"] else 24.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.75, 7.6), Vector3(0, 1.02, 0))
	for i in (38 if pose != "" else 8):
		await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	var r := im.get_used_rect()
	if r.position.x <= 0 or r.position.y <= 0 or r.end.x >= 900 or r.end.y >= 900:
		print("CUT OFF ", id, r)
	im.get_region(r.grow(6).intersection(Rect2i(0, 0, 900, 900))).save_png("%s/%s.png" % [out, id])
	vp.queue_free()
