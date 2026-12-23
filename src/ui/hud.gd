extends CanvasLayer
## What the player sees over the village while playing (laid out at 1920x1080): a paper
## note with scraps, roofs and robots, button prompts, first-night notes, short messages,
## comic words, arrows to roofs out of view, and the tag beside the wrench that says what
## a click or hold will do.

signal pause_pressed

const UiKit = preload("res://src/ui/ui_kit.gd")
const Glyph = preload("res://src/ui/glyph.gd")
const PromptBar = preload("res://src/ui/prompt_bar.gd")
const Pips = preload("res://src/ui/pips.gd")
const Shout = preload("res://src/ui/shout.gd")
const EdgeArrows = preload("res://src/ui/edge_arrows.gd")
const InkBar = preload("res://src/ui/ink_bar.gd")
## With more roofs than this the note counts in words instead of tiles.
const MOST_TILES := 14
const SIZE_NOTE := 24
const CONTROLS_SECONDS := 9.0

var _root: Control
var _gems
var _scraps: Label
var _tiles
var _roofs: Label
var _robots: Label
var _fps: Label
var _pause: Button
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _controls: PanelContainer
var _controls_tween: Tween
var _guide: PanelContainer
var _guide_row: HBoxContainer
var _guide_glyph
var _guide_label: Label
var _arrows
var _tag: PanelContainer
var _tag_label: Label
var _tag_bar


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme()
	add_child(_root)
	_arrows = EdgeArrows.new()
	_arrows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_arrows)
	_build_note()
	_build_corner()
	_build_toast()
	_build_bottom()
	_build_tag()
	Settings.changed.connect(_on_setting_changed)
	InputDevice.changed.connect(_on_device_changed)
	_on_setting_changed("*")
	_on_device_changed()
	visible = false


## Refreshes the note: scraps in the pocket, roofs fixed and still broken, robots bonked.
func set_stats(scraps: int, fix_cost: int, fixed: int, broken: int, bonked: int) -> void:
	_gems.show_count(mini(scraps, fix_cost), fix_cost)
	_scraps.text = str(scraps)
	_scraps.add_theme_color_override("font_color", UiKit.SCRAP if scraps >= fix_cost else UiKit.MIST_MUTED)
	var total := fixed + broken
	_tiles.visible = total <= MOST_TILES
	_tiles.show_count(fixed, mini(total, MOST_TILES))
	_roofs.text = "All fixed" if broken == 0 else "%d to fix" % broken
	_robots.text = "%d bonked" % bonked


## A short message near the top that fades away. Off when tips are turned off.
func toast(text: String) -> void:
	if not Settings.get_value("access/show_tips"):
		return
	_toast_label.text = text
	_toast.reset_size()
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)


## A comic word at `at` (screen px).
func shout(at: Vector2, text: String, color: Color) -> void:
	if not Settings.get_value("access/comic_words"):
		return
	var word = Shout.new()
	_root.add_child(word)
	word.say(text, color, at)


## Points at broken roofs that are off the screen.
func point_to(spots: Array) -> void:
	_arrows.point_to(spots)


## Shows which button does what for a few seconds.
func show_controls() -> void:
	if not Settings.get_value("access/show_tips"):
		return
	if _controls_tween:
		_controls_tween.kill()
	_controls.modulate.a = 1.0
	_controls_tween = create_tween()
	_controls.reset_size()
	_controls_tween.tween_interval(CONTROLS_SECONDS)
	_controls_tween.tween_property(_controls, "modulate:a", 0.0, 0.8)


## The first night's note: a button and the one thing to do next.
func show_guide(action: String, text: String) -> void:
	_guide_glyph.show_action(action)
	_guide_label.text = text
	_guide.visible = true
	_guide.reset_size()
	if Settings.get_value("access/reduce_motion"):
		return
	_guide.modulate.a = 0.0
	_guide.pivot_offset = _guide.size / 2.0
	_guide.rotation_degrees = 3.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_guide, "modulate:a", 1.0, 0.2)
	tw.tween_property(_guide, "rotation_degrees", 0.0, 0.35)


func hide_guide() -> void:
	_guide.visible = false


## Shows the tag beside the wrench. progress < 0 hides the bar; warn tints it amber.
func show_tag(at: Vector2, text: String, progress: float = -1.0, warn: bool = false) -> void:
	_tag.visible = true
	_tag_label.text = text
	_tag_label.add_theme_color_override("font_color", UiKit.AMBER if warn else UiKit.MIST)
	_tag_bar.visible = progress > 0.0
	_tag_bar.value = progress
	_tag.reset_size()
	# Below-right of the wrench, kept on screen.
	var view := _root.get_viewport_rect().size
	var pos := at + Vector2(44, 34)
	pos.x = minf(pos.x, view.x - _tag.size.x - 16)
	pos.y = minf(pos.y, view.y - _tag.size.y - 16)
	_tag.position = pos


