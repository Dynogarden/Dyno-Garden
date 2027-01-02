class_name Race
extends Node3D
## A race on raceway island (scripts/raceway.gd): puts your dino and its
## rivals in lanes on this race's course and runs it. Before the start you
## see the island from above with the course drawn on it; in a race of your
## own (level "custom") you flip the turntables and pick the start there.
##
## Racing works like the prototype: speed comes from the skill each piece of
## track uses compared with the others' (every race takes about the same time
## to watch), pace wobbles a little, and everyone has a boost bar (its length
## from Stamina compared with the race's skills). Hold Space or the Boost
## button to boost; empty the bar and your dino is winded until it fills up
## again. Rivals boost in their own styles (Tune.RACE.AI). ⬆ is the timing
## press: jump logs, dash through rings, stroke on the beat, put oomph into
## shoving the ball, grab holds on the wall (Tune.RACE_SKILL).
##
## Racers are `pos` meters along the course; Raceway says where that is.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal done(next: Dictionary)   # {} = back to the garden; else {"tier": n} for another race

var level_id := "beginner"
var event_id := "run"
var tier := 0
var player: DinoData
var auto := false              # testing: your dino boosts by itself

var _len := 80.0               # course length (meters)
var _from := 7.4               # they line up here, just before the start arch
var _secs := 22.0              # about how long it takes to watch
var way: Raceway               # the island, with this race's course on it
var pieces: Array = []         # the pieces of track it runs along
var _legs: Array = []          # the skills raced with, the most used first
var _share := {}               # and how much of the course each takes (0 to 1)
var _racers: Array = []        # see _make_racer
var _norm := {}                # each leg's average speed in this field
var _state := "ready"          # ready, count, racing, done
var _t := 0.0
var _count := 0.0
var _finish_order: Array = []
var _player_done_at := -1.0
var _go_at := 0.0               # when the race began…
var _time := -1.0               # …and how long your dino took (s)
const RAINBOW := [Color("#ff6f78"), Color("#ffcb1f"), Color("#35d583"), Color("#2fc4ea"), Color("#c765f2"), Color.WHITE]   # a perfect ring's streaks
var _spark_mesh: SphereMesh
var _bit_mesh: SphereMesh
var _bit_looks := {}
var _spark_looks := []
var _goals: Array = []          # where a ball is pushed: [Vector2(from, to), its goal, how far to push it]
var _act_queued := false       # ⬆ was pressed (Up / W / the button) this frame
var _act_held := false
var _special_queued := false   # …and the special move (E / ↓ / its button)
var _special_held := false
var _move: Button
var _act: Button
var _beat_ring: BeatRing
var _ripple: MeshInstance3D          # the same ring, round your dino in the water
var _cue: Label                # "Nice jump!", "Oomph!"... in the middle of the screen
var _cue_t := 0.0
var _rng := RandomNumberGenerator.new()
var _cam: Camera3D
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _heading := Vector3.FORWARD # which way the camera faces along the course
var _soar := 0.0               # how much it's the view for flying off the falls…
var _drop := 0.0               # how much it looks down a waterfall…
var _low := 0.0                # …or ducks under the cave's roof (0 to 1)
var _new := 6                  # frames until everything's in its place (covered till then)
var _cover: ColorRect
var _kept := []                 # sounds loaded ready for the finish
var _fly_in := 0.0              # 0: looking at the map; 1: behind your dino
var _map_view: Array = []       # the map camera, worked out for this screen
var _own := {}                  # a race of your own: {"start", "turns"}

# UI
var _ui: CanvasLayer
var _root: Control
var _title: Label
var _standings: HudParts.Standings
var _faces: Portraits
var _says: HudParts.Says     # a rival race: the rival's portrait and what they say
var _strip: HudParts.Track
var _next: HudParts.Next         # what's coming up
var _big: Label
var _boost: Button
var _start_panel: HudParts.Sheet
var _course_info: Label
var _course_bar: HudParts.Course
var _times: HudParts.Times
var _beside := false           # the panel stands beside the map
var _names: Control            # names and buttons over the map
var _pins: Array = []          # [what, where on the island, its kind]
var _result_panel: HudParts.Sheet

const PAST := 2.1              # how far past the line they stop: on the green, the longest tail clear of the podium
const REACH := 1.5             # how far ahead of a dino its ball sits when shoved
const BALL := 0.7              # a ball's size (m from its middle)


func setup(d: DinoData, lv: String, ev: String, t: int, theme: Theme) -> void:
	player = d
	level_id = lv
	event_id = ev
	tier = t
	Music.play("race")
	Screen.place("race")
	_rng.randomize()   # (everyone's good and bad days are new each race)
	_build_light()
	way = Raceway.open(Cups.family(player).filter(func(o): return ev != "family" or not o in Cups.pals(player)))
	add_child(way)
	if lv == "custom":
		_own = Cups.own_course()
		pieces = Raceway.route(_own.start, Cups.own_ways(_own))
	else:
		pieces = Cups.course(lv, ev, t)
	_take_course(true)
	_build_racers()
	_build_props()
	_build_ui(theme)
	_place_all(0.0)
	_snap_camera()
	_warm()
	Look.keep(self)
	WarmUp.seen("race")


## Leaving it: the island is kept for the next race.
func close() -> void:
	way.put_away()
	queue_free()


## This race's course (or, in a race of your own, the one you've just made).
func _take_course(now := false) -> void:
	way.set_course(pieces, now)
	way.dress_route()
	way.show_line(_state == "ready")
	_len = way.length
	_from = float(Raceway.net().start) - 1.6
	_secs = (_len - _from) / float(Cups.level(level_id).pace)
	_legs.clear()
	_share.clear()
	for q in Raceway.skills(pieces):
		_legs.append(q[0])
		_share[q[0]] = q[1] / _len
	_map_view.clear()


# ---- Who's racing ----

func _base_speed(stat: float) -> float:
	return pow(stat + Tune.RACE.SOFT, Tune.RACE.CURVE)


## How well cared for your dino is (-1 to 1): tilts its form roll.
func _care() -> float:
	var avg := (player.fullness + player.rest + player.affection) / 300.0
	return clampf((avg - 0.5) * 2.0, -1.0, 1.0)


func _roll(spread: float, care: float) -> float:
	return 1.0 + spread * clampf(_rng.randf_range(-1.0, 1.0) + care * Tune.RACE.CARE_SHIFT, -1.0, 1.0)


func _build_racers() -> void:
	var field := [{"data": player, "style": "", "player": true}]
	for r in Cups.rivals(level_id, event_id, tier, player, _share):
		r["player"] = false
		field.append(r)
	var lanes := [2, 1, 3, 0, 4] if field.size() > 2 else [1, 3]
	var par := 0.0   # (how good the rivals are at this course: what everyone's Stamina is measured against)
	for f in field.slice(1):
		for leg in _legs:
			par += f.data.stats.get(leg, 0) * _share[leg] / (field.size() - 1)
	for i in field.size():
		var f: Dictionary = field[i]
		var d: DinoData = f.data
		var care := _care() if f.player else 0.0
		var speeds := {}
		for leg in _legs:
			speeds[leg] = _base_speed(d.stats.get(leg, 0))
		var bar := clampf(Tune.RACE.HOLD_SECONDS * pow((float(d.stats.get("stamina", 0)) + Tune.RACE.SOFT) / (par + Tune.RACE.SOFT), Tune.RACE.HOLD_CURVE) * _roll(Tune.RACE.FORM_STAMINA, care),
			Tune.RACE.MIN_HOLD, Tune.RACE.MAX_HOLD)
		var node := Racer.new()
		add_child(node)
		node.setup(d)
		node.manner = Cups.manner(d)
		if d.look != "":
			node.take_turn(tier)
			if Cups.likes(d.look, player):
				node.like_you()
		var r := {
			"data": d, "node": node, "lane": lanes[i], "player": f.player,
			"ai": Tune.RACE.AI.get(f.style, Tune.RACE.AI["all-rounder"]),
			"speeds": speeds, "form": _roll(Tune.RACE.FORM_SPEED, care),
			"bar": bar, "stamina": bar, "boosting": false, "winded": false,
			"pos": _from, "pace": 1.0, "pace_target": 1.0, "pace_next": 0.0,
			"place": -1, "ball": null, "ball_s": 0.0, "ball_target": 0.0, "ball_end": 0.0, "hopped": {}, "doing": "",
			"air": 0.0, "jump_mid": -99.0, "trip": 0.0, "burst": 0.0, "pause": 0.0,
			"ring_press": -99.0, "ring_at": -99.0, "ring_hit": -1.0, "oomph": false, "spent": false,
			"move": Tune.SPECIALS[d.species], "charge": 0.0, "special": 0.0, "special_s": 0.0, "gone": 0.0, "uses": 0, "moves": f.player or level_id != "beginner",
			"time": -1.0, "beat0": -1.0, "last_beat": -1, "streak": 0, "glide": 0.0, "glide_t": 0.0, "grace": -1.0, "turn": 0.0,
		}
		_racers.append(r)
	for leg in _legs:
		var total := 0.0
		for r in _racers:
			total += r.speeds[leg]
		_norm[leg] = total / _racers.size()
		if event_id == "family":   # (your champion and your newest baby, in the same race)
			for r in _racers:
				r.speeds[leg] = _norm[leg] * pow(r.speeds[leg] / _norm[leg], Tune.RACEWAY.FAMILY_SQUEEZE)


## How far a lane is from the middle of the track (five lanes).
func _side(lane: int) -> float:
	return (lane - 2) * float(Raceway.net().wide) / 5.0


## Which skill a spot on the course uses.
func _leg_at(s: float) -> String:
	return way.skill(clampf(s, 0.0, _len - 0.01))


## What racers do there: "run", "swim", "fly", "shove", "climb", "dash".
func _does(s: float) -> String:
	return way.does(clampf(s, 0.0, _len - 0.01))


## What this one does there: as _does, but over the top of the Waterfall Slide
## a dino with any Fly at all takes wing ("soar") instead of swimming down.
func _doing(r: Dictionary) -> String:
	var what := _does(r.pos)
	return "soar" if what == "swim" and _fly(r) > 0.0 and way.leap_at(r.pos, _fly(r)) != Vector2.ZERO else what


func _fly(r: Dictionary) -> float:
	return float(r.data.stats.get("fly", 0))


# ---- Running the race ----

