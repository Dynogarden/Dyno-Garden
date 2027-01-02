class_name Portraits
extends Node
## Little pictures of your dinos' faces (for the menu wheel and the level
## bar), photographed from the real models, so they show each dino's own
## colors, accessories and dragon parts. A picture is only taken again when
## the dino's looks change.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const SIZE := 220
const BOLD := 4.4          # the ink line, times the garden's: as bold as the menus' own lines once the picture's small
const FRAMES := 5           # the camera runs this long, then stops

var _shots := {}            # dino id -> {"look", "vp", "left"}
var _waiting := []          # accessories still to photograph: [item, who gets the picture, where it goes]


## The dino's picture (blank for the first few frames). When its looks change
## it's taken again in the same place, so whatever shows it changes too.
func of(d: DinoData) -> Texture2D:
	var look := str([d.species, d.color, d.tummy, d.accent_turn(), d.finish, d.accessories, d.dragon, d.dragon_off, d.baby, d.wing_stage()[0], snappedf(d.wing_stage()[1], 0.2), d.frown, d.build, d.look, d.face, _leaning(d)])
	var shot: Dictionary = _shots.get(d.id, {})
	if shot.is_empty() or shot.look != look:
		shot = {"look": look, "vp": _photograph(d, shot.get("vp")), "head": _photograph(d, shot.get("head")), "left": FRAMES}
		shot.head.size.y = int(SIZE * 1.4)   # (room for tall hats: the same scale, just more above and below)
		for c in shot.head.get_children():
			if c is Camera3D:
				c.keep_aspect = Camera3D.KEEP_WIDTH
		for mi in Look.meshes(shot.head):   # (only what may poke out of a round frame: HudParts.face)
			if not _on_head(mi.name):
				mi.visible = false
			var own := Look.own(mi)
			if own and own.next_pass is ShaderMaterial:   # (lines go by the picture's height)
				own.next_pass.set_shader_parameter("width", float(own.next_pass.get_shader_parameter("width")) / 1.4)
		shot.vp.get_texture().set_meta("head", shot.head.get_texture())
		_shots[d.id] = shot
	return shot.vp.get_texture()


## Its second evolution, roughly: a new picture now and then as it changes, not all the time.
static func _leaning(d: DinoData) -> Dictionary:
	var out := {}
	var now := d.leaning()
	for k in now:
		out[k] = snappedf(now[k], 0.1)
	return out


## Is this part of a dino on its head? (Not its wings, tail, legs, spines or shell.)
static func _on_head(part: String) -> bool:
	for n in ["Wing", "Tail", "Leg", "DgSpine", "DgTail", "DgWing", "Acc_snail_shell", "Acc_backpack", "Acc_wind_up_key", "Acc_back_bow", "Acc_balloons", "Paint_Leg", "Plain_Leg", "Paint_Tail", "Paint_Hairs", "Paint_Burrs", "Paint_Ruff", "Paint_Barnacles", "Paint_Watch", "Evo_swim_Sail", "Evo_swim_Web", "Evo_swim_Tail", "Evo_power_Armor", "Evo_power_Tail", "Evo_power_Shell", "Evo_run_BackFin", "Evo_run_Tail", "Evo_fly_ArmWing", "Evo_fly_CalfWing", "Evo_fly_TailFan", "Evo_swim_Claw", "Evo_power_Bumps"]:
		if part.begins_with(n):
			return false
	return true


## An egg's picture, from the real one (e: its entry, as the shop has it).
func egg(e: Dictionary) -> Texture2D:
	var id := "egg " + str([e.color, e.tummy, e.finish])
	if not _shots.has(id):
		var vp := _studio()
		vp.add_child(egg_model(e))
		var cam := Camera3D.new()
		cam.fov = 11.5
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0, 0.75, 6.0), Vector3(0, 0.56, 0))
		_shots[id] = {"look": id, "vp": vp, "left": FRAMES}
	return _shots[id].vp.get_texture()


## An egg that only sits there: it's for looking at, so it never hatches.
static func egg_model(e: Dictionary) -> Egg:
	var it := Egg.new()
	it.setup({"color": e.color, "tummy": e.tummy, "finish": e.finish, "left": 9999.0})
	it.scale = Vector3.ONE / Tune.FITS.EGG   # (its picture was framed for a bigger one)
	it.set_process(false)
	return it


## An accessory's picture, put in on's `what` (its "texture" or "icon") once
## it's there: right away if it's been taken before, else one a frame, so a
## page full of colors opens smoothly.
func gear_soon(it: String, on: Object, what: String) -> void:
	if _shots.has("gear " + it):
		on.set(what, gear(it))
	else:
		_waiting.append([it, on, what])


## An accessory's picture, in its own color ("bandana:blue").
func gear(it: String) -> Texture2D:
	var id := "gear " + it
	if not _shots.has(id):
		_shots[id] = {"look": it, "vp": _photograph_gear(it), "left": FRAMES}
	return _shots[id].vp.get_texture()


