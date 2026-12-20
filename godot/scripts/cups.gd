class_name Cups
extends RefCounted
## The race ladder: which races a dino has open, recording wins, the
## rivals for each race and the prizes. Settings are in Tune.CUPS.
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
	if level_id == "beginner":
		return true
	if level(level_id).has("rival"):   # Bramble one-on-one: after the Beginner cup
		return won(d, "beginner", event_id) >= 5
	if event_id == "mixed":
		for e in level("beginner").events:
			if won(d, "beginner", e) < 5:
				return false
		return true
	return won(d, "beginner", event_id) >= 5


static func why_locked(level_id: String, event_id: String) -> String:
	if level(level_id).has("rival"):
		return "Win all five Beginner %s races to face %s one-on-one." % [Tune.CUPS.EVENTS[event_id].label, level(level_id).rival]
	if event_id == "mixed":
		return "Win all four Beginner cups to open it."
	return "Win the Beginner %s cup to open it." % Tune.CUPS.EVENTS[event_id].label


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


## The three rivals for a race: names, colors and boost styles from the
## event's list, stats around the race's scale, and what they look like
## (nub-winged blobs at Beginner; blobs and triceratops with wings by
## their Fly after that; the event's own kind of dino in the last
## Intermediate race).
static func rivals(level_id: String, event_id: String, tier: int) -> Array:
	var lv := level(level_id)
	var scale: float = lv.scales[tier]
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
		var wobble := 1.0 + (i - 1) * 0.03            # not quite equal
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
		elif tier == 4 and level_id == "intermediate":
			d.species = top[i % top.size()]
		else:
			d.species = ["blob", "triceratops", "blob"][i]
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


static func coins(level_id: String, tier: int, place: int) -> int:
	var lv := level(level_id)
	return int(round(float(lv.coins[tier]) * Tune.RACE.PLACE_COINS[mini(place, 3)]))
