class_name PlantCare
extends Node
## Dinos looking after a plant that's still growing (garden.care, Tune.CARE),
## each in the way its personality would: a friendly one sings to it (a friend
## joins in), a curious one checks who's taller, a playful one dances round it,
## a shy one lies down to keep it company, a brave one stands guard, a bossy one
## tells it to grow, and one with no strong leaning pats the earth down. By
## themselves now and then, or when you tap a plant that doesn't need water.
## Whichever way, the plant grows a little there and then (Plant.cared_for):
## a bonus, never something a plant needs. They say it with their bodies.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)
const EARTH := Color("#8a5c43")

var garden: Node


func setup(g: Node) -> void:
	garden = g


# ---- Who, what and how ----

## An idle dino may go and see to a plant near it (true: it's off).
func think(d: Dino) -> bool:
	var C: Dictionary = Tune.CARE
	if randf() >= C.CHANCE:
		return false
	var p := nearest(d, C.REACH)
	if p == null:
		return false
	tend(d, p, false)
	return true


## The nearest growing plant that could do with some care, on its side of the river.
func nearest(d: Dino, reach := INF) -> Plant:
	var best: Plant = null
	for p: Plant in garden.plants:
		if p.grown() or p.has_meta("held") or p.just_cared_for() or helper(p) or not garden.nature._near(d, p.position, reach):
			continue
		if best == null or p.position.distance_to(d.position) < best.position.distance_to(d.position):
			best = p
	return best


## Who's seeing to it just now (null: nobody).
func helper(p: Plant) -> Dino:
	for d: Dino in garden.dinos:
		if d.action == "tend" and d.has_meta("tends") and is_same(d.get_meta("tends"), p):
			return d
	return null


## Its way of helping: nearly always what its personality says, now and then
## another side of it (just a pat only if nothing stands out).
func way_of(d: Dino) -> String:
	if garden._shot.get("tend") is String and Tune.CARE.WAYS.has(garden._shot.tend):   # (testing)
		return garden._shot.tend
	var main := d.data.manner()
	var odds := {"": Tune.CARE.PLAIN if main == "" else 0.0}
	for t in d.data.traits:
		if Tune.CARE.WAYS.has(t):
			odds[t] = pow(d.data.lean(t), 2.0) + (Tune.CARE.MANNER if t == main else 0.0)
	var r: float = randf() * odds.values().reduce(func(a, b): return a + b)
	for t in odds:
		r -= odds[t]
		if r <= 0.0:
			return t
	return ""


func tend(d: Dino, p: Plant, asked: bool) -> void:
	var way := way_of(d)
	var near: float = p.radius() + Tune.CARE.WAYS[way].gap * d._model.scale.x
	var spot: Vector3 = garden.nature.beside(p.position, near, _aside(d, p))
	if spot == Vector3.INF:
		if asked:
			Game.say("%s can't get to the %s from here." % [d.data.name, _called(p)])
		return
	var job := d._start_job("tend")
	d.set_meta("tends", p)
	var pace: float = Tune.IDLE.WALK_SPEED * ({"shy": 0.8, "playful": 1.7, "brave": 1.5}.get(way, 1.2) * (1.3 if asked else 1.0))
	if not await d._walk(job, spot, pace):
		d._done(job)
		return
	if not _there(p):
		d._done(job)
		return
	d._face_toward(p.position)
	var text: String = Tune.CARE.WAYS[way].say % [d.data.name, _called(p)]
	if asked:
		Game.say(text)
	else:
		garden.nature._tell(d, text)
	var ok := false
	match way:
		"social": ok = await _sing(d, job, p)
		"curious": ok = await _measure(d, job, p)
		"playful": ok = await _dance(d, job, p, near)
		"shy": ok = await _keep_company(d, job, p)
		"brave": ok = await _guard(d, job, p)
		"bossy": ok = await _order(d, job, p)
		_: ok = await _pat(d, job, p)
	if not ok:
		d._done(job)   # (nothing, if it's been called away)
		return
	_helped(d, p, asked)
	d._done(job, 1.4)


## It did it good: up it grows a little, and its helper's pleased.
func _helped(d: Dino, p: Plant, asked: bool) -> void:
	d.data.change("affection", Tune.CARE.AFFECTION)
	d._happy = 1.8
	Game.live(d.data, "tend")
	if p.cared_for() and asked:
		Game.say("%s's care helped! %s" % [d.data.name, "The %s is all grown up. 🎉" % _called(p) if p.grown() else "The %s will be all grown up in about %d min. 🌱" % [_called(p), p.minutes_left()]])
	if asked:
		Wishes.did(d.data, "tend")


