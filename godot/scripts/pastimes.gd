class_name Pastimes
extends Node
## What dinos do with the garden's decorations: a sandcastle to build (or
## pounce on), a snowman for company, an igloo to play peekaboo in and nap in,
## a sled to ride, chairs, towels and benches to laze on, a broken pillar to
## pose on, and the temple's bell to jump up and bonk. By themselves now and
## then, or when you tap one. Used by the garden (garden.pastimes) and dino.gd
## (play_with_toy); which decoration does what is its "toy" in Tune.DECOR, the
## tuning is Tune.PASTIMES. They say it all with their bodies, never in words
## (the owner's wish): no little texts over their heads here.
## The things' own moving parts are in decor.gd, the
## poses in dino.gd (strike).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)
const KINDS := ["castle", "snowman", "igloo", "sled", "lounge", "statue"]

var garden: Node


func setup(g: Node) -> void:
	garden = g


## How likely `d` is to go and use `toy` in an idle moment: some of it for
## anyone, more for the kind of dino that would, more again if it's bored.
func keen(d: Dino, toy: Decor) -> float:
	var P: Dictionary = Tune.PASTIMES[toy.toy()]
	var k := 0.5
	for t in P.LIKES:
		k += float(P.LIKES[t]) * d.data.lean(t)
	if toy.toy() == "lounge":   # (the more tired, the better it looks)
		k *= 1.6 - d.data.rest / 100.0
	return float(P.CHANCE) * k * (1.0 + d.bored())


func use(d: Dino, toy: Decor, asked: bool) -> void:
	var kind := toy.toy()
	if d.action in ["cocoon", "carried"]:
		if asked and d.action == "cocoon":
			Game.say("%s is in its cocoon. Wait for it to open! 💙" % d.data.name)
		return
	if toy.user and is_instance_valid(toy.user) and toy.user != d:
		if asked:
			Game.say("%s is there right now. Wait for a turn!" % toy.user.data.name)
		return
	if asked and kind == "igloo" and d.data.rest < Tune.PASTIMES.igloo.NAP_BELOW:
		d.nap(toy)
		return
	if asked and kind != "lounge" and not d._ready_to_train("play"):
		return
	match kind:
		"castle": castle(d, toy, asked)
		"snowman": snowman(d, toy, asked)
		"igloo": peekaboo(d, toy, asked)
		"sled": sled(d, toy, asked)
		"lounge": lounge(d, toy, asked)
		"statue": statue(d, toy, asked)


# ---- Getting there ----

## Takes `toy` for itself and walks to a spot `gap` m from it: on the side it's
## coming from, or the nearest one it can stand on. -1 if it didn't get there.
func _go(d: Dino, toy: Decor, spot: Vector3, speed := 0.0) -> int:
	var job := d._start_job("to_toy")
	toy.user = d
	d._toy = toy
	if not await d._walk(job, spot, speed if speed > 0.0 else Tune.IDLE.WALK_SPEED * 1.4):
		return -1
	if not is_instance_valid(toy):   # (it's been put away)
		d._done(job)
		return -1
	d.action = "pastime"
	return job


## A spot `gap` m from the middle of `at`: toward `from`, or else the nearest way round it.
func beside(at: Vector3, gap: float, from: Vector3) -> Vector3:
	var a0 := atan2(from.x - at.x, from.z - at.z)
	for i in 13:
		var a := a0 + (i + 1) / 2 * (PI / 6.0) * (1.0 if i % 2 else -1.0)
		var p := at + Vector3(sin(a), 0, cos(a)) * gap
		if _standable(p) and GardenMap.side(p) == GardenMap.side(from):
			return p
	return garden.clamp_to_lawn(at + Vector3(sin(a0), 0, cos(a0)) * gap)


## Somewhere off to the left or right of it as you see it (whichever's nearer),
## so the dino isn't in the way of what it's doing.
func _aside(d: Dino, toy: Decor) -> Vector3:
	var right: Vector3 = garden.camera.global_basis.x * Vector3(1, 0, 1)
	return toy.position + right.normalized() * (5.0 if (d.position - toy.position).dot(right) >= 0.0 else -5.0) + Vector3(0, 0, 0.8)