func _process(delta: float) -> void:
	_t += delta
	if _new > 0:
		_new -= 1
		if _new == 0:
			_warmed()
			_cover.create_tween().tween_property(_cover, "modulate:a", 0.0, 0.25)
	_layout()
	var rushing := 0.0
	for r in _racers:
		if r.player:
			rushing = maxf(r.node._rush_k, 0.6 * r.node._move_k)
	_cam.fov = Screen.fov(45.0 + Tune.RACE_SKILL.RUSH.FOV * smoothstep(0.0, 1.0, rushing))
	match _state:
		"count":
			_count -= delta
			var n := ceili(_count)
			var shown := str(n) if n > 0 else "GO!"
			if _big.text != shown:
				_big.text = shown
				Sfx.play("go" if n <= 0 else "beep")
			if _count <= 0.0:
				_state = "racing"
				_go_at = _t
				_boost.visible = true
				for r in _racers:
					r.node.mode = _mode_for(r)
					r.node.strike("")
			if _count <= -0.6:
				_big.text = ""
		"racing":
			var held := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
			if held and not _act_held:
				_act_queued = true
			_act_held = held
			var move := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_DOWN)
			if move and not _special_held:
				_special_queued = true
			_special_held = move
			if _big.text != "" and _t > 0.0:
				_count -= delta
				if _count <= -0.8:
					_big.text = ""
			_step(delta)
			_act_queued = false
			_special_queued = false
		"done":
			_count -= delta
			if _count <= -0.8:
				_big.text = ""
			for r in _racers:   # (whoever's just come in still gets clear of the line)
				if r.pos >= _len - 0.01:
					r.pos = move_toward(r.pos, _len + (0.0 if r.ball else PAST), delta * 2.0)
	_cue_t -= delta
	if _cue and _cue_t <= 0.0:
		_cue.text = ""
	_place_all(delta)
	way.swimmers(_racers)
	_follow_camera(delta)
	_update_ui()
	var us := _me()
	way.crowd.watch(us.node.position + Vector3.UP * 0.6)
	way.crowd.excited = 1.0 if _state == "done" and us.place == 0 or us.place >= 0 and _state == "racing" or _state == "racing" and us.pos > _len - Tune.CROWD.NEAR_END else (0.45 if _state == "count" else float(Tune.CROWD.IDLE))


## Esc: back before the start and after the finish; in the middle of a race
## it asks for a second press, so a slip doesn't throw it away.
var _esc_at := -9.0

func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _state in ["ready", "done"] or _t - _esc_at < 2.5:
		Sfx.play("close")
		done.emit({})
	else:
		_esc_at = _t
		_flash("Esc again to leave", Color.WHITE)
		_cue_t = 2.5
		Sfx.play("tap")


func _wants_boost(r: Dictionary) -> bool:
	if r.winded:
		return false
	if r.player and not auto:
		return Input.is_key_pressed(KEY_SPACE) or _boost.button_pressed or Screen.held(_boost)
	var progress: float = r.pos / _len
	var full: float = r.stamina / r.bar
	if progress >= Tune.RACE.FINAL_DASH:
		return true
	if r.boosting:
		return full > r.ai[2]
	return progress >= r.ai[0] and full >= r.ai[1]


func _step(delta: float) -> void:
	var rc := Tune.RACE
	for r in _racers:
		if r.place >= 0:
			# Over the line: ease to a stop a little past it.
			r.pos = move_toward(r.pos, _len + (0.0 if r.ball else PAST), delta * 2.0)   # (not into the goal after its ball)
			continue
		# Pace wobbles now and then.
		if _t >= r.pace_next:
			r.pace_target = 1.0 + _rng.randf_range(-rc.PACE_VARIANCE, rc.PACE_VARIANCE)
			r.pace_next = _t + _rng.randf_range(rc.PACE_CHANGE[0], rc.PACE_CHANGE[1])
		r.pace = lerpf(r.pace, r.pace_target, minf(1.0, delta * 3.0))
		_special(r, delta)
		# The boost bar.
		r.boosting = _wants_boost(r)
		if r.boosting:
			r.stamina -= delta * rc.DRAIN_SPEED * (0.0 if r.special > 0.0 else 1.0)   # (a special move is free)
			if r.stamina <= 0.0:
				r.stamina = 0.0
				r.winded = true
				r.boosting = false
				if r.player:
					Sfx.play("no")
		else:
			r.stamina = minf(r.bar, r.stamina + delta * rc.DRAIN_SPEED * rc.REFILL_VS_DRAIN)
			if r.winded and r.stamina >= r.bar:
				r.winded = false
		var leg := _leg_at(r.pos)
		var v: float = (_len - _from) / _secs * r.speeds[leg] / _norm[leg] * r.form * r.pace
		var doing := _doing(r)
		if doing != r.doing:
			_changed(r, doing)
		if doing == "shove" and r.ball:   # running up to it (Power's in this and in the shove)
			v *= Tune.RACE_SKILL.RUN_UP
		elif doing == "climb":
			v *= Tune.RACE_SKILL.CLIMB_SPEED
		var plain := v   # (before boosts)
		if r.boosting:
			v *= 1.0 + rc.HOLD_BOOST
		if r.winded:
			v *= rc.WINDED_SPEED
		if r.special > 0.0:
			v += plain * _special_speed(r, leg)   # (on top of a boost, not times it)
		r.trip = maxf(0.0, r.trip - delta)
		r.burst = maxf(0.0, r.burst - delta)
		r.air = maxf(0.0, r.air - delta)
		if r.trip > 0.0:
			v *= Tune.RACE_SKILL.TRIP_SPEED
		if r.burst > 0.0:
			v *= 1.0 + Tune.RACE_SKILL.BURST_SPEED
		r.glide_t = maxf(0.0, r.glide_t - delta)
		if r.glide_t > 0.0:
			v *= 1.0 + r.glide
		if doing == "soar":   # (the better it flies, the faster it sails)
			v *= 1.0 + Raceway.leap_of("SPEED", _fly(r))
		if r.pause > 0.0:
			r.pause -= delta
			v = 0.0
		var was: float = r.pos
		r.pos += v * delta
		r.gone += v * delta
		r.node.speed = clampf(v / ((_len - _from) / _secs), 0.6, 2.0)
		r.node.boosting = r.boosting or r.burst > 0.0
		r.node.winded = r.winded
		r.node.mode = _mode_for(r)
		match doing:
			"run": _hurdles(r, was, v)
			"fly": _ring_dash(r, was, v)
			"soar": r.glide_t = Tune.RACE_SKILL.BEAT_S if r.streak > 0 else 0.0   # (its streak carries on in the air)
			"swim", "climb": _strokes(r)
			"shove": _shove(r, v)
		if r.pos >= _len:
			var over: float = r.pos - _len
			r.pos = _len
			r.place = _finish_order.size()
			r.time = snappedf(_t - _go_at - (over / v if v > 0.1 else 0.0), 0.1)   # (to the moment it crossed, not the end of the frame)
			_finish_order.append(r)
			r.node.boosting = false
			r.node.winded = false
			r.node.end_rush()
			r.node.mode = "cheer" if r.place == 0 else "stand"
			r.node.strike("won" if r.place == 0 else ("placed" if r.place < 3 and _racers.size() > 2 else "lost"))
			if r.has("cue") and is_instance_valid(r.cue):
				r.cue.visible = false
			if r.ball:   # into the net!
				r.ball_target = _len + REACH + 1.2
				_cheer_goal(r, way.spot(_len) + way.ahead(_len) * (REACH + 1.0))
			if r.place == 0:
				r.node.show_heart(true)
			if r.player:
				_player_done_at = _t
				_time = r.time
				Sfx.play("cheer" if r.place == 0 else "pop")
				_big.text = ["1st!", "2nd!", "3rd!", "4th", "5th"][r.place]
				_count = 0.0
	# Everyone in, or a little while after you: done.
	var all_in := _finish_order.size() == _racers.size()
	if all_in or (_player_done_at >= 0.0 and _t - _player_done_at > (Tune.RACEWAY.FAMILY_LINGER if event_id == "family" else Tune.RACE.LINGER)):
		var rest := _racers.filter(func(x): return x.place < 0)
		rest.sort_custom(func(a, b): return a.pos > b.pos)
		for r in rest:
			r.place = _finish_order.size()
			_finish_order.append(r)
			r.node.mode = "stand"
		_finish()


# ---- Special moves (Tune.SPECIAL, SPECIALS) ----

## Fills its meter, lets it go when it's asked for (rivals pick their moment)
## and runs it down.
func _special(r: Dictionary, delta: float) -> void:
	if r.special > 0.0:
		r.special = maxf(0.0, r.special - delta)
		return
	if not r.moves:
		return
	var full: bool = r.charge >= 1.0
	r.charge = minf(1.0, r.charge + r.gone / (_len - _from) / Tune.SPECIAL.FILL)
	if r.player and not full and r.charge >= 1.0:
		Sfx.play("ring", 1.5)
		if r.uses == 0:
			_flash("%s is ready!%s" % [r.move.name, Screen.key_hint("E")], Ui.hot(Color(r.move.color)))
	r.gone = 0.0
	var want: bool = _special_queued if r.player and not auto else r.charge >= 1.0 and _good_moment(r)
	if not want:
		return
	if r.charge < 1.0:
		if r.player:
			Sfx.play("no")
			_flash("Not ready yet…", Color("#c9c9c9"))
		return
	var sp := Tune.SPECIAL
	r.charge = 0.0
	r.uses += 1
	r.special_s = clampf(_secs * sp.LASTS, sp.SECONDS[0], sp.SECONDS[1])
	r.special = r.special_s
	r.trip = 0.0
	r.pause = 0.0
	if r.move.skill == "":   # Roly-Poly: a full boost bar
		r.stamina = r.bar
		r.winded = false
	r.node.special(r.move.name, r.special_s, Color(r.move.color))
	if r.player:
		Sfx.play("whoosh", 0.8)
		Sfx.play("level", 1.3)
		_flash(r.move.name + "!", Ui.hot(Color(r.move.color)))
	elif _racers.size() == 2:
		_flash("%s: %s!" % [r.data.name, r.move.name], Color.WHITE)


## When a rival lets its move go: where it's at its best (with enough of that
## left), or once nothing like that is coming any more.
func _good_moment(r: Dictionary) -> bool:
	var skill: String = r.move.skill
	if skill == "":
		return r.stamina < r.bar * 0.35 or r.pos > _len * 0.75
	if _leg_at(r.pos) == skill:
		return way.span(r.pos).y - r.pos > 6.0 or r.pos > _len * 0.85
	for i in range(way.piece_at(r.pos) + 1, pieces.size()):
		if Raceway.net().edges[pieces[i]].skill == skill:
			return false
	return true


func _special_speed(r: Dictionary, leg: String) -> float:
	if r.move.has("speed"):
		return r.move.speed
	return Tune.SPECIAL.HOME if leg == r.move.skill else Tune.SPECIAL.AWAY


## Good timing fills the meter a little.
func _well_timed(r: Dictionary, k := 1.0) -> void:
	if r.moves and r.special <= 0.0:
		r.charge = minf(1.0, r.charge + Tune.SPECIAL.TIMING * k)


## A log goes to splinters.
func _smash(at: float, r: Dictionary) -> void:
	var p := way.spot(at, _side(r.lane))
	for i in 9:
		var a := TAU * i / 9.0
		_bit(p + Vector3.UP * 0.3, Vector3(cos(a) * 1.8, 1.6 + 0.6 * (i % 3), sin(a) * 1.8), [Color("#a8683a"), Color("#e6b27a"), Color("#7a4524")][i % 3], 0.14)
	if r.player:
		Sfx.play("bonk", 1.2)


