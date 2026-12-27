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

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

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
var _down_at := {}              # finger index -> when it came down (msec)
var _page_fingers := false      # the web page tells us which fingers are really down (_watch_page)
var _gone_s := {}               # finger index -> seconds the page has said it isn't there


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dpr="):
			_test_dpr = float(a.trim_prefix("--dpr="))
	touch = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	get_tree().root.size_changed.connect(_fit)
	_fit()
	_recall()
	_watch_page()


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


# ---- Keeping it smooth ----

var _place := ""                # where we are ("neon", "race"…)
var _soft := {}                 # place -> how far down SOFTER it's gone there
var _proven := {}               # place -> the same, once it's been seen to help: what's remembered, and where new places start
var _want := {}                 # place -> the step to take there at the next calm moment
var _time := 0.0                # seconds and frames counted since the last look
var _rest_s := 3.0              # not looking yet (things are still loading)
var _took: Array[float] = []    # how long each of those frames took
var _before := {}               # place -> [frames a second, step] before the last step down, still to compare
var _settled := {}              # places that have found what works for them: left alone (remembered too)
var _calm_s := 0.0              # seconds since anything was touched
const REMEMBER := "fdwSoft3"     # the browser's note of _proven and _settled, so this device needn't find out again…
const REMEMBER_DAYS := 30       # …for this long
const CALM_S := 8.0             # not looking for this long after the loading screen lifts


## A new place: it starts at the sharpness that worked there before (or in
## the place it came from).
func place(id: String) -> void:
	if not _soft.has(id):
		_soft[id] = int(_proven.get(_place, 0))
	_place = id
	_step()
	_rest_s = 3.0
	_start_count()
	_sharpen()


func _start_count() -> void:
	_time = 0.0
	_took.clear()


func _sharpen() -> void:
	var s: Array = Tune.SCREEN.SOFTER
	var to: float = s[clampi(int(_soft.get(_place, 0)), 0, s.size() - 1)]
	get_tree().root.scaling_3d_scale = maxf(to, minf(1.0, Tune.SCREEN.SOFTEST / density()))


## The first time the 3D is drawn softer, a browser gets most looks ready all over again.
## On phones that might need it, that's done as the game opens, behind the loading screen:
## a few pictures drawn that way (`on`), then back to how it was.
func rehearse(on: bool) -> void:
	if density() < 1.5 or not Loading.up:
		return
	if not on:
		_sharpen()
	elif is_equal_approx(get_tree().root.scaling_3d_scale, 1.0):
		get_tree().root.scaling_3d_scale = Tune.SCREEN.SOFTER[1]


## Takes the step it's been waiting to take here.
func _step() -> void:
	if not _want.has(_place):
		return
	_soft[_place] = _want[_place]
	_want.erase(_place)


func _remember(at: int) -> void:
	_proven[_place] = at
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', JSON.stringify({at: Date.now(), soft: %s, settled: %s})) } catch (e) {}" % [REMEMBER, JSON.stringify(_proven), JSON.stringify(_settled)], true)


func _recall() -> void:
	if not OS.has_feature("web"):
		return
	var note = JSON.parse_string(str(JavaScriptBridge.eval("(() => { try { const n = JSON.parse(localStorage.getItem('%s')); return n && Date.now() - n.at < %d ? JSON.stringify(n) : '{}' } catch (e) { return '{}' } })()" % [REMEMBER, REMEMBER_DAYS * 86400000], true)))
	if note is Dictionary and note.get("soft") is Dictionary and note.get("settled") is Dictionary:
		for k in note.soft:
			_soft[k] = int(note.soft[k])
			_proven[k] = int(note.soft[k])
		_settled = note.settled


## On dense screens (phones), a place that runs slowly gets a slightly softer
## 3D picture, a step at a time, until it's smooth; the menus stay sharp. If
## that doesn't help (a phone saving its battery, say), it goes back.
## The switch itself freezes a browser for up to a second, so it never happens
## during a race or a bout: it waits for a calm moment, or the next place. And
## it doesn't go by a busy moment: not while things are still getting ready, and
## leaving out the slowest tenth of the pictures.
var hold := false   # leave it as it is for now (a ride out of Dino Storage: changing it makes a hitch)