func _standable(p: Vector3) -> bool:
	return GardenMap.on_lawn(p) and not garden.in_water(p, 0.3) and garden.off_hole(p).distance_to(p) < 0.05


## A few steps straight there, through a doorway or in under a roof (nothing's
## gone round). backward: facing the way it was.
func _step(d: Dino, job: int, to: Vector3, speed: float, backward := false) -> bool:
	d._run_in_place = true
	d._speed = speed
	var v := (to - d.position) * Vector3(1, 0, 1)
	if v.length() > 0.05 and not backward:
		d._face_goal = atan2(v.x, v.z)
	while true:
		await garden.get_tree().process_frame
		if not d._alive(job):
			return false
		v = (to - d.position) * Vector3(1, 0, 1)
		var s := speed * get_process_delta_time()
		if v.length() <= s:
			break
		d.position += v.normalized() * s
	d.position = Vector3(to.x, garden.ground_height(to), to.z)
	d._run_in_place = false
	return true


## If `p` is inside something with a doorway (an igloo, the bell's shrine), the
## spot just outside it. INF if it isn't. (dino.gd starts its walks with it.)
func way_out(p: Vector3) -> Vector3:
	for dc in garden.decor:
		if dc.toy() == "igloo" and Vector2(p.x - dc.position.x, p.z - dc.position.z).length() < dc.radius() - 0.05:
			return dc.to_global(Vector3(0, 0, dc.radius() + 0.45)) * Vector3(1, 0, 1)
	if garden._bell:
		var b: Vector3 = garden._bell.global_position
		if Vector2(p.x - b.x, p.z - b.z).length() < 1.4:
			return Vector3(b.x, 0, b.z + 2.0)
	return Vector3.INF


## It's had a nice time: happier, a little of whatever it trains, and a wish come true if that was it.
func _enjoyed(d: Dino, kind: String, asked: bool) -> void:
	var P: Dictionary = Tune.PASTIMES[kind]
	d.data.change("affection", P.AFFECTION)
	for stat in P.get("EXP", {}):
		Game.train(d.data, stat, P.EXP[stat])
	Game.live(d.data, P.LIVE)
	d._free_toy()
	if asked:
		Wishes.did(d.data, kind)


func _tell(d: Dino, asked: bool, text: String) -> void:
	if asked:
		Game.say(text)
	else:
		garden.nature._tell(d, text)


func _sand() -> Color:   # what flies up when something's dug or slid over
	return {"beach": Color("#f3dca6"), "frost": Color("#ffffff"), "neon": Color("#d7b3ff")}.get(Game.garden_id, Color("#efe3c4"))


# ---- Saying it without words ----

## Oh no. It freezes, stares at what it's done, looks one way and the other (did
## anybody see?), then shrinks, tail drooping, with a guilty peek at you.
func _guilty(d: Dino, job: int) -> bool:
	d._happy = 0.0
	d.strike({"head": 0.42}, true)
	if not await d._wait(job, 0.9):
		return false
	var ahead := d._face
	for look: float in [0.75, -0.75]:
		d.strike({"head": -0.08}, true)
		d._face_goal = ahead + look
		if not await d._wait(job, 0.5):
			return false
	d._sulk = 2.6   # (the wobbly mouth and the droopy tail)
	d.strike({"head": 0.3, "tilt": 0.6})
	d._cower_goal = 1.0
	d._face_goal = atan2(garden.camera_position().x - d.position.x, garden.camera_position().z - d.position.z)
	return await d._wait(job, 1.2)


## Look what I made! A step back, a head tilted this way and that, one last
## careful pat, and then up on its toes toward you, chest out and wings wide.
func _proud(d: Dino, job: int, toy: Decor, long: bool) -> bool:
	if long:
		var back: Vector3 = d.position + (d.position - toy.position).normalized() * 0.4
		if _standable(back) and not await _step(d, job, back, 1.2, true):
			return false
		for t: float in [1.0, -1.0]:
			d.strike({"tilt": t, "head": 0.12})
			if not await d._wait(job, 0.55):
				return false
		d.strike({})
		d._nod = 0.7
		toy.pat()
		Sfx.play("tap", 1.2)
		if not await d._wait(job, 0.45):
			return false
	d._face_toward(garden.camera_position())
	d._happy = 2.6
	d._love = 1.8
	d._twirl = 1.0
	d.hop(2.8)
	Sfx.play("pet", 1.1)
	if not await d._wait(job, 0.6):
		return false
	d.strike({"pitch": 0.2, "head": -0.12, "wings": 1.0})
	if not await d._wait(job, 1.1):
		return false
	d.strike({})
	return true


