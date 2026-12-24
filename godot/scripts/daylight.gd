class_name Daylight
extends Node
## Time of day in the garden, from the computer's clock (Tune.DAY): the sun
## (or moon) moves and changes color, the space sky's glow warms at dawn
## and dusk and deepens at night, the clouds take on the light, and the
## lanterns glow brighter after dark. Checked every few seconds; the sky is
## only updated when it has really changed (a changing sky makes Godot redo
## its lighting).

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

static var lantern := 0.0     # 0 day … 1 night: lanterns glow brighter (decor.gd)
static var test_hour := -1.0  # --hour=H for testing

var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var clouds: ShaderMaterial
var _next := 0.0
var _last_hour := -99.0


func setup(s: DirectionalLight3D, e: Environment, sk: ShaderMaterial, cl: ShaderMaterial) -> void:
	sun = s
	env = e
	sky = sk
	clouds = cl
	apply(hour_now())


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = Tune.DAY.CHECK_S
	apply(hour_now())


## The hour of the day (0-24, with minutes as a fraction).
static func hour_now() -> float:
	if test_hour >= 0.0:
		return test_hour
	var t := Time.get_time_dict_from_system()
	return float(t.hour) + float(t.minute) / 60.0 + float(t.second) / 3600.0


## The day's look at this hour: blended between the two nearest keys.
static func look_at_hour(h: float) -> Dictionary:
	var keys: Array = Tune.DAY.KEYS
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if h >= a[0] and h <= b[0]:
			var k: float = 0.0 if b[0] == a[0] else (h - a[0]) / (b[0] - a[0])
			k = k * k * (3.0 - 2.0 * k)   # (eases in and out)
			var A: Dictionary = Tune.DAY.LOOKS[a[1]]
			var B: Dictionary = Tune.DAY.LOOKS[b[1]]
			var out := {}
			for key in A:
				out[key] = A[key].lerp(B[key], k) if A[key] is Color else lerpf(A[key], B[key], k)
			return out
	return Tune.DAY.LOOKS["night"]


func apply(h: float) -> void:
	var fixed: String = Tune.GARDENS.get(Game.garden_id, {}).get("look", "")   # (Neon Night: always night)
	var L: Dictionary = Tune.DAY.LOOKS[fixed] if fixed != "" else look_at_hour(h)
	if fixed != "":
		h = 100.0 + fixed.length()   # (so the sky is set once)
	lantern = L.lantern
	if sun:
		sun.light_color = L.sun
		sun.light_energy = Look.light(L.sun_energy)
		sun.rotation_degrees = Vector3(L.height, L.yaw, 0)
	if env:
		env.ambient_light_color = L.ambient
		env.ambient_light_energy = Look.light(L.ambient_energy)
	if clouds:
		clouds.set_shader_parameter("albedo", L.cloud)
	if sky and absf(h - _last_hour) > Tune.DAY.SKY_STEP_H:   # the sky only now and then
		_last_hour = h
		sky.set_shader_parameter("top", L.sky_top)
		sky.set_shader_parameter("low", L.sky_low)
		sky.set_shader_parameter("star", Color(1.0, 0.97, 0.85).lerp(Color(1, 1, 1), L.lantern) * (0.55 + 0.45 * L.lantern))


## What part of the day it is, in words (for the Settings tray).
static func part_of_day(h: float) -> String:
	if h < 5.0 or h >= 20.5:
		return "🌙 Night"
	if h < 8.0:
		return "🌅 Morning"
	if h < 17.0:
		return "☀️ Day"
	return "🌇 Evening"
