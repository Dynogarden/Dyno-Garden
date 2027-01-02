class_name Nature
extends Node
## What a dino's personality makes it do (Tune.NATURE; how it grows and passes
## on is in dino_data.gd "Personality"). Curious dinos sniff at things and
## come to see what's new; shy ones hide when startled and keep close to their
## favorite; brave ones go first, lead walks and check on frightened friends.
## Some bring out things in each other: a brave dino coaxes a shy one along,
## two playful ones play pranks, a bossy one hogs a nest until someone objects.
## And they come to say hi when you open the game, in their own way.
## The garden asks `think` whenever a dino wonders what to do next (dino.gd).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var garden: Node
var _news := []           # things you've just placed: [{"node", "until", "seen": {id: true}}]
var _last := {}           # when each thing last happened: "what" or "what|id" -> seconds
var _prey: Dino            # who's about to be pranked (nobody calls it away just then)
var _soothed := {}        # hiding dinos someone's come to look after: id -> true
var _t := 0.0

static var _greeted := {} # garden -> when its dinos last came to say hi (ms)


func setup(g: Node) -> void:
	garden = g


func _process(delta: float) -> void:
	_t += delta


## True (and it's noted) if `what` hasn't happened for `gap` seconds.
func _due(what: String, gap: float) -> bool:
	if _t - float(_last.get(what, -9999.0)) < gap:
		return false
	_last[what] = _t
	return true


## Says it on screen: always for the dino you've chosen, now and then for others.
func _tell(d: Dino, text: String) -> void:
	if d == garden.chosen or _t - float(_last.get("told", -9999.0)) > Tune.NATURE.TELL_GAP:
		_last["told"] = _t
		Game.say(text)


# ---- What to do next ----

## Something in its nature to do now? Then it's off doing it (true).
func think(d: Dino) -> bool:
	var N: Dictionary = Tune.NATURE
	if d.data.rest < N.TIRED or d.data.fullness < N.HUNGRY or d._sulk > 0.0:
		return false   # (nobody's quite themselves tired or hungry)
	var curious := d.data.lean("curious")
	var shy := d.data.lean("shy")
	var brave := d.data.lean("brave")
	_news = _news.filter(func(n): return n.until > _t and is_instance_valid(n.node) and n.node.is_inside_tree())
	for n in _news:
		if n.seen.has(d.data.id) or n.node.has_meta("held") or not _near(d, n.node.position, N.NEWS_REACH):
			continue
		if shy > 0.4 and shy > brave and n.seen.is_empty():
			continue   # (somebody else first)
		if randf() < N.NEWS_CHANCE * maxf(curious, maxf(brave, 0.15)):
			n.seen[d.data.id] = true
			if inspect_spot(d, n.node) != Vector3.INF:
				inspect(d, n.node, true)
				return true
	if randf() < N.INSPECT[0] + N.INSPECT[1] * curious:
		var thing := _something(d.position, N.INSPECT_REACH)
		if thing and inspect_spot(d, thing) != Vector3.INF:
			inspect(d, thing)
			return true
	if randf() < N.CLING * shy:
		var pal := favorite(d)
		if pal and pal.position.distance_to(d.position) > 1.8 and GardenMap.side(pal.position) == GardenMap.side(d.position):
			keep_close(d, pal)
			return true
	if d.data.baby:
		return false
	if randf() < N.LEAD * brave and _due("lead", N.LEAD_GAP):
		var pals := _pals(d, 12.0, N.LEAD_REACH).slice(0, 2)
		if not pals.is_empty():
			lead(d, pals)
			return true
		_last.erase("lead")
	if brave > 0.3 and randf() < N.COAX * brave:
		var timid := _pals(d, 0.0, N.LEAD_REACH).filter(func(o): return o.data.is_shy() and o.data.lean("shy") > o.data.lean("brave"))
		if not timid.is_empty():
			var thing := _something(timid[0].position, 9.0, 3.0)
			if thing and _due("coax", N.COAX_GAP):
				coax(d, timid[0], thing)
				return true
	if d.data.lean("playful") >= N.PRANK_FROM and randf() < N.PRANK * d.data.lean("playful"):
		var mates := _pals(d, 0.0, N.LEAD_REACH).filter(func(o): return o.data.lean("playful") >= N.PRANK_FROM and not o.data.baby)
		if not mates.is_empty():
			var on: Array = garden.dinos.filter(func(o): return o != d and o != mates[0] and o.action == "idle" and not o.data.baby and not o.data.is_shy() \
				and _near(d, o.position, N.LEAD_REACH) and d.data.friendship(o.data) > -10.0)
			if not on.is_empty() and _due("prank", N.PRANK_GAP):
				prank(d, mates[0], on.pick_random())
				return true
	var bossy := d.data.lean("bossy")
	if bossy >= N.HOG_FROM and randf() < N.HOG * bossy:
		var nests: Array = garden.decor.filter(func(dc): return dc.info.get("use", "") == "nap" and not dc.has_meta("held") and not _taken(dc) and _near(d, dc.position, 14.0))
		if nests.is_empty():
			nests = garden.plants.filter(func(p): return p.is_tree() and p.grown() and not p.has_meta("held") and _near(d, p.position, 14.0))
		if not nests.is_empty() and _due("hog", N.HOG_GAP):
			hog(d, nests.pick_random())
			return true
	return false


