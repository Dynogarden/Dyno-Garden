class_name Colosseum
extends Node3D
## 🏛️ The Colosseum: bonking (the prototype's Bonk Ring).
## Two dinos stand on a round dock in a koi pond and clash head to head; the harder bonk
## pushes the meeting point toward the other's edge. Pushed to the edge, a
## dino teeters, and it's out if it loses the next clash too: it lands on the
## dock's lower ring, never in the water. Bonking uses
## stamina: out of it, a dino pushes on softly or takes a power nap (yours:
## tap 💤 or Space to curl up, then mash to refill). A tier is five bouts in a
## row against Tune.COLOSSEUM.LINEUP (Bramble last); lose once and the run
## ends. Stamina carries over between bouts. Settings: Tune.COLOSSEUM.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

signal done

var player: DinoData
var tier := 0
var bout := 0
var _carry := 1.0
var _f: Array = []            # the two fighters: [you (left), the rival (right)]
var _contact := 0.0           # where they meet: -EDGE (your edge) … +EDGE (theirs)
var _token := 0               # changes when a bout is stopped
var _running := false
var _next := ""               # after a bout: "next" bout, "restart" the tier, or "" (start)
var _cam: Camera3D
var _cam_x := 0.0
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var auto := false             # testing: naps when worn out and mashes for you
var _auto_t := 0.0

# UI
var _root: Control
var _title: Label
var _status: Label
var _crowd: Crowd
var _cards: Array = []        # per fighter: {name, stats, bar, tag}
var _go: Button
var _back: Button
var _nap: Button
var _faces: Portraits
var _panels: Array[PanelContainer] = []   # the two fighters' cards
var _bottom: HudParts.Sheet               # what's happening, and the buttons

const C := Tune.COLOSSEUM
const B := Tune.BONK
const MAT_Y := 0.26           # the top of the dock…
const LOW_Y := -0.16          # …and its lower ring, where a dino out of the ring lands (tools/bake_arena.gd)


func setup(d: DinoData, t: int, theme: Theme) -> void:
	Music.play("colosseum")
	Screen.place("colosseum")
	player = d
	tier = t
	_rng.randomize()
	_build_arena()
	_build_ui(theme)
	_load_bout(0)
	_f[0].node.warm()
	_pow(Vector3(0, 1, 0), false, true)
	Look.keep(self)
	WarmUp.seen("bout")


static func tier_id(t: int) -> String:
	return C.TIERS[t].id


## Bouts this dino has won in a row at best in this tier (5 = cleared).
static func best(d: DinoData, t: int) -> int:
	return int(d.cups.get("colosseum_" + tier_id(t), 0))


static func tier_open(d: DinoData, t: int) -> bool:
	return t == 0 or best(d, t - 1) >= 5


# ---- Who's in the ring ----

func _rival(b: int) -> DinoData:
	var r: Array = C.LINEUP[b]
	var scale: float = C.TIERS[tier].scales[b]
	var d: DinoData
	if r[0] == "Bramble":   # himself: a baby in the Beginner tier, grown after
		d = Cups.bramble(tier == 0)
	else:
		d = DinoData.new()
		d.name = r[0]
		d.color = Tune.COLORS[r[1]].hex
		if d.color == player.color:
			d.color = Tune.COLORS["orange" if r[1] != "orange" else "blue"].hex
		# Nub-winged blobs at Beginner, triceratops at the Champion tier, a mix between.
		d.species = "blob" if tier == 0 else ("triceratops" if tier == C.TIERS.size() - 1 else ["blob", "triceratops"][b % 2])
	for s in Tune.STATS:
		d.stats[s] = int(scale)
	d.stats.stamina = int(round(scale * (1.15 if r[2] == "nap" else 1.0)))
	d.stats.fly = mini(d.stats.fly, 20)
	return d


func _care() -> float:
	var avg := (player.fullness + player.rest + player.affection) / 300.0
	return clampf((avg - 0.5) * 2.0, -1.0, 1.0)


func _fighter(d: DinoData, is_player: bool, side: int, roll_form: bool, care: float) -> Dictionary:
	var roll := func(spread: float) -> float:
		if not roll_form:
			return 1.0
		return 1.0 + spread * clampf(_rng.randf_range(-1.0, 1.0) + care * Tune.RACE.CARE_SHIFT, -1.0, 1.0)
	var fp: float = roll.call(C.FORM_POWER)
	var fs: float = roll.call(C.FORM_STAMINA)
	var power := float(d.stats.get("power", 0)) * fp
	var stam := (float(d.stats.get("stamina", 0)) + C.SOFT) * fs
	return {"data": d, "player": is_player, "side": side, "power": power, "max": stam, "stamina": stam,
		"tired": false, "napping": 0, "nap_req": false, "mashed": 0, "streak": 0, "big": false,
		"when_tired": "push" if is_player else C.LINEUP[bout][2], "node": null, "far": {}, "slide": null}