# ---- Timing presses (Tune.RACE_SKILL) ----

## ⬆ pressed for this racer? (Your dino: the key or button. In --auto
## tests your dino times everything like a good rival.)
func _pressed(r: Dictionary) -> bool:
	return r.player and not auto and _act_queued


func _flash(text: String, color := Color("#ffd166")) -> void:
	if not _cue:
		return
	_cue.text = text
	_cue.add_theme_color_override("font_color", color)
	_cue_t = 0.9


## Run: ⬆ to jump each log. Clearing it near the middle of the jump is a nice
## jump (a little burst); still on the ground when you reach it, you trip.
func _hurdles(r: Dictionary, was: float, v: float) -> void:
	var sk := Tune.RACE_SKILL
	var next := -1.0
	for lg in way.logs:
		if lg > was:
			next = lg
			break
	var jump := false
	if _pressed(r):
		jump = r.air <= 0.0
	elif not r.player or auto:
		# Rivals jump when the log is half a jump ahead (now and then they don't).
		if next > 0.0 and r.air <= 0.0 and not r.hopped.has(next) and next - r.pos <= v * sk.JUMP_S * 0.5:
			r.hopped[next] = true
			jump = (r.player and auto) or randf() > sk.RIVAL_TRIP
	if next > 0.0 and r.special > 0.0:   # (nothing trips it now)
		jump = jump and r.move.name != "Stampede"
		if r.pos >= next:
			if r.move.name in ["Stampede", "Horn Charge"]:
				_smash(next, r)
			return
	if jump:
		r.air = sk.JUMP_S
		r.jump_mid = r.pos + v * sk.JUMP_S * 0.5
		r.node.hop()
		if r.player:
			Sfx.play("jump")
	if next > 0.0 and r.pos >= next:   # crossing a log
		if r.air > 0.0:
			if absf(r.jump_mid - next) <= sk.PERFECT_M:
				_well_timed(r)
				r.burst = maxf(r.burst, sk.NICE_BURST_S)
				if r.player:
					_flash("Nice jump! ✨")
		else:
			r.trip = sk.TRIP_S
			r.node.trip = 1.0
			if r.player:
				Sfx.play("bonk")
				_flash("Tripped!", Color("#f2a7a7"))


## Somebody flies through a hoop: it swells for a moment, and sparks fly
## off round them.
func _burst_ring(z: float, r: Dictionary, perfect: bool) -> void:
	var hoop := way.hoop_at(z)
	if hoop and hoop.visible and not (hoop.has_meta("yours") and not r.player):
		if r.player:
			hoop.set_meta("yours", true)
		var tw := hoop.create_tween()
		hoop.set_meta("tween", tw)
		tw.tween_property(hoop, "scale", Vector3.ONE * (1.12 if perfect else 1.07), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if r.player:   # (yours is gone after that, so it can't hang in front of the camera)
			tw.tween_property(hoop, "scale", Vector3.ONE * 0.01, 0.22).set_ease(Tween.EASE_IN)
			tw.tween_callback(hoop.hide)
		else:
			tw.tween_property(hoop, "scale", Vector3.ONE, 0.35)
	var at: Vector3 = way.spot(z, _side(r.lane)) + Vector3.UP * 0.75
	var go_on := way.ahead(z)
	var right := Vector3(-go_on.z, 0, go_on.x)
	if not _spark_mesh:   # (one little ball and four colors, shared by every spark)
		_spark_mesh = SphereMesh.new()
		_spark_mesh.radius = 0.12
		_spark_mesh.height = 0.24
		_spark_mesh.radial_segments = 8
		_spark_mesh.rings = 4
		_spark_looks = [Ui.LEMON, Color.WHITE, Ui.PINK, Ui.BLUE].map(func(c): return Look.flat(Ui.hot(c) if c != Color.WHITE else c, 2.0))
	var n := 14 if perfect else 8
	for i in n:
		var a := TAU * i / n
		var out := right * cos(a) + Vector3.UP * sin(a)
		var s := MeshInstance3D.new()
		s.mesh = _spark_mesh
		s.material_override = _spark_looks[i % (4 if perfect else 2)]
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		s.position = at + out * 0.9
		var go := s.create_tween().set_parallel()
		go.tween_property(s, "position", s.position + out * randf_range(0.9, 1.7) + go_on * 1.6, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		go.tween_property(s, "scale", Vector3.ONE * 0.01, 0.55).set_ease(Tween.EASE_IN)
		go.chain().tween_callback(s.queue_free)


## Fly: every ring gives a burst of speed; ⬆ right as you pass through
## (a little before or after) makes it a perfect ring, twice as long.
func _ring_dash(r: Dictionary, was: float, _v: float) -> void:
	var sk := Tune.RACE_SKILL
	if _pressed(r):
		r.ring_press = _t
		# Just after a ring: upgrade it.
		if _t - r.ring_at <= sk.RING_WINDOW_S and r.ring_hit < 0.0:
			r.ring_hit = 1.0
			r.burst = maxf(r.burst, sk.RING_BURST_S * sk.RING_PERFECT)
			_well_timed(r)
			r.node.rush(sk.RUSH.PERFECT_S, 1.0, RAINBOW)
			Sfx.play("whoosh", 1.25)
			_flash("Perfect ring! ✨")
	for z in way.rings:
		if was < z and r.pos >= z:
			r.ring_at = _t
			r.ring_hit = -1.0
			var perfect: bool = (_t - r.ring_press <= sk.RING_WINDOW_S) if (r.player and not auto) else randf() < sk.RIVAL_PERFECT
			perfect = perfect or r.special > 0.0 and r.move.skill == "fly"
			if perfect:
				r.ring_hit = 1.0
				_well_timed(r)
			r.burst = maxf(r.burst, sk.RING_BURST_S * (sk.RING_PERFECT if perfect else 1.0))
			if perfect:
				r.node.rush(sk.RUSH.PERFECT_S, 2.0, RAINBOW)
			else:
				r.node.rush(sk.RUSH.SECONDS, 1.0)
			_burst_ring(z, r, perfect)
			if r.player:
				Sfx.play("ring", 1.2 if perfect else 1.0)
				Sfx.play("whoosh", 1.25 if perfect else 1.0)
				if not perfect:
					_flash("Whoosh!", Color.WHITE)
				if perfect:
					_flash("Perfect ring! ✨")


## Which stroke of the beat it is now, and how far through to the next (4.25:
## a quarter past the fourth). Yours go by the music itself, one stroke to
## each boom of its drum, however long you swim; the rivals keep their own time.
func _stroke_now(r: Dictionary) -> float:
	if r.player and Music.current == "race":
		return Music.steady * 0.5
	return (_t - r.beat0) / Tune.RACE_SKILL.BEAT_S


## Swim: ⬆ on the beat (a ring closes in on it: _show_beat). A stroke on the beat
## glides; strokes in a row build a streak that glides farther. Missing a
## beat, or stroking off it, starts the streak over.
func _strokes(r: Dictionary) -> void:
	var sk := Tune.RACE_SKILL
	if r.beat0 < 0.0:   # just reached the water: the first beat is a stroke away
		r.beat0 = _t + sk.BEAT_S * randf_range(0.5, 1.5)
		r.last_beat = floori(_stroke_now(r)) - 1 if r.player else -1
		r.streak = 0
	var beat := _stroke_now(r)
	var idx := roundi(beat)
	var off: float = (beat - idx) * sk.BEAT_S
	var hit := false
	var lost := false
	if r.player and not auto:
		if _pressed(r):
			if absf(off) <= sk.BEAT_WINDOW_S and idx > r.last_beat:
				hit = true
			else:
				lost = true
				_flash("Off the beat…", Color("#c9c9c9"))
		elif r.streak > 0 and _t > r.grace and (beat - r.last_beat) * sk.BEAT_S > sk.BEAT_S + sk.BEAT_WINDOW_S:
			lost = true   # let a beat go by
	elif idx > r.last_beat and off >= 0.0:
		# Rivals (and --auto) on each beat: on it, or not.
		if (r.player and auto) or randf() < sk.RIVAL_BEAT:
			hit = true
		else:
			r.last_beat = idx
			r.streak = 0
	if r.special > 0.0 and r.move.skill == "swim" and idx > r.last_beat and off >= 0.0:
		hit = true   # (diving, every stroke's on the beat)
		lost = false
	if lost:
		r.streak = 0
	if hit:
		if r.streak >= 1:
			_well_timed(r, 0.4)
		r.last_beat = idx
		r.streak = mini(r.streak + 1, 99)
		r.glide = sk.GLIDE + sk.GLIDE_STEP * (mini(r.streak, sk.GLIDE_MAX_STREAK) - 1)
		r.glide_t = sk.BEAT_S
		r.node.lunge = 0.6
		if r.player:
			Sfx.play("stroke", 1.0 + 0.04 * mini(r.streak, sk.GLIDE_MAX_STREAK))
			if r.streak in [2, 3, 4] or r.streak % 5 == 0:   # (not every stroke: it'd cover the view)
				_flash(("Good grip ×%d 💪" if r.doing == "climb" else "Stroke streak ×%d 🌊") % r.streak, Color("#9fd8ff"))
	if r.player and _act:   # the button brightens on the beat
		var k := 1.0 - smoothstep(0.0, 0.18, absf(off))
		Ui.set_meter(_act, 1.0, Ui.hot(Ui.BLUE).lerp(Color("#c9f4ff"), k))
		if hit:
			_beat_ring.hit = 1.0
		_show_beat(r, beat)


## Seeing the beat coming: a ring closes in on the button and another round
## your dino in the water, and they meet it right on the beat.
func _show_beat(r: Dictionary, beat: float) -> void:
	var left := ceilf(beat) - beat   # (1: just gone, 0: now)
	_beat_ring.left = left
	_beat_ring.lit = 0.2
	_ripple.visible = r.doing == "swim"
	_ripple.position = r.node.position + Vector3.UP * 0.3
	_ripple.scale = Vector3.ONE * lerpf(1.0, 2.3, left)
	var c := Ui.hot(Ui.LEMON) if _beat_ring.hit > 0.0 else Color.WHITE
	c.a = (1.0 - left) * 0.9
	(_ripple.material_override as StandardMaterial3D).albedo_color = c


## The ring round the ⬆ button.
class BeatRing extends Control:
	var left := 1.0     # how far it still has to close
	var hit := 0.0      # a stroke right on the beat: it flashes and bursts outward
	var lit := 0.0      # shown till this runs out (_show_beat keeps it going)

	func _process(delta: float) -> void:
		lit = maxf(0.0, lit - delta)
		hit = maxf(0.0, hit - delta * 3.0)
		visible = lit > 0.0
		if visible:
			queue_redraw()

	func _line(grow: float, c: Color, w: int) -> void:
		var s := StyleBoxFlat.new()
		var box := Rect2(Vector2.ZERO, size).grow(grow)
		s.draw_center = false
		s.border_color = c
		s.set_border_width_all(w)
		s.skew = Vector2(Ui.LEAN, 0)
		s.corner_detail = 12
		s.corner_radius_top_left = int(box.size.y * 0.5)
		s.corner_radius_bottom_right = int(box.size.y * 0.5)
		s.corner_radius_top_right = int(box.size.y * 0.3)
		s.corner_radius_bottom_left = int(box.size.y * 0.3)
		draw_style_box(s, box)

	func _draw() -> void:
		var a := 1.0 - left
		_line(left * 30.0 + 7.0, Color(Ui.INK, a), 11)
		_line(left * 30.0 + 4.0, Color(1, 1, 1, a), 5)
		if hit > 0.0:
			_line((1.0 - hit) * 26.0 + 5.0, Color(Ui.hot(Ui.LEMON), hit), 7)


## On to something else: into the water, out of it, up the wall…
func _changed(r: Dictionary, doing: String) -> void:
	var was: String = r.doing
	r.doing = doing
	var kept: int = r.streak if doing == "soar" or was == "soar" else 0
	r.beat0 = -1.0   # (the first stroke or hold finds its own beat)
	r.streak = 0
	if doing == "soar":
		r.streak = kept
		if r.player:
			Sfx.play("whoosh")
	elif was == "soar" and doing == "swim":   # (down again, its streak still going)
		r.beat0 = _t + Tune.RACE_SKILL.BEAT_S * randf_range(0.5, 1.5)
		r.last_beat = floori(_stroke_now(r)) if r.player else -1
		r.streak = kept
		r.grace = _t + Tune.RACE_SKILL.BEAT_S * 1.5   # (time to find the beat again)
		_splash(r.node.position)   # (twice the splash: it's come a long way)
	r.spent = false
	r.oomph = false
	if doing == "shove":
		_next_ball(r)
	if (doing == "swim") != (was == "swim") and was != "":
		_splash(r.node.position)
		if r.player:
			Sfx.play("splash")


func _splash(at: Vector3) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		_bit(at + Vector3.UP * 0.2, Vector3(cos(a) * 1.1, 1.0 + 0.4 * (i % 2), sin(a) * 1.1), Color("#e4f8ff"), 0.16)


## A little ball that flies off and is gone.
func _bit(at: Vector3, fly: Vector3, c: Color, size: float) -> void:
	if not _bit_mesh:   # (one little ball, and one look per color, shared by them all)
		_bit_mesh = SphereMesh.new()
		_bit_mesh.radius = 1.0
		_bit_mesh.height = 2.0
		_bit_mesh.radial_segments = 8
		_bit_mesh.rings = 4
	if not _bit_looks.has(c):
		_bit_looks[c] = Look.flat(c, 0.0)
	var s := MeshInstance3D.new()
	s.mesh = _bit_mesh
	s.material_override = _bit_looks[c]
	s.position = at
	s.scale = Vector3.ONE * size
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)
	var tw := s.create_tween()
	tw.tween_method(func(t: float): s.position = at + fly * t + Vector3.DOWN * 1.8 * t * t, 0.0, 1.0, 0.5)
	tw.parallel().tween_property(s, "scale", Vector3.ONE * size * 0.2, 0.5).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)


