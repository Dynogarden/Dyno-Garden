class_name Snaps
extends Node
## Takes the photos for your scrapbook's Memories (Tune.BOOK.MOMENTS), by
## itself, when something worth remembering happens: a birthday, a huddle, a
## cup. It has a little camera of its own looking into the same world, so your
## own view doesn't change and no buttons end up in the picture.

const Tune := preload("res://scripts/tune.gd")
const HIDDEN := 1 << 19          # things on this layer (the chosen dino's gold ring) aren't photographed


## A photo of these (dinos, a plant…), in a moment. who: what's in the middle;
## say: what's written under it; after: seconds to wait first;
## size: how tall they are (m).
static func take(from: Node, what: String, who: Array, say: String, after := 0.0, size := 1.5) -> void:
	if not Book.wants(what) or not from.is_inside_tree():
		return
	var s := Snaps.new()
	from.add_child(s)
	s._take(what, who, say, after, size)


func _take(what: String, who: Array, say: String, after: float, size: float) -> void:
	if after > 0.0:
		await get_tree().create_timer(after).timeout
	who = who.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and n.visible)
	var woke: bool = what == "nap" and who.any(func(n): return not n.is_asleep())   # (another time, then)
	if who.is_empty() or woke or not Book.wants(what):
		queue_free()
		return
	var S: Array = Tune.BOOK.PHOTO
	var vp := SubViewport.new()
	vp.size = Vector2i(S[0], S[1])
	vp.world_3d = get_viewport().find_world_3d()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.cull_mask = 0xFFFFF & ~HIDDEN
	cam.far = 400.0
	vp.add_child(cam)
	var mid := Vector3.ZERO
	for n: Node3D in who:
		mid += n.global_position / who.size()
	var wide := 0.0
	for n: Node3D in who:
		wide = maxf(wide, Vector2(n.global_position.x - mid.x, n.global_position.z - mid.z).length())
	var half := maxf(size * 0.72, wide + 0.95)   # how much of the world fits in, up or sideways from the middle
	var far := half / tan(deg_to_rad(15.0)) * 1.06
	var look := mid + Vector3(0, size * 0.48, 0)
	cam.look_at_from_position(look + _from_where(who, look, far) * far, look)
	cam.make_current()
	for i in 2:
		await RenderingServer.frame_post_draw
	if is_inside_tree():
		Book.add_photo(vp.get_texture().get_image(), what, say)
		Game.save_game()
	queue_free()


## Which way to stand: in front, where you'd see its face, and where nothing's in the way.
func _from_where(who: Array, look: Vector3, far: float) -> Vector3:
	var face := 0.25
	if who.size() == 1 and who[0] is Dino:   # (a bit to the side of where it's looking, but never from behind the garden)
		face = clampf(wrapf(who[0].rotation.y, -PI, PI), -0.9, 0.9) * 0.75 + 0.2
	var garden := get_parent()
	var things: Array = (Array(garden.plants) + Array(garden.decor)) if "plants" in garden and "decor" in garden else []
	var best := Vector3.BACK
	var least := INF
	for a in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]:
		var way := Vector3(sin(face + a), 0.0, cos(face + a))
		var worse := absf(a) * 0.4
		for t in things:
			if not is_instance_valid(t) or t in who or t.get("info") == null or t.info.get("low", false):
				continue
			var off: Vector3 = t.global_position - look
			off.y = 0.0
			var along := off.dot(way)
			var r := float(t.info.get("radius", 0.5)) + 0.35
			if along > 0.6 and along < far + 0.6 and (off - way * along).length() < r + 0.25 * along * 0.5:
				worse += 1.0
			elif along > 0.9 and along < far + 1.0 and (off - way * along).length() < r + maxf(far - along, 0.0) * 0.27:
				worse += 0.5   # (not in front of anyone, but poking into the picture)
		for d in (garden.dinos if "dinos" in garden else []):
			if d in who or not is_instance_valid(d) or not d.visible:
				continue
			var gap: Vector3 = d.global_position - look
			gap.y = 0.0
			var near := gap.dot(way)
			if near > 0.5 and near < far + 1.0 and (gap - way * near).length() < 0.9 + (far - near) * 0.1:
				worse += 1.0   # (somebody else is standing in front)
		if worse < least:
			least = worse
			best = way
	return (best + Vector3(0, 0.5, 0)).normalized()
