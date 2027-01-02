class_name Cups
extends RefCounted
## The race ladder: which races a dino has open, recording wins, the
## rivals for each race and the prizes. Settings are in Tune.CUPS; which
## way round raceway island each race goes is in Tune.RACEWAY.
## Each dino climbs its own ladder (d.cups: "beginner_run" -> races won, 0-5).


const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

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
	if level(level_id).has("rival"):   # one-on-one with a rival: after that event's Beginner cup
		return won(d, "beginner", event_id) >= 5
	if event_id == "mixed":
		for e in level("beginner").events:
			if won(d, "beginner", e) < 5:
				return false
		return true
	return won(d, "beginner", event_id) >= 5


static func why_locked(level_id: String, event_id: String) -> String:
	var needs: Array = level(level_id).get("needs", [])
	if level(level_id).has("rival") and not needs.is_empty():
		return "Beat %s in all five rival races to face %s." % [rival_name(needs[0], event_id), rival_name(level_id, event_id)]
	if not needs.is_empty():
		return "Win the %s %s cup to open it." % [level(needs[0]).label, Tune.CUPS.EVENTS[needs[1] if needs.size() > 1 else event_id].label]
	if level(level_id).has("rival"):
		return "Win all five Beginner %s races to face %s one-on-one." % [Tune.CUPS.EVENTS[event_id].label, rival_name(level_id, event_id)]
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
	var pals_too: Array = Game.minigames.get("raceway", {}).get("pals", [])
	Game.minigames["raceway"] = c.duplicate(true)
	Game.minigames["raceway"]["pals"] = pals_too


## …as the way each turntable along it points.
static func own_ways(c: Dictionary) -> Array:
	var out := []
	var i := Raceway.ZONES.find(c.start)
	for k in 3:
		out.append(c.turns.get(Raceway.ZONES[(i + k) % 4], ""))
	return out


# ---- Your dinos against each other ----

## Everybody who could race: all your dinos, in every garden and the Dino Box
## (this garden's first), except `you`.
static func family(you: DinoData) -> Array:
	var out: Array = Game.dinos.duplicate()
	for id in Tune.GARDEN_ORDER:
		if id != Game.garden_id and Game.gardens.has(id):
			out.append_array(Game.gardens[id].dinos)
	out.append_array(Game.box)
	return out.filter(func(d): return d != you and d.cocoon_left <= 0.0)


## …and friends' dinos after them (copies they've sent: Game.visitors).
static func others(you: DinoData) -> Array:
	return family(you) + Game.visitors


## Why a dino can't race just now ("" if it can).
static func too_tired(d: DinoData) -> String:
	if d.rest <= Tune.SLEEPY_AT:
		return "too sleepy"
	return "too hungry" if d.fullness < Tune.RACE.MIN_FULLNESS else ""


## The ones you've picked (up to four), or the first four who can.
static func pals(you: DinoData) -> Array:
	var able := others(you).filter(func(d): return too_tired(d) == "")
	var picked: Array = Game.minigames.get("raceway", {}).get("pals", [])
	var mine := able.filter(func(d): return d.id in picked)
	return (mine if not mine.is_empty() else able).slice(0, 4)


static func pick_pals(ids: Array) -> void:
	var c: Dictionary = Game.minigames.get("raceway", {})
	c["pals"] = ids
	Game.minigames["raceway"] = c


## How a racer carries itself (Racer.strike): your dinos by their strongest
## trait, the cast in ways that suit them, and the others in one of their own.
const MANNERS := {"bramble": "shy", "thistle": "bossy", "burr": "", "nettle": "brave", "teasel": "playful", "sundew": "", "holly": "social", "edelweiss": "brave",
	"Pebble": "shy", "Juniper": "curious", "Dash": "playful", "Clementine": "social", "Marina": "brave", "Puddles": "playful", "Tadpole": "curious", "Bubbles": "social",
	"Wren": "curious", "Puffin": "shy", "Zephyr": "brave", "Gust": "bossy", "Moss": "social", "Brick": "brave", "Cobble": "playful"}

static func manner(d: DinoData) -> String:
	if not d.traits.is_empty():
		return d.manner()
	return MANNERS.get(d.look if d.look != "" else ("bramble" if d.name == "Bramble" else d.name), "")


## How one of your dinos likes to boost, by its nature.
static func style_of(d: DinoData) -> String:
	if d.traits.get("playful", 0.4) + d.traits.get("brave", 0.4) > 1.0:
		return "sprinter"
	return "steady" if d.traits.get("shy", 0.4) > 0.5 or d.elder() else "all-rounder"


# ---- Best times ----

## What a race's times are kept under: each cup race on its own (its rivals set
## the pace), and each course you make yourself.
static func time_key(level_id: String, event_id: String, tier: int, pieces: Array) -> String:
	# ("b2": the board started over when races were rebalanced; the old times,
	# from when a strong dino flew past everyone, are kept but not shown.)
	return "b2_" + ("own_" + "-".join(pieces) if level_id == "custom" else "%s_%d" % [key(level_id, event_id), tier])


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