func _load_bout(b: int, note := "") -> void:
	_token += 1
	bout = b
	if _crowd:
		_crowd.excited = Tune.CROWD.IDLE
	_contact = 0.0
	if b == 0:
		_carry = 1.0
	for f in _f:
		f.node.queue_free()
	_f = []
	var rd := _rival(b)
	_f = [_fighter(player, true, -1, false, 0.0), _fighter(rd, false, 1, false, 0.0)]
	_apply_carry()
	for f in _f:
		var n := Racer.new()
		add_child(n)
		n.setup(f.data)
		n.rotation.y = PI * 0.5 * -f.side   # facing each other
		f.node = n
		f.far = _reaches(n)
	for f in _f:   # (both measured first: where one stands counts the other)
		f.node.position = Vector3(_place_of(f), MAT_Y, 0)
	var t: Dictionary = C.TIERS[tier]
	_title.text = "%s tier · bout %d of 5" % [t.label, b + 1]
	_say("%s vs %s (%s). Bonk them down to the lower deck! 🤼%s" % [player.name, rd.name, C.LINEUP[b][3], note])
	_next = ""
	_go.text = "Start bout"
	_go.disabled = false
	_back.disabled = false
	_draw_cards()


## Your dino's stamina carries over from the bout before.
func _apply_carry() -> void:
	if bout > 0:
		_f[0].stamina = _f[0].max * _carry


# ---- Running a bout ----

func _start_bout() -> void:
	if _running:
		return
	if _next == "next":
		_load_bout(bout + 1)
		return
	if _next == "restart":
		_load_bout(0)
		return
	if player.rest <= Tune.SLEEPY_AT:
		_say("%s is too sleepy to bonk. Let it nap first. 💤" % player.name)
		Sfx.play("no")
		return
	if player.fullness < C.MIN_FULLNESS:
		_say("%s is too hungry to bonk. Feed it first. 🍎" % player.name)
		Sfx.play("no")
		return
	var care := _care()
	player.change("rest", -C.REST_COST)
	player.change("fullness", -C.FULLNESS_COST)
	# Fresh form for both (a good or bad day), keeping the nodes.
	var nodes := [_f[0].node, _f[1].node]
	var fars := [_f[0].far, _f[1].far]
	_f = [_fighter(player, true, -1, true, care), _fighter(_f[1].data, false, 1, true, 0.0)]
	for i in 2:
		_f[i].node = nodes[i]
		_f[i].far = fars[i]
	_apply_carry()
	_contact = 0.0
	_running = true
	Game.save_game()
	Game.hold_saves = true   # (saving mid-bout makes phones stutter)
	_go.disabled = true
	_back.disabled = true
	_nap.visible = true
	_draw_cards()
	_token += 1
	_run_bout(_token)


func _wait(tok: int, s: float) -> bool:
	await get_tree().create_timer(s).timeout
	return tok == _token and is_inside_tree()


## How far a fighter has been pushed toward its own edge, 0 (middle) to 1.
func _pushed_back(f: Dictionary) -> float:
	return maxf(0.0, (_contact if f.side > 0 else -_contact) / C.EDGE)


func _force(f: Dictionary) -> float:
	f.big = false
	if f.napping > 0:
		return 0.0
	var force := pow(f.power + C.SOFT, C.POWER_EFFECT) * (1.0 + _rng.randf_range(-1.0, 1.0) * C.VARIANCE)
	var chance: float = C.BIG_BONK_CHANCE * (C.BEHIND_MULT if _pushed_back(f) > C.BEHIND_AT else 1.0)
	if _rng.randf() < chance:
		f.big = true
		force *= C.BIG_BONK
	if f.tired:
		force *= C.TIRED_FORCE
	return force


