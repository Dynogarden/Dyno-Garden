class_name Glow
extends Node
## Glowing things light up what's round them: every Neon Night strip, band,
## bulb string, mushroom, crystal and star (and any glowing decoration,
## wherever it's placed) is a soft pool of its own color on the lawn, the
## dinos, the water and the props nearby (Tune.NEON.LIGHT).
## Where each thing glows from comes from make_models.py (models/glows.json:
## "<model>.glb", or "scenery_<garden>.glb/<piece>" for the garden's own
## pieces; points from its middle). The nearest ones go to the shaders each
## moment in a little data texture (shaders/glow_light.gdshaderinc), pulsing
## on the music's beat like the neon itself. Added by the garden.

static var _table := {}
static var _loaded := false

var _img: Image
var _tex: ImageTexture
var _fixed: Array = []   # the land's own glows (the string lights): [position, color]
var _t := 0.0
var _web := false
var _most := 32
var _off := "--noglow" in OS.get_cmdline_user_args()   # (test: without it, to compare)


static func table() -> Dictionary:
	if not _loaded:
		_loaded = true
		var f := FileAccess.open("res://models/glows.json", FileAccess.READ)
		if f:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				_table = j
	return _table


## A decoration's glow points, from its model's middle: [position, color].
static func points_of(dc: Decor) -> Array:
	var id := String(dc.entry.id)
	var key: String
	if dc.info.get("scenery", false):
		var piece := String(dc.entry.get("piece", ""))
		key = "scenery_%s.glb/%s" % [piece.get_slice("/", 0), piece.get_slice("/", 1)]
	elif dc._themed:
		key = "%s_%s.glb" % [id, Game.garden_id]
	else:
		key = id + ".glb"
	return _points(table().get(key, []))


static func _points(rows: Array) -> Array:
	var out := []
	for r in rows:
		out.append([Vector3(r[0], r[1], r[2]), Color(r[3], r[4], r[5])])
	return out


func _ready() -> void:
	var L: Dictionary = Tune.NEON.LIGHT
	_web = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_most = int(L.MOST_PHONE if Screen.touch else L.MOST)
	var gid := Game.garden_id
	_fixed = _points(table().get("terrain.glb" if gid == "orchard" else "terrain_%s.glb" % gid, []))
	_img = Image.create(_most, 2, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("fdw_glow", _tex)
	RenderingServer.global_shader_parameter_set("fdw_glow_spill", float(L.SPILL))
	RenderingServer.global_shader_parameter_set("fdw_glow_count", 0)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("fdw_glow_count", 0)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or _off:
		return
	var L: Dictionary = Tune.NEON.LIGHT
	_t = float(L.EVERY)
	var garden = get_parent()
	var lamps := _fixed.duplicate()
	for dc in garden.decor:
		if not is_instance_valid(dc) or dc._model == null:
			continue
		if not dc.has_meta("glow"):
			dc.set_meta("glow", points_of(dc))
		var pts: Array = dc.get_meta("glow")
		if pts.is_empty():
			continue
		var xf: Transform3D = dc._model.global_transform   # (follows it while it's moved, turned or lifted)
		for q in pts:
			lamps.append([xf * q[0], q[1]])
	if lamps.size() > _most:   # the nearest to where the camera looks
		var look: Vector3 = garden.focus.global_position if garden.focus else garden._target
		lamps.sort_custom(func(a, b): return a[0].distance_squared_to(look) < b[0].distance_squared_to(look))
	var n := mini(lamps.size(), _most)
	var strength := float(L.STRENGTH) * (float(L.WEB) if _web else 1.0)
	for i in n:
		var p: Vector3 = lamps[i][0]
		var c: Color = lamps[i][1]
		if not _web:   # (the desktop lights in linear colors; the browser in screen colors)
			c = c.srgb_to_linear()
		var beat := exp(-fposmod(Music.beat - (p.x * 0.09 + p.z * 0.05), 1.0) * 3.5)   # (like shaders/neon.gdshader's pulse)
		var k := strength * (1.0 + float(L.PULSE) * beat)
		_img.set_pixel(i, 0, Color(p.x, p.y, p.z, float(L.REACH)))
		_img.set_pixel(i, 1, Color(c.r * k, c.g * k, c.b * k, 1.0))
	if n > 0:
		_tex.update(_img)
	RenderingServer.global_shader_parameter_set("fdw_glow_count", n)