# ---- The sandcastle ----

## Pats and digs: the castle grows a little. A playful, brave or bossy one may
## not be able to help itself: a wiggle, a pounce… and then it has to build it
## all up again.
func castle(d: Dino, toy: Decor, asked: bool) -> void:
	var P: Dictionary = Tune.PASTIMES.castle
	var naughty: bool = garden._shot.has("splat") or randf() < P.POUNCE + 0.45 * maxf(d.data.lean("playful"), d.data.lean("bossy")) - 0.3 * d.data.lean("shy")
	var r := toy.radius()
	var job := await _go(d, toy, beside(toy.position, r + (1.9 if naughty else 0.75), _aside(d, toy)))
	if job < 0:
		return
	d._face_toward(toy.position)
	if naughty:
		d._crouch_goal = 1.0
		if not await d._wait(job, 1.1):
			return
		d._crouch_goal = 0.0
		if not await d.leap(job, toy.position, 1.1):
			return
		toy.flat_goal = 1.0
		Sfx.play("thud", 1.3)
		Sfx.play("splash", 1.4)
		for i in 3:
			garden.color_puff(toy.position + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)), Color("#f3dca6"), 9)
		d._happy = 1.6
		_tell(d, asked, "%s couldn't help itself. SPLAT went the sandcastle! 🏰💥" % d.data.name)
		if not await d._wait(job, 1.5):
			return
		if not await _guilty(d, job):
			return
		if not await _step(d, job, beside(toy.position, r + 0.75, _aside(d, toy)), 1.1):   # (off it, on tiptoe)
			return
		d._cower_goal = 0.0
		d._sulk = 0.0
		d.strike({})
		d._face_toward(toy.position)
	else:
		_tell(d, asked, "%s is working on the sandcastle. 🏖️" % d.data.name)
	for i in int(P.PATS):   # dig, dig, pat
		if not await d._wait(job, 0.5):
			return
		d._nod = 1.0
		if i % 2 == 1 and not d.has_hands():
			d.hop(1.4)
		var by: Vector3 = toy.position + (d.position - toy.position).normalized() * r * 0.8
		garden.color_puff(by + Vector3(0, 0.15, 0), Color("#f3dca6"), 4)
		Sfx.play("rustle", 1.3 + 0.08 * i)
		toy.pat()
		if naughty:
			toy.flat_goal = 1.0 - float(i + 1) / float(P.PATS)
	toy.flat_goal = 0.0
	if not await d._wait(job, 0.5):
		return
	garden.color_puff(toy.position + Vector3(0, 1.3, 0), Color("#ffe08a"), 8)
	var shot := "splat" if naughty else "castle"
	Snaps.take(garden, shot, [d, toy], Tune.BOOK.MOMENTS[shot].say % d.data.name, 1.2)
	if not await _proud(d, job, toy, naughty):
		return
	_enjoyed(d, "castle", asked)
	d._done(job, 1.6)


# ---- The snowman ----

