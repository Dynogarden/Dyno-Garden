class_name Look
extends RefCounted
## Materials for the cartoon look: flat toon shading plus a dark ink outline
## around everything. Shared by every dino and piece of scenery.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

static var _cache := {}


## The hand-drawn writing (Gaegu), with emoji and symbols to fall back on.
## The fonts are packed in fonts/ (made by tools/make_fonts.py), since a
## browser won't let the game use the computer's own fonts. Godot's own
## font (used where no font is set) gets the same emoji and symbols.
static var _hand: FontFile

static func hand_font() -> FontFile:
	if _hand == null:
		var extras: Array[Font] = [load("res://fonts/emoji.ttf"), load("res://fonts/symbols.ttf"),
			load("res://fonts/math.ttf"), load("res://fonts/symbols_more.ttf")]
		var plain := ThemeDB.fallback_font
		if plain and plain.fallbacks.is_empty():
			plain.fallbacks = extras
		_hand = load("res://fonts/gaegu.ttf")
		var all: Array[Font] = extras.duplicate()
		if plain:
			all.append(plain)    # letters Gaegu doesn't have (é, ñ, ...)
		_hand.fallbacks = all
	return _hand


## How bright lights are set: dimmer in the web's renderer (Tune.WEB).
static func on_web_renderer() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


static func light(energy: float) -> float:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return energy * Tune.WEB.LIGHT
	return energy


## Sets one shader setting on just this mesh: each mesh that needs its own
## settings (dino colors, fading, fruit shine) gets its own copy of its
## material. (Godot's shared "instance uniform" pool did this before, but it
## got scrambled when things came and went quickly: dinos flashed black and
## scenery took the wrong colors.) `outline_too` also sets it on the ink line.
static func param(mi: GeometryInstance3D, name: String, value: Variant, outline_too := false) -> void:
	var m := own(mi)
	if m == null:
		return
	m.set_shader_parameter(name, value)
	while outline_too and m.next_pass is ShaderMaterial:   # (legs have two lines: fine_line)
		m = m.next_pass
		m.set_shader_parameter(name, value)


## Sets one of a mesh's shapes, only if it has changed: setting it at all makes the
## graphics chip work out every point of the mesh again, which phones are slow at.
static func shape(mi: MeshInstance3D, i: int, value: float) -> void:
	if absf(mi.get_blend_shape_value(i) - value) > 0.0001:
		mi.set_blend_shape_value(i, value)


## This mesh's own copy of its material (made the first time it's needed,
## and again if its material was swapped since).
static func own(mi: GeometryInstance3D) -> ShaderMaterial:
	var m: Material = mi.material_override
	if not (m is ShaderMaterial):
		return null
	if not mi.has_meta("own_mat") or mi.get_meta("own_mat") != m:
		m = m.duplicate()
		if m.next_pass:
			m.next_pass = m.next_pass.duplicate()
			if m.next_pass.next_pass:   # (legs have two lines: fine_line)
				m.next_pass.next_pass = m.next_pass.next_pass.duplicate()
		mi.material_override = m
		mi.set_meta("own_mat", m)
	return m


const DINO_LINE_PUSH := 0.08   # metres: no ink line where a dino's parts touch (legs into the body)


static func outline(width: float) -> ShaderMaterial:
	var key := "outline%.2f" % width
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/outline.gdshader")
		_ink(m, width)
		_cache[key] = m
	return _cache[key]


## The ink line's width and how it changes with distance (Tune.INK).
static func _ink(m: ShaderMaterial, width: float) -> void:
	var k: Dictionary = Tune.INK
	m.render_priority = -128   # (in browsers it's drawn right after everything solid, before water and glass: outline.gdshader)
	m.set_shader_parameter("width", width * k.THICKER)
	m.set_shader_parameter("ref_dist", k.REF_DIST)
	m.set_shader_parameter("zoom_k", k.ZOOM_K)
	m.set_shader_parameter("min_k", k.MIN)
	m.set_shader_parameter("max_k", k.MAX)


static var _files := {}
static var _kept := {}


## A model or scene that stays loaded once it's been used, so going back to the
## Stadium or into another race doesn't read it all over again.
static func file(path: String) -> Resource:
	if not _files.has(path):
		_files[path] = load(path)
	return _files[path]


