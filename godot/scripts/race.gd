class_name Race
extends Node3D
## A race: builds a simple course for the event (a track with logs to hop,
## water lanes, a cliff-to-cliff flight through rings, a pitch with balls to
## shove into goals, or all four in a row ending with a wall to climb), puts
## your dino and three rivals in lanes, and runs it.
##
## Racing works like the prototype: speed comes from the race's stat
## compared with the others' (every race takes about the same time to watch),
## pace wobbles a little, and everyone has a boost bar (its length from
## Stamina compared with the speed stat). Hold Space or the 💨 button to
## boost; empty the bar and your dino is winded until it fills up again.
## Rivals boost in their own styles (Tune.RACE.AI).
##
## The course runs from z = 0 toward -z; lanes sit side by side along x.

signal done(next: Dictionary)   # {} = back to the garden; else {"tier": n} for another race

var level_id := "beginner"
var event_id := "run"
var tier := 0
var player: DinoData
var auto := false              # testing: your dino boosts by itself

var _len := 80.0               # course length (meters)
var _secs := 22.0              # about how long it takes to watch
var _legs: Array = []          # the stats raced with: one, or four for Mixed
var _racers: Array = []        # see _make_racer
var _norm := {}                # each leg's average speed in this field
var _state := "ready"          # ready, count, racing, done
var _t := 0.0
var _count := 0.0
var _finish_order: Array = []
var _player_done_at := -1.0
var _logs: Array[float] = []   # where the logs lie (Run legs)
var _rings: Array[float] = []  # where the rings hang (Fly legs)
var _act_queued := false       # ⬆ was pressed (Up / W / the button) this frame
var _act_held := false
var _act: Button
var _cue: Label                # "Nice jump!", "Oomph!"... in the middle of the screen
var _cue_t := 0.0
var _rng := RandomNumberGenerator.new()
var _cam: Camera3D
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _wall_h := 0.0             # Mixed: the wall's height

# UI
var _ui: CanvasLayer
var _root: Control
var _title: Label
var _standings: Label
var _standings_panel: PanelContainer
var _strip: Control
var _big: Label
var _boost: Button
var _boost_bar: ProgressBar
var _start_panel: PanelContainer
var _result_panel: PanelContainer
var _result_text: Label
var _result_buttons: HFlowContainer

const WALL_RATIO := 0.35       # Mixed: meters climbed per meter of the last leg
const REACH := 1.25            # Power: how far ahead of a dino its ball sits when shoved


func setup(d: DinoData, lv: String, ev: String, t: int, theme: Theme) -> void:
	player = d
	level_id = lv
	event_id = ev
	tier = t
	var lvd := Cups.level(lv)
	_len = lvd.meters
	_secs = lvd.seconds
	_legs = Cups.legs_of(ev)
	_rng.seed = hash("%s%s%d" % [lv, ev, t])
	_build_light()
	_build_course()
	_build_racers()
	_build_ui(theme)
	_place_all(0.0)
	_snap_camera()


# ---- Who's racing ----

func _base_speed(stat: float) -> float:
	return Tune.RACE.BASE_SPEED + stat * Tune.RACE.STAT_SPEED


## How well cared for your dino is (-1 to 1): tilts its form roll.
func _care() -> float:
	var avg := (player.fullness + player.rest + player.affection) / 300.0
	return clampf((avg - 0.5) * 2.0, -1.0, 1.0)


func _roll(spread: float, care: float) -> float:
	return 1.0 + spread * clampf(_rng.randf_range(-1.0, 1.0) + care * Tune.RACE.CARE_SHIFT, -1.0, 1.0)


func _build_racers() -> void:
	var field := [{"data": player, "style": "", "player": true}]
	for r in Cups.rivals(level_id, event_id, tier):
		r["player"] = false
		field.append(r)
	var lanes := [1, 0, 2, 3]
	for i in field.size():
		var f: Dictionary = field[i]
		var d: DinoData = f.data
		var care := _care() if f.player else 0.0
		var speeds := {}
		var avg_stat := 0.0
		for leg in _legs:
			speeds[leg] = _base_speed(d.stats.get(leg, 0))
			avg_stat += d.stats.get(leg, 0)
		avg_stat /= _legs.size()
		var bar := clampf(Tune.RACE.HOLD_SECONDS * float(d.stats.get("stamina", 0)) / maxf(1.0, avg_stat) * _roll(Tune.RACE.FORM_STAMINA, care),
			Tune.RACE.MIN_HOLD, Tune.RACE.MAX_HOLD)
		var node := Racer.new()
		add_child(node)
		node.setup(d)
		node.rotation.y = PI   # face down the course
		var r := {
			"data": d, "node": node, "lane": lanes[i], "player": f.player,
			"ai": Tune.RACE.AI.get(f.style, Tune.RACE.AI["all-rounder"]),
			"speeds": speeds, "form": _roll(Tune.RACE.FORM_SPEED, care),
			"bar": bar, "stamina": bar, "boosting": false, "winded": false,
			"pos": 0.0, "pace": 1.0, "pace_target": 1.0, "pace_next": 0.0,
			"place": -1, "ball": null, "ball_s": REACH, "ball_target": REACH, "hopped": {},
			"air": 0.0, "jump_mid": -99.0, "trip": 0.0, "burst": 0.0, "pause": 0.0,
			"ring_press": -99.0, "ring_at": -99.0, "ring_hit": -1.0, "oomph": false, "spent": false,
			"beat0": -1.0, "last_beat": -1, "streak": 0, "glide": 0.0, "glide_t": 0.0,
		}
		if event_id == "power":
			r.ball = _ball(Color(d.color).lightened(0.35))
			if f.player:   # "now!": shows while ⬆ would add oomph
				var cue := Label3D.new()
				cue.text = "⬆"
				cue.font_size = 96
				cue.outline_size = 18
				cue.modulate = Color("#ffd166")
				cue.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				cue.no_depth_test = true
				cue.position = Vector3(0, 1.3, 0)
				cue.visible = false
				r.ball.add_child(cue)
				r["cue"] = cue
		_racers.append(r)
	for leg in _legs:
		var total := 0.0
		for r in _racers:
			total += r.speeds[leg]
		_norm[leg] = total / _racers.size()