func hide_tag() -> void:
	if _tag:
		_tag.visible = false


func _process(_delta: float) -> void:
	if _fps.visible:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func _on_setting_changed(_key: String) -> void:
	_fps.visible = bool(Settings.get_value("display/show_fps"))


## The Pause button is for the mouse; a controller has its own.
func _on_device_changed() -> void:
	_pause.visible = not InputDevice.using_pad


## A smaller paper card than the menus use.
func _paper(margin: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiKit.paper_card(UiKit.SLATE, 0, Vector2(4, 5))
	box.content_margin_left = margin.x
	box.content_margin_right = margin.x
	box.content_margin_top = margin.y
	box.content_margin_bottom = margin.y + 4
	panel.add_theme_stylebox_override("panel", box)
	return panel


func _build_note() -> void:
	var panel := _paper(Vector2(28, 18))
	panel.position = Vector2(48, 40)
	_root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var pocket := _row(box)
	_gems = Pips.new().setup("gem", Vector2(34, 44))
	pocket.add_child(_gems)
	_scraps = UiKit.label("0", UiKit.BOLD_FROM)
	pocket.add_child(_scraps)
	var word := UiKit.label("scraps", SIZE_NOTE, UiKit.MIST_MUTED)
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pocket.add_child(word)

	var roofs := _row(box)
	_tiles = Pips.new().setup("tile", Vector2(27, 32))
	roofs.add_child(_tiles)
	_roofs = UiKit.label("", SIZE_NOTE)
	roofs.add_child(_roofs)

	var bots := _row(box)
	var face = Pips.new().setup("robot", Vector2(34, 36))
	bots.add_child(face)
	face.show_count(1, 1)
	_robots = UiKit.label("", SIZE_NOTE)
	bots.add_child(_robots)


func _row(into: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	into.add_child(row)
	return row


func _build_corner() -> void:
	var corner := VBoxContainer.new()
	corner.add_theme_constant_override("separation", 12)
	_pause = UiKit.tile_button("Pause", 170.0)
	_pause.add_theme_font_size_override("font_size", 30)
	_pause.focus_mode = Control.FOCUS_NONE
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	corner.add_child(_pause)
	_fps = UiKit.night_title("", UiKit.SIZE_SMALL)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	corner.add_child(_fps)
	_root.add_child(corner)
	# Top-right corner, 48 px in from the right and 40 px down.
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_left = -48
	corner.offset_right = -48
	corner.offset_top = 40


func _build_toast() -> void:
	_toast = _paper(Vector2(34, 12))
	_toast_label = UiKit.label("", 30)
	_toast_label.add_theme_font_override("font", UiKit.font_semibold())
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_child(_toast_label)
	_root.add_child(_toast)
	# Centred horizontally, 56 px from the top; grows both ways as the text changes.
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 56)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.modulate.a = 0.0


func _build_bottom() -> void:
	_controls = _paper(Vector2(30, 10))
	_controls.add_child(PromptBar.new().setup([["fix", "Bonk, hold to fix"], ["hop", "Next target"], ["look", "Look around"], ["zoom", "Zoom"], ["pause", "Pause"]], false, 36.0))
	_root.add_child(_controls)
	_controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 48)
	_controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_controls.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_controls.modulate.a = 0.0

	_guide = _paper(Vector2(36, 16))
	_guide_row = HBoxContainer.new()
	_guide_row.add_theme_constant_override("separation", 20)
	_guide.add_child(_guide_row)
	_guide_glyph = Glyph.new().setup("fix", 58.0)
	_guide_row.add_child(_guide_glyph)
	_guide_label = UiKit.label("", 34)
	_guide_label.add_theme_font_override("font", UiKit.font_semibold())
	_guide_row.add_child(_guide_label)
	_root.add_child(_guide)
	_guide.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 64)
	_guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_guide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_guide.visible = false


func _build_tag() -> void:
	_tag = _paper(Vector2(18, 8))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_tag.add_child(box)
	_tag_label = UiKit.label("", 22)
	box.add_child(_tag_label)
	_tag_bar = InkBar.new()
	_tag_bar.custom_minimum_size = Vector2(170, 18)
	box.add_child(_tag_bar)
	_root.add_child(_tag)
	_tag.visible = false
