class_name DinoData
extends RefCounted
## Everything saved about one dino: who it is, its needs, stats, talents
## and personality. The 3D dino (dino.gd) reads and changes this; saving is
## just to_dict / from_dict. Fields match the prototype's save so the old
## save can be imported later.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var id := ""
var name := "Dino"
var species := "blob"
var color := "#80a8a0"        # main color (hex)
var tummy := ""               # second color for the pale parts, "" = a lighter shade of its own color (Look.tummy)
var accent := -1              # its accent color: how far round the color wheel from its main one (degrees, one of Tune.HARMONY; -1: not picked, see accent_turn)
var finish := "plain"         # plain, shiny (Pearl) or jewel (Opal), from its egg
var times := {}               # its best time in each race it's run (s): Cups.time_key -> seconds
var cups := {}                # races won per cup: "beginner_run" -> 0 to 5
var accessories := {}         # what it wears: slot -> "kind:color" (Gear)
var favorite := "apple"

# Needs, 0 to 100
var affection := 70.0
var rest := 90.0
var fullness := 60.0

# Stats (points), talent grades, exp sections (0-7) and levels per stat
var stats := {}
var grades := {}
var exp := {}
var levels := {}

var traits := {}              # personality: social, curious, playful, shy, brave, bossy (0 to 1)
var born := {}                # …and what it hatched with: the traits you don't bring out drift back to these
var trusts := false           # shy ones: it's told you it trusts you completely
var _lived_hour := [0.0, {}]  # [age (min) this hour began, how much each trait was nudged in it]
var bond := 30.0              # hidden: how cared for it feels (0 to 100)
var age_min := 0.0            # minutes of play lived
var pos := Vector2.ZERO       # where it stands in the garden (x, z)
var asleep := false

# Growing up
var baby := false
var grow := 1.0               # 0 just hatched → 1 grown up
var late_training := {}       # exp sections trained per stat over its childhood
var align := {}               # second evolution: how far its training since it evolved has turned it toward each stat (Tune.LEANING): "run" -> 0 to 1, never more than 1 in all
var cocoon_kind := ""         # why it's in a cocoon: "" (evolving), "reborn" or "pass" (Life)
var birthdays := 0            # birthdays it's had
var told_old := false         # you've been told it's getting on in years
var _bond_hour := [0.0, 0.0]  # [age (min) this hour began, Bond gained in it]
var cocoon_left := 0.0        # seconds left in its evolving cocoon

# Friends and family
var wish := {}                # what it would love to do today (Wishes)
var wishes := 0               # wishes that have come true
var friends := {}             # other dino's id -> friendship (-100 to 100)
var mate := 0.0               # hidden: fills over time once grown; full → ready to court
var parents := []             # its parents: [{"id", "name"}]
var original_color := ""      # its color before any dye fruit ("" = never dyed)
var cozy := 0.0               # minutes left of being well rested, after a nap in a nest (Tune.COZY)
var dye_buzz := 0.0           # hidden: dye fruit buildup (Tune.DYE_BUZZ; halves every few minutes)
var dye_at := 0.0             # when the buildup was last looked at (unix time): it wears off while you're away too
var dye_hex := ""             # the last dye's color (its burps and sneezes come out this color)
var tummy_ache_until := 0.0   # too much dye: won't eat until then (unix seconds)
var dragon := {}              # dragon parts grown from dragonfruit: {"n": eaten (up to 10), "horns": look, …} (Tune.DRAGON)
var dragon_off := []          # …the parts tucked away for now
var lives := 1                # which life it's on (rebirth adds one)
var face := {}                # its eyes and mouth: {"eyes", "mouth"} (Tune.FACES), {} for the plain round-eyed one
var frown := false            # wears a little frown (Bramble)
var look := ""                # a model of its own (Tune.LOOKS: Riff; not saved)
var build := 1.0              # bigger or smaller than most of its kind (Bramble; not saved)
var dance := 0.0              # dance skill, 0 to 100 (Tune.DANCE; grows dancing, faster with a good teacher)
var guest := false            # a copy of a friend's dino, here to race (Game.visitors; DinoCode)
var rivals := {}              # other dino's id -> rivalry (0 to 100): competitive, not unkind (Tune.TOYS.GROUP)
var fortune := {}             # this life's tarot card: {"card", "reversed"} (Tune.TAROT_DECK)
var fortunes := []            # every life's card: [{"card", "reversed", "life"}]


static func roll_grade() -> String:
	var odds: Dictionary = Tune.LEVELING.ODDS
	var total := 0
	for g in odds:
		total += odds[g]
	var roll := randi() % total
	for g in odds:
		roll -= odds[g]
		if roll < 0:
			return g
	return "E"


