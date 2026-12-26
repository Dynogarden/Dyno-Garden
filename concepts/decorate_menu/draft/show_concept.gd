extends SceneTree
## Pictures of the new Decorate menu's draft over the real garden (nothing here
## works yet). Run from the project's top folder:
##   godot --path godot --script <this file> --resolution 750x1624 -- --shot=x --wait=9999 --hour=12 --dpr=2
## with STATE (browse, place, pick, mine) and OUT (the picture) in the environment.

const TABS := [["mine", "My things"], ["plants", "Plants"], ["toys", "Toys"], ["cozy", "Cozy"], ["special", "Specials"]]
const IN := {
	"plants": ["apple_tree", "peach_tree", "blueberry_bush", "raspberry_bush", "flowers", "pine_tree", "little_pine", "rock"],
	"toys": ["ball", "trampoline", "trampoline_plain"],
	"cozy": ["nest", "lantern", "fence"],
	"special": ["hay_bale", "birdhouse", "palm_tree", "beach_umbrella", "sandcastle", "deck_chair", "snowman", "igloo", "sled", "pillar", "stone_bench"],
	"mine": ["lantern", "fence", "flowers", "nest"]}
var COLORS := {}
const HAVE := {"lantern": 2, "fence": 5, "flowers": 3, "nest": 1}
var f := 0
var g: Node
var U: GDScript
var T: Node
var state := OS.get_environment("STATE")
var _tall := false
var _short := false


func _initialize() -> void:
	U = load("res://scripts/ui.gd")
	COLORS = {"mine": U.PINK, "plants": U.MINT, "toys": U.LEMON, "cozy": U.PEACH, "special": U.PURPLE}
	change_scene_to_file("res://scenes/garden.tscn")


func _process(_d: float) -> bool:
	f += 1
	g = current_scene
	if f == 40:
		T = root.get_node("Tune")
		root.get_node("Game").coins = 1240
		root.get_node("Game").coins_changed.emit()
		if state in ["place", "pick"]:
			for i in 3:
				thing("fence", -1.0 + i, 3.0)
			g._join_fences()
			thing("lantern", 0.0, 0.0)
	elif f == 60:
		g.hud._tray_open = "decorate"
		for i in g.dinos.size():   # (out of the way of what's shown)
			g.dinos[i].position = Vector3(-2.6 + 5.0 * i, 0, 1.0)
	elif f == 99:
		_tall = g.hud.frame.tall
		g.camera.v_offset = -0.9 if _tall else -1.5   # (the view lifts the lawn above the strip)
		if state == "place":
			g.camera.v_offset *= 0.5
	elif f == 100:
		g.hud.frame._say_t = 0.0
		show()
	elif f == 125:
		root.get_texture().get_image().save_png(OS.get_environment("OUT"))
		quit()
	return false


func thing(id: String, x: float, z: float) -> Node3D:
	var n: Node3D = g._add_item({"id": id, "x": x, "z": z})
	n.set_meta("id", id)
	return n


func screen_of(p: Vector3) -> Vector2:
	return g.camera.unproject_position(p)


func show() -> void:
	var area: Rect2 = g.hud.frame.inside()
	_tall = g.hud.frame.tall
	_short = not _tall and area.size.y < 420.0
	var on := Control.new()
	on.set_anchors_preset(Control.PRESET_FULL_RECT)
	on.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.theme = U.theme()
	g.hud._root.add_child(on)
	undo(on)
	if state == "place":
		placing(on, area)
	else:
		strip(on, area, {"mine": "mine", "pick": "cozy"}.get(state, "plants"))
	if state == "pick":
		picked(on)


## Undo, on the bottom bar beside Done.
func undo(on: Control) -> void:
	var b: Button = U.pill("Undo", U.PAPER, 14)
	b.size = Vector2(92, 40)
	on.add_child(b)
	var sz: Vector2 = root.get_node("Screen").size()
	var mid: float = g.hud.frame.strip_mid()
	b.position = Vector2(sz.x - 116.0, mid - 20.0) if _tall else Vector2(g.hud._left.position.x - 108.0, mid - 20.0)


