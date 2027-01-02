extends RefCounted
## What sheepy girl joins in with: the treadmill, the trampoline, dancing, birthdays (a party hat and a horn to toot),
## huddles, naps, sandcastles… She keeps at it until she's walked off or her Stop button is pressed.

# A dino doing this -> [what her button says, what she does].
const WITH := {
	"dance": ["Dance", "dance"], "huddle": ["Group hug", "hug"], "sleep": ["Sit with", "sit"], "party": ["Party", "party"],
	"bounce": ["Cheer", "cheer"], "treadmill": ["Cheer", "cheer"], "practice": ["Cheer", "cheer"], "zoomies": ["Cheer", "cheer"],
	"fly": ["Cheer", "cheer"], "spar": ["Cheer", "cheer"], "paddle": ["Cheer", "cheer"], "float": ["Sit with", "sit"],
}
# …and what there is to do with things: on her own, or with the dino that's there.
const TOYS := {
	"bounce": ["Bounce", "bounce"], "run": ["Run", "run"], "castle": ["Build", "pat"], "snowman": ["Build", "pat"], "statue": ["Pose", "pose"],
	"lounge": ["Sit with", "sit"], "sled": ["Cheer", "cheer"], "igloo": ["Cheer", "cheer"],
}
const LASTS := {"cheer": 4.5, "pat": 9.0, "hug": 7.0}   # seconds (the others: as long as you like)
const HOP := 6.3               # how hard each bounce (m/s): higher than a dino's
const JOG := 4.2
const MAT_FLIP := 0.8          # seconds a somersault takes
const HAT := Vector3(0, 0.432, 0.0)        # on the middle of her head, between the horns (her HeadJ)
const HORN := Vector3(0, 0.034, 0.188)     # at her mouth
const TOOT_S := 1.35

var g: Node3D                  # her (girl.gd)
var garden: Node
var kind := ""
var toy: Decor = null
var pal: Dino = null
var middle := Vector3.ZERO     # of the circle, the music…
var fast := false
var music: Decor = null        # what she's dancing to
var _t := 0.0
var _tick := 0.0
var _n := 0
var _flip := 0.0
var _whirl := 0.0
var _hat: Node3D = null
var _horn: Node3D = null
var _roll: Node3D = null       # the paper that rolls out…
var _tip: Node3D = null        # …and what's still rolled up at its end
var _toot_t := -1.0
var _tooted := false
var _party := false


func _init(girl: Node3D) -> void:
	g = girl
	garden = girl.garden


# ---- What there is to do here ----

## [words, what it does], or [] if there's nothing going on near her.
func offer() -> Array:
	if g.held or g._ball_in or g.fruit != "":
		return []
	var best := []
	var least := 3.4
	for d: Dino in garden.dinos:
		var what := doing(d)
		if what.is_empty():
			continue
		var far: float = g._flat(d.position - g.position).length() + (0.9 if d.action == "sleep" else 0.0)
		if far < least:
			least = far
			best = [what[0], go.bind(what[1], d._toy if what[1] in ["pat", "pose"] else null, d)]
	for dc: Decor in garden.decor:
		if dc.has_meta("held") or dc.user and is_instance_valid(dc.user):
			continue
		var what: Array = TOYS.get(dc.toy(), ["Dance", "dance"] if dc.info.get("music", false) else [])
		if what.is_empty() or what[1] in ["cheer", "sit"]:
			continue
		var far: float = g._flat(dc.position - g.position).length() - dc.radius()
		if far < (3.0 if what[1] == "dance" else 1.3) and far < least:
			least = far
			best = [what[0], go.bind(what[1], dc, null)]
	return best


func doing(d: Dino) -> Array:
	if d == g.held or d.fade_now() > 0.5:
		return []
	if d.action == "pastime":
		return TOYS.get(d._toy.toy(), []) if d._toy and is_instance_valid(d._toy) else []
	return WITH.get(d.action, [])


## Her buttons while she's at it.
func choices() -> Array:
	var out := [["Stop", stop]]
	match kind:
		"run": out.append(["Slower" if fast else "Faster!", func(): fast = not fast])
		"bounce": out.append(["Flip!", flip])
		"dance": out.append(["Spin", spin])
	if _hat:
		out.append(["Toot!", toot])
	return out


