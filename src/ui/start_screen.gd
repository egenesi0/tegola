extends Control
## Title screen over the live village: the name in cream ink and three paper
## buttons, set straight on the night (the canvas mockup).

signal play_pressed
signal settings_pressed
signal quit_pressed

const UiKit = preload("res://src/ui/ui_kit.gd")
const PromptBar = preload("res://src/ui/prompt_bar.gd")

var _title: Label
var _place: Label
var _play: Button
var _tiles: VBoxContainer
var _played_intro := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	# No paper sheet here: the title and buttons sit straight on the night village,
	# as in the canvas mockup. A faint navy shade keeps the small text readable.
	add_child(UiKit.left_scrim(0.35, 0.5, 0.3, UiKit.INK))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 160)
	margin.add_theme_constant_override("margin_bottom", 48)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	margin.add_child(column)

	_title = UiKit.night_title("Tegola", UiKit.SIZE_TITLE)
	column.add_child(_title)
	var tagline := UiKit.night_title("A quiet night of fixing roofs\nand bonking robots.", 30)
	column.add_child(tagline)
	_place = UiKit.night_title("", UiKit.SIZE_SMALL + 4)
	_place.add_theme_color_override("font_color", UiKit.PATCH_LIGHT)
	column.add_child(_place)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 64)
	column.add_child(gap)

	var tiles := VBoxContainer.new()
	_tiles = tiles
	tiles.add_theme_constant_override("separation", 26)
	column.add_child(tiles)
	_play = UiKit.tile_button("Play")
	_play.pressed.connect(func() -> void: play_pressed.emit())
	tiles.add_child(UiKit.course(_play, 0))
	var settings := UiKit.tile_button("Settings")
	settings.pressed.connect(func() -> void: settings_pressed.emit())
	tiles.add_child(UiKit.course(settings, UiKit.COURSE_OFFSET))
	var quit := UiKit.tile_button("Quit")
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	tiles.add_child(UiKit.course(quit, 0))

	var small := "Version %s" % ProjectSettings.get_setting("application/config/version", "dev")
	var nights: int = Progress.totals["nights"]
	if nights > 0:
		small = "%d quiet %s · %d roofs fixed · %s" % [nights, "night" if nights == 1 else "nights", Progress.totals["roofs"], small]
	var version := UiKit.night_title(small, UiKit.SIZE_SMALL)
	add_child(version)
	# Bottom-left corner, lined up with the column: 160 px in, 40 px up.
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 40)
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_left = 160
	version.offset_right = 160 + version.get_combined_minimum_size().x

	var prompts = PromptBar.new().setup([["choose", "Choose"]])
	add_child(prompts)
	prompts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 48)
	prompts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	prompts.grow_vertical = Control.GROW_DIRECTION_BEGIN


## Which village and season this run shows, under the tagline.
func set_place(text: String) -> void:
	_place.text = text


func open() -> void:
	visible = true
	_play.grab_focus()
	if not _played_intro:
		_played_intro = true
		_drop_title_in()
		UiKit.deal_in(_tiles, 0.45)


## The one orchestrated moment: the title lands like a tile.
func _drop_title_in() -> void:
	if Settings.get_value("access/reduce_motion"):
		return
	_title.modulate.a = 0.0
	await get_tree().process_frame
	var rest := _title.position
	_title.position = rest - Vector2(0, 56)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_title, "position", rest, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title, "modulate:a", 1.0, 0.2)