## The ball for the stretch it's on (or coming to).
func _next_ball(r: Dictionary) -> void:
	for i in _goals.size():
		if r.balls[i] and r.pos < _goals[i][0].y - 0.5:
			r.ball = r.balls[i]
			r.ball_end = _goals[i][2]
			r.ball_s = r.starts[i]
			r.ball_target = r.ball_s
			return


## A ball's in the goal: it's gone in a burst of confetti.
func _score(r: Dictionary) -> void:
	var b: Node3D = r.ball
	r.balls[r.balls.find(b)] = null
	r.ball = null
	_cheer_goal(r, b.position)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3.ONE * 1.25, 0.08)
	tw.tween_property(b, "scale", Vector3.ONE * 0.01, 0.16)
	tw.tween_callback(b.queue_free)


func _cheer_goal(r: Dictionary, at: Vector3) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		_bit(at + Vector3.UP * 0.7, Vector3(cos(a) * 1.7, 2.2 + 0.7 * (i % 3), sin(a) * 1.7), RAINBOW[i % RAINBOW.size()], 0.13)
	if r.player:
		Sfx.play("cheer")
		_flash("Goal! ⚽")


## A ball to shove: run up to it, shove it (Power sets how far), run after it.
## ⬆ just before reaching it puts some oomph in; pressed too soon, no oomph
## this time.
func _shove(r: Dictionary, v: float) -> void:
	var sk := Tune.RACE_SKILL
	var contact: float = r.ball_s - REACH
	var to_go: float = (r.ball_target - REACH - r.pos) / maxf(v, 0.5)
	if _pressed(r) and not r.spent and not r.oomph:
		if r.ball_target - r.ball_s < 0.6 and to_go <= sk.OOMPH_S:
			r.oomph = true
		else:
			r.spent = true
			_flash("Too soon!", Color("#c9c9c9"))
	if not r.ball:
		if r.has("cue") and is_instance_valid(r.cue):
			r.cue.visible = false
		return
	if r.player and r.has("cue") and is_instance_valid(r.cue):
		r.cue.global_position = r.ball.global_position + Vector3.UP * 1.3
		r.cue.visible = not r.spent and not r.oomph and r.ball_target - r.ball_s < 0.6 and to_go <= sk.OOMPH_S and r.pause <= 0.0
	if not r.ball:
		return
	if r.ball_target >= r.ball_end + REACH and r.ball_s >= r.ball_end + REACH - 0.2:
		if r.ball_end < _len - 0.5:
			_score(r)
		return   # (the last one goes in as its dino crosses the line)
	if r.pos < contact:
		return
	r.pos = contact
	if r.pause > 0.0 or r.ball_target - r.ball_s > 0.15 or r.ball_target >= r.ball_end + REACH:
		return
	var oomph: bool = r.oomph if (r.player and not auto) else randf() < sk.RIVAL_PERFECT
	var kick: float = sk.KICK * r.speeds.power / _norm.power * r.form
	kick *= sk.BOOST_KICK if r.boosting else 1.0
	kick *= sk.WINDED_KICK if r.winded else 1.0
	kick *= sk.OOMPH if oomph else 1.0
	if r.special > 0.0 and r.move.skill == "power":
		kick *= Tune.SPECIAL.KICK
	elif oomph:
		_well_timed(r)
	r.ball_target = minf(r.ball_target + kick, r.ball_end + REACH)
	r.pause = sk.SHOVE_PAUSE
	r.oomph = false
	r.spent = false
	r.node.lunge = 1.5 if oomph else 1.0
	if r.player:
		Sfx.play("oomph" if oomph else "kick", randf_range(0.9, 1.15))
		if oomph:
			_flash("Oomph! 💪")


func _mode_for(r: Dictionary) -> String:
	if r.place >= 0:
		return "cheer" if r.place == 0 else "stand"
	return {"swim": "swim", "fly": "fly", "shove": "push" if r.ball else "run", "climb": "climb" if way.climbing(r.pos) > 0.5 else "run",   # (running again once it's over the top)
			 "soar": "fly"}.get(_doing(r), "run")


func _place_all(delta: float) -> void:
	for r in _racers:
		var n: Racer = r.node
		var soars: bool = r.doing == "soar"
		n.soaring = soars
		n.position = way.leap(r.pos, _fly(r), _side(r.lane)) if soars else way.spot(r.pos, _side(r.lane))
		var a := way.ahead(clampf(way.under(r.pos, _fly(r)) if soars else r.pos, 0.0, _len))
		n.rotation.y = atan2(a.x, a.z)
		if r.place >= 0 and r.pos >= _len + (0.0 if r.ball else PAST - 0.1):   # (past the line: round to face you)
			r.turn = move_toward(r.turn, 1.0, delta * 1.4)
			var you := _cam.global_position - n.position
			n.rotation.y = lerp_angle(n.rotation.y, atan2(you.x, you.z), smoothstep(0.0, 1.0, r.turn))
		var tip := 0.0   # (nose up or down the slope it's on)
		var steep := way.climbing(r.pos)
		if r.pos < _len and steep < 0.0:
			tip = -clampf(way.leap_slope(r.pos, _fly(r)), -0.7, 0.6) * 0.7 if soars else -clampf(way.slope(r.pos), -1.1, 0.9) * 0.85
		if steep >= 0.0:   # (all of it leans with the wall, so its special moves stay in front of it too)
			n.rotation.x = lerp_angle(n.rotation.x, -steep * 0.87, minf(1.0, delta * 25.0))
		else:
			n.rotation.x = lerp_angle(n.rotation.x, tip, minf(1.0, delta * 8.0))
		if r.ball:
			var was: float = r.ball_s
			r.ball_s += (r.ball_target - r.ball_s) * minf(1.0, delta * 4.0)
			var b: Node3D = r.ball
			b.position = way.spot(r.ball_s, _side(r.lane)) + Vector3.UP * BALL
			var f := way.ahead(r.ball_s)
			b.global_rotate(Vector3.UP.cross(f).normalized(), (r.ball_s - was) / BALL)


# ---- The end ----

func _exit_tree() -> void:
	Game.hold_saves = false


## How far behind you the next one in was (a rival race has just the two of you), in words.
func _gap_words() -> String:
	var them: Array = _racers.filter(func(r): return not r.player)
	them.sort_custom(func(a, b): return a.place < b.place)
	if them.is_empty():
		return ""
	if them[0].time > 0.0:
		return Cups.gap_words(them[0].time - _time)
	return Cups.gap_words(floorf(_t - _player_done_at), true)


