extends SceneTree
## Records one How to play clip (scripts/how_to.gd) from the real game, with the
## owner's hand showing the taps, as pictures in the user folder's howto/.
## Run by tools/make_howto.py, which makes them into the sheets the game plays.
var T := OS.get_environment("TOPIC"); var OUT := "user://howto/"
var f := 0; var g; var G; var DD; var a; var b; var n := 0; var start := 0; var done := false
var hand: TextureRect; var layer: CanvasLayer; var dots := []; var at := Vector2(700, 420); var x; var mem := {}
const LEN := {"look": 4.6, "pet": 4.6, "carry": 3.4, "food": 5.6, "train": 4.8, "grow": 5.0, "race": 5.0, "swim": 4.8, "fly": 4.8, "power": 4.8, "ring": 5.6, "decorate": 5.0, "games": 4.6, "eggs": 4.4}
const RATE := {"food": 1.5, "eggs": 1.0}
func _initialize(): change_scene_to_file("res://scenes/garden.tscn")
func hatch(sp, col, nm, p, face := 0.4):
	var d = DD.hatch(sp, col, nm); d.fullness = 85.0; d.rest = 90.0; d.affection = 80.0; d.baby = false; d.grow = 1.0; G.dinos.append(d); var o = g._spawn(d)
	o.position = p; o._face = face; o._face_goal = face; o._next_think = 9999.0; o.apply_size(); return o
func cam(t, dist, pitch := 0.3, yaw := 0.0):
	g._target = t; g._dist = dist; g._pitch = pitch; g._yaw = yaw; g._cam_look = t; g._cam_pos = t + g._orbit(yaw, pitch, dist)
func scr(p: Vector3) -> Vector2: return g.camera.unproject_position(p)
func setup():
	DirAccess.make_dir_recursive_absolute(OUT)
	layer = CanvasLayer.new(); layer.layer = 120; root.add_child(layer)
	hand = TextureRect.new(); hand.texture = load("res://art/ui/hand.png"); hand.expand_mode = 1; hand.stretch_mode = 5; hand.size = Vector2(128, 98); hand.visible = false; layer.add_child(hand)
	for i in 2:
		var p := Panel.new(); var s := StyleBoxFlat.new(); s.bg_color = Color(1, 1, 1, 0.75); s.set_corner_radius_all(40); s.border_color = Color("#17121f"); s.set_border_width_all(6); p.add_theme_stylebox_override("panel", s); p.size = Vector2(64, 64); p.visible = false; layer.add_child(p); dots.append(p)
	g.hud.visible = false; g.hole.visible = false; Game_mute()
	for d in g.dinos.duplicate(): G.dinos.erase(d.data); g.dinos.erase(d); d.queue_free()
	g.chosen = null
	match T:
		"look": a = hatch("blob", "#f2a65e", "Bean", Vector3(-1, 0, 2)); b = hatch("triceratops", "#b79be8", "Mochi", Vector3(2.4, 0, 1), -0.5); cam(Vector3(-3, 1.6, -1), 17.0, 0.32)
		"pet": g.hud.visible = true; a = hatch("blob", "#8dbdf0", "Bean", Vector3(0.6, 0, 2), 0.2); cam(Vector3(0.4, 0.9, 2), 9.0, 0.22)
		"carry": a = hatch("run_dino", "#ecaec6", "Tater", Vector3(-3, 0, 3), 0.5); cam(Vector3(0, 0.9, 2), 11.5, 0.42)
		"food": a = hatch("triceratops", "#8fe3b0", "Pip", Vector3(-2.2, 0, 1.6), -0.9); var p = g.plants.filter(func(q): return q.info.kind == "tree")[0]; mem.tree = p; a.position = p.position + Vector3(2.6, 0, 2.2); cam(p.position + Vector3(1.0, 1.4, 1), 9.0, 0.2, 0.35); g.choose(a)
		"train": a = hatch("flyno", "#f2c94c", "Zip", Vector3(-1.8, 0, 3), 0.9); x = g._add_item({"id": "trampoline", "x": 0.8, "z": 2.4, "rot": 0.0}); cam(Vector3(0.3, 1.2, 2.4), 9.5, 0.25); g.choose(a)
		"grow": a = hatch("blob", "#8dbdf0", "Bean", Vector3(0, 0, 2), 0.3); a.data.baby = true; a.data.grow = 0.0; a.data.late_training = {"swim": 24}; a.apply_size(); cam(Vector3(0, 0.75, 2), 6.0, 0.2)
		"decorate": g.hud.visible = true; a = hatch("blob", "#f4989a", "Bean", Vector3(3, 0, 2.6), -0.5); cam(Vector3(0, 0.8, 2), 10.5, 0.45)
		"eggs": a = hatch("blob", "#d799ec", "Mochi", Vector3(-1.5, 0, 2), 0.7); b = hatch("swim_dino", "#8dbdf0", "Bean", Vector3(1.7, 0, 2), -0.7); cam(Vector3(0.1, 0.7, 2), 7.0, 0.28); G.add_egg({"color": Color("#b2b0ee").to_html()})
		"games": g.hud.visible = true; a = hatch("run_dino", "#f2a65e", "Tater", Vector3(0, 0, 2)); a.data.stats.run = 900
		"race", "ring": a = hatch("blob", "#8dbdf0", "Bean", Vector3(0, 0, 2)); a.data.stats.run = 60; a.data.stats.stamina = 60
		"swim", "fly", "power":
			var who: Array = {"swim": ["swim_dino", "#f2c94c", "Bean"], "fly": ["flyno", "#8fe3b0", "Zip"], "power": ["triceratops", "#b79be8", "Mochi"]}[T]
			a = hatch(who[0], who[1], who[2], Vector3(0, 0, 2)); a.data.stats[T] = 60; a.data.stats.stamina = 60
			root.get_node("Music")._players.map(func(p): p.volume_db = -80.0)
