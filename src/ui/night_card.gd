extends Control
## The postcard at the end of a night: a picture of the sleeping village taped to a sheet
## of paper, what was done, and where to go next.

signal next_pressed
signal stay_pressed
signal title_pressed

const UiKit = preload("res://src/ui/ui_kit.gd")
const InkBox = preload("res://src/ui/ink_box.gd")
const PromptBar = preload("res://src/ui/prompt_bar.gd")
## Width over height of the picture.
const PHOTO_SHAPE := 1.3
const PHOTO_HIGH := 520.0
const TAPE := Color(0.98, 0.86, 0.52, 0.82)

var _dim: ColorRect
var _sheet: PanelContainer
var _photo: TextureRect
var _print: PanelContainer
var _place: Label
var _lines: Label
var _nights: Label
var _next: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	_dim = ColorRect.new()
	_dim.color = Color(UiKit.INK, 0.45)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	_sheet = PanelContainer.new()
	var paper := UiKit.paper_card(UiKit.SLATE, 0, Vector2(9, 12))
	paper.set_content_margin_all(56)
	_sheet.add_theme_stylebox_override("panel", paper)
	middle.add_child(_sheet)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 64)
	_sheet.add_child(row)

	# The picture: white-edged like a print, a little crooked, held by two bits of tape.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(PHOTO_HIGH * PHOTO_SHAPE + 40, PHOTO_HIGH + 40)
	holder.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(holder)
	_print = PanelContainer.new()
	var edge := UiKit.paper_card(Color.WHITE, 0, Vector2(5, 6))
	edge.set_content_margin_all(18)
	_print.add_theme_stylebox_override("panel", edge)
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_photo.custom_minimum_size = Vector2(PHOTO_HIGH * PHOTO_SHAPE, PHOTO_HIGH)
	_print.add_child(_photo)
	# A smooth ink line over the picture's edge, which would look jagged once tilted.
	_photo.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, _photo.size)
		_photo.draw_polyline(PackedVector2Array([box.position, Vector2(box.end.x, 0), box.end, Vector2(0, box.end.y), box.position, Vector2(4, 0)]), UiKit.INK, 4.0, true))
	_print.rotation_degrees = -1.6
	_print.pivot_offset = holder.custom_minimum_size / 2.0
	holder.add_child(_print)
	for side in 2:
		var tape := Control.new()
		tape.position = Vector2(24, 2) if side == 0 else Vector2(PHOTO_HIGH * PHOTO_SHAPE + 6, -16)
		tape.rotation_degrees = -38.0 if side == 0 else 36.0
		tape.draw.connect(_draw_tape.bind(tape))
		holder.add_child(tape)

	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.custom_minimum_size = Vector2(500, 0)
	words.add_theme_constant_override("separation", 10)
	row.add_child(words)
	words.add_child(UiKit.label("The village sleeps", 60))
	_place = UiKit.label("", UiKit.SIZE_BODY, UiKit.PATCH)
	words.add_child(_place)
	words.add_child(_gap(10))
	_lines = UiKit.label("", 30)
	_lines.add_theme_constant_override("line_spacing", 6)
	words.add_child(_lines)
	_nights = UiKit.label("", UiKit.SIZE_SMALL, UiKit.MIST_MUTED)
	words.add_child(_nights)
	words.add_child(_gap(18))
	_next = _button(words, "Next village", next_pressed)
	_button(words, "Stay a while", stay_pressed)
	_button(words, "Back to title", title_pressed)

	var prompts = PromptBar.new().setup([["choose", "Choose"]])
	add_child(prompts)
	prompts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 48)
	prompts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	prompts.grow_vertical = Control.GROW_DIRECTION_BEGIN


## Shows the postcard. `photo` may be null (no picture could be taken).
func open(photo: Texture2D, place: String, roofs: int, robots: int, scraps: int) -> void:
	_photo.texture = photo
	_place.text = place
	_lines.text = "%s fixed\n%s bonked\n%s swept up" % [_count(roofs, "roof"), _count(robots, "robot"), _count(scraps, "scrap")]
	var nights: int = Progress.totals["nights"]
	_nights.text = "Your first quiet night." if nights <= 1 else "%d quiet nights so far." % nights
	visible = true
	_next.grab_focus()
	if Settings.get_value("access/reduce_motion"):
		return
	_dim.modulate.a = 0.0
	_sheet.modulate.a = 0.0
	await get_tree().process_frame
	_sheet.pivot_offset = _sheet.size / 2.0
	_sheet.rotation_degrees = 5.0
	_sheet.scale = Vector2.ONE * 1.12
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.3)
	tw.tween_property(_sheet, "modulate:a", 1.0, 0.2)
	tw.tween_property(_sheet, "rotation_degrees", 0.0, 0.45)
	tw.tween_property(_sheet, "scale", Vector2.ONE, 0.45)


static func _count(n: int, word: String) -> String:
	return "%d %s" % [n, word if n == 1 else word + "s"]


func _gap(high: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, high)
	return gap


func _button(into: Control, text: String, out: Signal) -> Button:
	var b := UiKit.tile_button(text, 380.0)
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(out.emit)
	var line := MarginContainer.new()
	line.size_flags_horizontal = SIZE_SHRINK_BEGIN
	line.add_theme_constant_override("margin_bottom", 12)
	line.add_child(b)
	into.add_child(line)
	return b


func _draw_tape(on: Control) -> void:
	var strip := InkBox.outline(Rect2(-62, -18, 124, 36), 2.0, 1.2, 7)
	on.draw_colored_polygon(strip, TAPE)
	strip.append(strip[0])
	on.draw_polyline(strip, Color(UiKit.INK, 0.5), 1.5, true)