func _photograph_gear(it: String) -> SubViewport:
	var vp := _studio()
	var model: Node3D = load("res://models/blob.glb").instantiate()   # (they're modeled on the dinos: only the accessory shows)
	vp.add_child(model)
	var pts := PackedVector3Array()   # (its real points: its box also counts the shapes it can stretch into)
	Gear.ride(Gear.dress(model, {Gear.slot_of(it): it}), 0.0)
	for mi in Look.meshes(model):
		if not mi.name.begins_with("Acc_"):
			mi.visible = false
		elif mi.visible:
			Look.bold_line(mi)
			var place := mi.transform   # (trouser legs hang from the dino's own legs)
			var up := mi.get_parent()
			while up is Node3D and up != model:
				place = up.transform * place
				up = up.get_parent()
			for i in mi.mesh.get_surface_count():
				pts.append_array(place * (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var mid := Vector3(0, 0.9, 0)
	var from: Vector3 = Tune.ACCESSORIES[Gear.kind_of(it)].get("view", Vector3.ZERO)
	if from == Vector3.ZERO:
		from = Vector3(1.0, 0.15, 0.35) if Tune.ACCESSORIES[Gear.kind_of(it)].get("side_view", false) else Vector3(0.4, 0.25, 1.0)
	cam.look_at_from_position(mid + from.normalized() * 6.0, mid)
	var r := Rect2()
	var view := cam.transform.affine_inverse()
	for k in pts.size():
		var p := view * pts[k]
		r = Rect2(p.x, p.y, 0, 0) if k == 0 else r.expand(Vector2(p.x, p.y))
	cam.size = maxf(maxf(r.size.x, r.size.y), 0.1) * 1.12
	cam.position += cam.basis * Vector3(r.get_center().x, r.get_center().y, 0)
	return vp


## A moving picture of a dino (the caller keeps it, and stops it when it's
## out of sight): its viewport's child "Who" is the Racer to animate.
func live(d: DinoData) -> SubViewport:
	return _photograph(d)


func _photograph(d: DinoData, again: SubViewport = null) -> SubViewport:
	var vp := _studio(again)
	var who := Racer.new()
	vp.add_child(who)
	who.setup(d)
	who.name = "Who"
	who._next_blink = 99.0
	for mi in Look.meshes(who):
		Look.bold_line(mi)
		var own := Look.own(mi)
		if own and own.next_pass is ShaderMaterial:
			var n := String(mi.name)   # (small things, like horns and hats, would drown in it)
			if n == "Evo_power_Helmet":   # (a fine line round its rim, and a bold one behind it round its outside)
				var bold: ShaderMaterial = own.next_pass.duplicate()
				bold.set_shader_parameter("width", float(bold.get_shader_parameter("width")) * BOLD)
				bold.set_shader_parameter("depth_push", Look.DINO_LINE_PUSH)
				bold.set_shader_parameter("push_widths", Tune.INK.BEHIND)
				own.next_pass.next_pass = bold
				continue
			var small := n.begins_with("Dg") or n.begins_with("Acc_") or n.begins_with("Tail") or n.begins_with("Wing") or n == "Evo_fly_Crest" or mi.has_meta("dragon") or (n.begins_with("Paint_") and d.look != "thistle")
			own.next_pass.set_shader_parameter("width", float(own.next_pass.get_shader_parameter("width")) * (BOLD * 0.6 if small else BOLD))
	who.rotation.y = Tune.LOOKS[d.look].FACES if d.look != "" else 0.5
	var k := d.size()
	var h: float = ({"swim_dino": 1.37, "run_dino": 1.3, "triceratops": 1.32}.get(d.species, 1.22) + 0.18 * d.grown()) * k
	var cam := Camera3D.new()
	cam.fov = 25.0 if d.species == "triceratops" else 22.0
	var more := Evolved.taller(d.species, who._evo) if not who._evo.is_empty() else 0.0   # (room for a second evolution's horns and frill)
	if d.species == "swim_dino" and not who._evo.is_empty():   # (a swim dino's whole head goes up: the camera with it)
		h += Evolved.head(d.species, who._evo).y * Tune.SPECIES[d.species].scale * k
		more = 0.0
	h += more * 0.4 * k
	cam.fov += more * 11.0
	vp.add_child(cam)
	var side := 0.18 * k * signf(who.rotation.y)   # (toward its nose)
	if d.look != "" and Tune.LOOKS[d.look].has("BIG_WINGS"):
		side = -0.27 * k
		cam.fov = 23.5
		for w in who._wings:   # (such big wings would be cut off by the frame)
			who._parts[w].visible = false
	cam.look_at_from_position(Vector3(side, h + 0.2 * k, 4.6 * k), Vector3(side, h, 0))
	return vp


## An empty little world with its own light and a clear background (`again`:
## one that's been used, cleared out).
func _studio(again: SubViewport = null) -> SubViewport:
	var vp := again if again else SubViewport.new()
	for c in vp.get_children():
		vp.remove_child(c)
		c.queue_free()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not again:
		add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("#fff2ea")
	we.environment.ambient_light_energy = 0.5
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -30, 0)
	sun.light_energy = Look.light(1.1)
	vp.add_child(sun)
	return vp


func _process(_delta: float) -> void:
	while not _waiting.is_empty():
		var w: Array = _waiting.pop_front()
		if is_instance_valid(w[1]):   # (the page may have been closed since)
			w[1].set(w[2], gear(w[0]))
			break
	for id in _shots:
		var s: Dictionary = _shots[id]
		if s.left > 0:
			s.left -= 1
			if s.left == 0:   # the picture stays; everything that made it goes
				for vp: SubViewport in [s.vp, s.get("head")]:
					if vp:
						vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
						for c in vp.get_children():
							c.queue_free()