func _finish() -> void:
	Game.hold_saves = false
	_state = "done"
	Music.sting(["win", "well_done", "well_done", "next_time", "next_time"][mini(_me().place, 4)])
	if OS.get_cmdline_user_args().size() > 0:   # (test runs: how long it took)
		print("race over: %.1f s, places %s" % [_t, ", ".join(_finish_order.map(func(x): return "%s@%.0f" % [x.data.name, x.pos]))])
	_boost.visible = false
	_act.visible = false
	_move.visible = false
	var me: Dictionary = _racers.filter(func(x): return x.player)[0]
	var place: int = me.place
	var lines := []   # (HudParts.Sheet's fill)
	var tags := []
	lines.append(["%s won!", "%s came 2nd.", "%s came 3rd.", "%s came 4th.", "%s came 5th."][place] % player.name)
	if event_id == "family":
		lines.append_array(_family_results())
	elif _time > 0.0:
		var k := Cups.time_key(level_id, event_id, tier, pieces)
		var c := Cups.clock(player, k, _time)
		tags.append(["time", HudParts.secs(_time), Color.WHITE])
		var said := ""
		if c.record and not c.old.is_empty():
			said = "New record! 🏆 (It was %s, by %s.)" % [HudParts.secs(float(c.old.time)), c.old.get("who", "someone")]
		elif c.record:
			said = "The first time on the board! 🏆"
		elif c.mine and c.was > 0.0:
			said = "%s's best yet! (It was %s.)" % [player.name, HudParts.secs(c.was)]
		else:
			said = "%s's best %s, overall best %s" % [player.name, HudParts.secs(float(player.times[k])), HudParts.secs(float(Game.records[k].time))]
		lines.append({"small": said})
	# Coins.
	var coins := Cups.coins(level_id, tier, place, _len)
	if event_id == "family":
		coins = Cups.coins(level_id, tier, 0, _len * Tune.RACEWAY.FAMILY_COINS)   # (whoever wins: they're all yours)
	if coins > 0 and player is DinoData:
		coins = roundi(coins * player.coins_mult())   # (its fortune card)
	if coins > 0:
		Game.add_coins(coins)
		Sfx.play("coin")
		tags.append(["coins", "+%d" % coins, Ui.hot(Ui.LEMON)])
	# Exp: the race's stats, plus Stamina.
	var gets := _exp(place == 0)
	for stat in gets:
		Game.train(player, stat, gets[stat])
		tags.append(HudParts.exp_tag(stat, gets[stat]))
	for what in ["race", "won"] if place == 0 else ["race"]:
		var grew := Game.live(player, what)
		if grew != "":
			lines.append({"news": grew})
	lines.append({"tags": tags})
	var granted := Wishes.did(player, "race")
	if granted != "":
		lines.append({"news": granted})
	# Winning: the next race opens; the last race of a cup wins its prize.
	var next := {}
	if place == 0:
		player.change("affection", 3)
	if place == 0 and level_id != "custom":
		var had := Cups.all_open(player)
		var first := Cups.record_win(player, level_id, event_id, tier)
		if tier < 4:
			next = {"tier": tier + 1}
			if first:
				lines.append({"news": "Race %d is open!" % (tier + 2)})
		var lvd := Cups.level(level_id)
		if lvd.has("rival"):
			var pat: String = Tune.CUPS.CAST[Cups.rival_id(level_id, event_id)].opens.get(tier, "")
			if pat != "" and not Game.unlocks.has(pat):
				Game.unlocks.append(pat)
				var called: String = Tune.ACCESSORIES[pat].label.to_lower()
				lines.append({"news": "The %s %s in the shop now! (🛒 Accessories)" % [called, "are" if called.ends_with("shades") else "is"]})
		if tier == 4 and first and lvd.has("rival"):
			lines.append({"news": "🏆 You beat %s in all five rival races!" % Cups.rival_name(level_id, event_id)})
		elif tier == 4 and first:
			lines.append({"news": "🏆 %s %s cup won!" % [Cups.level(level_id).label, Tune.CUPS.EVENTS[event_id].label]})
		var tool := Cups.next_tool(level_id) if tier == 4 and first else ""
		if tool != "":
			Game.unlocks.append(tool)
			lines.append({"news": Tune.TOOLS[tool].news, "pic": Ui.thing_pic(tool)})
		if tier == 4 and first and not lvd.has("rival"):
			for r in _racers:
				if r.place == 0:
					Snaps.take(self, "cup", [r.node], Tune.BOOK.MOMENTS.cup.say % [player.name, "%s %s" % [lvd.label, Tune.CUPS.EVENTS[event_id].label]], 0.8, 2.4)
		if tier == 4 and first:
			lines.append({"news": _give_prize(Cups.prize(level_id, event_id))})
		var coat := Cups.give_jacket(Cups.key(level_id, event_id)) if tier == 4 else ""
		if coat != "":
			lines.append({"news": coat})
		if tier == 4 and first:
			for k in Cups.all_open(player):
				if not k in had:
					var l := Cups.level(k.get_slice("_", 0))
					lines.append({"news": Cups.rival_opens(Cups.rival_id(l.id, k.get_slice("_", 1))) if l.has("rival") else "⭐ The %s %s cup is open!" % [l.label, Tune.CUPS.EVENTS[k.get_slice("_", 1)].label]})
	if _says:   # the rival has something to say about it
		_says.reparent(_result_panel.col, false)
		_result_panel.col.move_child(_says, 0)
		_says.say(Cups.rival_says(Cups.rival_id(level_id, event_id), ("again" if _says.who.fond else "won") if place == 0 else "lost", tier if place == 0 else _rng.randi_range(0, 9), _gap_words() if place == 0 else ""))
		_says.run(true)
		_says.who.mode = "stand" if place == 0 else "cheer"
		if place == 0 and _says.who.data.look != "" and not _says.who.fond and Cups.likes(_says.who.data.look, player):
			_unmask()
	Game.save_game()
	_result_panel.head(["1st place!", "2nd place!", "3rd place!", "4th place", "5th place"][mini(place, 4)],
		Ui.hot([Ui.LEMON, Ui.BLUE, Ui.PEACH, Ui.PURPLE, Ui.PURPLE][mini(place, 4)]), _faces.of(player))
	_result_panel.fill(lines)
	for c in _result_panel.buttons.get_children():
		c.queue_free()
	if not next.is_empty():
		_result_panel.buttons.add_child(_button("Race %d" % (next.tier + 1), func(): done.emit(next)))
	_result_panel.buttons.add_child(_button("Again", func(): done.emit({"tier": tier})))
	Ui.confirm(_result_panel.buttons.get_child(-1 if next.is_empty() else -2))   # (on to the next race, or again)
	_result_panel.buttons.add_child(_button("Back", func(): done.emit({})))
	_result_panel.visible = true


## Beaten in all five of their races, a rival shows you their other side
## (Tune.LOOKS "REVEAL"). Riff finally shows his face: a breath, a drum
## roll, and his shades slide slowly up. (Until then nobody has seen it: they
## stay down however often you beat him.) Nettle takes off her patch and
## Sundew wakes up the same way; Teasel just smiles; Burr drops off to sleep.
func _unmask() -> void:
	var how: String = Tune.LOOKS[_says.who.data.look].REVEAL
	var tw := create_tween()
	tw.tween_interval(1.5)
	if how == "nap":
		tw.tween_callback(func(): _says.who.mode = "nap")
		return
	if how == "drum":
		tw.tween_callback(func(): Sfx.play("suspense"))
		tw.tween_interval(1.15)
	tw.tween_callback(func():
		_says.who.fond = true
		Sfx.play("reveal"))
	tw.tween_interval(0.35)
	tw.tween_callback(_says.shine)
	for r in _racers:
		if not r.player and r.data.look != "":
			tw.tween_callback(func(): r.node.fond = true)


## What a racer learns from this course: stat -> exp sections (the race's most used first).
func _exp(won: bool) -> Dictionary:
	var rc := Tune.RACE
	var out := {}
	for leg in _legs:
		out[leg] = 0
	for id in pieces:
		out[Raceway.net().edges[id].skill] += int(rc.PIECE_EXP)
	if won:
		out[_main_skill()] += int(rc.WIN_STAT_EXP)
	out["stamina"] = maxi(int(rc.STAMINA_LEAST), ceili(pieces.size() * float(rc.STAMINA_EXP)))
	return out


## The skill this race is mostly about: its cup's, or the one used most.
func _main_skill() -> String:
	var own: String = Tune.CUPS.EVENTS[event_id].get("stat", "")
	return own if own in _legs else _legs[0]


## Your dinos raced each other: everyone's time, and what each gets from it.
func _family_results() -> Array:
	var out := []
	var guests := []
	var rows := []
	for i in _finish_order.size():
		var r: Dictionary = _finish_order[i]
		rows.append("%d. %s %s" % [i + 1, r.data.name, HudParts.secs(r.time) if r.time > 0.0 else "still going"])
	out.append("   ".join(rows))
	for r in _racers:
		if r.player:
			continue
		var d: DinoData = r.data
		if d.guest:   # (a copy: nothing sticks to it)
			guests.append(d.name)
			continue
		d.change("rest", -Tune.RACE.REST_COST)
		d.change("fullness", -Tune.RACE.FULLNESS_COST)
		var gets := _exp(r.place == 0)
		for stat in gets:
			d.train(stat, gets[stat])
		d.live("race")
		player.befriend(d, Tune.RACEWAY.FAMILY_FRIENDS)
	if guests.size() < _racers.size() - 1:
		out.append("Your dinos trained too, and they're better friends for it. 💛" if not guests.is_empty() else "Everyone trained, and they're better friends for it. 💛")
	else:
		out.append("%s had a great time racing %s! 💌" % [player.name, " and ".join([", ".join(guests.slice(0, -1)), guests[-1]]) if guests.size() > 1 else guests[0]])
	return out


func _give_prize(p: Dictionary) -> String:
	var bits := []
	if p.has("egg"):
		var egg := Eggs.roll(p.egg)
		var went := Game.add_egg_anywhere(egg)
		if went == Game.garden_id:
			bits.append("🎁 Prize: %s! It's waiting in the garden. 🥚" % Eggs.describe(egg))
		elif went != "":   # this garden's full: it goes to one with room
			var g: Dictionary = Tune.GARDENS[went]
			bits.append("🎁 Prize: %s! This garden is full, so it's waiting in %s %s. 🥚" % [Eggs.describe(egg), g.icon, g.label])
		else:
			var worth := Eggs.price(egg)
			Game.add_coins(worth)
			bits.append("🎁 Prize: %s, but every garden is full, so you got 🪙 %d instead." % [Eggs.describe(egg), worth])
	for f in p.get("fruit", {}):
		Game.add_fruit(f, p.fruit[f])
		bits.append("🎁 %d %s in the basket!" % [p.fruit[f], Tune.FRUITS[f].plural])
	return "\n".join(bits)


# ---- Camera ----

## Everything that would otherwise be made in the middle of the race (its
## words, sparks and streaks) is drawn once now, behind the cover: the first
## time a phone draws something new, it stops for a moment.
func _warm() -> void:
	_cue.text = "Nice jump! ✨ Whoosh! Perfect ring! Goal! ⚽ Oomph! 💪 Stroke streak ×0123456789 🌊 Good grip Tripped! Too soon! Off the beat… Not ready yet: " + " ".join(Tune.SPECIALS.values().map(func(q): return q.name))
	_cue_t = 9.0
	_big.text = "123GO!sthndrd45"
	var at: Vector3 = _racers[0].node.position + Vector3.UP * 2.0
	for i in RAINBOW.size():
		_bit(at, Vector3.UP * 0.1, RAINBOW[i], 0.05)
	_bit(at, Vector3.UP * 0.1, Color("#e4f8ff"), 0.05)
	_me().node.warm()
	for r in _racers:
		r.node.find_feet()
	_ripple.position = at
	_ripple.visible = true
	for r in _racers:
		if "fly" in _legs:
			r.node.rush(0.05, 0.0)
			for s in r.node._streaks:
				s.visible = true
	for id in ["win", "well_done", "next_time"]:
		_kept.append(load("res://audio/sting_%s.wav" % id))


func _warmed() -> void:
	_ripple.visible = false
	_cue.text = ""
	_big.text = ""
	_cue_t = 0.0


func _me() -> Dictionary:
	return _racers.filter(func(x): return x.player)[0]