func _lane_x(lane: int) -> float:
	return (lane - 1.5) * Tune.RACE.LANE_W


## Which leg of the course a spot is on (Mixed has four equal legs).
func _leg_at(s: float) -> String:
	if _legs.size() == 1:
		return _legs[0]
	return _legs[clampi(int(s / (_len / 4.0)), 0, 3)]


# ---- Running the race ----

func _process(delta: float) -> void:
	_t += delta
	_layout()
	_cam.fov = Screen.fov(45.0)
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
				_boost.visible = true
				for r in _racers:
					r.node.mode = _mode_for(r)
			if _count <= -0.6:
				_big.text = ""
		"racing":
			var held := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
			if held and not _act_held:
				_act_queued = true
			_act_held = held
			if _big.text != "" and _t > 0.0:
				_count -= delta
				if _count <= -0.8:
					_big.text = ""
			_step(delta)
			_act_queued = false
	_cue_t -= delta
	if _cue and _cue_t <= 0.0:
		_cue.text = ""
	_place_all(delta)
	_follow_camera(delta)
	_update_ui()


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
			r.pos = move_toward(r.pos, _len + (0.0 if event_id == "power" else 3.0), delta * 2.0)
			continue
		# Pace wobbles now and then.
		if _t >= r.pace_next:
			r.pace_target = 1.0 + _rng.randf_range(-rc.PACE_VARIANCE, rc.PACE_VARIANCE)
			r.pace_next = _t + _rng.randf_range(rc.PACE_CHANGE[0], rc.PACE_CHANGE[1])
		r.pace = lerpf(r.pace, r.pace_target, minf(1.0, delta * 3.0))
		# The boost bar.
		r.boosting = _wants_boost(r)
		if r.boosting:
			r.stamina -= delta * rc.DRAIN_SPEED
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
		var v: float = _len / _secs * r.speeds[leg] / _norm[leg] * r.form * r.pace
		if r.ball:   # Power: everyone runs up at the same pace; Power is in the shove
			v = _len / _secs * Tune.RACE_SKILL.RUN_UP * r.pace
		if r.boosting:
			v *= 1.0 + rc.HOLD_BOOST
		if r.winded:
			v *= rc.WINDED_SPEED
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
		if r.pause > 0.0:
			r.pause -= delta
			v = 0.0
		var was: float = r.pos
		r.pos += v * delta
		r.node.speed = clampf(v / (_len / _secs), 0.6, 2.0)
		r.node.boosting = r.boosting or r.burst > 0.0
		r.node.winded = r.winded
		r.node.mode = _mode_for(r)
		match leg:
			"run": _hurdles(r, was, v)
			"fly": _ring_dash(r, was, v)
			"swim": _strokes(r)
		if r.ball:
			_shove(r, v)
		if r.pos >= _len:
			r.pos = _len
			r.place = _finish_order.size()
			_finish_order.append(r)
			r.node.boosting = false
			r.node.winded = false
			r.node.mode = "cheer" if r.place == 0 else "stand"
			if r.ball:
				r.ball_target = _len + REACH + 2.5   # into the net!
			if r.place == 0:
				r.node.show_heart(true)
			if r.player:
				_player_done_at = _t
				Sfx.play("cheer" if r.place == 0 else "pop")
				_big.text = ["1st! 🥇", "2nd! 🥈", "3rd! 🥉", "4th"][r.place]
				_count = 0.0
	# Everyone in, or a little while after you: done.
	var all_in := _finish_order.size() == _racers.size()
	if all_in or (_player_done_at >= 0.0 and _t - _player_done_at > Tune.RACE.LINGER):
		var rest := _racers.filter(func(x): return x.place < 0)
		rest.sort_custom(func(a, b): return a.pos > b.pos)
		for r in rest:
			r.place = _finish_order.size()
			_finish_order.append(r)
			r.node.mode = "stand"
		_finish()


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
	for lg in _logs:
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
	if jump:
		r.air = sk.JUMP_S
		r.jump_mid = r.pos + v * sk.JUMP_S * 0.5
		r.node.hop()
		if r.player:
			Sfx.play("jump")
	if next > 0.0 and r.pos >= next:   # crossing a log
		if r.air > 0.0:
			if absf(r.jump_mid - next) <= sk.PERFECT_M:
				r.burst = maxf(r.burst, sk.NICE_BURST_S)
				if r.player:
					_flash("Nice jump! ✨")
		else:
			r.trip = sk.TRIP_S
			r.node.trip = 1.0
			if r.player:
				Sfx.play("bonk")
				_flash("Tripped! 💫", Color("#f2a7a7"))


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
			_flash("Perfect ring! 💫")
	for z in _rings:
		if was < z and r.pos >= z:
			r.ring_at = _t
			r.ring_hit = -1.0
			var perfect: bool = (_t - r.ring_press <= sk.RING_WINDOW_S) if (r.player and not auto) else randf() < sk.RIVAL_PERFECT
			if perfect:
				r.ring_hit = 1.0
			r.burst = maxf(r.burst, sk.RING_BURST_S * (sk.RING_PERFECT if perfect else 1.0))
			if r.player:
				Sfx.play("ring", 1.2 if perfect else 1.0)
				if perfect:
					_flash("Perfect ring! 💫")


