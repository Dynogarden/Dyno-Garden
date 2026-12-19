extends Node3D
## The garden: builds the 3D world (the lawn ringed by cliffs, the
## waterfalls, the river round the island, the bridge, the pond, clouds),
## places the dinos and the decor, runs the camera, and turns taps, holds
## and drags into petting, carrying, feeding, moving decor and looking around.
##
## Touch (like the prototype): tap a dino to pet it, double-tap to zoom in
## with its card, hold for a long pet, drag to carry it (drop it in the pond
## and it paddles). Tap a tree to send the chosen dino to bash it, tap fruit
## on the grass to put it in the basket, drag fruit onto a dino to feed it,
## drag the grass to look around. Hold a tree, bush or decoration to pick it
## up and move it (drop it on 📦 to put it away). Escape or a tap on the
## grass zooms out.
##
## Camera: drag the grass to slide the view; right-drag (or Q / E, R / F) to
## turn and tilt; mouse wheel (or + / -) to zoom; W A S D to move; H for the
## whole-garden view. The round buttons at the top right do the same.

var camera: Camera3D
var hud: Hud
var dinos: Array[Dino] = []
var plants: Array[Plant] = []
var decor: Array[Decor] = []
var ground_fruit: Array[Node3D] = []
var eggs: Array[Egg] = []
var race: Race                       # the race being run (the garden waits meanwhile)
var chosen: Dino                     # the picked dino (gold ring)
var focus: Dino                      # the dino the camera is zoomed in on
var cam_keys := {}                   # camera buttons held on screen: "left", "right", "in", "out", "up", "down"

var _target: Vector3                 # what the whole-garden view looks at
var _target_v := Vector2.ZERO        # drag-panning glide (x, z)
var _yaw := 0.0
var _pitch := 0.0
var _dist := 0.0
var _cam_pos: Vector3
var _cam_look: Vector3
var _card_side := 1                  # 1: the card is on the right, -1 on the left
var _touch := {}                     # what the pointer is doing right now
var _placing := {}                   # placing something from the shop: {"node", "entry"}
var _last_tap := {"dino": null, "at": -10.0}
var _edge_wait := 0.0
var _clouds: Array[Sprite3D] = []
var _save_tick := 0.0
var _shot := {}                      # testing: --shot=path takes a screenshot and quits


func _ready() -> void:
	GardenMap.load_layout()
	_build_world()
	for e in Game.decor:
		_add_item(e)
	for p in plants:
		if Game.loaded_away > 0.0:
			p.grow(minf(Game.loaded_away, 3600.0))   # fruit keeps growing while you're away
	for d in Game.dinos:
		_spawn(d)
	for e in Game.eggs:
		if Game.loaded_away > 0.0:
			e.left = maxf(1.0, float(e.left) - minf(Game.loaded_away, 3600.0))   # eggs keep warming while you're away
		_spawn_egg(e)
	Game.eggs_changed.connect(_sync_eggs)
	if not dinos.is_empty():
		choose(dinos[0])
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	Game.trained.connect(_on_trained)
	home_view(true)
	_read_test_args()
	Game.say("Welcome back to the garden! Tap a dino to pet it, double-tap to see its card.")


func _spawn(d: DinoData) -> Dino:
	var dino := Dino.new()
	add_child(dino)
	dino.setup(d, self)
	# Saved mid-paddle, or somewhere the garden has changed: start on dry land.
	if GardenMap.in_water(dino.position, 0.3) or not GardenMap.on_lawn(dino.position):
		dino.position = GardenMap.nearest_dry(dino.position, 0.6)
	dinos.append(dino)
	return dino


## Puts a decor entry in the garden (a Plant if it grows fruit).
func _add_item(e: Dictionary) -> Node3D:
	if not Tune.DECOR.has(e.get("id", "")):
		return null
	if Tune.DECOR[e.id].has("plant"):
		var p := Plant.new()
		add_child(p)
		p.setup(e)
		plants.append(p)
		return p
	var dc := Decor.new()
	add_child(dc)
	dc.setup(e)
	decor.append(dc)
	return dc


func items() -> Array[Node3D]:
	var out: Array[Node3D] = []
	out.append_array(plants)
	out.append_array(decor)
	return out


# ---- Building the world ----

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#6fb6ec")
	sky_mat.sky_horizon_color = Color("#dff1fb")
	sky_mat.ground_bottom_color = Color("#8fd987")
	sky_mat.ground_horizon_color = Color("#dff1fb")
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe8f5")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# A soft haze so the far cliffs sit back.
	env.fog_enabled = true
	env.fog_light_color = Color("#dcecf6")
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-64, 152, 0)   # high and from the front, so shadows fall behind things
	sun.light_color = Color("#fff8ec")
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = Tune.CAMERA.FOV
	camera.far = 300.0
	add_child(camera)
	camera.current = true

	# Far grass under everything (beyond the land model's edges).
	var lawn := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	lawn.mesh = plane
	lawn.position = Vector3(0, -0.9, 0)
	lawn.material_override = Look.flat(Color("#8fd987"))
	add_child(lawn)

	# The land: lawn, cliffs, waterfalls, river, creek and pool.
	var land: Node3D = load("res://models/terrain.glb").instantiate()
	Look.dress(land, 2.5)
	for mi in Look.meshes(land):
		var n := String(mi.name)
		if n.begins_with("Water") or n == "Ground" or n == "CliffTop":
			mi.material_overlay = null
			if mi.material_override is ShaderMaterial and n in ["Ground", "CliffTop"]:
				mi.material_override = Look.scenery(0.0)   # no ink line round the ground itself
	add_child(land)

	# The owner's wooden bridge over the river.
	var b: Dictionary = GardenMap.bridge
	var bridge: Node3D = load("res://models/bridge.glb").instantiate()
	for mi in Look.meshes(bridge):
		mi.material_override = Look.textured("res://models/bridge_wood.png", 2.5)
	bridge.position = Vector3(float(b.x), 0.02, float(b.z))
	bridge.rotation.y = PI / 2
	add_child(bridge)

	var pond: Node3D = load("res://models/pond.glb").instantiate()
	pond.position = Tune.POND.CENTER
	Look.dress(pond, 2.5)
	add_child(pond)

	# Spray where each waterfall lands.
	for f in GardenMap.L.falls:
		_add_spray(Vector3(f.into[0], 0.0, f.into[1]), float(f.width))

	# The owner's drawn clouds, drifting left to right above the cliffs.
	for i in 6:
		var c := Sprite3D.new()
		c.texture = load("res://art/garden/cloud_%d.png" % (i % 3 + 1))
		c.pixel_size = 0.04
		c.position = Vector3(-50 + i * 18 + randf_range(-4, 4), randf_range(17, 24), randf_range(-45, -35))
		c.shaded = false
		c.set_meta("speed", randf_range(0.25, 0.5))
		add_child(c)
		_clouds.append(c)


