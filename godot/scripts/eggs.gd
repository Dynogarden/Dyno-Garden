class_name Eggs
extends RefCounted
## Egg kinds: a color (plain or a rare mix of two), maybe a tummy color
## (two-tone), and a finish (plain, shiny, jewel). Used by the shop, race
## prizes and hatching. An egg is a Dictionary:
## {"color": hex, "tummy": hex or "", "finish": id, "mix": bool, "rarity": id}


## A random egg for the shop. `force` can ask for "two_tone", "rare"
## (black or white), "mix" and a "finish" (prizes).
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


## "Rare jewel two-tone egg" and the like.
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
	if e.get("two_tone", false) or e.get("tummy", "") != "":
		bits.append("two-tone")
	return ("a " + " ".join(bits) + " egg") if bits.size() else "an egg"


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
