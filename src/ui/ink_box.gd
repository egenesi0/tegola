extends StyleBox
## A box drawn by hand: a sheet of paper cut a little crooked, an ink line that wavers
## and gets thicker and thinner, a second lighter pass of the pen, and a hard shadow.
## The wobble depends on the box's size, so no two buttons share the same outline.

var fill := Color("#fffaf0")
var line := Color("#1a1630")
## Pen width in px; 0 for no line.
var pen := 3.0
var corner := 14.0
## Offset of the hard ink shadow; zero for none.
var shadow := Vector2.ZERO
var shadow_color := Color("#1a1630", 0.9)
## How far the line strays, in px.
var stray := 1.5
## Draws this much outside the box (focus rings).
var grow := 0.0
## An extra line under the main one, wider, so a light ring still reads on paper.
var under := 0.0


static func make(fill_color: Color, line_color: Color, width: float, radius: float, drop := Vector2.ZERO) -> StyleBox:
	var sb = new()
	sb.fill = fill_color
	sb.line = line_color
	sb.pen = width
	sb.corner = radius
	sb.shadow = drop
	return sb


func _draw(item: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var box := rect.grow(grow)
	var tone := int(box.size.x * 3.0 + box.size.y * 7.0)
	var path := outline(box, corner, stray, tone)
	var rs := RenderingServer
	if shadow != Vector2.ZERO:
		var cast := PackedVector2Array()
		for p in path:
			cast.append(p + shadow)
		rs.canvas_item_add_polygon(item, cast, PackedColorArray([shadow_color]))
		cast.append(cast[0])
		rs.canvas_item_add_polyline(item, cast, PackedColorArray([shadow_color]), pen, true)
	if fill.a > 0.0:
		rs.canvas_item_add_polygon(item, path, PackedColorArray([fill]))
	if pen <= 0.0:
		return
	var closed := path.duplicate()
	closed.append(path[0])
	if under > 0.0:
		rs.canvas_item_add_polyline(item, closed, PackedColorArray([Color("#1a1630")]), pen + under, true)
	rs.canvas_item_add_polyline(item, closed, PackedColorArray([line]), pen, true)
	# The pen goes round a second time, not quite on the first line.
	var again := outline(box, corner, stray * 1.4, tone + 91)
	again.append(again[0])
	rs.canvas_item_add_polyline(item, again, PackedColorArray([Color(line, line.a * 0.55)]), maxf(pen * 0.45, 1.0), true)


## Points of a hand-drawn rounded rectangle.
static func outline(box: Rect2, radius: float, wobble: float, tone: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var most := minf(box.size.x, box.size.y) / 2.0
	var centers := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	var inward := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var uneven := [1.35, 0.6, 1.15, 0.7]
	for i in 4:
		var r := minf(radius * float(uneven[(i + tone) % 4]), most)
		var c: Vector2 = centers[i] + inward[i] * r
		for k in 5:
			var a := PI + i * PI / 2.0 + k * PI / 8.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		# Loose points along the side to the next corner.
		var n := (i + 1) % 4
		var rn := minf(radius * float(uneven[(n + tone) % 4]), most)
		var nc: Vector2 = centers[n] + inward[n] * rn
		var na := PI + n * PI / 2.0
		var to := nc + Vector2(cos(na), sin(na)) * rn
		var from := pts[pts.size() - 1]
		var steps := clampi(int(from.distance_to(to) / 34.0), 1, 40)
		var out := Vector2(cos(na), sin(na))
		for k in range(1, steps):
			pts.append(from.lerp(to, float(k) / steps) + out * _noise(k * 1.7 + i * 11.3 + tone) * wobble)
	return pts


static func _noise(x: float) -> float:
	return sin(x * 1.31) * 0.6 + sin(x * 2.77 + 1.3) * 0.4