func _run_bout(tok: int) -> void:
	var L: Dictionary = _f[0]
	var R: Dictionary = _f[1]
	_say("Bow to each other… and bonk! 🤼")
	for f in _f:
		f.node.bow()
	if not await _wait(tok, 0.7):
		return
	for clash in C.MAX_CLASHES:
		# Your dino: 💤 tapped → curls up; napping → naps on while you kept
		# mashing last clash, wakes once you stopped (or it's full).
		if L.napping > 0 and (L.mashed == 0 or L.stamina >= L.max):
			L.napping = 0
			L.tired = L.stamina <= 0.0
			_say("☀️ %s wakes up from the power nap%s!" % [L.data.name, ", fully refreshed" if L.stamina >= L.max else ""])
		L.mashed = 0
		if auto and L.tired:
			L.nap_req = true
		if L.nap_req and L.napping == 0:
			L.napping = 1
			L.tired = false
			_say("%s curls up for a power nap… 💤 Mash to rest!" % L.data.name)
		L.nap_req = false
		for f in _f:
			f.node.mode = "nap" if f.napping > 0 else "stand"
		_make_nap_room()
		_draw_cards()
		# Wind up: a step back with the head reared, then charge in and swing.
		for f in _f:
			if f.napping == 0:
				f.node.wind_up()
				var edge := _pushed_back(f) >= 1.0   # (no room to step back)
				_slide(f, _place_of(f) + (0.0 if edge else f.side * C.STEP_BACK), 0.25)
		if not await _wait(tok, C.WIND_UP):
			return
		# Where the heads meet: in the middle, or at a napping dino's side.
		var meet := _middle()
		for f in _f:
			if f.napping > 0:
				meet = _place_of(f) - f.side * f.far.nap
		for f in _f:
			if f.napping == 0 and not (L.napping > 0 and R.napping > 0):
				f.node.mode = "run"
				f.node.bonk(C.CHARGE)
				_slide(f, meet + f.side * f.far.bonk, C.CHARGE, Tween.EASE_IN)
		if not await _wait(tok, C.CHARGE):
			return

		# BONK: the harder bonker pushes the meeting point toward the other's
		# edge; whoever's on a run of clash wins bonks a bit harder.
		var fl := _force(L) * (1.0 + C.MOMENTUM * mini(L.streak, C.MOMENTUM_MAX))
		var fr := _force(R) * (1.0 + C.MOMENTUM * mini(R.streak, C.MOMENTUM_MAX))
		var shift := 0.0
		if fl == 0.0 and fr == 0.0:
			shift = 0.0
		elif fl == 0.0:
			shift = -C.PUSH * C.NAP_NUDGE * (C.TIRED_NUDGE if R.tired else 1.0)
		elif fr == 0.0:
			shift = C.PUSH * C.NAP_NUDGE * (C.TIRED_NUDGE if L.tired else 1.0)
		else:
			shift = C.PUSH * (fl - fr) / (fl + fr)
		shift = clampf(shift, -C.MAX_SHIFT, C.MAX_SHIFT)
		if shift != 0.0:
			var w: Dictionary = L if shift > 0.0 else R
			w.streak += 1
			(R if w == L else L).streak = 0
		var ring_out := absf(_contact) >= C.EDGE and signf(shift) == signf(_contact) and shift != 0.0
		_contact = clampf(_contact + shift, -C.EDGE, C.EDGE)
		var pusher: Dictionary = L if shift >= 0.0 else R
		var pushed: Dictionary = R if pusher == L else L
		var snoozing: bool = L.napping > 0 and R.napping > 0
		var big: bool = L.big or R.big
		if not snoozing:
			_shake = 0.35 if big else 0.18
			_crowd.stir(0.9 if big else 0.4)
			Sfx.play("oomph" if big else "bonk", _rng.randf_range(0.9, 1.1))
			_pow(Vector3(meet, MAT_Y + 0.75 * minf(L.node.size(), R.node.size()), 0.35), big)
		var napper = L if L.napping > 0 else (R if R.napping > 0 else null)
		if fl == 0.0 and fr == 0.0:
			_say("Both of them are snoozing in the middle of the ring… 💤")
		elif napper != null:
			_say(("%s wearily nudges the snoozing %s… not much oomph left. 😮‍💨" if pusher.tired else "%s gently nudges the snoozing %s toward the edge…") % [pusher.data.name, napper.data.name])
		elif ring_out:
			_say("%s gives one last push…" % pusher.data.name)
		elif _pushed_back(pushed) >= 1.0:
			_say("%s is teetering on the very edge! 😬" % pushed.data.name)
		elif pusher.big:
			_say("💥 %s lands a big bonk!" % pusher.data.name)
		elif absf(shift) < 12.0:
			_say("Head to head! Neither one budges.")
		elif pusher.streak >= 3:
			_say("🔥 %s is on a roll!" % pusher.data.name)
		elif _pushed_back(pushed) > 0.7:
			_say("%s is getting close to the edge! 😬" % pushed.data.name)
		else:
			_say("%s pushes %s back!" % [pusher.data.name, pushed.data.name])
		for f in _f:
			f.node.teeter = false
			if f.napping == 0:
				f.node.mode = "stand"
		# A tiny freeze as it lands, then the loser flies back.
		if not await _wait(tok, B.STOP):
			return
		if not snoozing:
			_send_back(pusher, pushed, shift, ring_out)
		if not await _wait(tok, C.IMPACT - B.STOP):
			return
		if ring_out:
			_finish(pusher, "out")
			return

		# Stamina: each bonk uses some. Out of it? Push on softly, or nap.
		for f in _f:
			if f.napping > 0 and f.player:
				if f.stamina > 0.0:
					f.tired = false   # (your nap's stamina comes from mashing)
			elif f.napping > 0:
				f.stamina = minf(f.max, f.stamina + f.max * C.NAP_REFILL)
				f.tired = false
				f.napping -= 1
				if f.napping == 0:
					_say("☀️ %s wakes up from the power nap, refreshed!" % f.data.name)
			elif not f.tired:
				f.stamina -= C.STAMINA_PER_BONK * (float(C.TIERS[tier].scales[bout]) + C.SOFT)
				if f.stamina <= 0.0:
					f.stamina = 0.0
					if f.when_tired == "nap":
						f.napping = C.NAP_CLASHES
						_say("%s is out of stamina and curls up for a quick power nap… 💤" % f.data.name)
					else:
						f.tired = true
						_say(("%s is out of stamina, but pushes on! 😮‍💨 (Tap 💤 Power nap to rest.)" if f.player else "%s is out of stamina, but pushes on! 😮‍💨") % f.data.name)
		for f in _f:
			f.node.mode = "nap" if f.napping > 0 else "stand"
			f.node.winded = f.tired
			f.node.teeter = f.napping == 0 and _pushed_back(f) >= 1.0
		_make_nap_room()
		_draw_cards()
		if not await _wait(tok, C.SETTLE):
			return
	_finish(L if _contact >= 0.0 else R, "time")


