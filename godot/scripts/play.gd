class_name Play
extends Node
## Games with a ball and with each other, a good part of them learned from
## cats: stalking, a wiggle of the behind, and a pounce. Throw or kick a ball
## and a dino in the mood brings it back, tail going, for another go; one
## that's only a little curious runs after it for a moment, then stands there
## looking at you ("what now?"). Used by the garden (garden.play) and dino.gd;
## tuning in Tune.POUNCE. The crouch and the leap themselves are in dino.gd
## (_crouch_goal, leap).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var garden: Node
var _rounds := {}          # dino id -> how many times it's brought the ball back this time
var _last_stalk := -999.0
var _t := 0.0


func setup(g: Node) -> void:
	garden = g


func _process(delta: float) -> void:
	_t += delta


# ---- You threw the ball ----

## Somebody notices the ball you've thrown or kicked: the one that's waiting
## for it, or else whoever's near and playful.
func thrown(ball: Decor) -> void:
	var P: Dictionary = Tune.POUNCE
	var near := []
	for d: Dino in garden.dinos:   # (it's been wishing for just this)
		if Wishes.open(d.data).get("id", "") == "fetch" and d.action in ["idle", "walk"] and d.data.rest > Tune.SLEEPY_AT:
			fetch(d, ball)
			return
	for d: Dino in garden.dinos:
		if d.has_meta("again") and d.action == "fetch":   # (it's been waiting for this)
			d.remove_meta("again")
			fetch(d, ball)
			return
		if d.action in ["idle", "walk"] and d.data.rest > Tune.SLEEPY_AT + 5.0 and d._sulk <= 0.0:
			var keen: float = d.data.lean("playful")
			var far: float = d.position.distance_to(ball.position)
			if far < P.NOTICE + P.NOTICE_PLAYFUL * keen:
				near.append([far - 5.0 * keen - (3.0 if d == garden.chosen else 0.0), d])
	near.sort_custom(func(a, b): return a[0] < b[0])
	if near.is_empty():
		return
	var d: Dino = near[0][1]
	var r := randf()
	if r < mood(d):
		_rounds[d.data.id] = 0
		fetch(d, ball)
	elif r < mood(d) + P.HALF_HEARTED:
		what_now(d, ball)
	else:
		d._face_toward(ball.position)
	if near.size() > 1 and randf() < P.SECOND:   # (and somebody else, who thought about it)
		what_now(near[1][1], ball)


## How likely it is to want to play just now (0 to 1): playful dinos, rested and loved ones.
func mood(d: Dino) -> float:
	var P: Dictionary = Tune.POUNCE
	var m: float = P.MOOD[0] + P.MOOD[1] * d.data.lean("playful") + (0.1 if d.data.affection > 70.0 else 0.0) + (0.1 if d.data.baby else 0.0)
	return clampf(m - (0.3 if d.data.rest < 40.0 else 0.0) - (0.2 if d.data.fullness < 25.0 else 0.0), 0.05, 0.95)


## Runs after the ball, pounces on it, and brings it back to you: again! again!
func fetch(d: Dino, ball: Decor) -> void:
	var P: Dictionary = Tune.POUNCE
	var job := d._start_job("fetch")
	d._happy = 1.0
	d.hop(2.4)
	if not await _get_ball(d, job, ball, true):
		d._done(job, 1.0)
		return
	# It's got it. Back to you, tail wagging.
	ball.grab(d)
	d._toy = ball
	d._happy = 9.0
	if d.has_hands():
		d._hold_goal = 1.0
	if not await d._wait(job, 0.35):
		return
	if not is_instance_valid(ball):
		d._done(job, 1.0)
		return
	var spot: Vector3 = garden.near_you(d.position)
	if spot != Vector3.INF:
		var there := await d._walk(job, spot, Tune.IDLE.RUN_SPEED * 0.8)
		if not d._alive(job):
			return
		if not there or not is_instance_valid(ball) or ball.user != d:   # (you took it out of its mouth)
			_let_go(d)
			if not await d._wait(job, 0.1):   # (see whether you've got hold of it)
				return
			if is_instance_valid(ball) and ball.has_meta("held"):
				await _again(d, job, ball)
			elif _loose(ball):
				fetch(d, ball)
			else:
				d._done(job, 1.0)
			return
	d._face_toward(garden.camera_position())
	if not await d._wait(job, 0.35):
		return
	if not is_instance_valid(ball) or ball.user != d:
		_let_go(d)
		await _again(d, job, ball)
		return
	d._nod = 1.0
	_let_go(d)
	var toward: Vector3 = (garden.camera_position() - d.position) * Vector3(1, 0, 1)
	ball.let_go(toward.normalized() * 0.9, 1.2)
	Sfx.play("hop", 1.2)
	var n: int = _rounds.get(d.data.id, 0) + 1
	_rounds[d.data.id] = n
	Game.train(d.data, "run", P.RUN)
	Game.train(d.data, "stamina", 1)
	d.data.change("affection", P.AFFECTION)
	d.data.change("rest", -P.REST)
	Game.live(d.data, "fetch")
	Wishes.did(d.data, "fetch")
	if n >= P.ROUNDS[1] or d.data.rest < Tune.SLEEPY_AT + 8.0 or n >= P.ROUNDS[0] and randf() < 0.25:   # (all played out)
		_rounds[d.data.id] = 0
		Game.say("%s brought it back, and flopped down, all played out. 😮‍💨" % d.data.name)
		if await _flop(d, job):
			d._done(job, 4.0)
		return
	Game.say(["%s brought it back! Throw it again? 🎾", "%s is back with the ball. Again! Again! 🎾", "%s dropped the ball at your feet, tail going like mad. 🎾"][(n - 1) % 3] % d.data.name)
	await _again(d, job, ball)