## Swim: ⬆ on the beat (the button pulses with it). A stroke on the beat
## glides; strokes in a row build a streak that glides farther. Missing a
## beat, or stroking off it, starts the streak over.
func _strokes(r: Dictionary) -> void:
	var sk := Tune.RACE_SKILL
	if r.beat0 < 0.0:   # just reached the water: the first beat is a stroke away
		r.beat0 = _t + sk.BEAT_S * (1.0 if r.player else randf_range(0.5, 1.5))
		r.last_beat = -1
		r.streak = 0
	var idx := roundi((_t - r.beat0) / sk.BEAT_S)
	var off: float = _t - (r.beat0 + idx * sk.BEAT_S)
	var hit := false
	var lost := false
	if r.player and not auto:
		if _pressed(r):
			if absf(off) <= sk.BEAT_WINDOW_S and idx >= 0 and idx != r.last_beat:
				hit = true
			else:
				lost = true
				_flash("Off the beat…", Color("#c9c9c9"))
		elif r.streak > 0 and _t - (r.beat0 + r.last_beat * sk.BEAT_S) > sk.BEAT_S + sk.BEAT_WINDOW_S:
			lost = true   # let a beat go by
	elif idx >= 0 and idx != r.last_beat and off >= 0.0:
		# Rivals (and --auto) on each beat: on it, or not.
		if (r.player and auto) or randf() < sk.RIVAL_BEAT:
			hit = true
		else:
			r.last_beat = idx
			r.streak = 0
	if lost:
		r.streak = 0
	if hit:
		r.last_beat = idx
		r.streak = mini(r.streak + 1, 99)
		r.glide = sk.GLIDE + sk.GLIDE_STEP * (mini(r.streak, sk.GLIDE_MAX_STREAK) - 1)
		r.glide_t = sk.BEAT_S
		r.node.lunge = 0.6
		if r.player:
			Sfx.play("stroke", 1.0 + 0.04 * mini(r.streak, sk.GLIDE_MAX_STREAK))
			if r.streak in [2, 3, 4] or r.streak % 5 == 0:   # (not every stroke: it'd cover the view)
				_flash("Stroke streak ×%d 🌊" % r.streak, Color("#9fd8ff"))
	if r.player and _act:   # the button pulses on the beat
		var k := 1.0 - smoothstep(0.0, 0.18, absf(off))
		_act.self_modulate = Color.WHITE.lerp(Color(0.6, 0.9, 1.6), k)


## Power: run up to the ball, shove it (Power sets how far), run after it.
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
	if r.player and r.has("cue"):
		r.cue.visible = not r.spent and not r.oomph and r.ball_target - r.ball_s < 0.6 and to_go <= sk.OOMPH_S and r.pause <= 0.0
	if r.ball_target >= _len + REACH and r.ball_s >= _len + REACH - 0.2:
		return   # it's in the goal: run on in to the line
	if r.pos < contact:
		return
	r.pos = contact
	if r.pause > 0.0 or r.ball_target - r.ball_s > 0.15 or r.ball_target >= _len + REACH:
		return
	var oomph: bool = r.oomph if (r.player and not auto) else randf() < sk.RIVAL_PERFECT
	var kick: float = sk.KICK * r.speeds.power / _norm.power * r.form
	kick *= sk.BOOST_KICK if r.boosting else 1.0
	kick *= sk.WINDED_KICK if r.winded else 1.0
	kick *= sk.OOMPH if oomph else 1.0
	r.ball_target = minf(r.ball_target + kick, _len + REACH)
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
	match _leg_at(r.pos):
		"swim": return "swim"
		"fly": return "fly"
		"power": return "climb" if event_id == "mixed" else "push"
	return "run"


## Where a racer is drawn: its lane, how far along, and the height the
## course has there (water, sky, the wall).
func _spot(s: float, lane: int) -> Vector3:
	var x := _lane_x(lane)
	match event_id:
		"fly":
			var y := 6.0 + 2.2 * sin(PI * clampf(s / _len, 0.0, 1.0))
			if s >= _len:
				y = 6.0
			return Vector3(x, y, -s)
		"mixed":
			var q := _len / 4.0
			if s < q * 2.0:
				return Vector3(x, 0.0, -s)
			if s < q * 3.0:
				return Vector3(x, 3.0 * sin(PI * (s - q * 2.0) / q), -s)
			var up := minf(s, _len) - q * 3.0
			if s >= _len:
				return Vector3(x, _wall_h, -q * 3.0 - 1.2 - (s - _len) * 0.4)
			return Vector3(x, up * WALL_RATIO, -q * 3.0 + 0.5)
	return Vector3(x, 0.0, -s)


func _place_all(delta: float) -> void:
	for r in _racers:
		var p := _spot(r.pos, r.lane)
		r.node.position = p
		if r.ball:
			r.ball_s += (r.ball_target - r.ball_s) * minf(1.0, delta * 4.0)
			var b: Node3D = r.ball
			var old_z := b.position.z
			b.position = Vector3(_lane_x(r.lane), 0.55, -r.ball_s)
			b.rotate_x((old_z - b.position.z) / 0.55)


