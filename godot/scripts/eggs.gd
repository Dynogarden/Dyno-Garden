class_name Eggs
extends RefCounted
## Egg kinds: a color (plain or a rare mix of two), maybe a tummy color
## (two-tone), and a finish (plain, Pearl, Opal: Tune.EGGS.FINISHES). Used by the shop, race
## prizes and hatching. An egg is a Dictionary:
## {"color": hex, "tummy": hex or "", "finish": id, "mix": bool, "rarity": id}


## A random egg for the shop. `force` can ask for "two_tone", "rare"
## (black or white), "mix" and a "finish" (prizes).
const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

static func roll(force := {}) -> Dictionary:
	var e := {"tummy": "", "finish": "plain", "mix": false}
	var cr: Dictionary = Tune.EGGS.COLOR_RARITY
	if force.get("mix", false) or (not force.has("rare") and randf() < Tune.EGGS.RARE_MIX_CHANCE):
		var ids: Array = cr.keys()
		ids.shuffle()
		e.color = mix_colors(Color(Tune.COLORS[ids[0]].hex), Color(Tune.COLORS[ids[1]].hex))
		e.mix = true
		e.rarity = "mix"
	else:
		var id: String
		if force.get("rare", false):
			id = ["black", "white"].pick_random()
		else:
			id = _weighted(cr)
		e.color = Tune.COLORS[id].hex
		e.rarity = cr[id]
	if force.get("two_tone", false) or (not force.has("finish") and randf() < Tune.EGGS.TWO_TONE_CHANCE):
		var others: Array = Tune.COLORS.values().map(func(c): return c.hex).filter(func(h): return h != e.color)
		e.tummy = others.pick_random()
	if force.has("finish"):
		e.finish = force.finish
	else:
		for f in ["jewel", "shiny"]:
			if randf() < Tune.EGGS.FINISHES[f].chance:
				e.finish = f
				break
	return e


static func _weighted(cr: Dictionary) -> String:
	var total := 0.0
	for id in cr:
		total += Tune.EGGS.RARITY[cr[id]].weight
	var r := randf() * total
	for id in cr:
		r -= Tune.EGGS.RARITY[cr[id]].weight
		if r <= 0.0:
			return id
	return cr.keys()[0]


static func price(e: Dictionary) -> int:
	var p: int = Tune.EGGS.RARITY[e.get("rarity", "common")].price
	if e.get("tummy", "") != "":
		p += Tune.EGGS.TWO_TONE_PRICE
	p += int(Tune.EGGS.FINISHES[e.get("finish", "plain")].price)
	return p


## "an ✨ opal egg with a blue tummy" and the like.
static func describe(e: Dictionary) -> String:
	if e.has("parents"):
		return "%s and %s's egg" % [e.parents[0].name, e.parents[1].name]
	var bits := []
	var f: Dictionary = Tune.EGGS.FINISHES[e.get("finish", "plain")]
	if f.label != "":
		bits.append("%s %s" % [f.icon, f.label.to_lower()])
	if e.get("mix", false):
		bits.append("rare mix")
	elif e.get("rare", false) or e.get("rarity", "") == "rare":
		bits.append("rare")
	return (("an " if f.label.left(1) in ["A", "E", "I", "O", "U"] else "a ") + " ".join(bits) + " egg" if bits.size() else "an egg") + tummy_words(e)


## " with a blue tummy" for a two-tone egg: its tummy has a color of its own ("" for the rest).
static func tummy_words(e: Dictionary) -> String:
	for id in Tune.COLORS:
		if Tune.COLORS[id].hex == e.get("tummy", ""):
			return " with %s %s tummy" % ["an" if Tune.COLORS[id].label[0] in "aeiou" else "a", Tune.COLORS[id].label]
	return " with a two-tone tummy" if e.get("two_tone", false) or e.get("tummy", "") != "" else ""


## The label for a shop tile: "Uncommon pink", "Rare mix", ...
static func color_name(e: Dictionary) -> String:
	if e.get("mix", false):
		return "Rare mix"
	for id in Tune.COLORS:
		if Tune.COLORS[id].hex == e.color and e.has("rarity") and Tune.EGGS.RARITY.has(e.rarity):
			return "%s %s" % [Tune.EGGS.RARITY[e.rarity].label, Tune.COLORS[id].label]
	return "Egg"


## Two colors blended halfway (keeps them bright: mixed in OKLab-ish space
## by blending lightness and hue separately).
static func mix_colors(a: Color, b: Color) -> String:
	var h1 := a.h
	var h2 := b.h
	if absf(h1 - h2) > 0.5:
		if h1 < h2:
			h1 += 1.0
		else:
			h2 += 1.0
	var h := fposmod((h1 + h2) * 0.5, 1.0)
	var c := Color.from_hsv(h, maxf(a.s, b.s) * 0.9, (a.v + b.v) * 0.5)
	return "#" + c.to_html(false)


## A dino's own tint of its egg's color (Tune.TINT): one of a few rolled, the
## one least like the dinos you already have.
static func tint(hex: String, much := 1.0) -> String:
	var T: Dictionary = Tune.TINT
	var from := Color(hex)
	var best := hex
	var best_gap := -1.0
	for i in int(T.TRIES):
		var c := Color(shade(hex, much))
		var gap := 9.0
		for o in Game.dinos + Game.box + Game.pit:
			var q := Color(o.color)
			gap = minf(gap, Vector3(c.r - q.r, c.g - q.g, c.b - q.b).length())
		gap = minf(gap, 0.12) + 0.5 * Vector3(c.r - from.r, c.g - from.g, c.b - from.b).length()   # (and not just the plain color again)
		if gap > best_gap:
			best_gap = gap
			best = "#" + c.to_html(false)
	return best


## Any tint of a color.
static func shade(hex: String, much := 1.0) -> String:
	var T: Dictionary = Tune.TINT
	var from := Color(hex)
	var h: float = from.h + randf_range(-1.0, 1.0) * T.HUE * much
	var s: float = from.s * (1.0 + randf_range(-1.0, 1.0) * T.SAT * much)
	var v: float = from.v + randf_range(-1.0, 1.0) * T.VALUE * much
	if from.s < 0.13:   # black and white: a hint of any color
		h = randf()
		s = randf_range(0.02, T.GRAY * (1.6 if from.v < 0.5 else 1.0))
		v = from.v + randf_range(-0.5, 0.7) * T.VALUE * much if from.v < 0.5 else from.v + randf_range(-0.4, 0.5) * T.VALUE * much
	return "#" + Color.from_hsv(fposmod(h, 1.0), clampf(s, 0.0, 0.85), clampf(v, 0.16, 0.98)).to_html(false)
