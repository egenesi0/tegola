extends Node2D
## One comic-book word over the village ("BONK!"): big ink-edged letters on a jagged
## paper burst. It pops up, hangs for a moment and frees itself.

const UiKit = preload("res://src/ui/ui_kit.gd")
const INK := Color("#1a1630")

var _text := ""
var _color := Color.WHITE
var _burst := PackedVector2Array()
var _wide := 0.0
var _size := 46


## Add it to the tree first, then call say().
func say(text: String, color: Color, at: Vector2) -> void:
	_text = text
	_color = color
	position = at
	rotation = randf_range(-0.16, 0.16)
	_wide = UiKit.font_bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
	var points := 22
	for k in points:
		var a := k * TAU / points
		var r := randf_range(1.12, 1.3) if k % 2 == 0 else randf_range(0.84, 0.92)
		_burst.append(Vector2(cos(a) * (_wide * 0.5 + 34.0), sin(a) * 44.0) * r)
	queue_redraw()
	var tw := create_tween()
	if Settings.get_value("access/reduce_motion"):
		tw.tween_interval(0.6)
	else:
		scale = Vector2.ONE * 0.4
		tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position", at - Vector2(0, 26), 0.34).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.16)
	tw.tween_callback(queue_free)


func _draw() -> void:
	draw_colored_polygon(_burst, _color)
	var line := _burst.duplicate()
	line.append(_burst[0])
	draw_polyline(line, INK, 4.0, true)
	var font := UiKit.font_bold()
	draw_string(font, Vector2(-_wide / 2.0, _size * 0.34), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, INK)
