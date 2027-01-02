class_name Dino
extends Node3D
## One dino in the garden: its 3D model (recolored with its colors), its
## little animations (walking legs, wagging tail, blinking, flapping), and
## what it does on its own (wander, nap, raid fruit, take dips) or when asked
## (eat, play, paddle, fly).
##
## Actions are "jobs": short async scripts. Starting a new one cancels the
## old one cleanly (each await checks it's still the current job), like the
## prototype's cancelable scenario scripts.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal walk_done(ok: bool)

const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]
const WING_STAGES := ["nub", "small", "medium", "big"]
const HINTS := ["power", "run", "swim", "fly"]

var data: DinoData
var garden: Node                       # the garden (garden.gd)
var action := "idle"                   # what it's doing: idle, walk, eat, sleep, paddle, carried, bash, play, fly...
var selected := false:
	set(v):
		selected = v
		if _ring:
			_ring.visible = v

var _pivot: Node3D                     # holds the model; hops, lifting and tilting happen here
var _model: Node3D
var _parts := {}
var _rest := {}                        # each part's resting transform (after shaping)
var _base_rest := {}                   # ...as the model has it
var _body_mesh: MeshInstance3D
var _dragon: Dragon                    # the dragon parts it has grown (dragonfruit), on its model
var _next_smoke := 0.0                 # when it might next hiccup smoke or sneeze a flame
var _wings: Array[String] = []         # the wing parts shown now
var _shape := {}                       # hint shapes shown now (power, run, swim, fly)
var _curl_own: Dictionary = Tune.CURL     # (…before it grew, a blob: Grown.curl)
var _grown := 0.0                         # how far it's stretched out into a grown blob now (DinoData.grown)
var _moved := {}                          # …and how far that has moved each part
var _curl_cfg: Dictionary = Tune.CURL     # its species' sleepy curl (Tune.CURL + Tune.SPECIES curl)
var _evo := {}                         # its second evolution as it shows now (DinoData.leaning; evolved.gd)
var _evo_goal := {}                    # …and what it's slowly changing into
var _evo_look := 0.0                   # s till it looks again
var _curl_evo := -1.0                  # the curl it's set for
var _shape_lift := 0.0                 # longer or shorter legs raise or lower the body
var _cocoon: MeshInstance3D
var _size_tick := 0.0
var _skin: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _shadow: MeshInstance3D           # the soft shadow under its feet
var _streaming := 0.0                  # how much a cape streams out behind it
var _gear: Array[MeshInstance3D] = []  # its accessory meshes (shown when worn)
var _zzz: Label3D
var _heart_amt := 0.0                  # 0: the tail ball, 1: popped into a heart
var _love_at := 8.0                    # a very happy dino's next spontaneous heart
var _love := 0.0                       # seconds of spontaneous heart left
var _ball_size := 1.0
var _nest: Decor                       # the cozy nest it's napping in (or heading for)
var _held_fruit: Node3D
var snuggle_with: Dino                 # the friend it's napping beside

var _job := 0
var _t := 0.0
var _next_think := 1.0
var _path: Array[Vector3] = []
var _speed := 1.0
var _style := 0.0                     # which running style it's in (Gait): its best when hurrying, a stroll otherwise
var _dust_t := 0.0
var _deep := 0.0                      # how much it's really swimming (not wading out over the bank)
var _walking := false
var _stride := 0.0
var _headway := 0.0                    # how far it still had to go at the last check (stuck in traffic?)
var _stuck_s := 0.0
var _squeeze := 0.0                    # seconds left of slipping past others (Tune.PERSONAL_SPACE)
var _leg_amp := 0.0
var _face := 0.0
var _face_goal := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _happy := 0.0                      # seconds of happy face + fast wag left
var _flash := 0.0
var _flap := 0.0                       # seconds of wing flapping left
var _hop_y := 0.0
var _hop_v := 0.0
var _lift := 0.0                       # carried: how high it dangles
var _lift_goal := 0.0
var _slept := 0.0                      # Rest it's slept back in a nest, this nap
var _wade := 0.0                       # 0 on land, 1 swimming
var _wade_goal := 0.0
var patch := Vector3.INF              # its own bit of the pond, while it's in there (garden.water_patch)
var _lane := INF                      # where on its way round the pond it's swimming (an angle)
var _float := 0.0                     # 0 to 1: lying back in the water, not swimming
var _wet_ink := 0                     # which way its lines are set (_ink_water)
var _on_back := false                 # …toes up
var _back := 0.0
var lulled := false                    # asleep in someone's arms (player/girl.gd)
var _handy := false                    # eating out of someone's hand (or it was, last)
var snug := false                      # held close in them: no dangling legs or wild wagging
var _curl := 0.0                       # 0 standing, 1 curled up asleep
var _nod := 0.0                        # bite nod
# Eating (Tune.EATING): head down to the grass, or fruit held in its hands.
var _eat_cfg: Dictionary = Tune.EATING.POSE
var _swing_cfg: Dictionary = Tune.HEAD_SWING
var _munch := 0.0                      # 0 standing … 1 head right down
var _munch_goal := 0.0
var _bite_t := 9.0                     # seconds since the last bite (it lifts its head to chew)
var _hold := 0.0                       # arms up, holding something (dinos with hands)
var _hold_goal := 0.0
var _stoop := 0.0                      # leaning down to pick something up
var _stoop_goal := 0.0
var _head := 0.0                       # the head's angle on the neck now (+ = nose down)
var _head_shown := 0.0
var _butt_t := 9.0                     # seconds into a head-swing bonk (practice bouts)
var _bow := 0.0                        # the chest's bow now
var _next_fruit := ""                  # what it eats after this one (you offered it while it was munching)
var _by_hand := false                  # eating out of somebody's hand
var _fruit_in := ""                    # where the held fruit is: "mouth", "hands" or "grass"
var _shake_no := 0.0                   # shaking its head "no thanks"
var _lunge := 0.0                      # bashing a tree
var _fade := 0.0
var _groove := 0.0                     # 0 still, 1 dancing to the music (eased)
var _perch := 0.0                      # standing up on something (a trampoline's mat, a treadmill's belt)
var _perch_goal := 0.0
var _pose := {}                          # a pose it's holding (strike): how much of each, now…
var _pose_goal := {}                   # …and what it's going to
var _statue := false                   # holding it perfectly still
var _head_goal_up := 0.0               # looking straight up (0 to 1)
var _head_up := 0.0
var _run_in_place := false             # on a treadmill: legs going, not moving
var _toy: Decor                        # the trampoline or treadmill it's using
var _last_beat := 0
var _oops := 0.0                       # seconds of the >~< face (tripped)
var _sulk := 0.0                       # seconds of sulking (droopy, a wobbly mouth)
var _dash := 0.0                       # boosting in a minigame: leaning into it (0 to 1)
var _twirl := 0.0                      # a dance spin (1 → 0)
var _idle_s := 0.0                     # seconds it's only idled or wandered (bored())
var _last_bully := -999.0
var _lonely := 0.0                     # minutes gone by without any love
var _cower := 0.0                      # making itself small: hiding, or tiptoeing (nature.gd)
var _cower_goal := 0.0
var _crouch := 0.0                     # chest down, behind up and wiggling: about to pounce, or "throw it!" (play.gd)
var _crouch_goal := 0.0
var _going_to := Vector3.ZERO          # where it's hurrying, after a friend it wants to see
var _seeing = null                     # that friend, who stays in the picture when you're zoomed in (`sees`)
var _seeing_until := 0.0
var _tilt := 0.0                       # leaning to one side: "what now?"
var _tilt_goal := 0.0
var _spring := 0.0                     # how high it is in a leap
var _air := 0.0                        # stretched out in a leap (0 to 1)…
var _air_k := 0.0                      # …and how far through it
var _leaping := false


func setup(d: DinoData, g: Node) -> void:
	data = d
	garden = g
	name = "Dino_" + d.name
	position = Vector3(d.pos.x, 0, d.pos.y)
	_face = randf_range(-0.8, 0.8)
	_face_goal = _face
	rotation.y = _face

	_pivot = Node3D.new()
	add_child(_pivot)
	_build_model()

	# Picking: taps, holds and drags find the dino through this.
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5   # (a good bit bigger than it is: easy to tap on a phone)
	shape.shape = sphere
	shape.position = Vector3(0, 0.42, 0.0)
	body.add_child(shape)
	add_child(body)

	# The gold ring round the chosen dino's feet.
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	_ring.mesh = torus
	_ring.scale = Vector3(1, 0.15, 1)
	_ring.position.y = 0.02
	_ring.material_override = Look.flat(Color("#f2cd4a"))
	_ring.visible = false
	_ring.layers = Snaps.HIDDEN   # (it isn't in photos)
	_ring.set_meta("no_glow", true)
	add_child(_ring)
	_shadow = Look.contact_shadow(Tune.SHADOW.DINO)
	add_child(_shadow)

	_zzz = _label("z Z z", Color("#5a6fb0"), 30)
	_zzz.position = Vector3(0.12, 1.0, 0)
	_zzz.visible = false
	add_child(_zzz)
	if d.cocoon_left > 0.0:
		_enter_cocoon()
	elif d.asleep:
		action = "sleep"
		_curl = 1.0