## Holds on to every look in use under `root`. The graphics chip has to prepare
## each one before its first use, which takes phones a good while, and Godot
## forgets it as soon as nothing wears it any more: without this, every trip to
## the Stadium or a race prepared some fifty of them all over again.
static func keep(root: Node) -> void:
	for n: Node in [root] + root.find_children("*", "GeometryInstance3D", true, false):
		if not n is GeometryInstance3D:
			continue
		var worn: Array = [n.material_override, n.material_overlay]
		var shapes: Array = []
		if n is MeshInstance3D:
			shapes.append(n.mesh)
			for i in n.get_surface_override_material_count():
				worn.append(n.get_surface_override_material(i))
		elif n is MultiMeshInstance3D and n.multimesh:
			shapes.append(n.multimesh.mesh)
		elif n is GPUParticles3D:
			worn.append(n.process_material)
			shapes.append(n.draw_pass_1)
		for s: Mesh in shapes:
			if s:
				for i in s.get_surface_count():
					worn.append(s.surface_get_material(i))
		for m: Material in worn:
			while m:
				if m is ShaderMaterial:
					_kept[m.shader] = true
				elif not _kept.has(_kind_of(m)):
					_kept[_kind_of(m)] = m
				m = m.next_pass


static func forget() -> void:
	_files.clear()
	_kept.clear()


## What sets one of Godot's own looks apart from another, as far as preparing it goes.
static func _kind_of(m: Material) -> String:
	if m is ParticleProcessMaterial:
		return "bits %d %s" % [m.emission_shape, m.scale_curve != null]
	if m is BaseMaterial3D:
		var flags := range(BaseMaterial3D.FLAG_MAX).map(func(i): return int(m.get_flag(i)))
		var extras := range(BaseMaterial3D.FEATURE_MAX).map(func(i): return int(m.get_feature(i)))
		return str([m.shading_mode, m.transparency, m.cull_mode, m.billboard_mode, m.blend_mode, m.specular_mode, m.diffuse_mode, m.depth_draw_mode, flags, extras])
	return m.get_class()


## Gives a small part of a dino (horns, painted-on bits) an ink line that suits its
## size: the usual one is fatter than they are on phones held upright.
## Legs get a second, fine one: their bold line sits too far back to show in front
## of the body or another leg.
static func fine_line(mi: MeshInstance3D) -> void:
	if mi.get_parent() is Node3D and not mi.has_meta("dragon"):
		var part := own(mi)
		if part and part.next_pass is ShaderMaterial:
			part.next_pass.set_shader_parameter("sole", -mi.position.y)
	if mi.name.begins_with("Leg"):
		var leg := own(mi)
		if leg and leg.next_pass is ShaderMaterial:
			var fine: ShaderMaterial = leg.next_pass.duplicate()
			fine.next_pass = null
			fine.set_shader_parameter("most", Tune.INK.LEG)
			fine.set_shader_parameter("push_widths", Tune.INK.GEAR_BEHIND)
			leg.next_pass.next_pass = fine
		return
	var horn := mi.name.contains("Horn") or mi.name.begins_with("DgBud")
	if not horn and not mi.has_meta("dragon") and not mi.name.begins_with("Paint"):
		return
	var m := own(mi)
	if m == null or not m.next_pass is ShaderMaterial:
		return
	m.next_pass.set_shader_parameter("most", Tune.INK.HORN if horn else Tune.INK.GEAR)
	m.next_pass.set_shader_parameter("push_widths", 0.0 if horn else Tune.INK.GEAR_BEHIND)
	if horn:
		m.next_pass.set_shader_parameter("depth_push", Tune.INK.HORN_PUSH)


## For portraits: their pictures are so small that every line is made bold.
static func bold_line(mi: MeshInstance3D) -> void:
	var m := own(mi)
	if m and m.next_pass is ShaderMaterial:
		m.next_pass.next_pass = null
		m.next_pass.set_shader_parameter("most", 100.0)
		m.next_pass.set_shader_parameter("push_widths", 0.0)
		if mi.name.contains("Horn"):
			m.next_pass.set_shader_parameter("depth_push", DINO_LINE_PUSH)