func _taken(dc: Node) -> bool:
	return dc.user != null and is_instance_valid(dc.user)


## Close enough, and on this side of the river.
func _near(d: Dino, p: Vector3, reach: float) -> bool:
	return d.position.distance_to(p) < reach and GardenMap.side(p) == GardenMap.side(d.position)


## Others free to join in who get along with `d` this well, nearest first.
func _pals(d: Dino, friends_at: float, reach: float) -> Array:
	var out: Array = garden.dinos.filter(func(o): return o != d and o != _prey and o.action in ["idle", "walk"] and o._sulk <= 0.0 and o.data.rest > 35.0 and o.data.fullness > 25.0 \
		and _near(d, o.position, reach) and d.data.friendship(o.data) >= friends_at)
	out.sort_custom(func(a, b): return a.position.distance_to(d.position) < b.position.distance_to(d.position))
	return out


## The one it's closest to, if they're about (null if it has no friend here).
func favorite(d: Dino) -> Dino:
	var best: Dino = null
	for o: Dino in garden.dinos:
		if o == d or o.is_asleep() or o.action in ["cocoon", "carried"] or d.data.friendship(o.data) < 12.0:
			continue
		if best == null or d.data.friendship(o.data) > d.data.friendship(best.data):
			best = o
	return best


## Something worth a look near `p`: a decoration, a plant, an egg.
func _something(p: Vector3, reach: float, least := 0.0) -> Node3D:
	var all := []
	for it in garden.items() + garden.eggs:
		if not is_instance_valid(it) or it.has_meta("held"):
			continue
		var far: float = it.position.distance_to(p)
		if far > reach or far < least or GardenMap.side(it.position) != GardenMap.side(p):
			continue
		if it is Decor and (_taken(it) or it.is_fence() or it.entry.id == "scn_tufts" and randf() < 0.8):
			continue
		all.append(it)
	all.shuffle()
	for it in all.slice(0, 6):
		if beside(it.position, _size_of(it) + 0.6, p) != Vector3.INF:
			return it
	return null


func _size_of(it: Node) -> float:
	return it.radius() if it.has_method("radius") else 0.4


func _called(it: Node) -> String:
	return "egg" if it is Egg else Plant.called(Plant.kind_of(it.entry)).to_lower()


## Dry, clear ground `r` m from `p`, on the side `from` is on if it can be (INF if there's none).
func beside(p: Vector3, r: float, from: Vector3) -> Vector3:
	var a := atan2(from.x - p.x, from.z - p.z)
	for k in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
		var s := p + Vector3(sin(a + k), 0, cos(a + k)) * r
		if GardenMap.on_lawn(s) and not garden.in_water(s, 0.3) and GardenMap.side(s) == GardenMap.side(from) and not garden.blocked(s, 0.1):
			return Vector3(s.x, 0, s.z)
	return Vector3.INF


# ---- Curious ----

## Where it stands to sniff at something: its nose just reaching (INF: it can't get there).
func inspect_spot(d: Dino, thing: Node3D) -> Vector3:
	var r := _size_of(thing)
	return beside(thing.position, maxf(r + 0.15, r * 0.8 + d.nose() * 0.75), d.position)