## Bonks him (his head pops up, turns over in the air and lands back on), or
## sits down beside him for a while. Shy dinos find him easy to talk to.
func snowman(d: Dino, toy: Decor, asked: bool) -> void:
	var P: Dictionary = Tune.PASTIMES.snowman
	var bonk: bool = randf() < P.BONK + 0.4 * maxf(d.data.lean("playful"), d.data.lean("bossy")) - 0.6 * d.data.lean("shy")
	var side: float = 1.0 if (d.position - toy.position).dot(toy.global_basis.x) >= 0.0 else -1.0
	var spot: Vector3 = toy.position + toy.global_basis.x * side * (toy.radius() + 0.62) + toy.global_basis.z * 0.1
	if bonk or not _standable(spot):
		spot = beside(toy.position, toy.radius() + 1.0, _aside(d, toy))
	var job := await _go(d, toy, spot)
	if job < 0:
		return
	if bonk:
		d._face_toward(toy.position)
		if not await d._wait(job, 0.45):
			return
		d.butt()
		if not await d._wait(job, 0.3):
			return
		Sfx.play("bonk")
		toy.pop_head()
		garden.color_puff(toy.position + Vector3(0, 1.1, 0), Color.WHITE, 12)
		_tell(d, asked, "%s bonked the snowman, and his head popped right off! …and back on. ⛄" % d.data.name)
		d._tilt_goal = 1.0
		if not await d._wait(job, 1.1):
			return
		Sfx.play("pop")
		garden.color_puff(toy.position + Vector3(0, 1.0, 0), Color.WHITE, 6)
		d._tilt_goal = 0.0
		d._happy = 2.2
		d.hop(2.6)
		_enjoyed(d, "snowman", asked)
		d._done(job, 1.8)
		return
	_tell(d, asked, "%s is keeping the snowman company. ⛄💛" % d.data.name)
	d._face_goal = toy.global_rotation.y
	d.strike({"sit": 1.0, "pitch": 0.32, "head": 0.26, "tilt": side * 0.7})
	var left: float = randf_range(P.SECONDS[0], P.SECONDS[1])
	var i := 0
	while left > 0.0:
		if not await d._wait(job, 2.0):
			return
		left -= 2.0
		i += 1
		if i % 2 == 1:
			toy.wave()
		if i == 2:
			d._love = 2.0   # (its tail's a heart)
			Snaps.take(garden, "snowman", [d, toy], Tune.BOOK.MOMENTS.snowman.say % d.data.name, 0.3, 1.9)
			d._nod = 0.5
		d.data.change("rest", P.REST)
		if d.data.lean("shy") > 0.5 and i == 2:
			Game.live(d.data, "soothed")
	d._happy = 1.5
	_enjoyed(d, "snowman", asked)
	d._done(job, 1.0)


# ---- The igloo ----

func _door(toy: Decor) -> Vector3:
	return toy.to_global(Vector3(0, 0, toy.radius() + 0.45)) * Vector3(1, 0, 1)


## Crawling flat on its tummy, head down and wings tucked in: every dino fits through the tunnel like that (decor_models.py
## IGLOO). One with a tall crest pointing back (a blob that leans to Fly) keeps its chin up instead, so the crest goes under.
func _duck(d: Dino) -> Dictionary:
	var crest: float = d.data.leaning().get("fly", 0.0) if d.data.species == "blob" else 0.0
	return {"flop": 1.0, "head": lerpf(0.8, -0.35, crest), "tuck": 1.0}


## The middle of the igloo, under its dome.
func _inside(toy: Decor) -> Vector3:
	return toy.to_global(Vector3(0, 0, -0.45 * toy.fit())) * Vector3(1, 0, 1)