## Paints a dino's skin, these parts of it, in its colors (the rules are by Tune.TUMMY).
static func paint(skin_parts: Array[MeshInstance3D], d: DinoData) -> void:
	var main := Color(d.color)
	var wings := pale(main)
	var tips := accent(main, d.accent_turn())
	var colors := {"main_color": main, "wing_color": wings, "tummy_color": tummy(main) if d.tummy == "" or _alike(main, Color(d.tummy)) else Color(d.tummy),
		"accent_color": tips, "band_color": rich(main, tips), "nail_color": nails(main), "finish": Tune.FINISH_IDS.get(d.finish, 0.0)}
	for mi in skin_parts:
		for k in colors:
			param(mi, k, colors[k])
		param(mi, "sheen_much", 0.45 if mi.name.begins_with("Leg") else 1.0)


## Is an egg's special tummy color hardly different from this main color (passed on by a parent, or after dye)?
static func _alike(a: Color, b: Color) -> bool:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < Tune.TUMMY_SHOWS.ALIKE


## The tummy's color: part of the way to the wings' (Tune.TUMMY), and always enough to show (Tune.TUMMY_SHOWS).
static func tummy(main: Color) -> Color:
	var p: Dictionary = Tune.PALE
	var t: Dictionary = Tune.TUMMY_SHOWS
	var up := lerpf(main.ok_hsl_l, p.TO, p.UP * Tune.TUMMY)
	var short := clampf(1.0 - (up - main.ok_hsl_l) / t.APART, 0.0, 1.0)   # (a pale dino's would hardly show)
	return Color.from_ok_hsl(main.ok_hsl_h, main.ok_hsl_s * lerpf(1.0, p.COLORFUL, Tune.TUMMY) * lerpf(1.0, t.COLORFUL, short), lerpf(up, maxf(up, minf(main.ok_hsl_l + t.APART, t.TO)), short))


## The color this many degrees round the color wheel from the main one (Tune.HARMONY, Tune.ACCENT).
static func accent(main: Color, turn: float) -> Color:
	var c := Color.from_hsv(fposmod(main.h + turn / 360.0, 1.0), maxf(main.s, 0.1), main.v)
	var light := clampf(main.ok_hsl_l, Tune.ACCENT.LIGHT[0], Tune.ACCENT.LIGHT[1])
	if turn < 60.0 or turn > 300.0:   # (a neighbor of the main color: lighter or darker too, so it shows)
		var up := main.ok_hsl_l < 0.72
		light = maxf(light, main.ok_hsl_l + Tune.ACCENT.APART) if up else minf(light, main.ok_hsl_l - Tune.ACCENT.APART)
	return Color.from_ok_hsl(c.ok_hsl_h, maxf(main.ok_hsl_s * Tune.ACCENT.SOFT, Tune.ACCENT.COLORFUL), light)


## The band where the accent color starts: the main color, more vivid and a little deeper, leaning a touch away from the
## accent color. White, gray and black dinos have no color to make richer: theirs is made from the accent color (Tune.BAND).
static func rich(main: Color, tips: Color) -> Color:
	var away := -signf(wrapf(tips.ok_hsl_h - main.ok_hsl_h, -0.5, 0.5)) * Tune.BAND.AWAY
	var own_one := _richer(main, away)
	return own_one.lerp(_richer(tips, 0.0), 1.0 - smoothstep(Tune.BAND.PLAIN[0], Tune.BAND.PLAIN[1], main.ok_hsl_s))


static func _richer(c: Color, away: float) -> Color:
	var b: Dictionary = Tune.BAND
	return Color.from_ok_hsl(fposmod(c.ok_hsl_h + away, 1.0), clampf(c.ok_hsl_s * b.MORE, b.COLORFUL[0], b.COLORFUL[1]), clampf(c.ok_hsl_l - b.DEEPER, b.LIGHT[0], b.LIGHT[1]))