## A newly hatched dino with fresh grades and a small personality lean.
static func hatch(species_id: String, color_hex: String, dino_name: String) -> DinoData:
	var d := DinoData.new()
	d.id = "d%d%04d" % [Time.get_unix_time_from_system(), randi() % 10000]
	d.species = species_id
	d.color = color_hex
	d.name = dino_name
	d.favorite = Tune.FRUITS.keys().filter(func(k): return not Tune.FRUITS[k].get("special", false)).pick_random()
	for s in Tune.STATS:
		d.stats[s] = 0
		d.grades[s] = roll_grade()
		d.exp[s] = 0
		d.levels[s] = 0
	for t in Tune.TRAITS:
		d.traits[t] = randf_range(0.2, 0.6)
	d.traits["bossy"] = pow(randf(), Tune.BOSSY_ROLL.POW) * Tune.BOSSY_ROLL.MAX   # (rare)
	d.born = d.traits.duplicate()
	d.face = DinoFace.roll(d.traits)
	d.accent = Tune.HARMONY.pick_random()
	return d


## Its accent color's place on the color wheel. Dinos from before there were any (and
## racers met along the way) get one that goes with who they are: the same every time.
func accent_turn() -> int:
	if accent in Tune.HARMONY:
		return accent
	var who := id if id != "" else name if name != "Dino" else species
	return Tune.HARMONY[("accent" + who).sha256_text().left(7).hex_to_int() % Tune.HARMONY.size()]


func clamp_need(need: String, value: float) -> void:
	set(need, clampf(value, 0.0, Tune.NEED_MAX))


# ---- Its life (Tune.LIFE) ----

func years() -> float:
	return age_min / Game.year_min


func lifespan() -> float:
	return lerpf(Tune.LIFE.LIFESPAN[0], Tune.LIFE.LIFESPAN[1], clampf(bond / 100.0, 0.0, 1.0))


func elder() -> bool:
	return not baby and years() >= lifespan() * Tune.LIFE.OLD_FROM


## "5 months old", "2 years old".
func age_text() -> String:
	var y := int(years())
	if y >= 1:
		return "%d year%s old" % [y, "" if y == 1 else "s"]
	var m := int(years() * 12.0)
	return "%d month%s old" % [m, "" if m == 1 else "s"] if m > 0 else "just hatched"


## How cared for it feels. Grows slowly, a little for each kind thing (at most
## so much an hour), and slips when it's left hungry, tired or lonely.
func add_bond(amount: float) -> void:
	if age_min - _bond_hour[0] > 60.0 or age_min < _bond_hour[0]:
		_bond_hour = [age_min, 0.0]
	if amount > 0.0:
		amount = minf(amount, Tune.LIFE.PER_HOUR - _bond_hour[1])
		_bond_hour[1] += amount
	bond = clampf(bond + amount, 0.0, 100.0)


# ---- Personality ----

## How much a trait shows in what it does: 0 (not at all) to 1 (Tune.NATURE.LEAN).
func lean(t: String) -> float:
	var L: Array = Tune.NATURE.LEAN
	return clampf((float(traits.get(t, 0.0)) - L[0]) / (L[1] - L[0]), 0.0, 1.0)


## Something happened that shapes who it is (`what`: Tune.NATURE.FROM). Returns
## the trait if it's just come to show more (past one of MARKS), else "".
func live(what: String) -> String:
	var N: Dictionary = Tune.NATURE
	if age_min - float(_lived_hour[0]) > 60.0 or age_min < float(_lived_hour[0]):
		_lived_hour = [age_min, {}]
	var up := ""
	var from: Dictionary = N.FROM[what]
	for t in from:
		var by: float = from[t] * (N.BABY if baby else 1.0)
		var had: float = _lived_hour[1].get(t, 0.0)
		by = clampf(by, -N.PER_HOUR[int(baby)] - had, N.PER_HOUR[int(baby)] - had)
		if by == 0.0:
			continue
		_lived_hour[1][t] = had + by
		var v: float = traits.get(t, 0.3)
		traits[t] = clampf(v + by * ((1.0 - v) if by > 0.0 else v), 0.0, 1.0)
		for m in N.MARKS:
			if v < m and traits[t] >= m:
				up = t
		if by > 0.0:
			for o in traits:
				if not from.has(o):
					traits[o] += (float(born.get(o, traits[o])) - traits[o]) * minf(1.0, by * N.DRIFT)
	return up


