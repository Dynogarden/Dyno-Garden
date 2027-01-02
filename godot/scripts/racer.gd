class_name Racer
extends Node3D
## A dino on the race course: the same model and colors as in the garden,
## animated by what it's doing (mode): "run", "swim", "fly", "push" (the
## Power race's ball), "climb" (the Mixed race's wall), "cheer" (won) or
## "stand". The race moves it; this only animates.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const LEGS := ["LegFL", "LegFR", "LegBL", "LegBR"]
const SINKS := 0.012    # how deep its soles sit in the ground, standing (m): thick legs would go deeper
const TAIL_UP := 0.75   # how far its tail comes up as it rears up (1: as far as its nose does)
const WING_STAGES := ["nub", "small", "medium", "big"]

var data: DinoData
var mode := "stand"
var speed := 1.0          # how fast its legs go (1 = an ordinary run)
var boosting := false
var winded := false
var lunge := 0.0          # a shove at the Power race's ball (1, fading)
var trip := 0.0           # tripped over a log (1, fading)
var fond := false         # Riff: he likes you, so his shades are up on his forehead
var teeter := false       # the Colosseum: wobbling on the very edge

# Its manner (its strongest trait: Cups.manner), which shows on the starting
# line and after the finish: `strike` "ready", "won", "placed" or "lost".
var manner := ""
var _pose := ""
var _pose_t := 0.0
var _pose_head := 0.0

var _pivot: Node3D
var _model: Node3D
var _parts := {}
var _rest := {}
var _skin: Array[MeshInstance3D] = []
var _wings: Array[String] = []
var _t := 0.0
var _stride := 0.0
var _was_in := false      # it was swimming a moment ago…
var _last_lift := 0.0     # …this far up or down…
var _dip := 0.0           # …and is still getting used to the change
var _gait := {}           # how it runs, swims and flies, by how good it is (Gait)
var _blink := 0.0
var _next_blink := 2.0
var _hop := 0.0
var _sweat: Label3D
var _zzz: Label3D
var _puff: Label3D
var _heart := 0.0
var peer := 0.0          # looking down (radians) at something by its feet
var startled := 0.0      # 0 to 1: legs and wings flung out, eyes wide, shaking
var dazed := 0.0          # seconds of the >~< face (just got bonked)

# The bonk (Tune.BONK): what it's doing ("wind", "bonk", "knock" or ""), as
# keyframes [time, head angle, body lean] played from where it was.
var _act := ""
var _act_t := 0.0
var _act_keys := []
var _act_from := Vector2.ZERO
var _act_hard := 1.0
var _head := 0.0          # the head's angle on the neck now (+ = nose down)
var _lean := 0.0
var _swing_cfg: Dictionary = Tune.HEAD_SWING
var _grown := 0.0           # how far it has a grown blob's shape (Tune.GROWN)…
var _moved := {}            # …and how far that moved each part
var _evo := {}              # its second evolution (DinoData.leaning; evolved.gd)…
var _up := 0.0              # …and how much taller that makes it stand (m)
var _gear: Array[MeshInstance3D] = []
var _streaming := 0.0       # how much a cape streams out behind it
# Flying fast (through a ring): Tune.RACE_SKILL.RUSH.
var _rush := 0.0          # seconds of it left
var _rush_k := 0.0        # how much it shows now (0 to 1)
var _spin := 0.0          # turns of barrel roll still to go
var _spin_s := 0.4        # seconds a turn takes
# Its special move (Tune.SPECIALS), while it lasts.
var _move := ""
var _move_left := 0.0
var _move_k := 0.0        # how much it shows now (0 to 1)
var _wing_t := 0.0
var _glide_t := 0.0       # Sky Glide: how far through its beats…
var _beat := Vector3.ZERO # …and the wings now: angle, tilt, and how far the beat has lifted it
var _roll_turn := 0.0     # Roly-Poly: how far it's tumbled
var _streaks: Array[MeshInstance3D] = []
var _streak_at := []      # each streak's place round the body: [angle, how far out, where along, how fast]
var _shades: Node3D       # Riff's (Tune.LOOKS): they slide up when he's `fond`
var _shades_up := 0.0     # 0 on his nose, 1 on his forehead
var _shades_cfg: Dictionary = {}
var _blush: Array[Node3D] = []
var _mouth: DinoFace          # its own mouth (Tune.FACES)
var _just := 0.0         # it has only just shown its other side: drops are flying for this long (s)
var _look_cfg: Dictionary = {}   # its own look (Tune.LOOKS), {} for everyone else
var _mood := ""           # which of its look's before / after parts are showing
var _turn := 0            # whose turn it is among its "swap" parts (Nettle's patch: left or right)
var _soles := PackedVector3Array()   # what it stands on: the undersides of its feet (_find_soles)
var _sole_hip := PackedVector3Array()   # …the hip each one of a back foot turns round (zero: it isn't one)
var _sole_y := 0.0                    # …and how high the lowest of them is, standing still
var _points := PackedVector3Array()   # points on its skin (model space), and how much
var _point_w := PackedFloat32Array()  # each moves with the head: for `reach`


