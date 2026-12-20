class_name Decor
extends Node3D
## A decoration placed in the garden (a pine, flowers, a rock, a lantern, a
## fence, a cozy nest...). Bought in the garden shop; hold it to pick it up
## and move it. Fruit trees and bushes are Plants instead (they grow fruit).

var entry: Dictionary     # its saved decor entry: {"id", "x", "z", "rot"}
var info: Dictionary      # its line in Tune.DECOR
var user: Node3D          # the dino napping in it (nests)
var _model: Node3D
var _lifted := false
var _wiggle := 0.0
var _light: OmniLight3D   # lanterns only
var _halo: MeshInstance3D
var _flick := randf() * 10.0


func setup(e: Dictionary) -> void:
	entry = e
	info = Tune.DECOR[e.id]
	name = "Decor_" + String(e.id)
	position = Vector3(float(e.x), 0, float(e.z))
	rotation.y = float(e.get("rot", 0.0))
	_model = load("res://models/%s.glb" % e.id).instantiate()
	_model.scale = Vector3.ONE * float(info.get("scale", 1.0))   # (Tune.DECOR "scale")
	add_child(_model)
	Look.dress(_model, float(info.get("line", 2.5)))
	if not e.id in ["flowers", "nest"]:
		add_child(Look.contact_shadow(float(info.radius) * Tune.SHADOW.DECOR))
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(0.45, float(info.radius) * 0.8)
	cyl.height = (1.2 if e.id in ["flowers", "nest", "rock", "fence"] or info.get("low", false) else 2.8) * maxf(1.0, float(info.get("scale", 1.0)) * 0.5)
	shape.shape = cyl
	shape.position.y = cyl.height * 0.5
	body.add_child(shape)
	add_child(body)
	if e.id == "lantern":
		_add_glow()


## The lantern's warm light and soft halo.
func _add_glow() -> void:
	var L: Dictionary = Tune.LANTERN
	_light = OmniLight3D.new()
	_light.light_color = L.COLOR
	_light.light_energy = Look.light(L.ENERGY)
	_light.omni_range = L.RANGE
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = false
	_light.position = L.AT
	# The light sits inside the paper: it mustn't light the paper itself
	# (that bleached it to the halo's color, so it looked hollow).
	for mi in Look.meshes(_model):
		if String(mi.name).begins_with("Glow"):
			mi.layers = 1 << 9
	_light.light_cull_mask = ~(1 << 9)
	_model.add_child(_light)
	_halo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * L.HALO * 2.0
	_halo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true   # (grows with the lantern, and flickers)
	m.no_depth_test = false
	m.albedo_texture = _halo_texture()
	m.albedo_color = L.COLOR
	_halo.material_override = m
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.position = L.AT
	_halo.set_meta("no_glow", true)
	_model.add_child(_halo)


static var _halo_tex: Texture2D
static func _halo_texture() -> Texture2D:
	if _halo_tex == null:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.8))
		grad.set_color(1, Color(1, 1, 1, 0.0))
		grad.add_point(0.35, Color(1, 1, 1, 0.35))
		g.gradient = grad
		_halo_tex = g
	return _halo_tex


func radius() -> float:
	return float(info.radius)


func set_lifted(on: bool) -> void:
	_lifted = on
	if not on:
		_model.position.y = 0.0


func move_to(p: Vector3) -> void:
	position = Vector3(p.x, 0, p.z)
	entry.x = snappedf(p.x, 0.01)
	entry.z = snappedf(p.z, 0.01)


## A tap: a little wiggle.
func wiggle() -> void:
	_wiggle = 1.0


func _process(delta: float) -> void:
	if _light:   # a gentle candle flicker
		_flick += delta
		var f: float = 1.0 + Tune.LANTERN.FLICKER * (sin(_flick * 7.0) * 0.5 + sin(_flick * 13.3 + 1.0) * 0.3 + sin(_flick * 2.1) * 0.2)
		var night: float = 1.0 + Tune.DAY.LANTERN_BOOST * Daylight.lantern   # brighter after dark
		_light.light_energy = Look.light(Tune.LANTERN.ENERGY * f * night)
		_halo.scale = Vector3.ONE * (0.95 + 0.05 * f) * (1.0 + 0.25 * Daylight.lantern)
	if _lifted:
		_model.position.y = 0.4 + sin(Time.get_ticks_msec() / 120.0) * 0.06
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 2.0)
		_model.rotation.z = sin(_wiggle * 30.0) * 0.06 * _wiggle
