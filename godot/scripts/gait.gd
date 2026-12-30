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


## How a wing turns. flap: + up, - down (rad); swept: pressed back; tilt: slicing up or pushing down. An upstroke eases
## off where the wings stand upright (further, they folded in over the neck: into the back of the head, and each
## other), and a downstroke reaches further instead. Everything that moves wings goes through here.
static func wing(species: String, side: float, flap: float, swept := 0.0, tilt := 0.0) -> Basis:
	var W: Dictionary = Tune.WING_TURN
	var top: float = W.TOP.get(species, W.TOP_REST)
	var a := top * (1.0 - exp(-flap / top)) if flap > 0.0 else flap * float(W.DOWN)
	return Basis(Vector3.UP, side * swept * W.SWEPT.x) * Basis(Vector3.RIGHT, tilt - swept * W.SWEPT.y) * Basis(Vector3.BACK, side * (a - swept * W.SWEPT.z))


## "gallops like the wind", for its card.
static func words(d: DinoData, kind: String) -> String:
	return Tune.GAITS[kind].NAMES[clampi(roundi(level(float(d.stats.get(kind, 0))) - 0.12), 0, 3)]