## All played out: down flat on its tummy with a thump, puffing away, slower
## and slower, until its chin's on the grass.
func _flop(d: Dino, job: int) -> bool:
	d._happy = 0.0
	d.strike({"flop": 1.0, "head": -0.12, "wings": 0.6})
	if not await d._wait(job, 0.35):
		return false
	Sfx.play("thud", 1.3)
	garden.color_puff(d.position + Vector3(0, 0.1, 0), Color("#f3ead2"), 6)
	for i in 5:   # (puff, puff… puff…)
		d.strike({"flop": 1.0, "head": -0.16 + 0.03 * i})
		if not await d._wait(job, 0.24 + 0.07 * i):
			return false
		d.strike({"flop": 1.0, "head": 0.06 + 0.04 * i})
		if not await d._wait(job, 0.24 + 0.07 * i):
			return false
	d.strike({"flop": 1.0, "head": 0.34, "tilt": 0.5})
	d._next_blink = d._t + 0.3
	return await d._wait(job, 1.6)


## Waiting for you to throw it: bowing, hopping, holding up a paw, looking from
## you to the ball.
func _again(d: Dino, job: int, ball) -> void:
	d.set_meta("again", true)
	var left: float = Tune.POUNCE.WAITS
	var k := 0
	while left > 0.0:
		d._happy = maxf(d._happy, 1.5)
		if is_instance_valid(ball) and k % 3 == 2:
			d._face_toward(ball.position)
		else:
			d._face_toward(garden.camera_position())
		d._crouch_goal = 1.0 if k % 2 == 0 else 0.0
		d.strike({"rear": 0.42, "paws": 1.0, "head": 0.1, "wings": 0.8} if k % 4 == 3 else {})   # (please?)
		if k % 4 == 1:
			d.hop(2.6)
		k += 1
		left -= 0.9
		if not await d._wait(job, 0.9):
			return   # (off after it again, or called away: thrown() has it from here)
	d.remove_meta("again")
	d.strike({})
	d._happy = 0.0
	d._crouch_goal = 0.0
	d._face_toward(garden.camera_position())
	if not await d._wait(job, 1.4):
		return
	if is_instance_valid(ball) and ball.is_inside_tree() and not ball.has_meta("held") and ball.user == null and d.position.distance_to(ball.position) < 2.2:
		d._face_toward(ball.position)   # (well, it'll play by itself, then)
		if not await d._wait(job, 0.4):
			return
		bat(d, ball, 2.4)
	d._done(job, 1.5)


func _let_go(d: Dino) -> void:
	d._free_toy()
	d._hold_goal = 0.0


