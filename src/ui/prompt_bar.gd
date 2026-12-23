extends HBoxContainer
## A row of button prompts ("[A] Fix   [Start] Pause"), each a drawn glyph and a word.
## Prompts that mean nothing on the device in use disappear by themselves.

const UiKit = preload("res://src/ui/ui_kit.gd")
const Glyph = preload("res://src/ui/glyph.gd")

var _pairs: Array = []


## `prompts` is [[action, words], ...]; see Glyph.LOOKS for the actions.
## `on_night` sets cream words with an ink shadow, for prompts outside a paper card.
func setup(prompts: Array, on_night: bool = true, tall: float = 40.0) -> Control:
	add_theme_constant_override("separation", 34)
	mouse_filter = MOUSE_FILTER_IGNORE
	for p in prompts:
		var pair := HBoxContainer.new()
		pair.mouse_filter = MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 12)
		var glyph = Glyph.new().setup(p[0], tall)
		pair.add_child(glyph)
		var words := UiKit.night_title(p[1], UiKit.SIZE_BODY) if on_night else UiKit.label(p[1], UiKit.SIZE_BODY)
		words.mouse_filter = MOUSE_FILTER_IGNORE
		pair.add_child(words)
		add_child(pair)
		_pairs.append([pair, glyph])
	return self


func _ready() -> void:
	InputDevice.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	for p in _pairs:
		p[0].visible = p[1].exists()
