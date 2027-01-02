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

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var camera: Camera3D
var hud: Hud
var dinos: Array[Dino] = []
var plants: Array[Plant] = []
var decor: Array[Decor] = []
var ground_fruit: Array[Node3D] = []
var eggs: Array[Egg] = []
var race: Race                       # the race being run (the garden waits meanwhile)
var minigame: Minigame               # a garden minigame being played (it has the pointer meanwhile)
var chosen: Dino                     # the picked dino (gold ring)
var _soar := 0.0                     # 0 to 1: the dino the camera is on is up flying
var focus: Dino                      # the dino the camera is zoomed in on
var cam_keys := {}                   # camera buttons held on screen: "left", "right", "in", "out", "up", "down"

var _target: Vector3                 # what the whole-garden view looks at
var _target_v := Vector2.ZERO        # drag-panning glide (x, z)
var _yaw := 0.0
var _pitch := 0.0
var _over_water := 0.0   # 0 to 1: looking down on a dino in the water
var _dist := 0.0
var _cam_pos: Vector3
var _cam_look: Vector3
var _touch := {}                     # what the pointer is doing right now
var item_turn := 0                    # the ⟲ ⟳ buttons held while placing: -1, 0, 1
var _placing := {}                   # placing something from the shop: {"node", "entry"}
var _last_tap := {"dino": null, "at": -10.0}
var _edge_wait := 0.0
var _pinch := {}                     # two fingers on the garden: {"a", "b" (finger ids), "pa", "pb" (where), "item" (a held decoration they turn)}
var _clouds: Array[Node3D] = []
var daylight: Daylight
var _floaters: Array[MeshInstance3D] = []   # Neon Night's floating shapes
var picked_item: Node3D = null   # a tapped tree / bush / decoration: its buttons are out until you tap the grass
var _props: Array = []   # the land's own props (palms, crystals, pillars...): {"meshes", "box": AABB, "f": fade}
var colosseum: Colosseum
var _sun: DirectionalLight3D
var _sky_mat: ShaderMaterial
var _save_tick := 0.0
var _friend_tick := 0.0
var _breed_tick := 0.0
var _courting := false
var _share_tick := 0.0
var _bonked := {}        # "idA|idB" -> time they last bonked
var _world_env: WorldEnvironment   # space round the garden (set aside during races: they have their own sky)
var _garden_env: Environment
var _shot := {}                      # testing: --shot=path takes a screenshot and quits
var wishes: Wishes
var nature: Nature                   # what their personalities make them do
var care: PlantCare                  # how they look after growing plants
var play: Play                       # the ball, and pouncing
var pastimes: Pastimes               # what they do with the decorations (pastimes.gd)
var life: Life                       # birthdays, and the ends of lives
var _sprays: Array[Node3D] = []       # the mist where each waterfall lands
var lawn: Lawn = null                 # the painted lawn, in the grassy gardens
var small: SmallPlants       # the little flowers, grass, plants and stones, drawn in one go
var hole: Hole = null                 # the mysterious hole
var practice: Practice = null         # the practice course on the front lawn
var plaza: Plaza = null               # the race hub, while you're there
var shop: Shop = null                 # the shop, while you're in it
var wardrobe: Wardrobe = null         # a dino's wardrobe, while it's open
var scrapbook: Scrapbook              # your scrapbook, open
var garage: Garage = null             # Dino Storage, while you're down there
var _came_from := ""                 # races started from the plaza go back to it
var _land: Node3D                    # the garden's ground, cliffs and water
var _bell: Node3D                    # the temple garden's bell (it swings when rung)
var _bell_swing := 0.0


func _ready() -> void:
	Game.visited[Game.garden_id] = true
	GardenMap.load_layout(Game.garden_id)
	_build_world()
	if Practice.here():
		practice = Practice.new()
		add_child(practice)
		practice.setup(self)
	for e in Game.decor:
		# Something left where the land has changed (the beach's new sea): onto dry sand.
		var at := Vector3(float(e.get("x", 0.0)), 0, float(e.get("z", 0.0)))
		var r: float = float(Tune.DECOR.get(e.id, {}).get("radius", 0.5))
		if Tune.DECOR.has(e.id) and GardenMap.in_water(at, r * 0.5 + 0.2):
			var dry := GardenMap.nearest_dry(at, r * 0.5 + 0.4)
			e.x = snappedf(dry.x, 0.01)
			e.z = snappedf(dry.z, 0.01)
		elif practice and Tune.DECOR.has(e.id) and practice.covers(at, r * 0.7):   # (the practice course is there now: just beside it)
			var free := _beside_practice(at, r, e)
			e.x = snappedf(free.x, 0.01)
			e.z = snappedf(free.z, 0.01)
		_add_item(e)
	_add_scenery()
	small = SmallPlants.new()
	add_child(small)
	small.setup(self)
	if Lawn.here():
		lawn = Lawn.new()
		add_child(lawn)
		lawn.setup(self, _land)
	hole = Hole.new()
	add_child(hole)
	hole.setup(self)
	_solid_dirty = true
	add_child(Glow.new())   # (glowing things lighting up what's round them)
	for p in plants:
		if Game.loaded_away > 0.0:
			p.grow(minf(Game.loaded_away, 3600.0), false)   # plants and fruit keep growing while you're away
	for d in Game.dinos:
		_spawn(d)
	for e in Game.eggs:
		if Game.loaded_away > 0.0:
			e.left = maxf(1.0, float(e.left) - minf(Game.loaded_away, 3600.0))   # eggs keep warming while you're away
		_spawn_egg(e)
	_stagger()
	nature = Nature.new()
	add_child(nature)
	nature.setup(self)
	care = PlantCare.new()
	add_child(care)
	care.setup(self)
	wishes = Wishes.new()
	add_child(wishes)
	wishes.setup(self)
	play = Play.new()
	add_child(play)
	play.setup(self)
	pastimes = Pastimes.new()
	add_child(pastimes)
	pastimes.setup(self)
	life = Life.new()
	add_child(life)
	life.setup(self)
	Game.eggs_changed.connect(_sync_eggs)
	if not dinos.is_empty():
		choose(dinos[0])
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	Game.trained.connect(_on_trained)
	home_view(true)
	_read_test_args()
	if girl_out or _shot.has("girl"):
		play_as_girl(true)
	Music.play(Game.garden_id)
	Screen.place(Game.garden_id)
	if arrived:
		_greet()


## The first words, once you can see the garden.
func _greet() -> void:
	var gi: Dictionary = Tune.GARDENS[Game.garden_id]
	if Game.new_track and practice:   # just bought: here it is
		Game.new_track = false
		_target = practice.mid + Vector3(0, 0.6, 0)
		_pitch = deg_to_rad(30.0)
		_dist = 15.0
		_cam_look = _target
		_cam_pos = _target + _orbit(_yaw, _pitch, _dist)
		Music.sting("win")
		for i in 8:
			color_puff(practice.at(practice.length() * i / 8.0) + Vector3(0, 0.6, 0), [Ui.hot(Ui.PINK), Ui.hot(Ui.LEMON), Ui.hot(Ui.BLUE), Ui.hot(Ui.MINT)][i % 4], 14)
		Game.say("🏁 The race track is open! Tap a part of it, or drop a dino on it.")
	elif dinos.is_empty() and Game.eggs.any(func(e): return e.has("starter")):
		Game.say("🥚 Look, eggs! Tap them to rock them: they'll hatch sooner.")
	elif dinos.is_empty():
		Game.say("%s %s: no dinos here yet. Move one here from its card (🏡 Home), or buy an egg in the Shop." % [gi.icon, gi.label])
	else:
		Game.say("%s Welcome to %s%s! Tap a dino to pet it, double-tap to see its card." % [gi.icon, "the " if gi.get("the", false) else "", gi.label])
		if _shot.is_empty():
			nature.welcome()
	if not Game.late_tools.is_empty() and not dinos.is_empty():   # (for cups won before there were any)
		Music.sting("win")
		Game.say("🎁 For the Beginner cups you've won: %s! %s" % [" and ".join(Game.late_tools.map(func(id): return Tune.TOOLS[id].a)),
			"Seeds get dug in by themselves now, and you can tap a growing plant to water it." if Game.late_tools.size() > 1 else String(Tune.TOOLS[Game.late_tools[0]].news).get_slice("! ", 1)])
		Game.late_tools = []


func _exit_tree() -> void:
	Decor.clear_scenery()


# ---- The first picture ----

## A browser has to get each look ready the first time it's drawn. As the game
## opens that all happens behind the loading screen (loading.gd): the land, the
## dinos and the menus first, then the rest one after the other, and only when
## pictures come smoothly does the screen lift. From then on it's all ready.
static var _seen := false
var _to_come: Array = []    # what's still to join: lists of nodes
const CALM_S := 12.0        # how long after that before other things get ready in the background (hole.gd)
var _calm_from := CALM_S
var _firsts: Node3D
var arrived := true         # everything's here (the portraits wait for it too: hud.gd)

func _stagger() -> void:
	if _seen:
		return
	_seen = true
	if not OS.has_feature("web") and not OS.get_cmdline_user_args().has("--stagger"):
		return
	arrived = false
	_to_come = [[hole] if hole else [], [lawn] if lawn else [], _sprays]
	for group in _to_come:
		for n in group:
			n.visible = false


func _join_in() -> void:
	if _to_come.is_empty():
		arrived = true
		Screen.rehearse(true)
		_open_up()
		return
	for n in _to_come.pop_front():
		n.visible = true
	if _to_come.is_empty():   # the first hearts, words and puffs too (too small to see, and under the lawn)
		_firsts = Node3D.new()
		_firsts.position = Vector3(0, 0, -4)
		_firsts.scale = Vector3.ONE * 0.002
		for on_top in [true, false]:
			_firsts.add_child(WarmUp.words(true, on_top))
		for m in [Look.skin(), Look.eye()] if dinos.is_empty() else []:   # (only eggs so far: for when the first one hatches)
			var bit := MeshInstance3D.new()
			bit.mesh = BoxMesh.new()
			bit.material_override = m
			_firsts.add_child(bit)
		camera.add_child(_firsts)
		color_puff(_target + Vector3.DOWN * 3.0, Color.WHITE, 1)
		if Game.storage_open():
			Sunk.warm(self, true)


func calm() -> bool:
	return arrived and not Loading.up and _clock >= _calm_from


## Everything's here: the loading screen lifts once it runs smoothly.
func _open_up() -> void:
	await Loading.smooth()
	Screen.rehearse(false)
	if is_inside_tree():
		await Loading.smooth()
	if is_inside_tree():
		_firsts.queue_free()
		Look.keep(self)   # (so coming back to this garden is quick too)
		Loading.lift()
		_calm_from = _clock + CALM_S
		_greet()


func _spawn(d: DinoData) -> Dino:
	var dino := Dino.new()
	add_child(dino)
	dino.setup(d, self)
	# Saved mid-paddle, or somewhere the garden has changed: start on dry land.
	if GardenMap.in_water(dino.position, 0.3) or not GardenMap.on_lawn(dino.position):
		dino.position = GardenMap.nearest_dry(dino.position, 0.6)
	dino.position = off_hole(dino.position)
	dinos.append(dino)
	return dino


## The garden's own scenery (its props, flower clumps, grass patches,
## plants and stones), each where it was built unless it's been moved or put
## away (then it's an ordinary decor entry: Game.scenery_taken()).
func _add_scenery() -> void:
	var taken: Array = Game.scenery_taken()
	for s in GardenMap.L.get("scenery", []):
		var id := "scn_" + String(s[1])
		if s[0] in taken or not Tune.DECOR.has(id):
			continue
		if practice and practice.covers(Vector3(float(s[2]), 0, float(s[3])), 0.35):
			continue   # (the practice course is there)
		_add_item({"id": id, "piece": "%s/%s" % [Game.garden_id, s[0]], "x": float(s[2]), "z": float(s[3]),
			"rot": 0.0, "r": float(s[4]), "default": true})


## The nearest free ground to `from` that's clear of the practice course.
func _beside_practice(from: Vector3, r: float, mine: Dictionary) -> Vector3:
	var best := from
	var best_d := INF
	for i in 60:
		for k in 60:
			var p := Vector3(-15.0 + k * 0.5, 0, -10.0 + i * 0.5)
			var d := p.distance_to(from)
			if d >= best_d or practice.covers(p, r * 0.7 + 0.2) or not GardenMap.on_ground(p, 1.0) or GardenMap.in_water(p, r * 0.5 + 0.2):
				continue
			var clear := true
			for o in Game.decor:
				if o != mine and Tune.DECOR.has(o.id) and Vector2(p.x - float(o.x), p.z - float(o.z)).length() < (r + float(Tune.DECOR[o.id].get("radius", 0.5))) * 0.8:
					clear = false
					break
			if clear:
				best = p
				best_d = d
	return best


## A piece of the garden's own scenery was moved, turned or put away: from
## now on it's saved like any decoration.
func _own(node: Node3D) -> void:
	if node is Decor and node.entry.get("default", false):
		node.entry.erase("default")
		Game.decor.append(node.entry)
		Game.scenery_taken().append(String(node.entry.piece).get_slice("/", 1))


## Where the music plays (a boombox), or null.
func music_spot() -> Decor:
	for dc in decor:
		if dc.info.get("music", false) and not dc.has_meta("held"):
			return dc
	return null


## Things dinos can't walk through (trees, rocks...), kept up to date.
var _solid: Array[Node3D] = []
var _solid_dirty := true

func _solids() -> Array[Node3D]:
	if _solid_dirty:
		_solid_dirty = false
		_solid.clear()
		for it in items():
			if not Tune.DECOR[it.entry.id].get("walk_over", false):
				_solid.append(it)
		if hole:   # (they know better than to walk into it)
			_solid.append(hole)
		if girl and girl.sign_post:
			_solid.append(girl.sign_post)
	return _solid


## Puts a decor entry in the garden (a Plant if it grows fruit).
func _add_item(e: Dictionary) -> Node3D:
	if not Tune.DECOR.has(e.get("id", "")):
		return null
	_solid_dirty = true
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
	var sky_mat := ShaderMaterial.new()   # deep space round the floating garden
	sky_mat.shader = load("res://shaders/space_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe8f5")
	env.ambient_light_energy = Look.light(0.55)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# A soft haze so the far cliffs sit back.
	env.fog_enabled = false
	env.fog_light_color = Color("#dcecf6")
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-64, 152, 0)   # high and from the front, so shadows fall behind things
	sun.light_color = Color("#fff8ec")
	sun.light_energy = Look.light(0.75)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # (lighter than 4)
	add_child(sun)
	_sun = sun
	_sky_mat = sky_mat

	camera = Camera3D.new()
	camera.fov = Tune.CAMERA.FOV
	camera.far = 300.0
	add_child(camera)
	camera.current = true


	# The land: lawn, cliffs, waterfalls, river, creek and pool.
	var gid := Game.garden_id
	var land: Node3D = load("res://models/terrain.glb" if gid == "orchard" else "res://models/terrain_%s.glb" % gid).instantiate()
	_set_water_colors(Tune.GARDENS[gid].get("water"))   # (before dress: the pond copies the water material)
	_set_falls_colors(Tune.GARDENS[gid].get("falls"))
	Look.dress(land, 0.0)   # (no ink lines: it's not for the dinos to use, see Decor.used)
	for mi in Look.meshes(land):   # (but the bell is)
		if String(mi.name).begins_with("Bell") or String(mi.name) == "Prop_BellFrame":
			mi.material_override = Look.scenery(0.0)
			Look._smooth_outline(mi, 2.0)   # (one unbroken line round it, not one round every edge)
	_gather_props.call_deferred(land)
	for mi in Look.meshes(land):
		var n := String(mi.name)
		if n.begins_with("Water") or n == "Ground" or n == "CliffTop":
			mi.material_overlay = null
			if mi.material_override is ShaderMaterial and n in ["Ground", "CliffTop"]:
				mi.material_override = Look.scenery(0.0)   # no ink line round the ground itself
		# The land doesn't cast sun shadows (the sun is in front, so they'd
		# fall behind it, out of sight), which saves the graphics chip a lot.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n in ["Cliffs", "CliffTop", "CliffDrape", "CliffStones", "DiskSide"]:
			mi.material_override = Look.cliff()   # phases out where it would block the view
			mi.material_overlay = null
	add_child(land)
	_land = land

	# The bridges: the owner's wooden bridge, or the temple garden's stone
	# overpasses (their decks run along the model's z).
	for b in GardenMap.bridges:
		var wood: bool = b.get("model", "bridge") == "bridge"
		var bridge: Node3D = load("res://models/%s.glb" % b.get("model", "bridge")).instantiate()
		if wood:
			for mi in Look.meshes(bridge):
				mi.material_override = Look.textured("res://models/bridge_wood.png", 0.0)
		else:
			Look.dress(bridge, 0.0)
		bridge.position = Vector3(float(b.x), 0.02 if wood else 0.0, float(b.z))
		bridge.rotation.y = PI / 2 - deg_to_rad(float(b.get("angle", 0.0)))
		add_child(bridge)

	# The temple garden's bell: tap it to ring it.
	_bell = land.find_child("Bell", true, false)
	if _bell:
		var body := StaticBody3D.new()
		body.collision_layer = 16
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var s := BoxShape3D.new()   # the whole bell shrine (columns, beam and bell), easy to click
		s.size = Vector3(3.0, 4.2, 1.4)
		shape.shape = s
		shape.position = Vector3(0, -1.9, 0)
		body.add_child(shape)
		body.set_meta("bell", true)
		_bell.add_child(body)

	if gid == "neon":
		_build_neon(land, env)

	# Spray where each waterfall lands.
	for f in GardenMap.L.falls:
		_add_spray(Vector3(f.into[0], 0.0, f.into[1]), float(f.width))

	# Puffy 3D clouds drifting left to right above the cliffs (Tune.CLOUDS),
	# one shared material so the time of day can tint them all.
	var C: Dictionary = Tune.CLOUDS
	var cloud_mat := Look.flat(Color.WHITE, 3.0)
	for i in (3 if gid == "neon" else C.COUNT):
		var c := _cloud(cloud_mat)
		var span: float = C.WRAP * 2.0
		c.position = Vector3(-C.WRAP + span * (i + randf_range(0.1, 0.9)) / C.COUNT,
			randf_range(C.HEIGHT[0], C.HEIGHT[1]), randf_range(C.DEPTH[0], C.DEPTH[1]))
		c.set_meta("speed", randf_range(C.SPEED[0], C.SPEED[1]))
		add_child(c)
		_clouds.append(c)

	# Time of day from the computer's clock.
	daylight = Daylight.new()
	add_child(daylight)
	daylight.setup(_sun, _world_env.environment, _sky_mat, cloud_mat)


## Neon Night's extras: the lawn's faint glowing grid, soft bloom round
## bright things, the big striped sun low behind the garden, a ring of
## distant glowing-edged mountains, and geometric shapes floating above
## the lawn (Tune.NEON, make_models.py NEON).
func _build_neon(land: Node3D, env: Environment) -> void:
	var N: Dictionary = Tune.NEON
	if N.GRID > 0.0:
		for mi in Look.meshes(land):
			if String(mi.name) == "Ground":
				mi.material_override = Look.neon_ground()
	if N.BLOOM > 0.0:
		env.glow_enabled = true
		env.glow_intensity = N.BLOOM
		env.glow_hdr_threshold = N.BLOOM_FROM
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# The sun.
	var sun := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(N.SUN.size)
	sun.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/synth_sun.gdshader")
	sun.material_override = sm
	sun.position = N.SUN.at
	sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun)
	# The mountains: jagged ridges all the way round.
	for M in N.MOUNTAINS:
		_mountain_ring(M)
	# Neon outlines (triangles, squares, rings) hanging in the air by the
	# cliffs, facing the middle, bobbing and turning a little.
	var F: Dictionary = N.FLOAT
	for f in GardenMap.L.get("floaters", []):
		var m := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.rings = {"tri": 3, "square": 4}.get(String(f[3]), 32)
		t.ring_segments = 6
		t.outer_radius = F.size
		t.inner_radius = F.size - F.tube * 2.0
		m.mesh = t
		m.material_override = Look.neon(0.0)
		Look.param(m, "tint", Color(String(f[4])))
		m.position = Vector3(float(f[0]), float(f[1]), float(f[2]))
		var face := atan2(-m.position.x, -m.position.z)
		m.rotation = Vector3(PI / 2, face, 0)
		m.set_meta("home_y", float(f[1]))
		m.set_meta("face", face)
		m.set_meta("phase", randf() * TAU)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_floaters.append(m)