# ---- The end ----

func _finish() -> void:
	_state = "done"
	if OS.get_cmdline_user_args().size() > 0:   # (test runs: how long it took)
		print("race over: %.1f s, places %s" % [_t, ", ".join(_finish_order.map(func(x): return "%s@%.0f" % [x.data.name, x.pos]))])
	_boost.visible = false
	_act.visible = false
	var me: Dictionary = _racers.filter(func(x): return x.player)[0]
	var place: int = me.place
	var lines := []
	lines.append(["🥇 %s won!", "🥈 %s came 2nd.", "🥉 %s came 3rd.", "%s came 4th."][place] % player.name)
	# Coins.
	var coins := Cups.coins(level_id, tier, place)
	if coins > 0 and player is DinoData:
		coins = roundi(coins * player.coins_mult())   # (its fortune card)
	if coins > 0:
		Game.add_coins(coins)
		Sfx.play("coin")
		lines.append("🪙 +%d coins" % coins)
	# Exp: the race's stats, plus Stamina.
	var rc := Tune.RACE
	var exp_bits := []
	for leg in _legs:
		var n: int = (rc.STAT_EXP if _legs.size() == 1 else 1) + (rc.WIN_STAT_EXP if place == 0 else 0)
		Game.train(player, leg, n)
		exp_bits.append("%s +%d" % [leg.capitalize(), n])
	Game.train(player, "stamina", rc.STAMINA_EXP)
	exp_bits.append("Stamina +%d" % rc.STAMINA_EXP)
	lines.append("Exp: " + ", ".join(exp_bits))
	# Winning: the next race opens; the last race of a cup wins its prize.
	var next := {}
	if place == 0:
		player.change("affection", 3)
		var first := Cups.record_win(player, level_id, event_id, tier)
		if tier < 4:
			next = {"tier": tier + 1}
			if first:
				lines.append("🔓 Race %d is open!" % (tier + 2))
		var lvd := Cups.level(level_id)
		if lvd.has("rival"):
			lines.append(["Bramble sniffles and wipes his nose with his bandana. \"Good race…\"",
				"Bramble's frown gets a little frownier.", "Bramble kicks a pebble. \"Next time…\""][tier % 3])
			var pat: String = Tune.CUPS.PATTERN_UNLOCKS.get(tier, "")
			if pat != "" and not Game.unlocks.has(pat):
				Game.unlocks.append(pat)
				lines.append("🔓 The %s is in the shop now! (🛒 → Accessories)" % Tune.ACCESSORIES[pat].label.to_lower())
		if tier == 4 and first and lvd.has("rival"):
			lines.append("🏆 You beat %s in all five rival races!" % lvd.rival)
			lines.append(_give_prize(Cups.prize(level_id, event_id)))
		elif tier == 4 and first:
			lines.append("🏆 %s %s cup won!" % [Cups.level(level_id).label, Tune.CUPS.EVENTS[event_id].label])
			lines.append(_give_prize(Cups.prize(level_id, event_id)))
			if level_id == "beginner" and event_id != "mixed":
				lines.append("⭐ The Intermediate %s cup is open!" % Tune.CUPS.EVENTS[event_id].label)
			if level_id == "beginner" and event_id == "power":
				lines.append("⚔️ Bramble wants a rematch! His rival races are open (🏁 Races → ⚔️ Rival).")
	Game.save_game()
	_result_text.text = "\n".join(lines)
	for c in _result_buttons.get_children():
		c.queue_free()
	if not next.is_empty():
		_result_buttons.add_child(_button("▶ Race %d" % (next.tier + 1), func(): done.emit(next)))
	_result_buttons.add_child(_button("🔁 Race again", func(): done.emit({"tier": tier})))
	_result_buttons.add_child(_button("🏡 Back to the garden", func(): done.emit({})))
	_result_panel.visible = true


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

func _cam_goal() -> Array:
	var me: Dictionary = _racers.filter(func(x): return x.player)[0]
	var p: Vector3 = me.node.position
	var look := Vector3(0.6, p.y + 0.9, p.z - 5.0)
	var pos := Vector3(9.0, p.y + 4.6, p.z + 8.0)
	if _leg_at(me.pos) == "power" and event_id == "mixed":
		pos = Vector3(10.0, p.y + 2.0, p.z + 10.0)
		look = Vector3(0.0, p.y + 0.5, p.z - 1.0)
	return [pos, look]


func _snap_camera() -> void:
	var g := _cam_goal()
	_cam_pos = g[0]
	_cam_look = g[1]
	_cam.look_at_from_position(_cam_pos, _cam_look)


func _follow_camera(delta: float) -> void:
	var g := _cam_goal()
	var k := minf(1.0, delta * 3.0)
	_cam_pos = _cam_pos.lerp(g[0], k)
	_cam_look = _cam_look.lerp(g[1], k)
	_cam.look_at_from_position(_cam_pos, _cam_look)


# ---- Building the course ----

func _build_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = Look.light(1.1)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_cam.far = 600.0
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