## The strip along the bottom: tabs, then one row of things to swipe through.
## On a phone held sideways the tabs go beside the row.
func strip(on: Control, area: Rect2, tab: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", U.pad(U.box(U.PAPER, 22, 10, 4), 9, 6))
	on.add_child(p)
	var col: BoxContainer = HBoxContainer.new() if _short else VBoxContainer.new()
	col.add_theme_constant_override("separation", 8 if _short else 2)
	p.add_child(col)
	var tabs: Container = GridContainer.new() if _short else HBoxContainer.new()
	if _short:
		tabs.columns = 2
	for k in ["separation", "h_separation", "v_separation"]:
		tabs.add_theme_constant_override(k, 5 if _tall or _short else 8)
	col.add_child(tabs)
	for t in TABS:
		var px := 12 if _tall else (11 if _short else 14)
		var b: Button = U.pill(t[1], U.hot(COLORS[t[0]]) if t[0] == tab else Color.WHITE, px)
		b.custom_minimum_size.y = px * 2.6
		tabs.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_top", 7)
	room.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(room)
	col.add_child(scroll)
	for id in IN[tab]:
		row.add_child(tile(id, tab))
	var w := area.size.x - 14.0
	if not _tall and not _short:
		w = clampf(row.get_combined_minimum_size().x + 26.0, 640.0, w)
	p.size = Vector2(w, 0)
	p.position = Vector2(area.get_center().x - w * 0.5, area.end.y - p.get_combined_minimum_size().y - 6.0)


## A slimmer tile: the picture, its price (or how many you have) over the corner, its name.
func tile(id: String, tab: String) -> Control:
	var info: Dictionary = T.DECOR[id]
	var w := 78.0
	var c: Color = COLORS[tab]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 92)
	b.add_theme_stylebox_override("normal", U.box(c.lightened(0.35), 18, 8, 4))
	var pic := TextureRect.new()
	pic.texture = U.thing_pic(id, "orchard")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.position = Vector2(8, 5)
	pic.size = Vector2(w - 16, 48)
	b.add_child(pic)
	var l: Label = U.words(String(info.label).replace("berry bush", "berries"), 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(2, 53)
	l.size = Vector2(w - 4, 14)
	b.add_child(l)
	var tag: Control = U.price_tag(-1, "×%d" % HAVE[id]) if HAVE.has(id) else U.price_tag(int(info.price))
	b.add_child(tag)
	tag.scale = Vector2(0.84, 0.84)
	tag.reset_size()
	tag.position = Vector2((w - tag.get_combined_minimum_size().x * 0.84) * 0.5, 68)
	return b


## The same thing stays in hand: the strip shrinks to a slim bar.
func placing(on: Control, area: Rect2) -> void:
	var held := thing("fence", 1.0, 3.0)
	g._join_fences()
	held.set_lifted(true)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", U.pad(U.box(U.PAPER, 22, 10, 4), 10, 6))
	on.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	p.add_child(row)
	var pic := TextureRect.new()
	pic.texture = U.thing_pic("fence", "orchard")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(54, 54)
	row.add_child(pic)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(U.words("Fence", 18))
	var n: Label = U.note("2 left, then 40 each", 14)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	words.add_child(n)
	row.add_child(words)
	for s in ["⟲", "⟳"]:
		var d: Button = U.dot(s, 44)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(d)
	var w := minf(area.size.x - 14.0, 400.0)
	p.size = Vector2(w, 0)
	p.position = Vector2(area.get_center().x - w * 0.5, area.end.y - p.get_combined_minimum_size().y - 7.0)


## Tapped: its buttons come up around it.
func picked(on: Control) -> void:
	var lamp: Node3D = g.get_children().filter(func(n): return n.get_meta("id", "") == "lantern")[0]
	g._set_glow(lamp, true)
	var at := screen_of(lamp.global_position + Vector3.UP * 3.1)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", U.pad(U.box(U.PAPER, 22, 10, 4), 8, 6))
	on.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	p.add_child(row)
	for q in [["⟲", "Turn"], ["✋", "Move"], ["➕", "Another"], ["📦", "Put away"]]:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 1)
		c.custom_minimum_size.x = 56
		var d: Button = U.dot(q[0], 42)
		d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(d)
		var l: Label = U.words(q[1], 10)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(l)
		row.add_child(c)
	p.reset_size()
	var sz: Vector2 = root.get_node("Screen").size()
	p.position = Vector2(clampf(at.x - p.size.x * 0.5, 16.0, sz.x - p.size.x - 16.0), maxf(at.y - p.size.y, g.hud.frame.inside().position.y + 8.0))
