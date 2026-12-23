extends Button
## A row of choices behind one paper field: arrows either side step through them, and so
## do left and right on the keyboard or a controller. A click on either half steps too.

signal stepped(index: int)

const UiKit = preload("res://src/ui/ui_kit.gd")
const INK := Color("#1a1630")

var options: Array = []
var index := 0


func _ready() -> void:
	theme_type_variation = "FieldButton"
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	focus_entered.connect(UiKit.sound.bind("hover"))
	mouse_entered.connect(UiKit.sound.bind("hover"))
	pressed.connect(_on_pressed)


## Shows choice `to` without reporting it.
func select(to: int) -> void:
	index = clampi(to, 0, options.size() - 1)
	text = String(options[index])
	queue_redraw()


func _step(by: int) -> void:
	select(posmod(index + by, options.size()))
	UiKit.sound("press")
	stepped.emit(index)


func _on_pressed() -> void:
	var by_mouse := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_step(-1 if by_mouse and get_local_mouse_position().x < size.x / 2.0 else 1)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event.is_action_pressed("ui_left"):
		_step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		_step(1)
		accept_event()


func _draw() -> void:
	var color := Color(INK, 0.35) if disabled else INK
	var y := size.y / 2.0
	for side in [-1.0, 1.0]:
		var x := 26.0 if side < 0.0 else size.x - 26.0
		draw_polyline(PackedVector2Array([Vector2(x - side * 5, y - 9), Vector2(x + side * 5, y + 0.5), Vector2(x - side * 5, y + 9)]), color, 3.5, true)
