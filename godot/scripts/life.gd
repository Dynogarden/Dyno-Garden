class_name Life
extends Node3D
## The big moments of a dino's life in the garden: its birthday party (friends
## in party hats round a cake), and the end of a long life, when it curls up
## in a pink cocoon and leaves an egg that hatches as the same dino again. With
## "Passing on" switched on (Settings → Extras) a dino without much of a bond
## or a good friend rests in a gray cocoon instead, and a flower grows where it
## lay. Ages, bonds and lifespans are DinoData's; numbers in Tune.LIFE.
## Test: --birthday, --endlife[=pass], --years=fast.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

var garden: Node
var _next := 4.0
var _busy := false             # a party's on
var _flowers := []             # [entry, node]


func setup(g: Node) -> void:
	garden = g
	for m in memorials():
		_plant(m)


static func memorials() -> Array:
	var g: Dictionary = Game.gardens[Game.garden_id]
	if not g.has("memorials"):
		g["memorials"] = []
	return g.memorials


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = Tune.LIFE.CHECK_S
	if _busy or garden.minigame or garden.cocoon_busy():   # (one big moment at a time)
		return
	for d: Dino in garden.dinos:
		if d.data.elder() and not d.data.told_old:
			d.data.told_old = true
			garden.float_text(d, "🕰️", Color.WHITE)
			Game.say("%s is getting on in years: a little slower, a little sleepier. Lots of love makes for a happy last stretch. 🕰️" % d.data.name)
	var free: Array = garden.dinos.filter(func(d): return not d.data.baby and _free(d))
	for d: Dino in free:
		if d.data.years() >= d.data.lifespan():
			end_of_life(d)
			return
	for d: Dino in garden.dinos:
		if int(d.data.years()) > d.data.birthdays and _free(d):
			birthday(d)
			return


func _free(d: Dino) -> bool:
	return d.is_free() and not d.is_asleep() and d.data.cocoon_left <= 0.0


# ---- Birthdays ----

