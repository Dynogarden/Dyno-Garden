class_name Dye
## Dye fruit color math (as in the 2D prototype): colors are turned in
## OKLab (a color space where equal steps look equal), so the hue walks
## round the color wheel toward the dye, the short way.


static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func _gam(c: float) -> float:
	return 12.92 * c if c <= 0.0031308 else 1.055 * pow(c, 1.0 / 2.4) - 0.055


## Color → (lightness, colorfulness, hue angle).
static func to_lch(c: Color) -> Vector3:
	var r := _lin(c.r)
	var g := _lin(c.g)
	var b := _lin(c.b)
	var l := pow(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b, 1.0 / 3.0)
	var m := pow(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b, 1.0 / 3.0)
	var s := pow(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b, 1.0 / 3.0)
	var L := 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
	var A := 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
	var B := 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
	return Vector3(L, sqrt(A * A + B * B), atan2(B, A))


static func from_lch(v: Vector3) -> Color:
	var A := v.y * cos(v.z)
	var B := v.y * sin(v.z)
	var l := v.x + 0.3963377774 * A + 0.2158037573 * B
	var m := v.x - 0.1055613458 * A - 0.0638541728 * B
	var s := v.x - 0.0894841775 * A - 1.2914855480 * B
	l = l * l * l
	m = m * m * m
	s = s * s * s
	var r := 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
	var g := -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
	var b := -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
	return Color(clampf(_gam(r), 0, 1), clampf(_gam(g), 0, 1), clampf(_gam(b), 0, 1))


## One dye fruit's nudge: the main color a step toward the dye.
static func step(hex: String, dye: String) -> String:
	var D := Tune.DYE
	var c := to_lch(Color(hex))
	match dye:
		"white":
			c.x = minf(0.97, c.x + D.LIGHT_STEP)
		"black":
			c.x = maxf(0.25, c.x - D.LIGHT_STEP)
		_:
			var target := to_lch(Tune.FRUITS["dye_" + dye].color)
			var turn := wrapf(target.z - c.z, -PI, PI)
			c.z += clampf(turn, -PI / D.STEPS, PI / D.STEPS)
			c.y = move_toward(c.y, target.y, D.CHROMA_STEP)
	return "#" + from_lch(c).to_html(false)