## Behind your dino, a little to one side, looking on down the track.
func _cam_goal() -> Array:
	var C: Dictionary = Tune.RACEWAY.CAMERA
	var me := _me()
	var p: Vector3 = me.node.position
	var side := Vector3(-_heading.z, 0, _heading.x)
	var look: Vector3 = p + _heading * C.AHEAD + Vector3.UP * 0.55
	var pos: Vector3 = p - _heading * C.BACK + side * C.SIDE + Vector3.UP * C.UP
	if me.doing == "climb":
		look = p + _heading * 1.5 + Vector3.UP * 0.8
		pos = p - _heading * C.BACK * 0.95 + side * C.SIDE * 1.6 + Vector3.UP * C.UP * 0.45
	if _state == "done":   # up in the room over the results, where you can see how it took it
		var sz := Screen.size()
		var room := clampf(_result_panel.position.y / sz.y, 0.2, 1.0)   # (how much of the screen is above the panel)
		var from := (-_heading * 0.94 + side * 0.34) * lerpf(5.6, 3.9, smoothstep(0.35, 0.7, room))
		pos = p + from + Vector3.UP * 1.5
		var dist := pos.distance_to(p)
		var down := (0.5 - room * 0.62) * 2.0 * tan(deg_to_rad(_cam.fov) * 0.5) * dist   # (its middle this far down the screen)
		look = p + Vector3.UP * (0.52 - down)
		pos.y = maxf(pos.y, Raceway.ground(pos) + 0.8)
		return [pos, look]
	# Flying off the falls: beside it, from out over the sea, and back behind it
	# by the time it lands.
	var l := way.leap_at(me.pos, _fly(me)) if me.place < 0 and me.doing == "soar" else Vector2.ZERO
	var beside: bool = l != Vector2.ZERO and me.pos < lerpf(l.x, l.y, Tune.RACEWAY.LEAP.CAMERA.TILL)
	_soar = move_toward(_soar, 1.0 if beside else 0.0, get_process_delta_time() / float(Tune.RACEWAY.LEAP.CAMERA.SWING_S))
	if _soar > 0.0:
		var L: Dictionary = Tune.RACEWAY.LEAP.CAMERA
		var u := smoothstep(0.0, 1.0, _soar)
		pos = pos.lerp(p - _heading * L.BACK + side * L.SIDE + Vector3.UP * L.UP, u)
		look = look.lerp(p + _heading * L.AHEAD + Vector3.UP * 0.5, u)
	var drop := 0.0
	if me.place < 0 and me.data.stats.get("fly", 0) == 0:   # (a little before it starts, till a little after)
		for o in [-9.0, -7.0, -5.0, -3.0, -1.5, 0.0, 1.5, 3.0]:   # (the cliff's behind it for a while)
			drop = maxf(drop, smoothstep(0.5, 0.9, -way.slope(me.pos + o)))
	_drop = move_toward(_drop, drop, 0.045)
	if _drop > 0.01:   # over the waterfall: from above, looking down after it
		pos = pos.lerp(p - _heading * 1.6 + Vector3.UP * 10.5, smoothstep(0.0, 1.0, _drop))
		look = look.lerp(p + _heading * 1.2, smoothstep(0.0, 1.0, _drop))
	_low = move_toward(_low, 1.0 if way.inside else 0.0, 0.03)
	if _low > 0.0:   # in the cave: low, under its roof
		var u := smoothstep(0.0, 1.0, _low)
		pos = pos.lerp(p - _heading * 4.8 + side * 0.8 + Vector3.UP * 2.3, u)
	pos = pos.lerp(look, Tune.RACE_SKILL.RUSH.CLOSER * smoothstep(0.0, 1.0, me.node._rush_k))
	pos.y = maxf(pos.y, Raceway.ground(pos) + 1.3)
	return [pos, look]


## The island from above, as big as fits in the room between the title and
## the panel (turned on its side on upright phones). [pos, look].
func _map_goal() -> Array:
	var sz := Screen.size()
	var top := _strip.position.y + 4.0
	var room := Rect2(8.0, top, sz.x - 16.0, _start_panel.position.y - top - 6.0)
	if _beside:
		room = Rect2(8.0, top, _start_panel.position.x - 16.0, sz.y - top - 12.0)
	var key := [sz, room]
	if _map_view.size() == 3 and _map_view[2] == key:
		return _map_view
	var turned := room.size.x < room.size.y
	var from := Vector3(0, 0.80, 0.60) if not turned else Vector3(0.52, 0.85, 0)
	var B := Vector3(75.0, 0, 52.0)
	var corners := []
	for a in 16:   # (an oval round the island, and its highest hoops)
		corners.append(Vector3(cos(TAU * a / 16.0) * B.x, 0.0, sin(TAU * a / 16.0) * B.z))
	for q in [Vector3(3, 18, -52), Vector3(40, 18, -36), Vector3(32, 0, 58)]:
		corners.append(q)
	var dist := 240.0
	var at := Vector3.ZERO
	var t := tan(deg_to_rad(Tune.RACEWAY.MAP_FOV) * 0.5)
	for i in 8:
		var basis := Basis.looking_at(-from.normalized(), Vector3.UP)
		var eye := at + from.normalized() * dist
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for c in corners:   # (where each lands on the screen)
			var v: Vector3 = basis.inverse() * (c - eye)
			var q := Vector2(v.x / -v.z, -v.y / -v.z) / t * sz.y * 0.5 + sz * 0.5
			lo = lo.min(q)
			hi = hi.max(q)
		var grow := maxf((hi.x - lo.x) / room.size.x, (hi.y - lo.y) / maxf(room.size.y, 60.0))
		var off := (lo + hi) * 0.5 - room.get_center()
		var per := 2.0 * t * dist / sz.y
		at += (basis.x * off.x - basis.y * off.y) * per
		dist *= grow * (1.03 if i == 7 else 1.0)
	_map_view = [at + from.normalized() * dist, at, key]
	return _map_view


func _snap_camera() -> void:
	_heading = way.ahead(_from)
	var g := _cam_goal()
	_cam_pos = g[0]
	_cam_look = g[1]


func _follow_camera(delta: float) -> void:
	var me := _me()
	_heading = _heading.slerp(way.ahead(clampf((way.under(me.pos, _fly(me)) if me.doing == "soar" else me.pos) + 1.5, 0.0, _len)), minf(1.0, delta * 3.2)).normalized()
	var g := _cam_goal()
	var k := minf(1.0, delta * (3.0 if me.place < 0 else 1.5))
	_cam_pos = _cam_pos.lerp(g[0], minf(1.0, delta * 7.0) if me.place < 0 else k)
	_cam_look = _cam_look.lerp(g[1], minf(1.0, delta * 8.0) if me.place < 0 else k)
	_fly_in = move_toward(_fly_in, 0.0 if _state == "ready" else 1.0, delta / 1.7)
	var pos := _cam_pos
	var look := _cam_look
	if _fly_in < 1.0:   # down from the map to your dino
		var m := _map_goal()
		var u := smoothstep(0.0, 1.0, _fly_in)
		pos = (m[0] as Vector3).lerp(_cam_pos, u)
		look = (m[1] as Vector3).lerp(_cam_look, minf(1.0, u * 1.25))
		_cam.fov = lerpf(Tune.RACEWAY.MAP_FOV, _cam.fov, u)
	_cam.near = clampf(pos.distance_to(look) * 0.03, 0.15, 6.0)
	_cam.look_at_from_position(pos, look)
	var i := way.piece_at(clampf(me.pos, 0.0, _len))
	var sp := way.span(clampf(me.pos, 0.0, _len))
	way.inside = _state != "ready" and pieces[i] == "cave" and me.pos > sp.x + Raceway.net().edges.cave.tunnel[0] - 6.0 and me.pos < sp.y - 1.0
	if _state != "ready":
		way.clear_view(pos, me.node.position, delta)
		way.clear_overhead(me.pos, delta)
		for r in _racers:
			if not r.player and me.place < 0:
				way.clear_racer(r.node, pos)


# ---- Building the course ----

func _build_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = Look.light(0.82)
	sun.light_color = Color("#fff8ec")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.7
	sun.directional_shadow_max_distance = 48.0   # (further off nobody misses them, and each costs phones a drawing)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_cam.far = 900.0
	add_child(_cam)
	_cam.make_current()


func _mesh(m: Mesh, pos: Vector3, color: Color, line := 2.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Look.flat(color, line)
	mi.position = pos
	add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, color: Color, line := 2.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, pos, color, line)


