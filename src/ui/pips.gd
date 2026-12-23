extends Control
## A row of small ink drawings that count something: scrap gems or roof tiles. Filled ones
## come first. A pip gives a little jump when it fills.

const UiKit = preload("res://src/ui/ui_kit.gd")
const INK := Color("#1a1630")
const OPEN_TILE := Color("#ffcf4d")
const EMPTY := Color("#e2d3b5")

var kind := "gem"
var pip := Vector2(30, 36)
var _filled := 0
var _total := 0
## Jump of each pip, 1 at the top, back to 0.
var _jumps: Array[float] = []


## `what` is "gem", "tile" or "robot"; `size` is one pip's box in px.
func setup(what: String, pip_size: Vector2) -> Control:
	kind = what
	pip = pip_size
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER
	set_process(false)
	return self


func show_count(filled: int, total: int) -> void:
	if filled == _filled and total == _total:
		return
	while _jumps.size() < total:
		_jumps.append(0.0)
	if not Settings.get_value("access/reduce_motion"):
		for k in range(_filled, mini(filled, total)):
			_jumps[k] = 1.0
		set_process(true)
	_filled = filled
	_total = total
	custom_minimum_size = Vector2(pip.x * total, pip.y)
	queue_redraw()


func _process(delta: float) -> void:
	var moving := false
	for k in _jumps.size():
		_jumps[k] = maxf(0.0, _jumps[k] - delta * 3.2)
		moving = moving or _jumps[k] > 0.0
	queue_redraw()
	set_process(moving)


func _draw() -> void:
	for k in _total:
		var up := sin(_jumps[k] * PI)
		var mid := Vector2((k + 0.5) * pip.x, pip.y / 2.0 - up * 9.0)
		var size_now := 1.0 + up * 0.25
		match kind:
			"gem":
				_gem(mid, pip.y * 0.46 * size_now, k < _filled)
			"tile":
				_tile(mid, Vector2(pip.x * 0.4, pip.y * 0.42) * size_now, k < _filled, k)
			"robot":
				_robot(mid, pip.y * 0.42 * size_now)


func _shape(pts: PackedVector2Array, color: Color, width: float = 2.5) -> void:
	draw_colored_polygon(pts, color)
	var line := pts.duplicate()
	line.append(pts[0])
	draw_polyline(line, INK, width, true)


func _gem(c: Vector2, r: float, full: bool) -> void:
	var w := r * 0.72
	_shape(PackedVector2Array([c + Vector2(0, -r), c + Vector2(w, -r * 0.1), c + Vector2(0, r), c + Vector2(-w, -r * 0.05)]), Color("#b277f5") if full else EMPTY)
	if full:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.72), c + Vector2(w * 0.42, -r * 0.12), c + Vector2(-w * 0.5, -r * 0.08)]), Color("#f0dcff"))


## A tegola seen from above: a rounded foot, a flat top.
func _tile(c: Vector2, r: Vector2, fixed: bool, k: int) -> void:
	var tilt := 0.05 if k % 2 == 0 else -0.06
	var pts := PackedVector2Array()
	for p in [Vector2(-0.85, -1), Vector2(0.85, -1), Vector2(1, 0.35), Vector2(0.7, 0.8), Vector2(0, 1), Vector2(-0.7, 0.8), Vector2(-1, 0.35)]:
		pts.append(c + (p * r).rotated(tilt))
	_shape(pts, Color("#c8674a") if fixed else OPEN_TILE)
	if fixed:
		draw_line(c + Vector2(-0.45, -0.5) * r, c + Vector2(-0.5, 0.3) * r, Color("#f0a68f"), 2.5, true)
	else:
		# A crack: this one still lets the rain in.
		draw_polyline(PackedVector2Array([c + Vector2(0.2, -1) * r, c + Vector2(-0.2, -0.3) * r, c + Vector2(0.25, 0.1) * r, c + Vector2(-0.05, 0.6) * r]), INK, 2.5, true)


func _robot(c: Vector2, r: float) -> void:
	draw_line(c + Vector2(0, -r * 0.6), c + Vector2(r * 0.2, -r * 1.15), INK, 2.5, true)
	draw_circle(c + Vector2(r * 0.2, -r * 1.15), 3.0, INK, true, -1.0, true)
	var head := PackedVector2Array()
	for p in [Vector2(-1.05, -0.65), Vector2(1, -0.7), Vector2(1.1, 0.75), Vector2(-1, 0.8)]:
		head.append(c + p * r)
	_shape(head, Color("#7fd0bd"))
	draw_circle(c + Vector2(0, 0.05) * r, r * 0.42, INK, true, -1.0, true)
	draw_circle(c + Vector2(0, 0.05) * r, r * 0.28, Color("#ff3b5c"), true, -1.0, true)