## Goes over and has a good sniff. `is_new`: you've only just put it there. A
## shy dino creeps up, jumps back, and tries again.
func inspect(d: Dino, thing: Node3D, is_new := false) -> void:
	var spot := inspect_spot(d, thing)
	if spot == Vector3.INF:
		return
	var job := d._start_job("inspect")
	var what := _called(thing)
	var timid := d.data.is_shy() and d.data.lean("shy") > d.data.lean("brave")
	if is_new:
		_tell(d, "%s %s the new %s. 🔍" % [d.data.name, "creeps up to look at" if timid else ("marches right up to" if d.data.lean("brave") > d.data.lean("curious") else "trots over to look at"), what])
	if not await d._walk(job, spot, Tune.IDLE.WALK_SPEED * (0.7 if timid else (1.6 if is_new else 1.1))):
		d._done(job)
		return
	if not is_instance_valid(thing) or not thing.is_inside_tree():
		d._done(job)
		return
	d._face_toward(thing.position)
	d._tilt_goal = [1.0, -1.0].pick_random()   # hm? What's this?
	if not await d._wait(job, 0.7):
		return
	d._tilt_goal = 0.0
	if not is_instance_valid(thing):
		d._done(job)
		return
	if timid and (is_new or randf() < 0.5):
		if not await d._wait(job, 0.7):
			return
		if not is_instance_valid(thing):   # (you've put it away again)
			d._done(job)
			return
		d.hop(1.8)
		var back: Vector3 = garden.clamp_to_lawn(d.position + (d.position - thing.position).normalized() * 0.6)
		if not await d._walk(job, back, Tune.IDLE.RUN_SPEED) or not is_instance_valid(thing):
			d._done(job)
			return
		d._face_toward(thing.position)
		if not await d._wait(job, 1.1) or not await d._walk(job, spot, Tune.IDLE.WALK_SPEED * 0.6) or not is_instance_valid(thing):
			d._done(job)
			return
		d._face_toward(thing.position)
	# Nose down for a sniff or three.
	d._munch_goal = 0.0 if d.has_hands() else 0.7
	d._stoop_goal = 0.8 if d.has_hands() else 0.0
	for i in randi_range(2, 4):
		if not await d._wait(job, 0.55):
			return
		d._nod = 0.7
	d._munch_goal = 0.0
	d._stoop_goal = 0.0
	if not await d._wait(job, 0.4):
		return
	if "flower" in what and randf() < 0.3:
		Sfx.play("sneeze", 1.25)
		d._butt_t = 0.0
		d.hop(1.6)
		garden.float_text(d, "🌼", Color.WHITE)
		_tell(d, "%s sniffed the flowers… achoo! 🌼" % d.data.name)
	elif what == "egg":
		garden.float_text(d, "♪", Color("#ffd166"))
		_tell(d, "%s listens to the egg. Is somebody in there? 🥚" % d.data.name)
	else:
		garden.float_text(d, "✨", Color("#ffd166"))
		d._happy = 1.4
	Game.live(d.data, "inspect")
	d._done(job, 1.2)
	if is_new and is_instance_valid(thing) and thing is Decor and thing.toy() != "" and not _taken(thing) and d.data.lean("brave") >= 0.3:
		d.play_with_toy(thing, false)   # …and right on it


## You've put something down: the bravest or most curious comes at once.
func placed(node: Node3D) -> void:
	if Tune.DECOR[node.entry.id].get("tiny", false) or node.entry.id == "fence":
		return
	var n := {"node": node, "until": _t + Tune.NATURE.NEWS_S, "seen": {}}
	_news.append(n)
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(node) or not node.is_inside_tree() or node.has_meta("held"):
		return
	var first: Dino = null
	var most := 0.25
	for o: Dino in garden.dinos:
		var keen := maxf(o.data.lean("brave") * 1.1, o.data.lean("curious"))
		if o.action in ["idle", "walk"] and o.data.rest > Tune.NATURE.TIRED and _near(o, node.position, 22.0) and keen > most:
			first = o
			most = keen
	if first:
		n.seen[first.data.id] = true
		inspect(first, node, true)


# ---- Shy ----

## Something sudden at `at` (the ball flying past, a tree getting bashed, the
## bell): shy dinos near it bolt and hide.
func startle(at: Vector3, reach: float, by: Dino = null) -> void:
	var hid := 0
	for d: Dino in garden.dinos:
		if d == by or hid >= 2 or not d.action in ["idle", "walk"] or d.position.distance_to(at) > reach:
			continue
		if randf() < d.data.lean("shy") * Tune.NATURE.STARTLE and _due("startle|" + d.data.id, Tune.NATURE.STARTLE_GAP):
			hid += 1
			hide(d, at)


