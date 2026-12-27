class_name Pen
extends RefCounted
## Draws many plain shapes as one. A button made of thirty circles and lines the
## usual way is thirty drawings every frame, and phones are slow at lots of
## little drawings; with a pen it's one. Use it inside _draw: `var p := Pen.new()`,
## p.fill / p.line / p.dot / p.arc in order, then p.done(self). Edges are softened
## just like Godot's own.

const SOFT := 1.25   # how far an edge fades out (as wide as Godot's)

var _v := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func done(on: CanvasItem) -> void:
	if not _i.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _i, _v, _c)


## A filled shape (hard edges; `shape` softens them).
func fill(pts: PackedVector2Array, col: Color) -> void:
	var tri := Geometry2D.triangulate_polygon(pts)
	var from := _v.size()
	_v.append_array(pts)
	for k in pts.size():
		_c.append(col)
	for t in tri:
		_i.append(from + t)


## A filled shape with a thin line round it in the same color.
func shape(pts: PackedVector2Array, col: Color, width := 2.0) -> void:
	var clean := PackedVector2Array()
	for p in pts:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > 0.05:
			clean.append(p)
	if clean.size() > 2 and clean[0].distance_to(clean[clean.size() - 1]) < 0.05:
		clean.remove_at(clean.size() - 1)
	fill(clean, col)
	line(clean, col, width, true)


func rect(r: Rect2, col: Color) -> void:
	fill(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col)


func line(pts: PackedVector2Array, col: Color, width: float, closed := false) -> void:
	var n := pts.size()
	if n < 2:
		return
	var clear := Color(col, 0.0)
	var h := width * 0.5
	var from := _v.size()
	var rows := 0
	for k in n:
		var a := pts[k - 1] if k > 0 else (pts[n - 1] if closed else pts[0])
		var b := pts[k + 1] if k < n - 1 else (pts[0] if closed else pts[n - 1])
		var d1 := (pts[k] - a).normalized()
		var d2 := (b - pts[k]).normalized()
		if d1 == Vector2.ZERO:
			d1 = d2
		if d2 == Vector2.ZERO:
			d2 = d1
		var side := (d1.orthogonal() + d2.orthogonal()) / maxf(0.35, 1.0 + d1.dot(d2))
		if not closed and k == 0:
			_row(pts[k] - d1 * SOFT, side, h, clear, clear)
			rows += 1
		_row(pts[k], side, h, col, clear)
		rows += 1
		if not closed and k == n - 1:
			_row(pts[k] + d2 * SOFT, side, h, clear, clear)
			rows += 1
	for k in (rows if closed else rows - 1):
		var a := from + k * 4
		var b := from + ((k + 1) % rows) * 4
		for q in 3:
			_i.append_array([a + q, a + q + 1, b + q, b + q, a + q + 1, b + q + 1])


func _row(at: Vector2, side: Vector2, h: float, col: Color, clear: Color) -> void:
	_v.append_array([at + side * (h + SOFT), at + side * h, at - side * h, at - side * (h + SOFT)])
	_c.append_array([clear, col, col, clear])


func dot(at: Vector2, r: float, col: Color) -> void:
	var from := _v.size()
	var clear := Color(col, 0.0)
	var n := 24 if r < 12.0 else 48
	_v.append(at)
	_c.append(col)
	for k in n:
		var d := Vector2.from_angle(TAU * k / n)
		_v.append(at + d * r)
		_v.append(at + d * (r + SOFT))
		_c.append(col)
		_c.append(clear)
	for k in n:
		var a := from + 1 + k * 2
		var b := from + 1 + ((k + 1) % n) * 2
		_i.append_array([from, a, b, a, a + 1, b, b, a + 1, b + 1])


func arc(at: Vector2, r: float, a0: float, a1: float, steps: int, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var all_round := absf(a1 - a0) > TAU - 0.001
	for k in (steps - 1 if all_round else steps):
		pts.append(at + Vector2.from_angle(lerpf(a0, a1, k / float(steps - 1))) * r)
	line(pts, col, width, all_round)