## White spray and foam bubbling up where a waterfall hits the water.
func _add_spray(at: Vector3, width: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = int(24 * width)
	p.lifetime = 1.3
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(width * 0.5, 0.05, 0.4)
	pm.direction = Vector3(0, 1, 0.4)
	pm.spread = 35.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, -3.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var curve := CurveTexture.new()
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.4))
	cv.add_point(Vector2(0.3, 1.0))
	cv.add_point(Vector2(1, 0.0))
	curve.curve = cv
	pm.scale_curve = curve
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.95))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	g.gradient = grad
	mat.albedo_texture = g
	quad.material = mat
	p.draw_pass_1 = quad
	p.position = at + Vector3(0, GardenMap.L.water_y, 0)
	add_child(p)


# ---- Every frame ----

func _process(delta: float) -> void:
	_update_touch(delta)
	_update_camera(delta)
	_fade_around_focus(delta)
	for c in _clouds:
		c.position.x += c.get_meta("speed") * delta
		if c.position.x > 60:
			c.position.x = -60
	# Fruit on the grass rolls into the basket after a while.
	for f in ground_fruit.duplicate():
		if f.has_meta("claimed") or f.has_meta("lifted"):
			continue
		f.set_meta("time", f.get_meta("time") - delta)
		if f.get_meta("time") <= 0.0:
			collect_ground_fruit(f, false)
	_save_tick += delta
	if _save_tick >= 1.0:
		_save_tick = 0.0
		for p in plants:
			p.save_state()
	if not _shot.is_empty():
		_run_test(delta)


# ---- Camera ----

## The whole-garden view (H, the ⌂ button), right away or eased.
func home_view(at_once := false) -> void:
	var c := Tune.CAMERA
	_target = c.TARGET
	_yaw = 0.0
	_pitch = deg_to_rad(c.PITCH)
	_dist = c.DISTANCE
	_target_v = Vector2.ZERO
	if at_once:
		_cam_look = _target
		_cam_pos = _target + _orbit(_yaw, _pitch, _dist)
		camera.look_at_from_position(_cam_pos, _cam_look)


func _orbit(yaw: float, pitch: float, dist: float) -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist


func _cam_right() -> Vector3:
	return Vector3(cos(_yaw), 0, -sin(_yaw))


func _cam_forward() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


func _update_camera(delta: float) -> void:
	var c := Tune.CAMERA
	_steer(delta)
	var pos: Vector3
	var look: Vector3
	if focus and is_instance_valid(focus):
		var target := focus.global_position + Vector3(0, 0.6, 0)
		look = target + _cam_right() * c.FOCUS_SIDE * _card_side
		pos = look + _orbit(_yaw, deg_to_rad(c.FOCUS_PITCH), c.FOCUS_DIST)
	else:
		if _touch.get("mode") != "pan":
			_target.x += _target_v.x * delta
			_target.z += _target_v.y * delta
			_target_v *= pow(c.GLIDE, delta * 60.0)
			var e := _edge_pan(delta)
			_target += _cam_right() * e
		_clamp_target()
		look = _target
		pos = _target + _orbit(_yaw, _pitch, _dist)
	var k := 1.0 - exp(-c.SMOOTH * delta)
	_cam_pos = _cam_pos.lerp(pos, k)
	_cam_look = _cam_look.lerp(look, k)
	camera.look_at_from_position(_cam_pos, _cam_look)


func _clamp_target() -> void:
	var b: Rect2 = Tune.CAMERA.BOUNDS
	_target.x = clampf(_target.x, b.position.x, b.end.x)
	_target.z = clampf(_target.z, b.position.y, b.end.y)


## Keys and the on-screen camera buttons: turn, tilt, zoom, move.
func _steer(delta: float) -> void:
	var c := Tune.CAMERA
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var key := func(k: Key) -> bool: return not typing and Input.is_physical_key_pressed(k)
	var turn := 0.0
	if key.call(KEY_Q) or cam_keys.get("left"):
		turn -= 1.0
	if key.call(KEY_E) or cam_keys.get("right"):
		turn += 1.0
	var tilt := 0.0
	if key.call(KEY_R) or cam_keys.get("up"):
		tilt += 1.0
	if key.call(KEY_F) or cam_keys.get("down"):
		tilt -= 1.0
	var zoom := 0.0
	if key.call(KEY_EQUAL) or key.call(KEY_KP_ADD) or cam_keys.get("in"):
		zoom -= 1.0
	if key.call(KEY_MINUS) or key.call(KEY_KP_SUBTRACT) or cam_keys.get("out"):
		zoom += 1.0
	var move := Vector2.ZERO
	if key.call(KEY_W):
		move.y += 1.0
	if key.call(KEY_S):
		move.y -= 1.0
	if key.call(KEY_A):
		move.x -= 1.0
	if key.call(KEY_D):
		move.x += 1.0
	if turn != 0.0:
		turn_view(turn * deg_to_rad(c.TURN_SPEED) * delta)
	if tilt != 0.0:
		_pitch = clampf(_pitch + tilt * deg_to_rad(c.TILT_SPEED) * delta, deg_to_rad(c.MIN_PITCH), deg_to_rad(c.MAX_PITCH))
	if zoom != 0.0:
		zoom_view(pow(c.ZOOM_STEP, zoom * delta * 6.0))
	if move != Vector2.ZERO:
		if focus:
			zoom_out()
		_target += (_cam_right() * move.x + _cam_forward() * move.y) * c.MOVE_SPEED * delta


func turn_view(by: float) -> void:
	var lim := deg_to_rad(Tune.CAMERA.YAW_LIMIT)
	_yaw = clampf(_yaw + by, -lim, lim)


