class_name Colosseum
extends Node3D
## 🏛️ The Colosseum: bonking (the prototype's Bonk Ring).
## Two dinos stand on a round mat and clash head to head; the harder bonk
## pushes the meeting point toward the other's edge. Pushed to the edge, a
## dino teeters, and it's out if it loses the next clash too. Bonking uses
## stamina: out of it, a dino pushes on softly or takes a power nap (yours:
## tap 💤 or Space to curl up, then mash to refill). A tier is five bouts in a
## row against Tune.COLOSSEUM.LINEUP (Bramble last); lose once and the run
## ends. Stamina carries over between bouts. Settings: Tune.COLOSSEUM.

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
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var auto := false             # testing: naps when worn out and mashes for you
var _auto_t := 0.0

# UI
var _root: Control
var _title: Label
var _status: Label
var _cards: Array = []        # per fighter: {name, stats, bar, tag}
var _go: Button
var _back: Button
var _nap: Button
var _nap_bar: ProgressBar
var _panels: Array[PanelContainer] = []   # the two fighters' cards
var _bottom: PanelContainer               # what's happening, and the buttons

const HALF := 0.62            # meters from a dino's middle to its nose (they meet nose to nose)
const C := Tune.COLOSSEUM


func setup(d: DinoData, t: int, theme: Theme) -> void:
	player = d
	tier = t
	_rng.randomize()
	_build_arena()
	_build_ui(theme)
	_load_bout(0)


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
	var power := maxf(1.0, float(d.stats.get("power", 0))) * fp
	var stam := maxf(1.0, float(d.stats.get("stamina", 0))) * fs
	return {"data": d, "player": is_player, "side": side, "power": power, "max": stam, "stamina": stam,
		"tired": false, "napping": 0, "nap_req": false, "mashed": 0, "streak": 0, "big": false,
		"when_tired": "push" if is_player else C.LINEUP[bout][2], "node": null, "goal": 0.0}


func _load_bout(b: int, note := "") -> void:
	_token += 1
	bout = b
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
	_place(0.5, 0.5, true)
	var t: Dictionary = C.TIERS[tier]
	_title.text = "🏛️ Colosseum · %s %s tier · Bout %d of 5" % [t.icon, t.label, b + 1]
	_say("%s vs %s (%s). Bonk them out of the ring! 🤼%s" % [player.name, rd.name, C.LINEUP[b][3], note])
	_next = ""
	_go.text = "🤼 Start bout"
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
	_f = [_fighter(player, true, -1, true, care), _fighter(_f[1].data, false, 1, true, 0.0)]
	_f[0].node = nodes[0]
	_f[1].node = nodes[1]
	_apply_carry()
	_contact = 0.0
	_running = true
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
	var force := pow(maxf(0.0, f.power), C.POWER_EFFECT) * (1.0 + _rng.randf_range(-1.0, 1.0) * C.VARIANCE)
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
		_draw_cards()
		# Wind up (step back), then charge in.
		_place(0.0 if L.napping else 0.55, 0.0 if R.napping else 0.55)
		if not await _wait(tok, C.WIND_UP):
			return
		for f in _f:
			if f.napping == 0:
				f.node.mode = "push"
		_place(0.0, 0.0)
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
		for f in _f:
			if f.napping == 0:
				f.node.lunge = 1.6 if f.big else 1.0
		_shake = 0.35 if (L.big or R.big) else 0.18
		Sfx.play("oomph" if (L.big or R.big) else "bonk", _rng.randf_range(0.9, 1.1))
		_place(0.0, 0.0)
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
			f.node.teeter = not ring_out and _pushed_back(f) >= 1.0
		if not await _wait(tok, C.IMPACT):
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
				f.stamina -= C.STAMINA_PER_BONK * f.power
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
		_draw_cards()
		if not await _wait(tok, C.SETTLE):
			return
	_finish(L if _contact >= 0.0 else R, "time")