# ---- Getting about ----

func _there(p) -> bool:   # (p may be gone by now)
	return is_instance_valid(p) and p.is_inside_tree() and not p.has_meta("held")


## Waits a moment. False if it's been called away, or its plant has gone.
func _while(d: Dino, job: int, p, s: float) -> bool:
	return await d._wait(job, s) and _there(p)


func _called(p: Plant) -> String:
	return Plant.called(Plant.kind_of(p.entry)).to_lower()


## Toward the left or right of it as you see it (whichever's nearer), a little
## in front, so you can see them both.
func _aside(d: Dino, p: Plant) -> Vector3:
	var right: Vector3 = (garden.camera.global_basis.x * Vector3(1, 0, 1)).normalized()
	var front: Vector3 = (garden.camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	return p.position + right * (5.0 if (d.position - p.position).dot(right) >= 0.0 else -5.0) + front * 1.2


func _earth(p: Plant, from: Vector3, n: int) -> void:
	garden.color_puff(p.position + (from - p.position).normalized() * 0.5 + Vector3(0, 0.12, 0), EARTH, n)


# ---- Each in its own way ----

## Friendly: sits down and sings to it, swaying. A friend comes to sing along.
func _sing(d: Dino, job: int, p: Plant) -> bool:
	var pals: Array = garden.nature._pals(d, Tune.CARE.SING_WITH, Tune.CARE.PAL_REACH)
	if not pals.is_empty():
		_sing_along(pals[0], d, p)
	for i in int(Tune.CARE.SWAYS):
		_sway(d, i)
		if i == 2:
			Snaps.take(garden, "sing", [d, p], Tune.BOOK.MOMENTS.sing.say % String(Tune.DECOR[p.entry.id].label).to_lower(), 0.2)
		p.sway(1.0 if i % 2 else -1.0)
		if not await _while(d, job, p, 0.75):
			return false
	d.strike({})
	return true


func _sway(d: Dino, i: int) -> void:
	d.strike({"sit": 1.0, "pitch": 0.32, "head": -0.1, "tilt": 1.3 if i % 2 else -1.3})
	if i % 2 == 0:
		garden.float_text(d, ["♪", "♫"][(i / 2) % 2], [Color("#7fb8f0"), Color("#ff9ecb"), Color("#ffd166")][(i / 2) % 3])


func _sing_along(o: Dino, d: Dino, p: Plant) -> void:
	var spot: Vector3 = garden.nature.beside(p.position, p.radius() + Tune.CARE.WAYS.social.gap * o._model.scale.x, p.position * 2.0 - d.position)
	if spot == Vector3.INF or spot.distance_to(d.position) < 1.5:
		return
	var job := o._start_job("tend")
	if not await o._walk(job, spot, Tune.IDLE.WALK_SPEED * 1.8) or not _there(p):
		o._done(job)
		return
	o._face_toward(p.position)
	var i := 0
	while is_instance_valid(d) and helper(p) == d and i < Tune.CARE.SWAYS:
		_sway(o, i)
		i += 1
		if not await _while(o, job, p, 0.75):
			o._done(job)
			return
	if i > 1 and is_instance_valid(d):
		d.data.befriend(o.data, Tune.CARE.FRIENDSHIP)
		o._happy = 1.6
	o._done(job)


## Curious: a sniff, then who's taller? It stretches up (or ducks right down)
## beside it, and looks at it from one side and the other.
func _measure(d: Dino, job: int, p: Plant) -> bool:
	d._munch_goal = 0.0 if d.has_hands() else 0.7
	d._stoop_goal = 0.8 if d.has_hands() else 0.0
	for i in 2:
		if not await _while(d, job, p, 0.5):
			return false
		d._nod = 0.7
	d._munch_goal = 0.0
	d._stoop_goal = 0.0
	var tall: bool = p.stage.tap[1] > 1.5
	d.strike({"rear": 0.5, "head": -0.15, "paws": 0.5} if tall else {"flop": 0.75, "head": -0.1})
	if not await _while(d, job, p, 1.5):
		return false
	d.strike({})
	for t: float in [1.0, -1.0]:
		d._tilt_goal = t * 1.4
		if not await _while(d, job, p, 0.7):
			return false
	d._tilt_goal = 0.0
	d._nod = 0.8
	return await _while(d, job, p, 0.4)


## Playful: hops all the way round it with a spin at the end (there and back
## where there isn't room).
func _dance(d: Dino, job: int, p: Plant, r: float) -> bool:
	var a0 := atan2(d.position.x - p.position.x, d.position.z - p.position.z)
	var way := 1.0 if randf() < 0.5 else -1.0
	var at := 0
	for i in int(Tune.CARE.HOPS):
		var to := _round(p, a0 + way * (at + 1) * TAU / Tune.CARE.HOPS, r)
		if to == Vector3.INF:
			way = -way
			at = -at
			to = _round(p, a0 + way * (at + 1) * TAU / Tune.CARE.HOPS, r)
		if to == Vector3.INF:
			d.hop(2.6)
			if not await _while(d, job, p, 0.45):
				return false
			continue
		if not await d.leap(job, to, 0.55) or not _there(p):
			return false
		at += 1
		p.sway(1.0 if i % 2 else -1.0)
		if i % 2 == 0:
			Sfx.play("hop", 1.1 + 0.05 * i)
		if not await _while(d, job, p, 0.08):
			return false
	d._face_toward(p.position)
	if not await _while(d, job, p, 0.25):
		return false
	d.twirl()
	return await _while(d, job, p, 0.8)


## A spot round the plant a dino can land on (INF if it can't).
func _round(p: Plant, a: float, r: float) -> Vector3:
	var s := p.position + Vector3(sin(a), 0, cos(a)) * r
	return s if garden.pastimes._standable(s) and GardenMap.side(s) == GardenMap.side(p.position) and not garden.blocked(s, 0.1) else Vector3.INF


## Shy: lies down beside it, and doesn't say a word. Nice and quiet.
func _keep_company(d: Dino, job: int, p: Plant) -> bool:
	d.strike({"flop": 1.0, "tilt": 0.5})
	if not await _while(d, job, p, 1.6):
		return false
	d._love = 3.0   # (its tail's a heart)
	for i in 3:
		d.strike({"flop": 1.0, "head": 0.12 if i % 2 else -0.06, "tilt": 0.9 if i % 2 else 0.2})
		if i == 1:
			p.sway(1.0)
			d._blink = 0.9
		if not await _while(d, job, p, 1.2):
			return false
	d.strike({})
	return true


## Brave: turns its back to it, chest out, and keeps a lookout.
func _guard(d: Dino, job: int, p: Plant) -> bool:
	var cam: Vector3 = garden.camera_position()
	var out := atan2(cam.x - d.position.x, cam.z - d.position.z)
	d._face_goal = out
	d.strike({"pitch": 0.14, "head": -0.1, "wings": 1.0}, true)
	if not await _while(d, job, p, 1.3):
		return false
	for look: float in [0.7, -0.7, 0.0]:   # all clear this way… and that
		d._face_goal = out + look
		if not await _while(d, job, p, 1.0):
			return false
	d.strike({})
	d._face_toward(p.position)
	d._nod = 0.8
	return await _while(d, job, p, 0.5)


## Bossy: up on its back legs and STOMP, until it does as it's told. Then it
## tidies the earth, rather pleased with itself.
func _order(d: Dino, job: int, p: Plant) -> bool:
	for i in int(Tune.CARE.STOMPS):
		d.strike({"rear": 0.55, "head": -0.1, "wings": 0.8})
		if not await _while(d, job, p, 0.5):
			return false
		d.strike({"head": 0.15})
		if not await _while(d, job, p, 0.16):
			return false
		d._nod = 1.0
		Sfx.play("thud", 1.5)
		p.shake()
		_earth(p, d.position, 4)
		if not await _while(d, job, p, 0.45):
			return false
	d.strike({"head": -0.15, "pitch": 0.1, "tilt": 0.8})
	if not await _while(d, job, p, 0.9):
		return false
	d.strike({})
	return true


## Nobody in particular: scratches the earth loose and pats it down, neatly.
func _pat(d: Dino, job: int, p: Plant) -> bool:
	for i in int(Tune.CARE.PATS):
		d.strike({"paw": 1.0, "head": 0.25})
		if not await _while(d, job, p, 0.3):
			return false
		d.strike({"head": 0.25})
		d._nod = 0.8
		_earth(p, d.position, 3)
		Sfx.play("rustle", 1.3 + 0.08 * i)
		if not await _while(d, job, p, 0.35):
			return false
	d.strike({})
	return await _while(d, job, p, 0.3)