## In it goes… and out pops a head: BOO!
func peekaboo(d: Dino, toy: Decor, asked: bool) -> void:
	var P: Dictionary = Tune.PASTIMES.igloo
	var door := _door(toy)
	if not _standable(door):
		if asked:
			Game.say("%s can't get to the igloo's door. Try turning it, or moving it. 🧊" % d.data.name)
		return
	var job := await _go(d, toy, door)
	if job < 0:
		return
	_tell(d, asked, "%s crawled into the igloo… 👀" % d.data.name)
	var inside := _inside(toy)
	var peek: Vector3 = (toy.stand() + toy.global_basis.z * 1.45 * toy.fit()) * Vector3(1, 0, 1)   # (far enough out to clear the arch)
	d.strike(_duck(d))
	if not await _step(d, job, inside, 1.6):
		return
	d._face_goal = toy.global_rotation.y   # (turning round in there)
	for i in int(P.BOOS):
		if not await d._wait(job, randf_range(1.0, 2.2)):
			return
		if not await _step(d, job, peek, 4.2):
			return
		d.strike({"rear": 0.12, "head": -0.16, "wings": 1.0, "paws": 0.8, "tuck": 0.6 * float(d.data.leaning().get("fly", 0.0))})   # BOO! (up it pops, paws and wings out)
		d._happy = 1.3
		d.hop(1.6)
		Sfx.play("pop", 1.2 + 0.1 * i)
		for o: Dino in garden.dinos:   # whoever's out there jumps, and giggles
			if o != d and o.is_free() and o.position.distance_to(d.position) < P.NOTICED:
				o._face_toward(d.position)
				o.hop(2.8)
				o._happy = 1.4
				if i == 0:
					d.data.befriend(o.data, P.FRIENDS)
		if not await d._wait(job, 0.6):
			return
		d.strike({"flop": 0.4, "tilt": 0.8 if i % 2 else -0.8})   # (hehe)
		if not await d._wait(job, 0.8):
			return
		d.strike(_duck(d))
		if i < int(P.BOOS) - 1 and not await _step(d, job, inside, 2.6, true):
			return
	if not await _step(d, job, door, 1.8):
		return
	d.strike({})
	d._happy = 1.6
	d.hop(2.4)
	_enjoyed(d, "igloo", asked)
	d._done(job, 1.4)


## A sleepy dino (dino.gd nap) crawls in and lies down with its head out of the door.
func tuck_in(d: Dino, job: int, toy: Decor) -> bool:
	d.strike(_duck(d))
	if not await _step(d, job, _inside(toy), 1.4):
		return false
	d._face_goal = toy.global_rotation.y
	if not await d._wait(job, 0.5):
		return false
	return await _step(d, job, toy.stand() * Vector3(1, 0, 1), 1.2)


# ---- The sled ----

## Round it goes: a loop that starts and ends where the sled stands, as wide as
## there's room for. {} if there's no room at all.
func _loop(toy: Decor) -> Dictionary:
	var home := Vector3(float(toy.entry.x), 0, float(toy.entry.z))
	var face := float(toy.entry.get("rot", 0.0))
	for r: float in Tune.PASTIMES.sled.LOOPS:
		for s: float in [1.0, -1.0]:
			var mid := home + Vector3(cos(face), 0, -sin(face)) * r * s
			var ok := true
			for i in range(1, 28):
				var p := mid + (home - mid).rotated(Vector3.UP, s * TAU * i / 28.0)
				if not _standable(p) or garden.in_water(p, 0.7) or GardenMap.on_bridge(p, 0.6) or _in_the_way(p, toy):
					ok = false
					break
			if ok:
				return {"mid": mid, "r": r, "s": s, "home": home, "face": face}
	return {}


func _in_the_way(p: Vector3, toy: Decor) -> bool:
	for it in garden._solids():
		if it != toy and is_instance_valid(it) and Vector2(p.x - it.position.x, p.z - it.position.z).length() < it.radius() + 0.6:
			return true
	return false


func sled(d: Dino, toy: Decor, asked: bool) -> void:
	var P: Dictionary = Tune.PASTIMES.sled
	var way := _loop(toy)
	if way.is_empty():
		if asked:
			Game.say("There's no room for a ride here. Move the sled somewhere more open! 🛷")
		return
	var job := await _go(d, toy, beside(toy.position, toy.radius() + 0.5, d.position), Tune.IDLE.RUN_SPEED * 0.8)
	if job < 0:
		return
	d._face_toward(toy.position)
	d.hop(3.6)
	if not await d._wait(job, 0.22):
		return
	_ride(d, toy)
	d._face_goal = way.face
	d.strike({"sit": 1.0, "pitch": 0.3, "head": 0.24})
	_tell(d, asked, "%s hopped on the sled. Wheee! 🛷" % d.data.name)
	if not await d._wait(job, 0.7):
		return
	Sfx.play("wee")
	d._happy = 9.0
	var went := 0.0
	var speed := 0.6
	var all: float = TAU * way.r * float(P.ROUNDS)
	var puff := 0.0
	while went < all:
		await garden.get_tree().process_frame
		if not d._alive(job):
			return
		if not is_instance_valid(toy):
			d._done(job)
			return
		var delta := get_process_delta_time()
		speed = move_toward(speed, clampf((all - went) * 1.3, 0.5, float(P.SPEED)), delta * 3.2)
		went = minf(all, went + speed * delta)
		var a: float = way.s * went / float(way.r)
		toy.position = way.mid + (way.home - way.mid).rotated(Vector3.UP, a)
		toy.rotation.y = way.face + a
		toy.lean = -way.s * 0.10 * speed / float(P.SPEED)
		_ride(d, toy)
		d._face = toy.rotation.y
		d._face_goal = d._face
		puff += speed * delta
		if puff > 0.55:
			puff = 0.0
			garden.color_puff(toy.to_global(Vector3(randf_range(-0.3, 0.3), 0.08, -0.55)), _sand(), 3)
	toy.lean = 0.0
	toy.go_home()
	_ride(d, toy)
	d._happy = 2.0
	if not await d._wait(job, 0.6):
		return
	d.strike({})
	d.hop(3.4)
	d._perch_goal = 0.0
	if not await _step(d, job, beside(toy.position, toy.radius() + 0.5, garden.camera_position()), 3.0):
		return
	_enjoyed(d, "sled", asked)
	d._done(job, 1.4)