func _finish(winner: Dictionary, how: String) -> void:
	_crowd.excited = 1.0 if winner.player else 0.5
	_running = false
	Game.hold_saves = false
	_nap.visible = false
	var loser: Dictionary = _f[1] if winner == _f[0] else _f[0]
	for f in _f:
		f.node.teeter = false
		f.node.winded = false
	winner.node.mode = "cheer"
	winner.node.manner = Cups.manner(winner.data)
	winner.node.strike("won")
	winner.node.show_heart(true)
	var lines := []
	if how == "out":
		# (The loser has landed on the lower ring, seeing stars.)
		loser.node.dazed = 2.5
		lines.append(("%s nudged the sleepy %s down to the lower deck!" if loser.napping > 0 else "%s bonked %s down to the lower deck!") % [winner.data.name, loser.data.name])
	else:
		loser.node.mode = "stand"
		lines.append("Time! %s wins by holding more of the ring." % winner.data.name)
	var won: bool = winner.player
	Sfx.play("cheer" if won else "pop")
	Music.sting("win" if won and bout == 4 else ("well_done" if won else "next_time"))
	# What your dino gets.
	var pe: int = C.POWER_EXP + (C.WIN_POWER_EXP if won else 0)
	Game.train(player, "power", pe)
	Game.train(player, "stamina", C.STAMINA_EXP)
	Game.live(player, "bout")
	var coins := roundi(float(C.TIERS[tier].coins[bout]) * (1.0 if won else C.LOSS_COINS) * player.coins_mult())
	Game.add_coins(coins)
	lines.append({"tags": [["coins", "+%d" % coins, Ui.hot(Ui.LEMON)], HudParts.exp_tag("power", pe), HudParts.exp_tag("stamina", C.STAMINA_EXP)]})
	var t: Dictionary = C.TIERS[tier]
	if not won:
		lines.append("%s gave it a good go!%s" % [player.name, " The %s run ends at bout %d." % [t.label, bout + 1] if bout > 0 else ""])
		_next = "restart"
		_go.text = "Try again"
	else:
		var key := "colosseum_" + tier_id(tier)
		var first_clear := bout == 4 and int(player.cups.get(key, 0)) < 5
		player.cups[key] = maxi(int(player.cups.get(key, 0)), bout + 1)
		if bout < 4:
			_carry = minf(1.0, _f[0].stamina / maxf(1.0, _f[0].max) + C.BOUT_REFILL)
			_next = "next"
			_go.text = "Bout %d of 5" % (bout + 2)
			lines.append("Next up: %s! (%s gets some stamina back.)" % [C.LINEUP[bout + 1][0], player.name])
		else:
			_next = "restart"
			_go.text = "Run it again"
			lines.append({"news": "🎉 %s cleared the %s %s tier!" % [player.name, t.icon, t.label]})
			if first_clear:
				lines.append({"news": _give_prize(C.PRIZES.get(t.id, {}))})
			var coat := Cups.give_jacket(key)
			if coat != "":
				lines.append({"news": coat})
			if first_clear:
				if tier + 1 < C.TIERS.size():
					var nt: Dictionary = C.TIERS[tier + 1]
					lines.append({"news": "The %s %s tier is open!" % [nt.icon, nt.label]})
	Game.save_game()
	print("bout over: %s won (%s), contact %d" % [winner.data.name, how, roundi(_contact)])
	_say("")
	_bottom.head(("Tier cleared!" if bout == 4 else "You win!") if won else "%s wins" % winner.data.name, Ui.hot(Ui.LEMON if won else Ui.PURPLE), _faces.of(player))
	_bottom.fill(lines)
	_go.disabled = false
	_back.disabled = false
	_draw_cards()


