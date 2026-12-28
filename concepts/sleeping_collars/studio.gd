extends SceneTree
# Sleeping clothes, close up, through the game's kind of camera, one dino at a time.
# -- --check OUTDIR TAG(draft if starts with d) items,comma [views] [species]
class Stub extends Node3D:
	var cam: Camera3D
	func ground_height(_p): return 0.0
	func in_pond(_p, _m = 0.0): return false
	func camera_position(): return cam.global_position if cam else Vector3(0, 3, 6)
	func _get(p): return null
const VIEWS := {"front": 0.75, "side": 2.3, "back": -2.2, "face": 0.0, "far": -0.8}
const CELL := Vector2i(620, 470)
var STAND := false
var species := ["triceratops", "blob", "run_dino", "swim_dino", "flyno"]
func _initialize(): call_deferred("_go")
func _go():
	var args := OS.get_cmdline_user_args()
	var out := args[1]; var tag := args[2]; var items := args[3].split(",")
	var views: Array = Array(args[4].split(",")) if args.size() > 4 else ["front", "side", "back"]
	if args.size() > 5: species = Array(args[5].split(","))
	var L = load("res://scripts/look.gd")
	var vp := SubViewport.new(); vp.size = CELL; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var we := WorldEnvironment.new(); we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color("#9fd88a")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color("#fff2ea"); we.environment.ambient_light_energy = L.light(1.0); vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -25, 0); sun.light_energy = L.light(1.35); vp.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 28; vp.add_child(cam)
	var stub = Stub.new(); stub.cam = cam; vp.add_child(stub)
	var cols := {"triceratops": "#a07cd8", "blob": "#f2a6c8", "run_dino": "#8fe8b8", "swim_dino": "#7cb8f0", "flyno": "#f0a050"}
	var fixer = load(out + "/collar.gd").new() if tag.begins_with("d") else null
	var right = load(out + "/collar.gd").new() if tag.begins_with("up2") else null
	var sheets := {}
	for v in views: sheets[v] = Image.create(CELL.x * species.size(), CELL.y * items.size(), false, Image.FORMAT_RGBA8)
	if tag == "bake": fixer = load(out + "/collar.gd").new(); fixer.BAKE = true
	for r in items.size():
		for c in species.size():
			var sp: String = species[c]
			var d = load("res://scripts/dino_data.gd").hatch(sp, cols[sp], "A")
			d.baby = false; d.grow = 1.0; d.finish = ""; d.face = {}; d.asleep = not tag.begins_with("up"); d.accessories = {}
			for one: String in items[r].split("+"):
				d.accessories["neck" if one.begins_with("scarf") or one.begins_with("bandana") else "body"] = one
			var w = load("res://scripts/dino.gd").new()
			w.garden = stub; vp.add_child(w); w.setup(d, stub); w.set_process(false)
			for v in views:
				var a: float = VIEWS[v]
				w._face = a; w._face_goal = a; w.rotation.y = a
				cam.look_at_from_position(Vector3(0, 0.35, 0) + Vector3(0, sin(0.6), cos(0.6)) * 4.6, Vector3(0, 0.35, 0))
				for k in 3: w.call("_animate", 0.01)
				for l in w.find_children("*", "Label3D", true, false): l.visible = false
				if right: right.sweater(w)
				if tag == "bake":
					fixer.swap(w); break
				if fixer and not w.has_meta("fixed"):
					w.set_meta("fixed", true); fixer.swap(w)
				await process_frame; await process_frame; await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
				sheets[v].blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(c, r) * CELL)
			w.free()
	for v in (views if tag != "bake" else []): sheets[v].save_png("%s/%s_%s.png" % [out, tag, v])
	quit()