func _ride(d: Dino, toy: Decor) -> void:
	var at := toy.stand()
	d.position = Vector3(at.x, garden.ground_height(at), at.z)
	d._perch_goal = at.y


# ---- Lazing about ----

## Feet up in the deck chair, or a sploot on the towel or the cushion.
func lounge(d: Dino, toy: Decor, asked: bool) -> void:
	var P: Dictionary = Tune.PASTIMES.lounge
	var at := toy.stand()
	var ground := at * Vector3(1, 0, 1)
	var job := await _go(d, toy, beside(ground, 1.2 if at.y > 0.1 else 0.9, d.position))
	if job < 0:
		return
	if at.y > 0.1:
		d.hop(3.6)
	if not await _step(d, job, ground, 4.0 if at.y > 0.1 else 1.8):
		return
	d._perch_goal = at.y
	var chair: bool = toy.entry.id == "deck_chair"
	if toy.entry.id == "stone_bench":   # (lying along it, turned the way that shows its face)
		var along: float = toy.global_rotation.y + PI * 0.5
		var to_you: Vector3 = garden.camera_position() - d.position
		d._face_goal = along if to_you.dot(Vector3(sin(along), 0, cos(along))) >= 0.0 else along + PI
	else:
		d._face_goal = toy.global_rotation.y + (0.0 if chair else 0.28)
	var lie: Dictionary = {"sit": 1.0, "pitch": 0.55, "head": 0.42} if chair else {"flop": 1.0}
	d.strike(lie)
	_tell(d, asked, "%s is %s. 😌" % [d.data.name, {"deck_chair": "putting its feet up in the deck chair", "stone_bench": "stretched out on the bench"}.get(toy.entry.id, "lazing in the shade")])
	var left: float = randf_range(P.SECONDS[0], P.SECONDS[1]) * (1.0 if d.data.rest > 50.0 else 1.5)
	var i := 0
	while left > 0.0:
		if not await d._wait(job, 1.0):
			return
		left -= 1.0
		i += 1
		d.data.change("rest", P.REST)
		if i % 4 == 2:   # (eyes shut for a moment)
			d._blink = 1.6
		match i:      # a long, slow stretch, a sigh, and it melts into it
			2:
				d.strike(lie.merged({"head": -0.3, "wings": 0.7}, true))
				d._blink = 1.4
			4:
				d.strike(lie.merged({"head": 0.5 if chair else 0.22, "tilt": 0.5}, true))
				d._love = 1.6
			7:
				d.strike(lie)
	d.strike({})
	d._happy = 1.5
	if at.y > 0.1:
		d.hop(3.0)
	d._perch_goal = 0.0
	if not await _step(d, job, beside(ground, 1.3, garden.camera_position()), 2.6):
		return
	_enjoyed(d, "lounge", asked)
	d._done(job, 1.0)


# ---- The broken pillar ----