func _finish(winner: Dictionary, how: String) -> void:
	_running = false
	_nap.visible = false
	var loser: Dictionary = _f[1] if winner == _f[0] else _f[0]
	for f in _f:
		f.node.teeter = false
		f.node.winded = false
	winner.node.mode = "cheer"
	winner.node.show_heart(true)
	var lines := []
	if how == "out":
		# The loser slides over the edge and tumbles off.
		loser.node.mode = "stand"
		loser.node.trip = 1.0
		loser.goal = loser.side * (C.RING_R + 1.0)
		var tw: Tween = loser.node.create_tween()
		tw.tween_interval(0.25)
		tw.tween_property(loser.node, "position:y", -0.6, 0.35).set_ease(Tween.EASE_IN)
		lines.append(("🏆 %s nudged the sleepy %s right out of the ring!" if loser.napping > 0 else "🏆 %s bonked %s right out of the ring!") % [winner.data.name, loser.data.name])
	else:
		loser.node.mode = "stand"
		lines.append("⏱️ Time! %s wins by holding more of the ring." % winner.data.name)
	var won: bool = winner.player
	Sfx.play("cheer" if won else "pop")
	# What your dino gets.
	var pe: int = C.POWER_EXP + (C.WIN_POWER_EXP if won else 0)
	Game.train(player, "power", pe)
	Game.train(player, "stamina", C.STAMINA_EXP)
	var coins := roundi(float(C.TIERS[tier].coins[bout]) * (1.0 if won else C.LOSS_COINS) * player.coins_mult())
	Game.add_coins(coins)
	lines.append("Exp: Power +%d, Stamina +%d · 🪙 +%d" % [pe, C.STAMINA_EXP, coins])
	var t: Dictionary = C.TIERS[tier]
	if not won:
		lines.append("%s gave it a good go!%s" % [player.name, " The %s run ends at bout %d." % [t.label, bout + 1] if bout > 0 else ""])
		_next = "restart"
		_go.text = "🔁 Try the tier again"
	else:
		var key := "colosseum_" + tier_id(tier)
		var first_clear := bout == 4 and int(player.cups.get(key, 0)) < 5
		player.cups[key] = maxi(int(player.cups.get(key, 0)), bout + 1)
		if bout < 4:
			_carry = minf(1.0, _f[0].stamina / maxf(1.0, _f[0].max) + C.BOUT_REFILL)
			_next = "next"
			_go.text = "➡️ Next bout (%d of 5)" % (bout + 2)
			lines.append("Next up: %s! (%s gets some stamina back.)" % [C.LINEUP[bout + 1][0], player.name])
		else:
			_next = "restart"
			_go.text = "🔁 Run the tier again"
			lines.append("🎉 %s cleared the %s %s tier!" % [player.name, t.icon, t.label])
			if first_clear:
				lines.append(_give_prize(C.PRIZES.get(t.id, {})))
				if tier + 1 < C.TIERS.size():
					var nt: Dictionary = C.TIERS[tier + 1]
					lines.append("🔓 The %s %s tier is open!" % [nt.icon, nt.label])
	Game.save_game()
	print("bout over: %s won (%s), contact %d" % [winner.data.name, how, roundi(_contact)])
	_say("\n".join(lines.filter(func(x): return x != "")))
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

func _nap_tap() -> void:
	if not _running:
		return
	var f: Dictionary = _f[0]
	if f.napping > 0:
		var room: float = C.MASH_PER_CLASH - f.mashed * C.MASH_REFILL
		if room > 1e-6 and f.stamina < f.max:
			f.mashed += 1
			f.stamina = minf(f.max, f.stamina + f.max * minf(C.MASH_REFILL, room))
			f.node.lunge = 0.3
			Sfx.play("pop", 1.4)
	elif not f.nap_req and f.stamina < f.max:
		f.nap_req = true
	_draw_cards()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE and _running:
		_nap_tap()
		get_viewport().set_input_as_handled()


# ---- Moving and showing ----