## Horns and nails: whichever color from white through beige and brown to black is about as
## light as the main one (Tune.NAILS, NAIL_LIFT).
static func nails(main: Color) -> Color:
	var want := main.ok_hsl_l + lerpf(Tune.NAIL_LIFT[0], Tune.NAIL_LIFT[1], main.ok_hsl_l)
	var a := Color(Tune.NAILS[0])
	for i in range(1, Tune.NAILS.size()):
		var b := Color(Tune.NAILS[i])
		if want >= b.ok_hsl_l:
			return b.lerp(a, clampf(inverse_lerp(b.ok_hsl_l, a.ok_hsl_l, want), 0.0, 1.0))
		a = b
	return a


## The pale version of a dino's color, for its wings (Tune.PALE).
static func pale(c: Color) -> Color:
	return Color.from_ok_hsl(c.ok_hsl_h, c.ok_hsl_s * Tune.PALE.COLORFUL, lerpf(c.ok_hsl_l, Tune.PALE.TO, Tune.PALE.UP))


## The dino skin (recolored per dino with instance parameters).
static func skin() -> ShaderMaterial:
	if not _cache.has("skin"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toon_dino.gdshader")
		var o: ShaderMaterial = outline(3.2).duplicate()
		o.set_shader_parameter("depth_push", DINO_LINE_PUSH)
		o.set_shader_parameter("push_widths", Tune.INK.BEHIND)
		m.next_pass = o
		_cache["skin"] = m
	return _cache["skin"]


## The cliffs (they phase out where they'd block the view; the garden
## sets look_target every frame with set_cliff_target).
static func cliff(line := 0.0) -> ShaderMaterial:   # (no ink line: scenery)
	if not _cache.has("cliff"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/cliff.gdshader")
		if line > 0.0:
			var o := ShaderMaterial.new()
			o.shader = load("res://shaders/outline_fade.gdshader")
			_ink(o, line)
			m.next_pass = o
		_cache["cliff"] = m
	return _cache["cliff"]


static func set_cliff_target(p: Vector3) -> void:
	var m := cliff()
	m.set_shader_parameter("look_target", p)
	if m.next_pass:
		m.next_pass.set_shader_parameter("look_target", p)


## The glow on whatever the pointer is over.
static func hover_glow() -> ShaderMaterial:
	if not _cache.has("hover"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/hover_glow.gdshader")
		_cache["hover"] = m
	return _cache["hover"]


static func eye() -> StandardMaterial3D:
	if not _cache.has("eye"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.04, 0.06)
		m.roughness = 0.3
		m.metallic_specular = 0.8
		_cache["eye"] = m
	return _cache["eye"]


static func scenery(line := 3.0) -> ShaderMaterial:
	var key := "scenery%.2f" % line
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toon.gdshader")
		if line > 0.0:
			m.next_pass = outline(line)
		_cache[key] = m
	return _cache[key]


static func flat(color: Color, line := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/toon.gdshader")
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("use_vertex_color", false)
	if line > 0.0:
		m.next_pass = outline(line)
	return m


## Many of one garden plant (its .glb's name), standing at `where`, drawn as one batch
## without ink or shadows; `leaf` recolors its leaves ("#8a5c6a": a cherry tree in bloom).
static func grove(kind: String, where: Array, leaf := "") -> MultiMeshInstance3D:
	var model: Node3D = load("res://models/%s.glb" % kind).instantiate()
	var whole := SurfaceTool.new()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		whole.append_from(mi.mesh, 0, mi.transform)
	model.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true   # (all white: see Crowd.fill)
	mm.mesh = whole.commit()
	mm.instance_count = where.size()
	for i in where.size():
		mm.set_instance_transform(i, where[i])
		mm.set_instance_color(i, Color.WHITE)
	var m: ShaderMaterial = scenery(0.0)
	if leaf != "":
		m = m.duplicate()
		var c := Color(leaf)
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":   # (off the web, light adds up differently: brighter here, to look the same)
			c = Color(c.r * 1.8, c.g * 1.8, c.b * 1.8)
		m.set_shader_parameter("leaf_tint", c)
		m.set_shader_parameter("leaf_amount", 0.88)
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = m
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## Fuses the plain shapes right under `parent` (made with flat()) into one
## mesh per color and line. They look just the same, but the phone draws one
## thing instead of a hundred. For things that don't move on their own.
static func fuse(parent: Node3D) -> void:
	var piles := {}
	for mi in parent.get_children():
		if not mi is MeshInstance3D or not mi.mesh is PrimitiveMesh or not mi.material_override is ShaderMaterial or mi.get_child_count() > 0:
			continue
		var m: ShaderMaterial = mi.material_override
		var line: float = m.next_pass.get_shader_parameter("width") if m.next_pass else 0.0
		var k := "%s %.2f" % [m.get_shader_parameter("albedo"), line]
		if not piles.has(k):
			piles[k] = []
		piles[k].append(mi)
	for k in piles:
		if piles[k].size() < 2:
			continue
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var u := PackedVector2Array()
		var ix := PackedInt32Array()
		for mi in piles[k]:   # (get_mesh_arrays: worked out here, not read back from the graphics chip, which phones take ages over)
			var a: Array = mi.mesh.get_mesh_arrays()
			var from := v.size()
			v.append_array(mi.transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			n.append_array(Transform3D(mi.transform.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			u.append_array(a[Mesh.ARRAY_TEX_UV])
			for i in a[Mesh.ARRAY_INDEX]:
				ix.append(from + i)
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = v
		all[Mesh.ARRAY_NORMAL] = n
		all[Mesh.ARRAY_TEX_UV] = u
		all[Mesh.ARRAY_INDEX] = ix
		var one := MeshInstance3D.new()
		one.mesh = ArrayMesh.new()
		one.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		one.material_override = piles[k][0].material_override
		parent.add_child(one)
		for mi in piles[k]:
			mi.free()


## A soft round shadow lying on the ground under something, so it looks
## planted (the sun's own shadows fall behind things, out of sight from
## the usual low camera). radius in meters.
static func contact_shadow(radius: float, strength := Tune.SHADOW.STRENGTH) -> MeshInstance3D:
	if not _cache.has("shadow_tex"):
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 1))
		g.set_color(1, Color(0, 0, 0, 0))
		g.add_point(0.55, Color(0, 0, 0, 0.75))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_cache["shadow_tex"] = t
	var key := "shadow%.2f" % strength
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _cache["shadow_tex"]
		m.albedo_color = Color(Tune.SHADOW.COLOR, strength)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = -1
		_cache[key] = m
	var q := PlaneMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "GroundShadow"
	mi.set_meta("no_glow", true)
	mi.mesh = q
	mi.material_override = _cache[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.025
	return mi


## White spray and a soft cloud of mist, for where a waterfall lands
## (Tune.SPRAY). `per_m`: puffs per metre of its width.
static func mist(width: float, per_m: float = Tune.SPRAY.PER_M) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = int(per_m * width)
	p.lifetime = Tune.SPRAY.LIFE
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(width * 0.5, 0.05, 0.4)
	pm.direction = Vector3(0, 1, 0.4)
	pm.spread = 35.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, -3.0, 0)
	pm.scale_min = Tune.SPRAY.SIZE.x
	pm.scale_max = Tune.SPRAY.SIZE.y
	var curve := CurveTexture.new()
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.4))
	cv.add_point(Vector2(0.3, 1.0))
	cv.add_point(Vector2(1, 0.0))
	curve.curve = cv
	pm.scale_curve = curve
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45) * Tune.SPRAY.PUFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 2
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.95))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	g.gradient = grad
	mat.albedo_texture = g
	quad.material = mat
	p.draw_pass_1 = quad
	return p