func _give_prize(p: Dictionary) -> String:
	var bits := []
	if p.has("egg"):
		var egg := Eggs.roll(p.egg)
		var went := Game.add_egg_anywhere(egg)
		if went == Game.garden_id:
			bits.append("🎁 Prize: %s! It's waiting in the garden. 🥚" % Eggs.describe(egg))
		elif went != "":
			var g: Dictionary = Tune.GARDENS[went]
			bits.append("🎁 Prize: %s! This garden is full, so it's waiting in %s %s. 🥚" % [Eggs.describe(egg), g.icon, g.label])
		else:
			var worth := Eggs.price(egg)
			Game.add_coins(worth)
			bits.append("🎁 Prize: %s, but every garden is full, so you got 🪙 %d instead." % [Eggs.describe(egg), worth])
	for fid in p.get("fruit", {}):
		Game.add_fruit(fid, p.fruit[fid])
		bits.append("🎁 %d %s in the basket!" % [p.fruit[fid], Tune.FRUITS[fid].plural])
	return "\n".join(bits)


# ---- Your power nap: tap to curl up, then mash to refill ----

func _exit_tree() -> void:
	Game.hold_saves = false


func _nap_tap() -> void:
	if not _running:
		return
	var f: Dictionary = _f[0]
	if f.napping > 0:
		var room: float = C.MASH_PER_CLASH - f.mashed * C.MASH_REFILL
		if room > 1e-6 and f.stamina < f.max:
			f.mashed += 1
			f.stamina = minf(f.max, f.stamina + f.max * minf(C.MASH_REFILL, room))
			f.node.lunge = 0.3   # (a little wriggle)
			Sfx.play("pop", 1.4)
	elif not f.nap_req and f.stamina < f.max:
		f.nap_req = true
	_draw_cards()


## Esc: back between bouts; during one it asks for a second press.
var _esc_at := -9999

func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if not _back.disabled or Time.get_ticks_msec() - _esc_at < 2500:
		Sfx.play("close")
		done.emit()
	else:
		_esc_at = Time.get_ticks_msec()
		_say("Press Esc again to leave the bout.")
		Sfx.play("tap")


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE and _running:
		_nap_tap()
		get_viewport().set_input_as_handled()


# ---- Moving and showing ----

## How far a fighter reaches in front of its middle (m): standing, with its
## head swung down for a bonk, and napping. They meet with these, so they
## touch but never stand inside each other.
func _reaches(n: Racer) -> Dictionary:
	return {"stand": n.reach(), "bonk": n.reach(B.DOWN, B.DOWN_LEAN), "nap": n.reach(B.NAP_DROOP, 0.22)}


## Where they meet on the mat (m from the middle). Pushed all the way, a
## dino stands with its heels right at the edge.
func _middle() -> float:
	var f: Dictionary = _f[1] if _contact >= 0.0 else _f[0]
	return _contact / C.EDGE * maxf(0.5, C.RING_R - C.HEELS - f.far.stand - C.GAP)