## One ring of distant mountains (Tune.NEON.MOUNTAINS).
func _mountain_ring(M: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + int(M.radius)
	var peaks: Array[float] = []
	for i in int(M.peaks):
		peaks.append(rng.randf_range(M.height[0], M.height[1]))
	var steps := int(M.peaks) * 6
	var pts: Array[Vector3] = []
	var tops: Array[float] = []
	for i in steps + 1:
		var u := float(i) / steps * int(M.peaks)
		var a := int(u) % int(M.peaks)
		var f := u - floorf(u)
		var tri := 1.0 - absf(f * 2.0 - 1.0)   # up to each peak and down again...
		tri = tri * tri * (3.0 - 2.0 * tri)    # ...rounded, soft hills rather than spikes
		var nxt: float = peaks[(a + 1) % int(M.peaks)]
		var low := minf(peaks[a], nxt) * 0.45     # the saddle between peaks
		var h: float = lerpf(low if f > 0.5 else minf(peaks[a], peaks[(a + int(M.peaks) - 1) % int(M.peaks)]) * 0.45, peaks[a], tri) + sin(u * 11.0) * 0.5
		var ang := float(i) / steps * TAU
		pts.append(Vector3(sin(ang) * M.radius, M.base, -cos(ang) * M.radius))
		tops.append(M.base + h)
	for i in steps:
		var a0 := pts[i]
		var a1 := pts[i + 1]
		var b0 := Vector3(a0.x, tops[i], a0.z)
		var b1 := Vector3(a1.x, tops[i + 1], a1.z)
		var u0 := float(i) / steps
		var u1 := float(i + 1) / steps
		for v in [[a0, Vector2(u0, 0)], [b0, Vector2(u0, 1)], [b1, Vector2(u1, 1)],
				[a0, Vector2(u0, 0)], [b1, Vector2(u1, 1)], [a1, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var mtn := MeshInstance3D.new()
	mtn.mesh = st.commit()
	var mm := ShaderMaterial.new()
	mm.shader = load("res://shaders/synth_mountains.gdshader")
	mm.set_shader_parameter("body", M.body)
	mm.set_shader_parameter("haze", M.haze)
	mtn.material_override = mm
	mtn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mtn)


## One cloud: a row of round puffs, biggest in the middle, with a flat-ish
## bottom (squashed blobs), like a cartoon cumulus.
func _cloud(mat: Material) -> Node3D:
	var C: Dictionary = Tune.CLOUDS
	var root := Node3D.new()
	var n := randi_range(C.PUFFS[0], C.PUFFS[1])
	var width := 0.0
	for i in n:
		var u := (float(i) / maxf(1.0, n - 1.0)) * 2.0 - 1.0   # -1 … 1 along the cloud
		var r := randf_range(C.SIZE[0], C.SIZE[1]) * (1.0 - 0.35 * u * u)
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 20
		s.rings = 10
		m.mesh = s
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		width += r * 1.1
		m.position = Vector3(width - r * 0.5, r * 0.45 * (1.0 - u * u) + randf_range(-0.2, 0.3), randf_range(-0.6, 0.6))
		m.scale = Vector3(1.0, 0.78, 0.85)   # a little squashed: flatter on the bottom
		root.add_child(m)
	for m in root.get_children():   # center it
		m.position.x -= width * 0.5
	return root


## Each garden's water colors (Tune.GARDENS "water"; null: the usual).
func _set_falls_colors(f) -> void:
	for k in ["water", "foam"]:
		Look.waterfall().set_shader_parameter(k, f[k] if f else null)


func _set_water_colors(w) -> void:
	for m in [Look.water(), Look.flow_water()]:
		for k in ["shallow", "deep", "ripple"]:
			if w:
				m.set_shader_parameter(k, w[k])
			else:
				m.set_shader_parameter(k, null)   # (back to the shader's own color)


## Rings the temple garden's bell: it swings and dongs, and dinos nearby
## look up (and the playful ones hop).
## Rung by you, or by a dino who's jumped up and bonked it.
func ring_bell(by: Dino = null) -> void:
	if not _bell:
		return
	_bell_swing = 1.0
	for i in Tune.BELL.RINGS:
		get_tree().create_timer(i * 0.9).timeout.connect(func(): Sfx.play("bell", 1.0 - i * 0.04))
	for d in dinos:
		if d != by and not d.is_asleep() and d.position.distance_to(_bell.global_position) < 14.0 and d.is_free():
			d._face_toward(_bell.global_position)
			if d.data.traits.get("playful", 0.4) > 0.45:
				d.hop(2.4)
	nature.startle(_bell.global_position, 9.0)
	Game.say("Ding dong! 🔔" if by == null else "%s jumped up and rang the bell. Ding dong! 🔔" % by.data.name)


## A little puff of colored bubbles (dye fruit burps and sneezes).
## A bite taken: a few crumbs hop out and drop.
func crumbs(at: Vector3, color: Color) -> void:
	for i in 5:
		var c := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = randf_range(0.02, 0.035)
		ball.height = ball.radius * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		c.mesh = ball
		c.material_override = Look.flat(color.lightened(randf_range(0.0, 0.35)))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		var go := Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
		var high := randf_range(0.12, 0.28)
		var tw := c.create_tween()
		tw.tween_method(func(k: float): c.global_position = at + go * k + Vector3.UP * (4.0 * high * k * (1.0 - k) - (at.y - 0.02) * k), 0.0, 1.0, 0.45)
		tw.tween_property(c, "scale", Vector3.ONE * 0.01, 0.2)
		tw.tween_callback(c.queue_free)


func color_puff(at: Vector3, color: Color, amount: int) -> void:
	var p := GPUParticles3D.new()
	p.amount = maxi(1, amount)
	p.lifetime = 1.4
	p.one_shot = true
	p.explosiveness = 0.85
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0.6)
	pm.spread = 50.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 0.4, 0)   # (bubbles drift up)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var curve := CurveTexture.new()
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.3))
	cv.add_point(Vector2(0.2, 1.0))
	cv.add_point(Vector2(1, 0.0))
	curve.curve = cv
	pm.scale_curve = curve
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.15, 0.15)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 2   # (spray and mist over the falls, which are drawn after the water: Look.waterfall)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()   # a bubble: a bright rim round a clearer middle
	grad.set_color(0, Color(color.lightened(0.3), 0.45))
	grad.add_point(0.75, Color(color, 0.95))
	grad.set_color(grad.get_point_count() - 1, Color(color, 0.0))
	g.gradient = grad
	mat.albedo_texture = g
	quad.material = mat
	p.draw_pass_1 = quad
	p.position = at   # (placed before it's added, so the first bubbles start at the mouth)
	add_child(p)
	Look.keep(p)   # (or every puff would get its look ready all over again)
	p.restart()
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


## White spray and a soft cloud of mist billowing up where a waterfall
## hits the water (Tune.SPRAY).
func _add_spray(at: Vector3, width: float) -> void:
	var p := Look.mist(width)
	p.position = at + Vector3(0, GardenMap.L.water_y, 0)
	add_child(p)
	_sprays.append(p)


# ---- Every frame ----

func _process(delta: float) -> void:
	if not arrived:
		_join_in()
	small.together(not hud.decorating)
	_update_touch(delta)
	_tidy_touches(delta)
	_update_camera(delta)
	_fade_around_focus(delta)
	_join_fences()
	if _bell and _bell_swing > 0.0:
		_bell_swing = maxf(0.0, _bell_swing - delta * 0.45)
		_bell.rotation.x = sin(_bell_swing * 26.0) * Tune.BELL.SWING * _bell_swing
	for m in _floaters:
		var t := Time.get_ticks_msec() / 1000.0 + float(m.get_meta("phase"))
		m.position.y = float(m.get_meta("home_y")) + sin(t * 0.8) * float(Tune.NEON.FLOAT.bob)
		m.rotation.y = float(m.get_meta("face")) + sin(t * 0.35) * float(Tune.NEON.FLOAT.sway)
	for c in _clouds:
		c.position.x += c.get_meta("speed") * delta
		if c.position.x > Tune.CLOUDS.WRAP:
			c.position.x = -Tune.CLOUDS.WRAP
	_clock += delta
	_keep_apart(delta)
	_leave_hole(delta)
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
	_friend_tick += delta
	if _friend_tick >= 1.0:
		if Game.post != "" and arrived:
			_open_post()
		_time_together(_friend_tick)
		_friend_tick = 0.0
	_fill_scrapbook(delta)
	_share_tick += delta
	if _share_tick >= Tune.TOGETHER.SHARE_CHECK_S:
		_share_tick = 0.0
		_look_for_sharing()
	_check_bonks()
	_breed_tick += delta
	if _breed_tick >= Tune.BREED.CHECK_S:
		_breed_tick = 0.0
		_look_for_couple()
	if not _shot.is_empty():
		_run_test(delta)


# ---- Camera ----

