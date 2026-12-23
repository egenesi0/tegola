extends Control
## A drawn button prompt: a controller button, stick, D-pad, mouse button or key, inked
## like the rest of the interface. It shows `action` for whatever the player is holding
## and redraws itself when that changes.

const UiKit = preload("res://src/ui/ui_kit.gd")
const InkBox = preload("res://src/ui/ink_box.gd")

## What each action looks like: [on a controller, on mouse and keyboard].
const LOOKS := {
	"fix": [["face", 0], ["mouse", 1]],
	"aim": [["stick", "L"], ["mouse", 0]],
	"look": [["stick", "R"], ["mouse", 2]],
	"zoom": [["bumpers"], ["mouse", 3]],
	"hop": [["dpad"], []],
	"pause": [["start"], ["key", "pause"]],
	"back": [["face", 1], ["key", "pause"]],
	"home": [["face", 3], []],
	"choose": [["face", 0], []],
	"leave": [["face", 1], []],
	"tabs": [["bumpers"], []],
}
const PAPER := Color("#fffaf0")
const INK := Color("#1a1630")
const ACCENT := Color("#c8674a")

var action := "fix"
## Height in px; the width follows from the shape.
var height := 40.0


func setup(what: String, tall: float = 40.0) -> Control:
	action = what
	height = tall
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER
	return self


func _ready() -> void:
	InputDevice.changed.connect(_refresh)
	Settings.changed.connect(func(_key: String) -> void: _refresh())
	_refresh()


## Switches to another action.
func show_action(what: String) -> void:
	action = what
	_refresh()


## True when this action has something to press on the device in use.
func exists() -> bool:
	return not _look().is_empty()


func _look() -> Array:
	return LOOKS[action][0 if InputDevice.using_pad else 1]


func _refresh() -> void:
	visible = exists()
	custom_minimum_size = Vector2(_width(), height)
	update_minimum_size()
	queue_redraw()


func _width() -> float:
	var look := _look()
	if look.is_empty():
		return 0.0
	match look[0]:
		"bumpers":
			return height * 2.7
		"mouse":
			return height * 0.78
		"start":
			return height * 1.25
		"key":
			return maxf(height, _text_width(_key_text(look[1]), height * 0.5) + height * 0.6)
	return height


func _key_text(what: String) -> String:
	return "Esc" if Settings.key_for(what) == KEY_ESCAPE else Settings.key_name(what)


func _draw() -> void:
	var look := _look()
	if look.is_empty():
		return
	var h := height
	var mid := Vector2(size.x / 2.0, h / 2.0)
	match look[0]:
		"face":
			_circle(mid, h * 0.44, PAPER)
			_face(look[1], mid, h)
		"stick":
			_circle(mid, h * 0.44, PAPER)
			_circle(mid, h * 0.27, Color("#e2d3b5"))
			_text(look[1], mid, h * 0.42)
		"dpad":
			var arm := h * 0.16
			var reach := h * 0.44
			var cross := PackedVector2Array()
			for p in [Vector2(-arm, -reach), Vector2(arm, -reach), Vector2(arm, -arm), Vector2(reach, -arm), Vector2(reach, arm), Vector2(arm, arm), Vector2(arm, reach), Vector2(-arm, reach), Vector2(-arm, arm), Vector2(-reach, arm), Vector2(-reach, -arm), Vector2(-arm, -arm)]:
				cross.append(mid + p)
			_shape(cross, PAPER)
		"bumpers":
			var names: Array = {"playstation": ["L1", "R1"], "nintendo": ["L", "R"]}.get(InputDevice.style, ["LB", "RB"])
			for i in 2:
				var box := Rect2(i * h * 1.4, h * 0.16, h * 1.3, h * 0.68)
				_shape(InkBox.outline(box, h * 0.22, 0.6, i * 3 + 1), PAPER)
				_text(names[i], box.get_center(), h * 0.44)
		"start":
			if InputDevice.style == "nintendo":
				_circle(mid, h * 0.4, PAPER)
				draw_line(mid - Vector2(h * 0.18, 0), mid + Vector2(h * 0.18, 0), INK, h * 0.09, true)
				draw_line(mid - Vector2(0, h * 0.18), mid + Vector2(0, h * 0.18), INK, h * 0.09, true)
			else:
				_shape(InkBox.outline(Rect2(1, h * 0.18, size.x - 2, h * 0.64), h * 0.3, 0.5, 2), PAPER)
				for k in 3:
					var y := h * (0.38 + k * 0.12)
					draw_line(Vector2(mid.x - h * 0.2, y), Vector2(mid.x + h * 0.2, y + 0.6), INK, h * 0.055, true)
		"mouse":
			_mouse(look[1], mid, h)
		"key":
			_shape(InkBox.outline(Rect2(1, h * 0.08, size.x - 2, h * 0.8), h * 0.18, 0.6, 5), PAPER)
			_text(_key_text(look[1]), Vector2(mid.x, h * 0.46), h * 0.5)