## Chases it for a moment, thinks better of it, sits down and looks at you.
func what_now(d: Dino, ball: Decor) -> void:
	var P: Dictionary = Tune.POUNCE
	var job := d._start_job("what_now")
	d.strike({"head": -0.28, "wings": 0.7})   # (up goes its head: what was that?)
	d.hop(1.6)
	if not await d._wait(job, randf_range(0.3, 0.55)):
		return
	d.strike({})
	var left := randf_range(P.FOR_A_BIT[0], P.FOR_A_BIT[1])
	while left > 0.0 and is_instance_valid(ball) and d.position.distance_to(ball.position) > 1.3:
		_head_for(d, ball, Tune.IDLE.RUN_SPEED * 0.9)
		left -= 0.2
		if not await d._wait(job, 0.2):
			return
	d._stop_walk()
	if is_instance_valid(ball):
		d._face_toward(ball.position)
	if not await d._wait(job, 1.0):
		return
	d._face_toward(garden.camera_position())
	if not await d._wait(job, 0.9):
		return
	var side: float = [1.0, -1.0].pick_random()
	d.strike({"sit": 1.0, "pitch": 0.3, "head": 0.22})   # so. Down it sits, and looks at you…
	if not await d._wait(job, 0.7):
		return
	d.strike({"sit": 1.0, "pitch": 0.3, "head": 0.16, "tilt": 1.7 * side})   # …head on one side…
	d._tilt_goal = side
	garden.nature._tell(d, "%s ran after the ball for a bit. Now %s's just looking at you. 👀" % [d.data.name, d.data.name])
	d._next_blink = d._t + 0.6
	if not await d._wait(job, randf_range(1.1, 1.6)):
		return
	d.strike({"sit": 1.0, "pitch": 0.3, "head": 0.16, "tilt": -1.7 * side})   # …and on the other
	d._tilt_goal = -side
	d._next_blink = d._t + 0.5
	if not await d._wait(job, randf_range(1.0, 1.5)):
		return
	d._tilt_goal = 0.0
	d.strike({})
	Game.live(d.data, "ball")
	if randf() < 0.4 and is_instance_valid(ball) and ball.is_inside_tree() and not ball.has_meta("held") and ball.user == null:   # (oh, all right)
		play_ball(d, ball)
	else:
		d._done(job, 1.0)


# ---- With the ball, on its own ----

## A dino's own game: it goes after the ball, pounces on it, and bats it away
## to do it all over again.
func play_ball(d: Dino, ball: Decor) -> void:
	var B: Dictionary = Tune.TOYS.BALL
	var job := d._start_job("play")
	d._happy = 1.0
	for i in randi_range(B.BOPS[0], B.BOPS[1]):
		if not await _get_ball(d, job, ball, randf() < Tune.POUNCE.POUNCES):
			break
		d._face_toward(ball.position)
		if not await d._wait(job, 0.25) or not _loose(ball):
			break
		bat(d, ball, float(B.NOSE) * randf_range(0.7, 1.15))
		if not await d._wait(job, 0.6):
			return
	if not d._alive(job):
		return
	Game.train(d.data, "run", B.RUN)
	Game.live(d.data, "ball")
	d.data.change("affection", B.AFFECTION)
	d.data.change("rest", -B.REST)
	d._done(job, 1.0)


## A bop with the nose.
func bat(d: Dino, ball: Decor, hard: float) -> void:
	d._lunge = 0.7
	d._nod = 1.0
	d._happy = maxf(d._happy, 2.0)
	var dir := (ball.position - d.position) * Vector3(1, 0, 1)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3(sin(d._face), 0, cos(d._face))
	ball.kick(dir.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * hard, float(Tune.TOYS.BALL.HOP) * 0.6)


## Lying about, for anyone to take?
func _loose(ball) -> bool:   # (it may have been put away by now)
	return is_instance_valid(ball) and ball.is_inside_tree() and not ball.is_queued_for_deletion() and not ball.has_meta("held") and ball.user == null


## Off toward where the ball's going to be.
func _head_for(d: Dino, ball: Decor, speed: float) -> void:
	var to := ball.position + ball.velocity() * 0.45
	var from := (d.position - to) * Vector3(1, 0, 1)
	to += from.normalized() * 0.55 if from.length() > 0.6 else Vector3.ZERO
	if garden.in_water(to, 0.3) or not GardenMap.on_lawn(to) or garden.blocked(to, 0.05):
		to = garden.clamp_to_lawn(ball.position)
		if garden.in_water(to, 0.2):
			return
	if d._walking and not d._path.is_empty() and d._path[-1].distance_to(to) < (0.4 if d._path.size() == 1 else 1.5):
		return   # (on its way there already; going round the water takes some working out)
	d._set_off(to, speed)