func _keep_smooth(delta: float) -> void:
	_calm_s = 0.0 if Game.hold_saves or not fingers.is_empty() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else _calm_s + delta
	if Loading.up:
		_rest_s = CALM_S
		_start_count()
		return
	if density() < 1.5 or delta > 0.25 or hold:
		return
	if _want.has(_place):
		var here := get_tree().current_scene
		if not Game.hold_saves and _calm_s > 2.0 and not (here and here.get("minigame")):
			_step()
			_sharpen()
			_rest_s = 1.0
			_start_count()
		return
	if _settled.has(_place):
		return
	if _place in ["race", "colosseum"] and not Game.hold_saves:
		_start_count()   # (only the race or the bout itself counts, not the map or the results)
		return
	if _rest_s > 0.0:
		_rest_s -= delta
		return
	_time += delta
	_took.append(delta)
	if _time < 2.5:
		return
	_took.sort()
	var usual := _took.slice(0, maxi(1, int(_took.size() * 0.9)))
	var fps: float = usual.size() / maxf(0.001, usual.reduce(func(a, b): return a + b, 0.0))
	_start_count()
	var at := int(_soft.get(_place, 0))
	var last: int = Tune.SCREEN.SOFTER.size() - 1
	var before: Array = _before.get(_place, [])
	_before.erase(_place)
	if not before.is_empty() and fps < before[0] * 1.06:   # (no better: that wasn't it)
		if before[1] != at:
			_want[_place] = before[1]
		_settled[_place] = true
		_remember(before[1])
		return
	if fps < Tune.SCREEN.SMOOTH_FPS and at < last:
		_before[_place] = [fps, at]
		_want[_place] = mini(last, at + (2 if fps < Tune.SCREEN.SMOOTH_FPS * 0.6 else 1))   # (far off: two at once, so it's over with sooner)
		if not before.is_empty():
			_remember(at)   # (it helped)
	else:
		_settled[_place] = true
		_remember(at)


## The density can change without the window changing size (the browser's
## zoom, Ctrl + / Ctrl -, or a window dragged to another screen), and Godot
## only says when the size changes, so check every frame (it's cheap).
func _process(delta: float) -> void:
	_keep_smooth(delta)
	_check_fingers(delta)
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


## Enter presses the main button of whatever's open (Ui.confirm). Typing a
## name, the wheel and the plaza hear it first and do their own thing.
func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER] and confirm():
		get_viewport().set_input_as_handled()


func confirm() -> bool:
	var main: BaseButton = null
	for b: BaseButton in get_tree().get_nodes_in_group("confirm"):   # (in the order they're drawn: the last is on top)
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion():
			main = b
	if main == null:
		return false
	main.button_down.emit()   # (the squash of a real press)
	main.button_up.emit()
	main.pressed.emit()
	return true


# Phantom fingers. A phone's browser now and then never says a finger was
# lifted (quick tapping, a swipe from the screen's edge). The game then took
# every touch after it for a second finger: taps did nothing and dragging
# turned the camera. So the page keeps its own list of the fingers that are
# really on the glass, and any the game still has that aren't there are let go.

func _watch_page() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""
		(function () {
			window.fdwFingers = [];
			var note = function (e) { window.fdwFingers = Array.from(e.touches, function (t) { return t.identifier | 0; }); };
			['touchstart', 'touchend', 'touchcancel', 'touchmove'].forEach(function (k) {
				window.addEventListener(k, note, { capture: true, passive: true });
			});
			var none = function () { window.fdwFingers = []; };
			window.addEventListener('blur', none);
			document.addEventListener('visibilitychange', none);
		})();
	""", true)
	_page_fingers = true


## The fingers really on the glass, as far as the page knows.
func _real_fingers() -> Array:
	var out := []
	for id in String(JavaScriptBridge.eval("window.fdwFingers.join(',')", true)).split(",", false):
		out.append(int(id))
	return out


## Lets go of a finger that isn't there any more, for the game and for Godot
## (which turns the first finger down into the mouse).
func drop_finger(i: int) -> void:
	fingers.erase(i)
	_gone_s.erase(i)
	_down_at.erase(i)
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = false
	e.canceled = true
	Input.parse_input_event(e)


func _check_fingers(delta: float) -> void:
	if not _page_fingers or fingers.is_empty():
		return
	var real := _real_fingers()
	for i in fingers.keys():
		if i in real:
			_gone_s.erase(i)
			continue
		_gone_s[i] = float(_gone_s.get(i, 0.0)) + delta
		if _gone_s[i] > 0.25:   # (its lift would have come through by now)
			drop_finger(i)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		if e.pressed:
			if _page_fingers and not fingers.is_empty():   # (before the garden takes this one for a second finger)
				var real := _real_fingers()
				for i in fingers.keys():
					if i != e.index and not i in real and Time.get_ticks_msec() - int(_down_at.get(i, 0)) > 100:
						if i == _primary:
							_primary = -1
						drop_finger(i)
			_down_at[e.index] = Time.get_ticks_msec()
			fingers[e.index] = e.position
			if _primary == -1:
				_primary = e.index
			else:
				_extra_down(e)
		else:
			fingers.erase(e.index)
			_down_at.erase(e.index)
			_gone_s.erase(e.index)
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
