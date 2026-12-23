class_name Minigame
extends Node3D
## Garden minigames (Tune.MINIGAMES): 45 seconds of quick play right in the
## garden, one per stat. You steer your dino: hold a finger (or point the
## mouse) where it should go, and it heads there, or on a computer steer with
## WASD or the arrow keys. Hold Boost (Space, or the button) to go faster
## while the stamina bar lasts; empty it and the dino's worn out until it
## fills up again. Its stat sets how fast it goes;
## your steering sets the score. Grabbing things quickly one after another
## builds a combo (x2, x3, x4). The score gives exp in the game's stat (and
## some Stamina) and coins; each game keeps today's best and the best ever
## (Game.minigames), and beating today's best pays a bonus.
##   star     ⭐ Star Dash (Run): stars pop up on the lawn; grab them before they fade.
##   fish     🐟 Fish Catch (Swim): fish dart about the water; swim after them.
##   balloon  🎈 Balloon Pop (Fly): fly over the garden popping balloons; keep clear of ⛈️.
##   boulder  🪨 Boulder Bash (Power): boulders roll in at the 🧺; bash them away.
## Started from the 🎮 Games tray (hud); the garden hands it the pointer
## while it runs. Test: --game=star [--auto] (--auto steers by itself).

var game := ""
var dino: Dino
var garden: Node
var score := 0
var combo := 1
var left := 0.0
var _count := 0.0             # the countdown before it starts
var _over := false
var _job := 0
var _target := Vector3.ZERO
var _steer := false           # a finger or the mouse is down
var _boost: Button            # hold it (or Space); it's its own gauge
var _stamina := 1.0           # seconds of boost left…
var _full := 1.0              # …of this many
var _boosting := false
var _tired := false
var _puff_t := 0.0
var _by_keys := false         # steered with the keys last: the mouse has to really move (or click) to take over
var _nudged := 0.0
var _auto := false
var _things: Array = []       # {"node", "kind", "age", "life", "vel", "gold", "hits", "cool"}
var _spawn_t := 0.0
var _last_grab := -99.0
var _clock := 0.0
var _speed := 4.0
var _dizzy := 0.0
var _basket: Label3D
var _side := 0                # which side of the river it plays on (stars, boulders)
var _ui: CanvasLayer
var _bar: PanelContainer
var _bar_text: Label
var _big: Label
var _results: PanelContainer
var _res_title: Label
var _res_body: Label


## Starts a game for d (if it's up to it). Returns the game, or null.
static func begin(g: Node, d: Dino, id: String) -> Minigame:
	if g.minigame or g.race:
		return null
	var info: Dictionary = Tune.MINIGAMES.GAMES[id]
	if not d._ready_to_train("play %s" % info.label):
		return null
	g.hud.close_tray()
	if g.focus:
		g.zoom_out()
	g.home_view()
	var m := Minigame.new()
	m.name = "Minigame"
	g.add_child(m)
	m._setup(g, d, id)
	return m


func _setup(g: Node, d: Dino, id: String) -> void:
	garden = g
	dino = d
	game = id
	garden.minigame = self
	garden.hud.visible = false
	_auto = "--auto" in OS.get_cmdline_user_args()
	_build_ui()
	_restart()


func _restart() -> void:
	var M: Dictionary = Tune.MINIGAMES
	_clear_things()
	score = 0
	combo = 1
	left = float(M.SECONDS)
	_count = float(M.COUNTDOWN)
	_over = false
	_dizzy = 0.0
	_spawn_t = 0.6
	_results.visible = false
	_bar.visible = true
	_job = dino._start_job("minigame")
	dino._wade_goal = 0.0
	dino._lift_goal = 0.0
	var stat := String(M.GAMES[game].stat)
	_speed = lerpf(M.SPEED[0], M.SPEED[1], clampf(float(dino.data.stats.get(stat, 0)) / float(M.STAT_FULL), 0.0, 1.0))
	if game == "boulder":   # (strength is its thing: it moves at a middling pace)
		_speed = lerpf(M.SPEED[0], M.SPEED[1], 0.45)
	var B: Dictionary = M.BOOST
	_full = clampf(Tune.RACE.HOLD_SECONDS * float(dino.data.stats.get("stamina", 0)) / maxf(1.0, float(dino.data.stats.get(stat, 0))), B.MIN_S, B.MAX_S)
	_stamina = _full
	_boosting = false
	_tired = false
	_boost.visible = true
	_side = GardenMap.side(dino.position)
	match game:
		"fish":   # straight into the water
			var w := _water_spot(GardenMap.pond_center(), 0.0, 2.0)
			dino.position = Vector3(w.x, 0, w.z)
			dino._wade_goal = 1.0
			Sfx.play("splash")
		"balloon":
			dino._lift_goal = float(M.FLY_HEIGHT)
			dino._flap = 1.0
		"boulder":
			var mid := _lawn_spot(Vector3(0, 0, 2), 0.0, 4.0)
			_basket = _emoji("🧺", 150)
			_basket.position = mid + Vector3(0, 0.8, 0)
			add_child(_basket)
			if dino.position.distance_to(mid) > 2.5:
				dino.position = mid + Vector3(1.2, 0, 1.0)
	if not GardenMap.in_water(dino.position) or game == "fish":
		dino.position.y = garden.ground_height(dino.position)
	_target = dino.position