## The whole-garden view (H, the ⌂ button), right away or eased.
func home_view(at_once := false) -> void:
	var c := Tune.CAMERA
	var own: Array = Tune.GARDENS[Game.garden_id].get("view", [c.TARGET.x, c.YAW, c.NARROW_X])
	_target = Vector3(own[2] if Screen.size().x < Screen.size().y else own[0], c.TARGET.y, c.TARGET.z)
	_yaw = deg_to_rad(own[1])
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
	if garage:   # (coming up from Dino Storage has a camera of its own: lift.gd)
		Look.set_cliff_target(hole.position)
		return
	var c := Tune.CAMERA
	_steer(delta)
	Look.set_cliff_target(focus.global_position if focus and is_instance_valid(focus) else _target)
	camera.fov = Screen.fov(c.FOV)
	var pos: Vector3
	var look: Vector3
	if focus and is_instance_valid(focus):
		var high := focus.altitude()   # (flying: up with it, a little further back and quicker to keep up)
		_soar = lerpf(_soar, clampf(high / 1.5, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
		var target := focus.global_position + Vector3(0, 0.6 * Tune.DINO_SIZE + high + focus._perch * 0.85 + focus.taller() * 0.65, 0)
		look = target + _focus_shift()
		_over_water = move_toward(_over_water, 1.0 if focus._wade_goal > 0.0 and minigame == null else 0.0, delta * 0.8)
		pos = look + _orbit(_yaw, deg_to_rad(c.FOCUS_PITCH + c.FOCUS_WATER * smoothstep(0.0, 1.0, _over_water)), _focus_dist())
	elif girl and not hud.decorating and _placing.is_empty():   # (along with her)
		_soar = 0.0
		_target_v = Vector2.ZERO
		_target = girl.position * Vector3(1, 0, 1) + Vector3(0, c.TARGET.y, 0)
		look = girl.position + Vector3(0, GIRL_VIEW.UP + girl.view_up(delta), 0)
		pos = look + _orbit(_yaw, _pitch, _dist)
	else:
		_soar = 0.0
		if _touch.get("mode") != "pan":
			_target.x += _target_v.x * delta
			_target.z += _target_v.y * delta
			_target_v *= pow(c.GLIDE, delta * 60.0)
			var e := _edge_pan(delta)
			_target += _cam_right() * e
		_clamp_target()
		look = _target
		pos = _target + _orbit(_yaw, _pitch, _dist)
		if hud.decorating:   # (the lawn comes up from behind the strip)
			var down := camera.global_transform.basis.y * hud.deco.lift() * 0.6 * 2.0 * _dist * tan(deg_to_rad(camera.fov) * 0.5) / maxf(Screen.size().y, 1.0)
			look -= down
			pos -= down
	var quick := lerpf(c.SMOOTH, c.SMOOTH_FLYING, _soar)
	if girl and focus == null and not hud.decorating:   # (she's quick on her feet)
		quick = GIRL_VIEW.SMOOTH
	var k := 1.0 - exp(-quick * delta)
	_cam_pos = _cam_pos.lerp(pos, k)
	_cam_look = _cam_look.lerp(look, k)
	camera.look_at_from_position(_cam_pos, _cam_look)


## Zoomed in on a dino: how far to shift the camera so the dino sits in the
## middle of the open space beside (or above) its card, wherever the card is
## on this screen.
func _focus_shift() -> Vector3:
	var sz := Screen.size()
	var off := hud.open_space().get_center() - sz * 0.5   # where the dino should sit, from the screen's middle
	var per_px := 2.0 * _focus_dist() * tan(deg_to_rad(camera.fov) * 0.5) / maxf(sz.y, 1.0)
	return (-_cam_right() * off.x + camera.global_transform.basis.y * off.y) * per_px


## Zoomed in: how far back the camera stands so the open space shows at
## least FOCUS_VIEW m of garden top to bottom and FOCUS_VIEW_W m across,
## however much room the card leaves.
func _focus_dist() -> float:
	var sz := Screen.size()
	var open := hud.open_space()
	var t := 2.0 * tan(deg_to_rad(camera.fov) * 0.5)   # screen heights of garden per m away
	var tall := clampf(open.size.y / maxf(sz.y, 1.0), 0.15, 1.0)
	var wide := clampf(open.size.x / maxf(sz.y, 1.0), 0.15, 4.0)
	var more := focus.taller() if focus and is_instance_valid(focus) else 0.0
	return maxf((Tune.CAMERA.FOCUS_VIEW + more * 1.4) / (tall * t), Tune.CAMERA.FOCUS_VIEW_W / (wide * t)) * lerpf(1.0, Tune.CAMERA.FLYING_BACK, _soar)


func _clamp_target() -> void:
	var b: Rect2 = Tune.CAMERA.BOUNDS
	_target.x = clampf(_target.x, b.position.x, b.end.x)
	_target.z = clampf(_target.z, b.position.y, b.end.y)


## Keys and the on-screen camera buttons: turn, tilt, zoom, move.
func _steer(delta: float) -> void:
	if minigame:
		return   # (the keys steer the dino)
	var c := Tune.CAMERA
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var key := func(k: Key) -> bool: return not typing and Input.is_physical_key_pressed(k)
	var turn := 0.0
	# Holding or placing a decoration: Q / E turn it instead of the camera
	# (never while you're with a dino). The ⟲ ⟳ buttons turn whatever's picked.
	var held := turning_item()
	var spin := float(item_turn)
	if held:
		spin += float(key.call(KEY_E)) - float(key.call(KEY_Q))
	elif key.call(KEY_Q):
		turn -= 1.0
	elif key.call(KEY_E):
		turn += 1.0
	if cam_keys.get("left"):
		turn -= 1.0
	if cam_keys.get("right"):
		turn += 1.0
	if spin != 0.0 and held_item():
		turn_item(held_item(), -spin * deg_to_rad(Tune.DECOR_TURN.SPEED) * delta)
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
	if move != Vector2.ZERO and (girl == null or hud.decorating):   # (they're hers to walk with)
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


## The land's own props, each a group of meshes round one spot of the
## layout's "props" (so a palm's trunk, fronds and bands fade together).
func _gather_props(land: Node3D) -> void:
	_props.clear()
	var spots: Array = GardenMap.L.get("props", [])
	var groups := {}
	for mi in Look.meshes(land):
		var n := String(mi.get_parent().name if mi.name == "InkLine" else mi.name)   # (its ink line fades with it)
		if not (n.begins_with("Prop_") or (n.begins_with("Neon") and not n.begins_with("NeonPlain")) or n.begins_with("Glass") or n == "PortalDisc"):
			continue
		var box := mi.global_transform * mi.get_aabb()
		var c := box.get_center()
		var key := -1
		var best := 3.0
		for i in spots.size():
			var d := Vector2(c.x - float(spots[i][1]), c.z - float(spots[i][2])).length()
			if d < best:
				best = d
				key = i
		if key < 0:
			key = 1000 + _props.size() + groups.size()   # (on its own)
		if not groups.has(key):
			groups[key] = {"meshes": [], "box": box, "f": 0.0}
		groups[key].meshes.append(mi)
		groups[key].box = groups[key].box.merge(box)
	_props = groups.values()


## Where a box shows on screen.
func _screen_rect(box: AABB) -> Rect2:
	var r := Rect2(camera.unproject_position(box.position), Vector2.ZERO)
	for i in range(1, 8):
		r = r.expand(camera.unproject_position(box.get_endpoint(i)))
	return r


## Fades a group of meshes (with their ink lines) by `f` (0 solid, 1 gone).
func _fade_meshes(meshes: Array, f: float) -> void:
	for mi in meshes:
		if is_instance_valid(mi) and mi.material_override is ShaderMaterial:
			Look.param(mi, "fade", f, true)
			for c in mi.get_children():
				if c is MeshInstance3D and c.material_override is ShaderMaterial:   # (a smoothed ink line)
					Look.param(c, "fade", f)


## Fence pieces show rails toward their neighbors (each frame, so one
## being moved joins and lets go live).
func _join_fences() -> void:
	var cells := {}
	for dc in decor:
		if dc.is_fence():
			cells[dc.cell()] = true
	if cells.is_empty():
		return
	for dc in decor:
		if dc.is_fence():
			dc.join(cells)


## Zoomed in: other dinos, trees, bushes, decorations and the land's own
## props standing in front of the chosen one fade away.
func _fade_around_focus(delta: float) -> void:
	# (the dino zoomed in on, or the one playing a minigame)
	var fd: Dino = focus if focus else (minigame.dino if minigame and is_instance_valid(minigame.dino) else null)
	var cam := camera.global_position
	var fd_rect := Rect2()
	var who: Node3D = fd if fd else girl
	if who:
		var fp := who.global_position
		fd_rect = _screen_rect(AABB(fp - Vector3(0.6, 0.0, 0.6), Vector3(1.2, 1.5, 1.2)))
	var things: Array = []
	for it: Node3D in items() + (practice.parts if practice else []) + ([girl.sign_post] if girl and girl.sign_post else []):
		if it is Decor and (it.info.get("tiny", false) or it.toy() == "ball"):
			continue   # (little ground things never hide a dino, and the ball is half the fun)
		var f0 := float(it.get_meta("fade", 0.0))
		if who == null and f0 == 0.0:
			continue
		if not it.has_meta("box"):   # (its box round its own middle, measured once)
			var b := Look.box_of(it)
			it.set_meta("box", AABB(b.position - it.global_position, b.size))
		var lb: AABB = it.get_meta("box")
		things.append({"node": it, "box": AABB(lb.position + it.global_position, lb.size), "f": f0})
	things.append_array(_props)
	for t in things:
		var goal := 0.0
		if who:
			var box: AABB = t.box
			var base := Vector3(box.get_center().x, 0.0, box.get_center().z)
			if fd and t.get("node") != null and t.node == fd._toy:
				pass   # (what it's bouncing or running on stays solid)
			elif fd and t.get("node") is Plant and care.helper(t.node) == fd:
				pass   # (so does the plant it's looking after)
			elif girl and who == girl and girl.busy_with(t.get("node")):
				pass   # (and the tree she's picking from)
			elif cam.distance_to(base) < cam.distance_to(who.global_position) and _screen_rect(box).intersects(fd_rect):
				goal = 1.0 if practice and t.get("node") in practice.parts else Tune.FADE_IN_FRONT   # (the course stands right by the camera: all gone)
		var f := move_toward(float(t.f), goal, delta * 3.0)
		if is_equal_approx(f, float(t.f)) and f == goal:
			continue
		t.f = f
		if t.has("node"):
			t.node.set_meta("fade", f)
			_fade_meshes(Look.meshes(t.node), f)
		else:
			_fade_meshes(t.meshes, f)
	for d in dinos:
		var goal := 0.0
		if fd and d != fd and not (d.action == fd.action and d.action in ["party", "tend"]) and not fd.sees(d):   # (guests, fellow singers and a friend it wished to see stay in the picture)
			var nearer := cam.distance_to(d.global_position) < cam.distance_to(fd.global_position)
			var a := camera.unproject_position(d.global_position + Vector3(0, 0.6, 0))
			var b := camera.unproject_position(fd.global_position + Vector3(0, 0.6, 0))
			if nearer and a.distance_to(b) < 420.0:
				goal = 0.88
		if girl and fd == null and not girl.with(d) and cam.distance_to(d.global_position) < cam.distance_to(girl.position) - 0.6 \
				and _screen_rect(AABB(d.global_position - Vector3(0.5, 0, 0.5), Vector3(1, 1.3, 1))).intersects(fd_rect):
			goal = 0.88   # (in front of her, and nothing to do with her)
		if _shot.has("fade") and d == dinos[0]:   # testing: --fade=0.5 holds dino 0 part faded
			goal = float(_shot.fade)
		d.set_fade(move_toward(d._fade, goal, delta * 3.0))


## Mouse resting near a side of the window pans that way (after a moment).
func _edge_pan(delta: float) -> float:
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	var m := vp.get_mouse_position()
	var edge: float = Tune.CAMERA.EDGE * size.x
	var dir := 0.0
	if m.y > size.y * 0.12 and m.y < size.y * 0.8 and DisplayServer.window_is_focused() and not Screen.touch:
		if m.x >= 0 and m.x < edge:
			dir = -1.0
		elif m.x > size.x - edge and m.x <= size.x:
			dir = 1.0
	if dir == 0.0 or not _touch.is_empty() or not _placing.is_empty():
		_edge_wait = 0.0
		return 0.0
	_edge_wait += delta
	return dir * Tune.CAMERA.EDGE_SPEED * delta if _edge_wait > 0.4 else 0.0


## Where you are, as far as the dinos can tell: the camera, or your girl while she's out.
func camera_position() -> Vector3:
	return girl.position + Vector3(0, 1.5, 0) if girl else camera.global_position


# ---- A player character (player/girl.gd) ----
# Optional: off until you switch her on in Settings, Extras.

const GIRL := "res://player/girl.gd"
const GIRL_VIEW := {"DIST": 8.0, "PITCH": 17.0, "UP": 1.05, "SMOOTH": 10.0}   # how the camera follows her
static var girl_out := false   # (she comes along to the next garden; not saved)
var girl: Node3D = null


static func girl_ready() -> bool:
	return ResourceLoader.exists(GIRL)


func play_as_girl(on: bool) -> void:
	girl_out = on and girl_ready()
	if girl_out and girl == null:
		if focus:
			zoom_out()
		girl = load(GIRL).new()
		add_child(girl)
		girl.setup(self)
		_dist = GIRL_VIEW.DIST
		_pitch = deg_to_rad(GIRL_VIEW.PITCH)
	elif not girl_out and girl:
		girl.leave()
		girl = null
		_solid_dirty = true
		home_view()


# ---- Choosing and zooming ----

func choose(d: Dino) -> void:
	if chosen and is_instance_valid(chosen):
		chosen.selected = false
	chosen = d
	if d:
		d.selected = true


## Zooms in on a dino, with its card out (or just the camera: `with_card`
## false, for feeding it from the wheel).
func focus_dino(d: Dino, with_card := true) -> void:
	choose(d)
	focus = d
	if with_card:
		hud.show_card(d)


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

## Dinos don't walk into each other: where two bodies overlap (each is two
## circles, chest and rump: Dino.footprint), they're eased apart, the busy
## or sleeping one hardly moving (Tune.PERSONAL_SPACE).
func _keep_apart(delta: float) -> void:
	var P: Dictionary = Tune.PERSONAL_SPACE
	var k := minf(1.0, delta * P.EASE)
	for i in dinos.size():
		for j in range(i + 1, dinos.size()):
			var a: Dino = dinos[i]
			var b: Dino = dinos[j]
			if a._squeeze > 0.0 or b._squeeze > 0.0:
				continue   # (slipping past in a crowd)
			var ga := a.give()
			var gb := b.give()
			if ga + gb <= 0.0 or absf(a.position.y - b.position.y) > 1.2:
				continue   # (one's carried, flying or both can't budge)
			var push := Vector3.ZERO
			for ca in a.footprint():
				for cb in b.footprint():
					var d: Vector3 = cb[0] - ca[0]
					d.y = 0.0
					var dist := d.length()
					var over: float = ca[1] + cb[1] - P.OVERLAP_OK - dist
					if over > 0.0:
						var dir := d / dist if dist > 0.01 else Vector3(1, 0, 0).rotated(Vector3.UP, randf() * TAU)
						push += dir * over
			if push == Vector3.ZERO:
				continue
			push = push.limit_length(P.MAX_STEP) * k
			_nudge(a, -push * ga / (ga + gb))
			_nudge(b, push * gb / (ga + gb))


func _nudge(d: Dino, by: Vector3) -> void:
	if by.length_squared() < 1e-8:
		return
	if d._wade_goal > 0.0:   # swimming: drifts aside, but stays in the water
		if in_pond(d.position + by, -0.5) or not in_pond(d.position, -0.5) and in_water(d.position + by):
			d.position += by
		return
	var to := GardenMap.clamp_to_lawn(d.position + by)
	if hole:
		var far := Vector2(to.x - hole.position.x, to.z - hole.position.z).length()
		if far < _hole_edge() and far < Vector2(d.position.x - hole.position.x, d.position.z - hole.position.z).length():
			return   # (nor onto the hole)
	if in_pond(to, -0.2) and not in_pond(d.position, -0.2):
		return   # (not shoved into the water)
	if in_water(to, 0.05) and not in_water(d.position, 0.05):
		return   # (nor off the bridge)
	if blocked(to, 0.0) and not blocked(d.position, 0.0):
		return   # (nor into a tree)
	to.y = ground_height(to) if d.position.y < 0.6 + ground_height(d.position) else d.position.y
	d.position = to


func in_pond(p: Vector3, margin := 0.0) -> bool:
	return GardenMap.in_pond(p, margin)


## A patch of open water for `d` to swim or float in: clear of the others in
## there and the lily pads. near: beside this one.
func water_patch(d: Dino, near: Dino = null) -> Vector3:
	var c := GardenMap.pond_center()
	var r := GardenMap.pond_radius()
	var sea := GardenMap.has_sea()
	var along := 0.0
	if sea:
		var n := GardenMap.sea_normal()
		along = clampf((d.position - c).dot(Vector3(-n.y, 0, n.x)), -6.0, 6.0)
	var best := c
	var best_score := -INF
	for i in 60:
		var p: Vector3 = GardenMap.sea_spot(along + randf_range(-3.5, 3.5), randf_range(1.6, 3.6)) if sea \
			else c + Vector3(randf_range(-r.x, r.x), 0, randf_range(-r.y, r.y))
		if not sea and not in_pond(p, -1.0):
			continue
		var score := randf() * 0.5 - 0.08 * p.distance_to(d.position)
		for o in dinos:
			if o != d and (o._wade_goal > 0.0 or in_pond(o.position)):
				var at: Vector3 = o.patch if o.patch != Vector3.INF else o.position
				score -= 4.0 * maxf(0.0, float(Tune.POND.APART) - Vector2(at.x - p.x, at.z - p.z).length())
		for pad in GardenMap.L.get("pads", []):
			score -= 3.0 * maxf(0.0, 1.0 - Vector2(float(pad[0]) - p.x, float(pad[1]) - p.z).length())
		if near:
			score -= 1.0 * absf(near.position.distance_to(p) - float(Tune.POND.APART) - 0.2)
		if score > best_score:
			best_score = score
			best = p
	return best


## Friends of `d` floating in the water right now.
func floating_pals(d: Dino, reach := INF) -> Array:
	return dinos.filter(func(o): return o != d and o.action == "float" and o._float > 0.3 and d.data.friendship(o.data) > 0.0 and o.position.distance_to(d.position) < reach)


func in_water(p: Vector3, margin := 0.0) -> bool:
	return GardenMap.in_water(p, margin)


func clamp_to_lawn(p: Vector3) -> Vector3:
	return off_hole(GardenMap.clamp_to_lawn(p))


# ---- Keeping off the hole ----

## How near its middle a dino's middle may come: beside it / just passing.
func _hole_edge() -> float:
	return hole.radius() + float(Tune.HOLE.KEEP_OFF)


## p, or if that's on the hole, the nearest good ground beside it.
func off_hole(p: Vector3) -> Vector3:
	if not hole:
		return p
	var out := Vector3(p.x - hole.position.x, 0, p.z - hole.position.z)
	var r := _hole_edge()
	if out.length() >= r:
		return p
	var a := atan2(out.x, out.z) if out.length() > 0.01 else 0.0
	for i in 24:
		var q := _by_hole(a + (i + 1) / 2 * (TAU / 24.0) * (1 if i % 2 else -1), r + 0.02)
		if _good_ground(q):
			return Vector3(q.x, p.y, q.z)
	return p


func _by_hole(a: float, r: float) -> Vector3:
	return _around(hole.position * Vector3(1, 0, 1), a, r)


func _around(mid: Vector3, a: float, r: float) -> Vector3:
	return mid + Vector3(sin(a), 0, cos(a)) * r


func _good_ground(p: Vector3) -> bool:
	return GardenMap.on_lawn(p) and not GardenMap.in_water(p, 0.15)


## A walk that goes round the hole instead of over it: `path` from `a`, with
## the turns it takes to get past added, whichever way round is shorter (and dry).
func _round_hole(a: Vector3, path: Array[Vector3]) -> Array[Vector3]:
	if not hole:
		return path
	var mid := hole.position * Vector3(1, 0, 1)
	for i in path.size():
		if (path[i] * Vector3(1, 0, 1)).distance_to(mid) < _hole_edge():   # (nobody stands on it)
			path[i] = off_hole(path[i] * Vector3(1, 0, 1))
	return _round(a, path, mid, _hole_edge(), hole.radius() + float(Tune.HOLE.WALK_ROUND))


## The same way, but round something at `mid`: never nearer than `edge`, and
## `wide` from it where there's room.
func _round(a: Vector3, path: Array[Vector3], mid: Vector3, edge: float, wide: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var from := a * Vector3(1, 0, 1)
	for goal in path:
		var to := goal * Vector3(1, 0, 1)
		# As wide a berth as there's room for: less if it starts or ends right beside it.
		var r := clampf(minf(from.distance_to(mid), to.distance_to(mid)), edge, wide)
		if Geometry3D.get_closest_point_to_segment(mid, from, to).distance_to(mid) < r - 0.03:
			var a0 := atan2(from.x - mid.x, from.z - mid.z)
			var turn := wrapf(atan2(to.x - mid.x, to.z - mid.z) - a0, -PI, PI)
			var best: Array[Vector3] = []
			var least := INF
			for t: float in [turn, turn - TAU * (1.0 if turn >= 0.0 else -1.0)]:
				var way := _hole_arc(from, to, a0, t, r, mid)
				var cost := absf(t) * r
				var last := from
				for q: Vector3 in way + [to]:
					for i in 6:   # (all along it, not just at the turns)
						if not _good_ground(last.lerp(q, (i + 1) / 6.0)):
							cost += 6.0
					last = q
				if cost < least:
					least = cost
					best = way
			out.append_array(best)
		out.append(goal)
		from = to
	return out


## The turns of going round it by `turn` radians from a0, `r` from its middle:
## off the straight line where it would touch that circle, and back on again.
func _hole_arc(from: Vector3, to: Vector3, a0: float, turn: float, r: float, mid: Vector3) -> Array[Vector3]:
	var way := signf(turn)
	var on := acos(clampf(r / maxf(from.distance_to(mid), r), -1.0, 1.0))
	var off := acos(clampf(r / maxf(to.distance_to(mid), r), -1.0, 1.0))
	var left := absf(turn) - on - off
	var out: Array[Vector3] = []
	if left <= 0.0:   # (barely clips it: one turn does)
		out.append(_around(mid, a0 + way * on * absf(turn) / maxf(on + off, 0.01), r * 1.04))
		return out
	var n := ceili(left / 0.45)
	for i in n + 1:
		out.append(_around(mid, a0 + way * (on + left * i / n), r * 1.03))   # (a touch wider: the corners between are cut)
	return out


## Anyone who's on it all the same (it just grew under them) steps off.
func _leave_hole(delta: float) -> void:
	if not hole or hole.wide > 0.0:
		return
	for d in dinos:
		if d.give() <= 0.0 or d.altitude() > 0.1 or Vector2(d.position.x - hole.position.x, d.position.z - hole.position.z).length() >= _hole_edge() - 0.02:
			continue
		var to := off_hole(d.position)
		d.position = d.position.move_toward(Vector3(to.x, d.position.y, to.z), delta * 1.6)


func ground_height(p: Vector3) -> float:
	return GardenMap.ground_height(p)


## Something a dino can't walk through (trees, rocks...) near p?
func blocked(p: Vector3, room := 0.3) -> bool:
	for it in _solids():
		if not is_instance_valid(it):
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
## `over`: it's flying, so the hole's no bother.
func route(a: Vector3, b: Vector3, wade := false, over := false) -> Array[Vector3]:
	var path := _dry_route(a, b, wade)
	if over:
		return path
	for dc in decor:   # (nor straight through an igloo)
		if dc.toy() == "igloo" and not dc.has_meta("held"):
			path = _round(a, path, dc.position * Vector3(1, 0, 1), dc.radius() + 0.15, dc.radius() + 0.4)
	return _round_hole(a, path)


func _dry_route(a: Vector3, b: Vector3, wade: bool) -> Array[Vector3]:
	var path: Array[Vector3] = []
	var sa := GardenMap.side(a)
	var sb := GardenMap.side(b)
	if sa != sb and not wade and not GardenMap.bridges.is_empty():
		var ends: Array = GardenMap.bridge_ends(sa, a, b)
		var ea: Vector3 = ends[0]
		var eb: Vector3 = ends[1]
		# Keep to the right, so dinos crossing both ways can pass.
		var lane := (eb - ea).normalized().cross(Vector3.UP) * Tune.PERSONAL_SPACE.LANE
		ea += lane
		eb += lane
		path.append_array(_route_on_side(a, ea, false))
		path.append(eb)
		path.append_array(_route_on_side(eb, b, false))
		return path
	return _route_on_side(a, b, wade)


func _route_on_side(a: Vector3, b: Vector3, wade: bool) -> Array[Vector3]:
	var path: Array[Vector3] = []
	if not wade and _crosses_stream(a, b):
		# Cutting across a bend of the river (to the strip of lawn in front
		# of it): go round by the dry spot that makes the shortest walk.
		var via := _stream_detour(a, b)
		if via != Vector3.INF:   # (and round the pond on the way, if that's between too)
			for leg: Array in [[a, via], [via, b]]:
				var round_it: Array[Vector3] = []
				if _crosses_pond(leg[0], leg[1]):
					round_it = _round_pond(leg[0], leg[1])
				if round_it.is_empty():
					path.append(leg[1])
				else:
					path.append_array(round_it)
			return path
	if wade or not _crosses_pond(a, b):
		path.append(b)
		return path
	var round := _round_pond(a, b)
	if not round.is_empty():
		return round
	var c: Vector3 = GardenMap.pond_center()   # (it starts or ends in the water: roughly round the front)
	var r: Vector2 = GardenMap.pond_radius()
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


## The shortest way from a to b round the pond's bank ([] if there's none).
func _round_pond(a: Vector3, b: Vector3) -> Array[Vector3]:
	if _bank_of != GardenMap.loaded:
		_bank_of = GardenMap.loaded
		_bank.clear()
		var c := GardenMap.pond_center()
		for i in 20:
			var dir := Vector3(cos(i * TAU / 20.0), 0, sin(i * TAU / 20.0))
			for k in range(5, 40):
				var q := c + dir * k * 0.2
				if not in_pond(q, 0.6):
					if GardenMap.on_lawn(q) and not GardenMap.in_water(q, 0.3):
						_bank.append(q)
					break
	var spots: Array[Vector3] = [a, b]
	spots.append_array(_bank)
	var far := {0: 0.0}
	var came := {}
	var done := {}
	while true:   # (Dijkstra's: always on from the nearest spot reached)
		var at := -1
		for i in far:
			if not done.has(i) and (at < 0 or far[i] < far[at]):
				at = i
		if at < 0:
			return []
		if at == 1:
			break
		done[at] = true
		for i in range(1, spots.size()):
			var to: float = far[at] + spots[at].distance_to(spots[i])
			if not done.has(i) and to < far.get(i, INF) and not _crosses_pond(spots[at], spots[i]):
				far[i] = to
				came[i] = at
	var path: Array[Vector3] = []
	var on := 1
	while on != 0:
		path.push_front(spots[on])
		on = came[on]
	return path


var _bank: Array[Vector3] = []   # dry spots round the pond, for walks round it
var _bank_of := ""


func _crosses_stream(a: Vector3, b: Vector3) -> bool:
	if GardenMap.river.size() < 2:
		return false
	for i in range(1, 20):
		if GardenMap.in_stream(a.lerp(b, i / 20.0), 0.1):
			return true
	return false


func _stream_detour(a: Vector3, b: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_len := INF
	for gx in range(-15, 16):
		for gz in range(-12, 10):
			var w := Vector3(gx, 0, gz)
			var length := a.distance_to(w) + w.distance_to(b)
			if length >= best_len or not GardenMap.on_lawn(w) or GardenMap.in_water(w, 0.6):
				continue
			if not _crosses_stream(a, w) and not _crosses_stream(w, b):
				best = w
				best_len = length
	return best


func _crosses_pond(a: Vector3, b: Vector3) -> bool:
	if GardenMap.has_sea():
		return false   # (the beach's sand is one open shape: a straight walk never crosses the sea)
	for i in 21:
		var p := a.lerp(b, i / 20.0)
		if in_pond(p, 0.35) or GardenMap.in_creek(p, 0.2):
			return true
	return false


# ---- Decor: placing, moving, putting away ----

## Can `it` (radius r) stand at p? On the lawn, out of the water, off the
## bridge, not on top of something else.
func spot_ok(p: Vector3, r: float, except: Node3D = null) -> bool:
	return spot_problem(p, r, except) == ""


## Why `it` (radius r) can't stand at p ("" if it can): said to the player
## when they try. How close things may stand is Tune.PLACING.
func spot_problem(p: Vector3, r: float, except: Node3D = null) -> String:
	var P := Tune.PLACING
	if GardenMap.on_bridge(p, 0.6):
		return "That's the bridge! Try somewhere on the grass. 🌱"
	if GardenMap.in_water(p, r * P.WATER_SHARE + P.WATER_GAP):
		return "Too close to the water there. Try a little further onto the grass. 🌱"
	if not GardenMap.on_ground(p, P.EDGE):
		return "That's off the grass. Try somewhere on the lawn. 🌱"
	if practice and practice.covers(p, r * 0.5):
		return "That's the race track! Try beside it. 🌱"
	if hole and Vector2(p.x - hole.position.x, p.z - hole.position.z).length() < r + hole.radius():
		return "There's a hole there. Try a little further away. 🌱"
	if except is Plant and GardenMap.lawn_distance(p) > P.PLANT_REACH:
		return "The dinos couldn't reach its fruit there. Try a little closer to the middle. 🌱"
	if except is Plant:
		r = except.space()   # (a seed too: it won't stay small)
	var fence: bool = except is Decor and except.is_fence()
	for it in items():
		if it == except or (it is Decor and it.info.get("tiny", false)):   # (things may go over little flowers, grass and stones)
			continue
		if fence and it is Decor and it.is_fence():   # fence pieces go side by side, one per grid cell
			if Vector2(p.x - it.position.x, p.z - it.position.z).length() < Tune.FENCE.CELL * 0.5:
				return "There's already a piece of fence there. 🌱"
			continue
		if Vector2(p.x - it.position.x, p.z - it.position.z).length() < (r + (it.space() if it is Plant else it.radius())) * P.OVERLAP:
			var what: String = _called(it.entry) if "entry" in it else "something"
			return "That's too close to the %s. Try a little further away. 🌱" % what
	return ""


# ---- Placing and moving things ----

## The decoration (or tree) being placed or held right now, if any.
func held_item() -> Node3D:
	if not _placing.is_empty():
		return _placing.node
	if _touch.get("mode", "") == "move_item":
		return _touch.node
	if picked_item and is_instance_valid(picked_item):
		return picked_item
	return null


## What Q / E and the mouse wheel turn: what's being placed or held, or
## what's picked, unless the camera's with a dino (then they're the camera's).
func turning_item() -> Node3D:
	var it := held_item()
	return null if it and it == picked_item and focus else it


## The watering can, for a plant that's growing (a tap on it, or Water in Decorate).
func water(p: Plant) -> void:
	p.water()
	Game.say("Watered the %s! It grows twice as fast until its next stage: all grown up in about %d min. 🌱" % [_called(p.entry), p.minutes_left()])


## Whether tapping a tree or toy should also pick it, to move or put away:
## only while decorating, or with no dino to send to it. (Any time, holding
## a thing moves it and leaves it picked.)
func _tap_picks() -> bool:
	return hud.decorating or chosen == null


## Picks a tree, bush or decoration (tapped, or just moved): it lifts a
## little and its buttons come up beside it (Turn, Move, Another, Put away:
## scripts/decorate.gd). Tapping the grass lets go.
func pick_item(node: Node3D) -> void:
	if picked_item == node:
		return
	unpick_item()
	picked_item = node
	_set_glow(node, true)
	hud.show_picked(true)


func unpick_item() -> void:
	var was := picked_item
	picked_item = null
	if was and is_instance_valid(was):
		_set_glow(was, false)
		Game.save_game()   # (its turn)
	item_turn = 0
	hud.show_picked(false)


## Put away, for what's picked.
func put_away_picked() -> void:
	if picked_item and is_instance_valid(picked_item):
		var node := picked_item
		picked_item = null
		hud.show_picked(false)
		put_away(node)


## Move, for what's picked: it's in hand until you tap its new spot.
func move_picked() -> void:
	if not picked_item or not is_instance_valid(picked_item):
		return
	var node := picked_item
	unpick_item()
	if focus:
		zoom_out()
	_get_off(node)
	node.set_lifted(true)
	_placing = {"node": node, "entry": node.entry, "moving": true, "from": node.position, "from_rot": _turn_of(node)}
	hud.done_placing()
	if not Screen.touch:
		_place_follow(get_viewport().get_mouse_position())


## Turns a decoration (or tree) on the spot; its turn is saved ("rot").
## (A fence piece doesn't turn: "rot" says which way it runs on its own.)
func turn_item(node: Node3D, by: float) -> void:
	_remember_turn(node)
	if node is Decor and node.is_fence():
		node.entry["rot"] = snappedf(wrapf(float(node.entry.get("rot", 0.0)) + by, -PI, PI), 0.001)
		return
	node.rotation.y = wrapf(node.rotation.y + by, -PI, PI)
	node.entry["rot"] = snappedf(node.rotation.y, 0.001)
	_own(node)


func _turn_of(node: Node3D) -> float:
	return float(node.entry.get("rot", 0.0)) if node is Decor and node.is_fence() else node.rotation.y


## Your put-away things of this kind (Plant.kind_of), oldest first (one in hand
## counts: it's yours to place until it's down).
func stored(kind: String) -> Array:
	return Game.storage.filter(func(e): return Tune.DECOR.has(e.id) and Plant.kind_of(e) == kind)


func _called(e: Dictionary) -> String:
	return Plant.called(Plant.kind_of(e)).to_lower()


## Takes one from an array: this very one, not one that only looks like it.
static func _take_from(list: Array, e: Dictionary) -> void:
	for i in list.size():
		if is_same(list[i], e):
			list.remove_at(i)
			return


## Decorate: one of these in hand, from your things or (none left) a new one,
## which is only paid for when it's put down. `rot`: turned like the last one;
## `at`: where it shows until you point somewhere. False: can't have one. (None
## of this grown tree left: one of its seeds.)
func take_in_hand(kind: String, rot := INF, at := Vector3.INF) -> bool:
	if not hud.decorating:
		hud.toggle_tray("decorate")
	var id := Plant.id_of(kind)
	var mine := stored(kind)
	if mine.is_empty():
		kind = Plant.for_sale(id)
		mine = stored(kind)
	if mine.is_empty() and (Tune.DECOR[id].get("scenery", false) or Tune.DECOR[id].get("prize", false) or not hud._can_pay(Plant.price_of(kind))):
		return false
	var e: Dictionary = mine[0] if not mine.is_empty() else Plant.fresh(kind)
	if rot != INF:
		e["rot"] = rot
	start_placing(e, mine.is_empty(), at)
	return true


## The thing follows the pointer until you tap where it goes (Escape or
## right-click: never mind). `buy`: it's paid for when it goes down.
func start_placing(entry: Dictionary, buy := false, at := Vector3.INF) -> void:
	cancel_placing()
	unpick_item()
	if focus:
		zoom_out()
	entry.x = _target.x
	entry.z = _target.z + 2.0
	var node := _add_item(entry)
	node.set_lifted(true)
	_placing = {"node": node, "entry": entry, "buy": buy}
	hud.done_placing()
	if at != Vector3.INF:
		_show_at(at)
		return
	if entry.id == "fence":
		Game.say("%s where the fence should go: it snaps to a grid and joins the pieces next to it." % ("Tap" if Screen.touch else "Click"))
	else:
		Game.say("%s where the %s should go." % ["Tap" if Screen.touch else "Click", _called(entry)])
	_place_follow(hud.open_space().get_center() if Screen.touch else get_viewport().get_mouse_position())


## Nothing in hand any more: back where it was, or back in your things.
func cancel_placing() -> void:
	if _placing.is_empty():
		return
	var was := _placing
	var node: Node3D = was.node
	_placing = {}
	if was.get("moving", false):
		node.move_to(was.from)
		turn_to(node, was.from_rot)
		_set_down(node)
		pick_item(node)
	else:
		_lift_out(node)
	hud.done_placing()


func turn_to(node: Node3D, rot: float) -> void:
	node.entry["rot"] = rot
	if not (node is Decor and node.is_fence()):
		node.rotation.y = rot


func _set_down(node: Node3D) -> void:
	node.set_lifted(false)
	FruitLook.set_tint(node, Color.WHITE)


func _place_follow(screen: Vector2) -> void:
	_show_at(ground_point(screen))


func _show_at(p: Vector3) -> void:
	var node: Node3D = _placing.node
	node.move_to(p)
	FruitLook.set_tint(node, Color.WHITE if spot_ok(node.position, node.radius(), node) else Color(1.0, 0.55, 0.55))


func _place_here(screen: Vector2) -> void:
	var node: Node3D = _placing.node
	if hud.deco.covers(screen):
		return   # (let go over the bar: still in hand)
	_place_follow(screen)
	var why := spot_problem(node.position, node.radius(), node)
	if why != "":
		Sfx.play("no")
		Game.say(why)
		return
	var was := _placing
	var e: Dictionary = node.entry
	var id: String = e.id
	if was.get("moving", false):
		_placing = {}
		_set_down(node)
		_own(node)
		_remember({"do": "move", "entry": e, "from": was.from, "rot": was.from_rot})
		Sfx.play("pop")
		pick_item(node)
		hud.done_placing()
		return
	var kind := Plant.kind_of(e)
	var price := Plant.price_of(kind) if was.get("buy", false) else 0
	if price > 0 and not hud._can_pay(price):
		return
	_placing = {}
	_set_down(node)
	_take_from(Game.storage, e)
	Game.decor.append(e)
	_remember({"do": "place", "entry": e, "paid": price})
	if price > 0:
		Game.add_coins(-price)
	Sfx.play("pop")
	nature.placed(node)
	if node is Plant:
		node.dig_in()
	for d in dinos:
		Wishes.did(d.data, "decor")
	# Another of the same goes in hand, if there is one or you can buy it.
	var step := node.position - (was.last as Vector3) if was.has("last") else Vector3.ZERO
	var put := "Planted" if node is Plant else "Placed"
	if hud.decorating and (not stored(kind).is_empty() or (Plant.price_of(kind) > 0 and Game.coins >= Plant.price_of(kind))):
		var at := _beside(node, step) if Screen.touch else node.position
		take_in_hand(kind, float(e.get("rot", 0.0)), at)
		_placing["last"] = node.position
		FruitLook.set_tint(_placing.node, Color.WHITE)   # (not "no room": you haven't pointed anywhere yet)
		if not was.has("last"):
			Game.say("%s the %s! %s another, or press Done." % [put, _called(e), "Plant" if node is Plant else "Place"])
		return
	match Tune.DECOR[id].get("toy", ""):
		"ball":
			Game.say("Placed the ball! Tap it to kick it, or hold it and fling it: the dinos will chase it. 🏐")
		"bounce", "run", "castle", "snowman", "igloo", "sled", "lounge", "statue":
			Game.say("Placed the %s! Tap it to send your dino over (they'll use it on their own too). 🎉" % Tune.DECOR[id].label.to_lower())
		_:
			Game.say("%s the %s! %s" % [put, _called(e), "It'll be all grown up in about %d min. 🌱" % node.minutes_left() if node is Plant and not node.grown() else "That was the last one. 🏡"])
	hud.done_placing()


## Where the next one waits on a touch screen (there's no pointer to follow):
## a step further the way you're going, or beside the last one where there's room.
func _beside(node: Node3D, step: Vector3) -> Vector3:
	var far: float = Tune.FENCE.CELL if node is Decor and node.is_fence() else (node.space() if node is Plant else node.radius()) * 2.0 * float(Tune.PLACING.OVERLAP) + 0.4
	var ways := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	if step.length() > 0.1:
		ways.push_front(step.normalized())
	var view := hud.open_space().grow(-20.0)
	for w: Vector3 in ways:
		var p := node.position + w * far
		if spot_ok(p, node.radius(), node) and view.has_point(camera.unproject_position(p)):
			return p
	return node.position


## Whatever dino is on it gets off (or wakes up).
func _get_off(node: Node3D) -> void:
	if node is Decor and node.user and is_instance_valid(node.user):
		if node.user.is_asleep():
			node.user.wake(true)
		else:   # (off it, whatever it was doing there)
			node.user.cancel()


## Takes a thing out of the garden: only its entry is left.
func _lift_out(node: Node3D) -> void:
	_solid_dirty = true
	_get_off(node)
	if node is Plant:
		node.save_state()
		plants.erase(node)
	else:
		decor.erase(node)
	node.entry.erase("x")
	node.entry.erase("z")
	node.queue_free()


## Takes an item out of the garden and keeps it in "My things". (`from`:
## where it stood, if it was dragged off.)
func put_away(node: Node3D, from := Vector3.INF) -> void:
	_own(node)
	_remember({"do": "away", "entry": node.entry, "from": node.position if from == Vector3.INF else from})
	_take_from(Game.decor, node.entry)
	_lift_out(node)
	Game.storage.append(node.entry)
	hud.show_put_away(false)
	Sfx.play("pop")
	Game.say("Put the %s away. It's in Decorate, under My things." % _called(node.entry))
	hud.done_placing()


# ---- Undo (while Decorate is open) ----

const UNDO_MAX := 50
var _undo: Array[Dictionary] = []   # what you did, latest last: {"do", "entry"} and how it was before


func _remember(what: Dictionary) -> void:
	if not hud.decorating:
		return
	_undo.append(what)
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()


## Turning goes on for a while: it's one thing to undo until there's a pause.
func _remember_turn(node: Node3D) -> void:
	if _placing.get("node") == node or node.has_meta("held"):
		return
	var now := Time.get_ticks_msec()
	if not _undo.is_empty() and _undo[-1].do == "turn" and is_same(_undo[-1].entry, node.entry) and now - int(_undo[-1].at) < 900:
		_undo[-1].at = now
		return
	_remember({"do": "turn", "entry": node.entry, "rot": _turn_of(node), "at": now})


func forget_undo() -> void:
	_undo.clear()


func can_undo() -> bool:
	return not _undo.is_empty() or _placing.get("moving", false)


## Takes back the last thing placed, moved, turned or put away.
func undo() -> void:
	if _placing.get("moving", false):   # (still in hand: just put it back)
		cancel_placing()
		Sfx.play("pop")
		return
	if _undo.is_empty() or _touch.get("mode", "") == "move_item":
		return
	var hand := _placing
	var hand_at: Vector3 = hand.node.position if not hand.is_empty() else Vector3.INF
	cancel_placing()
	unpick_item()
	var was: Dictionary = _undo.pop_back()
	var e: Dictionary = was.entry
	var what := _called(e)
	var node: Node3D = null
	for it in items():
		if is_same(it.entry, e):
			node = it
	match was.do:
		"place" when node:
			_take_from(Game.decor, e)
			_lift_out(node)
			if int(was.paid) > 0:
				Game.add_coins(int(was.paid))
				Game.say("Took the %s back. You have your %d coins again." % [what, was.paid])
			else:
				Game.storage.append(e)
				Game.say("The %s is back in My things." % what)
		"move" when node:
			_get_off(node)
			node.move_to(was.from)
			turn_to(node, was.rot)
			Game.say("The %s is back where it was." % what)
		"turn" when node:
			turn_to(node, was.rot)
			Game.say("Turned the %s back." % what)
		"away":
			_take_from(Game.storage, e)
			e["x"] = snappedf(was.from.x, 0.01)
			e["z"] = snappedf(was.from.z, 0.01)
			Game.decor.append(e)
			_add_item(e)
			Game.say("The %s is back in the garden." % what)
	Sfx.play("pop")
	if not hand.is_empty():   # (and what you were placing is still in hand)
		take_in_hand(Plant.kind_of(hand.entry), float(hand.entry.get("rot", 0.0)), hand_at)
		if hand.has("last"):
			_placing["last"] = hand.last
	hud.done_placing()


## A toy near `d` it could play with on its own (a ball, a free trampoline
## or treadmill), or null.
func toy_for(d: Dino) -> Decor:
	var near: Array = []
	for dc in decor:
		if dc.toy() == "" or dc.has_meta("held") or dc == picked_item and dc.toy() != "ball":
			continue
		if dc.user and is_instance_valid(dc.user) and dc.user != d:
			continue
		if dc.position.distance_to(d.position) < Tune.TOYS.NEAR and GardenMap.side(dc.position) == GardenMap.side(d.position):
			near.append(dc)
	return near.pick_random() if not near.is_empty() else null


## The ball was kicked or thrown: a free dino nearby may chase it.
func ball_noticed(ball: Decor) -> void:
	nature.startle(ball.position, 4.0)
	play.thrown(ball)


## A spot on the grass in front of you (toward the bottom of the screen), for
## bringing you things. INF: nowhere good.
func near_you(from: Vector3) -> Vector3:
	if girl:
		return girl.front(from)
	var view := hud.open_space()
	for k in [0.8, 0.66, 0.52]:
		for side in [0.68, 0.5, 0.36] if view.size.x < view.size.y else [0.5, 0.36, 0.64]:   # (on phones, clear of the exp note)
			var p := off_hole(clamp_to_lawn(ground_point(view.position + view.size * Vector2(side, k))))
			p.y = 0.0
			if not in_water(p, 0.4) and not blocked(p, 0.3) and GardenMap.side(p) == GardenMap.side(from) and p.distance_to(from) < 22.0:
				return p
	return Vector3.INF


## Dinos on treadmills next to `d`'s (working out together).
func workout_mates(d: Dino) -> Array:
	var out := []
	if d._toy == null or not is_instance_valid(d._toy):
		return out
	for o in dinos:
		if o != d and o.action == "treadmill" and o._toy and is_instance_valid(o._toy) \
				and o._toy.position.distance_to(d._toy.position) < Tune.TOYS.GROUP.NEAR:
			out.append(o)
	return out


## Starting a run, `d` calls someone over to the next treadmill: a pal to
## work out with, or someone it doesn't get along with to race.
func invite_workout(d: Dino, tm: Decor) -> void:
	var G: Dictionary = Tune.TOYS.GROUP
	var free_tm: Decor = null
	for dc in decor:
		if dc != tm and dc.toy() == "run" and (dc.user == null or not is_instance_valid(dc.user)) \
				and dc.position.distance_to(tm.position) < G.NEAR and not dc.has_meta("held"):
			free_tm = dc
			break
	if free_tm == null:
		return
	var best: Dino = null
	for o in dinos:
		if o == d or not o.is_free() or o.is_asleep() or o.data.baby or o._sulk > 0.0 or o.data.rest < 40.0:
			continue
		if o.position.distance_to(d.position) > G.INVITE_REACH:
			continue
		if best == null or absf(d.data.friendship(o.data)) + d.data.rivalry(o.data) > absf(d.data.friendship(best.data)) + d.data.rivalry(best.data):
			best = o   # (someone it feels strongly about, either way)
	if best == null:
		return
	if d.data.friendship(best.data) < 0.0 or d.data.rivalry(best.data) >= G.RIVAL_AT:
		Game.say("%s challenges %s to a race on the treadmills! 😤" % [d.data.name, best.data.name])
		float_text(d, "😤", Color("#ff7a45"))
	else:
		Game.say("%s calls %s over to work out together! 💪" % [d.data.name, best.data.name])
		float_text(d, "💪", Color("#ffd166"))
	best.run_treadmill(free_tm, false)


## Others dancing within `reach` of `d`.
func dancers_near(d: Dino, reach: float) -> Array:
	return dinos.filter(func(o): return o != d and o.action == "dance" and o.position.distance_to(d.position) < reach)


## Starting to dance, `d` waves a Pal over to join in.
func invite_dance(d: Dino, box: Decor) -> void:
	var D: Dictionary = Tune.DANCE
	var pals := dinos.filter(func(o): return o != d and o.action in ["idle", "walk"] and not o.is_asleep() and o._sulk <= 0.0 \
		and o.data.rest > 25.0 and d.data.friendship(o.data) >= D.INVITE_AT and o.position.distance_to(d.position) < D.INVITE_REACH)
	if pals.is_empty():
		return
	var o: Dino = pals.pick_random()
	Game.say("%s waves %s over to dance! 💃🕺" % [d.data.name, o.data.name])
	float_text(d, "♪", Color("#ff7ad9"))
	o.dance(box, true)


## `d` tripped dancing: whoever's near reacts (at most two). Friends cheer,
## playful ones giggle (and a good sport laughs along; a shy one blushes),
## and one that doesn't like it much snickers.
func react_to_trip(d: Dino) -> void:
	var D: Dictionary = Tune.DANCE
	var M: Dictionary = Tune.MEAN
	var near := dinos.filter(func(o): return o != d and not o.is_asleep() and o.action in ["idle", "walk", "dance"] \
		and o.position.distance_to(d.position) < D.REACT_NEAR)
	near.shuffle()
	var lines := []
	for o in near.slice(0, 2):
		var f := d.data.friendship(o.data)
		var o_playful: float = o.data.traits.get("playful", 0.4)
		var said := ""
		o._face_toward(d.position)
		if f < M.TEASE_BELOW or (o.data.traits.get("bossy", 0.0) > 0.6 and f < 10.0):
			float_text(o, "😏", Color.WHITE)
			d.data.befriend(o.data, M.TEASE)
			d.sulk(4.0)
			said = "%s snickered. 💢" % o.data.name
		elif f >= 30.0 or o.data.lean("social") > 0.5:
			o.hop(2.0)
			o._happy = 1.0
			float_text(o, "👏", Color("#ffd166"))
			d.data.befriend(o.data, 1.5)
			said = "%s cheers %s on. 👏" % [o.data.name, d.data.name]
		elif o_playful > 0.45:
			o._happy = 1.5
			float_text(o, "😆", Color.WHITE)
			if d.data.traits.get("playful", 0.4) > 0.45 or f >= 12.0:
				d._happy = 1.5
				d.data.befriend(o.data, 1.5)
				said = "%s giggled, and %s laughed along. 😆" % [o.data.name, d.data.name]
			elif d.data.lean("shy") > 0.5:
				d.data.change("affection", -2.0)
				d.sulk(3.0)
				get_tree().create_timer(0.6).timeout.connect(func(): if is_instance_valid(d): float_text(d, "😳", Color.WHITE))
				said = "%s giggled; %s went pink. 😳" % [o.data.name, d.data.name]
			else:
				said = "%s giggled. 😆" % o.data.name
		else:
			float_text(o, "😮", Color.WHITE)
		if said != "":
			lines.append(said)
	Game.say("%s tripped over its own feet! 😣 %s" % [d.data.name, " ".join(lines)])


## A dino making a racket near `d` (dancing, bouncing, running, playing tag)
## that it isn't close with.
func noisy_near(d: Dino, reach: float) -> Dino:
	for o in dinos:
		if o != d and o.action in ["dance", "bounce", "treadmill", "play_tag"] and o.position.distance_to(d.position) < reach \
				and d.data.friendship(o.data) < 55.0:
			return o
	return null


## Someone a bossy dino really doesn't get along with, awake and in reach
## (never a baby).
func bully_target(d: Dino) -> Dino:
	var M: Dictionary = Tune.MEAN
	var best: Dino = null
	for o in dinos:
		if o == d or not o.is_free() or o.is_asleep() or o.data.baby or o.action == "dance":
			continue
		if d.data.friendship(o.data) <= M.BULLY_AT and o.position.distance_to(d.position) < M.BULLY_REACH:
			if best == null or d.data.friendship(o.data) < d.data.friendship(best.data):
				best = o
	return best


## Who steps in for `target`: its Friends or a brave dino nearby (never the
## bully's own Good friend), the likeliest first.
func defender_for(target: Dino, bully_dino: Dino) -> Dino:
	var M: Dictionary = Tune.MEAN
	var best: Dino = null
	var best_w := 0.0
	for o in dinos:
		if o == target or o == bully_dino or o.is_asleep() or not o.is_free() or o._sulk > 0.0:
			continue
		if o.position.distance_to(target.position) > M.DEFEND_REACH or o.data.friendship(bully_dino.data) >= 55.0:
			continue
		var brave: float = o.data.traits.get("brave", 0.4)
		var friend: bool = o.data.friendship(target.data) >= M.DEFEND_FRIENDS_AT
		if not friend and brave < M.DEFEND_BRAVE:
			continue
		var w: float = M.DEFEND_CHANCE * (0.6 + brave) * (1.3 if friend else 1.0)
		if randf() < w and w > best_w:
			best = o
			best_w = w
	return best


## A sleepy dino's nearest free cozy nest (or null).
func free_nest(d: Dino) -> Decor:
	var best: Decor = null
	for dc in decor:
		if dc.info.get("use", "") != "nap" and dc.toy() != "igloo" or (dc.user and is_instance_valid(dc.user) and dc.user != d):
			continue
		if dc.has_meta("held"):
			continue
		if dc.toy() == "igloo" and not pastimes._standable(pastimes._door(dc)):
			continue
		if best == null or dc.position.distance_to(d.position) < best.position.distance_to(d.position):
			best = dc
	return best


## The nearest free nest to a napping friend, for `d` to nap beside it (or null).
## Not an igloo: there's only room for one, out of sight. Nor one the friend is
## lying half across.
func nest_beside(friend: Dino, d: Dino) -> Decor:
	var best: Decor = null
	var near: float = Tune.TOGETHER.NEST_NEAR
	for dc in decor:
		if dc.info.get("use", "") != "nap" or dc.has_meta("held") or (dc.user and is_instance_valid(dc.user) and dc.user != d):
			continue
		var far := dc.position.distance_to(friend.position)
		if far <= near and far > 0.7 * (d.data.size() + friend.data.size()) and GardenMap.side(dc.position) == GardenMap.side(friend.position):
			best = dc
			near = far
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
		var toward := (camera.global_position - plant.position) * Vector3(1, 0, 1)
		toward = toward.normalized() if toward.length() > 0.1 else Vector3.BACK
		var land: Vector3 = plant.position + toward * randf_range(1.0, 2.0) + _cam_right() * randf_range(-1.3, 1.3)
		out.append(_ground_fruit(pair[0], pair[1], land))
	return out


## A fruit set down on the grass (a dino had nobody to give it to).
func drop_loose_fruit(id: String, from: Vector3) -> void:
	_ground_fruit(id, from, from + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))


func _ground_fruit(id: String, from: Vector3, land: Vector3) -> Node3D:
	var f := FruitLook.make(Game.base_fruit(id), id.begins_with("huge"))
	f.set_meta("fruit", id)
	f.set_meta("time", Tune.FALLEN.LIE_FOR)
	add_child(f)
	f.global_position = from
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
	var tw := f.create_tween()   # (stops if the fruit is gone mid-air)
	var start := f.position
	tw.tween_method(_fly_fruit.bind(f, start, land), 0.0, 1.0, 0.6 + randf() * 0.25)
	ground_fruit.append(f)
	return f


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
	l.font = Ui.title_font()
	l.modulate = Ui.hot(color) if color != Color.WHITE else color
	l.outline_modulate = Ui.INK
	l.outline_size = 20
	l.font_size = 56
	l.pixel_size = 0.0048
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.global_position = d.global_position + Vector3(randf_range(-0.15, 0.15), 0.35 + (d.height() if d is Dino else 1.3), 0)
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y + 0.7, 1.4)
	tw.tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


func _on_trained(d: DinoData, stat: String, leveled: int) -> void:
	var dino := dino_of(d)
	if leveled > 0 and dino:
		Sfx.play("level")
		float_text(dino, "%s Lv %d!" % [stat.capitalize(), d.levels[stat]], Ui.STAT_COLORS[stat])
	if dino:
		dino.apply_size()   # wings grow with Fly; a baby's body leans toward its training
	hud.show_exp(d, stat, leveled > 0)


## Races are run on Earth, under the old blue sky (the garden floats in space).
static var _race_sky: Sky   # (kept: its light is worked out once, not for every race)

func _race_env() -> Environment:
	var env: Environment = _garden_env.duplicate()
	env.fog_enabled = true   # the soft haze down the course
	if _race_sky:
		env.sky = _race_sky
		return env
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#6fb6ec")
	sky_mat.sky_horizon_color = Color("#dff1fb")
	sky_mat.ground_bottom_color = Color("#8fd987")
	sky_mat.ground_horizon_color = Color("#dff1fb")
	sky_mat.sun_angle_max = 0.0
	_race_sky = Sky.new()
	_race_sky.sky_material = sky_mat
	env.sky = _race_sky
	return env


# ---- Friends and breeding ----

## Dinos near each other, both awake, slowly become friends.
func _time_together(seconds: float) -> void:
	for i in dinos.size():
		for j in range(i + 1, dinos.size()):
			var a: Dino = dinos[i]
			var b: Dino = dinos[j]
			if a.is_asleep() or b.is_asleep() or a.action == "cocoon" or b.action == "cocoon":
				continue
			if a.position.distance_to(b.position) <= Tune.FRIENDS.NEAR:
				var level := a.data.befriend(b.data, Tune.FRIENDS.NEAR_PER_MIN * seconds / 60.0)
				if level != "":
					Game.say("%s and %s: %s now. 💛" % [a.data.name, b.data.name, level])


## Two dinos walking into each other bonk (now and then, not the same two
## over and over).
func _check_bonks() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for i in dinos.size():
		for j in range(i + 1, dinos.size()):
			var a: Dino = dinos[i]
			var b: Dino = dinos[j]
			if not (a._walking or b._walking):
				continue
			if not (a.action == "walk" or b.action == "walk") or not (a.is_free() and b.is_free()):
				continue
			var near: float = Tune.TOGETHER.BONK_DIST * (a.data.size() + b.data.size()) * 0.5
			if a.position.distance_to(b.position) > near:
				continue
			var key := a.data.id + "|" + b.data.id
			if now - float(_bonked.get(key, -999.0)) < Tune.TOGETHER.BONK_COOLDOWN:
				continue
			_bonked[key] = now
			if randf() < Tune.TOGETHER.BONK_CHANCE:
				a.bonk_into(b)


## A friend to play tag with: awake, free, not too tired or hungry.
func play_partner(d: Dino) -> Dino:
	var best: Dino = null
	for o in dinos:
		if o == d or o.is_asleep() or not o.is_free() or o.data.rest < 30.0 or o.data.fullness < 25.0:
			continue
		if d.data.friendship(o.data) < Tune.TOGETHER.PLAY_FRIENDS_AT:
			continue
		if best == null or d.position.distance_to(o.position) < d.position.distance_to(best.position):
			best = o
	return best


## A hungry dino and a friend who isn't: the friend brings it a fruit.
func _look_for_sharing() -> void:
	var T: Dictionary = Tune.TOGETHER
	for h in dinos:
		if h.is_asleep() or not h.is_free() or h.data.fullness >= T.SHARE_HUNGRY or h.action == "cocoon":
			continue
		for g in dinos:
			if g == h or g.is_asleep() or not g.is_free() or g.data.fullness < T.SHARE_GIVER_FULL:
				continue
			var need: float = T.SHARE_SHY_AT if g.data.lean("shy") > 0.5 else T.SHARE_FRIENDS_AT
			if g.data.friendship(h.data) < need:
				continue
			var fruit: Node3D = nearest_ground_fruit(g.position)
			if fruit and fruit.has_meta("claimed"):
				fruit = null
			var plant: Plant = null
			if fruit == null:
				for p in plants:
					if p.ripe_count() > 0 and (plant == null or g.position.distance_to(p.position) < g.position.distance_to(plant.position)):
						plant = p
			if fruit == null and plant == null:
				return   # nothing to share right now
			g.share_fruit(h, fruit, plant)
			return


## A Good friend asleep near `d`, without a snuggle partner yet.
func sleeping_good_friend(d: Dino) -> Dino:
	for o in dinos:
		if o != d and o.is_asleep() and o.action != "cocoon" and (o._nest == null or o._nest.toy() == "") and (o.snuggle_with == null or not is_instance_valid(o.snuggle_with)) \
				and d.data.friendship(o.data) >= Tune.TOGETHER.SNUGGLE_AT and d.position.distance_to(o.position) < 14.0:
			return o
	return null


## `d` just fell asleep: a sleepy-ish Good friend may come and curl up beside it.
func invite_snuggle(d: Dino) -> void:
	for o in dinos:
		if o == d or o.is_asleep() or not o.is_free():
			continue
		if d.data.friendship(o.data) >= Tune.TOGETHER.SNUGGLE_AT and o.data.rest < Tune.TOGETHER.SNUGGLE_REST:
			o.nap_beside(d)
			return


## Someone for `d` to go and say hi to: nearer ones more likely.
var _last_huddle := -999.0
var _clock := 0.0

## Friends who'd come if `d` called a huddle (none if it's too soon, or
## there aren't enough of them about).
func huddle_pals(d: Dino, forced := false) -> Array[Dino]:
	var T: Dictionary = Tune.TOGETHER
	var pals: Array[Dino] = []
	if not forced and _clock - _last_huddle < T.HUDDLE_GAP:
		return pals
	for o in dinos:
		if o == d or o.is_asleep() or not o.is_free() or o._sulk > 0.0 or o.data.rest < 25.0 or o.data.fullness < 20.0:
			continue
		if d.data.friendship(o.data) >= T.HUDDLE_FRIENDS_AT and o.position.distance_to(d.position) < T.HUDDLE_REACH \
				and GardenMap.side(o.position) == GardenMap.side(d.position):
			pals.append(o)
	pals.sort_custom(func(a, b): return a.position.distance_to(d.position) < b.position.distance_to(d.position))
	pals.resize(mini(pals.size(), int(T.HUDDLE_SIZE[1]) - 1))
	if pals.size() + 1 < int(T.HUDDLE_SIZE[0]):
		pals.clear()
	return pals


## A clear bit of lawn for a circle this big, near `at` (INF if none).
func _huddle_spot(at: Vector3, radius: float) -> Vector3:
	for i in 40:
		var c := clamp_to_lawn(at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.2 + i * 0.12))
		c.y = 0.0
		var ok := not blocked(c, radius) and not GardenMap.on_bridge(c, radius)
		for k in 8:
			var p := c + Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * k / 8.0)
			ok = ok and GardenMap.on_lawn(p) and not in_water(p, 0.2) and GardenMap.side(p) == GardenMap.side(at)
		if ok:
			return c
	return Vector3.INF


