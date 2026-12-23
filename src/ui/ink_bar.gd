extends Control
## A hand-inked bar that fills up, for the repair under the wrench.

const InkBox = preload("res://src/ui/ink_box.gd")
const INK := Color("#1a1630")

var value := 0.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3))
	var rim := InkBox.outline(box, 7.0, 0.7, 3)
	draw_colored_polygon(rim, Color("#e2d3b5"))
	if value > 0.02:
		var part := Rect2(box.position, Vector2(maxf(box.size.x * value, 8.0), box.size.y))
		draw_colored_polygon(InkBox.outline(part, 6.0, 0.4, 3), Color("#c8674a"))
	rim.append(rim[0])
	draw_polyline(rim, INK, 2.5, true)