## Runs the ball down, pouncing if `pounce`. True once it's right there.
func _get_ball(d: Dino, job: int, ball, pounce: bool) -> bool:   # (the ball may have been put away by now)
	var P: Dictionary = Tune.POUNCE
	var left: float = P.GIVES_UP
	var pounces := randi_range(1, 2) if pounce else 0
	while left > 0.0:
		if not _loose(ball):
			break
		var far := d.position.distance_to(ball.position)
		if far < 0.95 and ball.speed() < 1.5:
			d._stop_walk()
			return true
		if pounces > 0 and far > P.POUNCE_FROM[0] and far < P.POUNCE_FROM[1] and ball.speed() < 2.6 and _clear(d, ball.position):
			pounces -= 1
			var caught := await _pounce_on_ball(d, job, ball)
			if not d._alive(job):
				return false
			if caught:
				return true
			continue
		_head_for(d, ball, Tune.IDLE.RUN_SPEED * (1.15 if far > 4.0 else 1.0))
		left -= 0.18
		if not await d._wait(job, 0.18):
			return false
	d._stop_walk()
	return false


## Down low, a wiggle, and… got it! (Or not quite.)
func _pounce_on_ball(d: Dino, job: int, ball: Decor) -> bool:
	d._stop_walk()
	d._face_toward(ball.position)
	d._crouch_goal = 1.0
	var t := randf_range(0.55, 1.0)
	while t > 0.0:   # (eyes on it all the while)
		if not await d._wait(job, 0.1):
			return false
		if not _loose(ball):
			d._crouch_goal = 0.0
			return false
		d._face_toward(ball.position)
		t -= 0.1
	d._crouch_goal = 0.0
	var at := ball.position + ball.velocity() * 0.35
	var way := (at - d.position) * Vector3(1, 0, 1)
	var to := d.position + way.normalized() * clampf(way.length() - 0.6, 0.3, 3.4)
	Sfx.play("jump", randf_range(1.1, 1.3))
	if not await d.leap(job, to, 0.75):
		return false
	if not _loose(ball) or d.position.distance_to(ball.position) > 1.35:
		return false
	if randf() < Tune.POUNCE.MISSES:   # it squirts out from under its feet
		var dir := (ball.position - d.position) * Vector3(1, 0, 1)
		ball.kick(dir.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(2.6, 3.6), 1.6)
		d.strike({"head": 0.5})   # (looks under itself: where did it go?)
		if await d._wait(job, 0.45):
			d.strike({"head": -0.22})
			if await d._wait(job, 0.25):
				d.strike({})
		return false
	ball.stop()
	Sfx.play("pop", 1.2)
	garden.color_puff(ball.position + Vector3(0, 0.3, 0), Color("#fff3b8"), 5)
	return await d._wait(job, 0.2)


## Nothing in the way of a leap from here to there?
func _clear(d: Dino, to: Vector3) -> bool:
	for k in [0.35, 0.7, 1.0]:
		var p := d.position.lerp(to, k)
		if garden.in_water(p, 0.25) or not GardenMap.on_lawn(p) or garden.blocked(p, 0.0) or garden.off_hole(p).distance_to(p) > 0.1:
			return false
	return absf(garden.ground_height(to) - garden.ground_height(d.position)) < 0.2


# ---- With each other ----

## Somebody to creep up on, or null: near, minding their own business, and not
## the kind to take it badly.
func prey_for(d: Dino) -> Dino:
	if _t - _last_stalk < Tune.POUNCE.STALK_GAP or d.data.is_shy():
		return null
	var all: Array = garden.dinos.filter(func(o): return o != d and o.action == "idle" and not o.is_asleep() and not o.data.is_shy() and o._sulk <= 0.0 \
		and o.data.friendship(d.data) > -10.0 and garden.nature._near(d, o.position, Tune.POUNCE.STALK_REACH))
	return all.pick_random() if not all.is_empty() else null