## What stands out most about it ("" if nothing really does).
func manner() -> String:
	var best := ""
	var top := 0.0
	var next := 0.0
	for t in traits:
		var v := lean(t)
		if v > top:
			next = top
			top = v
			best = t
		else:
			next = maxf(next, v)
	return best if top >= Tune.NATURE.MANNER[0] and top - next >= Tune.NATURE.MANNER[1] else ""


## How far a dino trusts you: 0 wary, 1 completely (it comes with its Bond).
func trust() -> float:
	return smoothstep(Tune.NATURE.TRUST[0], Tune.NATURE.TRUST[1], bond)


## A shy one: it shows, and more than its friendly side does.
func is_shy() -> bool:
	return lean("shy") >= Tune.NATURE.SHY_FROM and lean("shy") > lean("social")


## How quickly it warms to someone: shy dinos slowly to strangers, but they
## love their friends all the more.
func warmth(other: DinoData) -> float:
	var f := friendship(other)
	return (1.0 - 0.5 * lean("shy")) if f < 12.0 else ((1.0 + 0.5 * lean("shy")) if f >= 30.0 else 1.0)


## A baby's personality: each trait partly from one parent or the other, partly its own.
static func nature_from(a: DinoData, b: DinoData) -> Dictionary:
	var N: Dictionary = Tune.NATURE
	var out := {}
	for t in Tune.TRAITS:
		var own: float = pow(randf(), Tune.BOSSY_ROLL.POW) * Tune.BOSSY_ROLL.MAX if t == "bossy" else randf_range(0.2, 0.6)
		out[t] = clampf(lerpf(own, float([a, b].pick_random().traits.get(t, 0.3)), N.INHERIT) + randf_range(-1.0, 1.0) * N.INHERIT_WOBBLE, 0.05, 0.85)
	if randf() < N.SURPRISE:
		var t: String = ["social", "curious", "playful", "shy", "brave"].pick_random()
		out[t] = minf(0.85, out[t] + N.SURPRISE_UP)
	return out


## The same dino, born again: a baby blob in its own colors, with its name,
## friends, family, grades, nature, medals and what it wears; a little of what
## it knew, and some of its Bond. A new life has a new fortune.
static func reborn(src: Dictionary) -> DinoData:
	var L: Dictionary = Tune.LIFE
	var d := DinoData.from_dict(src)
	for s in Tune.STATS:
		d.stats[s] = int(round(d.stats[s] * L.REBORN_STATS))
		d.exp[s] = 0
		d.levels[s] = 0
	d.species = "blob"
	d.baby = true
	d.grow = 0.0
	d.late_training = {}
	d.align = {}
	d.age_min = 0.0
	d.birthdays = 0
	d.told_old = false
	d.lives += 1
	d.bond *= L.REBORN_BOND_KEPT
	d.fortune = {}
	d.cocoon_left = 0.0
	d.cocoon_kind = ""
	d.mate = 0.0
	d.dye_buzz = 0.0
	d.cozy = 0.0
	d.tummy_ache_until = 0.0
	d.asleep = false
	d.affection = 80.0
	d.rest = 90.0
	d.fullness = 60.0
	return d


func change(need: String, amount: float) -> void:
	if amount >= 1.0 and need != "rest":
		add_bond(minf(0.6, amount * (Tune.LIFE.BOND_PER_LOVE if need == "affection" else Tune.LIFE.BOND_PER_FOOD)))
	clamp_need(need, get(need) + amount)


## Fills `sections` of a stat's exp meter; each full meter (8 sections) is a
## level up worth a random number of points set by the stat's grade.
## Returns how many levels it gained.
func train(stat: String, sections: int) -> int:
	var leveled := 0
	lean_toward(stat, sections)
	if levels[stat] >= Tune.LEVELING.MAX_LEVEL:
		return 0
	var more: float = sections * exp_mult(stat)   # (its fortune card may change this)
	sections = int(more) + (1 if randf() < more - int(more) else 0)
	exp[stat] += sections
	if baby:
		late_training[stat] = late_training.get(stat, 0) + sections
	while exp[stat] >= Tune.LEVELING.SECTIONS and levels[stat] < Tune.LEVELING.MAX_LEVEL:
		exp[stat] -= Tune.LEVELING.SECTIONS
		levels[stat] += 1
		var gain: Array = Tune.LEVELING.GAIN[grades[stat]]
		stats[stat] = mini(Tune.STAT_MAX, stats[stat] + randi_range(gain[0], gain[1]))
		leveled += 1
	if levels[stat] >= Tune.LEVELING.MAX_LEVEL:
		exp[stat] = 0
	return leveled