func setup(d: DinoData) -> void:
	data = d
	_pivot = Node3D.new()
	add_child(_pivot)
	var sp: Dictionary = Tune.SPECIES.get(d.species, Tune.SPECIES.blob)
	_model = Look.file("res://models/%s.glb" % Dino.model_name(d)).instantiate()
	_pivot.add_child(_model)
	_model.scale = Vector3.ONE * sp.get("scale", 1.0) * d.size()
	for node in _model.find_children("*", "Node3D", true, false):
		_parts[node.name] = node
		_rest[node.name] = node.transform
	for k in ["run", "swim", "fly"]:
		_gait[k] = Gait.of(d, k)
	_swing_cfg = Tune.HEAD_SWING.duplicate()
	_swing_cfg.merge(sp.get("swing", {}), true)
	var gear := Gear.dress(_model, d.accessories, "", sp.get("model", d.species))
	_gear = gear
	_gear.append_array(Gear.chest(_parts, d.accessories))
	for mi in Look.meshes(_model):
		if mi.name.begins_with("Acc_"):
			continue
		if mi.name.begins_with("Eye") or mi.name == "Frown" or mi.name.begins_with("Squint") or mi.name == "Wobble":
			mi.material_override = Look.eye()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (inside the head's own shadow anyway)
		elif mi.name.begins_with("Ink"):   # (Riff's smirk)
			mi.material_override = Look.flat(Color("#0d0a14"))
		elif mi.name.begins_with("Paint") or mi.name.begins_with("Plain"):   # (…his shades, cuffs and wing panels)
			mi.material_override = Look.scenery(0.0 if mi.name.begins_with("Plain") else 2.4)
		else:
			mi.material_override = Look.skin()
			_skin.append(mi)
		Look.fine_line(mi)
	if _parts.has("Frown"):   # Bramble's little frown (only his)
		_parts["Frown"].visible = d.frown
	if _parts.has("Plain_Plaster"):   # (and the plaster on his horn)
		_parts["Plain_Plaster"].visible = d.frown
	for n in ["SquintL", "SquintR", "Wobble"]:   # the >~< face, hidden till it's bonked
		if _parts.has(n):
			_parts[n].visible = false
	_mouth = DinoFace.fit(_model, _parts, [_rest], d, _set_part)
	if _parts.has("TailHeart"):
		_parts.TailHeart.visible = false
	var main := Color(d.color)
	Look.paint(_skin, d)
	if d.look != "":
		_own_look(Tune.LOOKS[d.look])
	# Body shape (babies lean toward their evolution; stand-in species show theirs).
	var body := _parts.get("Body") as MeshInstance3D
	var shape := d.shape_weights()
	if body and body.mesh:
		for k in shape:
			var i := body.find_blend_shape_by_name(k)
			if i >= 0:
				Look.shape(body, i, shape[k])
			Gear.set_shape(gear, k, shape[k])
	var thick := 1.0 + 0.22 * float(shape.get("power", 0.0))   # (sturdier legs, like in the garden: dino.gd apply_size)
	if thick > 1.0:
		for leg in ["LegFL", "LegFR", "LegBL", "LegBR"]:
			if _parts.has(leg):
				_rest[leg] = _rest[leg] * Transform3D(Basis.from_scale(Vector3(thick, 1.0, thick)), Vector3.ZERO)
	# Wings: the stage its Fly has reached.
	var stage: String = sp.get("fixed_wings", d.wing_stage()[0])
	for side in ["L", "R"]:
		for st in WING_STAGES:
			var n := "Wing%s_%s" % [side, st]
			if _parts.has(n):
				_parts[n].visible = st == stage
				if st == stage:
					_wings.append(n)
					if not sp.has("fixed_wings"):
						_rest[n] = _rest[n] * Transform3D(Basis.from_scale(Vector3.ONE * d.grow_wing(_parts[n])), Vector3.ZERO)
	if not d.dragon.is_empty():   # its dragon parts
		var dragon := Dragon.fit(_model, _parts, [_rest], d)
		_gear.append_array(dragon.keyed)
		for k in shape:
			Gear.set_shape(dragon.keyed, k, shape[k])
		for mi in dragon.skins:
			Look.param(mi, "main_color", main)
			Look.param(mi, "finish", Tune.FINISH_IDS.get(d.finish, 0.0))
			_skin.append(mi)
		if dragon.wings:
			for n in _wings:
				_parts[n].visible = false
			_wings.assign(["WingL_dragon", "WingR_dragon"])
			for n in _wings:
				_rest[n] = _rest[n] * Transform3D(Basis.from_scale(Vector3.ONE * dragon.wing_size), Vector3.ZERO)
	_grown = d.grown()
	if _grown > 0.0:   # a grown blob's own shape (like dino.gd's _show_grown)
		_model.scale *= lerpf(1.0, Tune.GROWN.HEAD, _grown)
		_moved = Grown.place(_parts, _rest.duplicate(), _rest, _grown)
		Grown.shape(body, "grown", _grown)
		for mi in _skin:
			Grown.skin(mi, _grown)
		Gear.grow(_gear, _grown, 0.0, {"now": true})
		for n in ["TailBall", "TailHeart"]:
			if _parts.has(n):
				_parts[n].transform = _rest[n]
	if Evolved.on(_parts):   # second evolutions (like dino.gd's _show_evolved)
		_evo = d.leaning()
		var so_far := _moved
		Evolved.make_room(_parts, d.accessories, d)
		_moved = Evolved.place(d.species, _parts, _rest.duplicate(), _rest, _evo)
		for n in so_far:
			_moved[n] = so_far[n] + _moved.get(n, Vector3.ZERO)
		_up = Evolved.lift(d.species, _evo) * _model.scale.x
		_gear.append_array(Evolved.on_body(_parts))
		Evolved.shape(body, _evo)
		Evolved.wear(d.species, _gear, _evo, 0.0)
		Evolved.move_hats(_gear, Evolved.head(d.species, _evo))
		for mi in _skin:
			if not mi.has_meta("dragon"):
				Evolved.skin(d.species, mi, _evo, _rest[mi.name].origin.y if _rest.has(mi.name) else mi.position.y, _grown)
		for n in _rest:
			if n.begins_with("Tail") or n.begins_with("Wing") or n.begins_with("Leg"):
				_parts[n].transform = _rest[n]
	Gear.ride(_gear, 0.0)
	_sweat = _label("💦", 48)
	_sweat.position = Vector3(0.45, 1.6, 0)
	_zzz = _label("💤", 56)
	_zzz.position = Vector3(0, 1.5, 0)
	_puff = _label("💨", 56)
	_puff.position = Vector3(0, 0.6, 0.9)


## A dino with a model of its own (Tune.LOOKS): its other colors, and the
## bits that sit on its body (they follow the head like accessories do).
func _own_look(cfg: Dictionary) -> void:
	_look_cfg = cfg
	_shades_cfg = cfg
	for mi in _skin:
		if cfg.has("wings"):   # (else pale, like everyone's)
			Look.param(mi, "wing_color", Color(cfg.wings))
		if mi.name.begins_with("Horn") and cfg.has("horns"):   # (Holly's candy canes: white between the stripes)
			Look.param(mi, "nail_color", Color(cfg.horns))
		if mi.name.begins_with("Leg") and cfg.has("dark"):
			Look.param(mi, "tummy_color", Color(cfg.dark))
	for mi in Look.meshes(_model):
		if mi.name != "Body" and mi.find_blend_shape_by_name("swing_a") >= 0 and not mi in _gear:
			_gear.append(mi)
	_shades = _parts.get("Plain_Shades")
	for side in ["L", "R"]:
		if _parts.has("Plain_Blush" + side):
			_blush.append(_parts["Plain_Blush" + side])
			_parts["Plain_Blush" + side].visible = false
	_show_mood()


## Shades already up (or its other look on): it liked you before this race.
func like_you() -> void:
	fond = true
	_shades_up = 1.0
	_show_mood()
	_just = 0.0


## Race by race, its "swap" parts take turns (Nettle's eyepatch).
func take_turn(n: int) -> void:
	_turn = n
	_mood = ""
	if not _look_cfg.is_empty():
		_show_mood()


## The parts of its look that go with how it feels about you.
func _show_mood() -> void:
	var now := "fond" if fond else "before"
	if _mood == now:
		return
	if _mood == "before":
		_just = 3.0
	_mood = now
	var starts := func(n: String, list: Array) -> bool: return list.any(func(q): return n.begins_with(q))
	var swap: Array = _look_cfg.get("swap", [])
	for n in _parts:
		if starts.call(n, _look_cfg.get("before", [])):
			_parts[n].visible = not fond
		elif starts.call(n, _look_cfg.get("after", [])):
			_parts[n].visible = fond
		elif starts.call(n, swap):
			_parts[n].visible = not fond and n.begins_with(swap[_turn % swap.size()])


## Drops flying off it (Tune.LOOKS "just"): for a moment as it shows its other
## side, and from then on whenever it's doing what sets it off ("just_when").
func _show_just(delta: float) -> void:
	_just = maxf(0.0, _just - delta)
	var set_off: bool = mode == _look_cfg.just_when
	var drops: Node3D = _parts[_look_cfg.just]
	drops.visible = fond and (_just > 0.0 or set_off) and mode != "nap"
	drops.position.y = _rest[_look_cfg.just].origin.y + absf(sin(_t * 7.0)) * 0.06


func _show_shades(delta: float) -> void:
	_shades_up = move_toward(_shades_up, 1.0 if fond else 0.0, delta / float(_shades_cfg.SHADES_S))
	var u := _shades_up
	u = u * u * (3.0 - 2.0 * u) + 0.12 * sin(u * PI)   # (up a touch too far, then settling)
	var to: Array = _shades_cfg.SHADES
	var r: Transform3D = _rest.Plain_Shades
	_shades.transform = Transform3D(r.basis * Basis(Vector3.RIGHT, to[2] * u), r.origin + Vector3(0, to[0], -to[1]) * u)
	for b in _blush:
		b.visible = _shades_up > 0.6


func _label(text: String, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.visible = false
	add_child(l)
	return l


## Draws its 💦 💤 💨 once, all but invisible, while nobody's waiting on
## anything: making a new emoji takes a phone long enough to see.
func warm() -> void:
	for l: Label3D in [_sweat, _zzz, _puff]:
		var ghost := l.duplicate() as Label3D
		ghost.visible = true
		ghost.modulate.a = 0.01
		ghost.outline_modulate.a = 0.01
		add_child(ghost)
		get_tree().create_timer(0.4).timeout.connect(ghost.queue_free)


## Flying off the top of the Waterfall Slide (Tune.RACEWAY.LEAP).
var soaring := false
var _soar_k := 0.0


## A little hop (over a log, at the start).
func hop() -> void:
	if _hop <= 0.0:
		_hop = 1.0


## Strikes a pose in its own manner (shown while it stands or cheers).
func strike(what: String) -> void:
	_pose = what
	_pose_t = 0.0


## This moment of its pose: how much to add to its lift, pitch, roll and turn,
## its head's angle, how fast its tail wags, and its wings (0 to 1, held out).
func _strike_now(delta: float) -> Dictionary:
	var p := {"lift": 0.0, "pitch": 0.0, "roll": 0.0, "yaw": 0.0, "head": 0.0, "wag": 0.0, "wings": 0.0, "bounce": 1.0, "crouch": 0.0}
	if _pose == "" or mode != ("cheer" if _pose == "won" else "stand"):
		return p
	_pose_t += delta
	var t := _pose_t
	var hops := absf(sin(t * 6.0))
	match _pose + " " + manner:
		"ready brave":      # chest out, wings wide, a stamp now and then
			p.merge({"pitch": -0.15 + 0.05 * absf(sin(t * 3.5)), "head": -0.12, "wings": 0.7}, true)
		"ready playful":    # can't keep still
			p.merge({"lift": hops * 0.17, "roll": sin(t * 6.0) * 0.09, "wag": 1.0}, true)
		"ready shy":        # small, trembling, a look to either side
			p.merge({"crouch": 0.06, "head": 0.34, "roll": sin(t * 34.0) * 0.012, "yaw": sin(t * 1.6) * 0.3}, true)
		"ready social":     # hello! hello! to everyone in line
			p.merge({"yaw": sin(t * 2.0) * 0.85, "wag": 1.0, "lift": hops * 0.05, "head": 0.12 * sin(t * 4.0)}, true)
		"ready curious":    # what's this line made of?
			p.merge({"head": 0.46 + sin(t * 8.0) * 0.05, "yaw": sin(t * 1.2) * 0.45, "pitch": 0.05}, true)
		"ready bossy":      # glaring at the lanes beside it, pawing the ground
			p.merge({"yaw": 0.6 * clampf(sin(t * 2.0) * 3.0, -1.0, 1.0), "pitch": 0.06 + 0.06 * maxf(0.0, sin(t * 9.0)), "head": 0.14}, true)
		"won brave":        # up on its hind legs with a roar
			p.merge({"pitch": -0.5 * (0.7 + 0.3 * sin(t * 2.4)), "head": -0.3, "wings": 1.0, "bounce": 0.2}, true)
		"won playful":      # spinning hops
			p.merge({"yaw": t * 6.5, "bounce": 1.2}, true)
		"won shy":          # tiny hops, looking at its feet
			p.merge({"head": 0.4, "yaw": 0.35 + sin(t * 1.2) * 0.15, "roll": sin(t * 3.0) * 0.05, "bounce": 0.3}, true)
		"won social":       # round and round, a wave for every side of the crowd
			p.merge({"yaw": t * 1.7, "bounce": 0.7, "head": -0.1}, true)
		"won curious":      # who, me?
			p.merge({"roll": sin(t * 2.2) * 0.17, "yaw": sin(t * 1.5) * 0.9, "bounce": 0.35}, true)
		"won bossy":        # of course it did
			p.merge({"head": -0.24, "pitch": -0.1, "yaw": sin(t * 1.3) * 0.5, "bounce": 0.15}, true)
		"placed", "placed ", "placed brave", "placed playful", "placed shy", "placed social", "placed curious", "placed bossy":   # well run
			p.merge({"lift": hops * 0.13 * exp(-t * 0.35), "wag": 1.0 if manner != "shy" else 0.4, "head": 0.2 if manner == "shy" else 0.0}, true)
		"lost brave":       # head down… no: next time!
			var up := smoothstep(1.4, 2.0, t)
			p.merge({"head": lerpf(0.42, -0.1, up), "pitch": -0.08 * up, "lift": up * maxf(0.0, sin(t * 7.0)) * 0.1, "wings": 0.5 * up}, true)
		"lost playful":     # that was fun anyway
			p.merge({"lift": hops * 0.15, "roll": sin(t * 8.0) * 0.13, "wag": 1.0}, true)
		"lost shy":         # oh
			p.merge({"crouch": 0.08, "head": 0.5, "yaw": 0.7}, true)
		"lost social":      # hooray for the others
			p.merge({"lift": hops * 0.12, "yaw": sin(t * 1.8) * 0.8, "wag": 0.8}, true)
		"lost curious":     # hm. How did that happen?
			p.merge({"roll": 0.16 * sin(t * 1.4), "yaw": sin(t * 0.9) * 0.6, "head": 0.2}, true)
		"lost bossy":       # turns its back on the lot of them, and stamps
			p.merge({"yaw": 2.5, "lift": maxf(0.0, sin(t * 8.0)) * 0.07, "head": 0.16}, true)
		"lost ":
			p.merge({"head": 0.3}, true)
	var k := smoothstep(0.0, 0.45, t)
	for n in p:
		p[n] = lerpf(1.0, p[n], k) if n == "bounce" else p[n] * k
	return p


## However it's turned (by this much), its lowest foot stays on the ground: how far up it has to go for that.
## up: how far it's reared up, on back feet that stay flat.
func _on_its_feet(turned: Basis, up := 0.0) -> float:
	find_feet()
	var low := INF
	var flat := Basis(Vector3.RIGHT, up)
	for i in _soles.size():
		var p := _soles[i]
		if _sole_hip[i] != Vector3.ZERO:
			p = _sole_hip[i] + flat * (p - _sole_hip[i])
		low = minf(low, (turned * p).y)
	return _sole_y - low


## Finds its feet, if it hasn't yet (worth doing before anyone's watching: a phone takes a moment).
func find_feet() -> void:
	if _soles.is_empty():
		_find_soles()


## The points of its feet (and a swim dino's tummy, which it lies on) that can touch the ground first when
## it leans, whichever way: only the ones that stick out farthest, down and to every side.
func _find_soles() -> void:
	var all := PackedVector3Array()
	var hips := PackedVector3Array()
	for n: String in LEGS + (["Body"] if data.species == "swim_dino" else []):
		var mi := _parts.get(n) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var at: Transform3D = _rest[n]
		var up := mi.get_parent() as Node3D
		while up and up != _pivot:
			at = up.transform * at
			up = up.get_parent() as Node3D
		for v in Evolved.underside(mi, _evo, 0.12):
			all.append(at * v)
			hips.append(at.origin if n.begins_with("LegB") and data.species != "swim_dino" else Vector3.ZERO)
	_soles.clear()
	_sole_hip.clear()
	if all.is_empty():
		_soles.append(Vector3.ZERO)
		_sole_hip.append(Vector3.ZERO)
		_sole_y = 0.0
		return
	var ways := [Vector3.DOWN]
	for i in 16:
		var side := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
		for steep: float in [0.12, 0.35, 0.8]:
			ways.append(side * steep + Vector3.DOWN)
	_sole_y = INF
	for w: Vector3 in ways:
		for back: bool in [false, true]:   # (its back feet on their own: they can stay flat)
			var best := -1
			var far := -INF
			for i in all.size():
				if (hips[i] != Vector3.ZERO) == back and w.dot(all[i]) > far:
					far = w.dot(all[i])
					best = i
			if best < 0:
				continue
			if not all[best] in _soles:
				_soles.append(all[best])
				_sole_hip.append(hips[best])
			_sole_y = minf(_sole_y, all[best].y)


## The tail ball pops into a heart (winning).
func show_heart(on: bool) -> void:
	_heart = 1.0 if on else 0.0


# ---- The bonk (the Colosseum) ----

## A polite nod before the bout.
func bow() -> void:
	_play("bow", [[0.22, 0.5, 0.08], [0.36, 0.5, 0.08], [0.6, 0.0, 0.0]])


## How big it's shown.
func size() -> float:
	return _model.scale.x


## Rears its head back, ready to bonk (and holds it there).
func wind_up() -> void:
	var B := Tune.BONK
	_play("wind", [[0.26, -B.REAR, -B.REAR_LEAN]])


## Swings its head down so the hit lands `hit_at` seconds from now.
func bonk(hit_at: float) -> void:
	var B := Tune.BONK
	var after: float = hit_at + B.STOP + B.HOLD
	_play("bonk", [[maxf(0.01, hit_at - B.STRIKE), -B.REAR * 1.1, -B.REAR_LEAN * 0.5], [hit_at, B.DOWN, B.DOWN_LEAN],
		[after, B.DOWN * 0.9, B.DOWN_LEAN], [after + 0.2, -0.08, 0.0], [after + 0.32, 0.0, 0.0]])


## Knocked back: the head snaps back, off its feet, and lands with a squash.
## hard: 0 to 1 (more for a big bonk or out of the ring).
func knock(hard: float) -> void:
	var B := Tune.BONK
	var h := maxf(B.SOFTEST, hard)
	_act_hard = h
	var air := knock_time(hard)
	_play("knock", [[0.07, -B.SNAP * minf(h, 1.0), -B.SNAP_LEAN * minf(h, 1.1)], [air, -B.SNAP * 0.3, -0.04],
		[air + 0.1, 0.24, 0.05], [air + 0.28, 0.0, 0.0]])
	dazed = air + 0.25


## How long it's off its feet.
static func knock_time(hard: float) -> float:
	return Tune.BONK.AIR * (0.6 + 0.4 * maxf(Tune.BONK.SOFTEST, hard))


func _play(what: String, keys: Array) -> void:
	_act = what
	_act_t = 0.0
	_act_keys = keys
	_act_from = Vector2(_head, _lean)


func _act_tick(delta: float) -> void:
	dazed = maxf(0.0, dazed - delta)
	if _act == "":   # (napping, its head droops; charging, its horns go first)
		var to: float = Tune.BONK.NAP_DROOP if mode == "nap" else (0.5 if _move == "Horn Charge" and _move_left > 0.0 else peer + _pose_head)
		_head = move_toward(_head, to, delta * (1.5 if mode == "nap" else 4.0))
		return
	_act_t += delta
	var from := _act_from
	var t0 := 0.0
	for k in _act_keys:
		var to := Vector2(k[1], k[2])
		if _act_t < k[0]:
			var u := smoothstep(0.0, 1.0, (_act_t - t0) / (k[0] - t0))
			_head = lerpf(from.x, to.x, u)
			_lean = lerpf(from.y, to.y, u)
			return
		from = to
		t0 = k[0]
	_head = from.x
	_lean = from.y
	if _act != "wind":
		_act = ""


## How far in front of its middle it reaches (m) with its head and body at
## these angles: what keeps two dinos touching without overlapping.
func reach(head := 0.0, lean := 0.0) -> float:
	if _points.is_empty():
		_gather_points()
	var pv := _swing_pivot()
	var turn := Basis(Vector3.RIGHT, head)
	var tip := Basis(Vector3.RIGHT, lean)
	var far := 0.0
	for i in _points.size():
		var p := _points[i]
		if _point_w[i] > 0.0:
			p = p.lerp(turn * (p - pv) + pv, _point_w[i])
		far = maxf(far, (tip * p).z)
	return far * _model.scale.x


func _gather_points() -> void:
	var ahead := Grown.move() * _grown + Evolved.head(data.species, _evo)   # (a grown blob or an evolved swim dino: its head is what reaches furthest)
	for mi in Look.meshes(_model):
		if not mi.visible or not mi.mesh or mi.name.begins_with("Tail") or mi.name.begins_with("Wing") or mi.name.begins_with("Evo_"):
			continue
		var at := mi.transform
		var up := mi.get_parent() as Node3D
		while up and up != _model:
			at = up.transform * at
			up = up.get_parent() as Node3D
		var vs: PackedVector3Array = Evolved.points(mi, _evo) if mi.name.begins_with("Horn") else mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, vs.size(), 5):   # (every fifth point is plenty)
			var p := at * vs[i]
			_point_w.append(_head_weight(p))
			_points.append(p + ahead * _point_w[-1])


func _swing_pivot() -> Vector3:   # (model space; Blender's (x, y, z) = (x, -z, y))
	return Vector3(0, _swing_cfg.PIVOT[1], -_swing_cfg.PIVOT[0])


func _head_weight(p: Vector3) -> float:
	var pl: Array = _swing_cfg.PLANE
	return smoothstep(pl[4], pl[5], (-p.z - pl[0]) * pl[2] + (p.y - pl[1]) * pl[3])


## Through a ring: it shoots forward for `secs`, spinning `turns` times
## (never more than two left to go), wings swept back, streaks rushing past.
func rush(secs: float, turns: float, colors := [Color.WHITE, Color("#7fe3ff")]) -> void:
	_rush = maxf(_rush, secs)
	_spin = minf(_spin + turns, 2.0)
	_spin_s = Tune.RACE_SKILL.RUSH.SPIN_S if _spin <= 1.0 else Tune.RACE_SKILL.RUSH.PERFECT_SPIN_S
	_make_streaks(colors)


## Its special move begins: Stampede, Sky Glide, Dolphin Dive, Horn Charge or
## Roly-Poly, for `secs`.
func special(what: String, secs: float, color: Color) -> void:
	_move = what
	_move_left = secs
	_roll_turn = 0.0
	_glide_t = 0.0
	_make_streaks([color, Color.WHITE, color.lightened(0.4)])


## Sky Glide's wings: BEATS strong strokes (up slowly, down hard), then a
## glide on wide wings before the next few. x: the wings' angle (+ up), y: their
## tilt, z: how far the stroke lifts the body (m).
static func _glide_beat(t: float) -> Vector3:
	var G: Dictionary = Tune.SPECIAL.GLIDE
	var beats: float = G.BEATS * G.BEAT_S
	var u := fmod(t, beats + G.HOLD_S)
	var on := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(beats - 0.1, beats + 0.12, u))
	var p := TAU * u / float(G.BEAT_S)
	var q := p + 0.5 * sin(p)   # (quick down, easy up)
	var wide: float = Tune.GAITS.SPREAD.flyno + sin(t * 4.0) * 0.05
	return Vector3(lerpf(wide, G.MIDDLE + sin(q + 0.6) * G.SWING, on), -cos(q + 0.6) * G.TILT * on, -sin(q - 0.5) * G.LIFT * on)