## 🤗 A huddle: friends gather in a circle, noses together, for a while.
func huddle(caller: Dino, pals: Array[Dino]) -> void:
	var T: Dictionary = Tune.TOGETHER
	var group: Array[Dino] = [caller]
	group.append_array(pals)
	var middle := Vector3.ZERO
	for d in group:
		middle += d.position / group.size()
	# How big the circle is: heads side by side, just touching.
	var size := 0.0
	for d in group:
		size = maxf(size, d._model.scale.x)
	var gap := maxf(0.05, (T.HUDDLE_HEAD[0] / sin(PI / group.size()) - T.HUDDLE_HEAD[1]) * size)   # nose to the middle
	middle = _huddle_spot(middle, gap + 1.4 * size)
	if middle == Vector3.INF:
		return
	_last_huddle = _clock
	# Everyone takes the place nearest where they're coming from.
	group.sort_custom(func(a, b): return atan2(a.position.x - middle.x, a.position.z - middle.z) < atan2(b.position.x - middle.x, b.position.z - middle.z))
	var first := atan2(group[0].position.x - middle.x, group[0].position.z - middle.z)
	var jobs := {}
	var here := {}
	Game.say("%s called a huddle! 🤗" % caller.data.name)
	caller.hop(2.6)
	float_text(caller, "🤗", Color("#f06292"))
	for i in group.size():
		var d := group[i]
		var a := first + TAU * i / group.size()
		var job := d._start_job("huddle")
		jobs[d] = job
		_huddle_arrive(d, job, middle + Vector3(sin(a), 0, cos(a)) * (gap + d.nose()), middle, here)
	var still := func(d) -> bool: return is_instance_valid(d) and d._alive(jobs[d])
	# Wait for them all (whoever's called away is let go).
	for i in 60:
		await get_tree().create_timer(0.2).timeout
		if group.filter(still).all(func(d): return here.has(d)):
			break
	var together := group.filter(func(d): return still.call(d) and here.has(d))
	if together.size() >= 2:
		Sfx.play("pet", 1.2)
		color_puff(middle + Vector3(0, 1.0, 0), Color("#ff9ec4"), 10)
		var beats := int(T.HUDDLE_S)
		for b in beats:
			together = together.filter(still)
			if together.size() < 2:
				break
			for d in together:
				d._happy = 1.4   # eyes shut, tails wagging, hearts
				if b % 2 == 0:
					d._nod = 0.6   # (a nuzzle)
			if b == 2:
				Snaps.take(self, "huddle", together.duplicate(), Tune.BOOK.MOMENTS.huddle.say)
			if b % 2 == 1:
				float_text(together[(b / 2) % together.size()], ["💞", "♥", "💗"][(b / 2) % 3], Color("#f06292"))
			await get_tree().create_timer(1.0).timeout
		together = together.filter(still)
	if together.size() >= 2:
		var closer := []
		for i in together.size():
			together[i].data.change("affection", T.HUDDLE_AFFECTION)
			Game.live(together[i].data, "huddle")
			together[i].hop(3.0)
			for j in range(i + 1, together.size()):
				var level: String = together[i].data.befriend(together[j].data, T.HUDDLE_FRIENDS)
				if level != "":
					closer.append(" %s and %s: %s now." % [together[i].data.name, together[j].data.name, level])
		Sfx.play("cheer", 1.1)
		var names: Array = together.map(func(d): return d.data.name)
		Game.say("%s and %s had a nose-to-nose huddle! 💞%s" % [", ".join(names.slice(0, -1)), names[-1], closer[0] if not closer.is_empty() else ""])
	for d in group:
		if still.call(d):
			d._done(jobs[d], randf_range(0.8, 3.0))