## Creeps up behind a friend, wiggles, and pounces. Now and then they've known
## all along.
func stalk(d: Dino, o: Dino, noticed := randf() < Tune.POUNCE.NOTICED) -> void:
	_last_stalk = _t
	var behind: Vector3 = garden.nature.beside(o.position, 2.7, o.position - Vector3(sin(o._face), 0, cos(o._face)) * 3.0)
	if behind == Vector3.INF:
		return
	var job := d._start_job("stalk")
	o._next_think = maxf(o._next_think, o._t + 9.0)   # (busy with a nice thought)
	garden.nature._tell(d, "%s is up to something… 🐾" % d.data.name)
	if not await d._walk(job, behind, Tune.IDLE.WALK_SPEED * 1.1):
		d._done(job)
		return
	d._face_toward(o.position if is_instance_valid(o) else d.position + Vector3.BACK)
	d._crouch_goal = 1.0
	if not await d._wait(job, 0.7):
		return
	if not _still(d, o):
		d._crouch_goal = 0.0
		d._done(job, 1.0)
		return
	if noticed:   # caught! Who, me?
		o._face_toward(d.position)
		garden.float_text(o, "👀", Color.WHITE)
		if not await d._wait(job, 0.9):
			return
		d._crouch_goal = 0.0
		d._face_goal = d._face + 2.0
		garden.float_text(d, "♪", Color("#7fb8f0"))
		garden.nature._tell(d, "%s turned round. %s was just… looking at the clouds. ☁️" % [o.data.name if is_instance_valid(o) else "Somebody", d.data.name])
		if not await d._wait(job, 2.2):
			return
		if _still(d, o):
			o._happy = 1.5
			o.data.befriend(d.data, 1.0)
		d._done(job, 1.5)
		return
	if not await d._wait(job, randf_range(0.4, 0.9)):
		return
	d._crouch_goal = 0.0
	if not _still(d, o):
		d._done(job, 1.0)
		return
	var way := (o.position - d.position) * Vector3(1, 0, 1)
	Sfx.play("jump", 1.2)
	var land := d.position + way.normalized() * maxf(way.length() - 1.25, 0.2)
	if not await d.leap(job, land if _clear(d, land) else d.position + way.normalized() * 0.1, 0.8):
		return
	Game.live(d.data, "pounce")
	if not is_instance_valid(o) or not o.is_free():
		d._done(job, 1.0)
		return
	var ojob := o._start_job("pounced")
	o.hop(3.4)
	o._face_toward(d.position)
	o.strike({"wings": 1.0, "head": -0.3, "paws": 1.0})   # (all four feet off the ground)
	Sfx.play("eek", 0.9)
	d._happy = 2.0
	var still_there := await d._wait(job, 0.6)
	if is_instance_valid(o) and o._alive(ojob):
		o.strike({})
	if not still_there or not is_instance_valid(o) or not o._alive(ojob):
		if is_instance_valid(o):
			o._done(ojob)
		d._done(job)
		return
	if o.data.lean("bossy") > 0.5 or o.data.friendship(d.data) < 5.0 and randf() < 0.5 or o.data.rest < 30.0:
		o.data.befriend(d.data, -1.0)
		_huff(o, ojob)
		garden.nature._tell(d, "%s pounced on %s, who did not think it was funny. 😾" % [d.data.name, o.data.name])
		d._done(job, 2.0)
		return
	garden.nature._tell(d, "Pounce! %s got %s! 🐾" % [d.data.name, o.data.name])
	var level: String = o.data.befriend(d.data, Tune.POUNCE.POUNCE_FRIENDS)
	if level != "":
		Game.say("%s and %s: %s now. 💛" % [d.data.name, o.data.name, level])
	o._happy = 2.0
	o._done(ojob, 2.0)
	d._done(job, 2.0)
	if o.data.lean("playful") > 0.2 and randf() < Tune.POUNCE.THEN_TAG:
		o.play_with(d)   # right, you're it!


## Not funny. It stamps, turns its back with its nose in the air, and has one
## cross look over its shoulder.
func _huff(o: Dino, job: int) -> void:
	o._happy = 0.0
	o._sulk = maxf(o._sulk, 4.0)
	o._shake_no = 0.7
	if not await o._wait(job, 0.7):
		return
	var from := o._face
	o.hop(1.2)
	Sfx.play("thud", 1.5)
	o._face_goal = from + 2.5
	o.strike({"pitch": 0.16, "head": -0.3}, true)
	if not await o._wait(job, 1.7):
		return
	o._face_goal = from + 1.3
	if not await o._wait(job, 0.8):
		return
	o._face_goal = from + 2.5
	if await o._wait(job, 0.9):
		o._done(job, 3.0)


func _still(d: Dino, o: Dino) -> bool:
	return is_instance_valid(o) and o.is_inside_tree() and o.is_free() and not o.is_asleep() and o.position.distance_to(d.position) < 4.2