## Which wing stage its Fly has reached, and how far through it (0 to 1).
func wing_stage() -> Array:
	var fly: float = stats.get("fly", 0)
	var most: float = Tune.SPECIES[species].get("wings_to", 0)
	if most > 0.0:
		fly = minf(fly / Tune.WINGS.FULL_AT, 1.0) * most
	var stages: Array = Tune.WING_STAGES
	var i := 0
	for k in stages.size():
		if fly >= stages[k][1]:
			i = k
	var start: int = stages[i][1]
	var end: int = stages[i + 1][1] if i + 1 < stages.size() else Tune.WINGS.FULL_AT
	var t := clampf(float(fly - start) / maxf(1.0, end - start), 0.0, 1.0)
	return [stages[i][0], t]


## Shapes a wing (one of wing_stage()'s) for how far it has grown toward the
## next stage. Gives how much bigger to draw it: only the last stage grows by size.
func grow_wing(mi: MeshInstance3D) -> float:
	var ws := wing_stage()
	var i := mi.find_blend_shape_by_name("grow") if mi.mesh else -1
	if i >= 0:
		mi.set_blend_shape_value(i, ws[1])
		return 1.0
	return lerpf(1.0, Tune.WINGS.BIGGEST, ws[1])


## How big it is in the world: everything that shows a dino goes by this (Tune.DINO_SIZE).
func size() -> float:
	return Tune.DINO_SIZE * grown_by()


## How big it is for a dino (1: a young grown one): babies grow from START_SIZE to full size.
func grown_by() -> float:
	if baby:
		return lerpf(Tune.EVOLVE.START_SIZE, 1.0, grow) * build
	return build + minf(Tune.LIFE.GROWS_MOST, years() * Tune.LIFE.GROWS)   # (grown dinos grow a little with age)


## How far it has stretched out into a grown blob's shape (0 to 1,
## Tune.GROWN). Only blobs do; a baby less, the more it leans toward becoming something else.
func grown() -> float:
	if species != "blob" or look != "":
		return 0.0
	if not baby:
		return 1.0
	var B: Array = Tune.GROWN.BABY
	var lean := 0.0
	for w in shape_weights().values():
		lean = maxf(lean, w)
	return smoothstep(B[0], B[1], grow) * float(B[2]) * maxf(0.0, 1.0 - lean)


## Moves growing up along by some seconds of childhood. True once grown.
func grow_by(seconds: float, fast: bool) -> bool:
	var childhood: float = (Tune.EVOLVE.FAST_CHILDHOOD_MIN if fast else Tune.EVOLVE.CHILDHOOD_MIN) * 60.0
	grow = minf(1.0, grow + seconds / childhood)
	return grow >= 1.0


## The hint shapes to show (0 to 1 each): the species' own, or for a baby
## a mix by how its training is split, stronger as it grows.
func shape_weights() -> Dictionary:
	var w := {}
	var sp: Dictionary = Tune.SPECIES.get(species, {})
	var own: Dictionary = sp.get("shape", {})
	for k in own:
		w[k] = own[k]
	if baby:
		var total := 0.0
		for k in Tune.EVOLVE.INTO:
			total += late_training.get(k, 0)
		if total > 0.0:
			var lean := lerpf(Tune.EVOLVE.BABY_LEAN[0], Tune.EVOLVE.BABY_LEAN[1], grow)
			for k in Tune.EVOLVE.INTO:
				w[k] = lean * pow(late_training.get(k, 0) / total, 0.7)   # the leader shows most
	return w


# ---- Second evolutions (Tune.LEANING) ----

## Can it still change by what it trains? (Not rivals with a look of their own, or Bramble.)
func leans() -> bool:
	return species in Tune.LEANING.SPECIES and not baby and look == "" and not frown


## Every section of exp turns it a little more toward that stat, and as much away from the others.
## (Stamina is part of all of them: it turns it nowhere.)
func lean_toward(stat: String, sections: int) -> void:
	if not leans() or not stat in Tune.LEANING.STATS:
		return
	var L: Dictionary = Tune.LEANING
	var keep := pow(1.0 - L.STEP * (L.FAST if Game.fast_grow else 1.0), sections)
	for k in L.STATS:
		align[k] = float(align.get(k, 0.0)) * keep + (1.0 - keep if k == stat else 0.0)


## How much its age lets that show: a little when it has just evolved, all of it once it's AGE[1] years old.
func leaning_age() -> float:
	var A: Array = Tune.LEANING.AGE
	return 1.0 if Game.fast_grow and not guest else lerpf(Tune.LEANING.YOUNG, 1.0, clampf((years() - A[0]) / (A[1] - A[0]), 0.0, 1.0))


## Its second evolution now: how much of each shape shows, "run" -> 0 to 1 (only those that do).
func leaning() -> Dictionary:
	var out := {}
	if leans():
		var a := leaning_age()
		for k in align:
			var v := snappedf(float(align[k]) * a, 0.005)
			if v > 0.0:
				out[k] = v
	return out