## Where a fighter stands between clashes.
func _place_of(f: Dictionary) -> float:
	return _middle() + f.side * ((f.far.nap if f.napping > 0 else f.far.stand) + C.GAP)


## A dino curling up scoots back a bit: its hanging head needs the room.
func _make_nap_room() -> void:
	for f in _f:
		if f.napping > 0:
			_slide(f, _place_of(f), 0.25)


func _slide(f: Dictionary, x: float, secs: float, ease_how := Tween.EASE_OUT, wait := 0.0) -> void:
	if f.slide:
		f.slide.kill()
	f.slide = f.node.create_tween()
	if wait > 0.0:
		f.slide.tween_interval(wait)
	f.slide.tween_property(f.node, "position:x", x, secs).set_trans(Tween.TRANS_QUAD).set_ease(ease_how)


## After the hit: the one pushed is knocked off its feet and back (out of the
## ring, if that was the last push); the other keeps its head down a moment,
## then steps up. An even clash bounces both back a little.
func _send_back(pusher: Dictionary, pushed: Dictionary, shift: float, out: bool) -> void:
	var even: bool = absf(shift) < 12.0 and pushed.napping == 0 and not out
	var hard := clampf(absf(shift) / C.MAX_SHIFT + (0.35 if pusher.big else 0.0), 0.0, 1.35)
	if out:
		hard = 1.6
	if pushed.napping > 0 and not out:   # snoozing: it just slides
		_slide(pushed, _place_of(pushed), 0.4)
	else:
		_knock(pushed, hard, out)
	if even:
		_knock(pusher, 0.0, false)
	else:
		_slide(pusher, _place_of(pusher), 0.3, Tween.EASE_IN_OUT, B.HOLD)


func _knock(f: Dictionary, hard: float, out: bool) -> void:
	var secs := Racer.knock_time(hard)
	f.node.mode = "stand"
	f.node.knock(hard)
	var x: float = f.side * (C.RING_R + C.OUT_PAST) if out else _place_of(f) + f.side * C.KNOCK_PAST * hard
	if not out:   # (never knocked off the mat before it's really out)
		x = f.side * minf(absf(x), C.RING_R - C.HEELS + 0.15) if signf(x) == f.side else x
	_slide(f, x, secs)
	var tw: Tween = f.node.create_tween()
	if out:
		tw.tween_property(f.node, "position:y", LOW_Y, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		tw.tween_interval(secs)
	tw.tween_callback(func(): _dust(Vector3(x, (LOW_Y if out else MAT_Y) + 0.05, 0), 4 + int(hard * 4.0)))


## The hit itself: a 💥 pops where the heads meet (bigger for a big bonk).
func _pow(at: Vector3, big: bool, ghost := false) -> void:   # (ghost: all but invisible, so the first real one is ready)
	var l := Label3D.new()
	l.text = "💥"
	l.font_size = 96
	l.pixel_size = 0.0085 if big else 0.0065
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 0
	l.position = at
	l.scale = Vector3.ONE * 0.3
	if ghost:
		l.modulate.a = 0.01
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.15, 0.09).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.12)
	tw.tween_property(l, "modulate:a", 0.0, 0.16)
	tw.tween_callback(l.queue_free)


## Little puffs of dust where someone lands.
func _dust(at: Vector3, n: int) -> void:
	for i in n:
		var p := _sphere(0.15, at, Color("#fff3da"), 1.2)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * (i + randf() * 0.6) / n
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "position", at + Vector3(cos(a) * 0.85, randf_range(0.1, 0.3), sin(a) * 0.6), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector3.ONE * 0.05, 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.chain().tween_callback(p.queue_free)


func _process(delta: float) -> void:
	if _root:
		_layout()
		_cam.fov = Screen.fov(42.0)
	# The camera watches the meeting point, with a little shake on a bonk.
	_shake = maxf(0.0, _shake - delta)
	if _f.size() == 2:
		_cam_x = lerpf(_cam_x, (_f[0].node.position.x + _f[1].node.position.x) * 0.5, minf(1.0, delta * 5.0))
	var cx := _cam_x
	var jiggle := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.25
	_cam.look_at_from_position(Vector3(cx, 3.6, 9.5) + jiggle, Vector3(cx, 0.7, 0))
	if auto and _running and _f[0].napping > 0:
		_auto_t -= delta
		if _auto_t <= 0.0:
			_auto_t = 0.09
			_nap_tap()
	if _nap.visible:
		var f: Dictionary = _f[0]
		Ui.set_meter(_nap, f.stamina / maxf(1.0, f.max), Ui.hot(Ui.PURPLE) if f.napping > 0 else (Ui.hot(Ui.PINK) if f.tired else Ui.hot(Ui.MINT)))
		_nap.text = ("Mash to rest!" if f.mashed * C.MASH_REFILL < C.MASH_PER_CLASH - 1e-6 else "Deep breaths…") if f.napping > 0 \
			else ("Curling up…" if f.nap_req else ("Out of puff! Nap" if f.tired else "Power nap" + Screen.key_hint("Space")))
		Screen.fit_text(_nap, 20)