func Game_mute(): root.get_node("Screen").touch = true; G.muted = true; AudioServer.set_bus_mute(0, true)
func point(p: Vector2, press := 0.0, show := true):
	hand.visible = show; hand.pivot_offset = Vector2(64, 80); hand.scale = Vector2.ONE * (1.0 - 0.14 * press); hand.position = p - Vector2(hand.size.x * 0.5, hand.size.y * 0.95) + Vector2(0, -14 + 14 * press)
func ease_(u): return smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0))
func tap_at(t, when): return clampf(1.0 - absf(t - when) / 0.12, 0.0, 1.0)
func once(k) -> bool:
	if mem.has(k): return false
	mem[k] = true; return true
func play(t: float):
	root.get_node("Screen").touch = true
	match T:
		"games":
			var mg = g.minigame; var best = null
			if mg: best = mg._target
			if best is Vector3: at = at.lerp(scr(best), 0.25) if mem.has("on") else scr(best); mem["on"] = true; point(at, 1.0)
		"look":
			if t < 1.6: # drag
				var u = ease_((t - 0.2) / 1.2); point(Vector2(760 - 420 * u, 470), 1.0 if t > 0.15 else 0.0); g._target.x = -3.0 + 5.5 * u
			elif t < 3.0:
				var u = ease_((t - 1.7) / 1.1); hand.visible = false; g._dist = 17.0 - 7.5 * u; g._target.z = -1.0 + 2.2 * u; g._target.y = 1.6 - 0.6 * u
				for i in 2: dots[i].visible = true; dots[i].position = Vector2(480, 330) + Vector2(1, -0.5) * (60 + 190 * u) * (1 if i else -1) - Vector2(32, 32)
			else:
				var u = ease_((t - 3.1) / 1.2); g._yaw = 0.75 * sin(u * PI)
				for i in 2: dots[i].visible = true; dots[i].position = Vector2(480, 330) + Vector2.from_angle(-0.46 + 0.9 * sin(u * PI)) * 280 * (1 if i else -1) - Vector2(32, 32)
			g._cam_look = g._target; g._cam_pos = g._target + g._orbit(g._yaw, g._pitch, g._dist)
		"pet":
			var p: Vector2 = scr(a.position + Vector3(0.1, 1.35, 0)); if t < 2.6: at = p
			point(at, maxf(maxf(tap_at(t, 0.5), tap_at(t, 1.1)), maxf(tap_at(t, 2.1), tap_at(t, 2.35))), t < 2.7)
			if (t > 0.5 and once("p1")) or (t > 1.1 and once("p2")): a.pet()
			if t > 2.4 and once("z"): g.focus_dino(a)
		"carry":
			var u = ease_((t - 0.6) / 1.6); var w := Vector3(-3, 0, 3).lerp(Vector3(3.0, 0, 2.2), u); 
			if t < 0.45: at = scr(a.position + Vector3(0, 1.5, 0)); point(at, ease_(t / 0.4))
			elif t < 2.5:
				if once("c"): g._touch = {"mode": "carry", "kind": "dino", "node": a, "start": Vector2.ZERO}; a.start_carry()
				a.carry_to(w); point(scr(a.global_position + Vector3(0, 1.6, 0)), 1.0)
			else:
				if once("d"): g._touch = {}; a.set_down(); a._next_think = 9999.0; a._happy = 2.0
				hand.visible = false
		"food":
			var tr = mem.tree
			if t < 0.9: point(scr(tr.position + Vector3(0, 2.2, 0)), tap_at(t, 0.5))
			else: hand.visible = false
			if t > 0.5 and once("r"): a.raid(tr, true)
			if not g.ground_fruit.is_empty() and not mem.has("ft"): mem.ft = t
			if mem.has("ft"):
				var q = t - mem.ft - 1.0
				if q > 0 and q < 1.0 and (not g.ground_fruit.is_empty() or mem.has("got")):
					if not mem.has("got"): at = scr(g.ground_fruit[0].global_position)
					point(at, tap_at(q, 0.45)); if q > 0.45 and once("got"): g.collect_ground_fruit(g.ground_fruit[0])
		"train":
			if t < 0.9: point(scr(Vector3(0.8, 0.5, 2.4)), tap_at(t, 0.5))
			else: hand.visible = false
			if t > 0.5 and once("j"): a.play_with_toy(x, true)
		"grow":
			if t < 1.7: a.data.grow = ease_(t / 1.6) * 0.97; a.apply_size()
			elif once("e"): a.data.grow = 1.0; a._grow_up(); a.data.cocoon_left = 1.3
		"decorate":
			var p0 := Vector3(-3.4, 0, 3.4); var p1 := Vector3(-1.9, 0, 1.8)
			if once("s"): g.start_placing({"id": "lantern"})
			if t < 1.8: at = scr(p0.lerp(p1, ease_((t - 0.3) / 1.2))); if not g._placing.is_empty(): g._place_follow(at)
			point(at + Vector2(0, -10), tap_at(t, 1.75), t < 2.2)
			if t > 1.8 and once("pl"): g._place_here(at)
			if t > 2.3 and once("s2"): g.start_placing({"id": "flower_bed" if load("res://scripts/tune.gd").DECOR.has("flower_bed") else "fence"})
			if t > 2.3 and t < 3.9: at = scr(Vector3(3.4, 0, 4).lerp(Vector3(1.2, 0, 1.6), ease_((t - 2.4) / 1.2))); if not g._placing.is_empty(): g._place_follow(at)
			if t > 2.3: point(at + Vector2(0, -10), tap_at(t, 3.85), t < 4.3)
			if t > 3.9 and once("pl2"): g._place_here(at)
		"eggs":
			var e = g.eggs[0] if not g.eggs.is_empty() else null
			if once("pos") and e: e.position = Vector3(0.1, 0, 2.6)
			if e: at = scr(e.position + Vector3(0, 0.7, 0))
			var k = fmod(t, 0.3); point(at, 1.0 - absf(k - 0.15) / 0.15, t < 2.6)
			if e and int(t / 0.3) != mem.get("k", -1) and t < 2.4: mem.k = int(t / 0.3); e.rock()
			if e and t > 2.4 and once("h"): g._hatch(e); a._happy = 3.0; b._happy = 3.0
			if t > 2.4: for o in g.dinos: o._next_think = 9999.0
		"race":
			if x and x._act.visible:
				var r = x._me(); if r.air > 0.0 and not mem.get("up", false): mem.jt = t
				mem.up = r.air > 0.0; var c: Vector2 = x._act.global_position + x._act.size * 0.5; point(root.get_stretch_transform().affine_inverse() * c if false else c + Vector2(20, 10), tap_at(t, mem.get("jt", -9.0) + 0.06))
		"swim", "fly", "power":
			if x and x._act.visible: point(x._act.global_position + x._act.size * 0.5 + Vector2(20, 10), mem.get("down", 0.0))
		"ring":
			if x:
				var fr = x._f[0]; point(x._nap.global_position + x._nap.size * Vector2(0.62, 0.6), 0.5 + 0.5 * sin(t * 30.0), fr.napping > 0 or fr.nap_req)
