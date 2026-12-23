extends Control
## Pause menu: the same paper buttons as the title screen, over a darkened village.

signal resume_pressed
signal next_pressed
signal settings_pressed
signal title_pressed
signal quit_pressed

const UiKit = preload("res://src/ui/ui_kit.gd")
const PromptBar = preload("res://src/ui/prompt_bar.gd")

var _resume: Button
## Only there once the village has been put to sleep.
var _next: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	var dim := ColorRect.new()
	dim.color = Color(UiKit.INK, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	add_child(UiKit.left_scrim(0.35, 0.5, 0.3, UiKit.INK))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 160)
	add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 26)
	margin.add_child(column)
	var title := UiKit.night_title("Paused", 96)
	column.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 36)
	column.add_child(gap)

	_resume = UiKit.tile_button("Resume")
	_resume.pressed.connect(func() -> void: resume_pressed.emit())
	column.add_child(UiKit.course(_resume, 0))
	var next := UiKit.tile_button("Next village")
	next.pressed.connect(func() -> void: next_pressed.emit())
	_next = UiKit.course(next, 0)
	column.add_child(_next)
	var settings := UiKit.tile_button("Settings")
	settings.pressed.connect(func() -> void: settings_pressed.emit())
	column.add_child(UiKit.course(settings, UiKit.COURSE_OFFSET))
	var title_btn := UiKit.tile_button("Back to title")
	title_btn.pressed.connect(func() -> void: title_pressed.emit())
	column.add_child(UiKit.course(title_btn, 0))
	var quit := UiKit.tile_button("Quit")
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	column.add_child(UiKit.course(quit, UiKit.COURSE_OFFSET))

	var prompts = PromptBar.new().setup([["choose", "Choose"], ["leave", "Resume"]])
	add_child(prompts)
	prompts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 48)
	prompts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	prompts.grow_vertical = Control.GROW_DIRECTION_BEGIN


## `can_move_on` adds the way to the next village.
func open(can_move_on: bool = false) -> void:
	visible = true
	_next.visible = can_move_on
	_resume.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		resume_pressed.emit()
		get_viewport().set_input_as_handled()