func _say(text: String) -> void:
	_status.text = text
	_status.visible = text != ""
	_bottom.head("", Color.WHITE)
	_bottom.fill([])


func _draw_cards() -> void:
	for i in _f.size():
		var f: Dictionary = _f[i]
		var c: Dictionary = _cards[i]
		c.name.text = f.data.name
		c.stats.text = "Power %d · Stamina %d" % [roundi(f.power), maxi(0, roundi(f.max - C.SOFT))]
		c.bar.value = f.stamina / maxf(1.0, f.max)
		c.bar.color = Ui.PINK if f.tired else (Ui.PURPLE if f.napping > 0 else Ui.MINT)
		c.face.show_face(_faces.of(f.data), Color(f.data.color))
		c.tag.text = "Taking a power nap 💤" if f.napping > 0 else ("Worn out: bonking softly" if f.tired else ("" if f.player else C.LINEUP[bout][3]))


# ---- Building the arena ----

func _build_arena() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = Look.light(0.88)
	sun.light_color = Color("#fff6e8")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL   # (one drawing of the shadows, not four)
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 300.0
	add_child(_cam)
	_cam.make_current()
	# The dock in its koi pond, ready-made (tools/bake_arena.gd): a few big pieces, so phones draw it in no time.
	var pond: Node3D = Look.file("res://models/arena/pond.scn").instantiate()
	add_child(pond)
	var lit := Look.flat(Color("#ffd27a"))
	lit.set_shader_parameter("emit", 0.9)
	for q in [["Set", Look.scenery(0.0)], ["Lawn", Lawn.look()], ["Glow", lit]]:
		var mi: MeshInstance3D = pond.get_node(q[0])
		mi.material_override = q[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water(pond)
	_koi(pond)
	_plants(pond)
	var seats: Array = pond.get_meta("seats").filter(func(s): return s.sure or _rng.randf() < Tune.CROWD.COLOSSEUM)
	_crowd = Crowd.new()
	add_child(_crowd)
	_crowd.fill(seats.map(func(s): return s.duplicate()), Cups.family(player))
	_crowd.excited = Tune.CROWD.IDLE
	_crowd.watch(Vector3(0, 0.8, 0))


func _water(pond: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pond_water.gdshader")
	m.set_shader_parameter("shore_map", pond.get_meta("shore"))
	m.set_shader_parameter("ripples", load("res://models/raceway/ripples.png"))
	var box: Rect2 = pond.get_meta("map")
	m.set_shader_parameter("map_box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
	var flat := PlaneMesh.new()
	flat.size = Vector2(70, 50)
	var w := MeshInstance3D.new()
	w.mesh = flat
	w.material_override = m
	w.position.y = pond.get_meta("water_y")
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)


## The trees and bushes behind: the gardens' own models, one batch for each kind.
func _plants(pond: Node3D) -> void:
	var all: Dictionary = pond.get_meta("plants")
	for kind: String in all:
		add_child(Look.grove(kind, all[kind], C.BLOSSOM.get(kind, "")))


## The koi: one batch, each swimming round its own oval (shaders/koi.gdshader).
func _koi(pond: Node3D) -> void:
	var model: MeshInstance3D = pond.get_node("Koi")
	var K: Array = C.KOI
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true   # (all white: see Crowd.fill)
	mm.mesh = model.mesh
	mm.instance_count = K.size()
	for i in K.size():
		var q: Array = K[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * q[4]), Vector3(q[0], float(pond.get_meta("water_y")) + 0.02, q[1])))
		mm.set_instance_custom_data(i, Color(q[2], q[3], _rng.randf(), C.KOI_SPEED / (TAU * (absf(q[2]) + q[3]) * 0.5) * signf(q[5])))
		mm.set_instance_color(i, Color.WHITE)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/koi.gdshader")
	var fish := MultiMeshInstance3D.new()
	fish.multimesh = mm
	fish.material_override = m
	fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fish.custom_aabb = AABB(Vector3(-14, -2, -12), Vector3(28, 3, 26))
	add_child(fish)
	model.queue_free()