## Swim, fly and power races: a press at just the right moment, and how far
## down the hand is for it (it starts down a little before).
func well_timed() -> void:
	var r = x._me(); var sk = load("res://scripts/tune.gd").RACE_SKILL; var left := 9.0
	var speed: float = maxf(0.5, (r.pos - mem.get("pos", r.pos)) * 60.0); mem.pos = r.pos
	match T:
		"swim":
			for p in root.get_node("Music")._players: p.stop()   # (it's recorded slower than the music plays: count without it)
			var b: float = x._stroke_now(r); var u := b - floorf(b); left = minf(1.0 - u, u) * sk.BEAT_S
			if floorf(b) > mem.get("beat", INF) and r.doing == "swim": x._act_queued = true
			mem.beat = floorf(b)
		"fly":
			for z in x.way.rings:
				if absf(z - r.pos) / speed < absf(left): left = (z - r.pos) / speed
				if z > r.pos and (z - r.pos) / speed < 0.05 and mem.get("ring") != z: mem.ring = z; x._act_queued = true
			left = absf(left)
		"power":
			mem.wait = mem.get("wait", 9.0) + 1.0 / 60.0
			mem.seen = mem.get("seen", 0) + 1 if r.cue and r.cue.visible else 0   # (the arrow shows a moment first)
			if mem.seen == 15 and mem.wait > 0.5: mem.wait = 0.0; mem.shoves = mem.get("shoves", 0) + 1; x._act_queued = true
			left = mem.wait
	x.pieces = x.pieces.slice(0, 1) if T == "power" and start > 0 else x.pieces   # (no "Next" sign over the balls)
	mem.down = clampf(1.0 - left / 0.13, 0.0, 1.0)