func zoom_view(factor: float) -> void:
	if focus:
		if factor > 1.0:
			zoom_out()
		return
	_dist = clampf(_dist * factor, Tune.CAMERA.MIN_DISTANCE, Tune.CAMERA.MAX_DISTANCE)


## Zoomed in: other dinos standing in front of the chosen one fade away.
func _fade_around_focus(delta: float) -> void:
	for d in dinos:
		var goal := 0.0
		if focus and d != focus:
			var cam := camera.global_position
			var nearer := cam.distance_to(d.global_position) < cam.distance_to(focus.global_position)
			var a := camera.unproject_position(d.global_position + Vector3(0, 0.6, 0))
			var b := camera.unproject_position(focus.global_position + Vector3(0, 0.6, 0))
			if nearer and a.distance_to(b) < 420.0:
				goal = 0.88
		d.set_fade(move_toward(d._fade, goal, delta * 3.0))


## Mouse resting near a side of the window pans that way (after a moment).
func _edge_pan(delta: float) -> float:
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	var m := vp.get_mouse_position()
	var edge: float = Tune.CAMERA.EDGE * size.x
	var dir := 0.0
	if m.y > size.y * 0.12 and m.y < size.y * 0.8 and DisplayServer.window_is_focused():
		if m.x >= 0 and m.x < edge:
			dir = -1.0
		elif m.x > size.x - edge and m.x <= size.x:
			dir = 1.0
	if dir == 0.0 or not _touch.is_empty() or not _placing.is_empty():
		_edge_wait = 0.0
		return 0.0
	_edge_wait += delta
	return dir * Tune.CAMERA.EDGE_SPEED * delta if _edge_wait > 0.4 else 0.0


func camera_position() -> Vector3:
	return camera.global_position


# ---- Choosing and zooming ----

func choose(d: Dino) -> void:
	if chosen and is_instance_valid(chosen):
		chosen.selected = false
	chosen = d
	if d:
		d.selected = true


func focus_dino(d: Dino) -> void:
	choose(d)
	if focus != d:
		var screen := camera.unproject_position(d.global_position)
		var w := get_viewport().get_visible_rect().size.x
		_card_side = -1 if screen.x > w * 0.5 else 1
	focus = d
	hud.show_card(d, _card_side)


func zoom_out() -> void:
	if focus:
		# Keep looking at about the same spot.
		_target = Vector3(focus.position.x, _target.y, focus.position.z) - _cam_forward() * 3.0
		_clamp_target()
	focus = null
	hud.hide_card()


func step_dino(by: int) -> void:
	if dinos.is_empty():
		return
	var i := dinos.find(chosen)
	focus_dino(dinos[(i + by + dinos.size()) % dinos.size()])


# ---- The lawn: where dinos can go ----

func in_pond(p: Vector3, margin := 0.0) -> bool:
	return GardenMap.in_pond(p, margin)


func in_water(p: Vector3, margin := 0.0) -> bool:
	return GardenMap.in_water(p, margin)


func clamp_to_lawn(p: Vector3) -> Vector3:
	return GardenMap.clamp_to_lawn(p)


func ground_height(p: Vector3) -> float:
	return GardenMap.ground_height(p)


## Something a dino can't walk through (trees, rocks...) near p?
func blocked(p: Vector3, room := 0.3) -> bool:
	for it in items():
		if Tune.DECOR[it.entry.id].get("walk_over", false):
			continue
		if Vector2(p.x - it.position.x, p.z - it.position.z).length() < it.radius() + room:
			return true
	return false


## A spot to wander to: anywhere on the lawn (sometimes across the bridge),
## or within `near` m of `from`.
func random_lawn_point(from: Vector3, near := -1.0) -> Vector3:
	var here := GardenMap.side(from)
	var want := here
	if near <= 0.0 and randf() < Tune.GARDEN.WANDER_ISLAND:
		want = 1 - here
	for i in 60:
		var p: Vector3
		if near > 0.0:
			p = clamp_to_lawn(from + Vector3(randf_range(-near, near), 0, randf_range(-near, near)))
		else:
			var b: Rect2 = Tune.CAMERA.BOUNDS
			p = Vector3(randf_range(-14.5, 15), 0, randf_range(b.position.y - 1.0, 7.2))
			if not GardenMap.on_lawn(p) or GardenMap.side(p) != want:
				continue
		if in_water(p, 0.8) or blocked(p, 0.6):
			continue
		if near > 0.0 or p.distance_to(from) > 1.0:
			return p
	return from


## A walk from a to b: across the bridge if they're on different sides of
## the river, and around the front of the pond if the straight line would go
## through it (paddling walks wade right in).
func route(a: Vector3, b: Vector3, wade := false) -> Array[Vector3]:
	var path: Array[Vector3] = []
	var sa := GardenMap.side(a)
	var sb := GardenMap.side(b)
	if sa != sb and not wade:
		var ea := GardenMap.bridge_end(sa)
		var eb := GardenMap.bridge_end(sb)
		path.append_array(_route_on_side(a, ea, false))
		path.append(eb)
		path.append_array(_route_on_side(eb, b, false))
		return path
	return _route_on_side(a, b, wade)


func _route_on_side(a: Vector3, b: Vector3, wade: bool) -> Array[Vector3]:
	var path: Array[Vector3] = []
	if wade or not _crosses_pond(a, b):
		path.append(b)
		return path
	var c: Vector3 = Tune.POND.CENTER
	var r: Vector2 = Tune.POND.RADIUS
	var m := 0.8
	var sa := -1.0 if a.x < c.x else 1.0
	var sb := -1.0 if b.x < c.x else 1.0
	if a.z < c.z + r.y * 0.3:
		path.append(c + Vector3(sa * (r.x + m), 0, 0))
	path.append(c + Vector3(sa * (r.x + m) * 0.7, 0, r.y + m))
	if sb != sa:
		path.append(c + Vector3(sb * (r.x + m) * 0.7, 0, r.y + m))
	if b.z < c.z + r.y * 0.3:
		path.append(c + Vector3(sb * (r.x + m), 0, 0))
	path.append(b)
	return path


func _crosses_pond(a: Vector3, b: Vector3) -> bool:
	for i in 21:
		var p := a.lerp(b, i / 20.0)
		if in_pond(p, 0.35) or (GardenMap.in_stream(p, 0.2) and GardenMap.side(p) == GardenMap.MAIN and p.x < 0.0):
			return true
	return false