func _huddle_arrive(d: Dino, job: int, spot: Vector3, middle: Vector3, here: Dictionary) -> void:
	if await d.join_huddle(job, spot, middle):
		here[d] = true


func hello_target(d: Dino) -> Dino:
	var best: Dino = null
	var best_score := 0.0
	for o in dinos:
		if o == d or o.is_asleep() or not o.is_free():
			continue
		var score := randf() / (1.0 + d.position.distance_to(o.position) * 0.2)
		if score > best_score:
			best_score = score
			best = o
	return best


## Two grown dinos who aren't family and could court.
func _can_pair(a: Dino, b: Dino) -> bool:
	if a == b or a.data.baby or b.data.baby or a.action == "cocoon" or b.action == "cocoon":
		return false
	return not a.data.family_of(b.data)


## A heart fruit puts a grown dino in the mood, and its best friend that
## could court it too, so they court right away if they're Friends.
## Each way it can't happen gets a hint about what's needed.
func heart_fruit_eaten(d: Dino) -> void:
	var n := d.data.name
	if d.data.baby:
		Game.say("%s loved the heart fruit! 💗 (Heart fruit sparks love in grown dinos: babies are too young.)" % n)
		return
	d.data.mate = Tune.BREED.MATE_MAX
	float_text(d, "💗", Color("#f06292"))
	var best: Dino = null
	for o in dinos:
		if _can_pair(d, o) and (best == null or d.data.friendship(o.data) > d.data.friendship(best.data)):
			best = o
	if best == null:
		var grown := dinos.filter(func(o): return o != d and not o.data.baby)
		if grown.is_empty():
			Game.say("%s is feeling lovey… but there's no other grown dino in this garden. 💗 (It takes two grown dinos who are Friends.)" % n)
		else:
			Game.say("%s is feeling lovey… but everyone grown here is family. 💗 (A dino can't court its parents, babies or siblings.)" % n)
		return
	if d.data.friendship(best.data) < Tune.BREED.FRIENDS_AT:
		Game.say("%s is feeling lovey… but isn't close enough friends with anyone yet. 💗 (They need to be Friends: time together, playing and sharing help. %s and %s are %s.)" \
			% [n, n, best.data.name, DinoData.friend_level(d.data.friendship(best.data))])
		return
	if not Game.garden_has_room():
		Game.say("%s and %s are feeling lovey… but this garden has no room for an egg. 💗 (%d dinos and eggs at most: move someone to another garden.)" \
			% [n, best.data.name, 6])
		return
	best.data.mate = Tune.BREED.MATE_MAX
	_breed_tick = Tune.BREED.CHECK_S   # look right away


## Two grown, awake, free dinos with full Mate who are at least Friends
## court and lay an egg (if the garden has room).
func _look_for_couple() -> void:
	if _courting or race or not Game.garden_has_room():
		return
	for i in dinos.size():
		for j in range(i + 1, dinos.size()):
			var a: Dino = dinos[i]
			var b: Dino = dinos[j]
			if not _can_pair(a, b):
				continue
			if a.data.mate < Tune.BREED.MATE_MAX or b.data.mate < Tune.BREED.MATE_MAX:
				continue
			if a.data.friendship(b.data) < Tune.BREED.FRIENDS_AT:
				continue
			if a.is_asleep() or b.is_asleep() or a.action == "carried" or b.action == "carried":
				continue
			if not (a.is_free() and b.is_free()):
				continue
			_court(a, b)
			return


func _court(a: Dino, b: Dino) -> void:
	_courting = true
	var mid := clamp_to_lawn((a.position + b.position) * 0.5)
	if GardenMap.in_water(mid, 0.8):
		mid = GardenMap.nearest_dry(mid, 1.0)
	var side := (b.position - a.position) * Vector3(1, 0, 1)
	side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
	Game.say("%s and %s are courting… 💕" % [a.data.name, b.data.name])
	b.court(a, clamp_to_lawn(mid + side * 0.7))
	var ok: bool = await a.court(b, clamp_to_lawn(mid - side * 0.7))
	_courting = false
	if not ok or not is_instance_valid(b) or b.action != "court" and b.action != "idle":
		return
	if not Game.garden_has_room():
		Game.say("%s and %s would lay an egg, but the garden is full (6). 🏡" % [a.data.name, b.data.name])
		return
	var e := DinoData.breed_egg(a.data, b.data)
	if not Game.add_egg(e):
		return
	# Set it down between them (Game.add_egg picked a random spot).
	var egg_entry: Dictionary = Game.eggs[-1]
	egg_entry.x = mid.x
	egg_entry.z = mid.z
	_spawn_egg(egg_entry)
	a.data.mate = Tune.BREED.MATE_AFTER
	b.data.mate = Tune.BREED.MATE_AFTER
	a.data.befriend(b.data, Tune.BREED.FRIENDS_AFTER)
	Sfx.play("level")
	float_text(a, "💕🥚", Color("#f06292"))
	Game.say("%s and %s laid an egg! 🥚💕 Tap it to rock it." % [a.data.name, b.data.name])
	Game.save_game()


# ---- Eggs ----

func _spawn_egg(e: Dictionary) -> void:
	var p := Vector3(float(e.get("x", 0.0)), 0.0, float(e.get("z", 0.0)))
	if GardenMap.in_water(p, 0.5) or not GardenMap.on_lawn(p):
		p = GardenMap.nearest_dry(p, 0.8)
	p = off_hole(p)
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
		if e.has("parents"):
			continue   # a laid egg: _court sets it down between its parents
		if not eggs.any(func(x): return x.entry == e):
			var p := random_lawn_point(Vector3(0, 0, 0), 3.0)   # out front, where you will see it
			e.x = p.x
			e.z = p.z
			_spawn_egg(e)


## An egg with somebody in it who's lived before.
func _hatch_again(egg: Egg) -> void:
	var e := egg.entry
	var d := DinoData.reborn(e.reborn)
	d.affection = minf(100.0, d.affection + float(e.get("sooner", 0.0)) / 4.0)
	d.pos = Vector2(egg.position.x, egg.position.z)
	Game.eggs.erase(e)
	eggs.erase(egg)
	egg.queue_free()
	Game.dinos.append(d)
	var dino := _spawn(d)
	dino._love = 3.0
	Sfx.play("crack")
	Music.sting("well_done")
	float_text(dino, "🐣💗", Color.WHITE)
	Snaps.take(self, "reborn", [dino], Tune.BOOK.MOMENTS.reborn.say % d.name, 2.2, 1.2)
	Game.say("🐣 %s is born again! Life number %d. Welcome back, %s! 💗" % [d.name, d.lives, d.name])
	if not chosen or not is_instance_valid(chosen):
		choose(dino)
	Game.save_game()


func _hatch(egg: Egg) -> void:
	var e := egg.entry
	if e.has("reborn"):
		_hatch_again(egg)
		return
	var own: float = Tune.TINT.BRED if e.has("parents") else 1.0   # (its own tint of the egg's colors)
	var d := DinoData.hatch("blob", Eggs.tint(e.color, own), Game.fresh_name())
	d.tummy = Eggs.tint(e.tummy, own) if e.get("tummy", "") != "" else ""
	d.finish = e.get("finish", "plain")
	var g: Dictionary = e.get("grades", {})   # a laid egg: grades from its parents
	for s in g:
		d.grades[s] = g[s]
	d.parents = e.get("parents", [])
	var takes_after := ""   # a laid egg: some of its nature too, and a face to go with it
	if not (e.get("traits", {}) as Dictionary).is_empty():
		for t in e.traits:
			d.traits[t] = float(e.traits[t])
		d.born = d.traits.duplicate()
		d.face = DinoFace.roll(d.traits)
		var most := d.manner()
		for pa in d.parents:
			for o in Game.dinos:
				if most != "" and o.id == pa.get("id", "") and o.lean(most) >= 0.4:
					takes_after = "%s, just like %s! 🐣" % [String({"social": "So friendly", "playful": "So playful", "curious": "Curious already", "shy": "A shy little one", "brave": "What a brave baby", "bossy": "Bossy already"}[most]), o.name]
	if String(e.get("dragon", "")) != "":   # a dragon's baby: horn buds already
		d.dragon = {"n": 1, "horns": String(e.dragon)}
	for pa in d.parents:   # babies start out fond of their parents
		for o in Game.dinos:
			if o.id == pa.get("id", ""):
				d.befriend(o, 40.0)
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
	Snaps.take(self, "hatch", [dino], Tune.BOOK.MOMENTS.hatch.say % d.name, 2.2, 1.0)
	if not chosen:
		choose(dino)
	var special := DinoFace.words(d.face)
	var who := "%s hatched%s!" % [d.name, ", with " + special if special != "" else ""]
	if e.has("starter"):   # (the very first ones: what to do next)
		Game.say("%s 🐣 %s" % [who, "Tap it to pet it." if not eggs.is_empty() else "Double-tap a dino to see its card."])
		Game.save_game()
		return
	Game.say("%s %s" % [who, "It has tiny dragon horns, just like its parent! 🐉" if not d.dragon.is_empty() else (Tune.EGGS.FINISHES[d.finish].baby if d.finish != "plain" else takes_after if takes_after != "" else "Say hello! 🐣")])
	Game.save_game()


## Testing: a new baby blob in a random color.
## A cocoon is open in this garden (gardens can't be switched until it opens).
func cocoon_busy() -> bool:
	for d in dinos:
		if d.action == "cocoon":
			return true
	return false


## Takes a dino out of this garden (moved, stored or let go): it puffs
## away. Friends busy with it stop what they're doing first; it's freed a
## few seconds later, once their scripts have noticed.
func send_away(d: Dino, text: String) -> void:
	_take_leave(d)
	Sfx.play("pop")
	float_text(d, text, Color.WHITE)
	var tw := d.create_tween()
	tw.tween_property(d, "scale", d.scale * 0.05, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): d.visible = false)


## A dino going down the hole (hole.gd does the falling).
func let_fall(d: Dino) -> void:
	_take_leave(d)


func _take_leave(d: Dino) -> void:
	if focus == d:
		zoom_out()
	for o in dinos:
		if o == d:
			continue
		if o.snuggle_with == d:
			o.snuggle_with = null
		if o.action not in ["sleep", "carried", "cocoon"]:
			o.cancel()
	d.cancel()
	dinos.erase(d)
	if chosen == d:
		choose(dinos[0] if not dinos.is_empty() else null)
	d.set_process(false)
	var id := d.get_instance_id()   # (it may be gone by then, with the whole garden)
	get_tree().create_timer(4.0).timeout.connect(func():
		if is_instance_id_valid(id):
			instance_from_id(id).queue_free())


## A dino brought out of Dino Storage, to where the bronto let it off (lift.gd).
func bring_out(data: DinoData, p: Vector3, turn: float) -> void:
	data.pos = Vector2(p.x, p.z)
	var dino := _spawn(data)
	dino._face = turn
	dino._face_goal = turn
	dino.hop(1.2)
	Sfx.play("pop")
	float_text(dino, "✨", Color.WHITE)
	if not chosen:
		choose(dino)


func add_baby() -> void:
	if dinos.size() >= 6:
		Game.say("The garden is full (6 dinos). 🏡")
		return
	var color := Eggs.tint(Tune.COLORS.values().pick_random().hex)
	var d := DinoData.hatch("blob", color, Game.fresh_name())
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
func start_race(d: Dino, level_id: String, event_id: String, tier: int) -> bool:
	if race:
		return false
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
		return false
	_drop_plaza()
	hud.close_all()
	if focus:
		zoom_out()
	Game.save_game()   # (racing tires it once it starts: race.gd `_start`)
	race = Race.new()
	get_tree().root.add_child(race)
	_garden_env = _world_env.environment
	_world_env.environment = _race_env()
	var sky: ProceduralSkyMaterial = _world_env.environment.sky.sky_material
	sky.ground_bottom_color = Color("#35b4dc")   # (the sea, out to the horizon)
	sky.ground_horizon_color = Color("#bfe9f5")
	_world_env.environment.ambient_light_color = Color("#eef4ff")
	_world_env.environment.ambient_light_energy = Look.light(0.42)
	_world_env.environment.fog_enabled = false   # (it would hide the island from above)
	race.setup(d.data, level_id, event_id, tier, hud.theme_of())
	race.done.connect(_end_race.bind(d, level_id, event_id))
	visible = false
	hud.visible = false
	if _shot.is_empty():
		process_mode = Node.PROCESS_MODE_DISABLED   # (test runs keep going: they take the screenshot)
	return true


## 🏟️ The plaza (scripts/plaza.gd): where races and Colosseum bouts are
## picked, on a screen of its own. The garden waits meanwhile.
## The first trip makes the graphics chip get all of its looks ready, behind the loading
## screen; after that they're kept (Look.keep). (Wait for it with `await`.)
func open_plaza(which := "stadium", event := "") -> void:
	if race or colosseum or plaza or garage or Loading.up:
		return
	if dinos.is_empty():
		Game.say("No dinos here to take along yet.")
		Sfx.play("no")
		return
	hud.close_all()
	if focus:
		zoom_out()
	if not chosen or not is_instance_valid(chosen):
		choose(dinos[0])
	if _been_out:
		_to_plaza(which, event)
	else:
		_been_out = true
		await Loading.over(_to_plaza.bind(which, event), "To the %s!" % Plaza.GATES[which].label)


static var _been_out := false

