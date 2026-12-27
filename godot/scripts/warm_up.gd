class_name WarmUp
extends Node
## Gets looks ready before they're needed, in a picture nobody sees. The graphics
## chip prepares each look the first time it's drawn, once for every mix of lights
## it's seen in, and the game stops for a moment each time.
##
## Dino Storage's are done behind the loading screen on the first trip there
## (`storage`, garden.open_storage), lit the way the garage is (garage.gd): some of its
## mixes of lights would only come up later. (What the ride up needs in the garden: Sunk.warm.)
##
## The races' and the Colosseum's are got ready the same way (`PLACES`), while you're
## picking a race at the Stadium. If you're off before they're all ready, the loading
## screen comes up (plaza._set_off) and the rest is prepared when it's first drawn. When
## adding a new kind of look to one of those places, add it to `_looks` too. (The
## Stadium's own are prepared on the first trip there: garden.open_plaza.)

const WAIT_S := 2.5
const PLACES := {   # how each is lit: [the sky's light too, shadows drawn in two parts]
	"race": [true, true], "bout": [true, false]}
static var _done := false
static var _ready_at := {}   # place -> how many of its looks are ready
var _view: SubViewport
var _things: Array[Node3D] = []
var _last: Node3D
var _wait := WAIT_S
var _place := ""   # "" (Dino Storage), or one of PLACES
var _makers: Array = []
var _island := false


static func start(parent: Node, place: String) -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and _ready_at.get(place, 0) >= 0:   # (only browsers' renderer stops for this)
		var w := WarmUp.new()
		w._place = place
		parent.add_child(w)


## All of Dino Storage's, one a picture. (Wait for it with `await`.)
static func storage(garden: Node) -> void:
	if _done or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	_done = true
	var w := WarmUp.new()
	garden.add_child(w)
	await w.tree_exited


## Gets this place's looks ready first: it's the one being looked at.
static func first(parent: Node, place: String) -> void:
	for w in parent.get_children():
		if w is WarmUp and w._place != place and _ready_at.get(place, 0) >= 0:
			w.queue_free()
			start(parent, place)


static func is_ready(place: String) -> bool:
	return int(_ready_at.get(place, 0)) < 0 or RenderingServer.get_current_rendering_method() != "gl_compatibility"


## It's just been drawn, so all it needs is ready.
static func seen(place: String) -> void:
	_ready_at[place] = -1


func _ready() -> void:
	if _place != "":
		_ready_place()
		return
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
	if _place != "":
		_wait -= delta
		if _wait <= 0.0 and Screen.fingers.is_empty():   # (never while you're dragging something)
			_next_look()
		return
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
	if _place == "" and not _things.is_empty():   # (left the garden before it was through: again in the next one)
		_done = false


# ---- The Stadium, the races and the Colosseum ----

func _ready_place() -> void:
	_makers = _looks(_place).slice(maxi(0, int(_ready_at.get(_place, 0))))
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.size = Vector2i(32, 32)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	if PLACES[_place][0]:
		env.background_mode = Environment.BG_SKY
		env.sky = Sky.new()
		env.sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.sky.sky_material = ProceduralSkyMaterial.new()
	var cam := Camera3D.new()
	cam.environment = env
	cam.position = Vector3(0, 0, 6)
	_view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 20, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if PLACES[_place][1] else DirectionalLight3D.SHADOW_ORTHOGONAL
	_view.add_child(sun)


## The next one: made in one step and drawn in another, so neither takes long.
func _next_look() -> void:
	if _place == "race" and not _island:   # (the island itself, a bit at a time)
		_wait = 0.1
		_island = Raceway.get_ready(Cups.family(get_parent()._dino()))
		return
	if not _last:
		if _makers.is_empty():
			_ready_at[_place] = -1
			start(get_parent(), "bout" if _place == "race" else "race")   # (then the other one)
			queue_free()
			return
		_wait = 0.08
		_last = _makers.pop_front().call()
		_last.visible = false
		_view.add_child(_last)
		return
	if not _last.visible:
		_wait = 0.16
		_last.visible = true
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	Look.keep(_last)
	_last.queue_free()
	_last = null
	_ready_at[_place] = int(_ready_at.get(_place, 0)) + 1


func _looks(place: String) -> Array:
	var dinos := [_box.bind(Look.skin(), false), _box.bind(Look.eye(), false)]
	for m in Gear.in_use():   # (only the kinds of cloth somebody's wearing)
		dinos.append(_box.bind(m, false))
	var many := [_many.bind("crowd"), _many.bind("crowd_ink")]
	match place:
		"race":
			return ["raceway_track", "raceway_kerb", "raceway_falls", "raceway_sea", "raceway_arrows"].map(func(n): return _one.bind(n)) \
				+ [_many.bind("raceway_foam")] + many + [_grove, _inked, _plain.bind(false, false), _plain.bind(true, false), _plain.bind(true, true), _spray, _lettering] + dinos
		"bout":
			return [_one.bind("pond_water"), _many.bind("koi")] + many + [_grove, _one.bind("lawn_ground"), _box.bind(Look.scenery(0.0), false)] + dinos
	return []


func _one(path: String) -> Node3D:
	return _box(_shader(path), false)


## The same for things drawn many at a time.
func _many(path: String) -> Node3D:
	return _batch(_shader(path))


func _grove() -> Node3D:
	return _batch(Look.scenery(0.0))


func _inked() -> Node3D:
	return _batch(Look.scenery(2.0))


func _batch(m: Material) -> Node3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## One flat color: the open sea, see-through things, the line on the race's map.
func _plain(clear: bool, on_top: bool) -> Node3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if clear:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if on_top:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
	return _box(m, false)


func _spray() -> Node3D:
	return Look.mist(1.0)


func _lettering() -> Node3D:
	var l := Label3D.new()
	l.text = "1"
	l.font = Ui.title_font()
	return l
