class_name WarmUp
extends Node
## Gets Dino Storage's looks ready while you're in the garden, so opening it
## doesn't make the game stop for a moment. The graphics chip prepares each
## look the first time it's drawn, once for every mix of lights it's seen in,
## and doing all of the garage's at once took over a second. So here they're
## drawn one at a time, every EVERY_S, in a picture nobody sees, lit the way
## the garage is (garage.gd). Started by hole.gd once there's a Dino Storage.
## (What the ride up needs in the garden: Sunk.warm.)

const EVERY_S := 0.4
const WAIT_S := 2.5
static var _done := false
var _view: SubViewport
var _things: Array[Node3D] = []
var _last: Node3D
var _wait := WAIT_S


static func start(garden: Node) -> void:
	if not _done:
		_done = true
		garden.add_child(WarmUp.new())


func _ready() -> void:
	var G: Dictionary = Tune.GARAGE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.size = Vector2i(32, 32)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var cam := Camera3D.new()
	cam.environment = Garage.environment()
	_view.add_child(cam)
	cam.position = Vector3(0, 0, 40)
	cam.fov = 60.0
	var back := DirectionalLight3D.new()
	back.light_color = G.DARK_LIGHT
	back.light_energy = Look.light(G.DARK)
	_view.add_child(back)
	var spot := SpotLight3D.new()   # (over the first spot only…)
	spot.position = Vector3(-14, 3, 0)
	spot.rotation.x = -PI * 0.5
	spot.spot_range = 6.0
	_view.add_child(spot)
	for x in [-14.0, 0.0]:   # (…and these over the first two; none over the third)
		var o := OmniLight3D.new()
		o.position = Vector3(x, 1, 0)
		o.omni_range = 5.0
		_view.add_child(o)
	for make: Callable in [_box.bind(Look.flat(Color.WHITE, 2.0), false), _box.bind(Look.skin(), true), _box.bind(Look.flat(Color.WHITE, 2.0), true),
			words.bind(false, false), words.bind(true, false), words.bind(true, true), _box.bind(_shader("spot_beam"), false), _box.bind(_shader("hole"), false),
			func(): return Look.contact_shadow(0.9)]:
		for x in [-14.0, 0.0, 14.0]:
			var n: Node3D = make.call()
			n.position = Vector3(x, 0, 0)
			n.visible = false
			_view.add_child(n)
			_things.append(n)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not Screen.fingers.is_empty():   # (never while you're dragging something)
		return
	_wait = EVERY_S
	if _things.is_empty():
		queue_free()
		return
	_things[0].visible = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _last:
		_last.queue_free()
	_last = _things.pop_front()


func _box(m: Material, sunk: bool) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.material_override = m
	var own := Node3D.new()
	own.add_child(mi)
	if sunk:
		Sunk.dress(own)
	return own


func _shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % path)
	return m


## Words painted on things, or floating over a dino (Zzz, "!").
static func words(floating: bool, on_top: bool) -> Label3D:
	var l := Label3D.new()
	l.text = "1"
	l.font = Look.hand_font()
	l.shaded = not floating
	l.outline_size = 12 if floating else 0
	l.no_depth_test = on_top
	if floating:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return l


func _exit_tree() -> void:
	if not _things.is_empty():   # (left the garden before it was through: again in the next one)
		_done = false
