extends SceneTree
# Sleeping neckwear: today's beside a version cut from the sleeping skin itself.
class Stub extends Node3D:
	var cam: Camera3D
	func ground_height(_p): return 0.0
	func in_pond(_p, _m = 0.0): return false
	func camera_position(): return cam.global_position if cam else Vector3(0, 3, 6)
	func _get(p): return null
var out := ""
var knobs := {}
var vp: SubViewport
var stub
var dinos := []
var n := 0
var views := [["front", 0.75], ["back", -2.2]]
var vi := 0
func _initialize(): call_deferred("_go")
func _go():
	var args := OS.get_cmdline_user_args()
	out = args[1]
	var L = load("res://scripts/look.gd")
	vp = SubViewport.new(); vp.size = Vector2i(2500, 1640); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var we := WorldEnvironment.new(); we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color("#9fd88a")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color("#fff2ea"); we.environment.ambient_light_energy = L.light(1.0); vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -25, 0); sun.light_energy = L.light(1.35); vp.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 8.2; cam.far = 200; vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 40 * sin(0.42), 40 * cos(0.42)), Vector3.ZERO)
	stub = Stub.new(); stub.cam = cam; vp.add_child(stub)
	var cols := ["#a07cd8", "#f2a6c8", "#f0a050", "#7cb8f0", "#8fe8b8"]
	var row := 0
	for g in ["bandana:red", "scarf:red"]:
		for draft in [false, true]:
			var c := 0
			for sp in ["triceratops", "blob", "run_dino", "swim_dino", "flyno"]:
				var d = load("res://scripts/dino_data.gd").hatch(sp, cols[c], "A")
				d.baby = false; d.grow = 1.0; d.finish = ""; d.face = {}; d.asleep = true; d.accessories = {"neck": g}
				var w = load("res://scripts/dino.gd").new()
				w.garden = stub
				vp.add_child(w)
				w.setup(d, stub)
				w.set_process(false)
				w.position = Vector3((c - 2) * 2.45, 0, 0) + cam.basis.y * (3.0 - row * 2.05) - Vector3(0, 0.2, 0)
				w.set_meta("draft", [draft, g])
				dinos.append(w); c += 1
			row += 1
func _process(_dt):
	if dinos.is_empty(): return false
	n += 1
	if n == 1:
		for w in dinos: w._face = views[vi][1]; w._face_goal = views[vi][1]; w.rotation.y = views[vi][1]
	if n == 3 and vi == 0:
		for w in dinos:
			for k in 3: w.call("_animate", 0.01) if w.has_method("_animate") else null
			for l in w.find_children("*", "Label3D", true, false): l.visible = false
			if w.get_meta("draft")[0]: load(out + "/cut.gd").new().swap(w, w.get_meta("draft")[1])
	if n > 10:
		vp.get_texture().get_image().save_png("%s/%s.png" % [out, views[vi][0]]); n = 0; vi += 1
		if vi >= views.size(): return true
	return false