# ---- Decor: placing, moving, putting away ----

## Can `it` (radius r) stand at p? On the lawn, out of the water, off the
## bridge, not on top of something else.
func spot_ok(p: Vector3, r: float, except: Node3D = null) -> bool:
	if not GardenMap.on_lawn(p) or GardenMap.in_water(p, r * 0.5 + 0.2) or GardenMap.on_bridge(p, 0.6):
		return false
	for it in items():
		if it == except:
			continue
		if Vector2(p.x - it.position.x, p.z - it.position.z).length() < (r + it.radius()) * 0.75:
			return false
	return true


## The shop or "Your things": the item follows the pointer until you tap
## where it goes (Escape or right-click keeps it in your things).
func start_placing(entry: Dictionary) -> void:
	cancel_placing()
	if focus:
		zoom_out()
	entry.x = _target.x
	entry.z = _target.z + 2.0
	var node := _add_item(entry)
	node.set_lifted(true)
	_placing = {"node": node, "entry": entry}
	hud.show_put_away(true)
	Game.say("Tap where the %s should go. (Esc or 📦 keeps it for later.)" % Tune.DECOR[entry.id].label.to_lower())
	_place_follow(get_viewport().get_mouse_position())


func cancel_placing() -> void:
	if _placing.is_empty():
		return
	var node: Node3D = _placing.node
	_placing = {}
	put_away(node)


func _place_follow(screen: Vector2) -> void:
	var node: Node3D = _placing.node
	var p := ground_point(screen)
	node.move_to(p)
	FruitLook.set_tint(node, Color.WHITE if spot_ok(p, node.radius(), node) else Color(1.0, 0.55, 0.55))


func _place_here(screen: Vector2) -> void:
	var node: Node3D = _placing.node
	if hud.over_put_away(screen):
		cancel_placing()
		return
	_place_follow(screen)
	if not spot_ok(node.position, node.radius(), node):
		Sfx.play("no")
		Game.say("That spot's taken or wet. Try somewhere else on the grass! 🌱")
		return
	_placing = {}
	node.set_lifted(false)
	FruitLook.set_tint(node, Color.WHITE)
	Game.decor.append(node.entry)
	Sfx.play("pop")
	hud.show_put_away(false)
	Game.say("Placed the %s! Hold it any time to move it. 🏡" % Tune.DECOR[node.entry.id].label.to_lower())


## Takes an item out of the garden and keeps it in "Your things".
func put_away(node: Node3D) -> void:
	Game.decor.erase(node.entry)
	if node is Plant:
		node.save_state()
		plants.erase(node)
	else:
		if node.user and is_instance_valid(node.user):
			node.user.wake(true)
		decor.erase(node)
	node.entry.erase("x")
	node.entry.erase("z")
	Game.storage.append(node.entry)
	node.queue_free()
	hud.show_put_away(false)
	Sfx.play("pop")
	Game.say("Put the %s away in 📦 Your things." % Tune.DECOR[node.entry.id].label.to_lower())


## A sleepy dino's nearest free cozy nest (or null).
func free_nest(d: Dino) -> Decor:
	var best: Decor = null
	for dc in decor:
		if dc.info.get("use", "") != "nap" or (dc.user and is_instance_valid(dc.user) and dc.user != d):
			continue
		if dc.has_meta("held"):
			continue
		if best == null or dc.position.distance_to(d.position) < best.position.distance_to(d.position):
			best = dc
	return best


# ---- Fruit ----

func plant_to_raid(d: Dino, prefer_bush: bool) -> Plant:
	var best: Plant = null
	var best_score := INF
	for p in plants:
		if p.ripe_count() == 0 or p.has_meta("held"):
			continue
		var score := p.position.distance_to(d.position) + (0.0 if p.is_tree() != prefer_bush else 6.0)
		if GardenMap.side(p.position) != GardenMap.side(d.position):
			score += 8.0   # across the bridge: further to go
		if score < best_score:
			best_score = score
			best = p
	return best


func nearest_ground_fruit(from: Vector3) -> Node3D:
	var best: Node3D = null
	for f in ground_fruit:
		if f.has_meta("claimed") or f.has_meta("lifted"):
			continue
		if best == null or f.position.distance_to(from) < best.position.distance_to(from):
			best = f
	return best


## Knocked-down fruit falls in front of the tree and lies on the grass.
func drop_fruit(plant: Plant, fruit: Array) -> Array:
	var out := []
	for pair in fruit:
		var id: String = pair[0]
		var f := FruitLook.make(Game.base_fruit(id), id.begins_with("huge"))
		f.set_meta("fruit", id)
		f.set_meta("time", Tune.FALLEN.LIE_FOR)
		add_child(f)
		f.global_position = pair[1]
		var toward := (camera.global_position - plant.position) * Vector3(1, 0, 1)
		toward = toward.normalized() if toward.length() > 0.1 else Vector3.BACK
		var land := plant.position + toward * randf_range(1.0, 2.0) + _cam_right() * randf_range(-1.3, 1.3)
		if in_water(land, 0.4) or not GardenMap.on_lawn(land):
			land = GardenMap.nearest_dry(land, 0.4)
		land.y = 0.12
		var body := StaticBody3D.new()
		body.collision_layer = 8
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.35
		shape.shape = s
		body.add_child(shape)
		f.add_child(body)
		var tw := create_tween()
		var start := f.position
		tw.tween_method(_fly_fruit.bind(f, start, land), 0.0, 1.0, 0.6 + randf() * 0.25)
		ground_fruit.append(f)
		out.append(f)
	return out


func _fly_fruit(t: float, f: Node3D, start: Vector3, land: Vector3) -> void:
	if is_instance_valid(f):
		f.position = start.lerp(land, t) + Vector3(0, sin(t * PI) * 0.8 * (1.0 - t), 0)


func remove_ground_fruit(f: Node3D) -> void:
	ground_fruit.erase(f)
	if is_instance_valid(f):
		f.queue_free()


