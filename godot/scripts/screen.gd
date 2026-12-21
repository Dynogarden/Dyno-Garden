extends Node
## Fits the game to any screen: phones (either way up), tablets, computers
## and TVs. (The `Screen` autoload.)
##
## - One interface size for the whole game, picked from the window's size and
##   the screen's pixel density and updated the moment the window changes.
##   Big windows show the 1280 × 720 layout scaled up to fit, as before; on
##   small screens it stops shrinking at a readable size (Tune.SCREEN
##   MIN_SCALE) and the screens rearrange themselves into the room there is
##   instead: everything that lays itself out listens to `changed` and reads
##   `size()`. There's no separate phone layout: the same code moves things
##   around as the space changes.
## - Whether the player is using touch right now (`touch`), so mouse-only
##   things (hover hints, panning at the window's edge) stay out of the way.
## - Fingers: Godot's buttons only hear the first finger down, so buttons you
##   might press with a second finger (boost while jumping, turn a held
##   decoration) are registered with `multi_touch` and pressed here.
## - Camera views for narrow screens (`fov`).

signal changed                  # the interface size or the window's shape changed

var touch := false              # the last thing used was a finger (not a mouse)
var fingers := {}               # finger index -> where it is (interface units)
var _primary := -1              # the finger Godot turns into the mouse (the first one down)
var _scale := 0.0               # window pixels per interface unit
var _fitting := false
var _fit_for := Vector3.ZERO    # the window size and density the last fit was for
var _test_dpr := 0.0            # testing: --dpr=2 pretends the screen is that dense
var _multi: Array[BaseButton] = []
var _held := {}                 # extra finger index -> the button it's holding


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dpr="):
			_test_dpr = float(a.trim_prefix("--dpr="))
	touch = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	get_tree().root.size_changed.connect(_fit)
	_fit()


## The screen's size in interface units (what all the layouts work in).
func size() -> Vector2:
	return get_tree().root.get_visible_rect().size


## How dense the screen is: window pixels per browser pixel (2 or 3 on most
## phones, 1 or more on computers).
func density() -> float:
	if _test_dpr > 0.0:
		return _test_dpr
	if OS.get_name() == "Windows":   # (Windows reports its scaling as DPI)
		return maxf(1.0, DisplayServer.screen_get_dpi() / 96.0)
	return maxf(0.5, DisplayServer.screen_get_scale())


func _fit() -> void:
	if _fitting:
		return
	var root := get_tree().root
	var win := Vector2(root.size)
	if win.x < 8.0 or win.y < 8.0:
		return
	_fitting = true
	var s: Dictionary = Tune.SCREEN
	var dpr := density()
	var base: Vector2 = s.BASE
	var k := clampf(minf(win.x / base.x, win.y / base.y), s.MIN_SCALE * dpr, s.MAX_SCALE * dpr)
	var want := Vector2i((win / k).ceil())
	if root.content_scale_size != want or absf(k - _scale) > 0.0001:
		_scale = k
		root.content_scale_size = want
	_fit_for = Vector3(win.x, win.y, dpr)
	_fitting = false
	changed.emit()


## The density can change without the window changing size (the browser's
## zoom, Ctrl + / Ctrl -, or a window dragged to another screen), and Godot
## only says when the size changes, so check every frame (it's cheap).
func _process(_delta: float) -> void:
	var win := Vector2(get_tree().root.size)
	if Vector3(win.x, win.y, density()) != _fit_for:
		_fit()


## A keyboard hint like " (Space)" to add to a button's words, or nothing
## while the player is using touch.
func key_hint(hint: String) -> String:
	return "" if touch else " (%s)" % hint


## Shrinks a button's words until they fit its width (down to `least` of
## `base`), so a narrow screen shows the whole words instead of cutting them off.
func fit_text(b: Button, base: int, least := 0.6) -> void:
	var font := b.get_theme_font("font")
	var room := b.size.x - 28.0
	var px := base
	while px > roundi(base * least) and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	if b.get_theme_font_size("font_size") != px:
		b.add_theme_font_size_override("font_size", px)


## A camera's (height-wise) field of view for this window's shape. At the
## shape the game was made for, or wider, it's `base`; on narrower screens
## (a phone held upright) the view widens partway, so you still see a good
## stretch of the garden or the course rather than a thin slice.
func fov(base: float) -> float:
	var s: Dictionary = Tune.SCREEN
	var sz := size()
	var aspect := sz.x / maxf(sz.y, 1.0)
	var ref: float = s.FOV_ASPECT
	if aspect >= ref:
		return base
	var half_w := tan(deg_to_rad(base) * 0.5) * ref * pow(aspect / ref, 1.0 - s.FOV_KEEP_WIDTH)
	return rad_to_deg(2.0 * atan(half_w / aspect))


# ---- Fingers ----

## Lets any finger press this button (by default only the first finger
## down can press buttons). It gets button_down / button_up as usual;
## `held(b)` says whether a finger is on it right now.
func multi_touch(b: BaseButton) -> void:
	if b not in _multi:
		_multi.append(b)
		b.tree_exiting.connect(func(): _multi.erase(b))


func held(b: BaseButton) -> bool:
	return b in _held.values()


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		if e.pressed:
			fingers[e.index] = e.position
			if _primary == -1:
				_primary = e.index
			else:
				_extra_down(e)
		else:
			fingers.erase(e.index)
			if e.index == _primary:
				_primary = -1
			if _held.has(e.index):
				var b: BaseButton = _held[e.index]
				_held.erase(e.index)
				if is_instance_valid(b):
					b.button_up.emit()
				get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		touch = true
		fingers[e.index] = e.position
		if _held.has(e.index):
			get_viewport().set_input_as_handled()
	elif (e is InputEventMouseMotion or e is InputEventMouseButton) and e.device != InputEvent.DEVICE_ID_EMULATION:
		touch = false   # a real mouse


## A second (third…) finger landing on a button that takes extra fingers.
func _extra_down(e: InputEventScreenTouch) -> void:
	for b in _multi:
		if is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(e.position):
			_held[e.index] = b
			b.button_down.emit()
			get_viewport().set_input_as_handled()
			return