func _to_plaza(which: String, event: String) -> void:
	plaza = Plaza.new()
	get_tree().root.add_child(plaza)
	_garden_env = _world_env.environment
	plaza.setup(self, which, event)
	_world_env.environment = plaza.environment()
	plaza.leave.connect(func():
		_drop_plaza()
		_came_from = ""
		Screen.place(Game.garden_id)
		Game.say("Back home in the garden! 🏡"))
	visible = false
	hud.visible = false
	if _shot.is_empty():
		process_mode = Node.PROCESS_MODE_DISABLED


## A friend's dino came in the page's link (Game.post): here it is. (Races and
## the like first: the garden isn't running meanwhile.)
func _open_post() -> void:
	if race or colosseum or plaza or shop or wardrobe or scrapbook or garage or minigame or not visible:
		return
	var got := Visitors.welcome(Game.post)
	Game.post = ""
	if not got.has("dino"):
		Game.say(got.said)
		Sfx.play("no")
		return
	var d := chosen if is_instance_valid(chosen) else null
	var v := Visitors.open(self, d.data if d else null, got.dino, got.said)
	Sfx.play("cheer")
	v.race_them.connect(func(o: DinoData):
		await open_plaza("stadium")
		if plaza:
			plaza.race_friend(o))


## 🛒 Into the shop (scripts/shop.gd): a screen of its own. The garden waits
## outside, and isn't drawn meanwhile.
func open_shop(tab := "") -> void:
	if race or colosseum or plaza or shop or wardrobe or scrapbook or garage or minigame:
		return
	hud.close_all()
	if focus:
		zoom_out()
	shop = Shop.new()
	get_tree().root.add_child(shop)
	shop.setup(self, tab)
	shop.leave.connect(_leave_shop)
	_step_inside()


func _leave_shop() -> void:
	if not shop:
		return
	shop.queue_free()
	shop = null
	_step_out()


## 🧣 The chosen dino's wardrobe (scripts/wardrobe.gd), from its card's Wear
## page: a screen of its own, like the shop, and back to the card after.
func open_wardrobe(tab := "") -> void:
	if race or colosseum or plaza or shop or wardrobe or scrapbook or garage or minigame or not is_instance_valid(chosen):
		return
	hud.close_tray()
	wardrobe = Wardrobe.new()
	get_tree().root.add_child(wardrobe)
	wardrobe.setup(self, tab)
	wardrobe.leave.connect(_leave_wardrobe)
	wardrobe.to_shop.connect(func():
		_leave_wardrobe()
		open_shop("wear"))
	_step_inside()


func _leave_wardrobe() -> void:
	if not wardrobe:
		return
	wardrobe.queue_free()
	wardrobe = null
	_step_out()
	if focus:
		hud.card._show_page("wear")


## 📔 Your scrapbook (scripts/scrapbook.gd): a screen of its own, like the shop.
func open_scrapbook(tab := "", page := 0) -> void:
	if race or colosseum or plaza or shop or wardrobe or scrapbook or garage or minigame:
		return
	hud.close_all()
	if focus:
		zoom_out()
	scrapbook = Scrapbook.new()
	get_tree().root.add_child(scrapbook)
	scrapbook.setup(self, tab, page)
	scrapbook.leave.connect(_leave_scrapbook)
	_step_inside()


func _leave_scrapbook() -> void:
	if not scrapbook:
		return
	scrapbook.queue_free()
	scrapbook = null
	_step_out()
	_sync_eggs()   # (a full page's prize may be one)


var _book_tick := 0.0
var _untold := []          # new stickers you haven't been told about yet

## Every few seconds: anything new for the scrapbook? You're told once nobody's saying anything else.
func _fill_scrapbook(delta: float) -> void:
	_book_tick += delta
	if _book_tick < Tune.BOOK.EVERY:
		return
	_book_tick = 0.0
	_untold.append_array(Book.look())
	if _untold.is_empty() or hud.frame.saying():
		return
	Game.say("📔 A new sticker for your scrapbook: %s!" % Book.called(_untold[-1]) if _untold.size() == 1 else "📔 %d new stickers for your scrapbook!" % _untold.size())
	_untold.clear()


## 📦 Down into Dino Storage (scripts/garage.gd): a parking garage of its own,
## with its own light and music.
func open_storage() -> void:
	if race or colosseum or plaza or shop or wardrobe or scrapbook or garage or minigame or Loading.up:
		return
	hud.close_all()
	if focus:
		zoom_out()
	Sfx.play("open")
	if _been_down:
		_to_storage()
	else:   # (its looks get ready behind the loading screen)
		_been_down = true
		Loading.over(func():
			await WarmUp.storage(self)
			_to_storage(), "To Dino Storage!")


static var _been_down := false

func _to_storage() -> void:
	garage = Garage.new()
	get_tree().root.add_child(garage)
	garage.setup(self)
	garage.leave.connect(_leave_storage)
	_garden_env = _world_env.environment
	_world_env.environment = garage.environment()
	Music.play("garage")
	Screen.place("garage")
	visible = false
	hud.visible = false
	if _shot.is_empty():
		process_mode = Node.PROCESS_MODE_DISABLED


## While the bronto brings somebody up (lift.gd): the garden instead of the
## garage for a moment, with the garage's music going on.
func show_from_below(on: bool) -> void:
	garage.visible = not on
	visible = on
	_world_env.environment = _garden_env if on else garage.environment()
	process_mode = Node.PROCESS_MODE_INHERIT if on or not _shot.is_empty() else Node.PROCESS_MODE_DISABLED


func _leave_storage() -> void:
	if not garage:
		return
	garage.queue_free()
	garage = null
	_world_env.environment = _garden_env
	Music.play(Game.garden_id)
	Screen.place(Game.garden_id)
	visible = true
	hud.visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	camera.make_current()


## The garden waits outside, and isn't drawn, while you're in there.
func _step_inside() -> void:
	Sfx.play("open")
	visible = false
	hud.visible = false
	get_tree().root.disable_3d = true
	if _shot.is_empty():
		process_mode = Node.PROCESS_MODE_DISABLED


func _step_out() -> void:
	get_tree().root.disable_3d = false
	visible = true
	hud.visible = true
	process_mode = Node.PROCESS_MODE_INHERIT


## The plaza goes (home, or because a race starts) and the garden's back.
func _drop_plaza() -> void:
	if not plaza:
		return
	_came_from = plaza.which
	plaza.queue_free()
	plaza = null
	_world_env.environment = _garden_env
	visible = true
	hud.visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	camera.make_current()


## 🏛️ Into the Colosseum (scripts/colosseum.gd): a run of five bouts.
func start_colosseum(d: Dino, tier: int) -> bool:
	if race or colosseum:
		return false
	var why := ""
	if d.is_asleep():
		why = "%s is napping. Let it rest first. 💤" % d.data.name
	elif d.data.rest <= Tune.SLEEPY_AT:
		why = "%s is too sleepy to bonk. 💤" % d.data.name
	elif d.data.fullness < Tune.COLOSSEUM.MIN_FULLNESS:
		why = "%s is too hungry to bonk. Feed it first! 🍎" % d.data.name
	elif d.action == "cocoon" or d.action == "carried":
		why = "%s can't go to the Colosseum right now." % d.data.name
	if why != "":
		Game.say(why)
		Sfx.play("no")
		return false
	_drop_plaza()
	hud.close_all()
	if focus:
		zoom_out()
	Game.save_game()
	colosseum = Colosseum.new()
	get_tree().root.add_child(colosseum)
	_garden_env = _world_env.environment
	_world_env.environment = _race_env()
	colosseum.setup(d.data, tier, hud.theme_of())
	colosseum.done.connect(_end_colosseum.bind(d))
	visible = false
	hud.visible = false
	if _shot.is_empty():
		process_mode = Node.PROCESS_MODE_DISABLED
	return true


func _end_colosseum(d: Dino) -> void:
	Music.play(Game.garden_id)
	if _came_from == "":
		Screen.place(Game.garden_id)
	colosseum.queue_free()
	colosseum = null
	if _garden_env:
		_world_env.environment = _garden_env
	visible = true
	hud.visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	camera.make_current()
	d.apply_size()
	Game.save_game()
	if _came_from != "":   # back to the plaza it left from
		choose(d)
		open_plaza("colosseum")


func _end_race(next: Dictionary, d: Dino, level_id: String, event_id: String) -> void:
	race.close()
	race = null
	if _garden_env:
		_world_env.environment = _garden_env
	visible = true
	hud.visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	camera.make_current()
	d.apply_size()
	if next.has("tier"):
		start_race(d, level_id, event_id, next.tier)
	else:
		Music.play(Game.garden_id)
		if _came_from == "":
			Screen.place(Game.garden_id)
		choose(d)
		if _came_from != "":   # back to the plaza it left from
			open_plaza("stadium", "%s_%s" % [level_id, event_id])
		else:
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
	# Everything along the ray (nearest first), so a flat nest or rug in
	# front doesn't steal a click meant for the fruit or bush behind it.
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 300.0, 2 | 4 | 8 | 16 | 32)
	var hits: Array = []
	var space := get_world_3d().direct_space_state
	for i in 12:
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hits.size() >= 5:
			break
		q.exclude = q.exclude + [hit.rid]
		if not _just_to_look_at(hit.collider.get_parent()) and not hit.collider.get_parent().has_meta("hers"):
			hits.append(hit)
	var best := {"kind": "ground", "node": null, "screen": screen}
	var best_rank := 99
	for hit in hits:
		var body: CollisionObject3D = hit.collider
		var kind := "decor"
		if body.collision_layer & 2:
			kind = "dino"
		elif body.collision_layer & 8:
			kind = "fruit"
		elif body.collision_layer & 4:
			kind = "plant"
		elif body.collision_layer & 32:
			kind = "egg"
		if body.has_meta("bell"):
			kind = "bell"
		if body.has_meta("practice"):
			kind = "practice"
		if body.has_meta("memorial"):
			kind = "memorial"
		if body.has_meta("hole"):
			kind = "hole"
		var rank: int = Tune.TOUCH.PICK_RANK.get(kind, 9)
		if kind == "decor" and body.get_parent() is Decor and body.get_parent().toy() == "ball" and (best.kind != "dino" or body.get_parent().user):
			rank = 0   # (the ball in front of a dino, or in its mouth: it's the ball you're after)
		if hud.decorating and kind in ["plant", "decor"]:   # (it's the things you're after, even with a dino in front)
			rank = 1 if kind == "decor" and body.get_parent() is Decor and body.get_parent().info.get("tiny", false) else 0
		if rank < best_rank:
			best_rank = rank
			best = {"kind": kind, "node": body.get_parent(), "screen": screen}
			if kind == "memorial":
				best["what"] = body.get_meta("memorial")
			if kind == "practice":
				best["what"] = body.get_meta("practice")
	return best


## Scenery and decorations dinos do nothing with (rocks, pines, lanterns,
## fences…): they only glow and can be picked, turned or moved while Decorate
## is open. The rest of the time taps and drags go right past them.
func _just_to_look_at(node: Node) -> bool:
	return node is Decor and not hud.decorating and not Decor.used(node.info)


# ---- Hover: what a click would touch glows, with a hint by the pointer ----

var _hover_node: Node = null


func _update_hover(pos: Vector2) -> void:
	var p := {"kind": "ground", "node": null}
	if _touch.is_empty() and _placing.is_empty() and not hud.pointer_over_ui(pos):
		p = _pick(pos)
	var node: Node = p.node
	if _is_gone(_hover_node):
		_hover_node = null   # it's gone (a fruit picked up or eaten, an egg hatched)
	if node != _hover_node:
		_set_glow(_hover_node, false)
		_hover_node = node
		_set_glow(node, true)
	hud.hover_hint(_hover_text(p), pos)


func _clear_hover() -> void:
	if _hover_node != null:
		_set_glow(_hover_node, false)
		_hover_node = null
	hud.hover_hint("", Vector2.ZERO)


func _set_glow(node: Variant, on: bool) -> void:
	if node == null or not is_instance_valid(node):
		return
	if not on and node == picked_item:
		return   # (a picked thing keeps glowing)
	for mi in Look.meshes(node):
		if not mi.has_meta("no_glow"):   # (ground shadows, the chosen dino's ring)
			mi.material_overlay = Look.hover_glow() if on else null


func _hover_text(p: Dictionary) -> String:
	if hud.decorating and p.kind in ["plant", "decor"]:
		return "%s · click to turn, move or put away" % Plant.called(Plant.kind_of(p.node.entry))
	var who := chosen.data.name if chosen else ""
	match p.kind:
		"dino":
			return "Pet %s · double-click for its card" % p.node.data.name
		"fruit":
			var id: String = p.node.get_meta("fruit", "apple")
			return "Pick up the %s" % Tune.FRUITS.get(Game.base_fruit(id), {"label": "fruit"}).label
		"egg":
			return "Rock the egg"
		"bell":
			return "Ring the bell 🔔"
		"memorial":
			return "🌸"
		"hole":
			return "Dino Storage" if Game.hole.get("open", false) else ("Peek into the hole" if hole.calling() else "")   # (not a word about it before that)
		"practice":
			return Practice.WHAT[p.what].hint % who if who != "" else "The race track"
		"plant":
			var pl: Plant = p.node
			var nm: String = pl.info.model.replace("_", " ")
			if not pl.grown():
				if who != "" and not pl.thirsty() and not pl.just_cared_for() and care.helper(pl) == null:
					return "Send %s to look after the %s · grown in about %d min" % [who, _called(pl.entry), pl.minutes_left()]
				return "%s%s · grown in about %d min" % ["Water the " if pl.thirsty() else "", _called(pl.entry) if pl.thirsty() else Plant.called(Plant.kind_of(pl.entry)), pl.minutes_left()]
			if who == "":
				return nm.capitalize() + " · hold to move"
			return "Send %s to %s the %s" % [who, "bash" if pl.info.kind == "tree" else "forage", nm]
		"decor":
			var dc: Decor = p.node
			if dc.info.get("use", "") == "nap" and who != "":
				return "Send %s for a nap · hold to move" % who
			if dc.toy() in Pastimes.KINDS and who != "":
				return "Send %s to the %s · hold to move" % [who, dc.info.label.to_lower()]
			return "%s · hold to move" % dc.info.label
	return ""


func ground_point(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var p = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	return p if p != null else Vector3.ZERO


func _unhandled_input(e: InputEvent) -> void:
	if minigame or shop or wardrobe or scrapbook or garage:
		return
	# Scrolling over the card or a menu: not a zoom. (Buttons and lists pass on
	# scrolls they don't need, like at the end of a page.)
	if (e is InputEventGesture or (e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT])) \
			and hud.over_panel(e.position):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed:
		if not _placing.is_empty():
			if e.button_index == MOUSE_BUTTON_LEFT:
				_placing["down"] = true   # it follows the pointer (or finger) and goes down when let go
				_place_follow(e.position)
			elif e.button_index == MOUSE_BUTTON_RIGHT:
				cancel_placing()
			elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				turn_item(_placing.node, deg_to_rad(Tune.DECOR_TURN.WHEEL_STEP) * (1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0))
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
				if turning_item():   # the wheel turns a held decoration
					turn_item(turning_item(), deg_to_rad(Tune.DECOR_TURN.WHEEL_STEP))
				else:
					zoom_view(1.0 / Tune.CAMERA.ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if turning_item():
					turn_item(turning_item(), -deg_to_rad(Tune.DECOR_TURN.WHEEL_STEP))
				else:
					zoom_view(Tune.CAMERA.ZOOM_STEP)
	elif e is InputEventScreenTouch and e.pressed and girl and girl.owns(e.index, e.position):
		pass   # (that thumb's on her stick)
	elif e is InputEventScreenTouch and e.pressed:
		# A second finger on the garden: pinch to zoom, twist to turn, both up
		# or down to tilt (or twist to turn a held decoration).
		if _pinch.is_empty():
			for i in Screen.fingers:
				if i != e.index and not (girl and girl.owns(i, Screen.fingers[i])):
					_start_pinch(i, Screen.fingers[i], e.index, e.position)
					break
	elif e is InputEventMagnifyGesture:
		zoom_view(1.0 / e.factor)
	elif e is InputEventPanGesture:
		turn_view(-e.delta.x * 0.03)
		_pitch = clampf(_pitch + e.delta.y * 0.02, deg_to_rad(Tune.CAMERA.MIN_PITCH), deg_to_rad(Tune.CAMERA.MAX_PITCH))
	elif e.is_action_pressed("ui_cancel"):
		if not _placing.is_empty():
			cancel_placing()
		else:
			hud.back_out()
	elif not _placing.is_empty() and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_place_here(get_viewport().get_mouse_position() if not Screen.touch else camera.unproject_position(_placing.node.position))   # (Enter puts it down)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H:
		if focus:
			zoom_out()
		home_view()


## Moving and letting go are heard everywhere (even over the menus), so a
## carry or drag always ends.
func _input(e: InputEvent) -> void:
	if shop or wardrobe or scrapbook or garage or plaza:
		return
	if _shot.has("hold"):
		return   # testing: the real mouse over the window mustn't interfere
	if minigame:
		_pinch = {}
		return   # (it steers the dino)
	# ← / → pick the previous / next dino. Heard here, before the menus: a
	# button that was clicked keeps the keyboard and would take the arrows to
	# move between buttons instead (so they only worked until a button was
	# clicked). Not while typing a name.
	if e is InputEventKey and (girl == null or focus) and (e.is_action("next_dino") or e.is_action("prev_dino")) \
			and not get_viewport().gui_get_focus_owner() is LineEdit:
		get_viewport().set_input_as_handled()
		if e.is_action_pressed("next_dino"):
			step_dino(1)
		elif e.is_action_pressed("prev_dino"):
			step_dino(-1)
		return
	if not _pinch.is_empty():
		if e is InputEventScreenDrag and (e.index == _pinch.a or e.index == _pinch.b):
			_pinch_move(e.index, e.position)
		elif e is InputEventScreenTouch and not e.pressed and (e.index == _pinch.a or e.index == _pinch.b):
			_end_pinch()
	if not _placing.is_empty():
		if e is InputEventMouseMotion:
			if _placing.get("down", false) or not Screen.touch:
				_place_follow(e.position)
			return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and _placing.get("down", false):
			_placing.down = false
			_place_here(e.position)
			return
	if e is InputEventMouseMotion:
		if Screen.touch:
			_clear_hover()   # no hovering with a finger
		else:
			_update_hover(e.position)
	if _touch.is_empty():
		return
	if e is InputEventMouseMotion:
		_motion(e.position, e.relative)
	elif e is InputEventMouseButton and not e.pressed:
		if _touch.mode == "orbit" and (girl or e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]):
			_touch = {}
		elif e.button_index == MOUSE_BUTTON_LEFT and _touch.mode != "orbit":
			_release(e.position)


## Two fingers down on the garden.
func _start_pinch(a: int, pa: Vector2, b: int, pb: Vector2) -> void:
	if _touch.get("mode", "") in ["carry", "fruit", "tray_fruit", "longpet"]:
		return   # busy with the first finger
	var item := held_item()
	# Two thumbs tapping fast (an egg!) also look like this for a moment: if
	# neither moves before one lifts, they were taps (_end_pinch).
	var taps := []
	if _touch.get("mode", "") == "pending":
		taps.append(_touch)
	if _touch.get("mode", "") != "move_item":
		_touch = {}   # not a tap or a pan after all
	var second := _pick(pb)
	second.merge({"start": pb, "at": Time.get_ticks_msec(), "mode": "pending"})
	taps.append(second)
	_target_v = Vector2.ZERO
	if not _placing.is_empty():
		_placing["down"] = false   # (not a tap: it isn't put down when the fingers lift)
	_pinch = {"a": a, "b": b, "pa": pa, "pb": pb, "item": item, "taps": taps, "moved": 0.0, "at": Time.get_ticks_msec()}


func _end_pinch() -> void:
	var was := _pinch
	_pinch = {}
	if was.moved < Tune.TOUCH.DRAG_PX and Time.get_ticks_msec() - was.at < Tune.TOUCH.HOLD_MS and _placing.is_empty():
		for t in was.taps:
			if t.kind != "ground":
				_tap(t)


## Touches that ended without the game hearing (Screen: phantom fingers):
## nothing stays half held.
var _let_go_s := 0.0

func _tidy_touches(delta: float) -> void:
	if not _pinch.is_empty() and not (Screen.fingers.has(_pinch.a) and Screen.fingers.has(_pinch.b)):
		_pinch = {}
	if Screen.touch and Screen.fingers.is_empty() and not _touch.is_empty() and not _shot.has("hold"):
		_let_go_s += delta
		if _let_go_s > 0.4:
			_let_go_s = 0.0
			if _touch.mode in ["pending", "orbit"]:
				_touch = {}
			else:
				_release(_touch.get("last", _touch.get("start", Vector2.ZERO)))
	else:
		_let_go_s = 0.0


func _pinch_move(i: int, pos: Vector2) -> void:
	var pa: Vector2 = _pinch.pa
	var pb: Vector2 = _pinch.pb
	var na := pos if i == _pinch.a else pa
	var nb := pos if i == _pinch.b else pb
	_pinch.moved += (na - pa).length() + (nb - pb).length()
	if _pinch.moved < Tune.TOUCH.DRAG_PX:   # (a tapping finger trembles a little)
		_pinch.pa = na
		_pinch.pb = nb
		return
	var twist := wrapf((nb - na).angle() - (pb - pa).angle(), -PI, PI)
	var item: Node3D = _pinch.item
	var d0 := pa.distance_to(pb)
	var d1 := na.distance_to(nb)
	var slide := ((na + nb) - (pa + pb)) * 0.5
	if item and is_instance_valid(item) and _pinch.get("does", "") == "":   # a twist turns the thing; spreading or sliding moves the view
		_pinch["twist"] = _pinch.get("twist", 0.0) + twist * d1 * 0.5
		_pinch["slide"] = _pinch.get("slide", Vector2.ZERO) + slide
		_pinch["spread"] = _pinch.get("spread", 0.0) + d1 - d0
		if absf(_pinch.twist) > 12.0:
			_pinch["does"] = "turn"
		elif _pinch.slide.length() > 16.0 or absf(_pinch.spread) > 24.0:
			_pinch["does"] = "view"
	if item and is_instance_valid(item):
		if _pinch.get("does", "") == "turn":
			turn_item(item, -twist)
		elif _pinch.get("does", "") == "view" and not focus:
			_slide_view(slide)
			if d0 > 10.0 and d1 > 10.0:
				zoom_view(d0 / d1)
	else:
		if d0 > 10.0 and d1 > 10.0:
			zoom_view(d0 / d1)
		turn_view(twist)
		var c := Tune.CAMERA
		var dy := ((na + nb) - (pa + pb)).y * 0.5
		_pitch = clampf(_pitch + deg_to_rad(dy * Tune.SCREEN.PINCH_TILT), deg_to_rad(c.MIN_PITCH), deg_to_rad(c.MAX_PITCH))
	_pinch.pa = na
	_pinch.pb = nb