## What it's becoming, in words: "Leaning toward Swim", or "" while there's nothing to see.
func leaning_words() -> String:
	var now := leaning()
	var by := now.keys().filter(func(k): return now[k] >= Tune.LEANING.SHOWS)
	by.sort_custom(func(a, b): return now[a] > now[b])
	if by.is_empty():
		return ""
	var names: Array = by.slice(0, 2).filter(func(k): return now[k] > now[by[0]] * 0.5).map(func(k): return String(k).capitalize())
	return "%s toward %s" % ["Evolved" if now[by[0]] >= Tune.LEANING.FULL else "Leaning", " and ".join(names)]


## A dino from before this was kept track of: worked out from the exp it has gained
## since it grew up.
func _lean_from_before() -> void:
	if not leans():
		return
	var got := {}
	var all := 0.0
	for k in Tune.LEANING.STATS:
		got[k] = maxf(0.0, levels.get(k, 0) * Tune.LEVELING.SECTIONS + exp.get(k, 0) - late_training.get(k, 0))
		all += got[k]
	if all > 0.0:
		for k in got:
			align[k] = got[k] / all * (1.0 - pow(1.0 - Tune.LEANING.STEP, all))


## What it'll evolve into: the species for the stat it trained most as a
## baby (Stamina is set aside), or "" if nothing stood out (a tie, or too little).
func evolution_target() -> String:
	var best := ""
	var best_v := 0
	var second := 0
	for k in Tune.EVOLVE.INTO:
		var v: int = late_training.get(k, 0)
		if v > best_v:
			second = best_v
			best_v = v
			best = k
		elif v > second:
			second = v
	if best == "" or best_v < Tune.EVOLVE.MIN_SECTIONS or best_v == second:
		return ""
	return Tune.EVOLVE.INTO[best]


## The stat trained most over its childhood (all five), "" if none stood out.
func most_trained() -> String:
	var best := ""
	var best_v := 0
	var tie := false
	for k in Tune.STATS:
		var v: int = late_training.get(k, 0)
		if v > best_v:
			best_v = v
			best = k
			tie = false
		elif v == best_v and v > 0:
			tie = true
	return "" if tie else best


## A stat's grade goes up one. False if it's already S.
func grade_up(stat: String) -> bool:
	var i: int = Tune.GRADE_ORDER.find(grades[stat])
	grades[stat] = Tune.GRADE_ORDER[mini(i + 1, Tune.GRADE_ORDER.size() - 1)]
	return i < Tune.GRADE_ORDER.size() - 1


# ---- Its fortune (the Fortune Teller's tarot card) ----

## What this life's card does (its upright or reversed side), or {}.
func fate() -> Dictionary:
	if fortune.is_empty() or not Tune.TAROT_DECK.has(fortune.get("card", "")):
		return {}
	return Tune.TAROT_DECK[fortune.card]["rev" if fortune.get("reversed", false) else "up"]


## How many earlier lives drew this life's card the same way up (capped).
func echoes() -> int:
	if fortune.is_empty():
		return 0
	var n := -1   # (this life's own draw is in the list too)
	for f in fortunes:
		if f.get("card", "") == fortune.card and f.get("reversed", false) == fortune.get("reversed", false):
			n += 1
	return clampi(n, 0, int(Tune.TAROT.STACK_MAX))


## A card's multiplier, grown by its echoes when it helps: up for boosts
## (more exp, coins, friendship), down for slower needs. Bothers don't grow.
func stacked(m: float, good_is_up := true) -> float:
	var extra: float = Tune.TAROT.STACK * echoes()
	if good_is_up and m > 1.0:
		return m + extra
	if not good_is_up and m < 1.0:
		return maxf(0.3, m - extra)
	return m


func exp_mult(stat: String) -> float:
	var e: Dictionary = fate().get("exp", {})
	var distracted: float = Tune.DYE_BUZZ.DISTRACTED if dye_tier() >= 2 else 1.0   # too much dye
	return stacked(float(e.get(stat, 1.0))) * stacked(float(e.get("all", 1.0))) * distracted


# ---- Dye fruit ----

## How much dye it's had lately: 0 fine, 1 a little much, 2 too much, 3 way too much.
func dye_tier() -> int:
	var n := 0
	for limit in Tune.DYE_BUZZ.TIERS:
		if dye_buzz >= float(limit):
			n += 1
	return n


func tummy_aching() -> bool:
	return Time.get_unix_time_from_system() < tummy_ache_until


