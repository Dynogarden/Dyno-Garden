class_name Cups
extends RefCounted
## The race ladder: which races a dino has open, recording wins, the
## rivals for each race and the prizes. Settings are in Tune.CUPS; which
## way round raceway island each race goes is in Tune.RACEWAY.
## Each dino climbs its own ladder (d.cups: "beginner_run" -> races won, 0-5).


static func level(level_id: String) -> Dictionary:
	for l in Tune.CUPS.LEVELS:
		if l.id == level_id:
			return l
	return Tune.CUPS.LEVELS[0]


static func key(level_id: String, event_id: String) -> String:
	return "%s_%s" % [level_id, event_id]


static func won(d: DinoData, level_id: String, event_id: String) -> int:
	return int(d.cups.get(key(level_id, event_id), 0))


## Is this cup open at all? (Beginner: always. Intermediate: once that
## event's Beginner cup is won; Mixed once all four are.)
static func cup_open(d: DinoData, level_id: String, event_id: String) -> bool:
	if level_id in ["beginner", "custom"]:
		return true
	var needs: Array = level(level_id).get("needs", [])   # (Expert, Grand Tour: another level's cup)
	if not needs.is_empty():
		return won(d, needs[0], needs[1] if needs.size() > 1 else event_id) >= 5
	if level(level_id).has("rival"):   # Bramble one-on-one: after the Beginner cup
		return won(d, "beginner", event_id) >= 5
	if event_id == "mixed":
		for e in level("beginner").events:
			if won(d, "beginner", e) < 5:
				return false
		return true
	return won(d, "beginner", event_id) >= 5


static func why_locked(level_id: String, event_id: String) -> String:
	var needs: Array = level(level_id).get("needs", [])
	if not needs.is_empty():
		return "Win the %s %s cup to open it." % [level(needs[0]).label, Tune.CUPS.EVENTS[needs[1] if needs.size() > 1 else event_id].label]
	if level(level_id).has("rival"):
		return "Win all five Beginner %s races to face %s one-on-one." % [Tune.CUPS.EVENTS[event_id].label, level(level_id).rival]
	if event_id == "mixed":
		return "Win all four Beginner cups to open it."
	return "Win the Beginner %s cup to open it." % Tune.CUPS.EVENTS[event_id].label


## Every cup this dino has open ("beginner_run", …).
static func all_open(d: DinoData) -> Array:
	var out := []
	for l in Tune.CUPS.LEVELS:
		for ev in l.events:
			if cup_open(d, l.id, ev):
				out.append(key(l.id, ev))
	return out


## The pieces of track a race runs along (Tune.RACEWAY.COURSES: one course
## for the whole cup, or one per race).
static func course(level_id: String, event_id: String, tier: int) -> Array:
	var list: Array = Tune.RACEWAY.COURSES[key(level_id, event_id)]
	var c: Array = list[tier % list.size()]
	return Raceway.route(c[0], c[1])


## Your own course, as you left it: {"start": area, "turns": {area: way}}.
static func own_course() -> Dictionary:
	var c: Dictionary = Game.minigames.get("raceway", {})
	return {"start": c.get("start", "meadow"), "turns": c.get("turns", {"meadow": "cave"}).duplicate()}


static func keep_own(c: Dictionary) -> void:
	Game.minigames["raceway"] = c.duplicate(true)


## …as the way each turntable along it points.
static func own_ways(c: Dictionary) -> Array:
	var out := []
	var i := Raceway.ZONES.find(c.start)
	for k in 3:
		out.append(c.turns.get(Raceway.ZONES[(i + k) % 4], ""))
	return out


# ---- Best times ----

## What a race's times are kept under: each cup race on its own (its rivals set
## the pace), and each course you make yourself.
static func time_key(level_id: String, event_id: String, tier: int, pieces: Array) -> String:
	return "own_" + "-".join(pieces) if level_id == "custom" else "%s_%d" % [key(level_id, event_id), tier]


## This dino finished a race in `secs`: keeps its best time and the overall
## best. {"mine": a new best for it, "was": its best before (or -1),
## "record": a new overall best, "old": the overall best before (or {})}.
static func clock(d: DinoData, k: String, secs: float) -> Dictionary:
	secs = snappedf(secs, 0.1)   # (as it's shown)
	var out := {"was": float(d.times.get(k, -1.0)), "old": Game.records.get(k, {}).duplicate()}
	out["mine"] = out.was < 0.0 or secs < out.was
	out["record"] = out.old.is_empty() or secs < float(out.old.time)
	if out.mine:
		d.times[k] = secs
	if out.record:
		Game.records[k] = {"time": secs, "id": d.id, "who": d.name}
	return out