func collect_ground_fruit(f: Node3D, tapped := true) -> void:
	var id: String = f.get_meta("fruit")
	Game.add_fruit(id)
	Sfx.play("pop")
	if tapped:
		Game.say("Put %s in the basket. 🧺" % (("a huge " if id.begins_with("huge") else "a ") + Tune.FRUITS[Game.base_fruit(id)].label))
	remove_ground_fruit(f)


# ---- Floating notes ----

func float_text(d: Node3D, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Color.WHITE
	l.outline_size = 10
	l.font_size = 56
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.global_position = d.global_position + Vector3(randf_range(-0.2, 0.2), 1.7, 0)
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y + 0.9, 1.4)
	tw.tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


func _on_trained(d: DinoData, stat: String, leveled: int) -> void:
	var dino := dino_of(d)
	if leveled > 0 and dino:
		Sfx.play("level")
		float_text(dino, "%s Lv %d!" % [stat.capitalize(), d.levels[stat]], Color("#e2a72e"))
	if dino:
		dino.apply_size()   # wings grow with Fly; a baby's body leans toward its training
	hud.show_exp(d, stat)


# ---- Eggs ----

func _spawn_egg(e: Dictionary) -> void:
	var p := Vector3(float(e.get("x", 0.0)), 0.0, float(e.get("z", 0.0)))
	if GardenMap.in_water(p, 0.5) or not GardenMap.on_lawn(p):
		p = GardenMap.nearest_dry(p, 0.8)
		e.x = p.x
		e.z = p.z
	var egg := Egg.new()
	add_child(egg)
	egg.setup(e)
	egg.hatched.connect(_hatch)
	eggs.append(egg)


## New eggs (bought or won) appear in the garden.
func _sync_eggs() -> void:
	for e in Game.eggs:
		if not eggs.any(func(x): return x.entry == e):
			var p := random_lawn_point(Vector3(0, 0, 0), 3.0)   # out front, where you will see it
			e.x = p.x
			e.z = p.z
			_spawn_egg(e)


func _hatch(egg: Egg) -> void:
	var e := egg.entry
	var names := ["Bean", "Sprout", "Pebble", "Mochi", "Bloop", "Tater", "Nibs", "Pudding", "Gumdrop", "Sprinkle", "Waffles", "Biscuit"]
	var d := DinoData.hatch("blob", e.color, names.pick_random())
	d.tummy = e.get("tummy", "")
	d.finish = e.get("finish", "plain")
	d.baby = true
	d.grow = 0.0
	d.affection = minf(100.0, 50.0 + float(e.get("sooner", 0.0)) / 4.0)   # rocked eggs hatch friendlier babies
	d.pos = Vector2(egg.position.x, egg.position.z)
	Game.eggs.erase(e)
	eggs.erase(egg)
	egg.queue_free()
	Game.dinos.append(d)
	var dino := _spawn(d)
	Sfx.play("crack")
	float_text(dino, "🐣✨", Color.WHITE)
	Game.say("%s hatched! %s" % [d.name, "What a sparkly baby! ✨" if d.finish != "plain" else "Say hello! 🐣"])
	Game.save_game()


## Testing: a new baby blob in a random color.
func add_baby() -> void:
	if dinos.size() >= 6:
		Game.say("The garden is full (6 dinos). 🏡")
		return
	var color: String = Tune.COLORS.values().pick_random().hex
	var names := ["Bean", "Sprout", "Pebble", "Mochi", "Bloop", "Tater", "Nibs", "Pudding"]
	var d := DinoData.hatch("blob", color, names.pick_random())
	d.baby = true
	d.grow = 0.0
	var p := random_lawn_point(Vector3(0, 0, 2))
	d.pos = Vector2(p.x, p.z)
	Game.dinos.append(d)
	var dino := _spawn(d)
	Sfx.play("pop")
	float_text(dino, "🥚✨", Color.WHITE)
	Game.say("%s hatched! Train it and its body starts to lean toward what it'll become. 🐣" % d.name)
	focus_dino(dino)


# ---- Races ----

## Off to a race: the garden waits (hidden and paused) while it's run.
func start_race(d: Dino, level_id: String, event_id: String, tier: int) -> void:
	if race:
		return
	var why := ""
	if d.is_asleep():
		why = "%s is napping. Let it rest first. 💤" % d.data.name
	elif d.data.rest <= Tune.SLEEPY_AT:
		why = "%s is too sleepy to race. 💤" % d.data.name
	elif d.data.fullness < Tune.RACE.MIN_FULLNESS:
		why = "%s is too hungry to race. Feed it first! 🍎" % d.data.name
	elif d.action == "cocoon" or d.action == "carried":
		why = "%s can't race right now." % d.data.name
	if why != "":
		Game.say(why)
		Sfx.play("no")
		return
	hud.close_tray()
	if focus:
		zoom_out()
	d.data.change("rest", -Tune.RACE.REST_COST)
	d.data.change("fullness", -Tune.RACE.FULLNESS_COST)
	Game.save_game()
	race = Race.new()
	get_tree().root.add_child(race)
	race.setup(d.data, level_id, event_id, tier, hud.theme_of())
	race.done.connect(_end_race.bind(d, level_id, event_id))
	visible = false
	hud.visible = false
	if _shot.is_empty():
		process_mode = Node.PROCESS_MODE_DISABLED   # (test runs keep going: they take the screenshot)


func _end_race(next: Dictionary, d: Dino, level_id: String, event_id: String) -> void:
	race.queue_free()
	race = null
	visible = true
	hud.visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	camera.make_current()
	d.apply_size()
	if next.has("tier"):
		start_race(d, level_id, event_id, next.tier)
	else:
		choose(d)
		Game.say("Back home from the races! 🏡")


func dino_of(d: DinoData) -> Dino:
	for x in dinos:
		if x.data == d:
			return x
	return null


# ---- Touch ----

func _pick(screen: Vector2) -> Dictionary:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 300.0, 2 | 4 | 8 | 16 | 32)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var out := {"kind": "ground", "node": null, "screen": screen}
	if not hit.is_empty():
		var body: CollisionObject3D = hit.collider
		var owner_node := body.get_parent()
		if body.collision_layer & 2:
			out = {"kind": "dino", "node": owner_node, "screen": screen}
		elif body.collision_layer & 8:
			out = {"kind": "fruit", "node": owner_node, "screen": screen}
		elif body.collision_layer & 4:
			out = {"kind": "plant", "node": owner_node, "screen": screen}
		elif body.collision_layer & 16:
			out = {"kind": "decor", "node": owner_node, "screen": screen}
		elif body.collision_layer & 32:
			out = {"kind": "egg", "node": owner_node, "screen": screen}
	return out