## Whether something being touched has been taken away meanwhile (an egg that
## hatched, a fruit that was eaten). Using it then crashes the game in the
## middle of a touch, so the finger's lift is never heard. (A freed object
## counts as == null, so `!= null` can't tell.)
static func _is_gone(node: Variant) -> bool:
	return typeof(node) == TYPE_OBJECT and not is_instance_valid(node)


func _motion(pos: Vector2, rel: Vector2) -> void:
	if _is_gone(_touch.get("node")):
		_touch.node = null
		_touch.kind = "ground"
		_touch.mode = "pan"
	_touch["last"] = pos
	var mode: String = _touch.mode
	if mode == "orbit":
		var c := Tune.CAMERA
		turn_view(-deg_to_rad(rel.x * c.DRAG_TURN))
		_pitch = clampf(_pitch + deg_to_rad(rel.y * c.DRAG_TURN * 0.6), deg_to_rad(c.MIN_PITCH), deg_to_rad(c.MAX_PITCH))
		return
	if mode == "longpet" and pos.distance_to(_touch.start) > Tune.TOUCH.PET_THEN_CARRY_PX:
		mode = "pending"   # held still (a long pet), then moved off: pick it up after all
	if mode == "pending" and girl and not hud.decorating and _touch.kind != "fruit" and pos.distance_to(_touch.start) > Tune.TOUCH.DRAG_PX:
		_touch.mode = "orbit"   # (with her out, dragging looks round her, and she's the one who picks dinos up)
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
			if not _touch.has("trail"):
				_touch["trail"] = []
			_touch.trail.append([Time.get_ticks_msec() / 1000.0, node.position])
			if _touch.trail.size() > 12:
				_touch.trail.pop_front()
			FruitLook.set_tint(node, Color.WHITE if spot_ok(node.position, node.radius(), node) else Color(1.0, 0.55, 0.55))
		"pan":
			if focus:
				zoom_out()
			var move := _slide_view(rel)
			var dt := maxf(get_process_delta_time(), 0.001)
			_target_v = Vector2(move.x, move.z) / dt
		"fruit", "tray_fruit":
			var ghost: Node3D = _touch.get("ghost", _touch.get("node"))
			if ghost:
				ghost.global_position = ground_point(pos) + Vector3(0, 0.6, 0)


## Slides the view along with a finger (or two). Returns how far it went.
func _slide_view(rel: Vector2) -> Vector3:
	var per_px := 2.0 * _cam_pos.distance_to(_cam_look) * tan(deg_to_rad(camera.fov) * 0.5) / get_viewport().get_visible_rect().size.y
	var dz := per_px / maxf(0.35, sin(_pitch))
	var move := -_cam_right() * rel.x * per_px + _cam_forward() * rel.y * dz
	_target += move
	return move


func _release(pos: Vector2) -> void:
	var t := _touch
	_touch = {}
	if _is_gone(t.get("node")) or _is_gone(t.get("ghost")):
		hud.show_put_away(false)
		return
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
		put_away(node, t.from)
		return
	if node is Decor and node.toy() == "ball":   # a ball is flung with the pointer's last speed
		var thrown := true
		if not GardenMap.on_ground(node.position, 0.4) or GardenMap.in_water(node.position, 0.25):
			node.move_to(t.from)
		else:
			var trail: Array = t.get("trail", [])
			var now := Time.get_ticks_msec() / 1000.0
			var old: Array = trail[0] if not trail.is_empty() else [now, node.position]
			for q in trail:
				if now - float(q[0]) <= 0.12:
					old = q
					break
			var dt := maxf(now - float(old[0]), 0.03)
			var v: Vector3 = (node.position - old[1]) / dt
			thrown = v.length() > 1.0
			if thrown:
				node.kick(v.limit_length(float(Tune.TOYS.BALL.THROW_MAX)), float(Tune.TOYS.BALL.HOP) * 1.3)
				ball_noticed(node)
		if not thrown:   # (a ball in play has no buttons: only one you set down)
			pick_item(node)
		return
	var why := spot_problem(node.position, node.radius(), node)
	if why == "":
		Sfx.play("pop")
		_own(node)
		_remember({"do": "move", "entry": node.entry, "from": t.from, "rot": t.from_rot})
	else:
		node.move_to(t.from)
		Sfx.play("no")
		Game.say(why.split(" Try")[0] + " It went back where it was. 🌱")
	pick_item(node)   # (still picked: its buttons are right there)


func _tap(t: Dictionary) -> void:
	if _is_gone(t.get("node")):
		return   # (the egg hatched under your finger)
	var now := Time.get_ticks_msec() / 1000.0
	if girl and t.kind != "dino" and girl.tapped_post(t.screen):
		return
	match t.kind:
		"dino":
			var d: Dino = t.node
			if hud.feeding() and d != chosen:   # (the Food wheel is open: feed this one)
				hud.feed_who(d)
			elif _last_tap.dino == d and now - _last_tap.at < Tune.TOUCH.DOUBLE_TAP_MS / 1000.0:
				focus_dino(d)
				_last_tap = {"dino": null, "at": -10.0}
			elif girl and not hud.decorating:   # (she goes over and does it)
				girl.tapped(d)
				_last_tap = {"dino": d, "at": now}
			else:
				d.pet()
				hud.pat_hand(t.screen)
				_last_tap = {"dino": d, "at": now}
		"fruit":
			if girl and not hud.decorating:
				girl.tapped_fruit(t.node)
			else:
				collect_ground_fruit(t.node)
		"bell":
			ring_bell()
		"memorial":
			Game.say(t.what)
			Sfx.play("pet", 0.8)
		"hole":
			hole.peek()
		"practice":
			if chosen:
				practice.use(chosen, t.what, true)
			else:
				Game.say("Pick a dino first (menu: Dinos), then tap the course to send it over.")
		"egg":
			t.node.rock()
			var left := ceili(float(t.node.entry.left))
			Game.say("🥚 Rock-a-bye… it'll hatch in about %d s." % left if left > 3 else "🥚 It's hatching!")
		"plant":
			if _tap_picks():
				pick_item(t.node)
				if hud.decorating:
					return
			else:
				unpick_item()
			var p: Plant = t.node
			if girl and not hud.decorating:
				girl.tapped_plant(p)
			elif p.thirsty():
				water(p)
			elif not p.grown() and chosen and not chosen.is_asleep() and not hud.decorating and not p.just_cared_for() and care.helper(p) == null:
				if chosen._ready_to_train("help"):
					Game.say("%s is off to look after the %s! 🌱" % [chosen.data.name, _called(p.entry)])
					care.tend(chosen, p, true)
			elif not p.grown():
				p.shake()
				Sfx.play("rustle")
				Game.say("%s: it's nicely watered, and it'll be all grown up in about %d min. 🌱" % [Plant.called(Plant.kind_of(p.entry)), p.minutes_left()] if p.entry.has("wet") else "%s: it'll be all grown up in about %d min. 🌱" % [Plant.called(Plant.kind_of(p.entry)), p.minutes_left()])
			elif chosen and not chosen.is_asleep():
				Game.say("%s ran over to the %s! 💨" % [chosen.data.name, p.info.model.replace("_", " ")])
				chosen.raid(p, true)
			elif chosen:
				Game.say("%s is asleep. Let it rest first. 💤" % chosen.data.name)
		"decor":
			var dc: Decor = t.node
			if girl and not hud.decorating and girl.tapped_toy(dc):   # (she gets on it herself)
				unpick_item()
				return
			var use: bool = dc.toy() != "" or dc.info.get("use", "") == "nap" and chosen and not chosen.is_asleep() and chosen.data.rest < 70.0
			if not use or hud.decorating or chosen == null and dc.toy() != "ball":   # (tapping a ball only kicks it)
				pick_item(dc)
			else:
				unpick_item()
			if use and hud.decorating:
				dc.wiggle()
				return
			if dc.toy() != "":
				if dc.toy() == "ball":   # kicked away from you
					var away := dc.position - camera.global_position
					away.y = 0.0
					dc.kick(away.normalized().rotated(Vector3.UP, randf_range(-0.35, 0.35)) * float(Tune.TOYS.BALL.KICK), float(Tune.TOYS.BALL.HOP))
					ball_noticed(dc)
				elif chosen and not chosen.is_asleep():
					chosen.play_with_toy(dc, true)
				elif chosen:
					Game.say("%s is asleep. Let it rest first. 💤" % chosen.data.name)
				else:
					Game.say("%s · pick a dino (menu: Dinos) and tap it to send them over." % dc.info.label)
				return
			dc.wiggle()
			if dc.info.get("use", "") == "nap" and chosen and not chosen.is_asleep():
				if chosen.data.rest < 70.0:
					chosen.nap(dc)
				else:
					Game.say("%s isn't sleepy yet. (Hold things to move them.)" % chosen.data.name)
			else:
				Game.say("%s · hold it to move it, or use its buttons. Tap the grass when you're done." % dc.info.label)
		_:
			unpick_item()
			if focus:
				zoom_out()
			elif girl and not hud.decorating:
				girl.go(ground_point(t.screen))


