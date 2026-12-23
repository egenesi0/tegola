extends Control
## Little yellow arrows at the edge of the screen, one for each broken roof out of view.

const INK := Color("#1a1630")
const FILL := Color("#ffcf4d")
const INSET := 54.0

var _spots: Array = []
var _time := 0.0


## `spots` are the roofs' places in screen px, on or off the screen.
func point_to(spots: Array) -> void:
	var had := not _spots.is_empty()
	var box := Rect2(Vector2.ZERO, size).grow(-20.0)
	_spots = spots.filter(func(p: Vector2) -> bool: return not box.has_point(p))
	if had or not _spots.is_empty():
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta


func _draw() -> void:
	var mid := size / 2.0
	var reach := mid - Vector2.ONE * INSET
	var bounce := 0.0 if Settings.get_value("access/reduce_motion") else absf(sin(_time * 3.0)) * 7.0
	for p in _spots:
		var way: Vector2 = p - mid
		# Along the line from the middle of the screen to the roof, stop at the frame.
		var scale_down := minf(reach.x / maxf(absf(way.x), 1.0), reach.y / maxf(absf(way.y), 1.0))
		var at := mid + way * minf(scale_down, 1.0)
		var dir := way.normalized()
		at += dir * bounce
		var side := dir.orthogonal()
		var pts := PackedVector2Array([at + dir * 26.0, at - dir * 16.0 + side * 22.0, at - dir * 6.0, at - dir * 16.0 - side * 22.0])
		draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), FILL)
		draw_colored_polygon(PackedVector2Array([pts[0], pts[2], pts[3]]), FILL)
		pts.append(pts[0])
		draw_polyline(pts, INK, 4.0, true)