## Loads its species' model and dresses it (again after evolving).
func _build_model() -> void:
	if _model:
		_model.queue_free()
	_parts.clear()
	_rest.clear()
	_base_rest.clear()
	_skin.clear()
	_wet_ink = 0
	_model = load("res://models/%s.glb" % model_name(data)).instantiate()
	_pivot.add_child(_model)
	for node in _model.find_children("*", "Node3D", true, false):
		_parts[node.name] = node
		_rest[node.name] = node.transform
		_base_rest[node.name] = node.transform
	_body_mesh = _parts.get("Body") as MeshInstance3D
	_grown = data.grown()
	_measure_footprint()
	_curl_cfg = Tune.CURL.duplicate()
	_curl_cfg.merge(Tune.SPECIES.get(data.species, {}).get("curl", {}), true)
	_curl_own = _curl_cfg
	_grown = data.grown()
	_evo = data.leaning()
	_evo_goal = _evo
	_moved = {}
	if data.species == "blob":
		_curl_cfg = Grown.curl(_curl_own, _grown)
	var sp: Dictionary = Tune.SPECIES.get(data.species, {})
	_swing_cfg = Tune.HEAD_SWING.duplicate()
	_swing_cfg.merge(sp.get("swing", {}), true)
	_eat_cfg = Tune.EATING.POSE.duplicate()
	_eat_cfg.merge(sp.get("eat", {}), true)
	_head_shown = 0.0
	for mi in Look.meshes(_model):
		if mi.name.begins_with("Acc_"):
			continue
		if mi.name.begins_with("Eye") or mi.name == "Frown" or mi.name.begins_with("Squint") or mi.name == "Wobble":
			mi.material_override = Look.eye()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (inside the head's own shadow anyway)
		elif mi.name.begins_with("Plain"):
			mi.material_override = Look.scenery(0.0)
		else:
			mi.material_override = Look.skin()
			_skin.append(mi)
		Look.fine_line(mi)
	if _parts.has("Frown"):   # Bramble's little frown (only his)
		_parts["Frown"].visible = data.frown
	if _parts.has("Plain_Plaster"):   # (and the plaster on his horn)
		_parts["Plain_Plaster"].visible = data.frown
	for n in ["SquintL", "SquintR", "Wobble"]:   # the >~< face, hidden till it trips
		if _parts.has(n):
			_parts[n].visible = false
	_look_on = DinoFace.fit(_model, _parts, [_rest, _base_rest], data, _set_part)
	if _parts.has("TailHeart"):
		_parts["TailHeart"].visible = false
	dress()
	apply_colors()
	apply_size()
	if _fade > 0.0:
		var f := _fade
		_fade = -1.0
		set_fade(f)


## The body's size seen from above (at scale 1), for keeping dinos from
## walking into each other: half its width and where it reaches front and back.
var _foot_half_w := 0.45
var _foot_front := 0.8
var _foot_back := -0.6

func _measure_footprint() -> void:
	if not _body_mesh or not _body_mesh.mesh:
		return
	var box: AABB = _body_mesh.transform * _body_mesh.mesh.get_aabb()
	_foot_half_w = box.size.x * 0.5
	_foot_front = box.end.z
	_foot_back = box.position.z
	if _evolves():   # (that box has room for all its other shapes)
		var reach := Evolved.box(data.species, _evo, _grown if data.species == "blob" else 1.0)
		_foot_half_w = reach[0]
		_foot_front = reach[1]
		_foot_back = reach[2]


## Its personal space: two circles along its body (chest and rump), as
## [center, radius] pairs in garden space (Tune.PERSONAL_SPACE).
func footprint() -> Array:
	var s: float = _model.scale.x
	var r: float = _foot_half_w * s * Tune.PERSONAL_SPACE.WIDTH
	var fwd := Vector3(sin(_face), 0, cos(_face))
	var front: float = maxf(_foot_front * s - r, 0.0)
	var back: float = minf(_foot_back * s + r, 0.0)
	return [[position + fwd * front, r], [position + fwd * back, r]]


## Can it be nudged aside? 0: not at all (carried, flying), a little when
## settled (asleep, eating, bashing), 1: freely.
func give() -> float:
	if action in ["carried", "fly", "cocoon", "bounce", "treadmill", "minigame", "huddle", "practice", "spar", "party", "pastime", "tend"] or _lift > 0.3 or _hop_y > 0.6:
		return 0.0
	if is_asleep() or action in ["eat", "bash", "court", "ache"]:
		return Tune.PERSONAL_SPACE.SETTLED_GIVE
	return 1.0


## Which 3D model a dino wears (Tune.SPECIES' model).
static func model_name(d: DinoData) -> String:
	if d.look != "":
		return Tune.LOOKS[d.look].model
	var sp: Dictionary = Tune.SPECIES.get(d.species, Tune.SPECIES.blob)
	return sp.get("model", d.species)


func _label(text: String, color: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.title_font()
	l.modulate = Color.WHITE
	l.outline_modulate = Ui.INK
	l.outline_size = 20
	l.font_size = size
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	return l


## Puts on what it's wearing (data.accessories), hides the rest.
## (Its dragon parts go on here too, and take the body's shapes like gear.)
## A party hat for a birthday, over whatever it wears on its head.
var _hat_on := ""

func party_hat(on: bool) -> void:
	var to: String = "party_hat:" + ["red", "blue", "yellow", "pink", "purple", "teal"][absi(hash(data.id)) % 6] if on else ""
	if to != _hat_on:
		_hat_on = to
		dress()
		apply_size()   # (its dragon wings are new ones: as big as they'd grown)


func dress() -> void:
	var worn := data.accessories.duplicate()
	if _hat_on != "":
		worn["head"] = _hat_on
	_gear = Gear.dress(_model, worn, model_name(data), Tune.SPECIES.get(data.species, {}).get("model", data.species))
	if _dragon or not data.dragon.is_empty():
		_dragon = Dragon.fit(_model, _parts, [_base_rest, _rest], data)
		_gear.append_array(_dragon.keyed)
		_skin.assign(_skin.filter(func(m): return is_instance_valid(m) and not m.has_meta("dragon")) + _dragon.skins)
		Look.paint(_dragon.skins, data)   # (new each time: unpainted, the wings' bones were a sea green)
		if _fade > 0.0:
			var f := _fade
			_fade = -1.0
			set_fade(f)
	_gear.append_array(Evolved.on_body(_parts))   # (the scales on its frill, or a crest, follow the head like a hat)
	Evolved.make_room(_parts, worn, data)
	_gear.append_array(Gear.chest(_parts, worn))
	Gear.set_shape(_gear, "curl", _curl)
	Gear.nap(_gear, _curl)
	if data.species == "blob":
		Gear.grow(_gear, _grown, _curl, _curl_cfg)
	if _shape:
		for k in _shape:
			Gear.set_shape(_gear, k, _shape[k])


## Tucks a dragon part away, or brings it back.
func toggle_dragon(part: String) -> void:
	if part in data.dragon_off:
		data.dragon_off.erase(part)
	else:
		data.dragon_off.append(part)
	Sfx.play("pop")
	dress()
	apply_colors()
	apply_size()
	Game.save_game()


## Wears an owned accessory (in its slot), or takes it off if already worn.
func wear(it: String) -> void:
	var slot := Gear.slot_of(it)
	if data.accessories.get(slot, "") == it:
		data.accessories.erase(slot)
	else:
		data.accessories[slot] = it
		Wishes.did(data, "dress")
		_love = 1.5
		Sfx.play("pet")
	dress()
	apply_colors()
	apply_size()
	Game.save_game()


func apply_colors() -> void:
	Look.paint(_skin, data)


## Size, wings and body shape: babies are smaller; wings show the stage its
## Fly has reached; hint shapes lean the body toward an evolution.
func apply_size() -> void:
	var sp: Dictionary = Tune.SPECIES.get(data.species, {})
	_model.scale = Vector3.ONE * sp.get("scale", 1.0) * data.size() * lerpf(1.0, Tune.GROWN.HEAD, _grown)
	_shape = data.shape_weights()
	var power: float = _shape.get("power", 0.0)
	var run: float = _shape.get("run", 0.0)
	var swim: float = _shape.get("swim", 0.0)
	var fly: float = _shape.get("fly", 0.0)
	if _body_mesh and _body_mesh.mesh and _body_mesh.mesh.get_blend_shape_count() > 0:
		for k in HINTS:
			var i := _body_mesh.find_blend_shape_by_name(k)
			if i >= 0:
				Look.shape(_body_mesh, i, _shape.get(k, 0.0))
			Gear.set_shape(_gear, k, _shape.get(k, 0.0))
	# Legs: long for runners, stubby flippers for swimmers, thick for power.
	var thick := 1.0 + 0.22 * power + 0.3 * swim
	var leg_scale := Vector3(thick, 1.0 + 0.45 * run - 0.3 * swim, thick)
	for leg in LEGS:
		_reshape(leg, leg_scale)
	_shape_lift = 0.3 * (0.45 * run - 0.3 * swim)
	# Tail: longer for runners, a wide flat paddle for swimmers.
	_reshape("Tail", Vector3(1.0 + 0.4 * swim + 0.12 * power, 1.0 - 0.25 * swim, 1.0 + 0.3 * run))
	# Wings: the stage its Fly has reached (or the species' fixed wings).
	var stage: String
	var wing: float
	if sp.has("fixed_wings"):
		stage = sp.fixed_wings
		var g: Array = Tune.WINGS.FIXED_GROWTH
		wing = lerpf(g[0], g[1], clampf(float(data.stats.get("fly", 0)) / g[2], 0.0, 1.0))
	else:
		stage = data.wing_stage()[0]
		wing = 1.0 + 0.35 * fly
	_wings.clear()
	for side in ["L", "R"]:
		for st in WING_STAGES:
			var n := "Wing%s_%s" % [side, st]
			if not _parts.has(n):
				continue
			_parts[n].visible = st == stage
			if st == stage:
				var grown := 1.0 if sp.has("fixed_wings") else data.grow_wing(_parts[n])
				_reshape(n, Vector3.ONE * wing * grown)
				_wings.append(n)
	if _dragon and _dragon.wings:   # dragon wings instead
		for n in _wings:
			_parts[n].visible = false
		_wings.assign(["WingL_dragon", "WingR_dragon"])
		for n in _wings:
			_reshape(n, Vector3.ONE * _dragon.wing_size)
	if data.species == "blob":
		_show_grown()
	if _evolves():
		_show_evolved()


## Does its model have second evolutions?
func _evolves() -> bool:
	return Evolved.on(_parts)


## A triceratops, a blob, a swim dino or a run dino, as far as it leans toward each stat (Tune.LEANING): its skin, its parts,
## what it wears, and how it bends down to eat and curls up. (A blob's goes on top of being grown.)
func _show_evolved() -> void:
	var who := data.species
	var blob := who == "blob"
	var so_far := _moved if blob else {}
	_moved = Evolved.place(who, _parts, _rest.duplicate() if blob else _base_rest, _rest, _evo)
	for n in so_far:
		_moved[n] = so_far[n] + _moved.get(n, Vector3.ZERO)
	if not blob or not data.baby:   # (a baby leaning toward an evolution has its own)
		_shape_lift = Evolved.lift(who, _evo)
	_curl_cfg = Evolved.lie(who, _curl_cfg if blob else _curl_own, _evo)
	Evolved.shape(_body_mesh, _evo)
	Evolved.curl(_body_mesh, _evo, _curl)
	var tip := [sin(_head) / _swing_cfg.A, (1.0 - cos(_head)) / _swing_cfg.B]
	Evolved.swing(_body_mesh, _evo, tip[0], tip[1])
	Evolved.wear(who, _gear, _evo, _curl)
	for mi in _gear:
		Evolved.swing(mi, _evo, tip[0], tip[1])
	_move_hats()
	for mi in _skin:
		if is_instance_valid(mi) and not mi.has_meta("dragon"):
			Evolved.skin(who, mi, _evo, _rest[mi.name].origin.y if _rest.has(mi.name) else mi.position.y, _grown)
	# On longer legs it bows further, down to the same fruit.
	var cfg: Dictionary = _eat_cfg.duplicate() if blob else Tune.EATING.POSE.merged(Tune.SPECIES.get(who, {}).get("eat", {}), true)
	var mouth := _turned(_mouth(), cfg.HEAD) + Grown.move() * _grown
	var low := _bowed(mouth, cfg.BOW).y
	mouth += Evolved.head(who, _evo, 0.0, cfg.HEAD)
	_eat_cfg.BOW = cfg.BOW
	while Evolved.moves_head(who) and _eat_cfg.BOW > 0.0 and _bowed(mouth + Vector3(0, _shape_lift, 0), _eat_cfg.BOW).y < low:   # (a head held lower gets there sooner)
		_eat_cfg.BOW = maxf(0.0, _eat_cfg.BOW - 0.01)
	for i in 36 if Evolved.moves_head(who) else 24:
		if data.baby or _bowed(mouth + Vector3(0, _shape_lift, 0), _eat_cfg.BOW).y <= low:
			break
		_eat_cfg.BOW += 0.01
	_measure_footprint()


## How much higher than usual its horns, frill or crest reach (m), for the camera.
func taller() -> float:
	return Evolved.taller(data.species, _evo) * _model.scale.y


## Its shape follows its training and its age, a little at a time.
func _keep_evolving(delta: float) -> void:
	_evo_look -= delta
	if _evo_look <= 0.0:
		_evo_look = 1.0
		_evo_goal = data.leaning()
	if _evo == _evo_goal or action == "cocoon":
		return
	var now := {}
	for k in Tune.LEANING.STATS:
		var v := move_toward(float(_evo.get(k, 0.0)), float(_evo_goal.get(k, 0.0)), delta * Tune.LEANING.SLOWLY)
		if v > 0.0:
			now[k] = v
	_evo = now
	apply_size()


## A blob, as far grown as it is (Tune.GROWN): its skin, its parts, what it
## wears, and how it bends down to eat and curls up.
func _show_grown() -> void:
	_curl_cfg = Grown.curl(_curl_own, _grown)
	_moved = Grown.place(_parts, _base_rest, _rest, _grown)
	Grown.shape(_body_mesh, "grown", _grown)
	Grown.shape(_body_mesh, "grown_curl", _grown * _curl)
	for mi in _skin:
		Grown.skin(mi, _grown)
	Gear.grow(_gear, _grown, _curl, _curl_cfg)
	for k in Tune.GROWN.EAT:
		_eat_cfg[k] = lerpf(Tune.EATING.POSE[k], Tune.GROWN.EAT[k], _grown)
	_measure_footprint()


func _reshape(n: String, s: Vector3) -> void:
	if _base_rest.has(n):
		var b: Transform3D = _base_rest[n]
		_rest[n] = Transform3D(b.basis * Basis.from_scale(s), b.origin)


## Fades it out of the way (0 = solid, 1 = gone), when it stands in front
## of the dino the camera is zoomed in on.
var _look_on: DinoFace = null   # its own eyes and mouth


func set_fade(f: float) -> void:
	if absf(f - _fade) < 0.01:
		return
	_fade = f
	for mi in Look.meshes(_model):
		if mi.material_override is ShaderMaterial:
			Look.param(mi, "fade", f, true)   # a dot pattern (shaders/dither_fade.gdshaderinc)
		else:
			mi.transparency = f   # (the eyes)
			mi.layers = 0 if f > 0.45 else 1   # (browsers can't make them see-through: they'd be left floating)
	_ring.transparency = f


func is_asleep() -> bool:
	return action == "sleep"


## How see-through it is just now (0: not at all).
func fade_now() -> float:
	return maxf(_fade, 0.0)


func is_free() -> bool:
	return action == "idle" or action == "walk" or action == "dance"


## Where its mouth is (for fruit and bites), in world space.
func mouth_point() -> Vector3:
	return _model.global_transform * (_turned(_mouth(), _head) + Grown.move() * _grown + Evolved.head(data.species, _evo, _curl, _head))


## Where a fruit has to be held out for it to take bites of, in world space (`low`: half the fruit's height).
func offered(low := -1.0) -> Vector3:
	if low < 0.0:
		low = FruitLook.bottom(_held_fruit) * _held_fruit.scale.x if _held_fruit else 0.1
	var h: float = Tune.EATING.HAND.HEAD
	var p := _turned(_mouth(), h) + Grown.move() * _grown + Evolved.head(data.species, _evo, 0.0, h)
	var s: float = _model.scale.x
	if action == "carried":
		return _model.global_transform * (p + Vector3(0, -0.02, low * 0.8 / _model.global_basis.get_scale().x))
	var up := _shape_lift * s if _evolves() and not data.baby else 0.0
	return global_transform * (p * s + Vector3(0, up, low * 0.8 + Tune.EATING.HAND.LEAN * s))


## The mouth on the standing model (before scaling).
func _mouth() -> Vector3:
	var m: Vector2 = Tune.SPECIES.get(data.species, {}).get("mouth", Vector2(0.88, 0.82))
	return Vector3(0, m.x, m.y)


## Dinos with little arms (the run dino) eat from their hands.
func has_hands() -> bool:
	return _eat_cfg.get("HANDS", false)


## Where a fruit is held in its hands, in world space.
func _hands_point() -> Vector3:
	var h: Vector2 = _eat_cfg.get("HOLD", Vector2(0.7, 0.7))
	var up := 0.05 * _chewing()   # (up to the mouth for each bite)
	return _model.global_transform * (Vector3(0, h.x + 0.05 - up, h.y) + Evolved.hands(data.species, _evo))


## How far ahead of it (m) its mouth comes down to the grass.
func bite_reach() -> float:
	if has_hands():
		return 0.95 * _model.scale.x
	var up := Vector3(0, _shape_lift if _evolves() and not data.baby else 0.0, 0)
	var p := _bowed(_turned(_mouth(), _eat_cfg.HEAD) + Grown.move() * _grown + Evolved.head(data.species, _evo, 0.0, _eat_cfg.HEAD) + up, _eat_cfg.BOW)
	return (p.z + float(_eat_cfg.PAST)) * _model.scale.x


## 0 right at a bite, up to 1 with its head raised, chewing.
func _chewing() -> float:
	return sin(clampf(_bite_t / Tune.EATING.BITE_TIME, 0.0, 1.0) * PI)


# ---- Every frame ----

func _process(delta: float) -> void:
	_t += delta
	if action in ["idle", "walk"] and not is_asleep():
		_idle_s += delta
	elif not action in ["sleep", "carried", "hello"]:
		_idle_s = 0.0
	_needs(delta)
	_move(delta)
	if action == "idle" and _t >= _next_think:
		_think()
	_dye_tick(delta)
	_dragon_tick()
	var to := data.grown()
	if absf(to - _grown) > 0.01 or _grown != to and to == 1.0:   # just grown up: it stretches out
		_grown = move_toward(_grown, to, delta / Tune.GROWN.SECONDS)
		apply_size()
	if _evolves():
		_keep_evolving(delta)
	_animate(delta)
	if _held_fruit and is_instance_valid(_held_fruit):
		match _fruit_in:
			"mouth": _held_fruit.global_position = mouth_point()
			"hands": _held_fruit.global_position = _hands_point()
			"hand": _held_fruit.global_position = offered()


func _needs(delta: float) -> void:
	var minutes := delta / 60.0
	var hunger: float = Tune.DRAIN.ASLEEP_HUNGER if is_asleep() else 1.0
	data.change("fullness", -Tune.DRAIN.FULLNESS_PER_MIN * minutes * hunger * data.drain_mult("fullness"))
	data.change("affection", -Tune.DRAIN.AFFECTION_PER_MIN * minutes * data.drain_mult("affection"))
	var snug := snuggled()
	if snug:
		data.befriend(snuggle_with.data, Tune.TOGETHER.SNUGGLE_PER_MIN * minutes * 0.5)   # (each of the two adds half)
	if is_asleep():
		var had := data.rest
		data.change("rest", Tune.NAP_REST_PER_SEC * delta * (Tune.NEST_REST_BONUS if _nest else 1.0)
			* (Tune.TOGETHER.SNUGGLE_REST_BONUS if snug else 1.0))
		if _nest:
			_slept += data.rest - had
		if data.rest >= Tune.NEED_MAX:
			wake()
	else:
		data.change("rest", -data.tire(minutes) * data.drain_mult("rest") * (Tune.LIFE.OLD_SLEEPY if data.elder() else 1.0))
	data.age_min += minutes
	if data.fullness < Tune.LIFE.NEGLECT_BELOW or data.rest < Tune.LIFE.NEGLECT_BELOW or data.affection < Tune.LIFE.NEGLECT_BELOW:
		data.add_bond(-Tune.LIFE.NEGLECT_PER_MIN * minutes)
		if data.affection < Tune.LIFE.NEGLECT_BELOW:
			_lonely += minutes
			if _lonely >= 1.0:   # (left alone, it draws into its shell)
				_lonely = 0.0
				Game.live(data, "lonely")
	if not data.baby:   # (grown dinos still grow a little as the years go by)
		_size_tick += delta
		if _size_tick > 20.0:
			_size_tick = 0.0
			apply_size()
	data.wear_off_dye()
	if not data.baby and action != "cocoon":   # grown dinos slowly come into the mood (hidden)
		data.mate = minf(Tune.BREED.MATE_MAX, data.mate + Tune.BREED.MATE_MAX * minutes / Tune.BREED.MATE_FILL_MIN)
	data.pos = Vector2(position.x, position.z)
	if action == "cocoon":
		data.cocoon_left -= delta
		if data.cocoon_left <= 0.0:
			_open_cocoon()
	elif data.baby:
		if data.grow_by(delta, Game.fast_grow):
			_grow_up()
		_size_tick += delta
		if _size_tick > 0.5:
			_size_tick = 0.0
			apply_size()


func _move(delta: float) -> void:
	_squeeze = maxf(0.0, _squeeze - delta)
	if not _walking:
		_stuck_s = 0.0
		_headway = INF
		return
	if _path.is_empty():
		_walking = false
		walk_done.emit(true)
		return
	var target := _path[0]
	var to := Vector3(target.x - position.x, 0, target.z - position.z)
	var dist := to.length()
	var step := _speed * delta
	_mind_traffic(delta, dist)
	if _path.size() > 1 and dist < Tune.PERSONAL_SPACE.CLOSE_ENOUGH:
		_path.pop_front()   # (a turn on the way: no need to stand on the very spot)
	elif dist <= step:
		position = Vector3(target.x, 0, target.z)
		_path.pop_front()
	else:
		position += to / dist * step
		_face_goal = atan2(to.x, to.z)
	position.y = garden.ground_height(position)   # up and over the bridge
	_stride += step


## Walking but getting nowhere, because others are in the way (they used to
## jam at the bridge, all leaning toward the same spot): it squeezes past.
func _mind_traffic(delta: float, dist: float) -> void:
	var left := dist + _path.size() * 100.0   # (each turn passed is headway too)
	if left < _headway - 0.15:
		_headway = left
		_stuck_s = 0.0
		return
	_stuck_s += delta
	if _stuck_s > Tune.PERSONAL_SPACE.STUCK_S:
		_stuck_s = 0.0
		_headway = left
		_squeeze = Tune.PERSONAL_SPACE.SQUEEZE_S


func _animate(delta: float) -> void:
	if has_meta("test_turn"):
		_face_goal = get_meta("test_turn")
	_face = lerp_angle(_face, _face_goal, minf(1.0, delta * 7.0))
	rotation.y = _face
	_happy = maxf(0.0, _happy - delta)
	_flash = maxf(0.0, _flash - delta * 1.5)
	_flap = maxf(0.0, _flap - delta)
	_blink = maxf(0.0, _blink - delta)
	_nod = maxf(0.0, _nod - delta * 4.0)
	_shake_no = maxf(0.0, _shake_no - delta)
	_lunge = maxf(0.0, _lunge - delta * 2.5)
	_oops = maxf(0.0, _oops - delta)
	_sulk = maxf(0.0, _sulk - delta)
	_twirl = maxf(0.0, _twirl - delta * 1.6)
	_lift = lerpf(_lift, _lift_goal, minf(1.0, delta * 10.0))
	_perch = lerpf(_perch, _perch_goal, minf(1.0, delta * 8.0))
	_cower = lerpf(_cower, _cower_goal, minf(1.0, delta * 6.0))
	_crouch = lerpf(_crouch, _crouch_goal, minf(1.0, delta * 9.0))
	_tilt = lerpf(_tilt, _tilt_goal, minf(1.0, delta * 6.0))
	for k in _pose_goal:
		if not _pose.has(k):
			_pose[k] = 0.0
	for k in _pose.keys():
		_pose[k] = lerpf(_pose[k], float(_pose_goal.get(k, 0.0)), minf(1.0, delta * 9.0))
		if not _pose_goal.has(k) and absf(_pose[k]) < 0.004:
			_pose.erase(k)
	_head_up = lerpf(_head_up, _head_goal_up, minf(1.0, delta * 7.0))
	_air = lerpf(_air, 1.0 if _leaping else 0.0, minf(1.0, delta * 16.0))
	if not _leaping and _spring > 0.0:   # (called away in mid-leap)
		_spring = maxf(0.0, _spring - delta * 6.0)
	if _run_in_place:
		_stride += _speed * delta
	_wade = lerpf(_wade, _wade_goal, minf(1.0, delta * 3.0))
	_deep = lerpf(_deep, _wade_goal if _wade_goal < 0.6 or garden.in_pond(position, -0.25) else 0.0, minf(1.0, delta * 6.0))
	_curl = lerpf(_curl, 1.0 if is_asleep() and not _in_igloo() else 0.0, minf(1.0, delta * 3.0))
	if _t >= _next_blink and _curl < 0.02:
		_blink = maxf(_blink, 0.14)
		_next_blink = _t + randf_range(2.5, 6.0)

	# Eating: down to the grass and up a little to chew each bite, or the
	# hands up to the mouth.
	_munch = move_toward(_munch, _munch_goal, delta / Tune.EATING.DOWN_S)
	_hold = move_toward(_hold, _hold_goal, delta / 0.28)
	_stoop = move_toward(_stoop, _stoop_goal, delta / 0.3)
	_bite_t += delta
	var chew := _chewing() * _munch
	var down := smoothstep(0.0, 1.0, _munch)
	_head = _eat_cfg.HEAD * down * (1.0 - Tune.EATING.LIFT * chew) + sin(_t * 27.0) * 0.035 * chew
	if _handy:
		_head = Tune.EATING.HAND.HEAD * down * (1.0 - Tune.EATING.HAND.LIFT * chew) + sin(_t * 27.0) * 0.05 * chew
	_head += float(_pose.get("head", 0.0)) - 0.42 * _head_up
	_head += 0.35 * smoothstep(0.0, 1.0, _stoop) + 0.34 * _cower - Tune.POUNCE.HEAD * _crouch
	_butt_t += delta
	if _butt_t < 0.62:   # rear back, swing down, and up again
		_head += lerpf(0.0, -0.5, smoothstep(0.0, 0.2, _butt_t)) if _butt_t < 0.2 else (lerpf(-0.5, 0.65, smoothstep(0.2, 0.3, _butt_t)) if _butt_t < 0.3 else lerpf(0.65, 0.0, smoothstep(0.32, 0.62, _butt_t)))
	_bow = (0.0 if _handy else _eat_cfg.BOW * down * (1.0 - 0.3 * chew)) + _eat_cfg.get("STOOP", 0.0) * smoothstep(0.0, 1.0, _stoop) + Tune.POUNCE.BOW * _crouch

	# Hops: a little jump with gravity.
	if _hop_v != 0.0 or _hop_y > 0.0:
		_hop_y += _hop_v * delta
		_hop_v -= 14.0 * delta
		if _hop_y <= 0.0:
			_hop_y = 0.0
			_hop_v = 0.0

	# Walking: legs swing in diagonal pairs and the body bobs.
	var walking := (_walking or _run_in_place) and action != "carried"
	if _run_in_place:
		_style = Gait.level(float(data.stats.get("run", 0)))
	var gr := Gait.at_level("run", _style)
	var gs := Gait.of(data, "swim")
	var gf := Gait.of(data, "fly")
	_leg_amp = lerpf(_leg_amp, clampf(_speed * 0.3, 0.3, 0.75) * gr.amp / 0.66 if walking else 0.0, minf(1.0, delta * 8.0))
	var going := clampf(_leg_amp * 2.0, 0.0, 1.0) * (1.0 - _wade)   # (how much it's moving on foot)
	var aloft := 0.0   # …or in the air, on its own wings
	if action != "carried" and (_lift_goal > 0.3 or _flap > 0.0 and _hop_y > 0.1):
		aloft = smoothstep(0.1, 0.6, _lift + _hop_y)
	_streaming = lerpf(_streaming, maxf(aloft, going * 0.8), minf(1.0, delta * 3.0))
	Gear.flutter(_gear, _streaming)
	going *= 1.0 - aloft
	if walking and _style > 2.1 and aloft < 0.1 and _wade < 0.1:   # a galloper kicks up a little dust
		_dust_t -= delta
		if _dust_t <= 0.0:
			_dust_t = 0.38
			garden.color_puff(global_position + Vector3(0, 0.12, 0), Color("#efe3c4"), 2)
	# Dancing: everything moves in time with the music's beat.
	_groove = lerpf(_groove, 1.0 if action == "dance" else 0.0, minf(1.0, delta * 4.0))
	var D: Dictionary = Tune.DANCE
	var beat: float = Music.beat
	var on_beat := pow(1.0 - fmod(beat, 1.0), 3.0)   # 1 right on the beat, easing off
	if action == "dance" and int(beat) != _last_beat:
		_last_beat = int(beat)
		if _last_beat % 8 == 0 and data.traits.get("playful", 0.4) >= D.HOP_PLAYFUL:
			hop(2.2)
	var step := _stride * 7.0 * Tune.LITTLE.STEPS * float(gr.cadence) / maxf(1.0, float(gr.speed))   # (a fast dino takes longer strides, not quicker ones)
	var swing: float = sin(step) * _leg_amp + _groove * sin(beat * PI) * D.STOMP
	var bob: float = absf(sin(step)) * 0.05 * Tune.DINO_SIZE * gr.bob * _leg_amp / 0.5 * (1.0 - aloft) + _groove * on_beat * D.BOUNCE
	var breathe := 1.0 + sin(_t * 2.2) * 0.012 * (2.0 if is_asleep() else 1.0)

	var carried := action == "carried"
	var dangle := sin(_t * 3.0) * (0.05 if snug else 0.35) if carried else 0.0
	_float = move_toward(_float, 1.0 if action == "float" and _wade_goal > 0.0 and not _walking else 0.0, delta * 0.9)
	_back = move_toward(_back, 1.0 if _on_back and _float > 0.4 else 0.0, delta * 0.8)
	var stroking := _deep * (1.0 - 0.9 * _float)   # (floating: hardly a paw moves)
	var paddle: float = sin(_t * gs.rate) * gs.stroke * stroking
	swing *= 1.0 - _deep * 0.8
	var tuck: float = _curl_cfg.TUCK
	var arm: float = Tune.SPECIES.get(data.species, {}).get("arm_swing", 1.0)
	if has_hands() and _hold > 0.0:   # little arms up, hands together
		var h := smoothstep(0.0, 1.0, _hold)
		for side in [["LegFL", 1.0], ["LegFR", -1.0]]:
			var walk: float = (swing if side[1] > 0.0 else -swing) * arm * (1.0 - h)
			_set_part(side[0], Basis(Vector3.UP, side[1] * _eat_cfg.IN * h) * Basis(Vector3.RIGHT, walk - _eat_cfg.UP * h) * _longer(lerpf(1.0, _eat_cfg.STRETCH, h)))
	else:
		var fold := Evolved.fold(data.species, _evo) if _curl > 0.0 else Vector2.ONE
		_leg("LegFL", (swing + dangle + paddle) * arm, -tuck * fold.x)
		_leg("LegFR", (-swing - dangle - paddle) * arm, -tuck * fold.y)
	_leg("LegBR", swing + dangle + paddle, tuck)
	_leg("LegBL", -swing - dangle - paddle, tuck)
	if _hold <= 0.0:
		var gallop: float = gr.gallop * going
		var trail: float = gs.trail * stroking
		if gallop > 0.01 or trail > 0.01 or aloft > 0.01:   # galloping, streaming out behind, or tucked up in flight
			for leg in LEGS:
				var front: bool = leg.begins_with("LegF")
				var a: float = (swing + paddle) * (1.0 if leg in ["LegFL", "LegBR"] else -1.0)
				a = lerpf(a, sin(step + (0.0 if front else 2.4) + (0.25 if leg.ends_with("L") else 0.0)) * _leg_amp, gallop)
				a = lerpf(a, (0.75 if front else 1.0) + a * 0.3, trail)
				a = lerpf(a, lerpf(0.5 if front else 0.9, sin(_t * 9.0 + (0.0 if front else 1.6)) * 0.3, gf.dangle), aloft)
				_leg(leg, a * (arm if front else 1.0), -tuck if front else tuck)

	if _air > 0.01 and _hold <= 0.0:   # leaping: front paws out, back legs streaming behind
		for leg in LEGS:
			_leg(leg, (-1.0 if leg.begins_with("LegF") else 0.95) * _air, 0.0)

	if not _pose.is_empty() and _hold <= 0.0:
		_pose_legs(swing)
	if _float > 0.01 and _hold <= 0.0:
		_float_legs()
	_ink_water()

	# The whole dino: hops, dangling, sinking into the pond, curling up.
	var s: float = _model.scale.x
	var nested: float = 0.12 * Tune.FITS.NEST if _nest and is_asleep() and _nest.toy() == "" else 0.0
	_pivot.position = Vector3(0, nested + _perch + _hop_y + _spring + _lift + bob + _shape_lift * s - _wade * (0.24 * s + Tune.POND.WATER_DROP) - stroking * (gs.sink - sin(_t * 5.2) * gs.wave) * Tune.DINO_SIZE + aloft * sin(_t * gf.sway * 1.6) * gf.wobble - _curl * _curl_cfg.SINK * s - _cower * 0.07 * s - _crouch * Tune.POUNCE.LOW * s, _lunge * 0.35)
	# The shadow stays on the ground, smaller and fainter the higher it goes
	# (hidden while it swims: the water's in the way).
	var up := maxf(0.0, _hop_y + _spring + _lift + bob)
	var k := clampf(1.0 - up * Tune.SHADOW.FLY_SHRINK, 0.35, 1.0)
	_ring.scale = Vector3(s, 0.15 * s, s)
	_ring.position.y = 0.02 - _wade * (Tune.POND.WATER_DROP - 0.02)   # (on the water)
	_shadow.scale = Vector3.ONE * s * k * (1.15 if _curl > 0.5 else 1.0)
	_shadow.visible = _wade < 0.3 and _cocoon == null
	var dizzy := sin(_t * 11.0) * 0.16 * minf(1.0, _oops * 1.5)   # tripped: a wobble
	var clumsy := (1.0 - data.dance / 100.0) * 0.6   # (clumsy dancers sway a little off the beat)
	_pivot.rotation = Vector3(
		_nod * 0.18 + _dash * 0.2 + _curl * 0.05 - _lunge * 0.25 + _groove * on_beat * D.BOB + (0.1 if _sulk > 0.0 else 0.0)
			+ going * (gr.pitch + sin(step + 0.7) * 0.1 * gr.gallop) + stroking * (gs.pitch - cos(_t * 5.2) * gs.dive) + aloft * gf.pitch,
		sin(_shake_no * 25.0) * 0.25 * minf(1.0, _shake_no * 3.0) + (TAU * (1.0 - _twirl) if _twirl > 0.0 else 0.0),
		sin(_t * 1.6) * 0.03 * _wade + sin(_t * gs.rate) * gs.roll * stroking + cos(step) * gr.waddle * going + aloft * sin(_t * gf.sway) * gf.roll + (sin(_t * 2.0) * (0.015 if snug else 0.12) if carried else 0.0) + _groove * sin(beat * PI + clumsy) * D.SWAY + dizzy + sin(_t * 34.0) * 0.012 * _cower)
	_pivot.scale = Vector3(1.0, breathe, 1.0)
	_pivot.rotation.z += 0.13 * _tilt
	if _crouch > 0.05 and _crouch_goal > 0.0:   # the wiggle: its behind swings, its front feet stay put
		var wig: float = Tune.POUNCE.WIGGLE * _crouch * sin(_t * TAU * Tune.POUNCE.WIGGLES)
		_pivot.rotation.y += wig
		_pivot.position += Vector3(-sin(wig), 0, 1.0 - cos(wig)) * 0.45 * s
	if _air > 0.01:   # leaping: nose up, then down onto it
		_pivot.rotation.x += _air * lerpf(-0.42, 0.3, _air_k)
	if _handy and not carried:
		_pivot.position.z += Tune.EATING.HAND.LEAN * s * down * (1.0 - chew)
	if not _pose.is_empty():
		_pose_body(s)
	if _float > 0.001:
		_float_body(s)
	if _bow != 0.0:   # bowing round its back feet, which stay where they are
		var feet: float = _eat_cfg.FEET * s
		_pivot.rotation.x += _bow
		_pivot.position += Vector3(0, -feet * sin(_bow), -feet * (1.0 - cos(_bow)))
	_show_head()

	# Tail: a lazy sway, a fast wag when happy, curled round when asleep.
	var wag := 0.0
	if _parts.has("Tail"):
		wag = sin(_t * (14.0 if _happy > 0.0 else 3.0)) * (0.55 if _happy > 0.0 else 0.12)
		if _happy <= 0.0:
			wag = lerpf(lerpf(wag, sin(_t * 5.0) * gr.tail, going), sin(_t * 5.0) * gs.tail, stroking)
		if _fidget > 0.0:   # too much dye: a twitchy, fidgety tail
			wag = sin(_t * 23.0) * 0.5 + sin(_t * 9.0) * 0.25
		if _statue:   # (not a twitch)
			wag = 0.12
		if snug:
			wag *= 0.45
		wag = lerpf(wag, sin(beat * PI) * 0.5, _groove)   # dancing: the tail swings in time
		_set_part("Tail", Basis(Vector3.UP, wag * (1.0 - _curl) + _curl * _curl_cfg.TAIL_TURN) * Basis(Vector3.RIGHT, _curl * _curl_cfg.TAIL_DOWN))
	_tail_ball(delta, wag)

	# Wings: flapping, or a gentle rest.
	var flap := sin(_t * 22.0) * 0.8 if _flap > 0.0 else sin(_t * 2.0) * 0.05
	if aloft > 0.0:   # flying its own way: a flutter, a steady beat, or a few beats and a long glide
		var hold: float = gf.glide * smoothstep(-0.2, 0.5, sin(_t * 1.5))
		flap = lerpf(flap, lerpf(sin(_t * gf.rate) * gf.flap + minf(Gait.spread(data), 0.0) * 0.4, Gait.spread(data) + sin(_t * 2.5) * 0.05, hold), aloft)
	flap = lerpf(flap, 0.62, float(_pose.get("wings", 0.0)))
	var tucked := float(_pose.get("tuck", 0.0))
	flap = lerpf(flap, 1.2, tucked)
	var swept: float = gr.sweep * going
	var fold: float = _curl * float(_curl_cfg.get("WING_FOLD", 0.0))   # asleep: folded back along the body
	fold = lerpf(fold, 1.15, tucked)
	for w in _wings:
		var side := 1.0 if w.begins_with("WingR") else -1.0
		_set_part(w, Gait.wing(data.species, side, flap, swept, -fold))
	if _cocoon and _cocoon.visible:
		_cocoon.rotation.z = sin(_t * 2.3) * 0.06 + sin(_t * 9.0) * 0.02 * maxf(0.0, 3.0 - data.cocoon_left)
		_cocoon.scale = Vector3.ONE * (1.0 + sin(_t * 1.7) * 0.02)

	# Curling up: the body's shape, and the horns along with the head.
	if _body_mesh and _body_mesh.mesh:
		var ci := _body_mesh.find_blend_shape_by_name("curl")
		if ci >= 0:
			Look.shape(_body_mesh, ci, _curl)
	Gear.set_shape(_gear, "curl", _curl)
	Gear.nap(_gear, _curl)
	if _grown > 0.0 and _curl != _curl_grown:
		_curl_grown = _curl
		Grown.shape(_body_mesh, "grown_curl", _grown * _curl)
		Gear.grow(_gear, _grown, _curl)
	if not _evo.is_empty() and _curl != _curl_evo:
		_curl_evo = _curl
		Evolved.curl(_body_mesh, _evo, _curl)
		for mi in _gear:
			Evolved.curl(mi, _evo, _curl)
		_move_hats()
	for h in ["HornL", "HornR", "HornNose"]:
		if _parts.has(h):
			_set_part(h, Basis())

	# Eyes: blinking, closed asleep, happy squint.
	var closed := _curl > 0.5 or lulled or is_asleep() and _in_igloo() or ((_blink > 0.0 or _happy > 0.25) and not _look_on.beaming)
	var oops := _oops > 0.0 and _parts.has("SquintL")
	for e in ["EyeL", "EyeR"]:
		_set_part(e, Basis.from_scale(Vector3(1, 0.14 if closed else lerpf(1.0, 0.14, smoothstep(0.08, 0.5, _curl)), 1)))   # (waking up, they open slowly)
		if _parts.has(e):
			_parts[e].visible = not oops
	for e in ["SquintL", "SquintR", "Wobble"]:   # >~<
		if _parts.has(e):
			var on: bool = oops or (e == "Wobble" and _sulk > 0.0 and not is_asleep())
			_parts[e].visible = on
			if on:
				_set_part(e, Basis())
	_look_on.show(_happy > 0.0, oops or (_sulk > 0.0 and not is_asleep()))

	Gear.ride(_gear, delta, _streaming, _curl)
	for mi in _skin:
		Look.param(mi, "flash", _flash)
	_zzz.visible = is_asleep()
	if _zzz.visible:
		_zzz.position.y = 0.3 + height() * 0.6 + sin(_t * 1.5) * 0.06


## The tail ball: bounces with the wag, perks up when happy, droops when
## lonely or sleepy, and pops into a heart while petted or very happy.
func _tail_ball(delta: float, wag: float) -> void:
	if not _parts.has("TailBall"):
		return
	var t := Tune.TAIL
	# A very happy dino now and then shows a heart all on its own.
	if data.affection >= 85.0 and not is_asleep() and _t >= _love_at:
		_love = 1.6
		_love_at = _t + randf_range(9.0, 16.0)
	_love = maxf(0.0, _love - delta)
	var hearty := (_happy > 0.0 or _love > 0.0) and not is_asleep() and action != "cocoon" and _sulk <= 0.0 and _oops <= 0.0
	_heart_amt = move_toward(_heart_amt, 1.0 if hearty else 0.0, delta / t.HEART_POP)
	var goal := 1.0
	if _happy > 0.0 and _sulk <= 0.0:
		goal = t.PERK
	elif data.affection < t.LOW or data.rest < t.LOW or _sulk > 0.0:
		goal = t.DROOP
	_ball_size = lerpf(_ball_size, goal, minf(1.0, delta * 4.0))
	# Squash and stretch with the wag, and a little jiggle on hops.
	var jiggle := 1.0 + absf(wag) * 0.12 + clampf(_hop_v * 0.02, -0.1, 0.1)
	var pop := _heart_amt
	var ball_k := _ball_size * (1.0 - smoothstep(0.0, 0.6, pop))
	var ball: Node3D = _parts["TailBall"]
	var rb: Transform3D = _rest["TailBall"]
	ball.visible = ball_k > 0.02
	ball.transform = Transform3D(rb.basis * Basis.from_scale(Vector3(jiggle, 1.0 / jiggle, jiggle) * ball_k), rb.origin)
	if _parts.has("TailHeart"):
		var heart: Node3D = _parts["TailHeart"]
		# Pops in with a little overshoot, then beats.
		var k := smoothstep(0.3, 1.0, pop)
		k *= 1.0 + 0.25 * sin(k * PI)
		k *= 1.0 + 0.08 * maxf(0.0, sin(_t * TAU * t.HEART_BEAT)) * pop
		heart.visible = k > 0.02
		if heart.visible:
			heart.position = rb.origin   # (right where the ball was: a grown or evolved dino's tail ends somewhere else than a baby's)
			var cam: Vector3 = garden.camera.global_position
			var dir := cam - heart.global_position
			var yaw := atan2(dir.x, dir.z)
			var base_scale: Vector3 = _rest["TailHeart"].basis.get_scale()
			heart.global_basis = Basis(Vector3.UP, yaw) * Basis.from_scale(base_scale * _model.scale.x * k)


## A little arm reaching: longer the way it points, hardly any thicker.
func _longer(k: float) -> Basis:
	var d := Vector3(0, -0.81, 0.585)   # (how the arms hang: make_models.py run_arm)
	var fat := lerpf(1.0, k, 0.12)
	return Basis(Vector3(fat, 0, 0), Vector3(0, fat, 0) + d * d.y * (k - fat), Vector3(0, 0, fat) + d * d.z * (k - fat))


func _leg(n: String, swing: float, tuck: float) -> void:
	if not _parts.has(n):
		return
	var turn := Basis(Vector3.RIGHT, swing + tuck * _curl * 1.0 - _bow)
	if _bow != 0.0:   # bowing: the legs stay upright, the front ones bending short
		var hip: Vector3 = _rest[n].origin
		turn = turn * Basis.from_scale(Vector3(1, clampf(_bowed(hip, _bow).y / maxf(hip.y, 0.05), 0.45, 1.15), 1))
	if data.species == "swim_dino" and _pose.has("tuck"):   # (flippers folded back along its sides)
		turn = Basis(Vector3.UP, (1.0 if n.ends_with("R") else -1.0) * 0.6 * float(_pose.tuck)) * turn
	_set_part(n, turn)


## Where a point on the model goes as the chest bows (model space).
func _bowed(p: Vector3, a: float) -> Vector3:
	var feet := Vector3(0, 0, -_eat_cfg.FEET)
	return Basis(Vector3.RIGHT, a) * (p - feet) + feet


## Where a point goes as the head tips by an angle on the neck: the same move
## as the body's swing shapes (Tune.HEAD_SWING, like racer.gd's).
func _turned(p: Vector3, a: float) -> Vector3:
	var pv := Vector3(0, _swing_cfg.PIVOT[1], -_swing_cfg.PIVOT[0])
	return p.lerp(Basis(Vector3.RIGHT, a) * (p - pv) + pv, _head_weight(p))


func _head_weight(p: Vector3) -> float:
	var pl: Array = _swing_cfg.PLANE
	return smoothstep(pl[4], pl[5], (-p.z - pl[0]) * pl[2] + (p.y - pl[1]) * pl[3])


## In the water a dino's line sits closer behind it (Tune.INK.WET); on its back the
## fine ones round its paws sit further behind, clear of its tummy.
func _ink_water() -> void:
	var how := 0 if _deep < 0.5 or _wade_goal < 0.6 else (2 if _back > 0.1 else 1)
	if how == _wet_ink:
		return
	_wet_ink = how
	for mi in _skin:
		if not is_instance_valid(mi) or mi.has_meta("dragon") or mi.name.contains("Horn") or mi.name.begins_with("Paint") or mi.name == "Evo_power_Helmet":
			continue   # (little things have a line of their own: Look.fine_line)
		var m := Look.own(mi)
		if m == null or not m.next_pass is ShaderMaterial:
			continue
		m.next_pass.set_shader_parameter("push_widths", Tune.INK.WET if how else Tune.INK.BEHIND)
		if m.next_pass.next_pass is ShaderMaterial:
			m.next_pass.next_pass.set_shader_parameter("push_widths", Tune.INK.GEAR_BEHIND * (3.0 if how == 2 else 1.0))


## Lying in the water: up and down with it and a slow rock, tipped right back if
## it's on its back, toes out of the water.
func _float_body(s: float) -> void:
	var F: Dictionary = Tune.FLOAT
	var own := float(data.id.hash() % 100) * 0.063   # (not all in step)
	_pivot.position.y += (sin(_t * 1.35 + own) * F.BOB + 0.05) * _float
	_pivot.rotation.z += sin(_t * 0.9 + own) * F.ROCK * _float
	if _back > 0.001:
		var b := smoothstep(0.0, 1.0, _back) * _float
		var mid := Vector3(0, 0.42 * s, 0)   # (round its middle)
		var tip: float = F.TIPS.get(data.species, F.TIP)
		_pivot.rotation.x -= tip * b
		_pivot.position += mid - Basis(Vector3.RIGHT, -tip * b) * mid
		_pivot.position.y += F.HIGH * s * b


## Paws loose in the water; on its back, tucked up on its tummy, with a lazy kick now and then.
func _float_legs() -> void:
	var kick := maxf(0.0, sin(_t * 0.55)) * sin(_t * 4.4) * 0.22
	for leg in LEGS:
		var front: bool = leg.begins_with("LegF")
		var side := 1.0 if leg.ends_with("L") else -1.0
		var loose := (0.25 if front else 0.45) + sin(_t * 1.1 + side) * 0.12 + kick * side * (0.0 if front else 1.0)
		var up := (-0.35 if front else 0.25) + sin(_t * 1.1 + side) * 0.07 + kick * side * (0.0 if front else 1.0)
		var a := lerpf(loose, up, _back)
		_leg(leg, a * _float, 0.0)


## The head's angle, on the body and everything worn.
func _pose_legs(swing: float) -> void:
	var sit := float(_pose.get("sit", 0.0))
	var flop := float(_pose.get("flop", 0.0))
	var rear := float(_pose.get("rear", 0.0))
	for leg in LEGS:
		var front: bool = leg.begins_with("LegF")
		var a: float = swing * (1.0 if leg in ["LegFL", "LegBR"] else -1.0)
		a = lerpf(a, -0.55 if front else -1.15, sit)
		a = lerpf(a, -1.32 if front else 1.32, flop)
		if front:
			a = lerpf(a, -1.15, float(_pose.get("paws", 0.0)))
			if leg == "LegFR":
				a = lerpf(a, -1.05, float(_pose.get("paw", 0.0)))
		else:
			a += rear   # (they stay upright under it)
		_leg(leg, a, 0.0)


func _pose_body(s: float) -> void:
	var sit := float(_pose.get("sit", 0.0))
	var flop := float(_pose.get("flop", 0.0))
	var rear := float(_pose.get("rear", 0.0))
	var up := float(_pose.get("pitch", 0.0))
	_pivot.rotation.x -= up + rear
	_pivot.rotation.z += 0.13 * float(_pose.get("tilt", 0.0))
	_pivot.position.y -= maxf(0.0, 0.34 * cos(up) - 0.42 * sin(up)) * s * sit   # sitting: its behind comes down to where its feet were
	_pivot.position.y -= 0.27 * s * flop
	_pivot.scale *= 1.0 - float(_pose.get("small", 0.0))
	var feet := 0.36 * s   # rearing: round its back feet, which stay where they are
	_pivot.position += Vector3(0, feet * sin(rear), feet * (1.0 - cos(rear)))


var _curl_grown := -1.0   # the curl its grown shape is set for

func _show_head() -> void:
	if _head == _head_shown:
		return
	_head_shown = _head
	var shapes := {"swing_a": sin(_head) / _swing_cfg.A, "swing_b": (1.0 - cos(_head)) / _swing_cfg.B}
	for k in shapes:
		var i := _body_mesh.find_blend_shape_by_name(k) if _body_mesh and _body_mesh.mesh else -1
		if i >= 0:
			Look.shape(_body_mesh, i, shapes[k])
		Gear.set_shape(_gear, k, shapes[k])
	if not _evo.is_empty():
		Evolved.swing(_body_mesh, _evo, shapes.swing_a, shapes.swing_b)
		for mi in _gear:
			Evolved.swing(mi, _evo, shapes.swing_a, shapes.swing_b)
		_move_hats()
	if _parts.has("Frown"):
		_set_part("Frown", Basis())


## A swim or run dino's head goes along with its neck as it leans, and so does what's on it.
func _move_hats() -> void:
	if Evolved.moves_head(data.species):
		Evolved.move_hats(_gear, Evolved.head(data.species, _evo, _curl, _head))


func _set_part(n: String, rot: Basis) -> void:
	if not _parts.has(n):
		return
	var r: Transform3D = _rest[n]
	var t := Transform3D(r.basis * rot, r.origin)
	if not _evo.is_empty() and Evolved.moves_head(data.species) and not n.begins_with("Leg") and n != "Tail" and (_curl > 0.001 or _head != 0.0):
		var on := t   # (as it would on today's, and then along with its head)
		on.origin -= _moved.get(n, Vector3.ZERO)
		if _curl > 0.001:
			on = _curled(on)
		else:
			on = Transform3D(Basis(Vector3.RIGHT, _head * _head_weight(on.origin)) * on.basis, _turned(on.origin, _head))
		on.origin += _moved.get(n, Vector3.ZERO) if n.begins_with("Wing") else Evolved.head(data.species, _evo, _curl, _head)
		_parts[n].transform = on
		return
	if _curl > 0.001 and not n.begins_with("Leg") and n != "Tail":
		t = _curled(t)
	elif _head != 0.0 and not n.begins_with("Leg") and n != "Tail":
		var by: Vector3 = _moved.get(n, Vector3.ZERO)   # (a grown blob's parts turn as they would on a baby, further along)
		var w := _head_weight(t.origin - by)
		t = Transform3D(Basis(Vector3.RIGHT, _head * w) * t.basis, _turned(t.origin - by, _head) + by)
	_parts[n].transform = t


static func _sstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Where a rigid part (eyes, horns, wings) goes as the head and neck swing
## round to curl up asleep, the same move the body's "curl" shape makes.
func _curled(t: Transform3D) -> Transform3D:
	var c: Dictionary = _curl_cfg
	var p := t.origin   # model space; Blender's (x, y, z) = (x, -z, y)
	var pl: Array = c.PLANE
	var w := _sstep(pl[4], pl[5], (-p.z - pl[0]) * pl[2] + (p.y - pl[1]) * pl[3])
	if w <= 0.0:
		return t
	var b := t.basis
	if c.PITCH != 0.0:
		# A long neck tips forward and down round its base first.
		var pa: Array = c.PITCH_AT
		var at := Vector3(0, pa[1], -pa[0])
		var tip := Basis(Vector3.RIGHT, c.PITCH * w)
		p = tip * (p - at) + at
		b = tip * b
	var turn := Basis(Vector3.UP, c.TURN * w)
	var pivot := Vector3(0, 0, -c.PIVOT_Y)
	var full := Transform3D(turn * b, turn * (p - pivot) + pivot + Vector3(c.OUT * w, -c.DROP * w, 0))
	# Straight across, like the skin's own points (turning there instead, its face slid off its head halfway: a smile hanging from its chin).
	for i in 3:
		b[i] = t.basis[i].lerp(full.basis[i], _curl)
	return Transform3D(b, t.origin.lerp(full.origin, _curl))


# ---- Jobs (cancelable little scripts) ----

# ---- Dragonfruit (Tune.DRAGON) ----

## A dragonfruit just eaten: something grows, or turns into that look.
func _dragon_grow(look: String) -> void:
	var D := Tune.DRAGON
	var info: Dictionary = D.LOOKS[look]
	var did := data.eat_dragonfruit(look)
	dress()
	apply_colors()
	apply_size()
	garden.color_puff(mouth_point(), info.puff, 8)
	if did[0] in ["new", "change", "horns", "full"]:   # a real change: a sparkly spin
		_twirl = 1.0
		_flash = 1.0
		_happy = 2.5
		hop(3.0)
		Sfx.play("level")
		garden.color_puff(position + Vector3(0, 0.9, 0), info.puff, 18)
		garden.float_text(self, "🐉✨", info.puff)
	var nm := data.name
	match did[0]:
		"new":
			Game.say("%s grew %s! 🐉" % [nm, {"horns": "two little horn buds", "wings": "little %s" % info.wings}.get(did[1], info[did[1]])])
		"change":
			Game.say("%s's %s changed: now it has %s! 🐉" % [nm, did[1], info[did[1]]])
		"horns":
			Game.say("%s's horn buds grew into %s! 🐉" % [nm, info.horns])
		"full":
			var same: bool = D.PARTS.all(func(p): return data.dragon.get(p, "") == look)
			Game.say("%s is a full %s! 🐉🎉" % [nm, info.label if same else "dragon, one of a kind"])
		"grow":
			Game.say("%s ate a %s dragonfruit. %s 🐉" % [nm, info.word, "Its wings grew a little." if data.dragon.has("wings") else "Something's tingling…"])
		_:
			Game.say("%s ate a %s dragonfruit. Already every bit a dragon! 😋" % [nm, info.word])
	Game.save_game()


## Dragons now and then hiccup a puff of smoke, or sneeze a tiny flame.
func _dragon_tick() -> void:
	if data.dragon_count() < Tune.DRAGON.QUIRK_AT:
		return
	if _next_smoke == 0.0:
		_next_smoke = _t + randf_range(Tune.DRAGON.QUIRK_EVERY[0] * 0.3, Tune.DRAGON.QUIRK_EVERY[1])
	if _t < _next_smoke or action != "idle" or is_asleep():
		return
	_next_smoke = _t + randf_range(Tune.DRAGON.QUIRK_EVERY[0], Tune.DRAGON.QUIRK_EVERY[1])
	dragon_quirk(randf() < 0.5)


func dragon_quirk(flame: bool) -> void:
	_nod = 1.0
	if flame:
		_shake_no = 0.4
		Sfx.play("sneeze", 1.2)
		var look := data.dragon_look("horns")
		garden.color_puff(mouth_point(), Tune.DRAGON.LOOKS.get(look, {"puff": Color("#ffb347")}).puff, 10)
		garden.color_puff(mouth_point(), Color("#ffd166"), 8)
		gesture({"head": 0.4, "wings": 0.8}, 0.4)
		Game.say("Achoo! %s sneezed a tiny %s flame. Dragons do that. 🐉" % [data.name, Tune.DRAGON.LOOKS.get(look, {"word": "golden"}).word])
	else:
		hop(1.5)
		Sfx.play("hic", 0.85)
		garden.color_puff(mouth_point(), Color("#b9b4c4"), 7)
		gesture({"head": -0.34, "wings": 0.4}, 0.25)
		Game.say("%s hiccuped a puff of dragon smoke. 🐉" % data.name)


# ---- Too much dye: quirks (Tune.DYE_BUZZ) ----

var _dye_check := 0.0
var _last_quirk := -99.0
var _fidget := 0.0


func _dye_tick(delta: float) -> void:
	_fidget = maxf(0.0, _fidget - delta)
	var tier := data.dye_tier()
	if tier == 0:
		return
	_dye_check += delta
	if _dye_check < Tune.DYE_BUZZ.CHECK_S:
		return
	_dye_check = 0.0
	if action != "idle" or is_asleep() or _t - _last_quirk < Tune.DYE_BUZZ.GAP_S:
		return
	if randf() > Tune.DYE_BUZZ.CHANCE[tier - 1]:
		return
	dye_quirk(tier)


## One quirk, picked from what its tier allows (or `force`, for testing).
func dye_quirk(tier: int, force := "") -> void:
	_last_quirk = _t
	var pool := ["burp", "burp", "fidget", "hiccups", "sneeze"]
	if tier >= 2:
		pool += ["zoomies", "zoomies", "shimmer"]
	if tier >= 3:
		pool += ["tummy", "tummy"]
	var q: String = force if force != "" else pool.pick_random()
	var dye := Color(data.dye_hex) if data.dye_hex != "" else Color("#c77dff")
	match q:
		"burp":
			_nod = 1.0
			Sfx.play("burp", randf_range(0.85, 1.1))
			garden.color_puff(mouth_point(), dye, 8)
			_burp()
			Game.say("%s let out a little %s burp. 🫧" % [data.name, _dye_word(dye)])
		"fidget":
			_fidget = 6.0
			Game.say("%s's tail won't keep still…" % data.name)
		"hiccups":
			var job := _start_job("hiccups")
			Game.say("%s has the hiccups! 🫧" % data.name)
			for i in 4:
				hop(1.5)
				Sfx.play("hic", randf_range(0.95, 1.15))
				garden.color_puff(mouth_point(), dye, 4)
				gesture({"head": -0.34, "wings": 0.4}, 0.25)
				if not await _wait(job, 0.8):
					return
			_done(job)
		"sneeze":
			_nod = 1.0
			_shake_no = 0.4
			Sfx.play("sneeze")
			garden.color_puff(mouth_point(), dye, 14)
			garden.color_puff(mouth_point(), Color.WHITE, 8)
			Game.say("Achoo! %s sneezed a cloud of %s glitter. ✨" % [data.name, _dye_word(dye)])
		"shimmer":
			var job := _start_job("shimmer")
			Game.say("%s shimmered %s for a moment… 🌈" % [data.name, _dye_word(dye)])
			var own := Color(data.color)
			for i in 30:
				var k := 0.5 + 0.5 * sin(i * 0.6)
				for mi in _skin:
					Look.param(mi, "main_color", own.lerp(dye, k * 0.75))
				if not await _wait(job, 0.07):
					apply_colors()
					return
			apply_colors()
			_done(job)
		"zoomies":
			var job := _start_job("zoomies")
			Game.say("%s has the zoomies! 💨💨" % data.name)
			_happy = 6.0
			for i in Tune.DYE_BUZZ.ZOOMIES_LAPS:
				var to: Vector3 = garden.random_lawn_point(position, Tune.DYE_BUZZ.ZOOMIES_REACH)
				if not await _walk(job, to, Tune.IDLE.RUN_SPEED * Tune.DYE_BUZZ.ZOOMIES_SPEED):
					return
				hop(2.0)
			data.rest = minf(data.rest, Tune.SLEEPY_AT - 1.0)
			Game.say("%s ran out of steam all at once and needs a nap. 😵‍💫" % data.name)
			_done(job, 0.0)
			nap()
		"tummy":
			data.tummy_ache_until = Time.get_unix_time_from_system() + Tune.DYE_BUZZ.TUMMY_MIN * 60.0
			var job := _start_job("ache")
			Sfx.play("yawn", 0.7)
			garden.float_text(self, "😖", Color.WHITE)
			Game.say("%s has a tummy ache from all that dye. It won't eat for a little while. 😖" % data.name)
			for i in 6:
				_shake_no = 0.25
				if not await _wait(job, 0.7):
					return
			_done(job)


## Up with its chin… and then, oh, excuse me: a paw to its mouth, head on one side.
func _burp() -> void:
	await gesture({"head": -0.36, "pitch": 0.08}, 0.45)
	if is_inside_tree() and action == "idle" and _pose_goal.is_empty():
		await gesture({"head": 0.2, "paw": 0.8, "tilt": 0.9}, 1.1)


func _dye_word(c: Color) -> String:
	for id in Tune.DYE.ORDER:
		if Tune.FRUITS["dye_" + id].color.to_html(false) == c.to_html(false):
			return id
	return "colorful"


func _start_job(what: String) -> int:
	_swimming = false
	_exercising = ""
	_on_back = false
	if action == "float":
		_blink = 0.0
	_job += 1
	_drop_held_fruit()
	_by_hand = false
	_next_fruit = ""
	_stop_walk()
	_perch_goal = 0.0
	strike({})
	_head_goal_up = 0.0
	if action in ["practice", "fly"]:   # (called away in mid-air, or from the pool)
		_lift_goal = 0.0
		_wade_goal = 0.0
		_flap = 0.0
	_run_in_place = false
	_cower_goal = 0.0
	_crouch_goal = 0.0
	_tilt_goal = 0.0
	_leaping = false
	if has_meta("again"):
		remove_meta("again")
	if _toy and _hold_goal > 0.0:
		_hold_goal = 0.0
	_free_toy()
	action = what
	return _job


## Takes up a pose, all of these 0 to 1 (or rad): "sit" on its behind, "pitch"
## nose up, "rear" up on its back legs, "flop" flat on its tummy, legs out
## front and back, "paw" one raised, "paws" both, "wings" spread, "tuck" wings folded away, "head" down
## (up if below 0), "tilt", "small" (squeezing through a door). {}: back to standing. still: like a statue.
func strike(pose: Dictionary, still := false) -> void:
	_pose_goal = pose
	_statue = still


## A pose for a moment, on top of whatever it's doing (gone if something else
## poses it meanwhile).
func gesture(pose: Dictionary, seconds: float) -> void:
	strike(pose)
	await get_tree().create_timer(seconds).timeout
	if is_same(_pose_goal, pose):
		strike({})


## How tall it stands, in the garden (m).
func height() -> float:
	if data.species != "triceratops" and _evolves():   # (its mesh's box has room for all its other shapes)
		return (float(Evolved.box(data.species, _evo, _grown if data.species == "blob" else 1.0)[3]) + _shape_lift) * _model.scale.x + taller()
	return (_body_mesh.transform * _body_mesh.mesh.get_aabb()).end.y * _model.scale.x if _body_mesh and _body_mesh.mesh else 1.3


func _alive(job: int) -> bool:
	return job == _job and is_inside_tree()


func _done(job: int, pause := -1.0) -> void:
	if not _alive(job):
		return
	action = "idle"
	strike({})
	_wade_goal = 0.0
	_cower_goal = 0.0
	_crouch_goal = 0.0
	_tilt_goal = 0.0
	_next_think = _t + (pause if pause >= 0.0 else randf_range(Tune.IDLE.WAIT_MIN, Tune.IDLE.WAIT_MAX))


func _stop_walk() -> void:
	if _walking:
		_walking = false
		_path.clear()
		walk_done.emit(false)


func _wait(job: int, seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return _alive(job)


## Walks to a spot (around the pond unless wading). False if interrupted.
func _walk(job: int, to: Vector3, speed: float, wade := false) -> bool:
	if not _alive(job):
		return false
	_set_off(to, speed, wade)
	var ok: bool = await walk_done
	return ok and _alive(job)


## Starts walking, without waiting to get there.
func _set_off(to: Vector3, speed: float, wade := false) -> void:
	var out: Vector3 = garden.pastimes.way_out(position)
	_path = garden.route(position if out == Vector3.INF else out, to, wade, _lift_goal > 0.3)
	if out != Vector3.INF:   # (out of the igloo first, by its door)
		_path.push_front(out)
	_headway = INF
	_stuck_s = 0.0
	var hurry := speed >= Tune.GAITS.HURRY
	_style = Gait.level(float(data.stats.get("run", 0)))
	if not hurry:
		_style = minf(_style, Tune.GAITS.STROLL)
	var pace: float = Gait.of(data, "fly").speed if _lift_goal > 0.3 else (Gait.of(data, "swim").speed if wade else Gait.at_level("run", _style).speed)
	_speed = speed * Tune.LITTLE.PACE * pace * (0.8 if wade else 1.0) * (Tune.LIFE.OLD_WALK if data.elder() else 1.0)
	_walking = true


## A leap to `to` (play.gd has made sure there's room). False if interrupted.
func leap(job: int, to: Vector3, high: float) -> bool:
	_stop_walk()
	if not _alive(job):
		return false
	var from := position
	var far := Vector2(to.x - from.x, to.z - from.z).length()
	var lasts := clampf(0.3 + far * 0.08, 0.32, 0.6)
	_face_toward(to)
	_leaping = true
	_air_k = 0.0
	_hop_v = 0.0
	_hop_y = 0.0
	while _air_k < 1.0:
		await get_tree().process_frame
		if not _alive(job):
			_leaping = false
			return false
		_air_k = minf(1.0, _air_k + get_process_delta_time() / lasts)
		position = from.lerp(Vector3(to.x, 0, to.z), _air_k)
		position.y = garden.ground_height(position)
		_spring = sin(_air_k * PI) * high * clampf(far * 0.6, 0.45, 1.0)
	_leaping = false
	_spring = 0.0
	_nod = 0.8
	garden.color_puff(position + Vector3(0, 0.12, 0), Color("#efe3c4"), 4)
	return true


## Where a ball it's carrying goes: in front of its mouth, or in its hands.
func ball_point(r: float) -> Vector3:
	var ahead := Vector3(sin(_face), 0, cos(_face))
	if has_hands():
		return _hands_point() + ahead * r * 0.55
	return mouth_point() + ahead * r * 0.7 - Vector3(0, r * 0.55, 0)


func _face_toward(p: Vector3) -> void:
	_face_goal = atan2(p.x - position.x, p.z - position.z)


func cancel() -> void:
	if action == "sleep" or action == "carried":
		return
	var job := _start_job("idle")
	_drop_held_fruit()
	action = "idle"
	_wade_goal = 0.0
	var out: Vector3 = garden.pastimes.way_out(position)
	if out != Vector3.INF:   # (not left standing in the igloo)
		action = "walk"
		await _walk(job, out, Tune.IDLE.WALK_SPEED)
		_done(job)


## Idle life: what it does when nobody's asking anything of it.
func _think() -> void:
	_next_think = _t + randf_range(Tune.IDLE.WAIT_MIN, Tune.IDLE.WAIT_MAX)
	if data.rest <= Tune.SLEEPY_AT:
		nap()
		return
	var playful: float = data.traits.get("playful", 0.4)
	if data.fullness < Tune.FALLEN.EAT_BELOW and not data.tummy_aching():
		var fruit: Node3D = garden.nearest_ground_fruit(position)
		if fruit and randf() < Tune.FALLEN.GRAZE_CHANCE:
			graze(fruit)
			return
	if data.fullness < Tune.IDLE.RAID_BELOW and not data.tummy_aching():
		var plant: Node3D = garden.plant_to_raid(self, randf() < 0.4 + playful * 0.2)
		if plant:
			raid(plant, false)
			return
	if garden.nature.think(self):   # (something only a dino like this would do)
		return
	if _sulk <= 0.0 and data.rest > 25.0 and data.fullness > 25.0 and garden.care.think(self):   # (a plant that's growing)
		return
	if data.rest > 30.0 and data.fullness > 25.0 and randf() < Tune.EXERCISE.CHANCE * (1.0 + playful + data.lean("brave")):
		exercise()
		return
	if _sulk <= 0.0 and randf() < (Tune.FLOAT.CHANCE if garden.floating_pals(self).is_empty() else Tune.FLOAT.JOIN) * (1.6 - data.rest / 100.0 + 0.5 * data.lean("shy") - 0.4 * data.lean("brave")):
		float_about()
		return
	if randf() < Tune.TOGETHER.PLAY_CHANCE * (0.5 + playful) and data.rest > 30.0 and data.fullness > 25.0:
		var prey: Dino = garden.play.prey_for(self) if randf() < Tune.POUNCE.STALK / Tune.TOGETHER.PLAY_CHANCE * data.lean("playful") else null
		if prey:
			garden.play.stalk(self, prey)
			return
		var mate: Dino = garden.play_partner(self)
		if mate:
			play_with(mate)
			return
	var M: Dictionary = Tune.MEAN
	if _sulk > 0.0:   # keeps to itself
		if randf() < 0.5:
			wander()
		return
	if data.traits.get("bossy", 0.0) >= M.BULLY_BOSSY and _t - _last_bully > M.BULLY_COOLDOWN and randf() < M.BULLY_CHANCE:
		var target: Dino = garden.bully_target(self)
		if target:
			bully(target)
			return
	var grumpy: bool = data.rest < M.BOTHER_REST or data.fullness < Tune.FRIENDS.GRUMPY_BELOW
	if grumpy and randf() < M.BOTHER_CHANCE:
		var noisy: Dino = garden.noisy_near(self, M.BOTHER_NEAR)
		if noisy:
			bothered_by(noisy)
			return
	var social: float = data.traits.get("social", 0.4)
	if randf() < Tune.FRIENDS.HELLO_CHANCE * (0.5 + social) * (1.0 - 0.5 * data.lean("shy")):
		var other: Dino = garden.hello_target(self)
		if other:
			say_hello(other)
			return
	if data.rest > 30.0 and data.fullness > 25.0 and randf() < Tune.TOGETHER.HUDDLE_CHANCE * (0.5 + social):
		var pals: Array[Dino] = garden.huddle_pals(self)
		if not pals.is_empty():
			garden.huddle(self, pals)
			return
	if garden.practice and data.rest > 45.0 and data.fullness > 35.0 and randf() < Tune.PRACTICE.OWN_CHANCE * (0.6 + playful) * (1.0 + 1.5 * bored()):
		garden.practice.use(self, "spar" if randf() < 0.4 and garden.practice._spar.is_empty() and garden.practice._partner(self) else ["lap", "swim", "fly", "power"].pick_random(), false)
		return
	var toy: Decor = garden.toy_for(self)
	if garden._bell and data.rest > 35.0 and data.fullness > 25.0 and position.distance_to(garden._bell.global_position) < Tune.PASTIMES.bell.NEAR \
			and GardenMap.side(position) == GardenMap.side(garden._bell.global_position) and randf() < Tune.PASTIMES.bell.CHANCE * (0.4 + playful + data.lean("curious")):
		garden.pastimes.bell(self)
		return
	if toy and toy.toy() in Pastimes.KINDS:
		if data.rest > 25.0 and data.fullness > 25.0 and randf() < garden.pastimes.keen(self, toy):
			play_with_toy(toy, false)
			return
	elif toy and data.rest > 30.0 and data.fullness > 25.0:
		var T: Dictionary = Tune.TOYS
		var chance: float = {"ball": T.BALL.PLAY_CHANCE, "bounce": T.TRAMPOLINE.PLAY_CHANCE, "run": T.TREADMILL.PLAY_CHANCE}.get(toy.toy(), 0.0)
		if randf() < chance * (0.5 + playful * 1.5) * (1.0 + 1.5 * bored()):
			play_with_toy(toy, false)
			return
	var box: Decor = garden.music_spot()
	if box and data.rest > 25.0:
		if position.distance_to(box.position) < Tune.DANCE.HEAR and randf() < Tune.DANCE.CHANCE * (0.5 + playful) * (1.0 + bored()):
			dance(box)
			return
	var r := randf()
	if r < Tune.IDLE.WALK_CHANCE:
		wander()
	elif r < Tune.IDLE.WALK_CHANCE + Tune.IDLE.HOP_CHANCE:
		hop()
	else:
		_face_goal = _face + randf_range(-1.6, 1.6)


func wander() -> void:
	var job := _start_job("walk")
	var to: Vector3 = garden.random_lawn_point(position)
	if randf() < data.lean("curious"):   # (a curious dino goes farther afield)
		var other: Vector3 = garden.random_lawn_point(position)
		if other.distance_to(position) > to.distance_to(position):
			to = other
	var was_side := GardenMap.side(position)
	var show_off := randf() < Tune.GAITS.SHOW_OFF * (Gait.level(float(data.stats.get("run", 0))) - 0.5) and data.rest > 35.0
	await _walk(job, to, Tune.IDLE.RUN_SPEED if show_off else Tune.IDLE.WALK_SPEED * randf_range(0.8, 1.15))
	if _alive(job) and GardenMap.side(position) != was_side:
		Game.live(data, "inspect")   # (across the bridge: what's over here?)
	_done(job)


## Trots over to the music (a boombox) and dances to the beat for a while
## (the moves are in _animate, timed by Music.beat). It gets better at it
## as it goes, faster beside a better dancer; clumsy dancers trip.
func dance(box: Decor, invited := false, asked := false) -> void:
	var job := _start_job("walk")
	var D: Dictionary = Tune.DANCE
	var spot := box.position
	if position.distance_to(spot) > D.RING[1] + 0.3:
		var to := spot
		for i in 12:
			var a := randf() * TAU
			var p: Vector3 = spot + Vector3(sin(a), 0, cos(a)) * randf_range(D.RING[0], D.RING[1])
			if GardenMap.on_lawn(p) and not garden.in_water(p, 0.6) and not garden.blocked(p, 0.5):
				to = p
				break
		if to == spot or not await _walk(job, to, Tune.IDLE.WALK_SPEED * 1.3):
			_done(job)
			return
	if not _alive(job):
		return
	_face_toward(spot)
	_happy = 0.6
	action = "dance"
	if not invited and randf() < D.INVITE_CHANCE:
		garden.invite_dance(self, box)
	var left := randf_range(D.SECONDS[0], D.SECONDS[1]) * (1.0 + 0.5 * bored())
	while left > 0.0:
		if not await _wait(job, D.TICK):
			return
		left -= D.TICK
		if not is_instance_valid(box) or not box.is_inside_tree() or box.has_meta("held"):
			break
		_dance_moment()
	if asked:
		Wishes.did(data, "dance")
	_done(job)


## Every couple of seconds of dancing: it learns (from a better dancer
## nearby if there is one), makes friends with whoever's dancing beside it,
## shows off if it's good, and might trip if it isn't.
func _dance_moment() -> void:
	var D: Dictionary = Tune.DANCE
	var near: Array = garden.dancers_near(self, D.NEAR)
	var teacher: Dino = null
	for o in near:
		if o.data.dance >= data.dance + D.TEACH_GAP and (teacher == null or o.data.dance > teacher.data.dance):
			teacher = o
	var learn: float = D.LEARN
	if teacher:
		learn *= D.TEACH_MULT
		data.befriend(teacher.data, D.TEACH_FRIENDS)
		if randf() < 0.2:
			_face_toward(teacher.position)   # (watch: like this!)
			teacher._face_toward(position)
			teacher.twirl()
			teacher.gesture({"wings": 1.0, "paw": 1.0, "head": -0.12}, 0.9)
			_nod = 1.0
	var before := data.dance
	data.dance = minf(100.0, data.dance + learn)
	for mark in [20.0, 40.0, 60.0, 80.0, 100.0]:
		if before < mark and data.dance >= mark:
			var words := {20.0: "is finding the beat", 40.0: "has some moves now", 60.0: "is a good dancer now",
				80.0: "is a great dancer", 100.0: "is a dancing star"}
			Game.say("%s %s! 💃%s" % [data.name, words[mark], (" (%s showed it how.)" % teacher.data.name) if teacher else ""])
	for o in near:
		if data.id < o.data.id:   # (one of each pair)
			var level := data.befriend(o.data, D.TOGETHER)
			if level != "":
				Game.say("%s and %s danced their way to %s. 💃🕺" % [data.name, o.data.name, level])
			if data.dance >= D.FANCY_AT and o.data.dance >= D.FANCY_AT and randf() < 0.25:
				twirl()   # in step together
				o.twirl()
				garden.float_text(self, "✨", Color("#ffd166"))
	if data.dance >= D.FANCY_AT and randf() < 0.25:
		twirl()
	if _oops <= 0.0 and randf() < D.TRIP * pow(1.0 - data.dance / 100.0, D.TRIP_POW):
		trip()


## A spin on the spot (a good dancer showing off).
func twirl() -> void:
	_twirl = 1.0
	hop(2.2)


## Oops: it trips over its own feet (a >~< face) and the others react.
func trip() -> void:
	_oops = Tune.DANCE.OOPS_S
	_lunge = 1.0
	hop(1.4)
	Sfx.play("bonk", 1.35)
	garden.float_text(self, "💫", Color("#ffd166"))
	garden.react_to_trip(self)


## Sulks a while: droopy tail, a wobbly mouth, slow steps, keeps to itself.
func sulk(seconds: float) -> void:
	_sulk = maxf(_sulk, seconds)


## A bonk with a swing of its head (it lands 0.3 s in).
func butt() -> void:
	_butt_t = 0.0
	get_tree().create_timer(0.2).timeout.connect(func(): _lunge = 0.8)


## How far up in the air it's flying (or about to): the camera goes up with it.
func altitude() -> float:
	return _lift_goal + (_hop_y * 0.6 if action == "fly" else 0.0)


## (exactly: to reach something; otherwise it's as high as suits its size)
func hop(height := 3.2, exactly := false) -> void:
	if _hop_y <= 0.0:
		_hop_v = height * (1.0 if exactly else Tune.LITTLE.HOPS)


# ---- Napping ----

## Curls up for a nap: in the nearest free cozy nest if there is one (it
## toddles over first), else right where it is.
func nap(nest: Decor = null) -> void:
	if is_asleep() or action == "to_nest":
		return
	if nest == null:
		var friend: Dino = garden.sleeping_good_friend(self)
		if friend:   # curl up beside a Good friend who's already asleep
			nap_beside(friend)
			return
		nest = garden.free_nest(self)
	if nest:
		_leave_nest()
		nest.user = self
		_nest = nest
		var job := _start_job("to_nest")
		var igloo := nest.toy() == "igloo"
		Game.say(("%s is sleepy and crawls into the igloo. 💤" if igloo else "%s is sleepy and toddles off to the cozy nest. 🪺") % data.name)
		var there: bool = await _walk(job, garden.pastimes._door(nest) if igloo else nest.position, Tune.IDLE.WALK_SPEED)
		if there and igloo:
			there = is_instance_valid(nest) and await garden.pastimes.tuck_in(self, job, nest)
		if not there:
			if _nest == nest and action != "sleep":
				_leave_nest()
			return
		if not igloo:
			_face_toward(garden.camera_position())
	elif garden.in_pond(position):   # (out of the water first)
		if not await _climb_out(_start_job("to_nest")):
			return
	_start_job("sleep")
	data.asleep = true
	Sfx.play("yawn")
	Game.say("%s is worn out and curled up for a nap. 💤" % data.name)
	if _in_igloo():   # (flat on its tummy, head out of the door: curled up it's wider than the way in)
		strike(garden.pastimes._duck(self))
	else:   # (there's only room for one in there)
		garden.invite_snuggle(self)


# ---- Toys (Tune.TOYS) ----

## Plays with a toy: chases a ball, bounces on a trampoline, runs on a
## treadmill. `asked`: you tapped it (so it says why not, if it can't).
func play_with_toy(toy: Decor, asked: bool) -> void:
	if toy.toy() in Pastimes.KINDS:
		garden.pastimes.use(self, toy, asked)
		return
	if asked and not _ready_to_train("play"):
		return
	match toy.toy():
		"ball":
			chase_ball(toy)
		"bounce":
			bounce_on(toy, asked)
		"run":
			run_treadmill(toy, asked)


func _free_toy() -> void:
	if _toy and is_instance_valid(_toy) and _toy.user == self:
		_toy.user = null
		_toy.running = false
	_toy = null


## Goes after the ball, pounces on it and bats it about (play.gd).
func chase_ball(ball: Decor) -> void:
	garden.play.play_ball(self, ball)


## How bored it is (0 to 1): it's only idled or wandered for a while.
func bored() -> float:
	return clampf(_idle_s / Tune.BORED.FULL_AFTER, 0.0, 1.0)


## How long a workout lasts: longer for a bored dino or one full of energy.
func _session_seconds(T: Dictionary) -> float:
	var energy := clampf((data.rest - 50.0) / 50.0, 0.0, 1.0)
	return randf_range(T.SECONDS[0], T.SECONDS[1]) * (1.0 + T.BORED_EXTRA * bored() + T.ENERGY_EXTRA * energy)


var _work_t := 0.0        # workout: seconds toward its next exp section...
var _work_s := 0.0        # ...and its next Stamina one
var _work_with := {}      # dino ids it's worked out beside this session (said once)

## A workout's seconds: one exp section every EXP_EVERY (sooner side by
## side with someone on a treadmill, soonest against a rival), Stamina now
## and then, and Rest and Fullness by the second. False once it's worn out.
func _workout_tick(T: Dictionary, stat: String, dt: float) -> bool:
	data.change("rest", -T.REST_PER_S * dt)
	data.change("fullness", -T.FULLNESS_PER_S * dt)
	var every: float = T.EXP_EVERY
	if stat == "run":
		var G: Dictionary = Tune.TOYS.GROUP
		var mates: Array = garden.workout_mates(self)
		var rival := false
		for m in mates:
			if data.rivalry(m.data) >= G.RIVAL_AT or data.friendship(m.data) < 0.0:
				rival = true
		every = (G.RIVAL_EXP_EVERY if rival else G.EXP_EVERY) if not mates.is_empty() else every
		_speed = float(T.SPEED) * (G.SPEED_UP if not mates.is_empty() else 1.0)
		if _toy:
			_toy.pace = _speed / float(T.SPEED)
		for m in mates:
			if not _work_with.has(m.data.id):
				_work_with[m.data.id] = true
				if not m._work_with.has(data.id):
					Game.say(("%s and %s are trying to out-run each other! 🔥" if rival else "%s and %s are working out side by side! 💪") % [data.name, m.data.name])
	_work_t += dt
	_work_s += dt
	if _work_t >= every:
		_work_t -= every
		Game.train(data, stat, 1)
		if stat == "run":
			_together_tick()
	if _work_s >= T.STAMINA_EVERY:
		_work_s -= T.STAMINA_EVERY
		Game.train(data, "stamina", 1)
	return data.rest > T.STOP_REST


## Side by side on the treadmills: pals get closer, and pairs who don't
## get along grow into rivals (with a little grudging respect).
func _together_tick() -> void:
	var G: Dictionary = Tune.TOYS.GROUP
	for m in garden.workout_mates(self):
		if data.id > m.data.id:
			continue   # (one of each pair does it)
		var was_rivals: bool = data.rivalry(m.data) >= G.RIVAL_AT
		var level := ""
		if data.friendship(m.data) >= 0.0:
			level = data.befriend(m.data, G.FRIENDS)
			data.rival_with(m.data, G.RIVALRY * 0.25)   # (friendly rivals)
			if randf() < 0.25:
				garden.float_text(self if randf() < 0.5 else m, ["💪", "😄", "💨"].pick_random(), Color("#ffd166"))
		else:
			data.rival_with(m.data, G.RIVALRY)
			level = data.befriend(m.data, G.RESPECT)
			if randf() < 0.3:
				garden.float_text(self if randf() < 0.5 else m, ["😤", "🔥", "💢"].pick_random(), Color("#ff7a45"))
		if not was_rivals and data.rivalry(m.data) >= G.RIVAL_AT:
			Game.say("%s and %s are Rivals now: they push each other to train harder! 🔥" % [data.name, m.data.name])
		if level != "":
			Game.say("%s and %s: %s now." % [data.name, m.data.name, level])


## Climbs onto the trampoline and bounces (flapping its wings at the top):
## a Fly exp section every few seconds of bouncing.
func bounce_on(tr: Decor, asked: bool) -> void:
	var T: Dictionary = Tune.TOYS.TRAMPOLINE
	if tr.user and is_instance_valid(tr.user) and tr.user != self:
		if asked:
			Game.say("%s is bouncing on it right now. Wait for a turn! 🤸" % tr.who())
		return
	var job := _start_job("to_toy")
	tr.user = self
	_toy = tr
	var side := position - tr.position
	side.y = 0.0
	var edge := tr.position + (side.normalized() if side.length() > 0.1 else Vector3.BACK) * (tr.radius() + 0.4)
	if not await _walk(job, edge, Tune.IDLE.RUN_SPEED):
		return
	# Up onto the mat.
	hop(3.6, true)
	if not await _wait(job, 0.25):
		return
	if not is_instance_valid(tr):   # (it's been put away)
		_done(job)
		return
	position = Vector3(tr.position.x, position.y, tr.position.z)
	_perch_goal = float(T.MAT) * tr.fit()
	action = "bounce"
	_face_toward(garden.camera_position())
	if asked:
		Game.say("%s is bouncing on the trampoline! 🤸" % data.name)
	_happy = 3.0
	_work_t = 0.0
	_work_s = 0.0
	var left := _session_seconds(T)
	var i := 0
	while left > 0.0:
		if not await _wait(job, 0.12):
			return
		if not is_instance_valid(tr):   # (it's been put away)
			_done(job)
			return
		tr.squash()
		if tr.info.get("cloud", false):
			garden.color_puff(tr.position + Vector3(0, float(T.MAT) * tr.fit() + 0.1, 0), Color(T.PUFFS[i % T.PUFFS.size()]), 7)
		hop(float(T.HOP) * randf_range(0.85, 1.05), true)
		_flap = 0.7
		_happy = maxf(_happy, 1.0)
		i += 1
		if i % 3 == 0:
			_face_goal = _face + randf_range(-1.2, 1.2)   # a twist in the air
		var air := 2.0 * float(T.HOP) / 14.0
		if not await _wait(job, air):
			return
		left -= air + 0.12
		if not _workout_tick(T, "fly", air + 0.12):
			break
	# And off again.
	data.change("affection", T.AFFECTION)
	Game.live(data, "bounce")
	if asked:
		Wishes.did(data, "bounce")
	hop(4.0)
	_perch_goal = 0.0
	_free_toy()
	await _walk(job, edge, Tune.IDLE.WALK_SPEED)
	_done(job, 1.0)


## Hops onto the treadmill and runs on it, the belt sliding under it: a Run
## exp section every few seconds (sooner racing someone on the next one).
func run_treadmill(tm: Decor, asked: bool) -> void:
	var T: Dictionary = Tune.TOYS.TREADMILL
	if tm.user and is_instance_valid(tm.user) and tm.user != self:
		if asked:
			Game.say("%s is on the treadmill right now. Wait for a turn! 🏃" % tm.who())
		return
	var job := _start_job("to_toy")
	tm.user = self
	_toy = tm
	var across: Vector3 = tm.global_transform.basis.z.normalized()
	var beside: Vector3 = tm.position + across * 0.75 * (1.0 if (position - tm.position).dot(across) >= 0.0 else -1.0)
	if not await _walk(job, beside, Tune.IDLE.WALK_SPEED * 1.3):
		return
	hop(4.0)
	if not await _wait(job, 0.25):
		return
	if not is_instance_valid(tm):   # (it's been put away)
		_done(job)
		return
	position = Vector3(tm.position.x, position.y, tm.position.z)
	_perch_goal = float(T.BELT) * tm.fit()
	var ahead: Vector3 = tm.global_transform.basis.x
	_face_goal = atan2(ahead.x, ahead.z)
	action = "treadmill"
	_speed = float(T.SPEED)
	_run_in_place = true
	tm.running = true
	if asked:
		Game.say("%s is running on the treadmill! 🏃💨" % data.name)
	_happy = 3.0
	_work_t = 0.0
	_work_s = 0.0
	_work_with.clear()
	if randf() < Tune.TOYS.GROUP.INVITE_CHANCE:
		garden.invite_workout(self, tm)
	var left := _session_seconds(T)
	while left > 0.0:
		if not await _wait(job, 0.25):
			return
		if not is_instance_valid(tm):   # (it's been put away)
			_done(job)
			return
		left -= 0.25
		if not _workout_tick(T, "run", 0.25):
			break
	_run_in_place = false
	tm.running = false
	tm.pace = 1.0
	data.change("affection", T.AFFECTION)
	if asked:
		Wishes.did(data, "run")
	hop(4.0)
	_perch_goal = 0.0
	_free_toy()
	await _walk(job, beside, Tune.IDLE.WALK_SPEED)
	_done(job, 1.0)


# ---- Grumpy moments and bullying (Tune.MEAN) ----

## Tired or grumpy, and another dino's racket gets on its nerves.
func bothered_by(noisy: Dino) -> void:
	var M: Dictionary = Tune.MEAN
	var job := _start_job("huff")
	_face_toward(noisy.position)
	_shake_no = 1.0
	garden.float_text(self, "💢", Color("#e5533d"))
	var level := data.befriend(noisy.data, M.BOTHER)
	Game.say("%s is %s, and %s's %s is getting on its nerves. 💢%s" % [data.name,
		"tired" if data.rest < M.BOTHER_REST else "hungry", noisy.data.name,
		{"dance": "dancing", "bounce": "bouncing", "treadmill": "thumping on the treadmill"}.get(noisy.action, "racket"),
		(" %s now." % level) if level != "" else ""])
	if not await _wait(job, 1.2):
		return
	# Off somewhere quieter.
	var away := position + (position - noisy.position).normalized() * 4.0
	await _walk(job, garden.clamp_to_lawn(away), Tune.IDLE.WALK_SPEED)
	_done(job)


## A bossy dino that really doesn't get along with another pushes it around.
## Someone may step in (garden.defender_for); if nobody does, it sulks.
func bully(target: Dino) -> void:
	var M: Dictionary = Tune.MEAN
	_last_bully = _t
	var job := _start_job("bully")
	var to := target.position + (position - target.position).normalized() * 0.65
	if not await _walk(job, garden.clamp_to_lawn(to), Tune.IDLE.RUN_SPEED * 0.85):
		return
	if not is_instance_valid(target) or target.is_asleep() or not target.is_free():
		_done(job)
		return
	var tjob := target._start_job("bullied")
	_face_toward(target.position)
	target._face_toward(position)
	hop(2.0)
	_lunge = 1.0
	Sfx.play("bonk", 0.8)
	garden.float_text(self, "😠", Color("#e5533d"))
	var push := (target.position - position) * Vector3(1, 0, 1)
	push = push.normalized() * 0.8 if push.length() > 0.05 else Vector3.BACK * 0.8
	var start := target.position
	var t := 0.0
	while t < 0.3:   # shoved back a step
		await get_tree().create_timer(0.03).timeout
		t += 0.03
		if not (_alive(job) and target._alive(tjob)):
			return
		target.position = garden.clamp_to_lawn(start + push * t / 0.3)
	target._shake_no = 0.6
	target.sulk(2.0)
	garden.float_text(target, "😢", Color("#7fb8f0"))
	target.data.change("affection", M.BULLY_AFFECTION)
	Game.say("%s is pushing %s around. 😠" % [data.name, target.data.name])
	if not await _wait(job, 0.9):
		if target._alive(tjob):
			target._done(tjob)
		return
	var defender: Dino = garden.defender_for(target, self)
	var stood := false
	if defender:
		stood = await defender.stand_up_for(target, self)
	if stood and _alive(job):
		var level := target.data.befriend(defender.data, M.DEFEND_FRIENDS)
		data.befriend(defender.data, M.DEFEND_SOUR)
		defender.data.traits["brave"] = minf(1.0, defender.data.traits.get("brave", 0.4) + M.BRAVE_UP)
		target._sulk = 0.0
		target._happy = 2.0
		defender._happy = 2.0
		if randf() < M.BACK_DOWN + (defender.data.traits.get("brave", 0.4) - 0.5) * 0.6:
			data.traits["bossy"] = maxf(0.0, data.traits.get("bossy", 0.0) - M.BOSSY_DOWN)
			_shake_no = 0.8
			garden.float_text(self, "😳", Color.WHITE)
			Game.say("%s stood up for %s, and %s backed off. 💛%s" % [defender.data.name, target.data.name, data.name,
				(" %s and %s: %s now." % [target.data.name, defender.data.name, level]) if level != "" else ""])
		else:
			garden.float_text(self, "😤", Color("#e5533d"))
			garden.float_text(defender, "💢", Color("#e5533d"))
			Game.say("%s stood up for %s! A huffy stand-off, then %s stomps away. 😤" % [defender.data.name, target.data.name, data.name])
		defender._done(defender._job, 1.5)
		if target._alive(tjob):
			target._done(tjob, 1.0)
		if await _wait(job, 0.6):
			var away := position + (position - target.position).normalized() * 5.0
			await _walk(job, garden.clamp_to_lawn(away), Tune.IDLE.WALK_SPEED * 1.2)
		_done(job, 2.0)
		return
	# Nobody stepped in.
	var lv := data.befriend(target.data, M.BULLY_SOUR)
	target.data.traits["shy"] = minf(1.0, target.data.traits.get("shy", 0.4) + 0.01)
	if target._alive(tjob):
		target.sulk(M.SULK_S)
		target._done(tjob, 0.3)
		target.wander()
	Game.say("%s is upset and wanders off. 😢%s" % [target.data.name, (" %s and %s: %s." % [data.name, target.data.name, lv]) if lv != "" else ""])
	_done(job, 2.0)


## Rushes over, steps between them and stands tall. True if it got there.
func stand_up_for(target: Dino, bully_dino: Dino) -> bool:
	var job := _start_job("defend")
	Game.say("%s rushes over to stand up for %s! ✋" % [data.name, target.data.name])
	var mid := (target.position + bully_dino.position) * 0.5
	var side := (bully_dino.position - target.position).cross(Vector3.UP).normalized() * 0.45
	if not await _walk(job, garden.clamp_to_lawn(mid + side), Tune.IDLE.RUN_SPEED):
		return false
	if not (is_instance_valid(bully_dino) and is_instance_valid(target)):
		return false
	_face_toward(bully_dino.position)
	bully_dino._face_toward(position)
	hop(3.0)
	_happy = 0.0
	strike({"rear": 0.38, "head": 0.12, "wings": 1.0, "paws": 1.0}, true)   # as tall as it'll go, paws up: that's enough
	Sfx.play("hop", 0.8)
	return await _wait(job, 1.0)


func _in_igloo() -> bool:
	return _nest != null and is_instance_valid(_nest) and _nest.toy() == "igloo"


func _leave_nest() -> void:
	if _nest and is_instance_valid(_nest) and _nest.user == self:
		_nest.user = null
	_nest = null
	_slept = 0.0


## Testing: walks somewhere (across the bridge if need be).
func walk_to_test(to: Vector3) -> void:
	var job := _start_job("walk")
	await _walk(job, to, Tune.IDLE.WALK_SPEED)
	_done(job)


func wake(early := false) -> void:
	if not is_asleep():
		_leave_nest()
		return
	var cozy: bool = _slept >= Tune.COZY.NAP
	_leave_nest()
	if snuggle_with and is_instance_valid(snuggle_with) and snuggle_with.snuggle_with == self:
		snuggle_with.snuggle_with = null
	snuggle_with = null
	data.asleep = false
	action = "idle"
	_next_think = _t + 1.5
	if early:
		# Woken early: a little grumpy, more the less rested it is.
		var penalty := maxf(1.0, Tune.WAKE_PENALTY_MAX * (1.0 - data.rest / Tune.NEED_MAX))
		data.change("affection", -penalty)
		Game.say("%s got woken up early and is a little grumpy. (💕 -%d)" % [data.name, roundi(penalty)])
	elif cozy:
		data.cozy = Tune.COZY.MINUTES
		Game.say("%s woke up cozy and well rested! ☀️" % data.name)
		_big_stretch()
	else:
		Game.say("%s woke up, fully rested! ☀️" % data.name)


## A long, happy stretch after a good nap: down in front with its head up, a shake
## of its wings, and it's ready for anything.
func _big_stretch() -> void:
	_next_think = _t + 3.0
	var job := _start_job("idle")
	strike({"pitch": 0.2, "head": -0.3, "wings": 0.3})
	if not await _wait(job, 0.9):
		return
	strike({"rear": 0.14, "head": -0.2, "wings": 1.0, "paws": 0.6})
	_happy = 1.8
	hop(2.2)
	if await _wait(job, 0.7):
		strike({})


# ---- Touch ----

func pet() -> void:
	Sfx.play("pet")
	_flash = 1.0
	if action == "cocoon":
		Game.say("Something's stirring inside %s's cocoon… %s" % [data.name, "💙" if data.cocoon_kind == "" else "💗"])
		return
	if is_asleep():
		data.change("affection", 1)   # gentle enough that it stays asleep
		return
	data.change("affection", Tune.TOUCH.PET_AFFECTION)
	data.bond = minf(100.0, data.bond + 0.05)
	_happy = 1.2
	Game.live(data, "pet")
	garden.wishes.remind(self)
	Wishes.did(data, "pets")
	garden.float_text(self, "♥", Color("#f06292"))
	if data.is_shy():
		_shy_pet()
	if action == "walk" or action == "idle":
		_start_job("idle")
		_next_think = _t + Tune.IDLE.QUIET_AFTER_ACTION
		_face_goal = atan2(garden.camera_position().x - position.x, garden.camera_position().z - position.z)


## A shy dino being petted: wary of you at first, and head over heels once
## it trusts you (DinoData.trust).
func _shy_pet() -> void:
	var t := data.trust()
	if t < Tune.NATURE.WARY_BELOW:
		_happy = 0.3
		if randf() < 0.4 and is_free():
			hop(1.4)
			_shake_no = 0.3
			garden.float_text(self, "😳", Color.WHITE)
			if randf() < 0.3:
				Game.say("%s is still a little shy of you. Be gentle, and give it time. 🌱" % data.name)
	elif t >= 0.98:
		_happy = 2.5
		_love = 2.5
		data.change("affection", 2.0)
		if not data.trusts:
			data.trusts = true
			hop(3.0)
			garden.float_text(self, "💞", Color("#f06292"))
			Sfx.play("level")
			Game.say("%s isn't shy of you any more: it trusts you completely! 💞" % data.name)


# ---- Friends ----

## Goes over to another dino to say hi: a happy hop and a bit closer as
## friends, unless one of them is grumpy (hungry or tired), when it may
## turn into a squabble instead.
func say_hello(other: Dino) -> void:
	var job := _start_job("hello")
	var to := other.position + (position - other.position).normalized() * 0.7
	if not await _walk(job, garden.clamp_to_lawn(to), Tune.IDLE.WALK_SPEED * 1.1):
		_done(job)
		return
	if not is_instance_valid(other) or other.is_asleep() or not other.is_free():
		_done(job)
		return
	_face_toward(other.position)
	other._face_toward(position)
	var grumpy_at: float = Tune.FRIENDS.GRUMPY_BELOW
	var grumpy := data.fullness < grumpy_at or data.rest < grumpy_at or other.data.fullness < grumpy_at or other.data.rest < grumpy_at
	var level := ""
	if grumpy and randf() < Tune.FRIENDS.SQUABBLE_CHANCE:
		level = data.befriend(other.data, Tune.FRIENDS.SQUABBLE)
		_shake_no = 1.0
		other._shake_no = 1.0
		Sfx.play("bonk")
		garden.float_text(self, "💢", Color("#e5533d"))
		Game.say("%s and %s squabbled. Someone's grumpy… 💢" % [data.name, other.data.name])
	else:
		level = _hi(other)
	if level != "":
		Game.say("%s and %s: %s now." % [data.name, other.data.name, level])
	await _wait(job, 1.2)
	_done(job)


## Hi! Returns the friendship they've just reached, if any.
func _hi(other: Dino) -> String:
	Game.live(data, "hello")
	_happy = 1.5
	other._happy = 1.5
	hop(2.4)
	if other.action in ["idle", "walk", "hello", "dance"]:   # (not in the water, or on a trampoline)
		other.hop(2.4)
	Sfx.play("pet")
	garden.float_text(self, "♪", Color("#7fb8f0"))
	return data.befriend(other.data, Tune.FRIENDS.HELLO * data.warmth(other.data) * other.data.warmth(data))


## It wished to see this friend, and you're making it happen: it goes after it
## wherever it's off to. A friend that's only pottering about stops for it; one
## that's in the middle of something (eating, bouncing, in the pond) is greeted
## as it goes on. They're too glad to squabble.
func go_see(other: Dino) -> void:
	var F: Dictionary = Tune.FRIENDS
	var job := _start_job("hello")
	var until := _t + float(F.SEE_S)
	_seeing = other
	_seeing_until = until
	while true:
		if not is_instance_valid(other) or other.action in F.SEE_NOT:
			if is_instance_valid(other):
				Game.say("%s is %s just now. Try again in a little while." % [other.data.name, other.busy_with()])
			_done(job)
			return
		var away := Vector2(other.position.x - position.x, other.position.z - position.z).length()
		if away < (F.SEE_NEAR if not garden.in_water(other.position) else F.SEE_OVER_WATER):
			break
		if _t > until:
			Game.say("%s couldn't catch up with %s. Try again in a little while." % [data.name, other.data.name])
			_done(job)
			return
		var to: Vector3 = garden.clamp_to_lawn(other.position + (position - other.position).normalized() * 0.7)
		if garden.in_water(to, 0.3):
			to = GardenMap.nearest_dry(other.position, 0.6)
		if not _walking or to.distance_to(_going_to) > 0.7:   # (it's moved on: after it)
			_going_to = to
			_set_off(to, F.SEE_SPEED)
		if not await _wait(job, 0.15):
			return
	_stop_walk()
	_seeing_until = _t + 4.0
	_face_toward(other.position)
	var stops: bool = other.action in F.SEE_STOPS
	var theirs := other._start_job("hello") if stops else -1
	if stops or other.action == "idle":
		other._face_toward(position)
	var level := _hi(other)
	Wishes.did(data, "pal", other.data.id)
	Wishes.did(other.data, "pal", data.id)
	if level != "":
		Game.say("%s and %s: %s now." % [data.name, other.data.name, level])
	await _wait(job, 1.2)
	if stops and is_instance_valid(other):
		other._done(theirs)
	_done(job)


## Whether it's off to see this friend, or just has.
func sees(other: Dino) -> bool:
	return is_instance_valid(_seeing) and _seeing == other and _t < _seeing_until


## What it's up to, when that's why it can't be called on.
func busy_with() -> String:
	return {"sleep": "asleep", "cocoon": "in its cocoon", "fly": "up in the air", "practice": "out on the race track", "spar": "sparring", "party": "at a party"}.get(action, "busy")


# ---- Together ----

func snuggled() -> bool:
	return snuggle_with != null and is_instance_valid(snuggle_with) and is_asleep() \
		and snuggle_with.is_asleep() and snuggle_with.snuggle_with == self


## Toddles over and curls up beside a Good friend who's napping: in a free nest
## close to it if there is one, else on the grass at its side.
func nap_beside(friend: Dino) -> void:
	var nest: Decor = garden.nest_beside(friend, self)
	_leave_nest()
	if nest:
		nest.user = self
		_nest = nest
	var job := _start_job("to_nest")
	# Side by side as you see them (to the friend's left or right on screen).
	var side: Vector3 = garden._cam_right()
	if side.dot(position - friend.position) < 0.0:
		side = -side
	var spot: Vector3 = garden.clamp_to_lawn(friend.position + side * 1.7 * (data.size() + friend.data.size()) * 0.5)
	if not await _walk(job, nest.position if nest else spot, Tune.IDLE.WALK_SPEED):
		if nest and _nest == nest and action != "sleep":
			_leave_nest()
		return
	if not is_instance_valid(friend) or not friend.is_asleep():
		_leave_nest()
		_done(job)
		nap()
		return
	_face_toward(garden.camera_position() if nest else friend.position)
	_start_job("sleep")
	data.asleep = true
	snuggle_with = friend
	friend.snuggle_with = self
	Sfx.play("yawn")
	garden.float_text(self, "💞", Color("#f06292"))
	Snaps.take(garden, "nap", [self, friend], Tune.BOOK.MOMENTS.nap.say % [friend.data.name, data.name], 2.0, 1.2)
	Game.say(("%s curled up in the nest next to %s. 💞💤" if nest else "%s curled up next to %s for a nap together. 💞💤") % [data.name, friend.data.name])


## How far its nose is in front of its middle (m), measured on its skin
## standing still (the mesh's own box counts its neck stretched out too).
static var _noses := {}

func nose() -> float:
	var kind := model_name(data)
	if not _noses.has(kind) and _body_mesh and _body_mesh.mesh:
		var front := 0.0
		for v: Vector3 in _body_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			front = maxf(front, (_body_mesh.transform * v).z)
		_noses[kind] = front
	return (float(_noses.get(kind, _foot_front)) + Grown.move().z * _grown + Evolved.head(data.species, _evo).z) * _model.scale.x


## Joins a huddle (garden.huddle): walks to its place in the circle and
## turns to the middle. False if something else came up.
func join_huddle(job: int, spot: Vector3, middle: Vector3) -> bool:
	var out := (spot - middle).normalized()
	if not await _walk(job, garden.clamp_to_lawn(spot + out * 0.5), Tune.IDLE.WALK_SPEED * 1.3):   # (comes in from outside the circle)
		return false
	_face_toward(middle)
	if not await _wait(job, 0.35):
		return false
	var tw := create_tween()   # …and shuffles in, nose first
	tw.tween_property(self, "position", Vector3(spot.x, garden.ground_height(spot), spot.z), 0.5).set_trans(Tween.TRANS_SINE)
	return await _wait(job, 0.5)


## Tag: runs off with a friend in tow, then they swap, a few times over.
func play_with(friend: Dino) -> void:
	var job := _start_job("play_tag")
	var fjob := friend._start_job("play_tag")
	friend._face_toward(position)
	_face_toward(friend.position)
	Game.say("%s wants to play tag with %s! 🏃" % [data.name, friend.data.name])
	hop(2.6)
	friend.hop(2.6)
	if not await _wait(job, 0.6):
		friend._done(fjob)
		return
	var rounds := randi_range(Tune.TOGETHER.PLAY_ROUNDS[0], Tune.TOGETHER.PLAY_ROUNDS[1])
	var runner: Dino = self
	var chaser: Dino = friend
	for r in rounds:
		var reach: float = Tune.TOGETHER.PLAY_REACH
		var to: Vector3 = garden.random_lawn_point(runner.position, reach)
		var run_speed: float = Tune.IDLE.RUN_SPEED * 0.8
		var rjob := job if runner == self else fjob
		var cjob := fjob if runner == self else job
		var behind := to + (chaser.position - to).normalized() * 0.85   # (a paw's reach away)
		chaser._chase(cjob, garden.clamp_to_lawn(behind), run_speed * 0.95)
		if not await runner._walk(rjob, to, run_speed):
			break
		# Wait for the chaser to catch up, then "tag!" and swap.
		var waited := 0.0
		while chaser._walking and waited < 3.0 and _alive(job) and friend._alive(fjob):
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		if not (_alive(job) and friend._alive(fjob)):
			break
		chaser._face_toward(runner.position)
		runner._face_toward(chaser.position)
		var gap := chaser.position.distance_to(runner.position)
		if gap > 1.1 and gap < 2.6 and randf() < Tune.POUNCE.TAG_POUNCE and garden.play._clear(chaser, runner.position):   # got you!
			chaser._crouch_goal = 1.0
			if not await chaser._wait(cjob, 0.45):
				break
			chaser._crouch_goal = 0.0
			if not await chaser.leap(cjob, chaser.position.lerp(runner.position, 1.0 - 0.75 / gap), 0.7):
				break
		else:
			chaser.hop(2.8)
		runner._happy = 1.0
		chaser._happy = 1.0
		Sfx.play("pet", randf_range(1.1, 1.3))
		chaser.strike({"paw": 1.0, "head": 0.14, "pitch": 0.06})   # a tap with its paw: you're it!
		runner.strike({"wings": 1.0, "head": -0.24})
		runner.hop(2.0)
		if not await _wait(job, 0.5):
			break
		chaser.strike({})
		runner.strike({})
		var swap := runner
		runner = chaser
		chaser = swap
	if _alive(job) and friend._alive(fjob):
		var level := data.befriend(friend.data, Tune.TOGETHER.PLAY_FRIENDS * data.warmth(friend.data) * friend.data.warmth(data))
		for d in [self, friend]:
			Game.train(d.data, "run", 1)
			Game.train(d.data, "stamina", 1)
			d.data.change("affection", 4.0)
			Game.live(d.data, "tag")
			d._happy = 2.0
		Game.say("%s and %s had a great game of tag! 😄%s" % [data.name, friend.data.name, (" %s now." % level) if level != "" else ""])
		friend._done(fjob, 2.0)
		_done(job, 2.0)
	else:
		if friend._alive(fjob):
			friend._done(fjob)
		_done(job)


## (Running after the other one in tag: a walk inside its own job.)
func _chase(job: int, to: Vector3, speed: float) -> void:
	await _walk(job, to, speed)


## Brings a hungry friend a fruit: off the grass (`fruit`), or shaken from
## a ripe tree or bush (`plant`).
func share_fruit(friend: Dino, fruit: Node3D, plant: Plant) -> void:
	var job := _start_job("share")
	var id := ""
	if fruit:
		fruit.set_meta("claimed", self)
		if not await _walk(job, _beside(fruit), Tune.IDLE.WALK_SPEED * 1.2) or not is_instance_valid(fruit) or not fruit.is_inside_tree():
			if is_instance_valid(fruit):
				fruit.remove_meta("claimed")
			_done(job)
			return
		# Down to pick it up: head to the grass, or reaching with its hands.
		_face_toward(fruit.global_position)
		_munch_goal = 0.0 if has_hands() else 1.0
		_stoop_goal = 1.0 if has_hands() else 0.0
		_hold_goal = _stoop_goal
		if not await _wait(job, 0.45) or not is_instance_valid(fruit) or not fruit.is_inside_tree():
			if is_instance_valid(fruit):
				fruit.remove_meta("claimed")
			_done(job)
			return
		id = fruit.get_meta("fruit")
		garden.remove_ground_fruit(fruit)
		_munch_goal = 0.0
		_stoop_goal = 0.0
	else:
		if not await _walk(job, plant.front_spot(position), Tune.IDLE.WALK_SPEED * 1.2):
			return
		_face_toward(plant.position)
		plant.shake()
		var got: Array = plant.take_ripe(1)
		if got.is_empty():
			_done(job)
			return
		id = got[0][0]
	_carry_fruit(id)
	var drop: Vector3 = friend.position + (position - friend.position).normalized() * 0.9 * (data.size() + friend.data.size()) * 0.5
	if not await _walk(job, garden.clamp_to_lawn(drop), Tune.IDLE.WALK_SPEED * 1.1):
		return
	_drop_held_fruit()
	if not is_instance_valid(friend) or friend.is_asleep() or not (friend.is_free() or friend.action == "eat"):
		garden.drop_loose_fruit(id, mouth_point())   # nobody to give it to: it goes on the grass
		_done(job)
		return
	_face_toward(friend.position)
	_happy = 1.5
	var fav: bool = Game.base_fruit(id) == friend.data.favorite
	var level := data.befriend(friend.data, Tune.TOGETHER.SHARE_FRIENDS * (2.0 if fav else 1.0))
	Game.say("%s brought %s a %s! 💛%s%s" % [data.name, friend.data.name,
		Tune.FRUITS.get(Game.base_fruit(id), {"label": "fruit"}).label.to_lower(),
		" Its favorite! 💖" if fav else "", (" %s now." % level) if level != "" else ""])
	friend.receive_fruit(id, self, mouth_point())
	_done(job, 1.5)


func receive_fruit(id: String, from: Dino, at: Vector3) -> void:
	var job := _start_job("eat")
	_face_toward(from.position)
	_happy = 1.5
	await eat_bites(job, id, at)
	_done(job)


## Two dinos walked into each other: a bonk, then they either laugh it off
## or one's cross about it. (Called on one of them; it handles both.)
func bonk_into(other: Dino) -> void:
	var job := _start_job("bonk")
	var ojob := other._start_job("bonk")
	var away := (position - other.position) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.05 else Vector3.RIGHT
	_face_toward(other.position)
	other._face_toward(position)
	hop(2.0)
	other.hop(2.0)
	Sfx.play("bonk")
	garden.float_text(self, "💫", Color("#ffd166"))
	var start_a := position
	var start_b := other.position
	var t := 0.0
	while t < 0.3:   # both bounce back a little
		await get_tree().create_timer(0.03).timeout
		t += 0.03
		if not (_alive(job) and is_instance_valid(other) and other._alive(ojob)):
			_done(job)   # (one of them's been called away: the other's free too)
			if is_instance_valid(other):
				other._done(ojob)
			return
		position = garden.clamp_to_lawn(start_a + away * 0.35 * t / 0.3)
		other.position = garden.clamp_to_lawn(start_b - away * 0.35 * t / 0.3)
	if not await _wait(job, 0.5) or not is_instance_valid(other) or not other._alive(ojob):
		_done(job)
		if is_instance_valid(other):
			other._done(ojob)
		return
	var T: Dictionary = Tune.TOGETHER
	var mood := 0.0
	for d in [self, other]:
		var grumpy: bool = d.data.fullness < Tune.FRIENDS.GRUMPY_BELOW or d.data.rest < Tune.FRIENDS.GRUMPY_BELOW
		mood += (d.data.traits.get("playful", 0.4) - d.data.traits.get("shy", 0.4)) * 0.25 - (0.25 if grumpy else 0.0)
	var laugh := clampf(T.BONK_LAUGH + data.friendship(other.data) / 150.0 + mood, 0.1, 0.95)
	var level := ""
	if randf() < laugh:
		level = data.befriend(other.data, T.BONK_GIGGLE)
		_happy = 2.0
		other._happy = 2.0
		hop(1.6)
		other.hop(1.6)
		Sfx.play("pet", 1.4)
		garden.float_text(other, "😆", Color.WHITE)
		Game.say("%s and %s bumped into each other and burst out giggling. 😆" % [data.name, other.data.name])
	else:
		# The grumpier (or shyer) one is cross about it.
		var cross: Dino = other if other.data.traits.get("shy", 0.4) + (1.0 if other.data.fullness < Tune.FRIENDS.GRUMPY_BELOW else 0.0) \
			>= data.traits.get("shy", 0.4) + (1.0 if data.fullness < Tune.FRIENDS.GRUMPY_BELOW else 0.0) else self
		var bumper: Dino = self if cross == other else other
		level = data.befriend(other.data, T.BONK_SOUR)
		cross._shake_no = 1.0
		cross.data.change("affection", -2.0)
		garden.float_text(cross, "💢", Color("#e5533d"))
		Game.say("%s bumped into %s… %s isn't amused. 💢" % [bumper.data.name, cross.data.name, cross.data.name])
	if level != "":
		Game.say("%s and %s: %s now." % [data.name, other.data.name, level])
	other._done(ojob, 1.0)
	_done(job, 1.0)


## The courting dance: meets its partner at `meet`, faces it and shows
## hearts. True if it got through the whole dance.
func court(partner: Dino, meet: Vector3) -> bool:
	var job := _start_job("court")
	if not await _walk(job, meet, Tune.IDLE.WALK_SPEED):
		_done(job)
		return false
	_face_toward(partner.position)
	var t := 0.0
	while t < Tune.BREED.COURT_S:
		_love = 1.0
		_happy = 1.0
		if randf() < 0.35:
			hop(2.0)
		if not await _wait(job, 0.5):
			return false
		t += 0.5
		if is_instance_valid(partner):
			_face_toward(partner.position)
	_done(job, 2.0)
	return true


func can_carry() -> bool:
	return action != "cocoon"


func start_carry() -> void:
	if is_asleep():
		wake(true)
	_start_job("carried")
	_drop_held_fruit()
	_lift_goal = Tune.TOUCH.CARRY_LIFT
	_wade_goal = 0.0
	data.change("affection", Tune.TOUCH.CARRY_AFFECTION)
	_happy = 0.6
	Sfx.play("hop")


func carry_to(p: Vector3) -> void:
	var to := Vector3(p.x, 0, p.z)
	var d := to - position
	if d.length() > 0.02:
		_face_goal = atan2(d.x, d.z) * 0.3 + _face_goal * 0.7
	position = to


func set_down() -> void:
	_lift_goal = 0.0
	if garden.hole and garden.hole.catches(position):   # …oh no
		garden.hole.swallow(self)
		return
	var part: String = garden.practice.part_at(position) if garden.practice else ""
	if part != "":   # dropped on the practice course: off it goes
		position.y = 0.0
		action = "idle"
		garden.practice.use(self, part, true)
		return
	if not (garden.practice and garden.practice.covers(position)):
		position = garden.clamp_to_lawn(position)
	action = "idle"
	_next_think = _t + 1.0
	if garden.in_pond(position):
		paddle(false, true)
	elif garden.in_water(position):
		# Set down in the river: a splash, and it paddles out to the bank.
		Sfx.play("splash")
		var bank: Vector3 = GardenMap.nearest_dry(position, 0.5)
		Game.say("Splash! %s paddled out of the river. 💦" % data.name)
		position = bank
	else:
		position.y = garden.ground_height(position)
		_happy = 0.5
		for o: Dino in garden.dinos:   # (set down beside the friend it wanted to see, or that wanted to see it)
			if o != self and o.position.distance_to(position) < Tune.FRIENDS.SEE_DROP and not o.action in Tune.FRIENDS.SEE_NOT \
					and (Wishes.open(data).get("about", "") == o.data.id or Wishes.open(o.data).get("about", "") == data.id):
				go_see(o)
				break


# ---- Eating, bite by bite ----

## Feeds it a fruit from the basket. False if it turned it down.
## A fruit from you. Still munching the last one? It has this one next.
func offer(fruit_id: String) -> void:
	if action == "eat":
		_next_fruit = fruit_id
	else:
		feed(fruit_id)


## by_hand: held out to it (player/girl.gd), also while it's being carried.
func feed(fruit_id: String, by_hand := false, from := Vector3.INF) -> bool:
	if action == "carried" and not by_hand or action == "cocoon":
		return false
	if data.fullness >= Tune.FULL_THRESHOLD:
		_shake_no = 0.7
		Sfx.play("no")
		Game.say("%s is full and turned it down. 🙅" % data.name)
		return false
	if data.tummy_aching():
		_shake_no = 0.7
		Sfx.play("no")
		Game.say("%s has a tummy ache and doesn't want to eat right now. 😖" % data.name)
		return false
	if is_asleep():
		wake(true)
	Game.add_fruit(fruit_id, -1)
	Game.live(data, "strange_food" if Tune.FRUITS.get(Game.base_fruit(fruit_id), {}).get("special", false) else "hand_fed")
	if by_hand:
		var bites := _start_job("carried" if action == "carried" else "eat")
		_by_hand = true
		await eat_bites(bites, fruit_id, from)
		if _alive(bites):
			_by_hand = false
			Wishes.did(data, "fruit", Game.base_fruit(fruit_id))
			if action == "eat":
				_done(bites, 1.5)
		return true
	var job := _start_job("eat")
	# It turns half toward you, and the fruit is tossed in from in front of it.
	var you: Vector3 = garden.camera_position() - position
	var side: float = Tune.EATING.SIDE * (1.0 if wrapf(_face - atan2(you.x, you.z), -PI, PI) >= 0.0 else -1.0)
	_face_goal = atan2(you.x, you.z) + side
	var ahead := Vector3(sin(_face_goal), 0, cos(_face_goal))
	await eat_bites(job, fruit_id, position + (ahead * 2.1 + Vector3.UP * 1.0) * _model.scale.x)
	if _alive(job):
		Wishes.did(data, "fruit", Game.base_fruit(fruit_id))
	if _alive(job) and _next_fruit != "":
		var more := _next_fruit
		_next_fruit = ""
		if Game.basket.get(more, 0) > 0:
			return await feed(more)
	_done(job, 1.0)
	return true


## The one way every dino eats: the fruit sits at its mouth and shrinks
## with each bite. Fullness comes a quarter per bite; Stamina exp is handed
## out along the way. Interrupted? It keeps what it already ate.
## The fruit comes from `from` in a little arc and lands on the grass, where
## the dino bends down to it, or in the hands of a dino that has them.
func eat_bites(job: int, fruit_id: String, from := Vector3.INF) -> void:
	var base := Game.base_fruit(fruit_id)
	var f: Dictionary = Tune.FRUITS.get(base, Tune.FRUITS.apple)
	var huge := fruit_id.begins_with("huge")
	var fullness: float = f.fullness * (2.0 if huge else 1.0)
	var sections: int = f.stamina * (2 if huge else 1)
	if f.has("affection"):   # heart fruit: lots of Affection, a burst of hearts, and in the mood
		data.change("affection", f.affection)
		_love = 3.0
		garden.float_text(self, "💗💗💗", Color("#f06292"))
		garden.heart_fruit_eaten(self)
	var bites: int = Tune.EATING.BITES
	if not await _serve(job, base, huge, from):   # (whatever interrupted it cleared the fruit away: _start_job)
		return
	var low := FruitLook.bottom(_held_fruit)   # (it shrinks onto the grass, not into the air)
	var ground := position.y
	var given := 0
	for b in bites:
		if not await _wait(job, Tune.EATING.BITE_TIME):
			return
		_bite_t = 0.0
		Sfx.play("eat", randf_range(0.9, 1.2))
		data.change("fullness", fullness / bites)
		if data.baby:   # food helps a baby grow up
			data.grow_by(fullness / bites * Tune.EVOLVE.FEED_SECONDS, Game.fast_grow)
		var due := floori(float(b + 1) * sections / bites)
		if due > given:
			Game.train(data, "stamina", due - given)
			given = due
		if _held_fruit:
			var left := 1.0 - float(b + 1) / bites * 0.85
			_held_fruit.scale = Vector3.ONE * left
			if _fruit_in == "grass":
				_held_fruit.global_position.y = ground + low * left
			garden.crumbs(_held_fruit.global_position, f.color)
	_drop_held_fruit()
	if f.has("dye"):   # a dye fruit: its color takes a step toward the dye
		data.dye_with(f.dye)
		apply_colors()
		garden.color_puff(mouth_point(), f.color, 10)
		var words := ["", "", "%s looks a little… perky." % data.name, "%s is buzzing. Maybe that's enough dye for now." % data.name,
			"%s is fizzing all over. That's WAY too much dye!" % data.name]
		Game.say("%s ate a %s. Its color shifted a tiny bit. 🎨 %s" % [data.name, f.label, words[mini(data.dye_tier() + 1, 4)] if data.dye_tier() > 0 else ""])
		return
	if f.has("dragon"):
		_dragon_grow(f.dragon)
		return
	var fav := base == data.favorite
	if fav:
		Game.train(data, "stamina", Tune.FAVORITE_STAMINA)
		_happy = 2.0
		garden.float_text(self, "💖", Color("#f06292"))
	Game.say("%s ate %s%s 😋%s" % [data.name, "a huge " if huge else ("an " if f.label[0] in "aeiou" else "a "), f.label, " Its favorite! 💖" if fav else ""])


## Puts a fruit in front of it, ready to eat: on the grass (its head goes
## down to it), into its hands, or, out in the water, right at its mouth.
func _serve(job: int, base: String, huge: bool, from: Vector3) -> bool:
	_held_fruit = FruitLook.make(base, huge)
	garden.add_child(_held_fruit)
	var low := FruitLook.bottom(_held_fruit)
	var s: float = _model.scale.x
	_handy = _by_hand and not has_hands()
	if _handy:   # (it stays in your hand, and the dino leans in for each bite)
		_fruit_in = "hand"
		_held_fruit.global_position = offered()
		_munch_goal = 1.0
		return await _wait(job, 0.3)
	if not _by_hand and (garden.in_water(position, 0.0) or _lift > 0.3 or _wade > 0.3):
		_fruit_in = "mouth"
		_held_fruit.global_position = mouth_point()
		return true
	# Somewhere dry to put it: it turns away from the water if it has to.
	var reach := bite_reach()
	for turn in [0.0] if _by_hand else [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]:
		var at := position + Vector3(sin(_face_goal + turn), 0, cos(_face_goal + turn)) * reach
		if not garden.in_water(at, 0.15):
			_face_goal += turn
			break
	var spot := position + Vector3(sin(_face_goal), 0, cos(_face_goal)) * reach + Vector3.UP * low
	var start := from if from.is_finite() else spot
	_held_fruit.global_position = start
	_fruit_in = "grass"
	if has_hands():
		var grass := start.y < position.y + 0.45 and not _by_hand
		_hold_goal = 1.0
		if grass:   # picks it up off the grass
			_stoop_goal = 1.0
			if not await _wait(job, 0.32):
				return false
		var t := 0.0
		while t < 1.0:   # into its hands, wherever they are by then
			await get_tree().process_frame
			if job != _job or not _held_fruit:
				return false
			t = minf(1.0, t + get_process_delta_time() / (0.2 if grass else Tune.EATING.TOSS_S))
			_held_fruit.global_position = start.lerp(_hands_point(), t) + Vector3.UP * sin(t * PI) * (0.0 if grass else 0.25)
		_fruit_in = "hands"
		_stoop_goal = 0.0
		Sfx.play("pop")
		_munch_goal = 1.0
		return await _wait(job, 0.3)
	_munch_goal = clampf(1.0 - (2.0 * low / s - 0.24) * 0.9, 0.55, 1.0)   # (not so low for a big fruit, or a small dino)
	if start.distance_to(spot) > 0.05:
		var tw := _held_fruit.create_tween()
		tw.tween_method(func(k: float): _held_fruit.global_position = start.lerp(spot, k) + Vector3.UP * sin(k * PI) * minf(0.35, start.distance_to(spot) * 0.4), 0.0, 1.0, Tune.EATING.TOSS_S)
	return await _wait(job, Tune.EATING.DOWN_S * 0.6)


## Whoever was holding the fruit out has gone: it's on the grass now, and it eats on there.
func onto_grass() -> void:
	if _fruit_in != "hand" or action != "eat" or not _held_fruit:
		return
	_handy = false
	_fruit_in = "grass"
	var to := position + Vector3(sin(_face_goal), 0, cos(_face_goal)) * bite_reach() + Vector3.UP * FruitLook.bottom(_held_fruit) * _held_fruit.scale.x
	_held_fruit.create_tween().tween_property(_held_fruit, "global_position", to, 0.18)


## Where to stand so its mouth (or hands) comes down right on a fruit.
func _beside(fruit: Node3D) -> Vector3:
	var at := fruit.global_position * Vector3(1, 0, 1)
	var away := position * Vector3(1, 0, 1) - at
	return at + (away.normalized() if away.length() > 0.05 else Vector3.BACK) * bite_reach()


## Picks a fruit up to carry it: in its hands, or its mouth.
func _carry_fruit(id: String) -> void:
	_held_fruit = FruitLook.make(Game.base_fruit(id), id.begins_with("huge"))
	garden.add_child(_held_fruit)
	_fruit_in = "hands" if has_hands() else "mouth"
	_hold_goal = 1.0 if has_hands() else 0.0
	_held_fruit.global_position = _hands_point() if has_hands() else mouth_point()


## Lets go of whatever it was eating or carrying, and stands up again.
func _drop_held_fruit() -> void:
	_munch_goal = 0.0
	_hold_goal = 0.0
	_stoop_goal = 0.0
	_fruit_in = ""
	if _held_fruit:
		_held_fruit.queue_free()
		_held_fruit = null


## Peckish: walks over to fruit on the grass and eats it.
func graze(fruit: Node3D) -> void:
	var job := _start_job("walk")
	fruit.set_meta("claimed", self)
	if not await _walk(job, _beside(fruit), Tune.IDLE.WALK_SPEED * 1.2):
		if is_instance_valid(fruit):
			fruit.remove_meta("claimed")
		return
	if not is_instance_valid(fruit) or not fruit.is_inside_tree():
		_done(job)
		return
	var id: String = fruit.get_meta("fruit")
	var lies: Vector3 = fruit.global_position
	_face_toward(lies)
	if not await _wait(job, 0.25):
		if is_instance_valid(fruit):
			fruit.remove_meta("claimed")
		return
	if not is_instance_valid(fruit) or not fruit.is_inside_tree():   # (you picked it up first)
		_done(job)
		return
	garden.remove_ground_fruit(fruit)
	action = "eat"
	await eat_bites(job, id, lies)
	_done(job)


## Hungry (or asked): bash a tree or root around in a bush for fruit.
func raid(plant: Node3D, asked: bool) -> void:
	var job := _start_job("bash")
	var front: Vector3 = plant.front_spot(position)
	if not await _walk(job, front, Tune.IDLE.RUN_SPEED if asked else Tune.IDLE.WALK_SPEED * 1.3):
		return
	_face_toward(plant.global_position)
	if not await _wait(job, 0.3):
		return
	var fruit: Array = []
	if plant.is_tree():
		# Rear back, then a big bonk.
		for i in 2:
			_lunge = 1.0
			if not await _wait(job, 0.2):
				return
			Sfx.play("bonk")
			plant.shake()
			if i == 0:
				garden.nature.startle(plant.position, 4.5, self)
			if not await _wait(job, 0.35):
				return
		fruit = plant.take_ripe(99)
		var power: int = Tune.BASH.POWER_EXP if fruit.size() > 0 else Tune.BASH.UNRIPE_POWER_EXP
		Game.train(data, "power", power)
		Game.live(data, "bash")
		if asked:
			Wishes.did(data, "tree")
		if fruit.is_empty():
			Game.say("%s bashed the tree, but nothing's ripe yet. 🌱 💪 Power exp +%d" % [data.name, power])
	else:
		for i in 3:
			_nod = 1.0
			Sfx.play("rustle")
			plant.shake()
			if not await _wait(job, 0.35):
				return
		fruit = plant.take_ripe(99)
		if fruit.is_empty():
			Game.say("%s rooted around in the bush, but no berries are ripe yet. 🌱" % data.name)
	if fruit.is_empty():
		_done(job)
		return
	var dropped: Array = garden.drop_fruit(plant, fruit)
	Game.say("%s %s! %d fell on the grass: tap to put them in the basket. 🧺" % [
		data.name, "bashed the tree" if plant.is_tree() else "rummaged in the bush", dropped.size()])
	# Hungry? It eats one straight away.
	if data.fullness < Tune.FALLEN.EAT_BELOW and not dropped.is_empty():
		if not await _wait(job, 0.7):
			return
		var pick: Node3D = dropped[0]
		if is_instance_valid(pick) and pick.is_inside_tree():
			graze(pick)
			return
	_done(job)


# ---- Care actions (from the card) ----

func _ready_to_train(verb: String) -> bool:
	if action == "cocoon":
		Game.say("%s is in its cocoon. Wait for it to open! 💙" % data.name)
		return false
	if data.rest <= Tune.SLEEPY_AT:
		Game.say("%s is too sleepy to %s. Let it rest. 💤" % [data.name, verb])
		if not is_asleep():
			nap()
		return false
	if data.fullness < Tune.PLAY_MIN_FULLNESS:
		Game.say("%s is too hungry to %s. Try feeding it first. 🍎" % [data.name, verb])
		return false
	if action == "carried":
		return false
	if is_asleep():
		wake(true)
	return true


func play() -> void:
	if not _ready_to_train("play"):
		return
	var job := _start_job("play")
	var p := Tune.PLAY
	data.change("affection", p.AFFECTION)
	data.change("rest", -p.REST)
	data.change("fullness", -p.FULLNESS)
	Game.say("%s zoomed around! Its little tail is going crazy." % data.name)
	_happy = 4.0
	for i in 3:
		var to: Vector3 = garden.random_lawn_point(position, 3.0)
		if not await _walk(job, to, Tune.IDLE.RUN_SPEED):
			return
		hop()
		if not await _wait(job, 0.35):
			return
	Game.train(data, "run", p.RUN)
	Game.live(data, "play")
	Wishes.did(data, "play")
	Game.train(data, "stamina", p.STAMINA)
	_done(job, 1.0)


func practice_fly() -> void:
	if not _ready_to_train("practice flying"):
		return
	var job := _start_job("fly")
	var f := Tune.FLY_PRACTICE
	data.change("rest", -f.REST)
	data.change("fullness", -f.FULLNESS)
	data.change("affection", f.AFFECTION)
	Game.say("%s %s 🪽" % [data.name, ["flapped and flapped!", "is up in the air, flapping along!", "is flying laps of the garden!", "is soaring over the garden!"][clampi(roundi(Gait.level(float(data.stats.get("fly", 0))) - 0.12), 0, 3)]])
	_face_goal = atan2(garden.camera_position().x - position.x, garden.camera_position().z - position.z)
	var high: float = Gait.of(data, "fly").height
	if high < 0.5:   # still learning: flutter-hops
		for i in 3:
			_flap = 0.9
			hop(4.0)
			if not await _wait(job, 0.95):
				return
	else:   # up and round over the lawn, higher and farther the better it flies
		hop(2.5)
		_flap = 0.4
		_lift_goal = high
		if not await _wait(job, 0.6):
			return
		for i in 2 + int(high):
			if not await _walk(job, garden.random_lawn_point(position, 3.0 + high * 1.5), Tune.IDLE.RUN_SPEED):
				_lift_goal = 0.0
				return
		_lift_goal = 0.0
		if not await _wait(job, 0.6):
			return
	var before: String = data.wing_stage()[0]
	Game.train(data, "fly", f.FLY)
	Game.live(data, "fly")
	Wishes.did(data, "fly")
	Game.train(data, "stamina", f.STAMINA)
	apply_size()
	if data.wing_stage()[0] != before:
		Game.say("%s's wings grew! 🪽✨" % data.name)
	_done(job, 1.0)


# ---- Keeping fit by itself (Tune.EXERCISE) ----

var _exercising := ""     # the stat it's working on by the second
var _last_exercise := ""


## Something to keep fit, whatever it fancies: a dip, a run, flapping about or bonking a tree.
func exercise() -> void:
	var E: Dictionary = Tune.EXERCISE
	var tree := _tree_to_bonk()
	var odds := {}
	for stat: String in ["swim", "run", "fly", "power"]:
		if stat == "power" and tree == null:
			continue
		odds[stat] = float(E.OFTEN[stat]) * (1.0 + (E.LIKES if E.OWN.get(data.species, "") == stat else 0.0) + E.LEANS * float(data.align.get(stat, 0.0))) * (E.AGAIN if stat == _last_exercise else 1.0)
	var sum := 0.0
	for stat in odds:
		sum += odds[stat]
	var at := randf() * sum
	for stat: String in odds:
		at -= odds[stat]
		if at <= 0.0:
			_last_exercise = stat
			break
	match _last_exercise:
		"swim": paddle(true)
		"run": _run_about()
		"fly": _flap_about()
		"power": _bonk_tree(tree)


func _exercise_tick(dt: float) -> void:
	_work_t += dt
	_work_s += dt
	if _work_t >= Tune.EXERCISE.EXP_EVERY:
		_work_t -= Tune.EXERCISE.EXP_EVERY
		Game.train(data, _exercising, 1)
	if _work_s >= Tune.EXERCISE.STAMINA_EVERY:
		_work_s -= Tune.EXERCISE.STAMINA_EVERY
		Game.train(data, "stamina", 1)


func _begin_exercise(stat: String) -> void:
	_exercising = stat
	_work_t = 0.0
	_work_s = 0.0


## A run round the lawn, just because.
func _run_about() -> void:
	var job := _start_job("play")
	garden.pastimes._tell(self, false, "%s is off for a run! 💨" % data.name)
	_begin_exercise("run")
	var till := _t + randf_range(Tune.EXERCISE.SECONDS[0], Tune.EXERCISE.SECONDS[1])
	while _t < till:
		var from := position
		if not await _walk(job, garden.random_lawn_point(position, 7.0), Tune.IDLE.RUN_SPEED):
			return
		if position.distance_to(from) < 0.3 and not await _wait(job, 0.3):   # (nowhere to go just there)
			return
	_exercising = ""
	_happy = 2.0
	hop()
	Game.live(data, "jog")
	_done(job, 1.0)


## Flapping about: hops and flutters while it's still learning, up over the lawn once it can.
func _flap_about() -> void:
	var job := _start_job("fly")
	garden.pastimes._tell(self, false, "%s is practicing its flapping! 🪽" % data.name)
	_begin_exercise("fly")
	var till := _t + randf_range(Tune.EXERCISE.SECONDS[0], Tune.EXERCISE.SECONDS[1])
	var high: float = Gait.of(data, "fly").height
	if high < 0.5:
		var n := 0
		while _t < till:
			_flap = 0.9
			hop(4.0)
			n += 1
			if n % 3 == 0:
				_face_goal = _face + randf_range(-1.2, 1.2)
			if not await _wait(job, 0.95 if n % 3 else 1.6):   # (a breather after every third)
				return
	else:
		hop(2.5)
		_flap = 0.4
		_lift_goal = high
		if not await _wait(job, 0.6):
			return
		while _t < till:
			if not await _walk(job, garden.random_lawn_point(position, 3.0 + high * 1.5), Tune.IDLE.RUN_SPEED):
				return
			if not await _wait(job, 0.1):
				return
		_lift_goal = 0.0
		if not await _wait(job, 0.6):
			return
	_exercising = ""
	Game.live(data, "flutter")
	apply_size()   # (its wings may have grown)
	_done(job, 1.0)


## The nearest tree on this side of the river that nobody's at.
func _tree_to_bonk() -> Plant:
	var best: Plant = null
	for p in garden.plants:
		if not p.is_tree() or not p.grown() or p.has_meta("held") or GardenMap.side(p.position) != GardenMap.side(position):
			continue
		var far: float = p.position.distance_to(position)
		if far < (best.position.distance_to(position) if best else float(Tune.EXERCISE.TREE)) \
				and not garden.dinos.any(func(o): return o != self and o.action in ["bash", "sleep"] and o.position.distance_to(p.position) < 2.2):
			best = p
	return best


## Practices its bonk on a tree: gently, so its fruit stays up there.
func _bonk_tree(tree: Plant) -> void:
	var job := _start_job("bash")
	if not await _walk(job, tree.front_spot(position), Tune.IDLE.WALK_SPEED * 1.3):
		return
	if not is_instance_valid(tree):   # (it's been put away)
		_done(job)
		return
	garden.pastimes._tell(self, false, "%s is practicing its bonk on the %s. 💪" % [data.name, String(tree.info.model).replace("_", " ")])
	for i in int(Tune.EXERCISE.BONKS):
		if not is_instance_valid(tree):
			_done(job)
			return
		_face_toward(tree.global_position)
		if not await _wait(job, 0.8):
			return
		_lunge = 1.0
		if not await _wait(job, 0.2):
			return
		Game.train(data, "power", 1)
		if i % 2 == 1:
			Game.train(data, "stamina", 1)
		if is_instance_valid(tree):
			Sfx.play("bonk")
			tree.shake()
	_happy = 2.0
	Game.live(data, "bash")
	_done(job, 1.0)


## A paddle in the pond: asked for (Swim + Stamina) or a dip on its own.
func paddle(on_own: bool, already_in := false) -> void:
	if not on_own and not already_in and not _ready_to_train("paddle"):
		return
	var job := _start_job("paddle")
	swim_begin()
	if GardenMap.has_sea():
		_swim_in_sea(job, on_own, already_in)
		return
	if not already_in and not garden.in_pond(position):
		if not await _walk(job, GardenMap.bank_near(position), Tune.IDLE.WALK_SPEED * 1.2):
			return
	patch = Vector3.INF
	var c: Vector3 = GardenMap.pond_center()
	var r: Vector2 = GardenMap.pond_radius()
	var a := _lane_gap()
	var wide := randf_range(0.5, 0.62)
	_lane = a
	_wade_goal = 1.0
	Sfx.play("splash")
	Game.say("%s %s 🌊" % [data.name, "went for a little dip." if on_own else "is paddling around the pond!"])
	for lap in Tune.POND.DIP_LAPS if on_own else Tune.POND.LAPS:
		var gone := 0.0
		while gone < Tune.POND.LAP:   # (in short stretches, so it curves round)
			var to := c
			var d := 0.0
			while d < 1.0:
				a += 0.08
				to = c + Vector3(cos(a) * r.x, 0, sin(a) * r.y) * wide
				d = maxf(d + 0.02, position.distance_to(to))
			gone += d
			_lane = a
			var held_up: bool = garden.dinos.any(func(o): return o != self and o.action == "paddle" and o._wade_goal > 0.0 and o._lane != INF \
				and wrapf(o._lane - a, -PI, PI) > 0.0 and wrapf(o._lane - a, -PI, PI) < 0.9)
			if not await _walk(job, to, 0.55 if held_up else 0.9, true):   # (somebody's right in front: no hurry)
				_wade_goal = 0.0
				return
	if _stays_in():
		_paddled(on_own)
		float_about(true)
		return
	if not await _climb_out(job):
		return
	_paddled(on_own)
	_done(job)


## Where on the way round the pond to start swimming: near where it gets in,
## in the widest gap between the others (an angle).
func _lane_gap() -> float:
	var c: Vector3 = GardenMap.pond_center()
	var r: Vector2 = GardenMap.pond_radius()
	var here := atan2((position.z - c.z) / r.y, (position.x - c.x) / r.x)
	var others: Array = garden.dinos.filter(func(o): return o != self and o.action == "paddle" and o._wade_goal > 0.0 and o._lane != INF)
	var best := here
	var most := -INF
	for i in range(-4, 5):
		var a := here + i * 0.4
		var gap := 1.2   # (further apart than this is all the same)
		for o in others:
			gap = minf(gap, absf(wrapf(a - o._lane, -PI, PI)))
		if gap - absf(i) * 0.03 > most:
			most = gap - absf(i) * 0.03
			best = a
	return best


func _climb_out(job: int) -> bool:
	Sfx.play("splash")
	var ok := await _walk(job, GardenMap.shore_near(position) if GardenMap.has_sea() else GardenMap.bank_near(position), Tune.IDLE.WALK_SPEED, true)
	_wade_goal = 0.0
	return ok


## After a swim: in no hurry to get out again?
func _stays_in() -> bool:
	return randf() < Tune.FLOAT.STAY and data.fullness > Tune.FALLEN.EAT_BELOW


## Facing this way, are its head and its tail over the water?
func _room_to_lie(face: float) -> bool:
	var long := Vector3(sin(face), 0, cos(face)) * 1.15 * _model.scale.x
	return garden.in_pond(position + long, -0.25) and garden.in_pond(position - long, -0.25)


## Into the water to do nothing at all: it swims out to a quiet spot (beside a
## friend who's floating already, if there is one), lies back and drifts, eyes
## half shut. Only ever its own idea (the owner's wish: no button for it). No exp comes of it and it costs nothing (Tune.FLOAT).
func float_about(already_in := false) -> void:
	var F := Tune.FLOAT
	if action == "cocoon" or action == "carried":
		return
	if is_asleep():
		wake(true)
	var was_in: bool = already_in or garden.in_pond(position)
	var job := _start_job("float")
	if not was_in:
		if not await _walk(job, GardenMap.shore_near(position) if GardenMap.has_sea() else GardenMap.bank_near(position), Tune.IDLE.WALK_SPEED * 1.1):
			return
		Sfx.play("splash")
	_wade_goal = 1.0
	var pals: Array = garden.floating_pals(self)
	patch = garden.water_patch(self, pals.pick_random() if not pals.is_empty() else null)
	if not await _walk(job, patch, 0.75, true):
		return
	_on_back = not String(data.accessories.get("body", "")).begins_with("swim_ring") and randf() < float(F.ON_BACK) + 0.4 * data.lean("playful")
	var you: Vector3 = garden.camera_position() - position
	var facing := atan2(you.x, you.z)
	_face_goal = facing
	for turn: float in [randf_range(0.5, 1.1), randf_range(-1.1, -0.5), 1.5, -1.5, 0.2]:
		if _room_to_lie(facing + turn):
			_face_goal = facing + turn
			break
	garden.pastimes._tell(self, false, "%s is %s. 😌" % [data.name, "floating on its back, toes up" if _on_back else "bobbing about in the water, eyes half shut"])
	var left := randf_range(F.SECONDS[0], F.SECONDS[1])
	var way := randf() * TAU
	var next := 0.0
	var shut := 2.5
	var spin := 0.05 if randf() < 0.5 else -0.05
	while left > 0.0:
		await get_tree().process_frame
		if not _alive(job):
			return
		var dt := get_process_delta_time()
		left -= dt
		next -= dt
		shut -= dt
		if shut <= 0.0:   # (mostly shut, with a sleepy look round now and then)
			_blink = randf_range(4.0, 7.0)
			shut = _blink + randf_range(1.2, 2.4)
		# Drifting: a slow wander round its patch, turning with it.
		way += dt * 0.25
		var off := position.distance_to(patch)
		var to := position + Vector3(cos(way), 0, sin(way)) * float(F.DRIFT) * _float * dt
		if off > 0.8:   # (somebody bumped it along: it drifts back)
			position = position.move_toward(patch, float(F.DRIFT) * dt)
		elif garden.in_pond(to, -0.9):
			position = to
		if _room_to_lie(_face_goal + spin * 4.0):
			_face_goal += dt * spin
		else:   # (its head would be on the bank)
			spin = -spin
		if next <= 0.0:
			next = 1.0
			data.change("rest", F.REST)
			for o in garden.floating_pals(self, F.FRIEND):
				data.befriend(o.data, F.FRIENDSHIP * 0.5)   # (each of the two adds half)
			if data.fullness < Tune.PLAY_MIN_FULLNESS:   # (hungry: time to get out)
				break
	Game.live(data, "float")
	data.change("affection", F.AFFECTION)
	_on_back = false
	_blink = 0.0
	if not await _wait(job, 0.9):   # (rolls over again)
		return
	if await _climb_out(job):
		_done(job)


## At the beach: wade in from the nearest bit of shore, swim a few laps
## out in the sea, and come back to the sand.
func _swim_in_sea(job: int, on_own: bool, already_in: bool) -> void:
	if not already_in:
		if not await _walk(job, GardenMap.shore_near(position), Tune.IDLE.WALK_SPEED * 1.2):
			return
	_wade_goal = 1.0
	Sfx.play("splash")
	Game.say("%s %s 🌊" % [data.name, "went for a little dip in the sea." if on_own else "is swimming in the sea!"])
	var along := clampf((position - GardenMap.pond_center()).dot(Vector3(-GardenMap.sea_normal().y, 0, GardenMap.sea_normal().x)), -6.0, 6.0)
	for lap in Tune.POND.DIP_LAPS if on_own else Tune.POND.LAPS:
		along = clampf(along + randf_range(2.5, 4.5) * (1.0 if lap % 2 else -1.0), -7.0, 7.0)
		if not await _walk(job, GardenMap.sea_spot(along, randf_range(1.5, 4.5)), 0.9, true):
			_wade_goal = 0.0
			return
	if _stays_in():
		_paddled(on_own)
		float_about(true)
		return
	if not await _climb_out(job):
		return
	_paddled(on_own)
	_done(job)


## Out of the water again: what a paddle costs, and the last of its exp.
func _paddled(on_own: bool) -> void:
	var p := Tune.POND
	Game.live(data, "paddle")
	if on_own:
		swim_end({"swim": p.DIP_SWIM_EXP})
		return
	Wishes.did(data, "swim")
	data.change("rest", -p.REST)
	data.change("fullness", -p.FULLNESS)
	data.change("affection", p.AFFECTION)
	swim_end({"swim": p.SWIM_EXP, "stamina": p.STAMINA_EXP})


var _swimming := false    # practicing its swimming: seconds in the water count
var _swim_got := {}       # exp sections so far this swim

## Swim practice (a paddle, a dip, the race track's pool) builds Swim by the
## second in the water, like the workouts: Tune.POND.EXP_EVERY.
func swim_begin() -> void:
	_swimming = true
	_swim_got = {"swim": 0, "stamina": 0}
	_work_t = 0.0
	_work_s = 0.0


func _swim_tick(dt: float) -> void:
	_work_t += dt
	_work_s += dt
	if _work_t >= Tune.POND.EXP_EVERY:
		_work_t -= Tune.POND.EXP_EVERY
		_swim_got.swim += 1
		Game.train(data, "swim", 1)
	if _work_s >= Tune.POND.STAMINA_EVERY:
		_work_s -= Tune.POND.STAMINA_EVERY
		_swim_got.stamina += 1
		Game.train(data, "stamina", 1)


## The end of it. `least`: exp sections it's worth however quick it was
## (a great swimmer is across in no time).
func swim_end(least: Dictionary) -> void:
	_swimming = false
	for stat in least:
		if int(least[stat]) > int(_swim_got[stat]):
			Game.train(data, stat, int(least[stat]) - int(_swim_got[stat]))


## While walking through water it sinks in (the garden checks each frame).
func _physics_process(delta: float) -> void:
	var wet: bool = garden.in_pond(position, -0.2)
	if action in ["paddle", "float"]:
		_wade_goal = 1.0 if wet else 0.0
	elif not action in ["minigame", "practice"]:   # (called away, or fed, while it's in there; those two see to it themselves)
		var up: bool = action in ["carried", "fly", "sleep", "cocoon"] or _lift > 0.1 or _lift_goal > 0.0 or _spring > 0.0
		_wade_goal = 1.0 if wet and not up else 0.0
	if not wet and action != "float" and action != "paddle":
		patch = Vector3.INF
		_lane = INF
	if _swimming and _wade_goal > 0.0:
		_swim_tick(delta)
	elif _exercising != "":
		_exercise_tick(delta)


# ---- Growing up and evolving ----

## A baby reaches the end of its childhood. If one of Power / Fly / Run /
## Swim stood out it curls up in a blue cocoon to evolve (its new species is
## saved right away) and that stat's grade goes up one: a run dino always
## gets a better Run grade, even if it trained Stamina more along the way.
## Otherwise the stat it trained most goes up.
func _grow_up() -> void:
	var into := data.evolution_target()
	var top := data.most_trained()
	if into != "":
		top = Tune.EVOLVE.INTO.find_key(into)
	elif top == "":
		top = Tune.EVOLVE.GRADE_BONUS.get(data.species, "stamina")
	var better: String = "%s grade up!" % top.capitalize() if data.grade_up(top) else "%s grade is already the best!" % top.capitalize()
	data.baby = false
	data.grow = 1.0
	if into != "":
		data.species = into
		data.cocoon_left = Tune.EVOLVE.COCOON_SECONDS
		_enter_cocoon()
		Game.say("%s is growing up and curled into a blue cocoon… 💙 (%s)" % [data.name, better])
	else:
		apply_size()
		_happy = 2.5
		Sfx.play("level")
		garden.float_text(self, "✨", Color("#f2cd4a"))
		Snaps.take(garden, "grown", [self], Tune.BOOK.MOMENTS.grown.say % data.name, 1.8, 1.9)
		Game.say("%s grew up! (%s) 🎉" % [data.name, better])


func _enter_cocoon() -> void:
	_start_job("cocoon")
	data.asleep = false
	_lift_goal = 0.0
	if not _cocoon:
		_cocoon = MeshInstance3D.new()
		var egg := SphereMesh.new()
		egg.radius = 0.55
		egg.height = 1.3
		_cocoon.mesh = egg
		_cocoon.position.y = 0.62
		add_child(_cocoon)
	_cocoon.material_override = Look.flat(Color({"reborn": "#ff9ec4", "pass": "#c3c0cc"}.get(data.cocoon_kind, "#7fb8f0")), 3.2)
	_cocoon.visible = true
	_model.visible = false


func _open_cocoon() -> void:
	if data.cocoon_kind != "":   # its last one
		data.cocoon_left = INF   # (just once)
		garden.life.cocoon_opened(self)
		return
	data.cocoon_left = 0.0
	_build_model()
	_model.visible = true
	if _cocoon:
		_cocoon.visible = false
	action = "idle"
	_next_think = _t + 3.0
	_happy = 3.0
	_flash = 1.0
	hop(4.0)
	Sfx.play("level")
	garden.float_text(self, "✨", Color("#f2cd4a"))
	var label: String = Tune.SPECIES.get(data.species, {}).get("label", data.species)
	Snaps.take(garden, "grown", [self], Tune.BOOK.MOMENTS.grown.say % data.name, 1.8, 1.9)
	Game.say("%s's cocoon opened: it evolved into a %s! ✨" % [data.name, label])