func _cyl(r: float, h: float, pos: Vector3, color: Color, line := 2.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	return _mesh(c, pos, color, line)


func _sphere(r: float, pos: Vector3, color: Color, line := 2.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return _mesh(s, pos, color, line)


func _prop(name: String, pos: Vector3, scale := 1.0, line := 2.5) -> void:
	var path := "res://models/%s.glb" % name
	if not ResourceLoader.exists(path):
		return
	var m: Node3D = load(path).instantiate()
	m.position = pos
	m.scale = Vector3.ONE * scale
	m.rotation.y = _rng.randf() * TAU
	add_child(m)
	Look.dress(m, line)


func _ball(color: Color) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var s := SphereMesh.new()
	s.radius = 0.55
	s.height = 1.1
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = Look.flat(color, 2.5)
	holder.add_child(mi)
	# A stripe so you can see it roll.
	var band := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.5
	t.outer_radius = 0.58
	band.mesh = t
	band.rotation.z = PI / 2.0
	band.material_override = Look.flat(Color.WHITE, 0.0)
	holder.add_child(band)
	return holder


const GRASS := Color("#8fd987")
const DIRT := Color("#e2c08f")
const ROCK := Color("#d9b48c")
const WOOD := Color("#a7764f")


func _build_course() -> void:
	var width := Tune.RACE.LANE_W * 4.0 + 1.2
	# The ground: a low floor everywhere, with grass slabs on both sides and
	# at both ends, so the course itself (track, pool, pitch) fills the middle.
	# (The fly race's meadow is the floor, far below the cliffs.)
	var g := PlaneMesh.new()
	g.size = Vector2(400, 400)
	var floor_y := -0.02 if event_id == "fly" else -1.3
	_mesh(g, Vector3(0, floor_y, -_len * 0.5), GRASS, 0.0)
	if event_id != "fly":
		for side in [-1, 1]:
			_box(Vector3(80.0, 1.3, _len + 120.0), Vector3(side * (width * 0.5 + 40.0), -0.65, -_len * 0.5), GRASS, 0.0)
		_box(Vector3(width, 1.3, 40.0), Vector3(0, -0.65, 20.0 + 2.0), GRASS, 0.0)
		_box(Vector3(width, 1.3, 40.0), Vector3(0, -0.65, -_len - 12.0 - 20.0), GRASS, 0.0)
	match event_id:
		"run":
			_track(0.0, _len + 12.0, width)
			_lay_logs(10.0, _len - 6.0)
		"swim":
			_pool(-2.0, _len + 14.0, width)
		"fly":
			_cliffs(width)
		"power":
			_pitch(width)
		"mixed":
			var q := _len / 4.0
			_track(0.0, q, width)
			_lay_logs(8.0, q - 4.0)
			_pool(q, q, width)
			_flowers_field(q * 2.0, q, width)
			_wall(q * 3.0, width)
	_banner(0.2, "START", Color("#7fb6e8"), 0.0)
	var finish_y := 6.0 if event_id == "fly" else 0.0
	if event_id == "mixed":
		finish_y = _wall_h
	_banner(_len if event_id != "mixed" else _len / 4.0 * 3.0 + 1.0, "FINISH", Color("#f2a7c3"), finish_y)
	_scatter(width)


func _track(from: float, length: float, width: float) -> void:
	_box(Vector3(width, 1.3, length), Vector3(0, -0.6, -from - length * 0.5), DIRT, 0.0)
	for i in range(1, 4):
		var x := (i - 2.0) * Tune.RACE.LANE_W
		_box(Vector3(0.07, 0.11, length), Vector3(x, 0.01, -from - length * 0.5), Color.WHITE, 0.0)
	for side in [-1, 1]:
		for z in range(int(from), int(from + length), 3):
			_box(Vector3(0.12, 0.7, 0.12), Vector3(side * (width * 0.5 + 0.4), 0.35, -z), WOOD, 1.5)
		_box(Vector3(0.08, 0.08, length), Vector3(side * (width * 0.5 + 0.4), 0.6, -from - length * 0.5), WOOD, 1.5)


func _lay_logs(from: float, to: float) -> void:
	var s := from
	while s < to:
		_logs.append(s)
		for lane in 4:
			var lg := _cyl(0.16, Tune.RACE.LANE_W * 0.7, Vector3(_lane_x(lane), 0.16, -s), WOOD)
			lg.rotation.z = PI / 2.0
		s += _rng.randf_range(11.0, 16.0)


func _pool(from: float, length: float, width: float) -> void:
	var w := PlaneMesh.new()
	w.size = Vector2(length, width)   # turned below so the ripples flow along the course
	var water := MeshInstance3D.new()
	water.mesh = w
	water.rotation.y = -PI / 2.0
	water.material_override = Look.flow_water()
	Look.param(water, "uv_len", length)
	water.position = Vector3(0, -0.08, -from - length * 0.5)
	add_child(water)
	_box(Vector3(width, 0.1, length), Vector3(0, -1.2, -from - length * 0.5), Color("#3f7fbf"), 0.0)
	for side in [-1, 1]:
		_box(Vector3(1.2, 0.45, length), Vector3(side * (width * 0.5 + 0.6), 0.1, -from - length * 0.5), Color("#cfe0a0"), 1.5)
	# Lane ropes of red and white floats.
	for i in range(1, 4):
		var x := (i - 2.0) * Tune.RACE.LANE_W
		var z := from
		var k := 0
		while z < from + length:
			_sphere(0.09, Vector3(x, 0.02, -z), Color("#e8665f") if k % 2 == 0 else Color.WHITE, 0.0)
			z += 0.8
			k += 1
	# Lily pads along the edges.
	for n in int(length / 4.0):
		var side := -1 if n % 2 == 0 else 1
		_cyl(_rng.randf_range(0.25, 0.45), 0.04, Vector3(side * (width * 0.5 - 0.3), 0.0, -from - _rng.randf() * length), Color("#6fbf6a"), 1.0)


func _cliffs(width: float) -> void:
	# Take off from one cliff, land on another; a meadow and a lake far below.
	_box(Vector3(width + 4.0, 6.0, 14.0), Vector3(0, 3.0, 7.0), ROCK)
	_box(Vector3(width + 4.0, 0.3, 14.0), Vector3(0, 6.1, 7.0), GRASS, 1.5)
	_box(Vector3(width + 4.0, 6.0, 16.0), Vector3(0, 3.0, -_len - 8.0), ROCK)
	_box(Vector3(width + 4.0, 0.3, 16.0), Vector3(0, 6.1, -_len - 8.0), GRASS, 1.5)
	var lake := PlaneMesh.new()
	lake.size = Vector2(26.0, _len * 0.6)
	var water := MeshInstance3D.new()
	water.mesh = lake
	water.material_override = Look.water()
	water.position = Vector3(-4.0, 0.03, -_len * 0.5)
	add_child(water)
	# Rings to fly through, and clouds.
	var z := 12.0
	while z < _len - 6.0:
		for lane in 4:
			var ring := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = 0.75
			t.outer_radius = 0.92
			ring.mesh = t
			ring.material_override = Look.flat(Color("#ffd166"), 1.5)
			ring.rotation.x = PI / 2.0
			ring.position = _spot(z, lane) + Vector3(0, 0.6, 0)
			add_child(ring)
		_rings.append(z)
		z += 15.0
	for n in 14:
		var c := Vector3(_rng.randf_range(-30, 30), _rng.randf_range(9, 16), -_rng.randf() * _len)
		if absf(c.x) < 7.0:
			c.x += 14.0 * signf(c.x + 0.01)
		for k in 3:
			_sphere(_rng.randf_range(0.9, 1.6), c + Vector3(k * 1.3 - 1.3, _rng.randf() * 0.4, 0), Color.WHITE, 0.0)


func _pitch(width: float) -> void:
	_box(Vector3(width, 1.3, _len + 14.0), Vector3(0, -0.62, -_len * 0.5 - 6.0), Color("#7fcf73"), 0.0)
	for i in range(0, 5):
		var x := (i - 2.0) * Tune.RACE.LANE_W
		_box(Vector3(0.08, 0.08, _len + 6.0), Vector3(x, 0.02, -_len * 0.5 - 2.0), Color.WHITE, 0.0)
	# Mowing stripes.
	var z := 0.0
	var k := 0
	while z < _len:
		if k % 2 == 0:
			_box(Vector3(width, 0.065, 5.0), Vector3(0, 0.0, -z - 2.5), Color("#8ad87d"), 0.0)
		z += 5.0
		k += 1
	# A goal at the end of every lane.
	for lane in 4:
		var x := _lane_x(lane)
		var gz := -_len - REACH - 0.6
		for side in [-1, 1]:
			_cyl(0.07, 1.6, Vector3(x + side * 0.95, 0.8, gz), Color.WHITE, 1.5)
		var bar := _cyl(0.07, 1.9, Vector3(x, 1.6, gz), Color.WHITE, 1.5)
		bar.rotation.z = PI / 2.0
		var net := _box(Vector3(1.9, 1.6, 1.2), Vector3(x, 0.8, gz - 0.6), Color(1, 1, 1), 0.0)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 1, 1, 0.25)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		net.material_override = m


func _flowers_field(from: float, length: float, width: float) -> void:
	_box(Vector3(width, 1.3, length), Vector3(0, -0.61, -from - length * 0.5), Color("#7fcf73"), 0.0)
	for n in int(length * 1.2):
		var p := Vector3(_rng.randf_range(-width * 0.5, width * 0.5), 0.0, -from - _rng.randf() * length)
		_sphere(0.12, p + Vector3(0, 0.25, 0), [Color("#f7a1c4"), Color("#fff3a6"), Color.WHITE, Color("#b9a6f2")][n % 4], 1.0)
	for lane in 4:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.75
		t.outer_radius = 0.92
		ring.mesh = t
		ring.material_override = Look.flat(Color("#ffd166"), 1.5)
		ring.rotation.x = PI / 2.0
		ring.position = _spot(from + length * 0.5, lane) + Vector3(0, 0.6, 0)
		add_child(ring)
	_rings.append(from + length * 0.5)


func _wall(at: float, width: float) -> void:
	var q := _len / 4.0
	_wall_h = q * WALL_RATIO
	_box(Vector3(width + 2.0, _wall_h, 6.0), Vector3(0, _wall_h * 0.5, -at - 3.0), ROCK)
	_box(Vector3(width + 2.0, 0.25, 6.0), Vector3(0, _wall_h + 0.1, -at - 3.0), GRASS, 1.5)
	# Handholds.
	for n in int(_wall_h * 6.0):
		_sphere(0.12, Vector3(_rng.randf_range(-width * 0.5, width * 0.5), _rng.randf() * _wall_h, -at + 0.05), Color("#b98a64"), 1.0)


func _banner(s: float, text: String, color: Color, y: float) -> void:
	var half := Tune.RACE.LANE_W * 2.0 + 0.8
	var z := -s
	if event_id == "mixed" and text == "FINISH":
		z = -s - 1.6
	for side in [-1, 1]:
		_cyl(0.12, 3.4, Vector3(side * half, y + 1.7, z), Color("#f6f1e6"))
	_box(Vector3(half * 2.0 + 0.4, 0.7, 0.15), Vector3(0, y + 3.2, z), color)
	var l := Label3D.new()
	l.text = text
	l.font_size = 140
	l.pixel_size = 0.004
	l.outline_size = 24
	l.position = Vector3(0, y + 3.2, z + 0.1)
	add_child(l)
	if text == "FINISH":
		# A checkered line on the ground.
		for i in 16:
			var x := -half + (i + 0.5) * half * 2.0 / 16.0
			_box(Vector3(half * 2.0 / 16.0, 0.03, 0.3), Vector3(x, y + 0.04, z), Color.WHITE if i % 2 == 0 else Color("#333333"), 0.0)


## Trees, rocks and flowers along both sides.
func _scatter(width: float) -> void:
	var props := ["apple_tree", "pine_tree", "little_pine", "rock", "flowers", "flowers", "peach_tree"]
	var z := -4.0
	while z < _len + 12.0:
		for side in [-1, 1]:
			var x: float = side * (width * 0.5 + _rng.randf_range(2.5, 9.0))
			if side > 0:   # the camera's side: past it, so nothing stands between it and the racers
				x = maxf(x, 11.5 + _rng.randf_range(0.0, 3.0))
			var y := 0.0
			if event_id == "fly" and (z < 0.0 or z > _len):
				y = 6.2
			_prop(props[_rng.randi() % props.size()], Vector3(x, y, -z), _rng.randf_range(0.8, 1.2))
		z += _rng.randf_range(3.5, 7.0)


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

	_title = Label.new()
	_title.text = "%s %s %s cup · Race %d of 5" % [lv.icon, lv.label, ev.label, tier + 1]
	if lv.has("rival"):
		_title.text = "%s %s's rival race (%s) · Race %d of 5" % [lv.icon, lv.rival, ev.label, tier + 1]
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_outline_color", Color.WHITE)
	_title.add_theme_constant_override("outline_size", 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_root.add_child(_title)

	# How far along everyone is.
	_strip = Control.new()
	_strip.size = Vector2(520, 26)
	_strip.draw.connect(_draw_strip)
	_root.add_child(_strip)

	var sp := PanelContainer.new()
	_standings_panel = sp
	_standings = Label.new()
	_standings.add_theme_font_size_override("font_size", 18)
	sp.add_child(_standings)
	_root.add_child(sp)

	_big = Label.new()
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.add_theme_font_size_override("font_size", 96)
	_big.add_theme_color_override("font_color", Color("#ffd166"))
	_big.add_theme_color_override("font_outline_color", Color("#3a2a10"))
	_big.add_theme_constant_override("outline_size", 18)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_big)

	# The boost button: hold it (or Space). Its fill is the boost bar.
	_boost = Button.new()
	_boost.text = "💨 Hold to boost" + Screen.key_hint("Space")
	_boost.add_theme_font_size_override("font_size", 24)
	_boost.size = Vector2(340, 80)
	_boost.clip_text = true
	_boost.focus_mode = Control.FOCUS_NONE
	Screen.multi_touch(_boost)   # (one finger boosting, another jumping)
	_boost.visible = false
	_root.add_child(_boost)
	_boost_bar = ProgressBar.new()
	_boost_bar.show_percentage = false
	_boost_bar.position = Vector2(14, 60)
	_boost_bar.size = Vector2(312, 12)
	_boost_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#7fdc7a")
	fill.set_corner_radius_all(6)
	_boost_bar.add_theme_stylebox_override("fill", fill)
	_boost.add_child(_boost_bar)

	# ⬆: jump (Run), ring dash (Fly), oomph (Power). Up arrow or W too.
	_act = Button.new()
	_act.add_theme_font_size_override("font_size", 22)
	_act.size = Vector2(220, 80)
	_act.clip_text = true
	_act.focus_mode = Control.FOCUS_NONE
	Screen.multi_touch(_act)
	_act.visible = false
	_act.button_down.connect(func(): _act_queued = true)
	_root.add_child(_act)
	_cue = Label.new()
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cue.add_theme_font_size_override("font_size", 46)
	_cue.add_theme_color_override("font_outline_color", Color("#3a2a10"))
	_cue.add_theme_constant_override("outline_size", 12)
	_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cue)

	# Before the start: who's racing, and Go.
	_start_panel = _panel()
	var col: VBoxContainer = _start_panel.get_child(0)
	var info := Label.new()
	var rivals := []
	for r in _racers:
		if not r.player:
			rivals.append(r.data.name)
	# (Playing by touch, the how-to names the buttons instead of the keys.)
	var t := Screen.touch
	info.text = "%s\n%s vs %s\n%s to boost. Empty the bar and you'll be winded!" % [
		ev.about, player.name, ", ".join(rivals), "Hold the 💨 button" if t else "Hold Space (or the 💨 button)"]
	var tip: String = {"run": "%s to jump each log, or you'll trip!" % ("Tap 🦘" if t else "Press ↑ (or 🦘)"),
		"swim": "%s on the beat as the button pulses. Strokes in a row glide farther!" % ("Tap 🌊" if t else "Press ↑"),
		"fly": "Every ring gives a burst of speed. %s right as you fly through for a bigger one!" % ("Tap 💫" if t else "Press ↑"),
		"power": "Your Power sets how far each shove goes. %s just as you reach the ball for extra oomph!" % ("Tap 💪" if t else "Press ↑"),
		"mixed": "%s to jump the logs, stroke on the beat, and dash through the ring." % ("Tap the button" if t else "Press ↑")}.get(event_id, "")
	if tip != "":
		info.text += "\n" + tip
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	row.add_child(_button("🏁 Start!", _start))
	row.add_child(_button("🏡 Back", func(): done.emit({})))

	_result_panel = _panel()
	_result_panel.visible = false
	var rcol: VBoxContainer = _result_panel.get_child(0)
	_result_text = Label.new()
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_text.add_theme_font_size_override("font_size", 20)
	rcol.add_child(_result_text)
	_result_buttons = HFlowContainer.new()
	_result_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_result_buttons.add_theme_constant_override("h_separation", 12)
	_result_buttons.add_theme_constant_override("v_separation", 8)
	rcol.add_child(_result_buttons)


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	p.add_child(col)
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
	_standings_panel.position = Vector2(m, m)
	var st := Rect2(_standings_panel.position, _standings_panel.size)
	var tw := minf(600.0, sz.x - 2.0 * m)
	_title.size = Vector2(tw, 0.0)
	var tx := (sz.x - tw) * 0.5
	var ty := 10.0
	if tx < st.end.x + m:   # no room beside the standings: below them
		ty = st.end.y + 6.0
	_title.position = Vector2(tx, ty)
	_strip.size = Vector2(minf(520.0, sz.x - 2.0 * m), 26.0)
	_strip.position = Vector2((sz.x - _strip.size.x) * 0.5, ty + _title.size.y + 4.0)
	_big.size = Vector2(sz.x, 120.0)
	_big.position = Vector2(0.0, sz.y * 0.5 - 120.0)
	_cue.size = Vector2(sz.x - 2.0 * m, 70.0)
	_cue.position = Vector2(m, sz.y * 0.5 + 20.0)
	# Boost (and ⬆ beside it): big buttons along the bottom, thumb-sized on phones.
	var aw := minf(220.0, (sz.x - 3.0 * m) * 0.4)
	var bw := minf(340.0, sz.x - 2.0 * m - ((aw + m) if _act.visible else 0.0))
	var by := sz.y - m - 80.0
	_act.size = Vector2(aw, 80.0)
	_act.position = Vector2(sz.x - m - aw, by)
	var bx := (sz.x - bw) * 0.5
	if _act.visible:
		bx = minf(bx, _act.position.x - m - bw)
	_boost.size = Vector2(bw, 80.0)
	_boost.position = Vector2(bx, by)
	_boost_bar.size = Vector2(bw - 28.0, 12.0)
	for p: PanelContainer in [_start_panel, _result_panel]:
		var pw := minf(680.0, sz.x - 2.0 * m)
		p.size = Vector2(pw, 0.0)
		p.position = Vector2((sz.x - pw) * 0.5, sz.y - 2.0 * m - p.size.y)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(160, 50)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _start() -> void:
	if _state != "ready":
		return
	_start_panel.visible = false
	_state = "count"
	_count = 3.0
	for r in _racers:
		r.node.mode = "stand"


