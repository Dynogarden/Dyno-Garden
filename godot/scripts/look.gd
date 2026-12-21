class_name Look
extends RefCounted
## Materials for the cartoon look: flat toon shading plus a dark ink outline
## around everything. Shared by every dino and piece of scenery.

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
	if outline_too and m.next_pass is ShaderMaterial:
		m.next_pass.set_shader_parameter(name, value)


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
	m.set_shader_parameter("width", width * k.THICKER)
	m.set_shader_parameter("ref_dist", k.REF_DIST)
	m.set_shader_parameter("zoom_k", k.ZOOM_K)
	m.set_shader_parameter("min_k", k.MIN)
	m.set_shader_parameter("max_k", k.MAX)


## The dino skin (recolored per dino with instance parameters).
static func skin() -> ShaderMaterial:
	if not _cache.has("skin"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toon_dino.gdshader")
		var o: ShaderMaterial = outline(3.2).duplicate()
		o.set_shader_parameter("depth_push", DINO_LINE_PUSH)
		m.next_pass = o
		_cache["skin"] = m
	return _cache["skin"]


## The cliffs (they phase out where they'd block the view; the garden
## sets look_target every frame with set_cliff_target).
static func cliff(line := 2.5) -> ShaderMaterial:
	if not _cache.has("cliff"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/cliff.gdshader")
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/outline_fade.gdshader")
		_ink(o, line)
		m.next_pass = o
		_cache["cliff"] = m
	return _cache["cliff"]


static func set_cliff_target(p: Vector3) -> void:
	var m := cliff()
	m.set_shader_parameter("look_target", p)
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
static func dress(root: Node, line := 3.0) -> void:
	for mi in meshes(root):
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
			mi.material_override = glowing(line)
		elif n.begins_with("Plain"):   # tiny lawn flowers and grass tufts: no ink line
			mi.material_override = scenery(0.0)
		else:
			mi.material_override = scenery(line)


static func meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		out.append(root)
	for c in root.get_children():
		out.append_array(meshes(c))
	return out