## Bolts behind its best friend, a tree or something big, and peeks out until
## it feels safe again. A brave dino may come and see if it's all right.
func hide(d: Dino, at: Vector3) -> void:
	var job := d._start_job("hide")
	_soothed.erase(d.data.id)
	d._face_toward(at)
	d.hop(2.4)
	Sfx.play("eek", 1.3)
	d.strike({"head": -0.3, "wings": 1.0})   # (a jump, wide open wings, and off)
	if not await d._wait(job, 0.35):
		return
	d.strike({})
	var pal := favorite(d)
	var spot := Vector3.INF
	var behind := ""
	if pal and _near(d, pal.position, 8.0) and d.data.friendship(pal.data) >= 30.0:
		spot = _behind(pal.position, 1.1, at)
		if spot != Vector3.INF:
			behind = pal.data.name
	if spot == Vector3.INF:
		for it in _big_things(d, 9.0):
			spot = _behind(it.position, _size_of(it) + 0.75, at)
			if spot != Vector3.INF:
				behind = "the " + _called(it)
				break
	if spot == Vector3.INF:
		spot = garden.clamp_to_lawn(d.position + (d.position - at).normalized() * 4.0)
	if not await d._walk(job, spot, Tune.IDLE.RUN_SPEED):
		d._done(job)
		return
	d._cower_goal = 1.0
	d._face_toward(at)
	if behind != "":
		_tell(d, "%s got a fright and is hiding behind %s. 🫣" % [d.data.name, behind])
	Game.live(d.data, "scared")
	_send_help(d)
	for i in randi_range(5, 8):
		if not await d._wait(job, 1.0):
			return
		if _soothed.has(d.data.id):
			break
		d._face_goal = atan2(at.x - d.position.x, at.z - d.position.z) + randf_range(-0.5, 0.5)
	d._cower_goal = 0.0
	await d._wait(job, 0.6)
	d._done(job, 1.0)


## Things near it that a dino could hide behind, nearest first.
func _big_things(d: Dino, reach: float) -> Array:
	var big: Array = garden.items().filter(func(it): return _size_of(it) >= 0.6 and not (it is Plant and not it.is_big()) and not Tune.DECOR[it.entry.id].get("walk_over", false) and not it.has_meta("held") and _near(d, it.position, reach))
	big.sort_custom(func(a, b): return a.position.distance_to(d.position) < b.position.distance_to(d.position))
	return big


## The far side of `p` from something at `from`, `r` m off (INF: no room there).
func _behind(p: Vector3, r: float, from: Vector3) -> Vector3:
	var away := (p - from) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	var s := beside(p, r, p + away * 3.0)
	return s if s != Vector3.INF and (s - p).normalized().dot(away) > 0.3 else Vector3.INF


## The bravest one about goes to see if a frightened dino is all right.
func _send_help(d: Dino) -> void:
	var best: Dino = null
	for o in _pals(d, 0.0, Tune.NATURE.LEAD_REACH):
		if o.data.lean("brave") >= 0.3 and not o.data.baby and (best == null or o.data.lean("brave") > best.data.lean("brave")):
			best = o
	if best:
		comfort(best, d)


func comfort(b: Dino, d: Dino) -> void:
	var job := b._start_job("comfort")
	if not await b._wait(job, 0.8):
		return
	var spot := beside(d.position, 0.75, b.position) if is_instance_valid(d) else Vector3.INF
	if spot == Vector3.INF or not await b._walk(job, spot, Tune.IDLE.WALK_SPEED * 1.5) or not is_instance_valid(d) or d.action != "hide":
		b._done(job)
		return
	b._face_toward(d.position)
	d._face_toward(b.position)
	b._nod = 1.0
	b._happy = 1.2
	garden.float_text(b, "💛", Color("#ffd166"))
	if not await b._wait(job, 0.9) or not is_instance_valid(d):
		b._done(job)
		return
	_soothed[d.data.id] = true
	d._happy = 1.5
	Sfx.play("pet")
	var level: String = b.data.befriend(d.data, 4.0)
	Game.live(b.data, "comfort")
	Game.live(d.data, "soothed")
	_tell(b, "%s went to check on %s. All better! 💛%s" % [b.data.name, d.data.name, (" %s now." % level) if level != "" else ""])
	b._done(job, 1.5)


## Pads along beside its favorite for a while.
func keep_close(d: Dino, pal: Dino) -> void:
	var job := d._start_job("follow")
	for i in randi_range(4, 7):
		if not is_instance_valid(pal) or pal.is_asleep() or pal.action in ["cocoon", "carried"] or GardenMap.side(pal.position) != GardenMap.side(d.position):
			break
		if pal.position.distance_to(d.position) > 1.9:
			var spot := beside(pal.position, 0.8, d.position)
			if spot == Vector3.INF or not await d._walk(job, spot, Tune.IDLE.WALK_SPEED * 1.3):
				break
			if not is_instance_valid(pal):
				break
			d._face_toward(pal.position)
			if i == 0:
				garden.float_text(d, "♪", Color("#7fb8f0"))
				d._happy = 0.8
		if not await d._wait(job, 1.6):
			return
	if is_instance_valid(pal):
		d.data.befriend(pal.data, 0.5)
	d._done(job)