## The champion's jacket winning a contest gives next ("expert_run",
## "colosseum_champion"…): "" if it has none, or you've got all of its colors.
static func jacket(k: String) -> String:
	for cid in Tune.CUPS.JACKETS.get(k, []):
		var it := Gear.item("champion_jacket", cid)
		if not Game.wardrobe.has(it):
			return it
	return ""


## Won it: the jacket goes in the wardrobe (never straight onto the dino).
## Returns the news, or "" if there's none to give.
static func give_jacket(k: String) -> String:
	var it := jacket(k)
	if it == "":
		return ""
	Game.wardrobe.append(it)
	return "🏆 And %s, in your wardrobe!%s" % [a_jacket(it), " Win again for another color." if jacket(k) != "" else ""]


## How to win a color of it.
static func jacket_from(cid: String) -> String:
	for k: String in Tune.CUPS.JACKETS:
		if cid in Tune.CUPS.JACKETS[k]:
			var e := k.get_slice("_", 1)
			if k == "colosseum_champion":
				return "Clear the Colosseum's Champion tier"
			if level(k.get_slice("_", 0)).has("rival"):
				return "Beat %s in all five races" % rival_name(k.get_slice("_", 0), e)
			return "Win the Grand Tour" if k == "grand_mixed" else "Win the %s cup" % cup_name(k)
	return ""


## "an orange champion's jacket"
static func a_jacket(it: String) -> String:
	var what := Gear.label(it)
	return ("an " if what[0].to_lower() in "aeiou" else "a ") + what


## "Beginner Run", from "beginner_run".
static func cup_name(k: String) -> String:
	return "%s %s" % [level(k.get_slice("_", 0)).label, Tune.CUPS.EVENTS[k.get_slice("_", 1)].label]


## Jackets for contests won before they gave one: the first color of each.
static func late_jackets(all: Array) -> void:
	for k: String in Tune.CUPS.JACKETS:
		var it := Gear.item("champion_jacket", Tune.CUPS.JACKETS[k][0])
		if not Game.wardrobe.has(it) and all.any(func(d): return int(d.cups.get(k, 0)) >= 5):
			Game.wardrobe.append(it)


## The tool your next Beginner cup wins you ("": you have them all). Any dino's
## cup counts, but only the first time it wins that one.
static func next_tool(level_id: String) -> String:
	for id in Tune.TOOLS.ORDER if level_id == "beginner" else []:
		if not Game.has_tool(id):
			return id
	return ""


## Tools for Beginner cups won before there were any. Returns the new ones.
static func late_tools(all: Array) -> Array:
	var cups := 0
	for d: DinoData in all:
		for ev in level("beginner").events:
			cups += 1 if won(d, "beginner", ev) >= 5 else 0
	var out: Array = Tune.TOOLS.ORDER.slice(0, cups).filter(func(id): return not Game.has_tool(id))
	Game.unlocks.append_array(out)
	return out


static func prize_text(p: Dictionary, coat := "", tool := "") -> String:
	var bits := []
	if tool != "":
		bits.append(Tune.TOOLS[tool].a)
	if coat != "":
		bits.append(a_jacket(coat))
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
	if event_id == "family":
		return pals(you).map(func(d): return {"data": d, "style": style_of(d)})
	var scale: float = lv.scales[tier % lv.scales.size()]
	if level_id == "custom":
		scale = 0.0
		for s in share:
			scale += you.stats.get(s, 0) * share[s]
		scale = clampf(scale * Tune.RACEWAY.OWN_RIVALS[1], Tune.RACEWAY.OWN_RIVALS[0], Tune.OPPONENT_BEST)
	var out := []
	if lv.has("rival"):   # one-on-one
		var id := rival_id(level_id, event_id)
		var b := rival(id)
		_skills(b, minf(scale * Tune.CUPS.CAST[id].boost, Tune.OPPONENT_BEST), event_id)
		return [{"data": b, "style": "all-rounder"}]
	var list: Array = Tune.CUPS.RIVALS[event_id]
	var top: Array = Tune.CUPS.TOP_SPECIES[event_id]
	for i in list.size():
		var r: Array = list[i]
		var d := DinoData.new()
		d.name = r[0]
		d.color = Tune.COLORS[r[1]].hex
		var wobble: float = [0.95, 0.98, 1.0, 0.92][i]   # not quite equal
		if d.name == "Bramble":   # always himself: a baby at Beginner, grown after
			var b := bramble(level_id == "beginner")
			d = b
		elif level_id in ["intermediate", "expert"] and r[2] == "sprinter" and joins(event_id) != "":
			d = rival(joins(event_id))
		elif level_id == "beginner":
			d.species = "blob"
		elif level_id in ["expert", "grand"] or event_id == "mixed" or tier == 4 and level_id == "intermediate":
			d.species = top[i % top.size()]
		else:
			d.species = ["blob", "triceratops", "blob", "triceratops"][i]
		_skills(d, scale * wobble, event_id, Tune.CUPS.STYLE_STAMINA[r[2]])
		if level_id == "beginner":
			d.stats.fly = mini(d.stats.fly, 20) if event_id != "fly" else d.stats.fly   # (nub wings)
		out.append({"data": d, "style": r[2]})
	return out


