extends SceneTree
## Photographs every decoration, tree and piece of scenery from its 3D model
## for the shop and the Decorate tray: art/ui/things/<id>.webp (and
## <id>_<garden>.webp for the ones each garden has its own version of).
## Run it again after changing a model or adding decor:
##   godot --path godot --script res://tools/draw_things.gd -- --check [--only=lantern,fence]
const BIG := 512
const SMALL := 160
const INK := 9.0         # bold ink lines, so they still read when small

var jobs := []           # [picture name, model maker]
var vp: SubViewport
var cam: Camera3D
var sun: DirectionalLight3D
var thing: Node3D
var i := -1
var wait := 0
var L: GDScript


func _initialize() -> void:
	call_deferred("_setup")


func _setup() -> void:
	L = load("res://scripts/look.gd")
	var tune = root.get_node("Tune")
	var D = load("res://scripts/decor.gd")
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.get_slice("=", 1).split(","))
	var pieces := {}     # kind of scenery -> its first piece in any garden
	for g in tune.GARDEN_ORDER:
		var path: String = "res://models/garden_layout%s.json" % ("" if g == "orchard" else "_" + g)
		for s in JSON.parse_string(FileAccess.get_file_as_string(path)).get("scenery", []):
			if not pieces.has("scn_" + String(s[1])):
				pieces["scn_" + String(s[1])] = "%s/%s" % [g, s[0]]
	for id in tune.DECOR:
		if not only.is_empty() and not id in only:
			continue
		var info: Dictionary = tune.DECOR[id]
		if info.has("model"):
			jobs.append([id, func(): return load("res://models/%s.glb" % info.model).instantiate()])
			continue
		if info.get("scenery", false):
			if pieces.has(id):
				jobs.append([id, func(): return D.scenery_piece(pieces[id])])
			continue
		jobs.append([id, func(): return load("res://models/%s.glb" % id).instantiate()])
		for s in tune.PLANT_STAGES.get(info.get("plant", ""), []):   # (and growing up; seeds have a packet instead: make_packets.py)
			if not s.id in ["", "seed"]:
				jobs.append(["%s_%s" % [id, s.id], func(): return load("res://models/%s_%s.glb" % [id, s.id]).instantiate(), "growing"])
		for g in tune.GARDEN_ORDER:
			var own := "res://models/%s_%s.glb" % [id, g]
			if ResourceLoader.exists(own):
				jobs.append(["%s_%s" % [id, g], func(): return load(own).instantiate()])
	for id in tune.TOOLS.ORDER:   # (for the race results, when you win one)
		if only.is_empty() or id in only:
			jobs.append([id, func(): return load("res://models/%s.glb" % id).instantiate(), "tool"])
	vp = SubViewport.new()
	vp.size = Vector2i(BIG, BIG)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#fff4ea")
	env.environment.ambient_light_energy = 0.55
	vp.add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 200.0
	vp.add_child(cam)
	DirAccess.make_dir_recursive_absolute("res://art/ui/things")
	i = 0


func _show(job: Array) -> void:
	thing = job[1].call()
	vp.add_child(thing)
	var info: Dictionary = root.get_node("Tune").DECOR.get(job[0], {})
	if info.has("plant") or job.size() > 2:
		L.dress_plant(thing, 2.5)
	else:
		L.dress(thing, float(info.get("line", 2.5)), info.get("smooth_line", false))
	if info.has("snow"):
		L.snow(thing, info.snow)
	if info.has("fruit"):   # trees and bushes, full of ripe fruit
		for s in thing.find_children("Spot_*", "", true, false):
			var f = load("res://scripts/fruit_look.gd").make(info.fruit)
			s.add_child(f)
	var box := AABB()
	for mi in L.meshes(thing):
		if mi.name == "InkLine":
			if info.has("plant"):   # (theirs is a mesh of its own: Look._smooth_outline)
				var line: ShaderMaterial = mi.material_override.duplicate()
				line.set_shader_parameter("width", INK)
				mi.material_override = line
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
		var m: ShaderMaterial = L.own(mi)
		if m and m.next_pass is ShaderMaterial:
			m.next_pass.set_shader_parameter("width", INK)
	# From a little above and to the side, just big enough to fill the picture.
	var mid := box.get_center()
	cam.look_at_from_position(mid + Vector3(0.45, 0.42, 1.0).normalized() * 60.0, mid)
	var r := Rect2()
	for k in 8:
		var p := cam.global_transform.affine_inverse() * box.get_endpoint(k)
		r = Rect2(p.x, p.y, 0, 0) if k == 0 else r.expand(Vector2(p.x, p.y))
	cam.size = maxf(maxf(r.size.x, r.size.y), 0.1) * 1.1
	cam.position += cam.global_transform.basis * Vector3(r.get_center().x, r.get_center().y, 0)


func _process(_d: float) -> bool:
	if i < 0:
		return false
	if i >= jobs.size():
		print("drew ", jobs.size(), " things")
		return true
	if thing == null:
		_show(jobs[i])
		wait = 0
	wait += 1
	if wait > 4:
		var img := vp.get_texture().get_image()
		var used := img.get_used_rect()   # trimmed to what shows, then squared
		if used.size.x > 4:
			var side := maxi(used.size.x, used.size.y) + 12
			var sq := Image.create_empty(side, side, false, img.get_format())
			sq.blit_rect(img, used, Vector2i((side - used.size.x) / 2, (side - used.size.y) / 2))
			img = sq
		img.resize(SMALL, SMALL, Image.INTERPOLATE_LANCZOS)
		img.save_webp("res://art/ui/things/%s.webp" % jobs[i][0], true, 0.88)
		thing.free()
		thing = null
		i += 1
	return false
