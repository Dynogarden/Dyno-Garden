class_name DinoCode
extends RefCounted
## A dino as a code to send to a friend: a line of letters holding a copy of
## it (its looks, skills and personality; nothing about you or your garden).
## Sent as a link that opens the game with the dino in it, but pasting works
## too, even a whole message with the code somewhere inside. A friend's copy is
## kept in Game.visitors (saved as its code) and races yours at the Stadium.
##
## Codes come from anywhere, so nothing in one is trusted: whatever this game
## doesn't know is left out, and every number is kept within reason.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const MARK := "FDW1-"          # (1: how it's written; a new way gets a new number)
const PAGE := "https://dynogarden.github.io/Dyno-Garden/"   # where the game is, for links sent from anywhere but a browser
const STATS := ["swim", "fly", "run", "power", "stamina"]                          # (their order in a code: never change these)
const TRAITS := ["social", "curious", "playful", "shy", "brave", "bossy"]
const PARTS := ["horns", "spines", "tail", "wings"]
const FINISHES := ["plain", "shiny", "jewel"]
const MOST := 4000             # bytes in one, at most


## Which dino it is, without saying anything else: the same each time it's
## sent, so a newer copy takes the older one's place.
static func tag(d: DinoData) -> String:
	return d.id.trim_prefix("friend_") if d.guest else d.id.sha256_text().left(10)


static func write(d: DinoData) -> String:
	var worn := []
	for slot in d.accessories:
		worn.append(d.accessories[slot])
	var row := [tag(d), d.name, d.species, Color(d.color).to_html(false), Color(d.tummy).to_html(false) if d.tummy != "" else "", FINISHES.find(d.finish), worn,
		STATS.map(func(s): return int(d.stats.get(s, 0))),
		TRAITS.map(func(t): return roundi(float(d.traits.get(t, 0.3)) * 100.0)),
		[d.face.get("eyes", "round"), d.face.get("mouth", "none")],
		[d.dragon_count()] + PARTS.map(func(p): return d.dragon_look(p)) if d.dragon_count() > 0 else [],
		roundi(d.grow * 100.0) if d.baby else -1, snappedf(d.years(), 0.1)]
	if d.baby:   # (what it's leaning toward shows in its shape)
		row.append(STATS.map(func(s): return int(d.late_training.get(s, 0))))
	else:
		row.append([])
	row.append(d.accent_turn())
	row.append(Tune.LEANING.STATS.map(func(s): return roundi(float(d.align.get(s, 0.0)) * 100.0)) if d.leans() else [])   # (its second evolution)
	var bytes := JSON.stringify(row).to_utf8_buffer()
	var packed := bytes.compress(FileAccess.COMPRESSION_DEFLATE)
	var sum := _sum(packed)
	sum.append_array(packed)
	# (it ends in a z because links in messages may lose a - or _ at the end)
	return MARK + Marshalls.raw_to_base64(sum).replace("+", "-").replace("/", "_").replace("=", "") + "z"


## A friend's dino's code, as it's saved (it never changes, so it's only written once).
static func kept(d: DinoData) -> String:
	if not d.has_meta("code"):
		d.set_meta("code", write(d))
	return d.get_meta("code")


## Reads one, from the code, its link or a message with either in it. Gives
## the dino, or in words why it won't do.
static func read(text: String) -> Variant:
	if text.length() > 20000:
		return "That's a lot more than a dino code."
	var find := RegEx.create_from_string(MARK + "[A-Za-z0-9_-]+z")
	var found := find.search_all(text)
	found.append_array(find.search_all(text.replace("\n", "").replace("\r", "").replace(" ", "")))   # (some apps break long lines)
	if found.is_empty():
		return "There's a piece of that code missing. Copy the whole message." if text.contains(MARK) else ("That code is from a newer version of the game. Reload the game, then try again." if RegEx.create_from_string("FDW[0-9]+-").search(text) else "There's no dino code in that.")
	var why := ""
	for m in found:
		var got: Variant = _unpack(m.get_string())
		if got is DinoData:
			return got
		why = got
	return why


static func _unpack(code: String) -> Variant:
	var torn := "There's a piece of that code missing. Copy the whole message."
	var b := code.substr(MARK.length(), code.length() - MARK.length() - 1).replace("-", "+").replace("_", "/")
	if b.length() % 4 == 1:
		return torn
	while b.length() % 4:
		b += "="
	var raw := Marshalls.base64_to_raw(b)
	if raw.size() < 12 or raw.slice(0, 3) != _sum(raw.slice(3)):
		return torn
	var bytes := raw.slice(3).decompress_dynamic(MOST, FileAccess.COMPRESSION_DEFLATE)
	var json := JSON.new()
	if bytes.is_empty() or json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Array or json.data.size() < 13:
		return torn
	return _dino(json.data)