## You tapped something: she goes if it's for her. False: it's for the dinos.
func tapped(dc: Decor) -> bool:
	var music: bool = dc.info.get("music", false)
	if not (dc.toy() in ["bounce", "run"] or music) or g.held or g._ball_in or g.state != "free" or dc.user and is_instance_valid(dc.user):
		return false
	go("dance" if music else TOYS[dc.toy()][1], dc, null)
	return true


# ---- Starting and stopping ----

func go(what: String, it: Decor, d: Dino) -> void:
	if g.state == "busy" or g.held:
		return
	var at: Vector3 = g.position
	match what:
		"run", "bounce", "pose": at = g._near_spot(it.position, it.radius() + 0.35)
		"pat": at = g._near_spot(it.position, it.radius() + 0.45)
		"dance":
			var box: Node3D = it if it else garden.music_spot()
			if d and box and g._flat(box.position - d.position).length() > 5.0:
				box = null
			it = box as Decor
			middle = box.position if box else d.position
			at = g._near_spot(middle, 1.9)
		"hug":
			middle = Vector3.ZERO
			var ring: Array = garden.dinos.filter(func(o): return o.action == "huddle" and o.position.distance_to(d.position) < 4.0)
			for o: Dino in ring:
				middle += o.position / ring.size()
			at = _gap_in(ring)
		"sit": at = g._beside(d) if d.action != "float" else g.position
		"party": at = g._near_spot(d.position, 1.2)
		"cheer":
			at = g.position if g._flat(d.position - g.position).length() > 1.3 else g._near_spot(d.position, 1.5)
	g._walk_to(at, _start.bind(what, it, d))


## The widest gap in a circle of dinos.
func _gap_in(ring: Array) -> Vector3:
	var far := 0.6
	for o: Dino in ring:
		far = maxf(far, g._flat(o.position - middle).length())
	var best: Vector3 = g.position
	var most := -INF
	for i in 24:
		var a := TAU * i / 24.0
		var p := middle + Vector3(sin(a), 0, cos(a)) * (far + 0.42)
		var room := INF
		for o: Dino in ring:
			room = minf(room, g._flat(o.position - p).length())
		room = minf(room, 1.2) - g._flat(g.position - p).length() * 0.05 \
			+ 0.45 * Vector3(sin(a), 0, cos(a)).dot(garden._cam_forward())   # (across from you, where you see her face)
		if room > most and g._free(p):
			most = room
			best = p
	return best


func _start(what: String, it: Decor, d: Dino) -> void:
	if it and (not is_instance_valid(it) or it.is_queued_for_deletion() or it.has_meta("held")) or d and not is_instance_valid(d) \
			or what in ["run", "bounce", "pose"] and g._flat(it.position - g.position).length() > it.radius() + 1.3:
		return
	if what in ["run", "bounce"] and it.user and is_instance_valid(it.user):   # (someone was quicker)
		Game.say("%s is on it right now." % it.who())
		return
	kind = what
	toy = it
	pal = d
	g.state = "play"
	g._path.clear()
	_t = 0.0
	_tick = 0.0
	_n = 0
	fast = false
	match what:
		"run", "bounce":
			it.user = g
			g._up_v = 3.6
			g._up = maxf(g._up, 0.001)
			Sfx.play("hop")
			var onto := Vector3(it.position.x, g.position.y, it.position.z)
			g.create_tween().tween_property(g, "position", onto, 0.24)
			if what == "run":
				var ahead: Vector3 = it.global_transform.basis.x
				g._face_goal = atan2(ahead.x, ahead.z)
				_call_over(it)
			else:
				g._show_you()
		"dance":
			g._show_you()
			music = it
			if it:
				_ask_to_dance(it)
		"hug", "pat", "pose":
			g._look_at(middle if what == "hug" else it.position)
			if what == "pose":
				g._show_you()
			if what == "hug":
				for o: Dino in garden.dinos:
					if o.action == "huddle" and o.position.distance_to(middle) < 3.0:
						o._happy = 2.0
						o.data.change("affection", 3.0)
				garden.float_text(pal, "🤗", Color("#f06292"))
		"sit", "party": g._show_you()
		"cheer":
			g._look_at(d.position)
			Sfx.play("cheer")