# ---- Brave ----

## "This way!" It sets off somewhere far, and its friends come along.
func lead(d: Dino, pals: Array) -> void:
	var to: Vector3 = d.position
	for i in 10:
		var p: Vector3 = garden.random_lawn_point(d.position)
		if p.distance_to(d.position) > to.distance_to(d.position):
			to = p
	var job := d._start_job("lead")
	d.hop(2.6)
	garden.float_text(d, "🚩", Color.WHITE)
	_tell(d, "%s leads the way! %s along. 🚩" % [d.data.name, "%s tags" % pals[0].data.name if pals.size() == 1 else "%s and %s tag" % [pals[0].data.name, pals[1].data.name]])
	for i in pals.size():
		_tag_along(pals[i], d, 1.4 * (i + 1))
	if not await d._wait(job, 0.8):
		return
	if not await d._walk(job, to, Tune.IDLE.WALK_SPEED * 1.35):
		d._done(job)
		return
	for i in 14:   # (till they've all caught up)
		if not await d._wait(job, 0.4):
			return
		if pals.all(func(o): return not is_instance_valid(o) or o.action != "tag_along" or o.position.distance_to(d.position) < 3.2):
			break
	d.hop(3.0)
	d._happy = 2.0
	for o in pals:
		if is_instance_valid(o) and o.action == "tag_along":
			o.hop(2.6)
			o._happy = 2.0
			o._face_toward(d.position)
			d.data.befriend(o.data, 2.5)
			Game.live(o.data, "explore")
	Game.live(d.data, "explore")
	d._done(job, 2.0)


## Follows `leader` for as long as it's leading, `gap` m behind.
func _tag_along(d: Dino, leader: Dino, gap: float) -> void:
	var job := d._start_job("tag_along")
	d.hop(2.0)
	if not await d._wait(job, 1.0):
		return
	while is_instance_valid(leader) and leader.action == "lead":
		var off := (d.position - leader.position) * Vector3(1, 0, 1)
		if off.length() > gap + 0.4:
			if not await d._walk(job, garden.clamp_to_lawn(leader.position + off.normalized() * gap), Tune.IDLE.WALK_SPEED * 1.5):
				d._done(job)
				return
		elif not await d._wait(job, 0.25):
			return
	d._done(job, 1.5)


# ---- Brave and shy ----

## A brave dino talks a shy one into coming to see something: a few steps, a
## look back, a few more.
func coax(b: Dino, s: Dino, thing: Node3D) -> void:
	var job := b._start_job("coax")
	var to_it := beside(thing.position, _size_of(thing) + 0.8, s.position)
	var by_it := beside(s.position, 0.75, b.position)
	if to_it == Vector3.INF or by_it == Vector3.INF or not await b._walk(job, by_it, Tune.IDLE.WALK_SPEED * 1.2) or not is_instance_valid(s) or not s.is_free():
		b._done(job)
		return
	b._face_toward(s.position)
	b._nod = 1.0
	var sjob := s._start_job("tag_along")
	s._face_toward(b.position)
	s._cower_goal = 0.6
	var ok: bool = await b._wait(job, 0.45)
	if ok and is_instance_valid(thing):   # come on! A look over there, and a wave of its paw
		b._face_toward(thing.position)
		b._happy = 1.6
		ok = await b._wait(job, 0.6)
	if ok and is_instance_valid(s):
		b._face_toward(s.position)
	for wave in 3:
		b.strike({"rear": 0.2, "paw": 1.0, "tilt": 1.4, "head": -0.3, "wings": 0.7} if ok else {})
		ok = ok and await b._wait(job, 0.28)
		b.strike({"paw": 0.2, "tilt": 0.4, "head": 0.16} if ok else {})
		ok = ok and await b._wait(job, 0.2)
	if ok:
		b.strike({})
	var start := s.position if is_instance_valid(s) else Vector3.ZERO
	for i in 3:   # a bit of the way, wait for it, a bit more
		if not ok or not is_instance_valid(s) or not s._alive(sjob):
			ok = false
			break
		var k := (i + 1) / 3.0
		ok = await b._walk(job, garden.clamp_to_lawn(start.lerp(to_it, k)), Tune.IDLE.WALK_SPEED)
		if not ok or not is_instance_valid(s) or not s._alive(sjob):
			ok = false
			break
		b._face_toward(s.position)
		s._chase(sjob, garden.clamp_to_lawn(start.lerp(to_it, k) + (start - to_it).normalized() * 1.2), Tune.IDLE.WALK_SPEED * 0.8)
		for w in 16:   # (it takes its time)
			ok = ok and await b._wait(job, 0.3)
			if not ok or not is_instance_valid(s) or not s._walking:
				break
		if ok and is_instance_valid(s) and s._alive(sjob):
			s._cower_goal = 0.6 - 0.2 * (i + 1)
	if not ok or not is_instance_valid(thing):
		if is_instance_valid(s):
			s._done(sjob)
		b._done(job)
		return
	s._cower_goal = 0.0
	s._face_toward(thing.position)
	b.hop(2.4)
	s.hop(2.2)
	s._happy = 2.5
	b._happy = 2.0
	Sfx.play("pet", 1.1)
	garden.float_text(s, "✨", Color("#ffd166"))
	var level: String = b.data.befriend(s.data, 4.0)
	_tell(b, "%s talked %s into coming to see the %s. 💛%s" % [b.data.name, s.data.name, _called(thing), (" %s now." % level) if level != "" else ""])
	Game.live(s.data, "coaxed")
	Game.live(b.data, "comfort")
	s._done(sjob, 1.5)
	b._done(job, 2.0)
	if thing is Decor and thing.toy() == "bounce" and not _taken(thing):
		s.play_with_toy(thing, false)


