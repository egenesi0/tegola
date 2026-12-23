extends CanvasLayer
## The player is the wrench: a small ink-drawn wrench that replaces the mouse
## pointer in game and is what a controller's stick moves. Its jaw sits on the point
## it was placed at; it tilts over a target and swings on a click.

## The wrench is drawn in "sprite units" (a 16 x 16 box, the old pixel grid), then
## scaled by the cursor size setting: a cream head with an open jaw, a terracotta
## handle, all with a wobbly ink outline.
const INK := Color("#1a1630")
const HEAD_FILL := Color("#efe0c2")
const HANDLE_FILL := Color("#c8674a")
const HANDLE_FROM := Vector2(6.2, 6.0)
const HANDLE_TO := Vector2(13.4, 13.2)


## Drawn at screen size (not scaled as a node), so the antialiased edges stay one
## screen pixel wide and the wrench looks crisp at every cursor size.
class WrenchDrawing extends Node2D:
	var units := 4.0:
		set(v):
			units = v
			queue_redraw()

	func _p(v: Vector2) -> Vector2:
		return v * units

	func _draw() -> void:
		var u := units
		var head := Vector2(4.6, 4.0)
		# ink first, a little wider, so it reads as an outline
		draw_line(_p(HANDLE_FROM), _p(HANDLE_TO), INK, 3.6 * u, true)
		draw_circle(_p(HANDLE_TO), 1.8 * u, INK, true, -1.0, true)
		draw_circle(_p(head), 3.4 * u, INK, true, -1.0, true)
		# fills
		draw_line(_p(HANDLE_FROM), _p(HANDLE_TO), HANDLE_FILL, 2.0 * u, true)
		draw_circle(_p(HANDLE_TO), 1.0 * u, HANDLE_FILL, true, -1.0, true)
		draw_circle(_p(head), 2.5 * u, HEAD_FILL, true, -1.0, true)
		# the open jaw, cut in ink toward the upper left
		draw_line(_p(head), _p(head + Vector2(-2.6, -2.2)), INK, 1.5 * u, true)
		# a loose hatch on the handle, like the shadows in the village
		for t in [0.35, 0.55, 0.75]:
			var p: Vector2 = HANDLE_FROM.lerp(HANDLE_TO, t)
			draw_line(_p(p + Vector2(-0.6, 0.6)), _p(p + Vector2(0.6, -0.6)), INK, maxf(0.35 * u, 1.2), true)


const GRIP := Vector2(12.5, 13.5)
const HEAD := Vector2(4.5, 3.5)
const REST_ANGLE := 0.0
const AIM_ANGLE := -0.3

var _pivot: Node2D
var _sprite: WrenchDrawing
var _in_game := false
var _hovering := false
var _swing_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_pivot = Node2D.new()
	add_child(_pivot)
	_sprite = WrenchDrawing.new()
	_pivot.add_child(_sprite)
	_pivot.rotation = REST_ANGLE
	_apply_size()
	Settings.changed.connect(_on_setting_changed)
	InputDevice.changed.connect(func() -> void: set_game_mode(_in_game))
	set_game_mode(false)


## In game the wrench replaces the pointer; in menus the normal pointer is back, unless
## a controller is being used.
func set_game_mode(on: bool) -> void:
	_in_game = on
	_pivot.visible = on
	var confine: bool = Settings.get_value("controls/confine_cursor")
	if on or InputDevice.using_pad:
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if confine else Input.MOUSE_MODE_HIDDEN
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED if confine else Input.MOUSE_MODE_VISIBLE


## Brightens and raises the wrench while it is over something to hit.
func set_hovering(on: bool) -> void:
	if on == _hovering:
		return
	_hovering = on
	_sprite.modulate = Color(1.15, 1.15, 1.0) if on else Color.WHITE
	if _swing_tween == null or not _swing_tween.is_running():
		_pivot.rotation = AIM_ANGLE if on else REST_ANGLE


func swing() -> void:
	var rest := AIM_ANGLE if _hovering else REST_ANGLE
	if _swing_tween:
		_swing_tween.kill()
	_swing_tween = create_tween()
	if Settings.get_value("access/reduce_motion"):
		_swing_tween.tween_property(_pivot, "rotation", rest + 0.3, 0.05)
		_swing_tween.tween_property(_pivot, "rotation", rest, 0.08)
		return
	_swing_tween.tween_property(_pivot, "rotation", rest - 0.5, 0.06)
	_swing_tween.tween_property(_pivot, "rotation", rest + 0.9, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swing_tween.tween_property(_pivot, "rotation", rest, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Puts the wrench's jaw at a point of the screen.
func place(at: Vector2) -> void:
	_pivot.position = at - (HEAD - GRIP) * _scale()


func _scale() -> float:
	return Settings.CURSOR_SCALES[int(Settings.get_value("access/cursor_size"))]


func _apply_size() -> void:
	var s := _scale()
	_sprite.units = s
	_sprite.position = -GRIP * s


func _on_setting_changed(key: String) -> void:
	if key == "access/cursor_size" or key == "*":
		_apply_size()
	if key == "controls/confine_cursor" or key == "*":
		set_game_mode(_in_game)