func stop() -> void:
	if kind == "":
		return
	if toy and is_instance_valid(toy) and toy.user == g:
		toy.user = null
		if kind == "run":
			toy.running = false
			toy.pace = 1.0
		if _t > 4.0 and g.is_inside_tree():
			_their_turn(toy, kind)
	_off = toy if kind in ["run", "bounce"] else null
	kind = ""
	pal = null
	_flip = 0.0
	music = null
	if g.state == "play":
		g.state = "free"
		g._take("stand")
		if _off and is_instance_valid(_off) and g._path.is_empty():   # (down beside it, the way she's being walked)
			g._up_v = 3.0
			g._up = maxf(g._up, 0.001)
			var to: Vector3 = _off.position + g._way().normalized() * (_off.radius() + 0.4)
			if g._way() == Vector3.ZERO or not g._free(to):
				to = g._near_spot(_off.position, _off.radius() + 0.4)
			g.create_tween().tween_property(g, "position", Vector3(to.x, g.position.y, to.z), 0.28)
	toy = null

var _off: Decor = null         # what she's just getting off


## How high up she's standing (m), on a belt or a mat.
func perch() -> float:
	var on := toy if kind in ["run", "bounce"] else _off
	if on == null or not is_instance_valid(on):
		_off = null
		return 0.0
	if on == _off and g._flat(on.position - g.position).length() > on.radius() * 0.75:
		_off = null
		return 0.0
	return float(Tune.TOYS.TREADMILL.BELT if on.toy() == "run" else Tune.TOYS.TRAMPOLINE.MAT) * on.fit()


# ---- Company ----

func _about(reach: float, from: Vector3) -> Array:
	var out: Array = garden.dinos.filter(func(o): return o.is_free() and not o.is_asleep() and o._sulk <= 0.0 and o.position.distance_to(from) < reach \
		and GardenMap.side(o.position) == GardenMap.side(from))
	out.sort_custom(func(a, b): return a.position.distance_to(from) < b.position.distance_to(from))
	return out


## On the treadmill: someone takes the one next to hers.
func _call_over(tm: Decor) -> void:
	for dc: Decor in garden.decor:
		if dc != tm and dc.toy() == "run" and (dc.user == null or not is_instance_valid(dc.user)) and dc.position.distance_to(tm.position) < Tune.TOYS.GROUP.NEAR and not dc.has_meta("held"):
			var who := _about(Tune.TOYS.GROUP.INVITE_REACH, tm.position).filter(func(o): return not o.data.baby and o.data.rest > 40.0)
			if not who.is_empty():
				Game.say("%s hops on the next one to keep her company! 💪" % who[0].data.name)
				who[0].run_treadmill(dc, false)
			return


func _ask_to_dance(box: Decor) -> void:
	var who := _about(8.0, box.position).filter(func(o): return o.action != "dance" and o.data.rest > 25.0).slice(0, 2)
	for o: Dino in who:
		o.dance(box, true)
	if not who.is_empty():
		Game.say("%s came to dance too! 🎶" % " and ".join(who.map(func(o): return o.data.name)))


## She's done: whoever was watching may want a go.
func _their_turn(it: Decor, what: String) -> void:
	var who := _about(5.0, it.position).filter(func(o): return not o.data.baby and o.data.rest > 35.0)
	if who.is_empty() or randf() > 0.7:
		return
	var o: Dino = who[0]
	await garden.get_tree().create_timer(0.7).timeout
	if is_instance_valid(o) and o.is_free() and is_instance_valid(it) and it.user == null and not it.has_meta("held"):
		Game.say("%s wants a turn too! 😄" % o.data.name)
		if what == "run":
			o.run_treadmill(it, false)
		else:
			o.bounce_on(it, false)


# ---- Every frame ----