func start_now() -> void:   # testing
	_start()


func _update_ui() -> void:
	var order := _racers.duplicate()
	order.sort_custom(func(a, b):
		if a.place >= 0 or b.place >= 0:
			return (a.place if a.place >= 0 else 99) < (b.place if b.place >= 0 else 99)
		return a.pos > b.pos)
	var lines := []
	for i in order.size():
		var r: Dictionary = order[i]
		lines.append("%d. %s%s" % [i + 1, r.data.name, "  ◀ you" if r.player else ""])
	_standings.text = "\n".join(lines)
	var me: Dictionary = _racers.filter(func(x): return x.player)[0]
	_boost_bar.value = 100.0 * me.stamina / me.bar
	var fill: StyleBoxFlat = _boost_bar.get_theme_stylebox("fill")
	fill.bg_color = Color("#f2a7a7") if me.winded else (Color("#ffd166") if me.boosting else Color("#7fdc7a"))
	_boost.text = "😮‍💨 Winded… wait for the bar" if me.winded else "💨 Hold to boost" + Screen.key_hint("Space")
	var act := ""
	if _state == "racing" and me.place < 0:
		match _leg_at(me.pos):
			"run": act = "🦘 Jump" + Screen.key_hint("↑")
			"fly": act = "💫 Ring dash" + Screen.key_hint("↑")
			"swim": act = "🌊 Stroke" + Screen.key_hint("↑") + (" ×%d" % me.streak if me.streak >= 2 else "")
			"power": act = "💪 Oomph!" + Screen.key_hint("↑") if event_id == "power" else ""
	_act.visible = act != ""
	if _leg_at(me.pos) != "swim":
		_act.self_modulate = Color.WHITE
	_act.text = act
	Screen.fit_text(_boost, 24)
	Screen.fit_text(_act, 22)
	_strip.queue_redraw()


func _draw_strip() -> void:
	var w := _strip.size.x
	_strip.draw_rect(Rect2(0, 10, w, 6), Color(0, 0, 0, 0.35))
	_strip.draw_rect(Rect2(w - 3, 2, 3, 22), Color.WHITE)
	for r in _racers:
		var x := w * clampf(r.pos / _len, 0.0, 1.0)
		var rad := 9.0 if r.player else 7.0
		_strip.draw_circle(Vector2(x, 13), rad + 2.0, Color.WHITE if r.player else Color("#333333"))
		_strip.draw_circle(Vector2(x, 13), rad, Color(r.data.color))