## One dye fruit eaten: its color takes a step toward the dye.
func dye_with(dye: String) -> void:
	if original_color == "":
		original_color = color
	color = Dye.step(color, dye)
	dye_hex = "#" + Tune.FRUITS["dye_" + dye].color.to_html(false)
	wear_off_dye()
	dye_buzz += 1.0


## The dye buildup fades by the clock, in any garden and with the game closed.
func wear_off_dye() -> void:
	var now := Time.get_unix_time_from_system()
	if dye_buzz > 0.0:
		var minutes := maxf(0.0, now - dye_at) / 60.0
		dye_buzz *= pow(0.5, minutes / Tune.DYE_BUZZ.HALF_LIFE_MIN)
		if dye_buzz < 0.05:
			dye_buzz = 0.0
	dye_at = now


# ---- Dragonfruit (Tune.DRAGON) ----

func dragon_count() -> int:
	return int(dragon.get("n", 0))


## The look of a grown part ("" if it hasn't grown, or it's tucked away).
func dragon_look(part: String) -> String:
	return "" if part in dragon_off else String(dragon.get(part, ""))


func dragon_horns_grown() -> bool:
	return dragon_count() >= Tune.DRAGON.HORNS_FULL


func dragon_wing_size() -> float:
	var D := Tune.DRAGON
	return remap(clampf(dragon_count(), D.AT.wings, D.FULL), D.AT.wings, D.FULL, D.WING_START, 1.0)


## One dragonfruit eaten. Returns what it did: ["new", part], ["change",
## part], ["horns"] (the buds grew into horns), ["full"], ["grow"] or [""].
func eat_dragonfruit(look: String) -> Array:
	var D := Tune.DRAGON
	var before := dragon_count()
	var n := mini(before + 1, D.FULL)
	dragon["n"] = n
	for part in D.PARTS:
		if n >= D.AT[part] and String(dragon.get(part, "")) == "":
			dragon[part] = look
			dragon_off.erase(part)
			return ["new", part]
	for part in D.PARTS:   # another fruit's look: one part turns into it
		if String(dragon.get(part, "")) not in ["", look]:
			dragon[part] = look
			dragon_off.erase(part)
			return ["change", part]
	if n == before:
		return [""]
	if n == D.FULL:
		return ["full"]
	return ["horns"] if n == D.HORNS_FULL else ["grow"]


## "moon horns, golden wings" (what it has grown), or "".
func dragon_words() -> String:
	var bits := []
	for part in Tune.DRAGON.PARTS:
		var look := String(dragon.get(part, ""))
		if Tune.DRAGON.LOOKS.has(look):
			bits.append("%s %s" % [Tune.DRAGON.LOOKS[look].word, "horn buds" if part == "horns" and not dragon_horns_grown() else part])
	return ", ".join(bits)


## How much Rest it loses in some minutes awake; being well rested wears off with them.
func tire(minutes: float) -> float:
	var good := minf(cozy, minutes)
	cozy -= good
	return Tune.DRAIN.REST_PER_MIN * (minutes - good * (1.0 - Tune.COZY.TIRES))


func drain_mult(need: String) -> float:
	return stacked(float(fate().get("drain", {}).get(need, 1.0)), false)


func friend_mult() -> float:
	return stacked(float(fate().get("friend", 1.0)))


func coins_mult() -> float:
	var f := fate()
	if f.has("luck"):   # a gamble: echoes tip it your way
		var tip: float = Tune.TAROT.STACK * echoes()
		return randf_range(f.luck[0] + tip, f.luck[1] + tip)
	return stacked(float(f.get("coins", 1.0)))


## Takes its card for this life: grades and personality change now; the
## rest (exp, needs, friends, coins) apply as it lives.
func receive_fortune(card: String, reversed: bool) -> void:
	fortune = {"card": card, "reversed": reversed}
	fortunes.append({"card": card, "reversed": reversed, "life": lives})
	var f := fate()
	if f.has("grade"):
		grade_up(f.grade)
	if f.get("weakest", false):
		var low: String = Tune.STATS[0]
		for s in Tune.STATS:
			if Tune.GRADE_ORDER.find(grades[s]) < Tune.GRADE_ORDER.find(grades[low]):
				low = s
		grade_up(low)
	var tr: Dictionary = f.get("traits", {})
	for k in tr:
		traits[k] = clampf(float(traits.get(k, 0.3)) + float(tr[k]), 0.0, 1.0)
		born[k] = clampf(float(born.get(k, 0.3)) + float(tr[k]), 0.0, 1.0)   # (for good: it won't drift away)


const NAME_MAX := 14            # letters in a name

