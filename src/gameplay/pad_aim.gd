extends RefCounted
## The wrench on a controller. The left stick slides it over the screen; near something
## to hit it slows down, and when the stick is let go it settles on that thing and stays
## with it, even if it walks. Pushing on past the middle of the screen moves the camera.
## The D-pad hops straight to the next thing in that direction, on screen or not.

## Part of the screen (each side) the wrench stays out of; the camera moves instead.
const INSET := Vector2(0.2, 0.22)
## How much the wrench slows over a target.
const FRICTION := 0.5
## Reach of the settling, as a multiple of the target's pick radius.
const REACH := 1.7

var position := Vector2(960, 540)
var _hop_to = null
var _hop_time := 0.0


## Moves the wrench. `targets` is an Array of {node, at, radius} in screen px; `speed` is
## in px per second. Returns how far the camera should travel this frame, in screen px.
func update(delta: float, stick: Vector2, speed: float, targets: Array, view: Vector2, assist: bool) -> Vector2:
	var near = _nearest(targets)
	var wanted := position
	if stick.length() > 0.01:
		_hop_to = null
		var step := stick.limit_length(1.0) * pow(minf(stick.length(), 1.0), 0.7) * speed * delta
		if assist and near != null:
			step *= FRICTION
		wanted += step
	elif _hop_to != null:
		var hop = _find(targets, _hop_to)
		_hop_time -= delta
		if hop == null or _hop_time <= 0.0:
			_hop_to = null
		else:
			wanted = position.lerp(hop["at"], 1.0 - exp(-13.0 * delta))
	elif assist and near != null:
		wanted = position.lerp(near["at"], 1.0 - exp(-11.0 * delta))
	var low := view * INSET
	var high := view - low
	position = wanted.clamp(low, high)
	return wanted - position


## Hops to the nearest target in `direction` (screen axes). Returns false if none is there.
func hop(direction: Vector2, targets: Array) -> bool:
	var best = null
	var best_score := INF
	var here := position
	if _hop_to != null:
		var going = _find(targets, _hop_to)
		if going != null:
			here = going["at"]
	for t in targets:
		var to: Vector2 = t["at"] - here
		var dist := to.length()
		if dist < 30.0:
			continue
		var along := to.normalized().dot(direction)
		if along < 0.4:
			continue
		# Prefer what is close, and what is straight ahead.
		var score := dist / (along * along)
		if score < best_score:
			best_score = score
			best = t
	if best == null:
		return false
	_hop_to = best["node"]
	_hop_time = 1.6
	return true


func _nearest(targets: Array):
	var best = null
	var best_d := INF
	for t in targets:
		var d: float = position.distance_to(t["at"])
		if d < float(t["radius"]) * REACH and d < best_d:
			best_d = d
			best = t
	return best


func _find(targets: Array, node):
	for t in targets:
		if is_same(t["node"], node):
			return t
	return null