func tick(delta: float) -> void:
	_t += delta
	_tick += delta
	if toy and (not is_instance_valid(toy) or toy.is_queued_for_deletion() or toy.has_meta("held")) or pal and not is_instance_valid(pal) or g.held:
		toy = null
		stop()
		return
	var steps := 0.0
	match kind:
		"run":
			if _t > 0.25:
				steps = g.RUN if fast else JOG
				toy.running = true
				toy.pace = 2.6 if fast else 1.7
			if _tick > 3.0:
				_tick = 0.0
				for o: Dino in garden.dinos:
					if o.action == "treadmill" and o.position.distance_to(g.position) < Tune.TOYS.GROUP.NEAR:
						_enjoy(o, "💪")
		"bounce": _bounce(delta)
		"dance":
			if int(Music.beat) % 16 == 15 and _whirl <= 0.0:
				spin()
			if _tick > 2.0:
				_tick = 0.0
				for o: Dino in garden.dinos:
					if o.action == "dance" and o.position.distance_to(g.position) < 4.5:
						_enjoy(o, "♪")
		"sit":
			if pal.action != "sleep" and pal.action != "float" and pal.action != "pastime" and _t > 2.0:   # (it's up again)
				pal._face_toward(g.position)
				pal._happy = 1.5
				stop()
				return
			if _tick > 4.0:
				_tick = 0.0
				pal.data.change("affection", 1.0)
				pal.data.add_bond(0.1)
				if _n % 2 == 0:
					garden.float_text(pal, "♥", Color("#f06292"))
				_n += 1
		"pat":
			if _tick > 0.55:
				_tick = 0.0
				if toy.toy() == "castle":
					toy.pat()
				else:
					toy.wiggle()
				Sfx.play("dig", 1.3)
				garden.color_puff(toy.position + (g.position - toy.position).normalized() * toy.radius() * 0.8 + Vector3(0, 0.35, 0), garden.pastimes._sand(), 3)
				if pal and _n % 4 == 3:
					_enjoy(pal, "♥")
				_n += 1
		"pose":
			if _tick > 2.2:
				_tick = 0.0
				_n += 1
				Sfx.play("pop")
				for o: Dino in _about(5.0, g.position).slice(0, 2):   # (an audience)
					o._face_toward(g.position)
					o._next_think = o._t + 2.0
					o.gesture([{"wings": 1.0, "paw": 1.0}, {"sit": 1.0, "paws": 1.0}, {"head": -0.25, "wings": 1.0}].pick_random(), 1.8)
		"cheer":
			g._face_goal = atan2(pal.position.x - g.position.x, pal.position.z - g.position.z)
			if g._up <= 0.0 and _tick > 0.55:
				_tick = 0.0
				g._up_v = 2.9
				g._up = 0.001
				pal._happy = maxf(pal._happy, 0.8)
				if _n == 2:
					_enjoy(pal, "📣")
				_n += 1
		"hug":
			if _t > 1.0 and not garden.dinos.any(func(o): return o.action == "huddle" and o.position.distance_to(middle) < 3.0):
				stop()
				return
	if _t > float(LASTS.get(kind, INF)):
		stop()
		return
	g._speed = move_toward(g._speed, steps, delta * 12.0)


func _bounce(delta: float) -> void:
	_whirl = maxf(0.0, _whirl - delta / 0.75)
	if _flip > 0.0:
		_flip = maxf(0.0, _flip - delta / MAT_FLIP)
	if g._up > 0.0 or _t < 0.2:
		return
	toy.squash()
	if toy.info.get("cloud", false):
		var c: Array = Tune.TOYS.TRAMPOLINE.PUFFS
		garden.color_puff(toy.position + Vector3(0, perch() + 0.1, 0), Color(c[_n % c.size()]), 9)
	Sfx.play("hop", randf_range(0.9, 1.1))
	g._up_v = HOP * randf_range(0.94, 1.04)
	g._up = 0.001
	_n += 1
	if _flips > 0:
		_flips -= 1
		_flip = 1.0
	elif _n % 4 == 0:
		_whirl = 1.0
	if _n % 2 == 0:
		for o: Dino in _about(6.0, toy.position).slice(0, 3):   # (they hop along)
			o._face_toward(toy.position)
			o._next_think = o._t + 2.0
			o.hop(2.4)
			o._happy = maxf(o._happy, 0.8)

var _flips := 0


func flip() -> void:
	_flips = mini(_flips + 1, 3)


func spin() -> void:
	_whirl = 1.0


func _enjoy(o: Dino, mark: String) -> void:
	o.data.change("affection", 1.0)
	o._happy = maxf(o._happy, 1.0)
	garden.float_text(o, mark, Color("#f06292"))