func birthday(d: Dino) -> void:
	var L: Dictionary = Tune.LIFE
	var year := int(d.data.years())
	d.data.birthdays = year
	var friends: Array = garden.dinos.filter(func(o): return o != d and _free(o) and d.data.friendship(o.data) >= L.FRIEND_AT \
		and GardenMap.side(o.position) == GardenMap.side(d.position))
	friends.sort_custom(func(a, b): return d.data.friendship(a.data) > d.data.friendship(b.data))
	friends = friends.slice(0, L.PARTY_FRIENDS)
	var party: Array = [d] + friends
	var reach := 1.0
	for p: Dino in party:
		reach = maxf(reach, p.nose() + 0.75)
	var middle: Vector3 = garden._huddle_spot(d.position, reach + 1.2)
	if middle == Vector3.INF:
		d.data.birthdays = year - 1   # (no room for a party just now: it'll have it later)
		_next = 30.0
		return
	_busy = true
	Game.say("🎂 It's %s's birthday! %s is %d today%s" % [d.data.name, d.data.name, year,
		(", and %s came to celebrate!" % _list(friends)) if not friends.is_empty() else "!"])
	garden.float_text(d, "🎂", Color.WHITE)
	d.hop(3.0)
	var jobs := {}
	var here := {}
	var first := atan2(d.position.x - middle.x, d.position.z - middle.z)
	# (Spread round the back and sides, so nobody's between you and the cake.)
	if OS.get_cmdline_user_args().has("--lifelog"):
		print("cake at ", middle, " camera ", garden.camera_position(), " birthday dino ", d.position)
	var toward := atan2(garden.camera_position().x - middle.x, garden.camera_position().z - middle.z) + PI
	for i in party.size():
		var p: Dino = party[i]
		var a: float = toward + (0.0 if i == 0 else [0.95, -0.95, 1.9][i - 1])
		var job: int = p._start_job("party")
		jobs[p] = job
		_come(p, job, middle + Vector3(sin(a), 0, cos(a)) * reach, middle, here)
	var girl = garden.girl   # (sheepy girl comes too, at the side, so she's not in front of the cake)
	if girl:
		var side: float = toward - 1.9
		girl.fun.invited(middle, middle + Vector3(sin(side), 0, cos(side)) * (reach + 0.45), d)
	var there := func(p) -> bool: return is_instance_valid(p) and p._alive(jobs[p])
	var cake := _cake(year)
	add_child(cake)
	cake.position = middle
	cake.scale = Vector3.ONE * 0.01
	cake.create_tween().tween_property(cake, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 50:
		await get_tree().create_timer(0.2).timeout
		if party.filter(there).all(func(p): return here.has(p)):
			break
	var come: Array = party.filter(func(p): return there.call(p) and here.has(p))
	if d in come:
		for p: Dino in come:
			p.party_hat(true)
			p.hop(2.4)
		if garden.girl:
			garden.girl.fun.celebrate(true, middle)
		Music.sting("birthday")
		Game.say("🎶 Happy birthday, %s! 🎶" % d.data.name)
		for beat in 6:
			if beat == 2:
				Snaps.take(garden, "birthday", come.filter(there) + [cake], Tune.BOOK.MOMENTS.birthday.say % [d.data.name, ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"][year - 1] if year <= 10 else str(year)], 0.0, 1.9)
			await get_tree().create_timer(0.62).timeout
			for p: Dino in come.filter(there):
				p._happy = 1.5
				if (beat + come.find(p)) % 2 == 0:
					p.hop(2.0)
			if garden.girl and garden.girl.fun.partying() and beat in [0, 3]:
				garden.girl.fun.toot()
			if beat == 3:
				_blow_out(cake)
				garden.color_puff(middle + Vector3(0, 1.3, 0), Color("#fff3c4"), 10)
		if there.call(d):
			Game.say("Everyone has a bite of cake. 🍰")
		for p: Dino in come.filter(there):
			p._nod = 0.6
			p.data.change("fullness", L.CAKE_FULLNESS)
			garden.float_text(p, "🍰", Color.WHITE)
			if p != d:
				d.data.befriend(p.data, L.PARTY_FRIENDSHIP)
		d.data.change("affection", L.PARTY_AFFECTION)
		d.data.add_bond(L.PARTY_BOND)
		await get_tree().create_timer(1.8).timeout
	if garden.girl:
		garden.girl.fun.celebrate(false)
	for p in party:
		if is_instance_valid(p):
			p.party_hat(false)
			if p._alive(jobs[p]):
				p._done(jobs[p], 1.5)
	var tw := cake.create_tween()
	tw.tween_property(cake, "scale", Vector3.ONE * 0.01, 0.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(cake.queue_free)
	_busy = false
	Game.save_game()


func _come(p: Dino, job: int, spot: Vector3, middle: Vector3, here: Dictionary) -> void:
	if await p.join_huddle(job, spot, middle):
		here[p] = true


func _list(dinos: Array) -> String:
	var n := dinos.map(func(p): return p.data.name)
	return n[0] if n.size() == 1 else ", ".join(n.slice(0, -1)) + " and " + n[-1]


## A pink and cream cake with a candle for each year.
func _cake(years: int) -> Node3D:
	var n := Node3D.new()
	var tier := func(r: float, h: float, y: float, c: Color, line := 2.4) -> void:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = 28
		m.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Look.flat(c, line)
		mi.position.y = y + h * 0.5
		n.add_child(mi)
	tier.call(0.72, 0.07, 0.0, Color.WHITE)
	tier.call(0.58, 0.34, 0.07, Color("#f6c98a"))
	tier.call(0.6, 0.12, 0.33, Color("#ff9ec4"))
	tier.call(0.36, 0.26, 0.45, Color("#fff3df"))
	tier.call(0.38, 0.1, 0.63, Color("#ff9ec4"))
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	ball.radial_segments = 8
	ball.rings = 4
	for i in 12:
		var a := TAU * i / 12.0
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = Look.flat([Color("#ffd23f"), Color("#8bd7ea"), Color.WHITE][i % 3], 0.0)
		mi.position = Vector3(cos(a) * 0.6, 0.4, sin(a) * 0.6)
		n.add_child(mi)
	var stick := CylinderMesh.new()
	stick.top_radius = 0.026
	stick.bottom_radius = 0.026
	stick.height = 0.2
	stick.radial_segments = 8
	var count := clampi(years, 1, 12)
	for i in count:
		var a := TAU * i / count
		var at := Vector3(cos(a), 0, sin(a)) * (0.0 if count == 1 else 0.25) + Vector3(0, 0.83, 0)
		var c := MeshInstance3D.new()
		c.mesh = stick
		c.material_override = Look.flat([Color("#8bd7ea"), Color("#ffd23f"), Color("#d799ec")][i % 3], 1.4)
		c.position = at
		n.add_child(c)
		var f := MeshInstance3D.new()
		f.mesh = ball
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color("#ffb347")
		f.material_override = glow
		f.scale = Vector3(0.7, 1.5, 0.7)
		f.position = at + Vector3(0, 0.17, 0)
		f.add_to_group("candle_flames")
		n.add_child(f)
	n.add_child(Look.contact_shadow(0.8))
	return n


func _blow_out(cake: Node3D) -> void:
	for f in cake.get_children():
		if f.is_in_group("candle_flames"):
			f.visible = false


# ---- The end of a life, and the next one ----

## Would this dino come back? Always, unless "Passing on" is on: then it takes
## a strong bond and a good friend (or being the only one).
func comes_back(d: DinoData) -> bool:
	if not Game.passing_on or Game.all_dino_count() <= 1:
		return true
	return d.bond >= Tune.LIFE.REBORN_BOND and garden.dinos.any(func(o): return o.data != d and d.friendship(o.data) >= Tune.LIFE.FRIEND_AT)


func end_of_life(d: Dino, forced := "") -> void:
	var back := comes_back(d.data) if forced == "" else forced != "pass"
	d.data.cocoon_kind = "reborn" if back else "pass"
	d.data.cocoon_left = Tune.EVOLVE.COCOON_SECONDS
	Sfx.play("pet" if back else "yawn", 0.8)
	d._enter_cocoon()
	Game.say(("💗 %s has lived a long, happy life, and curls up in a soft pink cocoon…" if back
		else "🩶 %s has lived a long life, and curls up in a quiet gray cocoon…") % d.data.name)
	Game.save_game()


## Its last cocoon opens: an egg to be born from again, or a flower.
func cocoon_opened(d: Dino) -> void:
	var data := d.data
	var at := d.position
	Game.dinos.erase(data)
	if data.cocoon_kind == "reborn":
		data.cocoon_kind = ""
		data.cocoon_left = 0.0
		var e := {"color": data.color, "tummy": data.tummy, "finish": data.finish, "reborn": data.to_dict(), "parents": data.parents,
			"left": float(Tune.LIFE.EGG_S), "sooner": 0.0, "x": at.x, "z": at.z}
		Game.eggs.append(e)
		garden.send_away(d, "💗")
		garden._spawn_egg(e)
		garden.color_puff(at + Vector3(0, 0.8, 0), Color("#ff9ec4"), 14)
		Sfx.play("level")
		Game.say("💗 The cocoon opens… and there's an egg! %s will be born again soon. 🥚" % data.name)
	else:
		var m := {"name": data.name, "years": int(data.years()), "lives": data.lives, "color": data.color, "x": at.x, "z": at.z}
		memorials().append(m)
		garden.send_away(d, "🌸")
		_plant(m)
		Game.say("🌸 %s has passed on, after %s. A little flower grows where %s rested." % [data.name, _years(m.years), data.name])
	Game.save_game()


static func _years(n: int) -> String:
	return "%d year%s" % [n, "" if n == 1 else "s"] if n > 0 else "less than a year"


## A flower where a dino rested, in its color. Tap it to remember them.
func _plant(m: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(float(m.x), 0, float(m.z))
	var part := func(mesh: Mesh, at: Vector3, c: Color, line := 2.2) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Look.flat(c, line)
		mi.position = at
		n.add_child(mi)
		return mi
	var stem := CylinderMesh.new()
	stem.top_radius = 0.035
	stem.bottom_radius = 0.045
	stem.height = 0.62
	stem.radial_segments = 8
	part.call(stem, Vector3(0, 0.31, 0), Color("#5fb35a"))
	var petal := SphereMesh.new()
	petal.radius = 0.13
	petal.height = 0.26
	petal.radial_segments = 14
	petal.rings = 7
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		part.call(petal, Vector3(cos(a) * 0.16, 0.7 + sin(a) * 0.16, 0.0), Color(str(m.get("color", "#ff9ec4"))).lerp(Color.WHITE, 0.35))
	part.call(petal, Vector3(0, 0.7, 0.05), Color("#ffd23f")).scale = Vector3.ONE * 0.75
	for s in [-1.0, 1.0]:
		var leaf: MeshInstance3D = part.call(petal, Vector3(s * 0.15, 0.14, 0), Color("#6cc96a"))
		leaf.scale = Vector3(1.1, 0.35, 0.6)
		leaf.rotation.z = s * 0.5
	n.add_child(Look.contact_shadow(0.3))
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	body.set_meta("memorial", "🌸 In loving memory of %s, who lived for %s%s." % [m.name, _years(int(m.years)), " in life number %d" % int(m.lives) if int(m.get("lives", 1)) > 1 else ""])
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.0, 0.7)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	n.add_child(body)
	_flowers.append([m, n])