## What somebody typed, made fit to be a name: letters the game's fonts have,
## no odd signs, not too long. "" if nothing's left.
static func clean_name(text: String) -> String:
	var fonts: Array = [Look.hand_font()]
	for n in ["emoji", "symbols", "math", "symbols_more"]:
		fonts.append(load("res://fonts/%s.ttf" % n))
	var out := ""
	for ch in text.replace("\n", " ").replace("\t", " "):
		var c := ch.unicode_at(0)
		if ch in "[]{}%\\<>" or not fonts.any(func(f): return f.has_char(c)):
			continue   # (signs that mean something to the text on the card)
		out += ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges().left(NAME_MAX).strip_edges()


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "species": species, "color": color, "tummy": tummy, "accent": accent_turn(), "finish": finish, "cups": cups, "times": times, "accessories": accessories,
		"favorite": favorite, "affection": affection, "rest": rest, "fullness": fullness,
		"stats": stats, "grades": grades, "exp": exp, "levels": levels, "traits": traits, "born": born, "trusts": trusts,
		"bond": bond, "ageMin": age_min, "x": pos.x, "z": pos.y, "asleep": asleep,
		"baby": baby, "grow": grow, "lateTraining": late_training, "align": align, "cocoonLeft": cocoon_left, "cocoonKind": cocoon_kind, "birthdays": birthdays, "toldOld": told_old,
		"friends": friends, "mate": mate, "parents": parents, "dance": dance, "rivals": rivals,
		"lives": lives, "fortune": fortune, "fortunes": fortunes,
		"originalColor": original_color, "cozy": cozy, "dyeBuzz": dye_buzz, "dyeAt": dye_at, "dyeHex": dye_hex, "tummyAcheUntil": tummy_ache_until,
		"dragon": dragon, "dragonOff": dragon_off, "face": face, "wish": wish, "wishes": wishes,
	}


## Reads a saved dino; anything missing (an older save) gets a sensible default.
static func from_dict(src: Dictionary) -> DinoData:
	var d := DinoData.hatch(src.get("species", "blob"), src.get("color", "#80a8a0"), src.get("name", "Dino"))
	d.id = src.get("id", d.id)
	d.tummy = src.get("tummy", "")
	d.accent = int(src.get("accent", -1))   # (older saves have none: accent_turn)
	d.finish = src.get("finish", "plain")
	var worn: Dictionary = src.get("accessories", {})
	for k in worn:
		d.accessories[k] = Gear.renamed(String(worn[k]))
	var cups: Dictionary = src.get("cups", {})
	for k in cups:
		d.cups[k] = int(cups[k])
	var best: Dictionary = src.get("times", {})
	for k in best:
		d.times[k] = float(best[k])
	d.favorite = src.get("favorite", d.favorite)
	d.affection = float(src.get("affection", 70))
	d.rest = float(src.get("rest", 90))
	d.fullness = float(src.get("fullness", 60))
	for key in ["stats", "grades", "exp", "levels", "traits"]:
		var saved: Dictionary = src.get(key, {})
		var mine: Dictionary = d.get(key)
		for k in saved:
			mine[k] = saved[k] if key == "grades" or key == "traits" else int(saved[k])
	d.born = d.traits.duplicate()   # (from before this was kept: who it is now)
	var bt: Dictionary = src.get("born", {})
	for k in bt:
		d.born[k] = float(bt[k])
	d.trusts = bool(src.get("trusts", false))
	d.face = DinoFace.checked(src.get("face", {}))
	if d.face.is_empty():   # (from before there were faces: one to suit who it is now)
		d.face = DinoFace.roll(d.traits, d.id)
	d.bond = float(src.get("bond", 30))
	d.age_min = float(src.get("ageMin", 0))
	d.pos = Vector2(float(src.get("x", 0)), float(src.get("z", 0)))
	d.asleep = bool(src.get("asleep", false))
	d.baby = bool(src.get("baby", false))
	d.grow = float(src.get("grow", 1.0))
	var lt: Dictionary = src.get("lateTraining", {})
	for k in lt:
		d.late_training[k] = int(lt[k])
	if src.get("align") is Dictionary and not src.align.is_empty():
		for k in src.align:
			if k in Tune.LEANING.STATS:
				d.align[k] = clampf(float(src.align[k]), 0.0, 1.0)
	else:
		d._lean_from_before()
	d.cocoon_left = float(src.get("cocoonLeft", 0.0))
	d.cocoon_kind = str(src.get("cocoonKind", ""))
	d.birthdays = int(src.get("birthdays", int(d.years())))   # (older saves: no parties all at once)
	d.told_old = bool(src.get("toldOld", false))
	var fr: Dictionary = src.get("friends", {})
	for k in fr:
		d.friends[k] = float(fr[k])
	d.mate = float(src.get("mate", 0.0))
	d.dance = float(src.get("dance", 0.0))
	var rv: Dictionary = src.get("rivals", {})
	for k in rv:
		d.rivals[k] = float(rv[k])
	d.parents = src.get("parents", [])
	d.lives = int(src.get("lives", 1))
	d.original_color = src.get("originalColor", "")
	d.dye_at = float(src.get("dyeAt", 0.0))   # (older saves have none: long worn off)
	d.cozy = clampf(float(src.get("cozy", 0.0)), 0.0, Tune.COZY.MINUTES)
	d.dye_buzz = float(src.get("dyeBuzz", 0.0)) if d.dye_at > 0.0 else 0.0
	d.dye_hex = src.get("dyeHex", "")
	d.tummy_ache_until = float(src.get("tummyAcheUntil", 0.0))
	var dr: Dictionary = src.get("dragon", {})
	for k in dr:
		d.dragon[k] = int(dr[k]) if k == "n" else String(dr[k])
	d.dragon_off = Array(src.get("dragonOff", []))
	d.fortune = src.get("fortune", {})
	d.fortunes = src.get("fortunes", [])
	if src.get("wish") is Dictionary:
		d.wish = src.wish.duplicate()
	d.wishes = int(src.get("wishes", 0))
	return d