## Race `tier` (0-4) of a cup is open once the one before it is won.
static func race_open(d: DinoData, level_id: String, event_id: String, tier: int) -> bool:
	return cup_open(d, level_id, event_id) and tier <= won(d, level_id, event_id)


## Records a 1st place. Returns true if it's the first time that race was won.
static func record_win(d: DinoData, level_id: String, event_id: String, tier: int) -> bool:
	var k := key(level_id, event_id)
	if tier < int(d.cups.get(k, 0)):
		return false
	d.cups[k] = tier + 1
	return true


static func prize(level_id: String, event_id: String) -> Dictionary:
	return Tune.CUPS.PRIZES.get(key(level_id, event_id), {})


static func prize_text(p: Dictionary) -> String:
	var bits := []
	if p.has("egg"):
		bits.append(Eggs.describe(p.egg))
	for f in p.get("fruit", {}):
		bits.append("%d %s" % [p.fruit[f], Tune.FRUITS[f].plural])
	return " + ".join(bits)


## The stats a dino races with in this event: its own speed stat, or for
## Mixed one per leg.
static func legs_of(event_id: String) -> Array:
	var ev: Dictionary = Tune.CUPS.EVENTS[event_id]
	return ev.get("legs", [ev.get("stat", event_id)])


## The four rivals for a race: names, colors and boost styles from the
## event's list, stats around the race's scale, and what they look like
## (nub-winged blobs at Beginner; blobs and triceratops with wings by
## their Fly after that; the event's own kind of dino in the last
## Intermediate race).
## In a race of your own they're about as good as your dino at its skills
## (`share`: how much of the course uses each).
static func rivals(level_id: String, event_id: String, tier: int, you: DinoData = null, share := {}) -> Array:
	var lv := level(level_id)
	var scale: float = lv.scales[tier % lv.scales.size()]
	if level_id == "custom":
		scale = 0.0
		for s in share:
			scale += you.stats.get(s, 0) * share[s]
		scale = maxf(Tune.RACEWAY.OWN_RIVALS[0], scale * Tune.RACEWAY.OWN_RIVALS[1])
	var out := []
	if lv.has("rival"):   # one-on-one with Bramble, grown up
		var b := bramble(false)
		for s in Tune.STATS:
			b.stats[s] = int(round(scale * Tune.CUPS.BRAMBLE_RIVAL_BOOST))
		return [{"data": b, "style": "all-rounder"}]
	var list: Array = Tune.CUPS.RIVALS[event_id]
	var top: Array = Tune.CUPS.TOP_SPECIES[event_id]
	for i in list.size():
		var r: Array = list[i]
		var d := DinoData.new()
		d.name = r[0]
		d.color = Tune.COLORS[r[1]].hex
		var wobble: float = [0.97, 1.0, 1.03, 0.94][i]   # not quite equal
		for s in Tune.STATS:
			d.stats[s] = int(round(scale * wobble))
		d.stats.stamina = int(round(scale * wobble * Tune.CUPS.STYLE_STAMINA[r[2]]))
		if d.name == "Bramble":   # always himself: a baby at Beginner, grown after
			var b := bramble(level_id == "beginner")
			b.stats = d.stats
			d = b
		elif level_id == "beginner":
			d.species = "blob"
			d.stats.fly = mini(d.stats.fly, 20)          # nub wings
		elif level_id in ["expert", "grand"] or tier == 4 and level_id == "intermediate":
			d.species = top[i % top.size()]
		else:
			d.species = ["blob", "triceratops", "blob", "triceratops"][i]
		out.append({"data": d, "style": r[2]})
	return out


## Bramble as he's drawn: pale brown triceratops, little frown, plain gold bandana.
static func bramble(baby: bool) -> DinoData:
	var B: Dictionary = Tune.CUPS.BRAMBLE
	var d := DinoData.new()
	d.name = "Bramble"
	d.species = "triceratops"
	d.color = B.color
	d.tummy = B.tummy
	d.frown = true
	d.accessories = B.wear.duplicate()
	d.baby = baby
	d.grow = 0.25
	d.stats.fly = 0
	return d


static func coins(level_id: String, tier: int, place: int, meters := 0.0) -> int:
	var lv := level(level_id)
	if level_id == "custom":   # (a race of your own pays by its length)
		return int(round(meters * Tune.RACEWAY.OWN_COINS * Tune.RACE.PLACE_COINS[mini(place, 3)]))
	return int(round(float(lv.coins[tier]) * Tune.RACE.PLACE_COINS[mini(place, 3)]))
