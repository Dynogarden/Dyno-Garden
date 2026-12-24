class_name Glow
extends Node
## Glowing things light up what's round them: every Neon Night strip, band,
## bulb string, mushroom, crystal and star (and any glowing decoration,
## wherever it's placed) is a soft pool of its own color on the lawn, the
## dinos, the water and the props nearby (Tune.NEON.LIGHT).
## Where each thing glows from comes from make_models.py (models/glows.json:
## "<model>.glb", or "scenery_<garden>.glb/<piece>" for the garden's own
## pieces; points from its middle). They go to the shaders in two little data
## textures (shaders/glow_light.gdshaderinc): the lamps, and a map of the
## garden's cells with the lamps that reach each, so a pixel only looks at the
## few beside it. Made again only when something glowing is placed or moved;
## the shader pulses them on the beat. Added by the garden.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const CELL := 2.0            # meters (glow_light.gdshaderinc GLOW_CELL, GLOW_SIDE)
const SIDE := 28
const PER_CELL := 8
const MOST := 250

static var _table := {}
static var _loaded := false

var _img: Image
var _tex: ImageTexture
var _fixed: Array = []   # the land's own glows (the string lights): [position, color]
var _t := 0.0
var _web := false
var _cells: ImageTexture
var _was := 0            # what was glowing where, last time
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
	var gid := Game.garden_id
	_fixed = _points(table().get("terrain.glb" if gid == "orchard" else "terrain_%s.glb" % gid, []))
	_img = Image.create(MOST, 2, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("fdw_glow", _tex)
	_cells = ImageTexture.create_from_image(Image.create(SIDE * 2, SIDE, false, Image.FORMAT_RGBA8))
	RenderingServer.global_shader_parameter_set("fdw_glow_cells", _cells)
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
	var glowing := []
	var now := 17
	for dc in garden.decor:
		if not is_instance_valid(dc) or dc._model == null:
			continue
		if not dc.has_meta("glow"):
			dc.set_meta("glow", points_of(dc))
		if not dc.get_meta("glow").is_empty():
			glowing.append(dc)
			now = hash([now, dc.get_instance_id(), dc.global_position.snappedf(0.05), snappedf(dc.global_rotation.y, 0.05)])   # (moved or turned; bouncing to the beat doesn't count)
	if now == _was:
		return
	_was = now
	var lamps := _fixed.duplicate()
	for dc in glowing:
		var xf: Transform3D = dc._model.global_transform
		for q in dc.get_meta("glow"):
			lamps.append([xf * q[0], q[1]])
	_map(lamps.slice(0, MOST), L)


func _map(lamps: Array, L: Dictionary) -> void:
	var strength := float(L.STRENGTH) * (float(L.WEB) if _web else 1.0)
	var reach := float(L.REACH)
	var lists := {}   # cell -> [[how far its middle is, lamp], …]
	for i in lamps.size():
		var p: Vector3 = lamps[i][0]
		var c: Color = lamps[i][1]
		if not _web:   # (the desktop lights in linear colors; the browser in screen colors)
			c = c.srgb_to_linear()
		_img.set_pixel(i, 0, Color(p.x, p.y, p.z, reach))
		_img.set_pixel(i, 1, Color(c.r * strength, c.g * strength, c.b * strength, float(L.PULSE)))
		for cx in range(floori((p.x - reach) / CELL), floori((p.x + reach) / CELL) + 1):
			for cz in range(floori((p.z - reach) / CELL), floori((p.z + reach) / CELL) + 1):
				var near := Vector2(clampf(p.x, cx * CELL, (cx + 1) * CELL) - p.x, clampf(p.z, cz * CELL, (cz + 1) * CELL) - p.z)
				if near.length() < reach:
					var at := Vector2i(cx, cz) + Vector2i(SIDE, SIDE) / 2
					if at.x >= 0 and at.y >= 0 and at.x < SIDE and at.y < SIDE:
						lists.get_or_add(at, []).append([Vector2((cx + 0.5) * CELL - p.x, (cz + 0.5) * CELL - p.z).length(), i])
	var map := Image.create(SIDE * 2, SIDE, false, Image.FORMAT_RGBA8)
	for at: Vector2i in lists:
		var list: Array = lists[at]
		list.sort_custom(func(a, b): return a[0] < b[0])
		var ids := []
		for k in PER_CELL:
			ids.append((int(list[k][1]) + 1) / 255.0 if k < list.size() else 0.0)
		map.set_pixel(at.x * 2, at.y, Color(ids[0], ids[1], ids[2], ids[3]))
		map.set_pixel(at.x * 2 + 1, at.y, Color(ids[4], ids[5], ids[6], ids[7]))
	_tex.update(_img)
	_cells.update(map)
	RenderingServer.global_shader_parameter_set("fdw_glow_count", lamps.size())
	if OS.get_cmdline_user_args().has("--glowlog"):
		print("glow: %d lamps, %d cells lit, most in a cell %d" % [lamps.size(), lists.size(), lists.values().map(func(x): return x.size()).max() if not lists.is_empty() else 0])