# ---- Two playful ones ----

## They tiptoe up behind somebody… BOO!
func prank(a: Dino, b: Dino, on: Dino) -> void:
	var back := on.position - Vector3(sin(on._face), 0, cos(on._face)) * 1.35
	var side := Vector3(cos(on._face), 0, -sin(on._face)) * 0.6
	var job := a._start_job("prank")
	if garden.in_water(back, 0.4) or not GardenMap.on_lawn(back) or garden.blocked(back, 0.2):
		_last.erase("prank")
		a._done(job)
		return
	var bjob := b._start_job("prank")
	on._next_think = maxf(on._next_think, on._t + 9.0)   # (it's miles away)
	_prey = on
	garden.float_text(a, "🤫", Color.WHITE)
	a._cower_goal = 0.5
	b._cower_goal = 0.5
	b._chase(bjob, garden.clamp_to_lawn(back - side), Tune.IDLE.WALK_SPEED * 1.1)
	var there: bool = await a._walk(job, garden.clamp_to_lawn(back + side), Tune.IDLE.WALK_SPEED * 1.1)
	for i in 12:
		if not there or not is_instance_valid(b) or not b._walking:
			break
		there = await a._wait(job, 0.25)
	if there and _still_there(a, b, bjob, on):
		a._face_toward(on.position)
		b._face_toward(on.position)
		there = await a._wait(job, 0.7)
	_prey = null
	if not there or not _still_there(a, b, bjob, on):
		if is_instance_valid(b):
			b._done(bjob)
		a._done(job)
		return
	a._cower_goal = 0.0
	b._cower_goal = 0.0
	a.hop(3.2)
	b.hop(3.2)
	for d: Dino in [a, b]:   # up they pop, paws and wings out
		d.strike({"rear": 0.45, "head": 0.1, "wings": 1.0, "paws": 1.0})
	Sfx.play("eek")
	var ojob := on._start_job("boo")
	on.hop(4.0)
	on.strike({"wings": 1.0, "head": -0.3, "paws": 1.0})
	there = await a._wait(job, 0.8)
	if there:
		a.strike({})
	if is_instance_valid(b) and b._alive(bjob):
		b.strike({})
	if is_instance_valid(on) and on._alive(ojob):
		on.strike({})
	if not there or not is_instance_valid(on) or not is_instance_valid(b):
		if is_instance_valid(on):
			on._done(ojob)
		if is_instance_valid(b):
			b._done(bjob)
		a._done(job)
		return
	a._happy = 2.5
	b._happy = 2.5
	on._face_toward(a.position)
	garden.float_text(b, "😆", Color.WHITE)
	var good_sport: bool = on.data.lean("playful") > 0.3 or a.data.friendship(on.data) >= 12.0
	a.data.befriend(b.data, 2.5)
	for d in [a, b]:
		Game.live(d.data, "prank")
	if good_sport:
		on._happy = 2.0
		a.data.befriend(on.data, 1.5)
		b.data.befriend(on.data, 1.5)
		_tell(a, "%s and %s snuck up on %s… BOO! 😆" % [a.data.name, b.data.name, on.data.name])
	else:
		on._shake_no = 1.0
		a.data.befriend(on.data, -1.0)
		garden.float_text(on, "💢", Color("#e5533d"))
		_tell(a, "%s and %s snuck up on %s, who isn't amused. 💢" % [a.data.name, b.data.name, on.data.name])
	var chase: bool = good_sport and on._alive(ojob) and on.data.lean("playful") > 0.3 and on.data.rest > 35.0
	b._done(bjob, 1.5)
	on._done(ojob, 1.0)
	a._done(job, 1.5)
	if chase:
		on.play_with(a)   # just you wait!


