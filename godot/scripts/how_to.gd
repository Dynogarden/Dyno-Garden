class_name HowTo
extends RefCounted
## How to play: short lessons (the ? button), each a looping clip from the
## real game with the owner's hand showing the taps, and two or three lines
## to go with it. The clips are sheets of small pictures (art/ui/howto/),
## recorded by tools/record_howto.gd: record them again when what they show
## changes. Keep the hole out of these (it's a surprise).

const FPS := 10.0
const ACROSS := 7                        # pictures in a row of a sheet
const PIC := Vector2(400, 250)
const STILL := Vector2(240, 150)         # stills.webp: one picture for each lesson's tile, 4 in a row

# id, name, color, pictures in its clip, what it says (with a finger), and what it says instead with a mouse and keys
const LESSONS := [
	["look", "Look around", Ui.BLUE, 45, ["Drag the grass to move around.", "Pinch with two fingers to zoom, and twist them to turn.", "Tap Home to see the whole garden again."],
		["Drag the grass to move around, or use WASD.", "Zoom with the mouse wheel, and turn with Q and E.", "Press H to see the whole garden again."]],
	["pet", "Say hello", Ui.PINK, 45, ["Tap a dino to pet it. Hold for a nice long pet.", "Double-tap to see its card: how it's feeling, and what it's good at.", "A thought bubble means it's wishing for something. Its card says what."]],
	["carry", "Pick one up", Ui.PEACH, 34, ["Press and drag a dino to carry it anywhere.", "Drop it in the water for a swim!"]],
	["food", "Find some food", Ui.PINK, 40, ["Tap a fruit tree or bush, and your dino shakes the fruit down.", "Tap fallen fruit to put it in your basket.", "To feed a dino, open Food on its card or on the round menu."]],
	["train", "Get stronger", Ui.PURPLE, 48, ["Everything a dino does trains something: swimming, flying, running, bashing trees.", "Eight little boxes make a level.", "Toys make great workouts. Tap one to send your dino over."]],
	["grow", "Growing up", Ui.MINT, 50, ["What a baby practices most decides what it grows into.", "Swim, Fly, Run and Power each lead somewhere different!"]],
	["games", "Minigames", Ui.LEMON, 45, ["Open Games on a dino's card.", "Hold your finger where your dino should go.", "Points turn into exp and coins."],
		["Open Games on a dino's card.", "Steer with WASD, or point with the mouse.", "Points turn into exp and coins."]],
	["race", "Races", Ui.MINT, 50, ["Race at the Stadium, on the round menu.", "Tap Jump just before each log.", "Hold Boost to go faster. Let go before it runs out!"],
		["Race at the Stadium, on the round menu.", "Press ⬆ just before each log.", "Hold Space to boost. Let go before it runs out!"]],
	["swim", "Swim races", Ui.BLUE, 48, ["Listen to the drum. Tap Stroke on every boom, just as the ring closes.", "Strokes in a row glide farther and farther. Miss one and you start over.", "Climbing a wall works the same way."],
		["Listen to the drum. Press ⬆ on every boom, just as the ring closes.", "Strokes in a row glide farther and farther. Miss one and you start over.", "Climbing a wall works the same way."]],
	["fly", "Fly races", Ui.PURPLE, 48, ["Every ring gives you a burst of speed.", "Tap Dash right as you fly through for a perfect ring. Its burst lasts twice as long!"],
		["Every ring gives you a burst of speed.", "Press ⬆ right as you fly through for a perfect ring. Its burst lasts twice as long!"]],
	["power", "Power races", Ui.PINK, 48, ["Push your ball all the way into the goal.", "Tap Oomph! just before you reach it, when the arrow shows over it, for a mighty shove.", "Too soon, and that shove has no oomph."],
		["Push your ball all the way into the goal.", "Press ⬆ just before you reach it, when the arrow shows over it, for a mighty shove.", "Too soon, and that shove has no oomph."]],
	["ring", "The Colosseum", Ui.PEACH, 55, ["Bonk the other dino out of the ring.", "Out of puff? Tap Power nap, then tap as fast as you can to rest up."],
		["Bonk the other dino out of the ring.", "Out of puff? Press Space for a power nap, then keep tapping it to rest up."]],
	["decorate", "Decorate", Ui.MINT, 50, ["Buy things in the Shop. Trees and bushes come as seeds that grow by themselves, and your dinos like to help.", "Open Decorate, pick something and tap where it goes.", "Tap a thing to turn it, move it or put it away.", "Your first two Beginner cups win a shovel and a watering can, so plants grow faster."]],
	["eggs", "Eggs", Ui.PURPLE, 44, ["Buy an egg in the Shop, or let two grown-up friends lay one.", "Tap it, tap it, tap it! It hatches sooner."]],
]


static func words(lesson: Array) -> Array:
	return lesson[5] if lesson.size() > 5 and not Screen.touch else lesson[4]


static func still(i: int) -> Texture2D:
	var t := AtlasTexture.new()
	t.atlas = load("res://art/ui/howto/stills.webp")
	t.region = Rect2(Vector2(i % 4, i / 4) * STILL, STILL)
	return t


## The moving picture, in an ink frame. Only the lesson that's open has its
## sheet loaded, just after the page is up (it takes a phone a moment: its
## still picture stands in meanwhile).
class Clip extends Control:
	var sheet: Texture2D
	var id := ""
	var first: Texture2D
	var wait := 3
	var count := 1
	var t := 0.0

	func _init(which: int) -> void:
		id = LESSONS[which][0]
		first = HowTo.still(which)
		count = LESSONS[which][3]
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _process(delta: float) -> void:
		if sheet == null:
			wait -= 1
			if wait <= 0:
				sheet = load("res://art/ui/howto/%s.webp" % id)
				queue_redraw()
			return
		delta = minf(delta, 0.1)
		var was := int(t * FPS)
		t = fmod(t + delta, (count + 5) / FPS)   # (it rests on the last one for a moment)
		if int(t * FPS) != was:
			queue_redraw()

	func _draw() -> void:
		var i := mini(int(t * FPS), count - 1)
		if sheet == null:
			draw_texture_rect(first, Rect2(Vector2.ZERO, size), false)
		else:
			draw_texture_rect_region(sheet, Rect2(Vector2.ZERO, size), Rect2(Vector2(i % ACROSS, i / ACROSS) * PIC + Vector2.ONE, PIC - Vector2.ONE * 2.0))
		for q in [[Vector2.ZERO, Vector2(1, 1), 22.0], [Vector2(size.x, 0), Vector2(-1, 1), 10.0], [size, Vector2(-1, -1), 22.0], [Vector2(0, size.y), Vector2(1, -1), 10.0]]:
			var bit := PackedVector2Array([q[0]])   # (the corners outside the frame: paper)
			for k in 9:
				var a := PI * 0.5 * k / 8.0
				bit.append(q[0] + (Vector2.ONE - Vector2(sin(a), cos(a))) * (q[2] - 1.0) * q[1])
			draw_colored_polygon(bit, Ui.PAPER)
		var line := Ui.box(Color.TRANSPARENT, 22, 10, 5)
		line.draw_center = false
		draw_style_box(line, Rect2(Vector2.ZERO, size))
		var b := Rect2(12, size.y - 13, size.x - 24, 5)   # how far through it is
		draw_rect(b, Color(1, 1, 1, 0.55))
		draw_rect(Rect2(b.position, Vector2(b.size.x * minf(1.0, t * FPS / count), b.size.y)), Ui.INK)