## A face button by its place: 0 bottom, 1 right, 2 left, 3 top.
func _face(place: int, mid: Vector2, h: float) -> void:
	if InputDevice.style != "playstation":
		var letters: Array = ["B", "A", "Y", "X"] if InputDevice.style == "nintendo" else ["A", "B", "X", "Y"]
		_text(letters[place], mid, h * 0.58)
		return
	var r := h * 0.2
	var w := h * 0.075
	match place:
		0:
			draw_line(mid + Vector2(-r, -r), mid + Vector2(r, r), INK, w, true)
			draw_line(mid + Vector2(r, -r), mid + Vector2(-r, r), INK, w, true)
		1:
			draw_arc(mid, r * 1.1, 0.0, TAU, 24, INK, w, true)
		2:
			draw_polyline(PackedVector2Array([mid + Vector2(-r, -r), mid + Vector2(r, -r), mid + Vector2(r, r), mid + Vector2(-r, r), mid + Vector2(-r, -r)]), INK, w, true)
		3:
			draw_polyline(PackedVector2Array([mid + Vector2(0, -r * 1.2), mid + Vector2(r * 1.1, r * 0.8), mid + Vector2(-r * 1.1, r * 0.8), mid + Vector2(0, -r * 1.2)]), INK, w, true)


## A little mouse: which = 0 plain, 1 left button, 2 right button, 3 wheel.
func _mouse(which: int, mid: Vector2, h: float) -> void:
	var box := Rect2(mid.x - h * 0.3, h * 0.06, h * 0.6, h * 0.88)
	var split := h * 0.42
	_shape(InkBox.outline(box, h * 0.24, 0.5, 4), PAPER)
	if which == 1 or which == 2:
		var x := box.position.x + 2.0 if which == 1 else mid.x + 1.0
		var button := InkBox.outline(Rect2(x, box.position.y + 2.0, box.size.x / 2.0 - 3.0, split - h * 0.1), h * 0.13, 0.3, 4)
		draw_colored_polygon(button, ACCENT)
	draw_line(Vector2(box.position.x, split), Vector2(box.end.x, split), INK, maxf(1.5, h * 0.05), true)
	draw_line(Vector2(mid.x, box.position.y), Vector2(mid.x, split), INK, maxf(1.5, h * 0.05), true)
	if which == 3:
		_shape(InkBox.outline(Rect2(mid.x - h * 0.08, h * 0.16, h * 0.16, h * 0.24), h * 0.07, 0.2, 1), ACCENT)


func _circle(at: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var a := k * TAU / 28.0
		pts.append(at + Vector2(cos(a), sin(a)) * r * (1.0 + 0.025 * sin(a * 3.0 + 1.0)))
	_shape(pts, color)


func _shape(pts: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(pts, color)
	var line := pts.duplicate()
	line.append(pts[0])
	draw_polyline(line, INK, maxf(2.0, height * 0.065), true)


func _text(what: String, mid: Vector2, tall: float) -> void:
	var font := UiKit.font_bold()
	var fs := int(tall)
	var w := _text_width(what, tall)
	draw_string(font, Vector2(mid.x - w / 2.0, mid.y + fs * 0.35), what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)


func _text_width(what: String, tall: float) -> float:
	return UiKit.font_bold().get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall)).x