func _still_there(a: Dino, b: Dino, bjob: int, on: Dino) -> bool:
	return is_instance_valid(on) and is_instance_valid(b) and on.action == "idle" and b._alive(bjob) and a.position.distance_to(on.position) < 2.6


# ---- Bossy ----

## MINE. It plants itself in the best nest (or under a tree) and won't share,
## until somebody who's had enough comes to say so.
func hog(d: Dino, spot: Node3D) -> void:
	var nest: Decor = spot as Decor
	var job := d._start_job("hog")
	if nest:
		nest.user = d
		d._toy = nest   # (it's let go of whenever it does something else)
	var at := spot.position if nest else beside(spot.position, _size_of(spot) + 0.7, garden.camera_position())
	if at == Vector3.INF or not await d._walk(job, at, Tune.IDLE.WALK_SPEED * 1.2) or not is_instance_valid(spot):
		_let_go(d, nest)
		d._done(job)
		return
	if nest:
		d._perch_goal = 0.1
	d._face_toward(garden.camera_position())
	d.hop(1.8)
	d.strike({"pitch": 0.14, "head": -0.16, "wings": 1.0}, true)   # MINE: chest out, wings wide…
	Sfx.play("thud", 1.5)
	var what := _called(spot)
	_tell(d, "%s has claimed the %s, and won't let anyone else near it. 😤" % [d.data.name, what])
	if not await d._wait(job, 1.3):
		return
	d.strike({})   # …and there it stays
	var left: float = Tune.NATURE.HOG_S
	while left > 0.0:
		if not await d._wait(job, 2.0):
			return
		left -= 2.0
		if not is_instance_valid(spot) or not spot.is_inside_tree() or spot.has_meta("held"):
			break
		if fmod(left, 6.0) < 2.0:
			d._shake_no = 0.6   # (still mine)
			d.gesture({"pitch": 0.14, "head": -0.16, "wings": 1.0}, 0.9)
		if left > Tune.NATURE.HOG_S - 6.0:
			continue
		for o in _pals(d, -100.0, 13.0):
			if o.data.baby or d.data.friendship(o.data) >= 55.0 or not (o.data.lean("brave") > 0.3 or o.data.rest < 60.0) or randf() > Tune.NATURE.OBJECT:
				continue
			var gave_in: bool = await _object(o, d, job, what)
			if not d._alive(job):
				return
			if not gave_in:
				left = minf(left, 8.0)   # (it's made its point, more or less)
				break
			_let_go(d, nest)
			d._perch_goal = 0.0
			if is_instance_valid(o) and nest and is_instance_valid(nest) and o.data.rest < 60.0 and o.is_free():
				o.nap(nest)
			var off: Vector3 = d.position + ((d.position - o.position) * Vector3(1, 0, 1)).normalized() * 3.5 if is_instance_valid(o) else d.position
			await d._walk(job, garden.clamp_to_lawn(off), Tune.IDLE.WALK_SPEED)
			d._done(job, 2.0)
			return
	_let_go(d, nest)
	d._done(job)


func _let_go(d: Dino, nest: Decor) -> void:
	if nest and is_instance_valid(nest) and d._toy == nest:
		d._free_toy()


## "That's for everyone!" True if the bossy one gives in.
func _object(o: Dino, d: Dino, job: int, what: String) -> bool:
	var ojob := o._start_job("object")
	var spot := beside(d.position, 0.9, o.position)
	if spot == Vector3.INF:
		spot = garden.clamp_to_lawn(d.position + (o.position - d.position).normalized() * 0.9)
	if not await o._walk(ojob, spot, Tune.IDLE.WALK_SPEED * 1.3) or not is_instance_valid(d) or not d._alive(job):
		if is_instance_valid(o):
			o._done(ojob)
		return false
	o._face_toward(d.position)
	d._face_toward(o.position)
	o.hop(2.4)
	garden.float_text(o, "✋", Color.WHITE)
	if not await d._wait(job, 1.1) or not is_instance_valid(o):
		if is_instance_valid(o):
			o._done(ojob)
		return false
	if randf() < Tune.NATURE.GIVE_IN + 0.3 * o.data.lean("brave"):
		garden.float_text(d, "😳", Color.WHITE)
		d.data.traits["bossy"] = maxf(0.0, float(d.data.traits.get("bossy", 0.0)) - 0.02)
		o._happy = 1.5
		Game.live(o.data, "comfort")
		_tell(o, "%s told %s to share the %s. It worked! ✋" % [o.data.name, d.data.name, what])
		o._done(ojob, 0.5)
		return true
	garden.float_text(d, "💢", Color("#e5533d"))
	o._shake_no = 0.8
	d.data.befriend(o.data, -1.5)
	_tell(o, "%s told %s to share the %s, but it won't budge. 💢" % [o.data.name, d.data.name, what])
	o._done(ojob, 1.0)
	return false