const POSES := [
	{"rear": 0.75, "paws": 1.0, "wings": 1.0, "head": 0.1},           # the hero
	{"sit": 1.0, "pitch": 0.42, "head": 0.42, "paw": 1.0},            # the thinker
	{"paw": 1.0, "head": -0.34, "wings": 0.8, "pitch": 0.08},         # gazing into the distance
	{"flop": 1.0, "head": -0.2, "tilt": 0.8},                         # the lounging noble
]

func statue(d: Dino, toy: Decor, asked: bool) -> void:
	var P: Dictionary = Tune.PASTIMES.statue
	var job := await _go(d, toy, beside(toy.position, toy.radius() + 0.7, d.position))
	if job < 0:
		return
	d._face_toward(toy.position)
	d._crouch_goal = 1.0
	if not await d._wait(job, 0.5):
		return
	d._crouch_goal = 0.0
	d._perch_goal = toy.stand().y
	if not await d.leap(job, toy.position, 1.0):
		return
	_tell(d, asked, "%s is a statue now. Very noble. 🏛️" % d.data.name)
	var first := randi()
	for i in int(P.POSES):
		var view: Vector3 = garden.camera_position() - d.position
		d._face_goal = atan2(view.x, view.z) + randf_range(-0.7, 0.7)
		d.strike(POSES[(first + i) % POSES.size()], true)
		Sfx.play("pick", 0.9 + 0.12 * i)
		if not await d._wait(job, 0.7):
			return
		garden.color_puff(d.position + Vector3(0, 1.9, 0), Color("#ffe9a8"), 6)
		if not await d._wait(job, randf_range(P.HOLD[0], P.HOLD[1])):
			return
	var cheered := false
	for o: Dino in garden.dinos:   # an audience
		if o != d and o.is_free() and o.position.distance_to(d.position) < P.NOTICED:
			o._face_toward(d.position)
			o._happy = 1.6
			o.hop(2.4)
			cheered = true
	d.strike({})
	d._happy = 2.0
	if cheered:
		Sfx.play("cheer", 1.1)
	if not await d._wait(job, 0.5):
		return
	d._perch_goal = 0.0
	if not await d.leap(job, beside(toy.position, toy.radius() + 0.8, garden.camera_position()), 0.6):
		return
	_enjoyed(d, "statue", asked)
	d._done(job, 1.2)


# ---- The temple's bell ----

## In under the roof, and up: BONG.
func bell(d: Dino) -> void:
	var b: Vector3 = garden._bell.global_position
	var under := Vector3(b.x, 0, b.z)
	var front := under + Vector3(0, 0, 2.0)
	if garden.has_meta("ringer") and is_instance_valid(garden.get_meta("ringer")) and garden.get_meta("ringer").action == "pastime" or not _standable(front):
		return
	var job := d._start_job("to_toy")
	if not await d._walk(job, front, Tune.IDLE.WALK_SPEED * 1.4):
		return
	d.action = "pastime"
	garden.set_meta("ringer", d)
	d._perch_goal = Tune.PASTIMES.bell.STEP
	if not await _step(d, job, under, 1.8):
		return
	d._face_goal = 0.0   # (so you see its face)
	d._head_goal_up = 1.0
	if not await d._wait(job, 0.35):
		return
	d._crouch_goal = 1.0
	if not await d._wait(job, 0.9):
		return
	d._crouch_goal = 0.0
	d._head_goal_up = 0.0
	var g := 14.0   # (dino.gd's gravity: just high enough for its head to reach the bell)
	var up := maxf(0.5, b.y - Tune.PASTIMES.bell.HANGS - Tune.PASTIMES.bell.STEP - d.height())
	d.hop(sqrt(2.0 * g * up), true)
	if not await d._wait(job, sqrt(2.0 * up / g)):
		return
	Sfx.play("bonk", 1.2)
	garden.color_puff(b - Vector3(0, Tune.PASTIMES.bell.HANGS, 0), Color("#ffe08a"), 8)
	garden.ring_bell(d)
	if not await d._wait(job, 0.9):
		return
	d._happy = 2.2
	if not await d._wait(job, 0.8):
		return
	d._perch_goal = 0.0
	if not await _step(d, job, front, 2.0):
		return
	_enjoyed(d, "bell", false)
	d._done(job, 1.2)