func _exit_tree() -> void:
	if garden and garden.minigame == self:
		garden.minigame = null


# ---- Each frame ----

func _process(delta: float) -> void:
	_layout()
	if is_instance_valid(dino):
		_follow(delta)
	if _over:
		return
	if not is_instance_valid(dino) or not dino._alive(_job):
		_quit()   # (something else took the dino: carried off, cocooned...)
		return
	_keep_pose()
	if _count > 0.0:
		var before := ceili(_count)
		_count -= delta
		_big.text = str(ceili(_count)) if _count > 0.0 else "Go!"
		if ceili(_count) != before:
			Sfx.play("go" if _count <= 0.0 else "beep")
		_big.visible = true
		_bar_text.text = "%s %s · %s" % [_info().icon, _info().label,
			("hold where %s should go!" if Screen.touch else "steer %s with WASD or the mouse!") % dino.data.name]
		return
	if _count > -0.8:   # ("Go!" stays up a moment)
		_count -= delta
		_big.visible = _count > -0.8
	_clock += delta
	left -= delta
	_dizzy = maxf(0.0, _dizzy - delta)
	if _auto:
		_auto_steer()
	_touch_steer()
	_key_steer()
	_spend(delta)
	_move_dino(delta)
	_spawn(delta)
	_update_things(delta)
	_bar_text.text = "%s  0:%02d   %d pts%s" % [_info().icon, ceili(maxf(left, 0.0)), score,
		("   ×%d combo!" % combo) if combo > 1 else ""]
	_esc_t = maxf(0.0, _esc_t - delta)
	if _esc_t > 0.0:
		_bar_text.text = "Esc again to stop"
	if left <= 0.0:
		_finish()


## The camera follows the dino (phones only see the middle of the garden from
## the usual view), a little closer and more from above (Tune.MINIGAMES.CAMERA).
func _follow(delta: float) -> void:
	var c: Array = Tune.MINIGAMES.CAMERA[game]
	var at := Vector3(dino.position.x, 0, dino.position.z - 0.5)
	if _basket:   # (boulder bash: between the dino and the basket it guards)
		at = (at + _flat3(_basket.position)) * 0.5
	var k := minf(1.0, delta * 2.0)
	garden._target = garden._target.lerp(at, k)
	garden._dist = lerpf(garden._dist, float(Tune.CAMERA.DISTANCE) * float(c[0]), k)
	garden._pitch = lerpf(garden._pitch, deg_to_rad(float(c[1])), k)


func _info() -> Dictionary:
	return Tune.MINIGAMES.GAMES[game]


## The dino looks the part: legs going while it moves, swimming, flying.
func _keep_pose() -> void:
	match game:
		"fish":
			dino._wade_goal = 1.0
		"balloon":
			dino._lift_goal = float(Tune.MINIGAMES.FLY_HEIGHT)
			dino._flap = maxf(dino._flap, 0.4)