## A long press: on a dino the hand stays and pats; on a tree, bush or
## decoration it picks it up to move it.
func _update_touch(_delta: float) -> void:
	if _is_gone(_touch.get("node")):
		return
	if _touch.get("mode") == "pending" and _touch.kind in ["dino", "plant", "decor"] and not (girl and _touch.kind == "dino" and not hud.decorating):
		if Time.get_ticks_msec() - _touch.at > Tune.TOUCH.HOLD_MS:
			if _touch.kind == "dino":
				_touch.mode = "longpet"
				_touch["next_pat"] = 0.0
			else:
				var node: Node3D = _touch.node
				if node is Decor and node.toy() == "ball":
					node.taken()
				else:
					_get_off(node)
				if picked_item != node:
					unpick_item()
				else:
					picked_item = null   # (held now; picked again when let go)
					_set_glow(node, false)
					hud.show_picked(false)
				_touch.mode = "move_item"
				_touch["from"] = node.position
				_touch["from_rot"] = _turn_of(node)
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
	# Input arrives in window pixels and is scaled into interface units (like
	# `at`, from unproject_position) on the way in, so undo that first.
	var px: Vector2 = get_tree().root.get_stretch_transform() * at
	e.position = px
	e.global_position = px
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
	# --girl[=pet|hug|hold|rock|up|down|ball|throw|walk|call] (--who=N): sheepy girl (demo).
	if _shot.has("girl") and girl:
		girl.test(_shot)
	# --race=level,event,tier: run a race with dino 0 (--go starts it, with
	# --auto your dino boosts by itself; --egg buys an egg; --hatch hatches it).
	# --colosseum=TIER[,BOUT] (0 Beginner … 3 Champion): into the Colosseum;
	# with --go the bout starts, --stats=N sets your dino's stats.
	if _shot.has("colosseum") and not _shot.has("raced") and _shot.t > 0.4:
		_shot["raced"] = true
		var a: PackedStringArray = String(_shot.colosseum).split(",")
		dinos[0].data.fullness = 80.0
		dinos[0].data.rest = 80.0
		if _shot.has("stats"):
			for st in Tune.STATS:
				dinos[0].data.stats[st] = int(_shot.stats)
		start_colosseum(dinos[0], int(a[0]))
		if colosseum and a.size() > 1:
			colosseum._load_bout(int(a[1]))
		if colosseum and _shot.has("go"):
			colosseum.auto = _shot.has("auto")
			colosseum.start_now()
		if colosseum and _shot.has("fast"):
			Engine.time_scale = float(_shot.fast)
	# --crowd: two more babies, and everyone piled on one spot (personal space).
	if _shot.has("crowd") and not _shot.has("crowded") and _shot.t > 0.3:
		_shot["crowded"] = true
		for i in dinos.size():
			dinos[i].cancel()
			dinos[i].position = Vector3(0.1 * i, 0, 2.0 + 0.05 * i)
	if _shot.has("crowd") and fmod(_shot.t, 1.0) < delta:
		var gaps := []
		for i in dinos.size():
			for j in range(i + 1, dinos.size()):
				gaps.append("%.2f" % dinos[i].position.distance_to(dinos[j].position))
		print("crowd t=%.0f gaps %s" % [_shot.t, ", ".join(gaps)])
	if _shot.has("race") and not _shot.has("raced") and _shot.t > 0.4:
		_shot["raced"] = true
		var a: PackedStringArray = String(_shot.race).split(",")
		dinos[0].data.fullness = 80.0
		dinos[0].data.rest = 80.0
		if _shot.has("stats"):
			for st in Tune.STATS:
				dinos[0].data.stats[st] = int(_shot.stats)
		if _shot.has("fullgarden"):   # fill this garden with eggs first
			while Game.add_egg({"color": "blue"}):
				pass
		start_race(dinos[0], a[0], a[1], int(a[2]))
		if race and _shot.has("go"):
			race.auto = _shot.has("auto")
			race.start_now()
		if race and _shot.has("fast"):
			Engine.time_scale = float(_shot.fast)
	# --perf: prints, each second, the time a frame takes on the graphics
	# chip (gpu) and on the processor (cpu: drawing setup and game code),
	# with how many things were drawn.
	if _shot.has("perf"):
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		if fmod(_shot.t, 1.0) < delta and _shot.t > 1.5:
			var rid := get_viewport().get_viewport_rid()
			print("perf fps=%d gpu=%.1fms cpu=%.1fms game=%.1fms draws=%d tris=%dk" % [
				Engine.get_frames_per_second(),
				RenderingServer.viewport_get_measured_render_time_gpu(rid),
				RenderingServer.viewport_get_measured_render_time_cpu(rid),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])
	# --breed: dinos 0 and 1 are made Friends and dino 0 eats a heart fruit
	# (they court and lay an egg; add --hatch to hatch it soon after).
	if _shot.has("breed") and not _shot.has("bred") and _shot.t > 0.5 and dinos.size() > 1:
		_shot["bred"] = true
		dinos[0].data.befriend(dinos[1].data, 40.0)
		dinos[1].data.fullness = 70.0
		dinos[0].data.fullness = 50.0
		dinos[0].data.rest = 80.0
		dinos[1].data.rest = 80.0
		Game.add_fruit("heart")
		dinos[0].feed("heart")
	if _shot.has("breed") and _shot.has("hatch") and not _shot.has("hatched") and Game.eggs.any(func(e): return e.has("parents")):
		_shot["hatched"] = true
		for e in Game.eggs:
			if e.has("parents"):
				e.left = 2.0
				print("bred egg: ", e)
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
		if _shot.has("page"):   # --page=about|wear|home: open that page of the card
			hud.card._show_page(String(_shot.page))
	# --arrows (with --focus): click-focus a card button, then press → as a
	# player would; prints who's picked before and after.
	if _shot.has("arrows") and _shot.has("focused") and not _shot.has("arrowed") and _shot.t > 1.2:
		_shot["arrowed"] = true
		var btn: Button = null
		for b in hud.card.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and b.focus_mode == Control.FOCUS_ALL:
				btn = b
				break
		if btn:
			btn.grab_focus()
		print("arrows: before ", chosen.data.name, " | button holding the keyboard: ", btn.text if btn else "none")
		var k := InputEventKey.new()
		k.physical_keycode = KEY_RIGHT
		k.keycode = KEY_RIGHT
		k.pressed = true
		Input.parse_input_event(k)
	if _shot.has("arrowed") and not _shot.has("arrowed2") and _shot.t > 1.8:
		_shot["arrowed2"] = true
		print("arrows: after ", chosen.data.name)
	if _shot.has("turn") and _shot.t < 0.6:
		for d in dinos:
			d.set_meta("test_turn", deg_to_rad(float(_shot.turn)))
	if _shot.has("about") and _shot.t > 0.9 and not _shot.has("abouted"):
		_shot["abouted"] = true
		hud.card._show_page(String(_shot.get("page", "about")))
	# --dragon=LOOK[,N]: dino 0 has had N (10) dragonfruit; LOOK pitaya, golden,
	# moon or "mix"; --dragon2 dino 1; --feeddragon=LOOK: it eats one (needs --dragon's save).
	for di in [["dragon", 0], ["dragon2", 1]]:
		if _shot.has(di[0]) and not _shot.has(di[0] + "ed") and _shot.t > 0.15 and dinos.size() > di[1]:
			_shot[di[0] + "ed"] = true
			var da: PackedStringArray = String(_shot[di[0]]).split(",")
			var dd: Dino = dinos[di[1]]
			var looks := ["moon", "golden", "pitaya", "golden"]
			dd.data.dragon = {"n": 0}
			for i in (int(da[1]) if da.size() > 1 else 10):
				dd.data.eat_dragonfruit(da[0] if da[0] != "mix" else "pitaya")
			if da[0] == "mix":
				for i in 4:
					dd.data.dragon[Tune.DRAGON.PARTS[i]] = looks[i]
			dd.dress()
			dd.apply_colors()
			dd.apply_size()
			print("dragon: ", dd.data.dragon, " ", dd.data.dragon_words())
	if _shot.has("feeddragon") and not _shot.has("feddragon") and _shot.t > 0.8:
		_shot["feddragon"] = true
		dinos[0].data.fullness = 20.0
		for k in ["pitaya", "golden", "moon"]:
			Game.add_fruit("dragon_" + k, 4)
		Game.message.connect(func(m): print("say: ", m))
		dinos[0].feed("dragon_" + String(_shot.feeddragon))
	# --dye=N: dino 0 eats N red dye fruit at once (--dyecolor=blue for another);
	# --quirk=burp|fidget|hiccups|sneeze|shimmer|zoomies|tummy forces that quirk.
	if _shot.has("dye") and not _shot.has("dyed") and _shot.t > 0.5 and dinos.size() > 0:
		_shot["dyed"] = true
		var d0: Dino = dinos[0]
		Game.message.connect(func(m): print("say: ", m))
		print("color before: ", d0.data.color)
		for i in int(_shot.dye):
			d0.data.dye_with(String(_shot.get("dyecolor", "red")))
		d0.apply_colors()
		print("color after: ", d0.data.color, " buzz ", d0.data.dye_buzz, " tier ", d0.data.dye_tier())
		Game.add_fruit("dye_blue", 5)
		Game.add_fruit("dye_yellow", 5)
	if _shot.has("quirk") and _shot.has("dyed") and not _shot.has("quirked") and _shot.t > 1.0:
		_shot["quirked"] = true
		dinos[0].dye_quirk(dinos[0].data.dye_tier(), String(_shot.quirk))

	if _shot.has("quirked") and _shot.quirk == "tummy" and not _shot.has("tried") and _shot.t > 6.0:
		_shot["tried"] = true
		dinos[0].data.fullness = 20.0
		dinos[0].feed("dye_blue")
	if _shot.has("quirked") and fmod(_shot.t, 2.0) < get_process_delta_time():
		print("t=%.0f action=%s rest=%.0f" % [_shot.t, dinos[0].action, dinos[0].data.rest])
	# --garage[=N]: Dino Storage (with N dinos of all kinds parked in it).
	if _shot.has("garage") and not _shot.has("garaged") and _shot.t > 0.5:
		_shot["garaged"] = true
		for i in int(_shot.garage) if _shot.garage is String else 0:
			var kinds := ["triceratops", "flyno", "run_dino", "swim_dino", "blob"]
			var pd := DinoData.hatch(kinds[i % 5], Eggs.tint(Tune.COLORS.values()[(i * 3 + 1) % Tune.COLORS.size()].hex), ["Bean", "Sprout", "Pebble", "Mochi", "Bloop", "Tater", "Nibs", "Pudding"][i % 8])
			for st in Tune.STATS:
				pd.stats[st] = 40 + (i * 397 + st.length() * 211) % 1500
			Game.box.append(pd)
		open_storage()
	# …--lift[=short]: and the picked one's brought out.
	if _shot.has("lift") and garage and not garage.lift and not _shot.has("lifted") and _shot.t > 2.0:
		_shot["lifted"] = true
		Game.hole["lifted"] = str(_shot.lift) == "short"
		garage.bring_out()
	# --wardrobe[=head|face|neck|body|back|dragon]: dino 0's wardrobe (--wear=… gives it things).
	if _shot.has("wardrobe") and not _shot.has("robed") and _shot.t > 0.5:
		_shot["robed"] = true
		focus_dino(dinos[0])
		open_wardrobe(String(_shot.wardrobe))
	# --shop[=eggs|treats|wear|use|decor]: into the shop.
	if _shot.has("shop") and not _shot.has("shopped") and _shot.t > 0.5:
		_shot["shopped"] = true
		open_shop(_shot.shop if _shot.shop is String and _shot.shop != "" and _shot.shop != "1" else "")
	# --found=all|some[,old]: that much is in the scrapbook already (old: not new any more).
	if _shot.has("found") and not _shot.has("found_it"):
		_shot["found_it"] = true
		var ids := Book.KINDS + Book.RIVALS.map(func(r): return "rival_" + r)
		for k in Book.KINDS:
			ids.append_array(Book.TURNS.map(func(t): return "%s_%s" % [k, t]))
		for pl in Book.PLANTS:
			ids.append_array(Book.stages(pl).map(func(st): return Book.sticker(pl, st)))
		for f in DirAccess.get_files_at(Book.dir()):   # (and every photo earlier tests took)
			if f.ends_with(".webp") and Game.book.photos.size() < Tune.BOOK.PHOTOS:
				Game.book.photos.append({"pic": f, "what": "tree", "say": "A day with %s" % dinos[0].data.name, "when": Book.today(), "at": 0.0})
		for i in ids.size():
			if String(_shot.found).begins_with("all") or (i * 7) % 5 < 3:
				Game.book.got[ids[i]] = {"who": dinos[i % dinos.size()].data.name, "id": "", "when": Book.today()}
				if not String(_shot.found).ends_with("old"):
					Game.book["new"].append(ids[i])
	# --scrapbook[=dinos|rivals|garden|memories[,page]]: into the scrapbook.
	if _shot.has("scrapbook") and not _shot.has("scrapped") and _shot.t > float(_shot.get("bookat", 0.5)):
		_shot["scrapped"] = true
		var q := String(_shot.scrapbook).split(",") if _shot.scrapbook is String and _shot.scrapbook != "1" else PackedStringArray([""])
		open_scrapbook(q[0], int(q[1]) if q.size() > 1 else 0)
	# --hour=H: the garden's time of day is H o'clock (e.g. 21.5).
	if _shot.has("hour") and Daylight.test_hour != float(_shot.hour):
		Daylight.test_hour = float(_shot.hour)
		daylight.apply(Daylight.test_hour)
	# --echo=card,N: dino 0 drew this card (upright) in N earlier lives and this one.
	if _shot.has("echo") and not _shot.has("echoed") and dinos.size() > 0:
		_shot["echoed"] = true
		var a := String(_shot.echo).split(",")
		var d0: DinoData = dinos[0].data
		for i in int(a[1]):
			d0.fortunes.append({"card": a[0], "reversed": false, "life": i + 1})
		d0.lives = int(a[1]) + 1
		d0.receive_fortune(a[0], false)
		print("echoes ", d0.echoes(), " exp run x", d0.exp_mult("run"), " hunger x", d0.drain_mult("fullness"), " coins x", d0.coins_mult())
	# --bramble: dino 0 becomes Bramble (grown; --bramble=baby for the Beginner one).
	if _shot.has("bramble") and not _shot.has("brambled") and _shot.t > 0.2 and dinos.size() > 0:
		_shot["brambled"] = true
		var b := Cups.bramble(str(_shot.bramble) == "baby")
		var d0: Dino = dinos[0]
		for k in ["name", "species", "color", "tummy", "frown", "accessories", "baby", "grow", "build", "late_training"]:
			d0.data.set(k, b.get(k))
		d0._build_model()
	# --lean=run:1 or swim:.5,power:.5: dino 0 (or --focus) is a triceratops (or --evolving=blob, swim_dino, run_dino or flyno) that
	# far into its second evolution, old enough for all of it to show.
	if _shot.has("lean") and not _shot.has("leaned") and _shot.t > 0.2 and dinos.size() > 0:
		_shot["leaned"] = true
		var who: Dino = dinos[int(_shot.get("focus", 0))]
		who.data.species = String(_shot.get("evolving", "triceratops"))
		who.data.baby = false
		who.data.age_min = maxf(who.data.age_min, 2.0 * Game.year_min)
		who.data.birthdays = 2
		for q in String(_shot.lean).split(",", false):
			who.data.align[q.get_slice(":", 0)] = float(q.get_slice(":", 1))
		who._build_model()
	# --tools: you have the shovel and the watering can.
	if _shot.has("tools") and not Game.has_tool("shovel"):
		Game.unlocks.append_array(Tune.TOOLS.ORDER)
	# --unlock: everything the rivals open is in the shop.
	if _shot.has("unlock") and not Game.unlocks.has("bandana_dots"):
		for id in Tune.CUPS.CAST:
			Game.unlocks.append_array(Tune.CUPS.CAST[id].opens.values())

	# --game=star|fish|balloon|boulder: plays it with the first (or --focus) dino (--auto steers).
	if _shot.has("game") and not _shot.has("gamed") and _shot.t > 0.5:
		_shot["gamed"] = true
		var who: Dino = dinos[int(_shot.get("focus", 0))]
		who.data.change("rest", 100.0)
		who.data.change("fullness", 100.0)
		Minigame.begin(self, who, String(_shot.game))
	if _shot.has("tray") and not _shot.has("opened") and _shot.t > 0.5:
		_shot["opened"] = true
		hud.toggle_tray(_shot.tray)
	# --wheel=food[,N]: the round menu, pointing at slice N. --plaza=stadium|colosseum[,LEVEL_EVENT].
	if _shot.has("wheel") and not _shot.has("wheeled") and _shot.t > 0.7:
		_shot["wheeled"] = true
		var wa := String(_shot.wheel).split(",")
		if wa[0] == "food":
			for ff in ["apple", "peach", "blueberry", "raspberry", "heart", "hugeApple", "dye_blue", "dragon_pitaya", "dragon_golden", "dragon_moon"]:
				Game.add_fruit(ff, 3)
			chosen.data.fullness = 40.0
		hud.open_wheel(wa[0])
		if wa.size() > 1:
			hud.wheel._point_at(int(wa[1]))
	if _shot.has("birthday") and not _shot.has("partied") and _shot.t > 0.6:   # --birthday
		_shot["partied"] = true
		for o in dinos:
			if o != dinos[0]:
				dinos[0].data.befriend(o.data, 100.0)
		dinos[0].data.age_min = Game.year_min * 3.01
		life.birthday(dinos[0])
	if _shot.has("endlife") and not _shot.has("ended") and _shot.t > 0.6:   # --endlife[=pass]
		_shot["ended"] = true
		life.end_of_life(dinos[0], "pass" if str(_shot.endlife) == "pass" else "reborn")
	if _shot.has("practice") and not _shot.has("practised") and _shot.t > 0.6:   # --practice=lap|swim|fly|power|spar
		_shot["practised"] = true
		practice.use(chosen, String(_shot.practice), true)
	if _shot.has("plaza") and not _shot.has("plazaed") and _shot.t > 0.5:
		_shot["plazaed"] = true
		var pa := String(_shot.plaza).split(",")
		open_plaza(pa[0], pa[1] if pa.size() > 1 else "")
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
	if _shot.has("oops"):   # --oops: every dino wears the >~< face, looking at you (--sulk: the sulky mouth)
		for d in dinos:
			d._oops = 1.0
			d.set_meta("test_turn", atan2(camera.global_position.x - d.position.x, camera.global_position.z - d.position.z))
	if _shot.has("sulk"):
		for d in dinos:
			d._sulk = 1.0
			d.set_meta("test_turn", atan2(camera.global_position.x - d.position.x, camera.global_position.z - d.position.z))
	if _shot.has("dance") and not _shot.has("danced") and _shot.t > 0.3:   # --dance: everyone dances to the boombox
		_shot["danced"] = true
		var bb := music_spot()
		for d in dinos:
			if bb:
				d.dance(bb)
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
	# --float[=N][,back|tummy]: the first N dinos float in the water.
	if _shot.has("float") and not _shot.has("floated") and _shot.t > 0.6:
		_shot["floated"] = true
		var fa := String(str(_shot.float)).split(",")
		while dinos.size() < int(fa[0]):
			var nd := DinoData.hatch(["run_dino", "flyno", "swim_dino", "blob"][dinos.size() % 4], ["#80a8a0", "#dea3b9", "#7797c9", "#d9c070", "#9a86c2"][dinos.size() % 5], "Pal %d" % dinos.size())
			Game.dinos.append(nd)
			_spawn(nd)
		for d in dinos.slice(0, maxi(1, int(fa[0]))):
			d.position = water_patch(d)
			d.float_about(true)
			d.patch = d.position
			if fa.size() > 1:
				d._on_back = fa[1] == "back"
	if _shot.has("island") and not _shot.has("sent") and _shot.t > 0.5:
		_shot["sent"] = true
		var to := Vector3(12.0, 0, -2.0)
		if _shot.island is String:   # --island=x,z: somewhere else across the water
			var xz := String(_shot.island).split(",")
			to = Vector3(float(xz[0]), 0, float(xz[1]))
		print("route: ", route(dinos[0].position, to))
		dinos[0].walk_to_test(to)
	# --bell: rings the temple garden's bell. --switch=id: goes to that garden.
	if _shot.has("bell") and not _shot.has("belled") and _shot.t > 0.8:
		_shot["belled"] = true
		Game.message.connect(func(m): print("say: ", m))
		var at := camera.unproject_position(_bell.global_position + Vector3(0, -0.5, 0))
		print("bell pick at ", at, ": ", _pick(at).kind)
		_tap(_pick(at))
	if _shot.has("switch") and Game.garden_id != String(_shot.switch) and _shot.t > 0.8 and not _shot.has("switched"):
		_shot["switched"] = true
		print("switching from ", Game.garden_id)
		Game.switch_garden(String(_shot.switch))
	# --heart: dino 0 eats a heart fruit (to see the hints).
	if _shot.has("heart") and not _shot.has("hearted") and _shot.t > 0.6 and dinos.size() > 0:
		_shot["hearted"] = true
		Game.message.connect(func(m): print("say: ", m))
		heart_fruit_eaten(dinos[0])
	# --homes: stores dino 0 in the Dino Box, brings it back out, moves dino 1
	# to the beach, tries to let the last one go, and prints what happened.
	if _shot.has("homes") and not _shot.has("homed") and _shot.t > 0.6 and dinos.size() > 1:
		_shot["homed"] = true
		var a: Dino = dinos[0]
		var b: Dino = dinos[1]
		Game.store_dino(a.data)
		send_away(a, "📦")
		print("stored: box=%d here=%d" % [Game.box.size(), Game.dinos.size()])
		Game.take_out(Game.box[0])
		bring_out(Game.dinos[-1], random_lawn_point(Vector3.ZERO), 0.0)
		print("brought out: box=%d here=%d scene=%d" % [Game.box.size(), Game.dinos.size(), dinos.size()])
		Game.move_dino(b.data, "beach")
		send_away(b, "👋")
		print("moved: here=%d beach=%d scene=%d" % [Game.dinos.size(), Game.gardens.beach.dinos.size(), dinos.size()])
		print("release ok: %s (total %d)" % [Game.release_dino(Game.dinos[0]) if Game.all_dino_count() > 1 else "skipped", Game.all_dino_count()])
		print("release last refused: %s" % (not Game.release_dino(Game.gardens.beach.dinos[0])))
	# --fortune: opens the Fortune Teller for dino 0 (=pick: and picks the first card; =about: then shows the About page).
	if _shot.has("fortune") and not _shot.has("told") and _shot.t > 0.6 and dinos.size() > 0:
		_shot["told"] = FortuneTent.open(hud, dinos[0])
	if _shot.get("fortune") is String and _shot.fortune in ["pick", "about"] and _shot.has("told") and not _shot.has("picked") and _shot.t > 1.4:
		_shot["picked"] = true
		var tent: FortuneTent = _shot.told
		tent._pick(tent._cards[0])
		print("fortune: ", dinos[0].data.fortune, " grades ", dinos[0].data.grades, " coins ", Game.coins)
	if _shot.has("picked") and _shot.fortune == "about" and not _shot.has("fortune_about") and _shot.t > 3.5:
		_shot["fortune_about"] = true   # --fortune=about: pick, close the tent, show the About page
		_shot.told.close()
		focus_dino(dinos[0])
		hud.card._show_page("about")
		print(hud.card._about(dinos[0].data).split("Favorite")[1].split("Friends")[0])
	# --together=play|share|bonk|snuggle: dinos 0 and 1 (made Good friends)
	# play tag, share a fruit, bump into each other, or nap side by side.
	if _shot.has("together") and not _shot.has("togethered") and _shot.t > 0.6 and dinos.size() > 1:
		_shot["togethered"] = true
		Game.message.connect(func(m): print("say: ", m))
		var a: Dino = dinos[0]
		var b: Dino = dinos[1]
		a.data.befriend(b.data, 70.0 - a.data.friendship(b.data))
		for d in [a, b]:
			d.data.rest = 80.0
			d.data.fullness = 70.0
		match String(_shot.together):
			"play":
				a.play_with(b)
			"share":
				b.data.fullness = 10.0
				_look_for_sharing()
			"bonk":
				b.position = a.position + Vector3(3.0, 0, 0)
				a.walk_to_test(b.position)
				b.walk_to_test(a.position)
			"snuggle":
				a.data.rest = 5.0
				b.data.rest = 40.0
				a.nap()
	# --huddle[=N]: N dinos (3) huddle, made friends first.
	if _shot.has("wish") and not _shot.has("wished") and _shot.t > 0.6:   # --wish=swim (or any other: Tune.WISHES.KINDS)
		_shot["wished"] = true
		var about := wishes._about(chosen, String(_shot.wish))
		wishes.give(chosen, {"id": String(_shot.wish), "day": Wishes.today(), "about": about if about != "-" else (dinos[-1].data.id if _shot.wish in ["pal", "miss"] else "apple"), "n": 0, "done": false})
	if _shot.has("huddle") and not _shot.has("huddled") and _shot.t > 0.6:
		_shot["huddled"] = true
		Game.message.connect(func(m): print("say: ", m))
		var many := maxi(3, int(_shot.huddle) if String(_shot.huddle).is_valid_int() else 3)
		while dinos.size() < many:
			var nd := DinoData.hatch(["run_dino", "flyno", "swim_dino", "blob"][dinos.size() % 4], ["#80a8a0", "#dea3b9", "#7797c9", "#d9c070", "#9a86c2"][dinos.size() % 5], "Pal %d" % dinos.size())
			nd.pos = Vector2(randf_range(-4, 4), randf_range(0, 4))
			Game.dinos.append(nd)
			_spawn(nd)
		for a in dinos:
			a.data.rest = 80.0
			a.data.fullness = 70.0
			for b in dinos:
				if a != b:
					a.data.befriend(b.data, 30.0 - a.data.friendship(b.data))
		huddle(dinos[0], huddle_pals(dinos[0], true))
	# --glowstorm: flicks the hover glow on every dino and drops fruit, fast
	# (to catch parts losing their colors).
	if _shot.has("glowstorm") and _shot.t > 0.5:
		for d in dinos:
			_set_glow(d, randf() < 0.5)
		if randf() < 0.3:
			drop_loose_fruit("apple", Vector3(randf_range(-3, 3), 0.5, randf_range(-2, 2)))
		if ground_fruit.size() > 6:
			var f: Node3D = ground_fruit.pop_front()
			f.queue_free()
		if _shot.t > float(_shot.wait) - 0.4:
			for d in dinos:
				_set_glow(d, false)
	# --decor=id,x,z;id,x,z sets decor straight down (e.g. lanterns).
	# --trip: dino 0 trips (the >~< face) and the others react.
	if _shot.has("trip") and not _shot.has("tripped") and _shot.t > 1.5 and not dinos.is_empty():
		_shot["tripped"] = true
		dinos[0].trip()
	# --nature=inspect|hide|close|lead|coax|prank|hog|welcome|peek: dino 0 (with 1 and 2) made that way, and doing it.
	if _shot.has("nature") and not _shot.has("natured") and _shot.t > 1.0:
		_shot["natured"] = true
		_nature_test(String(_shot.nature))
	# --bully: dino 0 (made bossy, and not getting along with dino 1) pushes dino 1 around.
	if _shot.has("bully") and not _shot.has("bullied") and _shot.t > 1.0 and dinos.size() > 1:
		_shot["bullied"] = true
		dinos[0].data.traits["bossy"] = 0.9
		dinos[0].data.befriend(dinos[1].data, -60.0 - dinos[0].data.friendship(dinos[1].data))
		dinos[1].position = dinos[0].position + Vector3(2.0, 0, 0.5)
		dinos[0].bully(dinos[1])
	# --workout: dinos 0 and 1 run on the first two treadmills (rivals: --rivals).
	if _shot.has("workout") and not _shot.has("worked") and _shot.t > 1.0 and dinos.size() > 1:
		_shot["worked"] = true
		var tms := decor.filter(func(dc): return dc.toy() == "run")
		if _shot.has("rivals"):
			dinos[0].data.befriend(dinos[1].data, -20.0 - dinos[0].data.friendship(dinos[1].data))
		for i in mini(2, tms.size()):
			dinos[i].run_treadmill(tms[i], true)
	# --bonkbell: dino 0 rings the temple's bell.
	if _shot.has("bonkbell") and not _shot.has("bonked_it") and _shot.t > 1.0 and _bell:
		_shot["bonked_it"] = true
		pastimes.bell(dinos[0])
	# --toy=ID: dino 0 plays with that toy (ball, trampoline, treadmill, sandcastle, scn_castle…; --decor adds one).
	if _shot.has("toy") and not _shot.has("toyed") and _shot.t > 1.0 and not dinos.is_empty():
		_shot["toyed"] = true
		for dc in decor:
			if dc.entry.id == _shot.toy:
				dinos[0].play_with_toy(dc, true)
				break
	# --tend[=social|curious|playful|shy|brave|bossy]: dino 0 looks after the nearest growing plant, that way.
	if _shot.has("tend") and not _shot.has("tended") and _shot.t > 1.0 and care.nearest(dinos[0]):
		_shot["tended"] = true
		care.tend(dinos[0], care.nearest(dinos[0]), true)
	if _shot.has("decor") and not _shot.has("decored"):
		_shot["decored"] = true
		for one in String(_shot.decor).split(";"):
			var a := one.split(",")
			var e := {"id": Plant.id_of(a[0]), "x": float(a[1]), "z": float(a[2]), "rot": 0.0}
			if ":" in a[0]:   # (a plant that's still growing: apple_tree:sprout)
				for s in Tune.PLANT_STAGES[Tune.DECOR[e.id].plant]:
					if s.id == a[0].get_slice(":", 1):
						e["age"] = s.from
			Game.decor.append(e)
			_add_item(e)
	if _shot.has("place") and not _shot.has("placed") and _shot.t > 0.5:
		_shot["placed"] = true
		start_placing({"id": _shot.place})
		_place_follow(get_viewport().get_visible_rect().size * Vector2(0.62, 0.62))
		if _shot.has("spin"):   # --spin=DEG: turned while placing
			turn_item(_placing.node, deg_to_rad(float(_shot.spin)))
	if _shot.has("hover") and _shot.t > 0.8:
		# Testing: --hover=dino|plant|decor|fruit points at the first one.
		var target: Node3D = null
		match String(_shot.hover):
			"dino": target = dinos[0]
			"plant": target = plants[0]
			"decor": target = items().filter(func(x): return x is Decor)[0]
			"fruit": target = ground_fruit[0] if not ground_fruit.is_empty() else null
		if target:
			_update_hover(camera.unproject_position(target.global_position + Vector3(0, 0.5, 0)))
	if _shot.has("colors") and not _shot.has("colored"):
		# Testing: --colors=#f6d3ea,#eeebe4 gives the dinos these colors (put --species along with it to see them).
		_shot["colored"] = true
		var hues: PackedStringArray = String(_shot.colors).split(",")
		for i in mini(hues.size(), dinos.size()):
			dinos[i].data.color = hues[i]
			dinos[i].data.tummy = ""
			dinos[i]._build_model()
	if _shot.has("species") and not _shot.has("speciesed"):
		# Testing: --species=run_dino,swim_dino turns the dinos into these.
		_shot["speciesed"] = true
		var list: PackedStringArray = String(_shot.species).split(",")
		for i in mini(list.size(), dinos.size()):
			dinos[i].data.species = list[i]
			dinos[i]._build_model()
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
		var to := camera.unproject_position(GardenMap.pond_center())
		_mouse(from, true)
		if str(_shot.carry) == "hold":   # --carry=hold: hold still first (a long pet), then drag
			await get_tree().create_timer(Tune.TOUCH.HOLD_MS / 1000.0 + 0.4).timeout
			print("carry: before moving: ", _touch.get("mode"))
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


## (Testing, --nature.)
func _nature_test(what: String) -> void:
	var be := func(i: int, t: String, v := 0.85) -> void:
		for k in dinos[i].data.traits:
			dinos[i].data.traits[k] = 0.25
		dinos[i].data.traits[t] = v
	for a in dinos:
		a.data.rest = 90.0
		a.data.fullness = 80.0
		for b in dinos:
			if a != b:
				a.data.friends[b.data.id] = 40.0
	match what:
		"inspect":
			be.call(0, "curious")
			nature.inspect(dinos[0], nature._something(dinos[0].position, 14.0))
		"hide":
			be.call(0, "shy")
			be.call(1, "brave")
			nature.hide(dinos[0], dinos[0].position + Vector3(1.5, 0, 1.0))
		"close":
			be.call(0, "shy")
			nature.keep_close(dinos[0], dinos[1])
		"lead":
			be.call(0, "brave")
			nature.lead(dinos[0], dinos.slice(1, 3))
		"coax":
			be.call(0, "brave")
			be.call(1, "shy")
			nature.coax(dinos[0], dinos[1], nature._something(dinos[1].position, 12.0, 3.0))
		"prank":
			be.call(0, "playful")
			be.call(1, "playful")
			dinos[2].cancel()
			nature.prank(dinos[0], dinos[1], dinos[2])
		"hog":
			be.call(0, "bossy")
			be.call(1, "brave")
			dinos[0].data.befriend(dinos[1].data, -35.0)
			var nests := decor.filter(func(dc): return dc.info.get("use", "") == "nap")
			nature.hog(dinos[0], nests[0] if not nests.is_empty() else plants[0])
		"welcome":
			be.call(0, "social")
			be.call(1, "shy")
			dinos[1].data.bond = 90.0
			nature.welcome(true)
		"peek":
			be.call(0, "shy")
			dinos[0].data.bond = 20.0
			nature.welcome(true)