func _mesh(m: Mesh, pos: Vector3, color: Color, line := 2.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Look.flat(color, line)
	mi.position = pos
	add_child(mi)
	return mi


func _sphere(r: float, pos: Vector3, color: Color, line := 2.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return _mesh(s, pos, color, line)


# ---- The screen ----

func _build_ui(theme: Theme) -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = theme
	ui.add_child(_root)

	_faces = Portraits.new()
	add_child(_faces)
	_title = Ui.heading("", 20)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_root.add_child(_title)

	# A card for each fighter: name, stats, stamina bar, what it's up to.
	for i in 2:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Ui.shell(9, 8))
		_panels.append(p)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		p.add_child(line)
		var face := Face.new()
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		line.add_child(face)
		line.add_child(col)
		if i == 1:   # (faces on the outside)
			line.move_child(face, 1)
		var nm := Ui.words("", 17, Color.WHITE)
		nm.clip_text = true
		col.add_child(nm)
		var st := Ui.note("", 14, Color("#d9d0e6"))
		col.add_child(st)
		var bar := HudParts.Bar.new(Ui.MINT, 18.0, "", true)
		col.add_child(bar)
		var tag := Ui.note("", 14, Ui.hot(Ui.LEMON))
		col.add_child(tag)
		_root.add_child(p)
		_cards.append({"name": nm, "stats": st, "bar": bar, "tag": tag, "face": face})

	# Along the bottom: what's happening, and the buttons.
	var panel := HudParts.Sheet.new()
	_bottom = panel
	panel.head("", Color.WHITE)
	panel.fill([])
	var col := panel.col
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	col.add_child(_status)
	col.move_child(_status, 0)
	_nap = Ui.meter_button(20)   # (it's its own gauge: your stamina)
	_nap.custom_minimum_size = Vector2(420, 64)
	_nap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Screen.multi_touch(_nap)   # (mash it with two fingers)
	_nap.visible = false
	_nap.button_down.connect(_nap_tap)
	col.add_child(_nap)
	var row := panel.buttons
	col.move_child(row, -1)
	_go = Ui.confirm(_button("Start bout", _start_bout))
	row.add_child(_go)
	_back = _button("Back", func(): done.emit())
	row.add_child(_back)
	_root.add_child(panel)


## Puts the ring screen's parts where they fit (every frame): the title
## at the top, a card for each fighter in the top corners (narrower on
## narrow screens), and what's happening with the buttons along the bottom.
func _layout() -> void:
	var sz := Screen.size()
	var m: float = Tune.SCREEN.MARGIN
	var tw := minf(640.0, sz.x - 2.0 * m)
	_title.size = Vector2(tw, 0.0)
	_title.position = Vector2((sz.x - tw) * 0.5, 10.0)
	var cw := minf(300.0, (sz.x - 3.0 * m) * 0.5)
	for i in _panels.size():
		var p := _panels[i]
		p.size = Vector2(cw, 0.0)
		p.position = Vector2(m if i == 0 else sz.x - m - cw, _title.position.y + _title.size.y + 6.0)
	var bw := minf(720.0, sz.x - 2.0 * m)
	_nap.custom_minimum_size.x = minf(420.0, bw - 28.0)
	_bottom.size = Vector2(bw, 0.0)
	_bottom.position = Vector2((sz.x - bw) * 0.5, sz.y - 2.0 * m - _bottom.size.y)


func _button(text: String, cb: Callable) -> Button:
	var b := Ui.pill(text, Ui.BLUE if text.begins_with("Back") else Ui.MINT, 18)
	b.custom_minimum_size = Vector2(150, 56)
	b.pressed.connect(cb)
	return b


func start_now() -> void:   # testing
	_start_bout()


## A fighter's face in a round frame.
class Face extends Control:
	var _pic: Texture2D
	var _color := Color.WHITE

	func _init() -> void:
		custom_minimum_size = Vector2(54, 54)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_face(pic: Texture2D, color: Color) -> void:
		_pic = pic
		_color = Ui.pale(color)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(size * 0.5 + Vector2(0, 3))
		draw_circle(Vector2.ZERO, 25.0, _color, true, -1.0, true)
		if _pic:
			HudParts.face(self, _pic, 25.0, 57.0)