static func water() -> ShaderMaterial:
	if not _cache.has("water"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/water.gdshader")
		_cache["water"] = m
	return _cache["water"]


static func flow_water() -> ShaderMaterial:
	if not _cache.has("flow"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/flow_water.gdshader")
		_cache["flow"] = m
	return _cache["flow"]


static func waterfall() -> ShaderMaterial:
	if not _cache.has("waterfall"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/waterfall.gdshader")
		# Both the falls and the water they land in are see-through, and
		# see-through things are drawn farthest first, measured from each
		# one's middle: looking down from some angles the whole water sheet
		# (pool, river and creek as one) counted as nearer, was drawn after,
		# and covered the falls. The falls always come after the water.
		m.render_priority = 1
		_cache["waterfall"] = m
	return _cache["waterfall"]


## Scenery shading with a picture (the bridge's baked wood grain).
static func textured(path: String, line := 3.0) -> ShaderMaterial:
	var key := "tex:" + path
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toon.gdshader")
		m.set_shader_parameter("use_vertex_color", false)
		m.set_shader_parameter("use_texture", true)
		m.set_shader_parameter("albedo_tex", load(path))
		if line > 0.0:
			m.next_pass = outline(line)
		_cache[key] = m
	return _cache[key]


## Neon Night's glowing things (shaders/neon.gdshader): lit by their own
## colors, swelling a little on every beat of the music (Music.beat).
static func neon(line := 3.0) -> ShaderMaterial:
	var key := "neon%.2f" % line
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/neon.gdshader")
		m.set_shader_parameter("glow", Tune.NEON.GLOW)
		m.set_shader_parameter("pulse", Tune.NEON.PULSE)
		if line > 0.0:
			m.next_pass = outline(line)
		_cache[key] = m
	return _cache[key]


## Neon Night's lawn: shaded like scenery with a faint glowing grid.
static func neon_ground() -> ShaderMaterial:
	if not _cache.has("neon_ground"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/neon.gdshader")
		m.set_shader_parameter("grid", 1.0)
		m.set_shader_parameter("grid_step", Tune.NEON.GRID_STEP)
		m.set_shader_parameter("grid_color", Tune.NEON.GRID_COLOR)
		_cache["neon_ground"] = m
	return _cache["neon_ground"]


static func glass() -> ShaderMaterial:
	if not _cache.has("glass"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/glass.gdshader")
		_cache["glass"] = m
	return _cache["glass"]


static func portal() -> ShaderMaterial:
	if not _cache.has("portal"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/portal.gdshader")
		_cache["portal"] = m
	return _cache["portal"]


static func glowing(line := 3.0) -> ShaderMaterial:
	var key := "glow%.2f" % line
	if not _cache.has(key):
		var m := scenery(line).duplicate()
		m.set_shader_parameter("emit", 0.55)   # (the lantern's paper, lit from inside)
		_cache[key] = m
	return _cache[key]


## Gives every mesh under `root` the scenery look. By name: "Waterfall_N"
## falls, "Water_Flow" (pool, river, creek) / "…_Stream" flow, other "Water…"
## is still water (the pond, the pool), "Glow_…" shines, "Plain_…" has no ink line.
static func dress(root: Node, line := 3.0, smooth_line := false) -> void:
	for mi in meshes(root):
		if mi.name == "InkLine":
			continue
		var n := String(mi.name)
		if n.begins_with("Waterfall") and not n.ends_with("Stream"):
			mi.material_override = waterfall()
		elif n.ends_with("Stream"):
			mi.material_override = flow_water()
			Look.param(mi, "uv_len", 4.0)   # (make_models.py's ribbons)
		elif n.begins_with("Water_Flow"):   # the pool, river and creek as one sheet
			mi.material_override = flow_water()
			Look.param(mi, "uv_len", 1.0)
			Look.param(mi, "shore_from_uv2", 1.0)
		elif n.begins_with("Water"):
			mi.material_override = water()
			if n == "Water" and not GardenMap.L.is_empty():   # the pond (make_models.py's garden_pond): foam inside its rim
				Look.param(mi, "oval", Vector2(float(GardenMap.L.pond[2]), float(GardenMap.L.pond[3])))
		elif n.begins_with("Glow"):
			mi.material_override = glowing(0.0 if n.begins_with("Glow_Orbit") else line)   # (little stars: an ink line would swallow them)
		elif n.begins_with("Neon"):   # Neon Night: glows in its own colors, pulsing on the beat
			mi.material_override = neon(0.0 if n.begins_with("NeonPlain") else line)
			if n.begins_with("NeonPlain_Step"):   # floor tiles light up one after another, away from the boombox
				Look.param(mi, "phase_k", Vector2(0.12, -0.17))
				Look.param(mi, "pulse", 1.4)
				Look.param(mi, "glow", 0.9)
			elif n.begins_with("NeonPlain"):   # lawn flowers, lotus, bulbs: softer, so they keep their colors
				Look.param(mi, "glow", 0.7)
		elif n.begins_with("Glass"):
			mi.material_override = glass()
		elif n == "PortalDisc":
			mi.material_override = portal()
		elif n.begins_with("Plain"):   # tiny lawn flowers and grass tufts: no ink line
			mi.material_override = scenery(0.0)
		elif line > 0.0 and (smooth_line or n.contains("Pine")):
			# Sharp-edged shapes (the pines' flared tiers): the ink line is
			# drawn from a smoothed copy, so it wraps each brim unbroken.
			mi.material_override = scenery(0.0)
			_smooth_outline(mi, line)
		else:
			mi.material_override = scenery(line)


## A fruit tree or berry bush: one ink line round the whole crown, leaves and
## all. It's pushed back a little, so it only shows round the outside and not in
## every crease between the puffs (from far off those filled the crown with specks).
static func dress_plant(root: Node, line := 3.0) -> void:
	dress(root, line, true)
	for mi in meshes(root):
		if mi.name == "InkLine" and mi.get_parent().name != "Trunk":
			mi.material_override = outline_behind(line, Tune.INK.CROWN_PUSH)


## An ink line that sits `push` metres behind the thing it goes round: it shows round
## the outside, not round every small piece (a snowman's eyes, buttons and cheeks).
static func outline_behind(line: float, push: float) -> ShaderMaterial:
	var key := "behind%.2f_%.2f" % [line, push]
	if not _cache.has(key):
		var m: ShaderMaterial = outline(line).duplicate()
		m.set_shader_parameter("depth_push", push)
		_cache[key] = m
	return _cache[key]


static var _smoothed := {}


## The box round everything drawn under `root` (in the world).
static func box_of(root: Node3D) -> AABB:
	var box := AABB(root.global_position, Vector3.ZERO)
	for mi in meshes(root):
		if mi.mesh and mi.visible:
			box = box.merge(mi.global_transform * mi.get_aabb())
	return box


## Dresses a tree, bush or decoration for the garden it's in (Tune.GARDENS
## "plants"): leaf color (Neon Night's dark teal) and snow (the Frostlands).
static func garden_dress(root: Node) -> void:
	var g: Dictionary = Tune.GARDENS.get(Game.garden_id, {}).get("plants", {})
	if g.is_empty():
		return
	for mi in meshes(root):
		var m := mi.material_override as ShaderMaterial
		if mi.name == "InkLine" or m == null or m.shader != load("res://shaders/toon.gdshader"):
			continue
		if g.has("leaf"):
			param(mi, "leaf_tint", Color(g.leaf))
			param(mi, "leaf_amount", float(g.get("leaf_amount", 1.0)))
		if g.has("snow"):
			param(mi, "snow", float(g.snow))


## Powdery snow on everything facing up (0 none … 1).
static func snow(root: Node, amount: float) -> void:
	for mi in meshes(root):
		var m := mi.material_override as ShaderMaterial
		if mi.name != "InkLine" and m and m.shader == load("res://shaders/toon.gdshader"):
			param(mi, "snow", amount)


## Adds an ink line to a mesh drawn from a copy of it whose normals are
## averaged where its corners meet: an inverted hull pushed out along
## split (flat) normals breaks apart at every hard edge.
static func _smooth_outline(mi: MeshInstance3D, line: float) -> void:
	if mi.mesh == null or mi.has_node("InkLine"):
		return
	var key := mi.mesh.get_instance_id()
	if not _smoothed.has(key):
		var out := ArrayMesh.new()
		for si in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var sums := {}
			for i in verts.size():
				var k := Vector3i((verts[i] * 1000.0).round())
				sums[k] = sums.get(k, Vector3.ZERO) + norms[i]
			var smooth := PackedVector3Array()
			smooth.resize(verts.size())
			for i in verts.size():
				var v: Vector3 = sums[Vector3i((verts[i] * 1000.0).round())]
				smooth[i] = v.normalized() if v.length() > 1e-5 else norms[i]
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = verts
			b[Mesh.ARRAY_NORMAL] = smooth
			b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		_smoothed[key] = out
	var ink := MeshInstance3D.new()
	ink.name = "InkLine"
	ink.mesh = _smoothed[key]
	ink.material_override = outline(line)
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(ink)


static func meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		out.append(root)
	for c in root.get_children():
		out.append_array(meshes(c))
	return out