# ---- Friends and family ----

func friendship(other: DinoData) -> float:
	return float(friends.get(other.id, Tune.FRIENDS.START))


## Changes the friendship both ways (it's always shared). Returns the new
## level's name if it crossed into another level, else "".
func befriend(other: DinoData, amount: float) -> String:
	var before := friend_level(friendship(other))
	if amount > 0.0:   # (fortune cards can speed friendships up, or slow them)
		amount *= sqrt(friend_mult() * other.friend_mult())
	var v := clampf(friendship(other) + amount, -100.0, 100.0)
	friends[other.id] = v
	other.friends[id] = v
	var after := friend_level(v)
	return after if after != before else ""


## Rivalry grows both ways too (working out against each other).
func rival_with(other: DinoData, amount: float) -> void:
	var v := clampf(float(rivals.get(other.id, 0.0)) + amount, 0.0, 100.0)
	rivals[other.id] = v
	other.rivals[id] = v


func rivalry(other: DinoData) -> float:
	return float(rivals.get(other.id, 0.0))


static func friend_level(v: float) -> String:
	var name_now: String = Tune.FRIENDS.LEVELS[0][1]
	for lv in Tune.FRIENDS.LEVELS:
		if v >= lv[0]:
			name_now = lv[1]
	return name_now


## Parent and child, or brothers and sisters: never a couple.
func family_of(other: DinoData) -> bool:
	var mine: Array = parents.map(func(p): return p.get("id", ""))
	var theirs: Array = other.parents.map(func(p): return p.get("id", ""))
	if other.id in mine or id in theirs:
		return true
	for pid in mine:
		if pid != "" and pid in theirs:
			return true
	return false


## The egg two dinos lay: its color from one parent, the other or a mix,
## a tummy color maybe passed on, and each stat's grade from either parent.
static func breed_egg(a: DinoData, b: DinoData) -> Dictionary:
	var odds: Dictionary = Tune.BREED.COLOR_ODDS
	var r := randf()
	var e := {"tummy": "", "finish": "plain", "mix": false, "rarity": "bred"}
	if r < odds.parent_a:
		e.color = a.color
	elif r < odds.parent_a + odds.parent_b:
		e.color = b.color
	else:
		e.color = Eggs.mix_colors(Color(a.color), Color(b.color))
		e.mix = true
	var tummies := [a.tummy, b.tummy].filter(func(x): return x != "")
	if not tummies.is_empty() and randf() < Tune.BREED.TUMMY_INHERIT:
		e.tummy = tummies.pick_random()
	if a.finish != "plain" or b.finish != "plain":
		e.finish = [a.finish, b.finish].pick_random()   # a Pearl or Opal parent may pass it on
	var g := {}
	for s in Tune.STATS:
		if randf() < Tune.BREED.GRADE_MUTATION:
			g[s] = roll_grade()
		else:
			g[s] = [a.grades[s], b.grades[s]].pick_random()
	e.grades = g
	e.traits = nature_from(a, b)
	for p in [a, b]:   # a dragon parent may pass its horns on, as little buds
		if p.dragon_count() >= Tune.DRAGON.INHERIT_FROM and randf() < Tune.DRAGON.INHERIT:
			e.dragon = String(p.dragon.get("horns", ""))
	e.parents = [{"id": a.id, "name": a.name}, {"id": b.id, "name": b.name}]
	return e