## Puts both dinos where they meet (nose to nose), each standing `gap` m back.
func _place(gap_l: float, gap_r: float, snap := false) -> void:
	var cx: float = _contact / C.EDGE * C.RING_R
	_f[0].goal = cx - HALF - gap_l
	_f[1].goal = cx + HALF + gap_r
	if snap:
		for f in _f:
			f.node.position = Vector3(f.goal, 0.26, 0)


func _process(delta: float) -> void:
	if _root:
		_layout()
		_cam.fov = Screen.fov(42.0)
	for f in _f:
		if f.node and is_instance_valid(f.node):
			f.node.position.x = lerpf(f.node.position.x, f.goal, minf(1.0, delta * 10.0))
	# The camera watches the meeting point, with a little shake on a bonk.
	_shake = maxf(0.0, _shake - delta)
	var cx: float = _contact / C.EDGE * C.RING_R * 0.5
	var jiggle := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.25
	_cam.look_at_from_position(Vector3(cx, 3.6, 9.5) + jiggle, Vector3(cx, 0.7, 0))
	if auto and _running and _f[0].napping > 0:
		_auto_t -= delta
		if _auto_t <= 0.0:
			_auto_t = 0.09
			_nap_tap()
	if _nap.visible:
		var f: Dictionary = _f[0]
		_nap_bar.value = 100.0 * f.stamina / maxf(1.0, f.max)
		_nap.text = ("💤 Mash to rest!" + ("" if Screen.touch else " (tap or Space)") if f.mashed * C.MASH_REFILL < C.MASH_PER_CLASH - 1e-6 else "💤 Deep breaths… (wait for the next clash)") if f.napping > 0 \
			else ("💤 Curling up for a nap…" if f.nap_req else ("💤 Power nap (out of stamina!)" if f.tired else "💤 Power nap" + Screen.key_hint("Space")))
		Screen.fit_text(_nap, 20)


func _say(text: String) -> void:
	_status.text = text


func _draw_cards() -> void:
	for i in _f.size():
		var f: Dictionary = _f[i]
		var c: Dictionary = _cards[i]
		c.name.text = f.data.name + ("  (you)" if f.player else "")
		c.stats.text = "💪 Power %d · ⏳ Stamina %d" % [roundi(f.power), roundi(f.max)]
		c.bar.value = 100.0 * f.stamina / maxf(1.0, f.max)
		c.tag.text = "💤 Taking a power nap" if f.napping > 0 else ("😮‍💨 Worn out: bonking softly" if f.tired else ("" if f.player else C.LINEUP[bout][3]))


# ---- Building the arena ----