func _sphere(r: float, pos: Vector3, color: Color, line := 2.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return _mesh(s, pos, color, line)


func _ball(color: Color) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var s := SphereMesh.new()
	s.radius = BALL
	s.height = BALL * 2.0
	s.radial_segments = 14
	s.rings = 7
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = Look.flat(color, 2.5)
	holder.add_child(mi)
	# A stripe so you can see it roll.
	var band := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = BALL - 0.05
	t.outer_radius = BALL + 0.03
	band.mesh = t
	band.rotation.z = PI / 2.0
	band.material_override = Look.flat(Color.WHITE, 0.0)
	holder.add_child(band)
	return holder


## A ball in each lane for every stretch of shoving, a goal at its end, and
## the words on the arches.
func _build_props() -> void:
	_goals.clear()
	for r in _racers:
		r["balls"] = []
	for sp: Vector2 in way.shoves:
		var last := sp.y > _len - 0.5
		var end := sp.y if last else sp.y - (4.4 if _does(sp.y + 0.2) == "climb" else 8.4)
		var goal := _goal(end + REACH + (0.35 if last else 0.0), last)
		_goals.append([sp, goal, end])
		for r in _racers:
			var b := _ball(Color(r.data.color).lightened(0.3))
			var at := maxf(sp.x, _from if sp.x < 1.0 else 0.0) + REACH + 2.6
			b.position = way.spot(at, _side(r.lane)) + Vector3.UP * BALL
			r.balls.append(b)
	for r in _racers:
		if not way.shoves.is_empty():
			r["starts"] = way.shoves.map(func(sp): return maxf(sp.x, _from if sp.x < 1.0 else 0.0) + REACH + 2.6)
		if r.player and not way.shoves.is_empty():   # "now!": shows while ⬆ would add oomph
			var cue := Label3D.new()
			cue.text = "⬆"
			cue.font_size = 96
			cue.outline_size = 18
			cue.modulate = Color("#ffd166")
			cue.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			cue.no_depth_test = true
			cue.visible = false
			add_child(cue)
			r["cue"] = cue
			cue.set_meta("arch", true)
	var arch: float = Raceway.net().start
	var foot := Raceway._on(pieces[0], arch)
	way.overhead(arch, [_words("START", foot + Vector3.UP * 7.1, way.ahead(arch))])
	var gate := _len
	while gate > 1.0 and Vector2(way.spot(gate).x, way.spot(gate).z).length() < 14.2:
		gate -= 0.4
	way.overhead(gate, [_words("FINISH", way.spot(gate) * Vector3(1, 0, 1) + Vector3.UP * 8.7, way.ahead(gate)), way.gate_of(pieces[-1])])


## A goal across all five lanes: white posts, a bar and a net. At the end of
## the race the net's closed; on the way dinos run on through under the bar.
func _goal(s: float, closed: bool) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.set_meta("arch", true)
	n.position = way.spot(s)
	var a := way.ahead(s)
	n.rotation.y = atan2(a.x, a.z)
	var half := 4.15
	var tall := 2.9
	var tube := CylinderMesh.new()
	tube.top_radius = 0.14
	tube.bottom_radius = 0.14
	tube.height = 1.0
	tube.radial_segments = 12
	var white := Look.flat(Color.WHITE, 2.2)
	var put := func(at: Vector3, long: float, turn: Vector3) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = tube
		mi.material_override = white
		mi.position = at
		mi.rotation = turn
		mi.scale.y = long
		n.add_child(mi)
	for side in [-half, half]:
		put.call(Vector3(side, tall * 0.5, 0), tall, Vector3.ZERO)
		put.call(Vector3(side, 0.14, 0.8), 1.6, Vector3(PI * 0.5, 0, 0))
		put.call(Vector3(side, tall * 0.5, 0.85), 3.3, Vector3(-0.53, 0, 0))
	put.call(Vector3(0, tall, 0), half * 2.0 + 0.28, Vector3(0, 0, PI * 0.5))
	Look.fuse(n)
	var st := SurfaceTool.new()   # the net: fine cords
	st.begin(Mesh.PRIMITIVE_LINES)
	var back := func(u: float) -> Vector3: return Vector3(0, tall * (1.0 - u), 1.65 * u)
	if closed:
		for i in 27:
			var x := lerpf(-half, half, i / 26.0)
			st.add_vertex(back.call(0.0) + Vector3(x, 0, 0))
			st.add_vertex(back.call(1.0) + Vector3(x, 0, 0))
		for i in 10:
			st.add_vertex(back.call(i / 9.0) + Vector3(-half, 0, 0))
			st.add_vertex(back.call(i / 9.0) + Vector3(half, 0, 0))
	for side in [-half, half]:
		for i in 9:
			var u := i / 8.0
			st.add_vertex(Vector3(side, tall * (1.0 - u), 0))
			st.add_vertex(back.call(u) + Vector3(side, 0, 0))
			st.add_vertex(Vector3(side, 0, 1.65 * u))
			st.add_vertex(Vector3(side, tall * (1.0 - u), 1.65 * u))
	var net := MeshInstance3D.new()
	net.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.material_override = m
	n.add_child(net)
	return n


func _words(text: String, at: Vector3, facing: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.title_font()
	l.outline_modulate = Ui.INK
	l.font_size = 150
	l.pixel_size = 0.009
	l.outline_size = 34
	add_child(l)
	l.position = at
	l.rotation.y = atan2(-facing.x, -facing.z)
	l.set_meta("arch", true)
	return l


# ---- UI ----

func _build_ui(theme: Theme) -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = theme
	_ui.add_child(_root)
	var ev: Dictionary = Tune.CUPS.EVENTS[event_id]
	var lv := Cups.level(level_id)

	_title = Ui.heading("%s cup · race %d of 5" % [(lv.label if ev.label == "Mixed" and lv.id == "grand" else lv.label + " " + ev.label), tier + 1], 20)
	if level_id == "custom":
		_title.text = "Your own race" if event_id == "free" else "Friendly race"
	if lv.has("rival"):
		_title.text = "%s's rival race · %d of 5" % [Cups.rival_name(level_id, event_id), tier + 1]
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_root.add_child(_title)

	# How far along everyone is.
	_faces = Portraits.new()
	add_child(_faces)
	_strip = HudParts.Track.new()
	_strip.size = Vector2(520, 40)
	_root.add_child(_strip)

	_next = HudParts.Next.new()
	_root.add_child(_next)
	_standings = HudParts.Standings.new()
	_root.add_child(_standings)

	_big = Ui.heading("", 96, Ui.hot(Ui.LEMON), 34)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_big)

	# The boost button: hold it (or Space). It's its own gauge.
	_boost = Ui.meter_button(22)
	Screen.multi_touch(_boost)   # (one finger boosting, another jumping)
	_boost.visible = false
	_root.add_child(_boost)

	# ⬆: jump (Run), ring dash (Fly), oomph (Power). Up arrow or W too.
	_act = Ui.meter_button(20)
	Ui.set_meter(_act, 1.0, Ui.hot(Ui.PEACH))
	Screen.multi_touch(_act)
	_act.visible = false
	_act.button_down.connect(func(): _act_queued = true)
	_beat_ring = BeatRing.new()
	_beat_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_beat_ring)
	_root.add_child(_act)
	_ripple = MeshInstance3D.new()
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.98
	hoop.outer_radius = 1.12
	hoop.rings = 48
	hoop.ring_segments = 4
	_ripple.mesh = hoop
	_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ripple.material_override = look
	add_child(_ripple)
	_move = Ui.meter_button(19)   # its special move, filling up
	Screen.multi_touch(_move)
	_move.visible = false
	_move.button_down.connect(func(): _special_queued = true)
	_root.add_child(_move)
	_cue = Ui.heading("", 40)
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cue)

	_cover = ColorRect.new()
	_cover.color = Raceway.WATER.deep
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_cover)

	# Before the start: the course on the map (its names, and in a race of
	# your own the starts and turntables to tap), what it's like, and Go.
	_names = Control.new()
	_names.set_anchors_preset(Control.PRESET_FULL_RECT)
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_names)
	_root.move_child(_names, 0)
	_start_panel = _panel()
	var col := _start_panel.col
	col.add_theme_constant_override("separation", 6)
	_course_bar = HudParts.Course.new()
	_course_bar.custom_minimum_size = Vector2(0, 26)
	col.add_child(_course_bar)
	_course_info = Label.new()
	_course_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_course_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_course_info.add_theme_font_size_override("font_size", 18)
	col.add_child(_course_info)
	_times = HudParts.Times.new()
	col.add_child(_times)
	var row := _start_panel.buttons
	col.move_child(row, -1)
	row.add_child(Ui.confirm(_button("Start!", _start)))
	if level_id == "custom":
		var dice := _button("Surprise me", _surprise)
		Ui.color_pill(dice, Ui.LEMON)
		row.add_child(dice)
	row.add_child(_button("Back", func(): done.emit({})))
	_label_course()
	if lv.has("rival"):   # who you're up against
		var rd: DinoData = _racers.filter(func(r): return not r.player)[0].data
		_says = HudParts.Says.new(_faces.live(rd), Color(rd.color).lightened(0.25))
		var fond := Cups.won(player, level_id, event_id) >= 5
		_says.who.take_turn(tier)
		if fond and rd.look != "":
			_says.who.like_you()
		_says.say(Cups.rival_says(Cups.rival_id(level_id, event_id), "fond" if fond else "meet", tier))
		col.add_child(_says)
		col.move_child(_says, 0)

	_result_panel = _panel()
	_result_panel.visible = false


## What this course is called, how long it is and what it takes; and its
## pieces' names over the map.
func _label_course() -> void:
	_start_panel.head(Raceway.title(pieces), Ui.hot(Ui.STAT_COLORS.get(_main_skill(), Ui.MINT)))
	_course_bar.parts = pieces.map(func(id): return [Raceway.net().edges[id].m, Raceway.SKILLS[Raceway.net().edges[id].skill]])
	_course_bar.queue_redraw()
	var bits := []
	for q in Raceway.skills(pieces):
		bits.append("%s %d%%" % [String(q[0]).capitalize(), roundi(q[1] / _len * 100.0)])
	var text := "%d m · about %d s · %s" % [roundi(_len - _from), roundi(_secs * 0.75), ", ".join(bits)]   # (boosts and all)
	var t := Screen.touch
	if level_id == "custom":
		text += "\nTap a turntable to flip it, or a Start to begin there. %s" % ("Rivals match %s." % player.name if event_id == "free" else "Racing: %s." % ", ".join(_racers.map(func(r): return r.data.name)))
	else:
		var key := "Tap the button" if t else "Press ↑"
		if _legs.size() > 1:
			text += "\n%s to jump logs, dash through rings, stroke on the beat and shove the ball." % key
		else:
			text += "\n" + {"run": "%s to jump each log, or you'll trip!", "swim": "%s on the drum's boom, as the ring closes. Strokes in a row glide farther!",
				"fly": "Every ring gives a burst. %s as you fly through for a bigger one!", "power": "%s just as you reach the ball for extra oomph!"}[_legs[0]] % key
		text += " %s to boost." % ("Hold Boost" if t else "Hold Space")
	text += "\n%s: %s when its meter's full." % [_me().move.name, "tap it" if t else "E"]
	_course_info.text = text
	_times.visible = event_id != "family"
	_times.show_times(player, Cups.time_key(level_id, event_id, tier, pieces))
	for c in _names.get_children():
		c.queue_free()
	_pins.clear()
	for id in pieces:
		var l := Ui.heading(Raceway.net().edges[id].name, 15)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_names.add_child(l)
		var m := float(Raceway.net().edges[id].m)
		_pins.append([l, Raceway._on(id, m * 0.5), "name"])
	if level_id != "custom":
		return
	for z in Raceway.ZONES:
		var b := Ui.pill("Start", Ui.LEMON if z == pieces[0] else Color.WHITE, 14)
		b.custom_minimum_size = Vector2(84, 44)
		b.pressed.connect(func():
			_own.start = z
			_new_course())
		_names.add_child(b)
		_pins.append([b, Raceway._on(z, Raceway.net().start) + Vector3.UP * 7.0, "start"])
		var turn := Button.new()
		turn.focus_mode = Control.FOCUS_NONE
		turn.tooltip_text = "Flip the turntable"
		for st in ["normal", "hover", "pressed"]:
			turn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		turn.draw.connect(_draw_turn.bind(turn, z))
		turn.pressed.connect(func():
			var ways: Array = [""] + Raceway.WAYS[z]
			_own.turns[z] = ways[(ways.find(_own.turns.get(z, "")) + 1) % 3]
			_new_course())
		_names.add_child(turn)
		_pins.append([turn, Raceway._on(z, INF), "turn"])


## A turntable's button: a disc in its area's color, its arrow pointing the
## way it's open on the map.
func _draw_turn(b: Button, z: String) -> void:
	var mid := b.size * 0.5
	var r := minf(b.size.x, 58.0) * 0.5
	var to: String = _own.turns.get(z, "")
	var way_on: String = to if to != "" else z + "_home"
	var dir := (_cam.unproject_position(Raceway._on(way_on, 13.0)) - _cam.unproject_position(Raceway._on(z, INF))).angle()
	var used := z in pieces
	var c: Color = Raceway.SKILLS[Raceway.net().edges[z].skill]
	b.draw_circle(mid, r, Ui.INK, true, -1.0, true)
	b.draw_circle(mid, r - 3.5, Color.WHITE, true, -1.0, true)
	b.draw_circle(mid, r - 6.5, (c if used else c.lerp(Color.WHITE, 0.55)).lightened(0.2 if b.is_hovered() else 0.0), true, -1.0, true)
	var k := r / 29.0
	var pts := PackedVector2Array()
	for q in [[-14, -4], [2, -4], [2, -12], [16, 0], [2, 12], [2, 4], [-14, 4]]:
		pts.append(mid + (Vector2(q[0], q[1]) * k).rotated(dir))
	b.draw_colored_polygon(pts, Color.WHITE)
	pts.append(pts[0])
	b.draw_polyline(pts, Ui.INK, 2.6 * k, true)


