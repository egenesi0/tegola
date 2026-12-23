extends CanvasLayer
## The scene change (autoload "Curtain"): an ink iris closes over the game, whatever is
## asked for happens in the dark, and the iris opens again on the new scene.

const SHADER: Shader = preload("res://assets/shaders/curtain.gdshader")
const CLOSE_SECONDS := 0.55
const OPEN_SECONDS := 0.8

var busy := false
var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_rect)
	# The first thing anyone sees is the iris opening on the title.
	_set_open(0.0)
	open()


## Closes the iris, calls `in_the_dark`, then opens it again.
func change(in_the_dark: Callable) -> void:
	if busy:
		return
	busy = true
	_rect.visible = true
	var tw := _tween()
	tw.tween_method(_set_open, 1.0, 0.0, CLOSE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	in_the_dark.call()
	open()


func open() -> void:
	busy = true
	_rect.visible = true
	# Give the new scene a moment to build before showing it.
	for i in 4:
		await get_tree().process_frame
	var tw := _tween()
	tw.tween_method(_set_open, 0.0, 1.0, OPEN_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Clicks work again as soon as the page can be read.
	tw.parallel().tween_callback(func() -> void: busy = false).set_delay(OPEN_SECONDS * 0.4)
	await tw.finished
	_rect.visible = false


func _input(_event: InputEvent) -> void:
	# Nothing gets through while the page is dark.
	if busy:
		get_viewport().set_input_as_handled()


func _tween() -> Tween:
	_mat.set_shader_parameter("plain", bool(Settings.get_value("access/reduce_motion")))
	var size := _rect.get_viewport_rect().size
	_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	return create_tween()


func _set_open(amount: float) -> void:
	_mat.set_shader_parameter("open", amount)