## Her pose while she's at it (girl.gd POSES' names, and "sit").
func pose(goal: Dictionary) -> void:
	var beat: float = Music.beat
	var s := sin(beat * PI)
	match kind:
		"bounce":
			goal.merge({"armL_z": 55.0, "armR_z": -55.0, "open": 1.0, "head_x": -6.0}, true)
			if _flip > 0.0:
				goal.merge({"legs": 55.0, "bow": 25.0, "armL_z": 10.0, "armR_z": -10.0}, true)
		"run":
			if fast:
				goal["open"] = 1.0
		"dance":
			var high := int(beat) % 8 >= 4
			goal.merge({"sway": s * 7.0, "twist": s * 9.0, "head_z": -s * 9.0, "legs": 12.0 * absf(s), "open": 1.0 if high else 0.0}, true)
			if high:   # (arms up, side to side)
				goal.merge({"armL_z": 105.0 + s * 22.0, "armR_z": -105.0 + s * 22.0}, true)
			else:
				goal.merge({"reachL": 0.8, "reachR": 0.8, "armL_x": -14.0 + s * 22.0, "armR_x": -14.0 - s * 22.0}, true)
		"sit":
			goal.merge({"sit": 1.0, "underL": 0.5, "underR": 0.5}, true)
			if _t > 5.0:   # (so cozy she nods off)
				goal.merge({"shut": 1.0, "head_z": -11.0, "head_x": 9.0 + 2.0 * sin(_t * 1.3)}, true)
		"hug": goal.merge({"bow": 30.0, "legs": 34.0, "reachL": 1.0, "reachR": 1.0, "armL_z": 30.0, "armR_z": -30.0, "head_z": -8.0, "shut": 1.0}, true)
		"pat":
			var p := sin(_t * TAU / 1.1)
			goal.merge({"bow": 32.0, "legs": 40.0, "reachL": 1.0, "reachR": 1.0, "armL_x": 12.0 * p, "armR_x": -12.0 * p, "head_x": -4.0}, true)
		"pose":
			goal.merge([
				{"armR_z": -120.0, "armL_z": 40.0, "head_z": 8.0, "sway": -6.0, "open": 1.0},
				{"armL_z": 78.0, "armR_z": -78.0, "twist": 16.0, "head_y": -14.0},
				{"reachL": 1.0, "reachR": 1.0, "armL_x": -45.0, "armR_x": -45.0, "twist": -14.0, "head_x": -12.0, "legs": 18.0},
				{"armL_z": 130.0, "armR_z": -130.0, "head_x": -10.0, "open": 1.0}][_n % 4], true)
		"cheer": goal.merge({"armL_z": 125.0 + 14.0 * sin(_t * 12.0), "armR_z": -125.0 + 14.0 * sin(_t * 12.0), "open": 1.0}, true)
		"party": goal.merge({"sway": 4.0 * sin(_t * 5.0), "head_z": -6.0 * sin(_t * 5.0)}, true)
	if _toot_t >= 0.0:
		goal["open"] = 0.0
		goal["head_x"] = -9.0


## Turns on top of the way she faces: [round (rad), head over heels (rad)].
func turns(delta: float) -> Array:
	if kind != "bounce":
		_whirl = maxf(0.0, _whirl - delta / 0.75)
	return [TAU * smoothstep(0.0, 1.0, 1.0 - _whirl) if _whirl > 0.0 else 0.0, TAU * smoothstep(0.0, 1.0, 1.0 - _flip) if _flip > 0.0 else 0.0]


# ---- Birthdays (life.gd) ----

## There's a party: she's off to her place in the circle, unless she's busy or you walk her somewhere else.
func invited(at: Vector3, spot: Vector3, who: Dino) -> void:
	_party = true
	middle = at
	if g.state in ["free", "play"] and not g.held and not g._ball_in and g._way() == Vector3.ZERO and g._flat(g.position - at).length() < 14.0:
		g._walk_to(spot if g._free(spot) else g._near_spot(at, 1.9), _start.bind("party", null, who))