func ground_point(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var p = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	return p if p != null else Vector3.ZERO


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if not _placing.is_empty():
			if e.button_index == MOUSE_BUTTON_LEFT:
				_place_here(e.position)
			elif e.button_index == MOUSE_BUTTON_RIGHT:
				cancel_placing()
			return
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				_touch = _pick(e.position)
				_touch["start"] = e.position
				_touch["at"] = Time.get_ticks_msec()
				_touch["mode"] = "pending"
				_target_v = Vector2.ZERO
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_touch = {"mode": "orbit", "kind": "orbit", "start": e.position}
			MOUSE_BUTTON_WHEEL_UP:
				zoom_view(1.0 / Tune.CAMERA.ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom_view(Tune.CAMERA.ZOOM_STEP)
	elif e is InputEventMagnifyGesture:
		zoom_view(1.0 / e.factor)
	elif e is InputEventPanGesture:
		turn_view(-e.delta.x * 0.03)
		_pitch = clampf(_pitch + e.delta.y * 0.02, deg_to_rad(Tune.CAMERA.MIN_PITCH), deg_to_rad(Tune.CAMERA.MAX_PITCH))
	elif e.is_action_pressed("ui_cancel"):
		if not _placing.is_empty():
			cancel_placing()
		else:
			zoom_out()
	elif e.is_action_pressed("next_dino"):
		step_dino(1)
	elif e.is_action_pressed("prev_dino"):
		step_dino(-1)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H:
		if focus:
			zoom_out()
		home_view()


## Moving and letting go are heard everywhere (even over the menus), so a
## carry or drag always ends.
func _input(e: InputEvent) -> void:
	if _shot.has("hold"):
		return   # testing: the real mouse over the window mustn't interfere
	if not _placing.is_empty() and e is InputEventMouseMotion:
		_place_follow(e.position)
		return
	if _touch.is_empty():
		return
	if e is InputEventMouseMotion:
		_motion(e.position, e.relative)
	elif e is InputEventMouseButton and not e.pressed:
		if _touch.mode == "orbit" and e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_touch = {}
		elif e.button_index == MOUSE_BUTTON_LEFT and _touch.mode != "orbit":
			_release(e.position)


func _motion(pos: Vector2, rel: Vector2) -> void:
	var mode: String = _touch.mode
	if mode == "orbit":
		var c := Tune.CAMERA
		turn_view(-deg_to_rad(rel.x * c.DRAG_TURN))
		_pitch = clampf(_pitch + deg_to_rad(rel.y * c.DRAG_TURN * 0.6), deg_to_rad(c.MIN_PITCH), deg_to_rad(c.MAX_PITCH))
		return
	if mode == "pending" and pos.distance_to(_touch.start) > Tune.TOUCH.DRAG_PX:
		match _touch.kind:
			"dino" when _touch.node.can_carry():
				var d: Dino = _touch.node
				mode = "carry"
				d.start_carry()
				if focus:
					zoom_out()
				choose(d)
			"fruit":
				mode = "fruit"
				_touch.node.set_meta("lifted", true)
				_touch["fruit"] = _touch.node.get_meta("fruit")
			_:
				mode = "pan"
		_touch.mode = mode
	match mode:
		"carry":
			_touch.node.carry_to(ground_point(pos))
		"move_item":
			var node: Node3D = _touch.node
			var p: Vector3 = ground_point(pos) + _touch.get("grab_off", Vector3.ZERO)
			node.move_to(p)
			FruitLook.set_tint(node, Color.WHITE if spot_ok(p, node.radius(), node) else Color(1.0, 0.55, 0.55))
		"pan":
			if focus:
				zoom_out()
			var per_px := 2.0 * _cam_pos.distance_to(_cam_look) * tan(deg_to_rad(camera.fov) * 0.5) / get_viewport().get_visible_rect().size.y
			var dz := per_px / maxf(0.35, sin(_pitch))
			var move := -_cam_right() * rel.x * per_px + _cam_forward() * rel.y * dz
			_target += move
			var dt := maxf(get_process_delta_time(), 0.001)
			_target_v = Vector2(move.x, move.z) / dt
		"fruit", "tray_fruit":
			var ghost: Node3D = _touch.get("ghost", _touch.get("node"))
			if ghost:
				ghost.global_position = ground_point(pos) + Vector3(0, 0.6, 0)


func _release(pos: Vector2) -> void:
	var t := _touch
	_touch = {}
	match t.mode:
		"pending":
			_tap(t)
		"carry":
			t.node.set_down()
		"pan":
			_target_v = _target_v.limit_length(14.0)
		"move_item":
			_drop_item(t, pos)
		"fruit", "tray_fruit":
			var target := _pick(pos)
			var id: String = t.fruit
			if t.mode == "fruit":
				remove_ground_fruit(t.node)
				Game.add_fruit(id)
			else:
				t.ghost.queue_free()
			if target.kind == "dino":
				target.node.feed(id)
			elif t.mode == "fruit":
				Game.say("Put it in the basket. 🧺")
		"longpet":
			pass


## Letting go of a held tree / bush / decoration: there, if there's room;
## in 📦 if dropped on it; otherwise back where it was.
func _drop_item(t: Dictionary, pos: Vector2) -> void:
	var node: Node3D = t.node
	node.remove_meta("held")
	node.set_lifted(false)
	FruitLook.set_tint(node, Color.WHITE)
	hud.show_put_away(false)
	if hud.over_put_away(pos):
		put_away(node)
		return
	if spot_ok(node.position, node.radius(), node):
		Sfx.play("pop")
	else:
		node.move_to(t.from)
		Sfx.play("no")
		Game.say("No room there (or it's wet), so it went back. 🌱")


func _tap(t: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	match t.kind:
		"dino":
			var d: Dino = t.node
			if _last_tap.dino == d and now - _last_tap.at < Tune.TOUCH.DOUBLE_TAP_MS / 1000.0:
				focus_dino(d)
				_last_tap = {"dino": null, "at": -10.0}
			else:
				d.pet()
				hud.pat_hand(t.screen)
				_last_tap = {"dino": d, "at": now}
		"fruit":
			collect_ground_fruit(t.node)
		"egg":
			t.node.rock()
			var left := ceili(float(t.node.entry.left))
			Game.say("🥚 Rock-a-bye… it'll hatch in about %d s." % left if left > 3 else "🥚 It's hatching!")
		"plant":
			if chosen and not chosen.is_asleep():
				var p: Plant = t.node
				Game.say("%s ran over to the %s! 💨" % [chosen.data.name, p.info.model.replace("_", " ")])
				chosen.raid(p, true)
			elif chosen:
				Game.say("%s is asleep. Let it rest first. 💤" % chosen.data.name)
		"decor":
			var dc: Decor = t.node
			dc.wiggle()
			if dc.info.get("use", "") == "nap" and chosen and not chosen.is_asleep():
				if chosen.data.rest < 70.0:
					chosen.nap(dc)
				else:
					Game.say("%s isn't sleepy yet. (Hold things to move them.)" % chosen.data.name)
			else:
				Game.say("%s · hold it to move it" % dc.info.label)
		_:
			if focus:
				zoom_out()


## A long press: on a dino the hand stays and pats; on a tree, bush or
## decoration it picks it up to move it.
func _update_touch(_delta: float) -> void:
	if _touch.get("mode") == "pending" and _touch.kind in ["dino", "plant", "decor"]:
		if Time.get_ticks_msec() - _touch.at > Tune.TOUCH.HOLD_MS:
			if _touch.kind == "dino":
				_touch.mode = "longpet"
				_touch["next_pat"] = 0.0
			else:
				var node: Node3D = _touch.node
				if node is Decor and node.user and is_instance_valid(node.user):
					node.user.wake(true)
				_touch.mode = "move_item"
				_touch["from"] = node.position
				# Keep it where it is under the pointer (you grab it by its middle, not its base).
				_touch["grab_off"] = node.position - ground_point(_touch.start)
				_touch.grab_off.y = 0.0
				node.set_meta("held", true)
				node.set_lifted(true)
				hud.show_put_away(true)
				Sfx.play("hop")
				if focus:
					zoom_out()
	if _touch.get("mode") == "longpet":
		var now := Time.get_ticks_msec() / 1000.0
		if now >= _touch.next_pat:
			_touch.next_pat = now + Tune.TOUCH.PET_EVERY
			_touch.node.pet()
			hud.pat_hand(_touch.screen)


## The Food tray: dragging a fruit tile out onto a dino.
func start_tray_drag(id: String) -> void:
	var ghost := FruitLook.make(Game.base_fruit(id), id.begins_with("huge"))
	add_child(ghost)
	ghost.global_position = ground_point(get_viewport().get_mouse_position()) + Vector3(0, 0.6, 0)
	_touch = {"mode": "tray_fruit", "kind": "tray", "fruit": id, "ghost": ghost}


# ---- Testing from the command line ----
# godot --path godot -- --shot=/tmp/a.png [--focus] [--tray=food] [--wait=3]
#   [--yaw=deg] [--pitch=deg] [--dist=m] [--at=x,z]   camera
#   [--place=id]  start placing a shop item   [--hold=1]  hold plant 0 (to move it)

func _mouse(at: Vector2, down: bool, move := false) -> void:
	var e: InputEvent
	if move:
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)


func _read_test_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		_shot[kv[0]] = kv[1] if kv.size() > 1 else true
	if _shot.has("shot"):
		_shot["t"] = 0.0
		if _shot.has("yaw"):
			_yaw = deg_to_rad(float(_shot.yaw))
		if _shot.has("pitch"):
			_pitch = deg_to_rad(float(_shot.pitch))
		if _shot.has("dist"):
			_dist = float(_shot.dist)
		if _shot.has("at"):
			var xz: PackedStringArray = String(_shot.at).split(",")
			_target = Vector3(float(xz[0]), _target.y, float(xz[1]))
		if _shot.has("yaw") or _shot.has("pitch") or _shot.has("dist") or _shot.has("at"):
			_cam_look = _target
			_cam_pos = _target + _orbit(_yaw, _pitch, _dist)
	else:
		_shot = {}


func _run_test(delta: float) -> void:
	# --race=level,event,tier: run a race with dino 0 (--go starts it, with
	# --auto your dino boosts by itself; --egg buys an egg; --hatch hatches it).
	if _shot.has("race") and not _shot.has("raced") and _shot.t > 0.4:
		_shot["raced"] = true
		var a: PackedStringArray = String(_shot.race).split(",")
		dinos[0].data.fullness = 80.0
		dinos[0].data.rest = 80.0
		if _shot.has("stats"):
			for st in Tune.STATS:
				dinos[0].data.stats[st] = int(_shot.stats)
		start_race(dinos[0], a[0], a[1], int(a[2]))
		if race and _shot.has("go"):
			race.auto = _shot.has("auto")
			race.start_now()
		if race and _shot.has("fast"):
			Engine.time_scale = float(_shot.fast)
	if _shot.has("hidebody"):
		for d in dinos:
			if d._body_mesh:
				d._body_mesh.visible = false
	# --wear=kind:color,kind:color dresses dino 0 (--wear2 dino 1).
	for wi in [["wear", 0], ["wear2", 1]]:
		if _shot.has(wi[0]) and not _shot.has(wi[0] + "ed") and dinos.size() > wi[1]:
			_shot[wi[0] + "ed"] = true
			for it in String(_shot[wi[0]]).split(","):
				Game.wardrobe.append(it)
				dinos[wi[1]].data.accessories[Gear.slot_of(it)] = it
			dinos[wi[1]].dress()
	if _shot.has("finishes") and not _shot.has("finished"):
		_shot["finished"] = true
		dinos[0].data.finish = "shiny"
		dinos[1].data.finish = "jewel"
		for d in dinos:
			d.apply_colors()
	if _shot.has("leave") and race and _shot.t > float(_shot.leave) and not _shot.has("left"):
		_shot["left"] = true
		race.done.emit({})
	if _shot.has("egg") and not _shot.has("egged") and _shot.t > 0.4:
		_shot["egged"] = true
		var e := Eggs.roll({"finish": _shot.egg} if _shot.egg is String else {})
		e["tummy"] = Tune.COLORS.pink.hex
		Game.add_egg(e)
		if _shot.has("hatch"):
			Game.eggs[-1].left = 1.5
	_shot.t += delta
	var wait := float(_shot.get("wait", 3.0))
	if _shot.has("focus") and not _shot.has("focused") and _shot.t > 0.5:
		_shot["focused"] = true
		focus_dino(dinos[int(_shot.focus) if _shot.focus is String else 0])
	if _shot.has("turn") and _shot.t < 0.6:
		for d in dinos:
			d.set_meta("test_turn", deg_to_rad(float(_shot.turn)))
	if _shot.has("about") and _shot.t > 0.9 and not _shot.has("abouted"):
		_shot["abouted"] = true
		hud.card._show_page(String(_shot.get("page", "about")))
	if _shot.has("tray") and not _shot.has("opened") and _shot.t > 0.5:
		if _shot.has("shoptab"):
			hud._shop_tab = _shot.shoptab
		_shot["opened"] = true
		hud.toggle_tray(_shot.tray)
	if _shot.has("feed") and not _shot.has("fed") and _shot.t > 0.6:
		_shot["fed"] = true
		dinos[0].feed("apple")
	if _shot.has("profile"):
		# Testing: a clean model shot (eyes open, no trees or bushes behind).
		for d in dinos:
			d._happy = 0.0
			d._blink = 0.0
			if not d.has_meta("teal"):
				d.set_meta("teal", true)
				d.data.color = Tune.COLORS.teal.hex
				d.apply_colors()
		for it in items():
			it.visible = false
	if _shot.has("sleep") and not _shot.has("slept") and _shot.t > 0.45:   # (after --baby adds its baby)
		_shot["slept"] = true
		for d in dinos:
			d._start_job("sleep")
			d.data.asleep = true
			d.data.rest = 5.0
			var bm: MeshInstance3D = d._body_mesh
			print("blend shapes: ", bm.mesh.get_blend_shape_count(), " curl idx ", bm.find_blend_shape_by_name("curl"), " ", bm.mesh.get_class())
	if _shot.has("pet") and _shot.t > 0.5 and fmod(_shot.t, 0.4) < delta:
		dinos[0].pet()
	if _shot.has("debug") and fmod(_shot.t, 0.5) < delta:
		var d0: Dino = dinos[0]
		print("t=%.1f action=%s pos=%s side=%d heart=%.2f happy=%.2f parts=%s mode=%s" % [_shot.t, d0.action, d0.position, GardenMap.side(d0.position), d0._heart_amt, d0._happy, d0._parts.has("TailHeart"), _touch.get("mode", "-")])
	if _shot.has("paddle") and not _shot.has("paddled") and _shot.t > 0.6:
		_shot["paddled"] = true
		dinos[0].paddle(false)
	if _shot.has("island") and not _shot.has("sent") and _shot.t > 0.5:
		_shot["sent"] = true
		dinos[0].walk_to_test(Vector3(12.0, 0, -2.0))
	if _shot.has("place") and not _shot.has("placed") and _shot.t > 0.5:
		_shot["placed"] = true
		start_placing({"id": _shot.place})
	if _shot.has("fly") and not _shot.has("flown"):
		_shot["flown"] = true
		for d in dinos:
			d.data.stats["fly"] = int(_shot.fly)
			d.apply_size()
	if _shot.has("baby") and not _shot.has("babied") and _shot.t > 0.3:
		_shot["babied"] = true
		add_baby()
		var b: Dino = dinos[-1]
		var lean: String = _shot.baby if _shot.baby is String else "power"
		if lean != "none":   # --baby=none: a baby with no lean yet
			b.data.late_training[lean] = 12
			b.data.late_training["run" if lean != "run" else "swim"] = 4
		b.data.grow = float(_shot.get("grow", 0.9))
		b.apply_size()
		if _shot.has("evolve"):
			b.data.grow = 1.0
			b._grow_up()
			b.data.cocoon_left = float(_shot.get("cocoon", 0.4))
	if _shot.has("bash") and not _shot.has("bashed") and _shot.t > 0.6:
		_shot["bashed"] = true
		dinos[0].raid(plants[0], true)
	# Simulated mouse: --carry drags dino 0 into the pond; --dbl double-taps it.
	if _shot.has("carry") and _shot.t > 0.8 and not _shot.has("carried"):
		_shot["carried"] = true
		var from := camera.unproject_position(dinos[0].global_position + Vector3(0, 0.6, 0))
		var to := camera.unproject_position(Tune.POND.CENTER)
		_mouse(from, true)
		for i in 11:
			_mouse(from.lerp(to, i / 10.0), true, true)
			await get_tree().process_frame
		_mouse(to, false)
	if _shot.has("hold") and _shot.t > 0.8 and not _shot.has("held"):
		# Drives the touch code directly (a real mouse over the window would
		# otherwise add its own movements): hold the apple tree, carry it
		# right, let go.
		_shot["held"] = true
		var at := camera.unproject_position(plants[0].global_position + Vector3(0, 1.5, 0))
		_touch = _pick(at)
		_touch["start"] = at
		_touch["at"] = Time.get_ticks_msec()
		_touch["mode"] = "pending"
		await get_tree().create_timer(Tune.TOUCH.HOLD_MS / 1000.0 + 0.15).timeout
		print("held: ", _touch.get("mode"))
		for i in 10:
			_motion(at + Vector2(i * 15, 0), Vector2(15, 0))
			await get_tree().process_frame
		if str(_shot.get("hold")) == "drop":
			var from: Vector3 = plants[0].position
			_release(at + Vector2(150, 0))
			print("moved apple tree from ", from, " to ", plants[0].position, " entry ", plants[0].entry.x, ",", plants[0].entry.z)
	if _shot.has("dbl") and _shot.t > 0.8 and not _shot.has("dbled"):
		_shot["dbled"] = true
		var at := camera.unproject_position(dinos[0].global_position + Vector3(0, 0.6, 0))
		_mouse(at, true)
		_mouse(at, false)
		await get_tree().create_timer(0.1).timeout
		_mouse(at, true)
		_mouse(at, false)
	if _shot.t >= wait and not _shot.has("done"):
		_shot["done"] = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot.shot)
		print("screenshot saved: ", _shot.shot)
		get_tree().quit()
