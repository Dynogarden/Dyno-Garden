class_name Gait
extends RefCounted
## How a dino moves by how good it is (Tune.GAITS): on foot it toddles, jogs,
## runs, then gallops flat out; in water it dog-paddles, paddles, swims a
## crawl, then dives along like a dolphin; in the air it flutters, flaps,
## flies strongly, then soars. Used in the garden (dino.gd) and in races
## (racer.gd). Between two styles it's a blend, so it changes bit by bit.


## 0 to 3: which style, and how far on toward the next.
const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

static func level(stat: float) -> float:
	var at: Array = Tune.GAITS.AT
	for i in range(1, at.size()):
		if stat < float(at[i]):
			return i - 1 + (stat - float(at[i - 1])) / (float(at[i]) - float(at[i - 1]))
	return at.size() - 1.0


## The numbers for a way of moving ("run", "swim", "fly") at a level.
static func at_level(kind: String, lv: float) -> Dictionary:
	var out := {}
	var i := mini(int(lv), 2)
	# (it settles into each style and changes over in between)
	var f := smoothstep(0.25, 1.0, lv - i)
	var g: Dictionary = Tune.GAITS[kind]
	for k in g:
		if k != "NAMES":
			out[k] = lerpf(g[k][i], g[k][i + 1], f)
	return out


static func of(d: DinoData, kind: String) -> Dictionary:
	return at_level(kind, level(float(d.stats.get(kind, 0))))


## How its wings are held to glide.
static func spread(d: DinoData) -> float:
	return Tune.GAITS.SPREAD.get(d.species, Tune.GAITS.SPREAD_REST)


## "gallops like the wind", for its card.
static func words(d: DinoData, kind: String) -> String:
	return Tune.GAITS[kind].NAMES[clampi(roundi(level(float(d.stats.get(kind, 0))) - 0.12), 0, 3)]