func _make_streaks(colors: Array) -> void:
	if _streaks.is_empty():
		var ball := SphereMesh.new()   # (squashed into a long thin sliver)
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 6
		ball.rings = 4
		for i in int(Tune.RACE_SKILL.RUSH.STREAKS):
			var s := MeshInstance3D.new()
			s.mesh = ball
			s.material_override = StandardMaterial3D.new()
			s.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(s)
			_streaks.append(s)
			_streak_at.append([TAU * i / float(Tune.RACE_SKILL.RUSH.STREAKS) + randf_range(-0.2, 0.2), randf_range(0.8, 1.25), randf(), randf_range(1.6, 2.6)])
	for i in _streaks.size():
		_streaks[i].material_override.albedo_color = colors[i % colors.size()]


## Over the finish line: it just rounds off the turn it's in.
func end_rush() -> void:
	_rush = 0.0
	_move_left = 0.0
	_spin = minf(_spin, fmod(_spin, 1.0))


func _rush_tick(delta: float) -> void:
	var R: Dictionary = Tune.RACE_SKILL.RUSH
	_rush = maxf(0.0, _rush - delta)
	_rush_k = move_toward(_rush_k, 1.0 if _rush > 0.0 and mode == "fly" else 0.0, delta / (0.12 if _rush > 0.0 else 0.25))
	_spin = maxf(0.0, _spin - delta / _spin_s)
	_move_left = maxf(0.0, _move_left - delta)
	_move_k = move_toward(_move_k, 1.0 if _move_left > 0.0 else 0.0, delta / 0.2)
	var show := maxf(_rush_k, _move_k * 0.8)
	for i in _streaks.size():
		var s := _streaks[i]
		s.visible = show > 0.02
		if s.visible:
			var q: Array = _streak_at[i]
			q[2] = fmod(q[2] + delta * q[3], 1.0)
			var size: float = _model.scale.x
			var long := sin(q[2] * PI)   # (each one stretches out as it goes by, and thins away)
			s.position = Vector3(cos(q[0]) * q[1] * size, 0.75 * size + sin(q[0]) * q[1] * 0.85 * size, lerpf(1.6, -2.6, q[2]) * size)
			s.scale = Vector3(0.075, 0.075, 1.9 * long + 0.05) * size * Vector3(show, show, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_rush_tick(delta)
	_hop = maxf(0.0, _hop - delta * 2.4)
	_soar_k = move_toward(_soar_k, 1.0 if soaring else 0.0, delta / (0.9 if soaring else 0.25))
	lunge = maxf(0.0, lunge - delta * 3.0)
	trip = maxf(0.0, trip - delta * 1.5)
	_blink = maxf(0.0, _blink - delta)
	if _t > _next_blink:
		_blink = 0.13
		_next_blink = _t + randf_range(2.0, 5.0)
	var moving := mode in ["run", "swim", "fly", "push", "climb"]
	var legs_go := speed * (0.6 if winded else 1.0)
	_streaming = lerpf(_streaming, (1.0 if boosting or mode == "fly" else 0.75) if moving else 0.0, minf(1.0, delta * 3.0))
	Gear.flutter(_gear, _streaming)
	var gr: Dictionary = _gait.run
	var gs: Dictionary = _gait.swim
	var gf: Dictionary = _gait.fly
	_stride += delta * (9.0 * gr.cadence if mode == "run" else 6.0) * legs_go * (1.25 if boosting else 1.0)
	if _move_k > 0.0 and _move in ["Stampede", "Horn Charge"]:   # (legs a blur)
		_stride += delta * 9.0 * _move_k
	var swing := sin(_stride) * (0.75 if moving else 0.0)

	var ps := _strike_now(delta)
	var lift := 0.0
	var pitch := 0.0
	var roll := 0.0
	var bob: float = absf(sin(_stride)) * 0.08 * gr.bob if mode in ["run", "push"] else 0.0
	if mode == "run":
		swing = sin(_stride) * gr.amp
		roll += cos(_stride) * gr.waddle
		pitch += gr.pitch + sin(_stride + 0.7) * 0.1 * gr.gallop   # (a galloper rocks front to back)
	match mode:
		"swim":
			lift = 0.30 - 0.66 * Tune.DINO_SIZE + (sin(_t * 3.0) * 0.03 + sin(_t * 5.2) * gs.wave - gs.sink) * Tune.DINO_SIZE   # (0.30: where the water is)
			pitch = gs.pitch - cos(_t * 5.2) * gs.dive
			swing = sin(_t * gs.rate) * gs.stroke
			roll = sin(_t * gs.rate) * gs.roll
		"fly":
			lift = sin(_t * gf.sway * 1.6) * gf.wobble
			roll = sin(_t * gf.sway) * gf.roll
			pitch = gf.pitch + Tune.RACE_SKILL.RUSH.DIVE * _rush_k
		"push":
			pitch = 0.18 + lunge * 0.25
		"cheer":
			lift = absf(sin(_t * 5.0)) * 0.35 * ps.bounce
		"nap":   # curled low, breathing slowly
			lift = (-0.18 + sin(_t * 1.6) * 0.02) * Tune.DINO_SIZE
			pitch = 0.22
	if boosting and mode in ["run", "swim", "push"]:
		pitch += 0.14
	var gliding := 0.0    # Sky Glide: wings held out wide, legs tucked
	var sliding := 0.0    # Dolphin Dive on land: on its belly
	if _move_k > 0.0:
		var size: float = _model.scale.x
		match _move:
			"Stampede":
				pitch += 0.22 * _move_k
				bob *= 1.0 + 0.8 * _move_k
			"Horn Charge":
				pitch += 0.12 * _move_k
				bob *= 1.0 + 0.5 * _move_k
			"Sky Glide":
				gliding = _move_k
				bob *= 1.0 - _move_k
				_glide_t += delta
				_beat = _glide_beat(_glide_t)
				lift += _beat.z * _move_k   # (each beat lifts it)
				if mode in ["run", "push", "swim"]:
					lift += (0.95 + sin(_t * 3.0) * 0.08) * _move_k
				pitch = lerpf(pitch, 0.05 - _beat.z * 0.5, _move_k)
				roll += sin(_t * 2.4) * 0.16 * _move_k
			"Dolphin Dive":
				if mode == "swim":   # up out of the water and under again
					lift += sin(_t * 7.5) * 0.85 * _move_k
					pitch -= cos(_t * 7.5) * 0.6 * _move_k
				elif mode in ["run", "push"]:
					sliding = _move_k
					bob *= 1.0 - _move_k
					lift -= 0.22 * size * _move_k
					roll += sin(_t * 9.0) * 0.07 * _move_k
				else:
					roll += sin(_t * 5.0) * 0.25 * _move_k
	lift += sin(_hop * PI) * 0.7 + ps.lift
	pitch += ps.pitch
	roll += ps.roll
	if teeter:   # arms-out wobble on the edge
		roll += sin(_t * 9.0) * 0.18
		pitch -= 0.15 + sin(_t * 4.5) * 0.08
	if startled > 0.0:
		pitch -= 0.14 * startled
		roll += sin(_t * 41.0) * 0.05 * startled
	_pose_head = ps.head
	var splay := 0.0
	var squash := 0.0
	_act_tick(delta)
	if _act != "" or _lean != 0.0:
		pitch += _lean
		if not mode in ["stand", "cheer"]:
			lift += absf(sin(_lean)) * 0.45 * _model.scale.x   # (leaning, its low feet stay on the ground)
	if _act == "knock":
		var air := knock_time(_act_hard)
		var u := _act_t / air
		if u < 1.0:
			lift += Tune.BONK.HEIGHT * _act_hard * 4.0 * u * (1.0 - u)
			splay = sin(minf(u * 1.5, 1.0) * PI * 0.5) * 0.55
		else:
			squash = Tune.BONK.SQUASH * minf(_act_hard, 1.0) * maxf(0.0, sin(minf((_act_t - air) / 0.2, 1.0) * PI))
	if trip > 0.0:   # a stumble: nose down, a wobble
		pitch += sin(trip * PI) * 0.45
		roll += sin(trip * 18.0) * 0.12 * trip
	if (mode == "swim") != _was_in:   # (down into the water and up out of it, not all at once)
		_was_in = not _was_in
		_dip = _last_lift - lift
	_last_lift = lift + _dip
	_pivot.position = Vector3(0, lift + _dip + bob + _up + maxf(0.0, -_sole_y - _up - SINKS), lunge * 0.3)
	_dip *= exp(-9.0 * delta)
	_pivot.rotation = Vector3(pitch, ps.yaw, roll)
	squash += ps.crouch
	var up := maxf(0.0, -pitch) if mode in ["stand", "cheer"] else 0.0   # how far it's reared up
	_pivot.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
	if mode in ["stand", "cheer"] and (absf(pitch) > 0.001 or absf(roll) > 0.001 or squash > 0.0):
		_pivot.position.y += _on_its_feet(_pivot.basis, up)
	if _rush_k > 0.0:   # stretched out, slim and fast
		var st: float = Tune.RACE_SKILL.RUSH.STRETCH * _rush_k
		_pivot.scale *= Vector3(1.0 - st * 0.4, 1.0 - st * 0.4, 1.0 + st)
	if _move == "Roly-Poly" and _move_k > 0.0 or fmod(_roll_turn, TAU) > 0.05 and _move == "Roly-Poly":   # head over heels, all tucked in (it finishes the turn it's in)
		var was := _roll_turn
		_roll_turn += delta * TAU * 1.9
		if _move_left <= 0.0 and floorf(_roll_turn / TAU) > floorf(was / TAU):
			_roll_turn = 0.0
			_move = ""
		var mid := Vector3(0, 0.62 * _model.scale.x, 0)
		var by := Basis(Vector3.RIGHT, _roll_turn)
		_pivot.basis = by * _pivot.basis
		_pivot.position = by * (_pivot.position - mid) + mid + Vector3.UP * 0.36 * _model.scale.x * smoothstep(0.0, 1.0, 1.0 - cos(_roll_turn))   # (up, so its head clears the ground)
	if _spin > 0.0:   # a barrel roll round its middle (not its feet), easing out of the last turn
		var turn := TAU * (_spin if _spin > 1.0 else _spin * _spin * (3.0 - 2.0 * _spin))
		var mid := Vector3(0, 0.75 * _model.scale.x, 0)
		var roll_by := Basis(Vector3.BACK, turn)
		_pivot.basis = roll_by * _pivot.basis
		_pivot.position = roll_by * (_pivot.position - mid) + mid
	_show_head()

	# Legs: running strides; tucked back in flight; paddling in water.
	for leg in LEGS:
		var front: bool = leg.begins_with("LegF")
		var a: float = swing if (leg == "LegFL" or leg == "LegBR") else -swing
		if mode == "run" and gr.gallop > 0.0:
			a = lerpf(a, sin(_stride + (0.0 if front else 2.4) + (0.25 if leg.ends_with("L") else 0.0)) * gr.amp, gr.gallop)
		elif mode == "swim":
			a = lerpf(a, (1.0 if not front else 0.75) + a * 0.3, gs.trail)
		if mode == "fly":
			a = lerpf((0.9 if not front else 0.5) + 0.35 * _rush_k, sin(_t * 9.0 + (0.0 if front else 1.6)) * 0.3, gf.dangle * (1.0 - _rush_k))
		elif mode == "stand" or mode == "cheer":
			a = 0.0 if front or data.species == "swim_dino" else up   # (its back feet stay flat under it)
		elif mode == "nap":
			a = 0.9 if front else -0.7   # legs tucked
		if gliding > 0.0:
			a = lerpf(a, 0.9 if not front else 0.5, gliding)
		if _soar_k > 0.0:   # (tucked back, out of the wind)
			a = lerpf(a, 0.9 if not front else 0.5, minf(1.0, _soar_k * 2.0))
		if sliding > 0.0:
			a = lerpf(a, -1.2 if front else 1.2, sliding)
		if _roll_turn > 0.0:   # (tucked in)
			a = 1.1 if front else -1.1
		if startled > 0.0:
			a = lerpf(a, -0.75 if front else 0.65, startled)
		if splay > 0.0:   # knocked off its feet: legs flung forward
			a = -splay if front else -splay * 0.6
		_set_part(leg, Basis(Vector3.RIGHT, a))
	# Wings: flapping hard in flight, a flutter when boosting, resting otherwise.
	var flap := 0.0
	if mode == "fly":
		_wing_t += delta * gf.rate * (1.4 if boosting else 1.0) * (0.7 if winded else 1.0)
		var hold: float = gf.glide * smoothstep(-0.2, 0.5, sin(_t * 1.5)) * (0.3 if boosting else 1.0)   # (a few beats, then a glide)
		var wide := Gait.spread(data)
		flap = lerpf(sin(_wing_t) * gf.flap + minf(wide, 0.0) * 0.4, wide + sin(_t * 2.5) * 0.05, hold)
	elif mode == "cheer" or boosting:
		flap = sin(_t * 20.0) * 0.5
	else:
		flap = sin(_t * 2.0) * 0.05
	var feather := 0.0   # (the wings' tilt: they slice up and push down)
	if gliding > 0.0:   # Sky Glide: three big, easy beats, then it rides them, wings wide
		flap = lerpf(flap, _beat.x, gliding)
		feather = _beat.y * gliding
	if _soar_k > 0.0:   # off the waterfall: a few hard beats, then wings held out wide
		var W: Array = Tune.RACEWAY.LEAP.WINGS_AT
		var holds := smoothstep(W[0], W[1], float(data.stats.get("fly", 0))) * smoothstep(0.55, 1.0, _soar_k)
		flap = lerpf(flap, Gait.spread(data) + sin(_t * 3.2) * 0.06, holds)
	flap = lerpf(flap, 0.6 + sin(_t * 36.0) * 0.25, startled)
	flap = lerpf(flap, 0.55 + sin(_t * 3.0) * 0.08, ps.wings)
	for w in _wings:
		var side := 1.0 if w.begins_with("WingR") else -1.0
		# (flying fast: swept back and held there, just trembling)
		_set_part(w, Gait.wing(data.species, side, lerpf(flap, 0.12 + sin(_t * 40.0) * 0.06, _rush_k), maxf(Tune.RACE_SKILL.RUSH.SWEEP * _rush_k, gr.sweep if mode == "run" else 0.0), feather))
	# Tail wags; the ball turns into a heart for a winner.
	if _parts.has("Tail"):
		var wag := sin(_t * (14.0 if mode == "cheer" else 5.0)) * (0.5 if mode == "cheer" else (float(gr.tail) if mode == "run" else (float(gs.tail) if mode == "swim" else 0.15)))
		if ps.wag > 0.0:
			wag = lerpf(wag, sin(_t * 13.0) * 0.5, ps.wag)
		_set_part("Tail", Basis(Vector3.UP, wag) * Basis(Vector3.RIGHT, up * TAIL_UP))   # (rearing up, it holds its tail clear of the ground)
	if _parts.has("TailHeart") and _parts.has("TailBall"):
		_parts.TailHeart.visible = _heart > 0.0
		_parts.TailBall.visible = _heart <= 0.0
		if _heart > 0.0:
			var k := 1.0 + 0.1 * maxf(0.0, sin(_t * TAU * 2.4))
			_parts.TailHeart.transform = Transform3D(_rest.TailHeart.basis.scaled(Vector3.ONE * k), _rest.TailHeart.origin)
	var closed := mode == "nap" or ((_blink > 0.0 or mode == "cheer" and not manner in ["brave", "curious", "bossy"] or (boosting and mode != "fly")) and not _mouth.beaming)
	var hidden := _shades != null and _shades_up < 0.35   # (his eyes are behind his shades)
	if not _look_cfg.is_empty():
		_show_mood()
		hidden = hidden or _look_cfg.has("sleeps") and not fond   # (Sundew's are shut)
		if _look_cfg.has("just"):
			_show_just(delta)
		if _look_cfg.has("hops"):   # (the frog on her hat)
			var hop_up := absf(sin(_t * 9.0)) * 0.07 if mode == "cheer" or boosting else 0.0
			_parts[_look_cfg.hops].position.y = _rest[_look_cfg.hops].origin.y + hop_up
	if _shades:
		_show_shades(delta)
	var ouch := dazed > 0.0 and _parts.has("SquintL") and not hidden
	for e in ["EyeL", "EyeR"]:
		_set_part(e, Basis.from_scale(Vector3(1.0 + 0.3 * startled, 0.15 if closed and startled < 0.3 else 1.0 + 0.35 * startled, 1)))
		if _parts.has(e):
			_parts[e].visible = not ouch and not hidden
	for e in ["SquintL", "SquintR", "Wobble"]:
		if _parts.has(e):
			_parts[e].visible = ouch
			if ouch:
				_set_part(e, Basis())
	_mouth.show(mode == "cheer", ouch)
	Gear.ride(_gear, delta, _streaming if mode != "swim" else _streaming * 0.5, 1.0 if mode == "nap" else 0.0)
	var glow := 0.25 + 0.15 * sin(_t * 18.0) if boosting else 0.0
	for mi in _skin:
		Look.param(mi, "flash", glow)
	_zzz.visible = mode == "nap"
	if _zzz.visible:
		_zzz.position.y = 1.3 + fmod(_t * 0.5, 1.0) * 0.4
	_sweat.visible = winded
	if winded:
		_sweat.position.y = 1.6 + fmod(_t, 0.8) * 0.3
	_puff.visible = boosting and mode in ["run", "push"] and fmod(_t, 0.3) < 0.15


func _set_part(n: String, rot: Basis) -> void:
	if _parts.has(n):
		var r: Transform3D = _rest[n]
		var t := Transform3D(r.basis * rot, r.origin)
		if _head != 0.0 and not n.begins_with("Leg") and n != "Tail":
			var by: Vector3 = _moved.get(n, Vector3.ZERO)   # (a grown blob's parts turn as they would on a baby, further along)
			t.origin -= by
			t = _with_head(t)
			t.origin += by
			if not _evo.is_empty() and not n.begins_with("Wing"):
				t.origin += Evolved.head(data.species, _evo, 0.0, _head) - Evolved.head(data.species, _evo)
		_parts[n].transform = t


## The head's angle, on the body and what it's wearing (their swing shapes:
## make_models.py's SWING), and on the horns and face.
var _head_shown := 0.0

func _show_head() -> void:
	if _head == _head_shown:
		return
	_head_shown = _head
	var a: float = sin(_head) / _swing_cfg.A
	var b: float = (1.0 - cos(_head)) / _swing_cfg.B
	var body := _parts.get("Body") as MeshInstance3D
	if body and body.mesh:
		for k in [["swing_a", a], ["swing_b", b]]:
			var i := body.find_blend_shape_by_name(k[0])
			if i >= 0:
				Look.shape(body, i, k[1])
	Gear.set_shape(_gear, "swing_a", a)
	Gear.set_shape(_gear, "swing_b", b)
	if not _evo.is_empty():
		Evolved.swing(body, _evo, a, b)
		for mi in _gear:
			Evolved.swing(mi, _evo, a, b)
		if Evolved.moves_head(data.species):
			Evolved.move_hats(_gear, Evolved.head(data.species, _evo, 0.0, _head))
	for h in ["HornL", "HornR", "HornNose", "Frown"]:
		if _parts.has(h):
			_set_part(h, Basis())
	if _head == 0.0:   # (back at rest: the face too, even if it isn't redrawn)
		for e in ["SquintL", "SquintR", "Wobble"]:
			if _parts.has(e):
				_set_part(e, Basis())


## Where a part fixed to the head goes as the head turns.
func _with_head(t: Transform3D) -> Transform3D:
	var w := _head_weight(t.origin)
	if w <= 0.0:
		return t
	var pv := _swing_pivot()
	var turn := Basis(Vector3.RIGHT, _head)
	var p := t.origin.lerp(turn * (t.origin - pv) + pv, w)
	return Transform3D(Basis(Vector3.RIGHT, _head * w) * t.basis, p)