## A rival's skills: `best` in what it's best at (this kind of race's skill;
## in mixed ones its own kind's), less in the rest. In a race of your own it's
## as good at everything.
static func _skills(d: DinoData, best: float, event_id: String, stamina := 1.0) -> void:
	var main: String = Tune.CUPS.EVENTS.get(event_id, {}).get("stat", "")
	var mixed := event_id in ["mixed", "free"]
	if mixed:
		main = Tune.SPECIALS[d.species].skill
	for s in Tune.STATS:
		var k: float = 1.0 if s == main or event_id == "free" else float(Tune.CUPS.OTHERS["mixed" if mixed else "one"])
		d.stats[s] = int(round(best * k))
	d.stats.stamina = int(round(minf(best * stamina * (0.85 if mixed else 1.0), Tune.OPPONENT_BEST)))


## Bramble as he's drawn: pale brown triceratops, little frown, plaster and mended gold
## bandana. As a baby he's a blob about to evolve into one (Tune.CUPS.BRAMBLE).
static func bramble(baby: bool) -> DinoData:
	var B: Dictionary = Tune.CUPS.BRAMBLE
	var d := DinoData.new()
	d.name = "Bramble"
	d.species = "blob" if baby else "triceratops"
	d.color = B.color
	d.tummy = B.tummy
	d.accent = B.accent
	d.frown = true
	d.accessories = B.wear.duplicate()
	d.baby = baby
	d.build = B.BABY_BUILD if baby else B.BUILD
	if baby:
		d.grow = B.BABY_GROW
		d.late_training = {"power": 24}
	d.stats.fly = 0
	return d


## Who you're up against in a rival level (a name in Tune.CUPS.CAST).
static func rival_id(level_id: String, event_id: String) -> String:
	return level(level_id).get("rival", {}).get(event_id, "")


static func rival_name(level_id: String, event_id: String) -> String:
	return Tune.CUPS.CAST[rival_id(level_id, event_id)].NAME


## One of the cast, as a dino.
static func rival(id: String) -> DinoData:
	if id == "bramble":   # (grown up)
		return bramble(false)
	var C: Dictionary = Tune.CUPS.CAST[id]
	var d := DinoData.new()
	d.name = C.NAME
	d.species = C.species
	d.color = C.color
	d.tummy = C.tummy
	d.accent = C.accent
	d.look = C.look
	d.build = C.get("build", 1.0)
	return d


## Which of the cast also races in this event's Intermediate and Expert cups ("" for nobody).
static func joins(event_id: String) -> String:
	for id in Tune.CUPS.CAST:
		if Tune.CUPS.CAST[id].get("joins", "") == event_id:
			return id
	return ""


## Is this rival fond of this dino by now? (It's beaten them in all their rival races.)
static func likes(id: String, d: DinoData) -> bool:
	for l in Tune.CUPS.LEVELS:
		for ev in l.get("rival", {}):
			if l.rival[ev] == id:
				return won(d, l.id, ev) >= 5
	return false


## What a rival says ("meet", "fond", "won": you beat them, "again", "lost"),
## and what they're doing meanwhile: [words, "" or a description].
## gap: how far behind you they were, in Teasel's words (gap_words).
static func rival_says(id: String, how: String, tier: int, gap := "") -> Array:
	var said: Array = Tune.CUPS.RIVAL_LINES[id][how]
	return said[tier % said.size()].map(func(line): return _named(line.replace("{gap}", gap), id))


## How much a race was won by, the way Teasel puts it: the real time between you,
## as the results show it. over: they hadn't come in yet, so it's more than this.
static func gap_words(secs: float, over := false) -> String:
	var tenths := roundi(secs * 10.0)
	if tenths <= 0:
		return "Less than a tenth of a second. I'd like that back."
	var n := "%d" % (tenths / 10) if tenths % 10 == 0 else "%.1f" % (tenths / 10.0)
	if over:
		return "More than %s seconds. I'd like those back." % n
	return "%s second%s. I'd like %s back." % [n, "" if tenths == 10 else "s", "that" if tenths == 10 else "those"]


## …and the news when their races open.
static func rival_opens(id: String) -> String:
	return _named(Tune.CUPS.RIVAL_LINES[id].opens, id)


static func _named(line: String, id: String) -> String:
	return line.replace("%s", Tune.CUPS.CAST[id].NAME)


static func coins(level_id: String, tier: int, place: int, meters := 0.0) -> int:
	var lv := level(level_id)
	if level_id == "custom":   # (a race of your own pays by its length)
		return int(round(meters * Tune.RACEWAY.OWN_COINS * Tune.RACE.PLACE_COINS[mini(place, 3)]))
	return int(round(float(lv.coins[tier]) * Tune.RACE.PLACE_COINS[mini(place, 3)]))