static func _sum(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish().slice(0, 3)


static func _num(v: Variant, low: float, high: float) -> float:
	return clampf(v, low, high) if (v is float or v is int) and is_finite(v) else low


static func _list(v: Variant, n: int) -> Array:
	var out: Array = v.slice(0, n) if v is Array else []
	while out.size() < n:
		out.append(null)
	return out


static func _dino(row: Array) -> Variant:
	if not Tune.SPECIES.has(row[2]):
		return "That dino is from a newer version of the game. Reload the game, then try again."
	var who := str(row[0])
	if not who.is_valid_hex_number() or who.length() > 16 or not Color.html_is_valid(str(row[3])):
		return "That code doesn't make a dino."
	var d := DinoData.new()
	d.guest = true
	d.id = "friend_" + who
	d.name = DinoData.clean_name(str(row[1]).left(60))
	if d.name == "":
		d.name = "Dino"
	d.species = row[2]
	d.color = "#" + Color.html(str(row[3])).to_html(false)
	if row[4] is String and row[4] != "" and Color.html_is_valid(row[4]):
		d.tummy = "#" + Color.html(row[4]).to_html(false)
	d.finish = FINISHES[int(_num(row[5], 0, FINISHES.size() - 1))]
	for it in _list(row[6], 6):
		if it is String and it.count(":") == 1 and Tune.ACCESSORIES.has(Gear.kind_of(it)) and Gear.color_id_of(it) in Gear.colors(Gear.kind_of(it)):
			d.accessories[Gear.slot_of(it)] = it
	var st := _list(row[7], STATS.size())
	var tr := _list(row[8], TRAITS.size())
	for s in Tune.STATS:
		d.stats[s] = int(_num(st[STATS.find(s)], 0, Tune.STAT_MAX)) if s in STATS else 0
		d.grades[s] = "E"
		d.exp[s] = 0
		d.levels[s] = 0
	for t in Tune.TRAITS:
		d.traits[t] = _num(tr[TRAITS.find(t)], 0, 100) / 100.0 if t in TRAITS else 0.3
	d.born = d.traits.duplicate()
	var f := _list(row[9], 2)
	d.face = DinoFace.checked({"eyes": str(f[0]), "mouth": str(f[1])})
	var dr := _list(row[10], 1 + PARTS.size())
	var n := int(_num(dr[0], 0, Tune.DRAGON.FULL))
	if n > 0:
		d.dragon["n"] = n
		for i in PARTS.size():
			if Tune.DRAGON.LOOKS.has(str(dr[i + 1])):
				d.dragon[PARTS[i]] = str(dr[i + 1])
	if row.size() > 14:   # (codes from before there were accent colors have none: DinoData.accent_turn)
		d.accent = int(_num(row[14], -1, 359))
	var grown := _num(row[11], -1, 100)
	if grown >= 0.0:
		d.baby = true
		d.grow = grown / 100.0
		var lt := _list(row[13] if row.size() > 13 else null, STATS.size())
		for i in STATS.size():
			d.late_training[STATS[i]] = int(_num(lt[i], 0, 9999))
	d.age_min = _num(row[12], 0, 40) * Game.year_min
	if row.size() > 15 and d.leans():
		var al := _list(row[15], Tune.LEANING.STATS.size())
		var left := 1.0   # (never more than 1 in all)
		for i in al.size():
			var v := minf(_num(al[i], 0, 100) / 100.0, left)
			left -= v
			d.align[Tune.LEANING.STATS[i]] = v
	d.bond = 100.0
	d.affection = 100.0
	d.rest = 100.0
	d.fullness = 100.0
	return d


## The message a friend gets: a line about it, and the link.
static func message(d: DinoData) -> String:
	return "Meet %s, from my Funky Dino World! Open this to race:\n%s#dino=%s" % [d.name, page(), write(d)]


## The page the game's on now (or the published one, if it isn't on a page).
static func page() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("location.origin + location.pathname", true))
	return PAGE


## Is it being played on the test server at home? (Links from there don't work anywhere else.)
static func at_home() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("/^(localhost|127\\.|10\\.|192\\.168\\.|172\\.(1[6-9]|2\\d|3[01])\\.)|\\.(local|lan|localhost|internal)$|^[^.]+$/.test(location.hostname)", true))