func _move_dino(delta: float) -> void:
	var to := Vector3(_target.x - dino.position.x, 0, _target.z - dino.position.z)
	var dist := to.length()
	var B: Dictionary = Tune.MINIGAMES.BOOST
	var speed: float = _speed * (0.45 if _dizzy > 0.0 else 1.0) * (B.TIRED if _tired else (1.0 + B.SPEED if _boosting else 1.0))
	var moving := dist > 0.12
	dino._run_in_place = moving and game != "balloon"
	dino._speed = speed
	if not moving:
		return
	dino._face_goal = atan2(to.x, to.z)
	var step := to / dist * minf(dist, speed * delta)
	var here := dino.position
	for s in [step, Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:   # (slide along an edge)
		var p: Vector3 = here + s
		if _can_be(p):
			dino.position = p
			break
	if game != "fish" and game != "balloon":
		dino.position.y = garden.ground_height(dino.position)


## Where the dino may go in this game.
func _can_be(p: Vector3) -> bool:
	match game:
		"fish":
			return _swimmable(p, 0.3)
		"balloon":
			return GardenMap.on_lawn(p) or GardenMap.in_water(p)
		_:
			return GardenMap.on_lawn(p) and not GardenMap.in_water(p, 0.2) and not garden.blocked(p, 0.1)


## The boost bar: spent while it's boosting (and actually going somewhere),
## filling up again otherwise. Emptied, the dino droops along, puffing, until
## the bar is full.
func _spend(delta: float) -> void:
	var B: Dictionary = Tune.MINIGAMES.BOOST
	var want: bool = Input.is_physical_key_pressed(KEY_SPACE) or _boost.button_pressed or Screen.held(_boost)
	if _auto:   # (--auto paces itself; --auto=silly never lets go)
		want = "--silly" in OS.get_cmdline_user_args() or _stamina > _full * (0.25 if _boosting else 0.8)
	var going := _flat(_target).distance_to(_flat(dino.position)) > 0.12
	_boosting = want and going and not _tired and _dizzy <= 0.0
	_puff_t -= delta
	if _boosting:
		_stamina -= delta
		if _stamina <= 0.0:
			_stamina = 0.0
			_boosting = false
			_tired = true
			Sfx.play("no")
			_pop_text("Tired out!", dino.position + Vector3(0, 1.0 + dino._lift, 0), Ui.hot(Ui.PINK))
		elif _puff_t <= 0.0:   # kicking up a bit of whatever's under it
			_puff_t = 0.16
			garden.crumbs(dino.position + Vector3(0, 0.12 + dino._lift, 0), {"fish": Color("#bfeeff"), "balloon": Color.WHITE}.get(game, Color("#dff0b0")))
	else:
		_stamina = minf(_full, _stamina + delta * B.REFILL)
		if _tired:
			dino._sulk = maxf(dino._sulk, 0.2)   # (droopy tail, wobbly mouth)
			if _puff_t <= 0.0:
				_puff_t = 0.9
				_pop_text("💦", dino.position + Vector3(0, 0.7 + dino._lift, 0), Color.WHITE)
			if _stamina >= _full:
				_tired = false
				Sfx.play("pop")
	dino._dash = lerpf(dino._dash, 1.0 if _boosting else 0.0, minf(1.0, delta * 8.0))
	Ui.set_meter(_boost, _stamina / _full, Ui.hot(Ui.PINK) if _tired else (Ui.hot(Ui.LEMON) if _boosting else Ui.hot(Ui.MINT)))
	_boost.text = "Tired…" if _tired else "Boost" + Screen.key_hint("Space")
	Screen.fit_text(_boost, 20)


## Fingers: whichever one isn't on the boost button steers, in whatever
## order they came down.
func _touch_steer() -> void:
	if not Screen.touch or _boost.get_global_rect().size.x < 1.0:
		return
	for i in Screen.fingers:
		var at: Vector2 = Screen.fingers[i]
		if not _boost.get_global_rect().grow(8.0).has_point(at) and not _bar.get_global_rect().has_point(at):
			_aim(at)
			return


# ---- Steering ----

## Esc stops the game (while it's running, press it twice).
var _esc_t := 0.0

func _escape() -> void:
	if _over or _count > 0.0 or _esc_t > 0.0:
		Sfx.play("close")
		_quit()
	else:
		_esc_t = 2.5
		Sfx.play("tap")


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_escape()
		return
	if _over or not (e is InputEventMouseButton or e is InputEventMouseMotion or e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()   # (the garden doesn't pan or pick while you play)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_steer = e.pressed
		_by_keys = false
		if e.pressed:
			_aim(e.position)
	elif e is InputEventMouseMotion and (_steer or not Screen.touch):
		if _by_keys:
			_nudged += e.relative.length()
			if _nudged < 40.0:
				return
			_by_keys = false
		_aim(e.position)   # (a mouse steers just by pointing; a finger while it's down)


## WASD or the arrow keys: it goes that way on the screen for as long as
## they're down, and stops when they're let go.
func _key_steer() -> void:
	var way := Vector2.ZERO
	for k in [[KEY_W, KEY_UP, Vector2(0, 1)], [KEY_S, KEY_DOWN, Vector2(0, -1)], [KEY_A, KEY_LEFT, Vector2(-1, 0)], [KEY_D, KEY_RIGHT, Vector2(1, 0)]]:
		if Input.is_physical_key_pressed(k[0]) or Input.is_physical_key_pressed(k[1]):
			way += k[2]
	if way != Vector2.ZERO:
		_by_keys = true
		_nudged = 0.0
		way = way.normalized()
		_target = _flat3(dino.position) + (garden._cam_right() * way.x + garden._cam_forward() * way.y) * 2.0
	elif _by_keys:
		_target = _flat3(dino.position)


func _aim(screen: Vector2) -> void:
	var cam: Camera3D = garden.camera
	var h := float(Tune.MINIGAMES.FLY_HEIGHT) if game == "balloon" else 0.0
	var p = Plane(Vector3.UP, h).intersects_ray(cam.project_ray_origin(screen), cam.project_ray_normal(screen))
	if p != null:
		_target = Vector3(p.x, 0, p.z)


## --auto (testing): heads for the nearest thing worth grabbing.
func _auto_steer() -> void:
	var best: Dictionary = {}
	var bd := INF
	for t in _things:
		if t.kind == "storm" or t.get("gone", false):
			continue
		var d: float = _flat(t.node.position).distance_to(_flat(dino.position))
		if d < bd:
			bd = d
			best = t
	if not best.is_empty():
		_target = Vector3(best.node.position.x, 0, best.node.position.z)


# ---- Things to grab ----

func _spawn(delta: float) -> void:
	var M: Dictionary = Tune.MINIGAMES
	_spawn_t -= delta
	if _spawn_t > 0.0:
		return
	var G: Dictionary = M[{"star": "STAR", "fish": "FISH", "balloon": "BALLOON", "boulder": "BOULDER"}[game]]
	var every: Array = G.EVERY
	if game == "boulder":   # (they come quicker as time runs out)
		var k := 1.0 - left / float(M.SECONDS)
		every = [lerpf(G.EVERY[0], G.EVERY_END[0], k), lerpf(G.EVERY[1], G.EVERY_END[1], k)]
	_spawn_t = randf_range(every[0], every[1])
	if _things.filter(func(t): return not t.get("gone", false)).size() >= int(G.MOST):
		return
	var gold := randf() < float(M.GOLD_CHANCE)
	var t := {"age": 0.0, "gold": gold, "vel": Vector3.ZERO, "hits": 0, "cool": 0.0}
	match game:
		"star":
			var p := _lawn_spot(dino.position, G.NEAR[0], G.NEAR[1])
			t.node = _emoji("🌟" if gold else "⭐", 120 if gold else 100)
			t.node.position = p + Vector3(0, 0.55, 0)
			t.kind = "star"
			t.life = float(G.GOLD_LIFE if gold else G.LIFE)
		"fish":
			var p := _water_spot(dino.position, 1.5, 12.0)
			t.node = _emoji("🐠" if gold else "🐟", 100)
			t.node.position = p + Vector3(0, 0.1, 0)
			t.kind = "fish"
			t.life = float(G.LIFE)
			t.turn = 0.0
		"balloon":
			var storm := randf() < float(G.STORM_CHANCE)
			var p := _air_spot(dino.position, 2.0, 9.0)
			t.node = _emoji("⛈️" if storm else "🎈", 150 if storm else 110)
			if gold and not storm:
				t.node.modulate = Color(1.0, 0.86, 0.3)
			t.node.position = p + Vector3(0, float(M.FLY_HEIGHT) + 0.3, 0)
			t.kind = "storm" if storm else "balloon"
			t.gold = gold and not storm
			t.life = float(G.STORM_LIFE if storm else G.LIFE)
			t.vel = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * float(G.DRIFT)
		"boulder":
			var mid: Vector3 = _flat3(_basket.position)
			var p := _lawn_spot(mid, G.FROM[0], G.FROM[1])
			var big := randf() < float(G.BIG_CHANCE)
			var rock: Node3D = load("res://models/rock.glb").instantiate()
			Look.dress(rock, 2.5)
			var holder := Node3D.new()
			holder.add_child(rock)
			holder.scale = Vector3.ONE * float(G.BIG_SIZE if big else G.SIZE)
			holder.position = p
			t.node = holder
			t.rock = rock
			t.kind = "boulder"
			t.gold = big
			t.life = 999.0
			t.vel = (mid - p).normalized() * randf_range(G.SPEED[0], G.SPEED[1])
			t.need = 2 if big and float(dino.data.stats.get("power", 0)) < float(G.ONE_HIT_POWER) else 1
	add_child(t.node)
	t.node.scale *= 0.01   # (pops in)
	t.size = t.node.scale * 100.0
	_things.append(t)


func _update_things(delta: float) -> void:
	var M: Dictionary = Tune.MINIGAMES
	var reach := float(M.REACH)
	for t in _things.duplicate():
		var n: Node3D = t.node
		t.age += delta
		t.cool = maxf(0.0, t.cool - delta)
		if t.get("gone", false):
			continue
		n.scale = t.size * minf(1.0, t.age * 6.0)   # pop in
		var fading: float = t.life - t.age
		if fading < 1.0 and n is Label3D:   # blink before it goes
			n.visible = fmod(t.age * 8.0, 1.0) < 0.6
		if fading <= 0.0:
			_vanish(t)
			continue
		match t.kind:
			"star":
				n.position.y = 0.55 + sin(t.age * 4.0) * 0.08
				n.rotation.y = t.age * 2.0
			"fish":
				t.turn -= delta
				if t.turn <= 0.0:
					t.turn = randf_range(M.FISH.TURN[0], M.FISH.TURN[1])
					t.vel = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * float(M.FISH.GOLD_SPEED if t.gold else M.FISH.SPEED)
				var nxt: Vector3 = n.position + t.vel * delta
				if _swimmable(nxt, 0.4):
					n.position = nxt
				else:
					t.turn = 0.0
				n.position.y = 0.1 + maxf(0.0, sin(t.age * 3.0 + t.life)) * 0.35   # little leaps
			"balloon", "storm":
				var v: Vector3 = t.vel
				if t.kind == "storm":   # drifts after the dino
					v = (_flat3(dino.position) - _flat3(n.position)).normalized() * float(M.BALLOON.STORM_SPEED)
				n.position += v * delta
				n.position.y = float(M.FLY_HEIGHT) + 0.3 + sin(t.age * 2.5) * 0.15
			"boulder":
				n.position += t.vel * delta
				n.position.y = garden.ground_height(n.position)
				t.rock.rotate(t.vel.cross(Vector3.UP).normalized() * -1.0, t.vel.length() * delta / 0.5)
				if _flat(n.position).distance_to(_flat(_basket.position)) < 0.9:
					_spill(t)
					continue
		# Grabbing it.
		var d := _flat(n.position).distance_to(_flat(dino.position))
		var r := reach + (0.35 if t.kind == "boulder" and t.gold else 0.0)
		if d < r and t.cool <= 0.0:
			if t.kind == "storm":
				_zapped(t)
			elif t.kind == "boulder":
				_bash(t)
			else:
				_grab(t)


func _grab(t: Dictionary) -> void:
	var M: Dictionary = Tune.MINIGAMES
	combo = mini(combo + 1, int(M.COMBO_MOST)) if _clock - _last_grab < float(M.COMBO_S) else 1
	_last_grab = _clock
	var pts: int = (int(M.GOLD) if t.gold else 1) * combo
	score += pts
	_pop_text("+%d" % pts, t.node.position, Color(1.0, 0.85, 0.25) if t.gold else Color.WHITE)
	Sfx.play({"star": "coin", "fish": "splash", "balloon": "pop"}.get(t.kind, "pop"), 1.0 + 0.08 * (combo - 1))
	if t.kind == "fish":
		dino._nod = 1.0
	else:
		dino.hop(2.2 if game != "balloon" else 1.4)
	_vanish(t, true)


func _zapped(t: Dictionary) -> void:
	var B: Dictionary = Tune.MINIGAMES.BALLOON
	score = maxi(0, score - int(B.STORM_HIT))
	combo = 1
	_dizzy = float(B.DIZZY_S)
	dino._oops = float(B.DIZZY_S)
	t.cool = 1.5
	Sfx.play("bonk")
	_pop_text("-%d ⚡" % int(B.STORM_HIT), dino.position + Vector3(0, float(Tune.MINIGAMES.FLY_HEIGHT) + 1.0, 0), Color(0.7, 0.8, 1.0))


func _bash(t: Dictionary) -> void:
	var M: Dictionary = Tune.MINIGAMES
	t.hits += 1
	t.cool = 0.35
	dino._lunge = 1.0
	Sfx.play("oomph")
	var away: Vector3 = (_flat3(t.node.position) - _flat3(dino.position)).normalized()
	if t.hits < int(t.need):   # a big one: knocked back, comes again
		t.node.position += away * 1.6
		t.vel = -away * t.vel.length()
		_pop_text("💥", t.node.position + Vector3(0, 1.0, 0), Color.WHITE)
		return
	combo = mini(combo + 1, int(M.COMBO_MOST)) if _clock - _last_grab < float(M.COMBO_S) * 1.5 else 1
	_last_grab = _clock
	var pts: int = (int(M.BOULDER.BIG) if t.gold else 1) * combo
	score += pts
	_pop_text("+%d" % pts, t.node.position + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.25) if t.gold else Color.WHITE)
	t.gone = true
	var n: Node3D = t.node
	var from := n.position
	var tw := n.create_tween()
	tw.tween_method(func(k: float):
		n.position = from + away * k * 5.0 + Vector3(0, sin(k * PI) * 2.0, 0)
		n.scale = t.size * (1.0 - k * 0.8), 0.0, 1.0, 0.6)
	tw.tween_callback(func(): _forget(t))


func _spill(t: Dictionary) -> void:
	var n: int = int(Tune.MINIGAMES.BOULDER.SPILL)
	score = maxi(0, score - n)
	combo = 1
	Sfx.play("bonk")
	_pop_text("🍎 -%d" % n, _basket.position + Vector3(0, 0.8, 0), Color(1.0, 0.6, 0.6))
	_vanish(t)


## Gone (grabbed, or faded away): shrinks out.
func _vanish(t: Dictionary, grabbed := false) -> void:
	t.gone = true
	var n: Node3D = t.node
	n.visible = true
	var tw := n.create_tween()
	tw.tween_property(n, "scale", t.size * (1.6 if grabbed else 0.01), 0.18)
	if grabbed and n is Label3D:
		tw.parallel().tween_property(n, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func(): _forget(t))


func _forget(t: Dictionary) -> void:
	_things.erase(t)
	if is_instance_valid(t.node):
		t.node.queue_free()


func _clear_things() -> void:
	for t in _things:
		if is_instance_valid(t.node):
			t.node.queue_free()
	_things.clear()
	if _basket:
		_basket.queue_free()
		_basket = null


# ---- Places ----

func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _flat3(p: Vector3) -> Vector3:
	return Vector3(p.x, 0, p.z)


## A free spot on the lawn on the dino's side of the river, between near and far metres from `from`.
func _lawn_spot(from: Vector3, near: float, far: float) -> Vector3:
	for i in 80:
		var a := randf() * TAU
		var d := randf_range(near, far)
		var p := _flat3(from) + Vector3(cos(a), 0, sin(a)) * d
		if GardenMap.on_lawn(p) and GardenMap.side(p) == _side and not GardenMap.in_water(p, 0.6) and not garden.blocked(p, 0.4) and (i > 60 or _seen(p)):
			return p
	return garden.random_lawn_point(from, 3.0)


## A spot in the water, near-ish `from` (the nearest water if none).
func _water_spot(from: Vector3, near: float, far: float) -> Vector3:
	for i in 120:
		var a := randf() * TAU
		var d := randf_range(near, far)
		var p := _flat3(from) + Vector3(cos(a), 0, sin(a)) * d
		if _swimmable(p, 0.5) and (i > 90 or _seen(p)):
			return p
	var best := GardenMap.pond_center()
	for i in 400:   # anywhere in the water
		var p := Vector3(randf_range(-16, 16), 0, randf_range(-14, 10))
		if _swimmable(p, 0.5) and (not _swimmable(best, 0.5) or p.distance_to(from) < best.distance_to(from)):
			best = p
	return best


func _air_spot(from: Vector3, near: float, far: float) -> Vector3:
	for i in 80:
		var a := randf() * TAU
		var p := _flat3(from) + Vector3(cos(a), 0, sin(a)) * randf_range(near, far)
		if _can_be(p) and (i > 60 or _seen(p + Vector3(0, float(Tune.MINIGAMES.FLY_HEIGHT), 0))):
			return p
	return _flat3(from)


## Water the fish game uses: the pond (one open stretch to steer about in;
## the winding river and creek would trap a straight swimmer), `inside` m in
## from its edge; at the Beach, the sea near the shore, not off the disk.
func _swimmable(p: Vector3, inside: float) -> bool:
	if not GardenMap.in_pond(p, -inside):
		return false
	if GardenMap.has_sea():
		var disk: Array = GardenMap.L.disk
		if GardenMap.sea_depth(p) > float(Tune.MINIGAMES.FISH.SEA_OUT) or Vector2(p.x - float(disk[0]), p.z - float(disk[1])).length() > float(disk[2]) - 1.5:
			return false
	return true


## Whether p shows on screen (clear of the score bar at the top).
func _seen(p: Vector3) -> bool:
	var cam: Camera3D = garden.camera
	if cam.is_position_behind(p):
		return false
	var sz := get_viewport().get_visible_rect().size
	return Rect2(sz.x * 0.06, sz.y * 0.16, sz.x * 0.88, sz.y * 0.76).has_point(cam.unproject_position(p + Vector3(0, 0.5, 0)))


# ---- Looks ----

func _emoji(text: String, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.title_font()
	l.font_size = size
	l.pixel_size = float(Tune.MINIGAMES.SIZE) / 100.0   # (big enough to see from the whole-garden view)
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.08, 0.2, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return l


## "+3" floating up and fading.
func _pop_text(text: String, at: Vector3, color: Color) -> void:
	var l := _emoji(text, 90)
	l.modulate = color
	l.outline_modulate = Ui.INK
	l.outline_size = 26
	l.no_depth_test = true
	add_child(l)
	var tw := l.create_tween()
	tw.tween_method(func(k: float):
		l.position = at + Vector3(0, 0.6 + k * 1.2, 0)
		l.modulate.a = 1.0 - k * k
		l.outline_modulate.a = l.modulate.a, 0.0, 1.0, 0.9)
	tw.tween_callback(l.queue_free)


# ---- The end ----

func _finish() -> void:
	var M: Dictionary = Tune.MINIGAMES
	_over = true
	_steer = false
	_boosting = false
	_boost.visible = false
	dino._dash = 0.0
	dino._run_in_place = false
	for t in _things:
		if not t.get("gone", false):
			_vanish(t)
	var stat := String(_info().stat)
	var sections := mini(int(M.MOST_SECTIONS), score / int(M.POINTS_PER_SECTION))
	var stamina := int(round(sections * float(M.STAMINA_SHARE)))
	var coins := score * int(M.COINS_PER_POINT)
	var rec: Dictionary = Game.minigames.get(game, {})
	var today := Time.get_date_string_from_system()
	if rec.get("day", "") != today:
		rec["day"] = today
		rec["today"] = 0
	var lines := []
	if score > int(rec.get("today", 0)) and score > 0:
		if int(rec.get("today", 0)) > 0:
			coins += int(M.BEST_BONUS)
			lines.append("🎉 New best today! +%d 🪙" % int(M.BEST_BONUS))
		rec["today"] = score
	if score > int(rec.get("best", 0)):
		if int(rec.get("best", 0)) > 0:
			lines.append("🏆 Best ever!")
		rec["best"] = score
	Game.minigames[game] = rec
	if sections > 0:
		Game.train(dino.data, stat, sections)
	if stamina > 0:
		Game.train(dino.data, "stamina", stamina)
	Game.add_coins(coins)
	dino.data.change("rest", -float(M.REST))
	dino.data.change("fullness", -float(M.FULLNESS))
	dino.data.change("affection", float(M.AFFECTION))
	dino._happy = 3.0
	Sfx.play("cheer" if score > 0 else "no")
	var reward := ("+%d %s exp" % [sections, stat.capitalize()]) if sections > 0 else "Not quite enough for exp this time"
	if stamina > 0:
		reward += " · +%d Stamina" % stamina
	reward += " · +%d 🪙" % coins
	lines.push_front(reward)
	lines.append("Today's best %d · best ever %d" % [int(rec.today), int(rec.get("best", 0))])
	_show_results("%s %s: %d points!" % [_info().icon, _info().label, score], "\n".join(lines))
	Game.save_game()


func _settle_dino() -> void:
	if not is_instance_valid(dino):
		return
	dino._lift_goal = 0.0
	dino._dash = 0.0
	dino._run_in_place = false
	if game == "fish" and GardenMap.in_water(dino.position):
		dino._done(_job, 0.0)
		dino.paddle(true, true)   # (swims about a little, then climbs out)
	else:
		dino._wade_goal = 0.0
		dino._done(_job, 0.5)


## Back to the garden (Done, Quit).
func _quit() -> void:
	_over = true
	_clear_things()
	_settle_dino()
	garden.hud.visible = true
	garden.minigame = null
	garden.home_view()
	_ui.queue_free()
	queue_free()


# ---- On screen ----

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = garden.hud.theme_of()
	_ui.add_child(root)
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", Ui.shell(18, 7))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_bar.add_child(row)
	_bar_text = Ui.words("", 20, Color.WHITE)
	row.add_child(_bar_text)
	var quit := Ui.dot("✕", 36)
	quit.add_theme_stylebox_override("normal", Ui.box(Color("#4b4159"), 18, 18, 0))
	quit.tooltip_text = "Stop playing"
	quit.pressed.connect(_quit)
	row.add_child(quit)
	root.add_child(_bar)
	_big = Ui.heading("", 90, Ui.hot(Ui.LEMON), 32)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_big)
	_boost = Ui.meter_button(20)
	Screen.multi_touch(_boost)   # (one finger steers, another boosts)
	root.add_child(_boost)
	_results = PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_results.add_child(col)
	var title := Ui.words("", 22)
	_res_title = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	var body := Label.new()
	_res_body = body
	body.add_theme_font_size_override("font_size", 19)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(body)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	col.add_child(buttons)
	var again := Ui.pill("Again", Ui.MINT, 18)
	again.name = "Again"
	again.custom_minimum_size = Vector2(140, 54)
	again.pressed.connect(func():
		if dino._ready_to_train("play again"):
			_restart()
		else:
			_quit())
	buttons.add_child(Ui.confirm(again))
	var done := Ui.pill("Done", Ui.BLUE, 18)
	done.custom_minimum_size = Vector2(140, 54)
	done.pressed.connect(_quit)
	buttons.add_child(done)
	_results.visible = false
	root.add_child(_results)


func _show_results(title: String, body: String) -> void:
	_bar.visible = false
	_big.text = "Time!"
	_big.visible = true
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_callback(func():
		_big.visible = false
		_res_title.text = title
		_res_body.text = body
		_results.visible = true)


## Placed from the screen's size every frame (like every other screen).
func _layout() -> void:
	var sz: Vector2 = Screen.size()
	var m := 12.0
	_bar.size = Vector2.ZERO
	var bw := _bar.get_combined_minimum_size().x
	var fit := minf(1.0, (sz.x - m * 2.0) / maxf(bw, 1.0))   # (shrinks to fit a narrow phone)
	_bar.scale = Vector2.ONE * fit
	_bar.position = Vector2((sz.x - bw * fit) * 0.5, m)
	# Boost: in the middle at the bottom; playing by touch, by the left thumb.
	var bs := Vector2(minf(280.0, sz.x * 0.46), 74.0)
	_boost.size = bs
	_boost.position = Vector2(m * 1.5 if Screen.touch else (sz.x - bs.x) * 0.5, sz.y - bs.y - m * 2.0)
	_big.size = Vector2(sz.x, 120)
	_big.position = Vector2(0, sz.y * 0.3)
	var w := minf(sz.x - m * 2.0, 560.0)
	_results.custom_minimum_size.x = w
	_results.size = Vector2(w, 0)
	_results.position = Vector2((sz.x - w) * 0.5, (sz.y - _results.get_combined_minimum_size().y) * 0.45)
