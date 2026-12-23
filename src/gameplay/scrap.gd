extends Node3D
## One scrap: a glowing purple bit that pops out of a robot or crate, lands,
## and bobs until the wrench sweeps over it. Repairs use scraps up.

const PixelArt = preload("res://src/world/pixel_art.gd")
const COLOR := Color("#c58cff")
const CORE := Color("#f0dcff")

## True once picked up (it is about to free itself).
var collected := false

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight := 0.0
var _time := 0.0
var _gem: Node3D


## Add to the tree first, then call launch(): it arcs from `from` and lands at `to`.
func launch(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to
	position = from
	_time = randf() * TAU
	_gem = Node3D.new()
	add_child(_gem)
	var outer := PixelArt.gem(0.23, 0.56, PixelArt.glow(COLOR), Vector3.ZERO, 0.05)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gem.add_child(outer)
	# The lit facet: a smaller, paler gem riding on the upper half.
	var core := PixelArt.gem(0.14, 0.34, PixelArt.glow(CORE), Vector3(0, 0.12, 0.05), 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gem.add_child(core)
	add_child(PixelArt.halo(0.8, COLOR))


## Called when the wrench sweeps over it: a little hop up, then gone.
func collect() -> void:
	if collected:
		return
	collected = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", position + Vector3(0, 1.4, 0), 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.25).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)


## Where the scrap sits now, for picking with the pointer.
func is_ready() -> bool:
	return not collected and _flight >= 1.0


func _process(delta: float) -> void:
	if collected:
		return
	_time += delta
	if _flight < 1.0:
		_flight = minf(1.0, _flight + delta * 2.2)
		position = _from.lerp(_to, _flight) + Vector3(0, sin(_flight * PI) * 1.2, 0)
		return
	var bob := 0.0 if Settings.get_value("access/reduce_motion") else sin(_time * 2.5) * 0.08
	position = _to + Vector3(0, 0.34 + bob, 0)
	_gem.rotation.y += delta * 1.5