## Party hats on (if she's near enough to be there), and off again afterwards.
func celebrate(on: bool, at := Vector3.ZERO) -> void:
	if on and _hat == null and g._flat(g.position - at).length() < 7.0:
		_hat = _make_hat()
		g._parts.HeadJ.add_child(_hat)
		_hat.position = HAT
		_hat.scale = Vector3.ONE * 0.01
		_hat.create_tween().tween_property(_hat, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_curl(false)
		if kind == "party":
			g._look_at(at)
			g._face_goal = lerp_angle(g._face_goal, atan2(garden.camera.global_position.x - g.position.x, garden.camera.global_position.z - g.position.z), 0.4)
	elif not on:
		_party = false
		if _hat:
			_hat.queue_free()
			_hat = null
			_curl(true)
		if kind == "party":
			stop()


func _curl(on: bool) -> void:   # (the little curl on top of her head, tucked under the hat)
	var c: Node3D = g._m.find_child("Curl", true, false)
	if c:
		c.visible = on


func partying() -> bool:
	return _hat != null


func toot() -> void:
	if _toot_t >= 0.0 or g.held or g.state == "busy":
		return
	_toot_t = 0.0
	_tooted = false
	if _horn == null:
		_horn = _make_horn()
		g._parts.HeadJ.add_child(_horn)
		_horn.position = HORN
	_horn.visible = true


## The horn: up to her mouth, out it rolls with a toot, and back. How far her hand's up (0 to 1).
func horn(delta: float) -> float:
	if _toot_t < 0.0:
		return 0.0
	_toot_t += delta
	var t := _toot_t
	if t >= TOOT_S or g.held:
		_toot_t = -1.0
		_horn.visible = false
		return 0.0
	if t > 0.25 and not _tooted:
		_tooted = true
		Sfx.play("toot", randf_range(0.94, 1.08))
		for o: Dino in _about(4.5, g.position).slice(0, 3):   # (ooh!)
			o.hop(2.0)
			o._happy = 1.0
	var out := smoothstep(0.25, 0.40, t) * (1.0 - smoothstep(0.85, 1.02, t))
	out *= 1.0 - 0.06 * absf(sin(t * 60.0))
	_roll.scale.z = maxf(0.001, out)
	_tip.position.z = 0.075 + 0.30 * out
	_tip.scale = Vector3(1, 1, 1) * lerpf(1.0, 0.32, out)
	_horn.scale = Vector3.ONE * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(1.25, TOOT_S, t)) + Vector3.ONE * 0.001
	return smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(1.1, TOOT_S, t))


func _piece(mesh: Mesh, color: String, at: Vector3, line := 2.2, turn := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Look.flat(Color(color), line)
	mi.position = at
	mi.rotation = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _cone(bottom: float, top: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = height
	m.radial_segments = 20
	m.rings = 1
	return m


## A striped cone with a pompom, like the dinos'.
func _make_hat() -> Node3D:
	var n := Node3D.new()
	var r := 0.098
	var h := 0.23
	var bands := 5
	for i in bands:
		var a := float(i) / bands
		var b := float(i + 1) / bands
		n.add_child(_piece(_cone(r * (1.0 - a * 0.93), r * (1.0 - b * 0.93), h / bands), ["#ff8fb8", "#fffaf0"][i % 2], Vector3(0, h * (a + b) * 0.5, 0)))
	var ball := SphereMesh.new()
	ball.radius = 0.034
	ball.height = 0.068
	ball.radial_segments = 14
	ball.rings = 8
	n.add_child(_piece(ball, "#ffe27a", Vector3(0, h + 0.012, 0)))
	n.rotation.x = -0.06
	return n


## A mouthpiece, and a strip of striped paper that rolls out.
func _make_horn() -> Node3D:
	var n := Node3D.new()
	n.add_child(_piece(_cone(0.011, 0.028, 0.085), "#ffe27a", Vector3(0, 0, 0.035), 1.8, Vector3(PI / 2, 0, 0)))
	_roll = Node3D.new()
	_roll.position.z = 0.075
	n.add_child(_roll)
	for i in 6:
		var b := BoxMesh.new()
		b.size = Vector3(0.060, 0.024, 0.30 / 6)
		_roll.add_child(_piece(b, ["#7cc7ff", "#ff8fb8"][i % 2], Vector3(0, 0, 0.30 * (i + 0.5) / 6), 0.0))
	_tip = _piece(_cone(0.040, 0.040, 0.060), "#7cc7ff", Vector3(0, 0, 0.075), 1.8, Vector3(0, 0, PI / 2))
	n.add_child(_tip)
	return n