func find(cls):
	for c in root.get_children(): if c.get_script() and c.get_script().resource_path.ends_with(cls): return c
	return null
func _process(_d):
	f += 1
	if f == 30: g = current_scene; G = root.get_node("Game"); DD = load("res://scripts/dino_data.gd"); setup()
	if f < 31: return false
	if start == 0:
		match T:
			"games":
				if f == 40: load("res://scripts/minigame.gd").begin(g, a, "star"); g._shot["auto"] = true
				if f == 40 + 60 * 5: start = f
			"race":
				if f == 34: g.start_race(a, "beginner", "run", 0)
				x = find("/race.gd"); if x and f == 60: x.auto = true; x.start_now()
				if x and x._state == "racing" and x._me().pos > 9.0: start = f
			"swim", "fly", "power":
				if f == 34: g.start_race(a, "beginner", T, 0)
				x = find("/race.gd"); if x and f == 60: x.start_now()
				if x and x._state == "racing":
					well_timed(); var me = x._me()
					if T == "swim" and me.streak >= 5: start = f
					if T == "fly" and mem.has("ring"): start = f + 20
					if T == "power" and mem.get("shoves", 0) >= 2: start = f + 12
				if f > 3000: print("nothing to show"); quit()
			"ring":
				if f == 34: a.data.stats.power = 16; a.data.stats.stamina = 40; g.start_colosseum(a, 0)
				x = find("colosseum.gd"); if x and f == 60: x.auto = true; x.start_now()
				if x and (x._f[0].napping > 0 or x._f[0].nap_req): start = f - 1
				if x and f == 150: x._f[0].stamina = 0.5; x._f[0].tired = true; x._f[1].power = 14.0
				if f > 1500: print("no nap"); quit()
			_: if f == 70: start = f
		if start == 0: return false
	elif T in ["swim", "fly", "power"]: well_timed()
	if f < start: return false
	var t := (f - start) / 60.0; play(t)
	var step := 5 if not T in ["food"] else 7
	if (f - start) % step == step - 1:
		var im := root.get_texture().get_image(); im.resize(480, 300, Image.INTERPOLATE_LANCZOS); im.save_png(OUT + "%s_%02d.png" % [T, n]); n += 1
	if t > LEN[T]: print("REC ", T, " ", n, " frames"); quit()
	return false