func _build_arena() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_energy = Look.light(1.05)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 300.0
	add_child(_cam)
	_cam.make_current()
	# Sand floor, and the round clay mat with a white rim.
	_cyl(22.0, 0.4, Vector3(0, -0.2, 0), Color("#ecd9a8"), 0.0)
	_cyl(C.RING_R + 0.18, 0.22, Vector3(0, 0.08, 0), Color("#f7f1e3"))
	_cyl(C.RING_R, 0.26, Vector3(0, 0.12, 0), Color("#d9876a"), 0.0)
	_cyl(C.RING_R * 0.12, 0.27, Vector3(0, 0.125, 0), Color("#f2b38f"), 0.0)   # the middle mark
	# Stepped stone stands round the back, with dinos watching, and arches on top.
	var rows := 5
	var segs := 30
	for row in rows:
		var r := 11.0 + row * 1.5
		var y := 0.55 + row * 1.0
		for i in segs:
			var a := lerpf(-1.9, 1.9, (i + 0.5) / segs)
			var w := r * (3.8 / segs) * 1.04
			var b := _box(Vector3(w, 1.0, 1.5), Vector3(sin(a) * r, y - 0.5 + 0.5, -cos(a) * r), Color("#e2d6bd") if row % 2 == 0 else Color("#cfc0a1"), 1.5)
			b.rotation.y = -a
			if row < rows - 1 and _rng.randf() < 0.45:   # someone watching
				var crowd := [Color("#80a8a0"), Color("#dea3b9"), Color("#d9c070"), Color("#9a86c2"), Color("#7797c9"), Color("#d69a66")]
				var cr := r + 0.1
				_sphere(0.32, Vector3(sin(a) * cr, y + 0.35, -cos(a) * cr), crowd[_rng.randi() % crowd.size()], 1.5)
	var top_r := 11.0 + rows * 1.5 + 0.2
	var top_y := 0.55 + rows * 1.0
	for i in 16:
		var a := lerpf(-1.85, 1.85, i / 15.0)
		_cyl(0.32, 3.2, Vector3(sin(a) * top_r, top_y + 1.6, -cos(a) * top_r), Color("#f3ecdc"), 1.5)
		if i < 15:
			var a2 := lerpf(-1.85, 1.85, (i + 0.5) / 15.0)
			var lin := _box(Vector3(top_r * 3.7 / 15.0 * 1.05, 0.45, 0.7), Vector3(sin(a2) * top_r, top_y + 3.3, -cos(a2) * top_r), Color("#f3ecdc"), 1.5)
			lin.rotation.y = -a2
			if i % 3 == 1:   # a banner hanging between the columns
				var flag := _box(Vector3(0.7, 1.4, 0.05), Vector3(sin(a2) * (top_r - 0.4), top_y + 2.4, -cos(a2) * (top_r - 0.4)), [Color("#e8665f"), Color("#7fb6e8"), Color("#ffd166")][i % 3], 1.2)
				flag.rotation.y = -a2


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
	c.radial_segments = 48
	return _mesh(c, pos, color, line)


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

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_outline_color", Color.WHITE)
	_title.add_theme_constant_override("outline_size", 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_root.add_child(_title)

	# A card for each fighter: name, stats, stamina bar, what it's up to.
	for i in 2:
		var p := PanelContainer.new()
		_panels.append(p)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		p.add_child(col)
		var nm := Label.new()
		nm.add_theme_font_size_override("font_size", 20)
		nm.clip_text = true
		col.add_child(nm)
		var st := Label.new()
		st.add_theme_font_size_override("font_size", 14)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(st)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 14)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#7fdc7a")
		fill.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("fill", fill)
		col.add_child(bar)
		var tag := Label.new()
		tag.add_theme_font_size_override("font_size", 13)
		tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tag.add_theme_color_override("font_color", Color("#7a6a7a"))
		col.add_child(tag)
		_root.add_child(p)
		_cards.append({"name": nm, "stats": st, "bar": bar, "tag": tag})

	# Along the bottom: what's happening, and the buttons.
	var panel := PanelContainer.new()
	_bottom = panel
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	col.add_child(_status)
	_nap = Button.new()
	_nap.add_theme_font_size_override("font_size", 20)
	_nap.custom_minimum_size = Vector2(420, 58)
	_nap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_nap.clip_text = true
	_nap.focus_mode = Control.FOCUS_NONE
	Screen.multi_touch(_nap)   # (mash it with two fingers)
	_nap.visible = false
	_nap.button_down.connect(_nap_tap)
	_nap_bar = ProgressBar.new()
	_nap_bar.show_percentage = false
	_nap_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nap_bar.position = Vector2(14, 44)
	_nap_bar.size = Vector2(392, 8)
	_nap.add_child(_nap_bar)
	col.add_child(_nap)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	col.add_child(row)
	_go = _button("🤼 Start bout", _start_bout)
	row.add_child(_go)
	_back = _button("🏡 Back to the garden", func(): done.emit())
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
	_nap_bar.size = Vector2(_nap.custom_minimum_size.x - 28.0, 8.0)
	_bottom.size = Vector2(bw, 0.0)
	_bottom.position = Vector2((sz.x - bw) * 0.5, sz.y - 2.0 * m - _bottom.size.y)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(180, 50)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func start_now() -> void:   # testing
	_start_bout()