## A race of your own: a turntable was flipped, or another start picked.
func _new_course() -> void:
	Sfx.play("open")
	Cups.keep_own(_own)
	pieces = Raceway.route(_own.start, Cups.own_ways(_own))
	_take_course()
	for z in Raceway.ZONES:   # (the ones this course doesn't reach still show where they point)
		if not z in pieces:
			var to: String = _own.turns.get(z, "")
			way.point(z, to if to != "" else z + "_home")
	for r in _racers:
		r.node.queue_free()
		for b in r.balls:
			if b:
				b.queue_free()
	_racers.clear()
	for c in get_children():
		if c.has_meta("arch"):
			c.queue_free()
	_build_racers()
	_build_props()
	_place_all(0.0)
	_snap_camera()
	_label_course()


func _surprise() -> void:
	var was := pieces
	while pieces == was:
		_own.start = Raceway.ZONES.pick_random()
		for z in Raceway.ZONES:
			_own.turns[z] = "" if randf() < 0.2 else Raceway.WAYS[z].pick_random()
		pieces = Raceway.route(_own.start, Cups.own_ways(_own))
	_new_course()


func _panel() -> HudParts.Sheet:
	var p := HudParts.Sheet.new()
	_root.add_child(p)
	return p


## Puts the race screen's parts where they fit (every frame, so turning a
## phone or resizing the window rearranges them at once): the standings top
## left, the title and the progress strip centered at the top (below the
## standings when there isn't room beside them), the boost button at the
## bottom (moved left to make room for ⬆ on narrow screens), and the
## start / result panel along the bottom.
func _layout() -> void:
	var sz := Screen.size()
	var m: float = Tune.SCREEN.MARGIN
	_standings.position = Vector2(m, m)
	var st := Rect2(_standings.position, _standings.size)
	var tw := minf(600.0, sz.x - 2.0 * m)
	_title.size = Vector2(tw, 0.0)
	var tx := (sz.x - tw) * 0.5
	var ty := 10.0
	if tx < st.end.x + m:   # no room beside the standings: below them
		ty = st.end.y + 6.0
	_title.position = Vector2(tx, ty)
	_strip.size = Vector2(minf(520.0, sz.x - 2.0 * m), 42.0)
	_strip.position = Vector2((sz.x - _strip.size.x) * 0.5, ty + _title.size.y + 4.0)
	_next.position = Vector2((sz.x - _next.size.x) * 0.5, _strip.position.y + _strip.size.y + 8.0)
	_big.size = Vector2(sz.x, 120.0)
	_big.position = Vector2(0.0, sz.y * 0.5 - 120.0)
	_cue.size = Vector2(sz.x - 2.0 * m, 70.0)
	_cue.position = Vector2(m, maxf(sz.y * 0.27, _next.position.y + _next.size.y + 2.0 if _next.visible else 0.0))   # (above the racers, not over them)
	# Boost (and ⬆ beside it): big buttons along the bottom, thumb-sized on phones.
	var aw := minf(220.0, (sz.x - 3.0 * m) * 0.4)
	var bw := minf(340.0, sz.x - 2.0 * m - ((aw + m) if _act.visible else 0.0))
	var by := sz.y - m - 80.0
	_act.size = Vector2(aw, 80.0)
	_act.position = Vector2(sz.x - m - aw, by)
	_beat_ring.size = _act.size
	_beat_ring.position = _act.position
	var bx := (sz.x - bw) * 0.5
	if _act.visible:
		bx = minf(bx, _act.position.x - m - bw)
	_move.size = Vector2(aw, 64.0)   # over ⬆ (under the same thumb)
	_move.position = Vector2(sz.x - m - aw, by - 64.0 - 8.0)
	_boost.size = Vector2(bw, 80.0)
	_boost.position = Vector2(bx, by)
	for p: PanelContainer in [_start_panel, _result_panel]:
		var pw := minf(680.0, sz.x - 2.0 * m)
		p.size = Vector2(pw, 0.0)
		var k := clampf((sz.y - 3.0 * m) / maxf(1.0, p.size.y), 0.55, 1.0) if p == _result_panel else 1.0   # (a lot of news on a phone held sideways: all of it a little smaller)
		p.scale = Vector2.ONE * k
		p.position = Vector2((sz.x - pw * k) * 0.5, sz.y - 2.0 * m - p.size.y * k)
	_beside = _state == "ready" and sz.x > sz.y * 1.3   # (wide screens: the map gets the whole height)
	if _beside:
		var pw := clampf(sz.x * 0.34, 270.0, 430.0)
		_start_panel.size = Vector2(pw, 0.0)
		_start_panel.position = Vector2(sz.x - pw - 2.0 * m, maxf(m, (sz.y - _start_panel.size.y) * 0.5))
		_title.size.x = sz.x - pw - 6.0 * m
		_title.position.x = 2.0 * m
	_standings.visible = _state != "ready"
	_strip.visible = _state != "ready"
	if _state == "ready":
		_title.position.y = 10.0
		_strip.position.y = 10.0 + _title.size.y
	_names.visible = _state == "ready"
	if _names.visible:
		var small := sz.x < 700.0 or sz.y < 520.0
		for q in _pins:
			var c: Control = q[0]
			var at := _cam.unproject_position(q[1]) * sz / Vector2(get_viewport().get_visible_rect().size)
			if q[2] == "turn":
				var r := maxf(48.0, at.distance_to(_cam.unproject_position(q[1] + _cam.global_basis.x * 5.4) * sz / Vector2(get_viewport().get_visible_rect().size)) * 2.0)
				r = clampf(r, 48.0, 58.0)
				if c.size.x != r or _map_view.size() < 3:
					c.size = Vector2(r, r)
				c.queue_redraw()
			elif q[2] == "name":
				c.visible = not small
				at.y -= 20.0
				c.size = c.get_combined_minimum_size()
			else:
				c.size = c.get_combined_minimum_size()
			c.position = at - c.size * 0.5
			var right := (_start_panel.position.x if _beside else sz.x) - 6.0
			c.position.x = clampf(c.position.x, 4.0, right - c.size.x)


func _button(text: String, cb: Callable) -> Button:
	var b := Ui.pill(text, Ui.BLUE if text.begins_with("Back") else Ui.MINT, 18)
	b.custom_minimum_size = Vector2(150 if Screen.size().x > 700.0 else 104, 56)
	b.pressed.connect(cb)
	return b


func _start() -> void:
	if _state != "ready":
		return
	_start_panel.visible = false
	if _says:
		_says.run(false)
	_state = "count"
	Game.save_game()
	Game.hold_saves = true
	way.show_line(false)
	way.crowd.only_near(true)
	player.change("rest", -Tune.RACE.REST_COST)
	player.change("fullness", -Tune.RACE.FULLNESS_COST)
	_count = 3.0
	for r in _racers:
		r.node.mode = "stand"
		r.node.strike("ready")


func start_now() -> void:   # testing
	_start()


## The "Next" sign, a few seconds before each new piece and a moment into it.
func _tell_next(me: Dictionary) -> void:
	if _state != "racing" or me.place >= 0:
		_next.done()
		return
	var i := way.piece_at(me.pos)
	var pace := (_len - _from) / _secs * 1.25
	var ahead_s: float = Tune.RACEWAY.NEXT_S
	if i + 1 < pieces.size() and way.start_of(i + 1) - me.pos < pace * ahead_s:
		var e: Dictionary = Raceway.net().edges[pieces[i + 1]]
		var what: String = {"run": "Run", "swim": "Swim", "fly": "Fly", "shove": "Push the ball"}.get(e.does[0][0], String(e.skill).capitalize())
		if pieces[i + 1] == "wall":
			what = "Goal, then climb"
		_next.tell(e.name, "Next: %s" % what if e.kind != "home" else "Next: %s to the finish!" % (what if what != "Push the ball" else "push"), Raceway.SKILLS[e.skill], way.turn_into(i + 1))
	elif i == 0 or me.pos - way.start_of(i) > 3.0:
		_next.done()


func _update_ui() -> void:
	var order := _racers.duplicate()
	order.sort_custom(func(a, b):
		if a.place >= 0 or b.place >= 0:
			return (a.place if a.place >= 0 else 99) < (b.place if b.place >= 0 else 99)
		return a.pos > b.pos)
	var rows := []
	for r in order:
		rows.append([r.data.name, r.data.color, r.player])
	_standings.show_rows(rows)
	var me: Dictionary = _racers.filter(func(x): return x.player)[0]
	Ui.set_meter(_boost, me.stamina / me.bar, Ui.hot(Ui.PINK) if me.winded else (Ui.hot(Ui.LEMON) if me.boosting else Ui.hot(Ui.MINT)))
	_boost.text = "Winded…" if me.winded else "Boost" + Screen.key_hint("Space")
	var act := ""
	if _state == "racing" and me.place < 0:
		match _doing(me):
			"run": act = "Jump" + Screen.key_hint("↑")
			"fly": act = "Dash" + Screen.key_hint("↑")
			"swim": act = "Stroke" + Screen.key_hint("↑") + (" ×%d" % me.streak if me.streak >= 2 else "")
			"climb": act = "Grab" + Screen.key_hint("↑") + (" ×%d" % me.streak if me.streak >= 2 else "")
			"shove": act = "Oomph!" + Screen.key_hint("↑") if me.ball else ""
	_act.visible = act != ""
	_ripple.visible = _ripple.visible and act.begins_with("Stroke")
	if not _doing(me) in ["swim", "climb"]:
		Ui.set_meter(_act, 1.0, Ui.hot(Ui.PEACH))
	_act.text = act
	_move.visible = _state == "racing" and me.place < 0
	if _move.visible:
		var hot := Ui.hot(Color(me.move.color))
		var full: float = me.special / me.special_s if me.special > 0.0 else me.charge
		var ready: bool = me.special <= 0.0 and me.charge >= 1.0
		Ui.set_meter(_move, full, hot.lerp(Color.WHITE, 0.35 + 0.35 * sin(_t * 9.0)) if ready else (hot if me.special > 0.0 else hot.lerp(Color("#8d8497"), 0.45)))
		_move.text = me.move.name + (Screen.key_hint("E") if ready else "")
		Screen.fit_text(_move, 19)
	Screen.fit_text(_boost, 22)
	Screen.fit_text(_act, 20)
	_strip.marks = _racers.map(func(r): return [clampf(r.pos / _len, 0.0, 1.0), r.data.color, r.player])
	_strip.face = _faces.of(player)
	_strip.parts = _course_bar.parts
	if _state == "racing" and me.place < 0:   # (where you are now)
		_title.text = Raceway.net().edges[pieces[way.piece_at(me.pos)]].name
	_strip.queue_redraw()
	_tell_next(me)
