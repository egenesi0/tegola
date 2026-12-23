extends Node3D
## A broken roof (a hot-spot): a ragged hole with the beams showing, rimmed in yellow
## that flashes until it is fixed, broken tiles around it and a bobbing marker above.
## Fixing it means holding the wrench on it, which uses up scraps.
## Add it to the tree first, then call setup().

const PixelArt = preload("res://src/world/pixel_art.gd")
const Look = preload("res://src/world/look.gd")

var building = null
## Repair progress from 0 to 1 while the wrench is held on it.
var progress := 0.0
## The spot this hole takes on its roof; the patch that replaces it keeps it for a while.
var occupancy: Dictionary = {}

var _marker: Node3D
var _gap: Node3D
var _time := 0.0


func setup(b, at: Vector3) -> void:
	building = b
	position = at
	occupancy = {"x": at.x, "z": at.z, "r": 1.2, "deco": false}
	b.occupied.append(occupancy)
	_time = randf() * TAU

	_gap = Node3D.new()
	add_child(_gap)
	var ragged := PackedVector2Array()
	for k in 11:
		var a := k * TAU / 11.0
		var r := randf_range(0.62, 0.74) if k % 2 == 0 else randf_range(0.46, 0.56)
		ragged.append(Vector2(cos(a), sin(a)) * r)
	var inner := PackedVector2Array()
	for p in ragged:
		inner.append(p * 0.76)
	_gap.add_child(_quiet(PixelArt.slab(ragged, 0.03, PixelArt.hotspot_material(), Vector3.ZERO, 0.045)))
	_gap.add_child(_quiet(PixelArt.slab(inner, 0.036, PixelArt.glow(Color("#1f1a36")), Vector3.ZERO, 0.0)))
	for x in [-0.17, 0.17]:
		_gap.add_child(_quiet(PixelArt.box(Vector3(0.09, 0.02, 0.72), PixelArt.glow(Color("#7a5238")), Vector3(x, 0.036, 0), 0.0)))
	var slate := PixelArt.toon(Look.c("slate"))
	for k in 4:
		var a := k * 1.6 + randf() * 0.7
		var frag := PixelArt.box(Vector3(0.34, 0.07, 0.26), slate, Vector3(cos(a) * 0.86, 0.06, sin(a) * 0.86), 0.035)
		frag.rotation = Vector3(randf_range(-0.35, 0.35), randf() * 3.0, randf_range(-0.35, 0.35))
		_gap.add_child(frag)
	_marker = Node3D.new()
	_marker.add_child(_quiet(PixelArt.gem(0.3, 0.72, PixelArt.hotspot_material(true), Vector3.ZERO, 0.055)))
	add_child(_marker)

	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _quiet(node: MeshInstance3D) -> MeshInstance3D:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _process(delta: float) -> void:
	_time += delta
	var still: bool = Settings.get_value("access/reduce_motion")
	if not still:
		_marker.rotation.y += delta * 2.0
	_marker.position.y = 1.5 if still else 1.5 + sin(_time * 3.0) * 0.14
	# The marker shrinks as the repair fills up; the hole trembles harder near the end.
	_marker.scale = Vector3.ONE * (1.0 - progress * 0.7)
	var shake := 0.0 if progress <= 0.0 or still else sin(_time * 70.0) * 0.03 * (0.5 + progress)
	_gap.position.x = shake
	_gap.scale = Vector3.ONE * (1.0 - progress * 0.18)