# ---- You ----

## You're here! Friendly dinos come running, a shy one that adores you first
## of all; one that doesn't know you yet peeks from behind something.
func welcome(forced := false) -> void:
	var now := Time.get_ticks_msec()
	if not forced and now - int(_greeted.get(Game.garden_id, -99999999)) < Tune.NATURE.GREET_GAP_S * 1000.0:
		return
	_greeted[Game.garden_id] = now
	for d: Dino in garden.dinos:   # (you first, then breakfast)
		d._next_think = maxf(d._next_think, d._t + Tune.NATURE.GREET_AFTER + 0.6)
	await get_tree().create_timer(Tune.NATURE.GREET_AFTER).timeout
	if not is_inside_tree() or not garden.visible or garden.minigame or garden.garage:
		return
	var keen := []
	var peeking := 0
	for d: Dino in garden.dinos:
		if not d.action in ["idle", "walk", "follow", "inspect"] or d.data.rest < Tune.SLEEPY_AT + 5.0:
			continue
		var want := d.data.lean("social") + 0.25 * d.data.trust()
		if d.data.is_shy():
			want = 1.5 if d.data.trust() > 0.8 else want * d.data.trust() * (1.0 - d.data.lean("shy"))
		if want >= Tune.NATURE.GREET_FROM:
			keen.append([want, d])
		elif d.data.is_shy() and d.data.trust() < Tune.NATURE.WARY_BELOW and peeking < 2:
			peeking += 1
			_peek(d)
	keen.sort_custom(func(a, b): return a[0] > b[0])
	keen = keen.slice(0, 3)
	var middle: Vector3 = garden._target * Vector3(1, 0, 1) - garden._cam_forward() * 3.2
	for i in keen.size():
		var at: Vector3 = garden.off_hole(garden.clamp_to_lawn(middle + garden._cam_right() * [0.0, -1.9, 1.9][i]))
		if garden.blocked(at, 0.4) or garden.in_water(at, 0.4):
			at = garden.random_lawn_point(at, 1.5)
		_run_up(keen[i][1], at, i)
	if not keen.is_empty():
		var names: Array = keen.map(func(k): return k[1].data.name)
		var who: String = names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]
		var missed := " %s missed you." % ("They" if names.size() > 1 else "It") if Game.loaded_away > 3600.0 else ""
		Game.say("%s came running to see you!%s 💛" % [who, missed])


func _run_up(d: Dino, at: Vector3, i: int) -> void:
	var job := d._start_job("greet")
	d._happy = 2.0
	if i > 0 and not await d._wait(job, 0.35 * i):
		return
	if not await d._walk(job, at, Tune.IDLE.RUN_SPEED * 1.15):
		d._done(job)
		return
	var adores := d.data.is_shy()
	for k in 3 if adores else 2:
		d._face_toward(garden.camera_position())
		d._happy = 2.5
		d._love = 2.5
		d.hop(3.4 if adores else 2.8)
		if k == 0:
			garden.float_text(d, "💞" if adores else "♥", Color("#f06292"))
		if not await d._wait(job, 0.75):
			return
	d._done(job, 3.0)


## Not sure about you yet: a look from behind the nearest big thing.
func _peek(d: Dino) -> void:
	var from: Vector3 = garden.camera_position() * Vector3(1, 0, 1)
	for it in _big_things(d, 16.0):
		var spot := _behind(it.position, _size_of(it) + 0.6, from)
		if spot == Vector3.INF:
			continue
		spot = garden.clamp_to_lawn(spot + garden._cam_right() * (_size_of(it) * 0.8 + 0.3) * (1.0 if d.position.x > it.position.x else -1.0))   # (out to the side, so you can see it peeking)
		if garden.blocked(spot, 0.1) or garden.in_water(spot, 0.3):
			continue
		var job := d._start_job("peek")
		if await d._walk(job, spot, Tune.IDLE.WALK_SPEED * 1.3):
			d._cower_goal = 0.7
			d._face_toward(garden.camera_position())
			garden.float_text(d, "👀", Color.WHITE)
			if not await d._wait(job, 5.0):
				return
		d._done(job)
		return
