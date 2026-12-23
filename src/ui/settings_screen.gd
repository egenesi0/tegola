extends Control
## Settings: tabs on the left, label and control rows on a sheet of paper on the right.
## On a controller LB and RB turn the pages, and left and right change a value.
## Every change applies and saves immediately through the Settings autoload.

signal back_pressed

const UiKit = preload("res://src/ui/ui_kit.gd")
const Stepper = preload("res://src/ui/stepper.gd")
const PromptBar = preload("res://src/ui/prompt_bar.gd")
const CONTROL_WIDTH := 420.0

## Rows per tab. Types: choice, toggle, slider, key, note.
const SECTIONS := [
	{"name": "Display", "rows": [
		{"type": "choice", "key": "display/window_mode", "label": "Window mode", "options": ["Windowed", "Borderless", "Exclusive"]},
		{"type": "choice", "key": "display/resolution", "label": "Window size", "hint": "Used in windowed mode", "options": []},
		{"type": "choice", "key": "display/quality", "label": "Picture quality", "hint": "Eases off by itself if the game runs slow, except on Sharpest", "options": ["Fast", "Smooth", "Sharpest"]},
		{"type": "choice", "key": "display/pixel_size", "label": "Village size", "hint": "Smaller shows more of the village", "options": ["Small", "Normal", "Large"]},
		{"type": "toggle", "key": "display/shadows", "label": "Shadows"},
		{"type": "toggle", "key": "display/vsync", "label": "V-sync", "hint": "Stops tearing, may add a little input delay"},
		{"type": "choice", "key": "display/max_fps", "label": "Frame-rate limit", "options": ["30", "60", "120", "144", "240", "No limit"]},
		{"type": "toggle", "key": "display/show_fps", "label": "Show frame rate"},
	]},
	{"name": "Village", "rows": [
		{"type": "note", "label": "What the title screen opens with. During a night, a change waits until you go back to the title."},
		{"type": "choice", "key": "world/village", "label": "Village", "options": ["Surprise me", "Terraced borgo", "Piazza", "Harbour", "Pitched roofs", "Festa night"]},
		{"type": "choice", "key": "world/season", "label": "Time of year", "options": ["By the calendar", "Summer", "Spring", "Autumn", "Winter", "Christmas", "Halloween", "Easter"]},
	]},
	{"name": "Sound", "rows": [
		{"type": "slider", "key": "audio/master", "label": "Master volume"},
		{"type": "slider", "key": "audio/music", "label": "Music volume"},
		{"type": "slider", "key": "audio/effects", "label": "Effects volume", "hint": "Wrench, robots, chimes and crickets"},
		{"type": "toggle", "key": "audio/mute_unfocused", "label": "Mute when in the background"},
	]},
	{"name": "Controls", "rows": [
		{"type": "note", "label": "Controller"},
		{"type": "slider", "key": "controls/pad_speed", "label": "Wrench speed"},
		{"type": "toggle", "key": "controls/pad_assist", "label": "Aim help", "hint": "The wrench settles on what is near it"},
		{"type": "toggle", "key": "controls/vibration", "label": "Vibration"},
		{"type": "note", "label": "Mouse and keyboard"},
		{"type": "slider", "key": "controls/pan_speed", "label": "Camera speed", "hint": "For keys, screen edges and the right stick"},
		{"type": "toggle", "key": "controls/edge_scroll", "label": "Move camera at screen edges"},
		{"type": "toggle", "key": "controls/confine_cursor", "label": "Keep the cursor inside the window"},
		{"type": "toggle", "key": "controls/pause_unfocused", "label": "Pause when in the background"},
		{"type": "key", "action": "pan_up"},
		{"type": "key", "action": "pan_down"},
		{"type": "key", "action": "pan_left"},
		{"type": "key", "action": "pan_right"},
		{"type": "key", "action": "pause"},
	]},
	{"name": "Comfort", "rows": [
		{"type": "choice", "key": "access/cursor_size", "label": "Wrench size", "options": ["Small", "Medium", "Large"]},
		{"type": "toggle", "key": "access/tap_to_fix", "label": "Tap to fix", "hint": "Repairs go on without holding the button"},
		{"type": "toggle", "key": "access/reduce_motion", "label": "Reduce motion", "hint": "Calmer camera, still lines and markers"},
		{"type": "toggle", "key": "access/reduce_flashing", "label": "Reduce flashing", "hint": "Robots don't flash white when hit"},
		{"type": "toggle", "key": "access/comic_words", "label": "Comic words", "hint": "BONK! and POP! over the robots"},
		{"type": "toggle", "key": "access/show_tips", "label": "Tips and messages"},
	]},
]

var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _refreshers: Array[Callable] = []
var _listening := ""
var _listening_button: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	# The night village, darkened; the settings themselves sit on a paper card.
	dim.color = Color(UiKit.INK, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 160)
	margin.add_theme_constant_override("margin_top", 96)
	margin.add_theme_constant_override("margin_bottom", 80)
	add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 40)
	margin.add_child(outer)

	var heading := UiKit.night_title("Settings", UiKit.SIZE_HEADING)
	outer.add_child(heading)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 72)
	outer.add_child(body)

	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation", 10)
	body.add_child(nav)
	var group := ButtonGroup.new()
	var pages_holder := PanelContainer.new()
	pages_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(pages_holder)

	for i in SECTIONS.size():
		var section: Dictionary = SECTIONS[i]
		var tab := UiKit.tile_button(section["name"], 300.0)
		tab.toggle_mode = true
		tab.button_group = group
		tab.pressed.connect(_show_page.bind(i))
		nav.add_child(UiKit.course(tab, UiKit.COURSE_OFFSET if i % 2 == 1 else 0))
		_tabs.append(tab)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		# Rows reached with the keyboard or a controller scroll into view.
		scroll.follow_focus = true
		var rows := VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Room on the right so the scrollbar never sits on top of the controls.
		var pad := MarginContainer.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.add_theme_constant_override("margin_right", 28)
		# Focus rings are drawn outside the controls: leave them room.
		for side in ["left", "top", "bottom"]:
			pad.add_theme_constant_override("margin_" + side, 14)
		pad.add_child(rows)
		rows.add_theme_constant_override("separation", 22)
		scroll.add_child(pad)
		for row in section["rows"]:
			rows.add_child(_build_row(row))
		pages_holder.add_child(scroll)
		_pages.append(scroll)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 24)
	outer.add_child(footer)
	var note := HBoxContainer.new()
	note.add_child(PromptBar.new().setup([["tabs", "Pages"], ["leave", "Back"]]))
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(note)
	var reset := Button.new()
	reset.text = "Reset to defaults"
	reset.theme_type_variation = "GhostButton"
	reset.pressed.connect(func() -> void: Settings.reset_all())
	UiKit.add_sounds(reset)
	footer.add_child(reset)
	var back := UiKit.tile_button("Back", 220.0)
	back.pressed.connect(func() -> void: back_pressed.emit())
	footer.add_child(back)

	Settings.changed.connect(func(_key: String) -> void: _refresh_all())
	_show_page(0)
	_refresh_all()


func open() -> void:
	visible = true
	_refresh_all()
	for i in _tabs.size():
		if _tabs[i].button_pressed:
			_tabs[i].grab_focus()


func _show_page(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)


func _refresh_all() -> void:
	for r in _refreshers:
		r.call()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _listening == "" and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		back_pressed.emit()
	elif visible and _listening == "" and event.is_action_pressed("tab_next"):
		_turn_page(1)
	elif visible and _listening == "" and event.is_action_pressed("tab_prev"):
		_turn_page(-1)
	else:
		return
	get_viewport().set_input_as_handled()


func _turn_page(by: int) -> void:
	for i in _tabs.size():
		if _tabs[i].button_pressed:
			var next := posmod(i + by, _tabs.size())
			_show_page(next)
			_tabs[next].grab_focus()
			return


func _input(event: InputEvent) -> void:
	if _listening == "":
		return
	if event is InputEventJoypadButton and event.pressed:
		# Nothing to press on a controller here: put things back as they were.
		_listening = ""
		_refresh_all()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode != KEY_ESCAPE:
		Settings.rebind(_listening, key.physical_keycode)
	_listening = ""
	_listening_button = null
	_refresh_all()
	get_viewport().set_input_as_handled()


# ---------- rows ----------

func _build_row(row: Dictionary) -> Control:
	if row["type"] == "note":
		var note := UiKit.label(row["label"], UiKit.SIZE_SMALL, UiKit.MIST_MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(600, 0)
		if String(row["label"]).length() < 24:
			# A short note is a heading for the rows under it.
			note.add_theme_font_override("font", UiKit.font_bold())
			note.add_theme_font_size_override("font_size", UiKit.SIZE_BODY + 4)
			note.add_theme_color_override("font_color", UiKit.PATCH)
		return note
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 32)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := String(row.get("label", ""))
	if row["type"] == "key":
		title = Settings.REBINDABLE[row["action"]]
	text.add_child(UiKit.label(title))
	var hint := String(row.get("hint", ""))
	if Settings.is_window_locked() and row.get("key", "") in ["display/window_mode", "display/resolution"]:
		hint = "Not available inside the Godot editor"
	if hint != "":
		text.add_child(UiKit.label(hint, UiKit.SIZE_SMALL, UiKit.MIST_MUTED))
	line.add_child(text)
	var holder := HBoxContainer.new()
	holder.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(holder)
	match row["type"]:
		"choice":
			holder.add_child(_choice(row))
		"toggle":
			holder.add_child(_toggle(row["key"]))
		"slider":
			_slider(holder, row["key"])
		"key":
			holder.add_child(_key_button(row["action"]))
	return line


func _choice(row: Dictionary) -> Control:
	var key: String = row["key"]
	var options: Array = row["options"]
	if key == "display/resolution":
		options = []
		for r in Settings.RESOLUTIONS:
			options.append("%d by %d" % [r.x, r.y])
	var stepper = Stepper.new()
	stepper.options = options
	stepper.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	stepper.stepped.connect(_on_choice.bind(key))
	_refreshers.append(_refresh_choice.bind(stepper, key))
	return stepper


func _toggle(key: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(150, 0)
	b.toggled.connect(_on_toggle.bind(b, key))
	UiKit.add_sounds(b)
	_refreshers.append(_refresh_toggle.bind(b, key))
	return b


func _slider(holder: HBoxContainer, key: String) -> void:
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value := UiKit.label("", UiKit.SIZE_BODY)
	value.custom_minimum_size = Vector2(70, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(_on_slider.bind(value, key))
	_refreshers.append(_refresh_slider.bind(s, value, key))
	holder.add_child(s)
	holder.add_child(value)


func _key_button(action: String) -> Button:
	var b := Button.new()
	b.theme_type_variation = "FieldButton"
	b.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	b.pressed.connect(_listen.bind(action, b))
	UiKit.add_sounds(b)
	_refreshers.append(_refresh_key.bind(b, action))
	return b


# ---------- row callbacks ----------

func _on_choice(index: int, key: String) -> void:
	Settings.set_value(key, index)


func _refresh_choice(ob: Button, key: String) -> void:
	ob.select(int(Settings.get_value(key)))
	if key == "display/window_mode":
		ob.disabled = Settings.is_window_locked()
	elif key == "display/resolution":
		ob.disabled = Settings.is_window_locked() or int(Settings.get_value("display/window_mode")) != 0


func _on_toggle(on: bool, b: Button, key: String) -> void:
	b.text = "On" if on else "Off"
	if bool(Settings.get_value(key)) != on:
		Settings.set_value(key, on)


func _refresh_toggle(b: Button, key: String) -> void:
	var on := bool(Settings.get_value(key))
	b.set_pressed_no_signal(on)
	b.text = "On" if on else "Off"


func _on_slider(v: float, value: Label, key: String) -> void:
	value.text = str(int(v))
	if int(Settings.get_value(key)) != int(v):
		Settings.set_value(key, int(v))


func _refresh_slider(s: HSlider, value: Label, key: String) -> void:
	s.set_value_no_signal(float(Settings.get_value(key)))
	value.text = str(int(Settings.get_value(key)))


func _listen(action: String, b: Button) -> void:
	_refresh_all()
	_listening = action
	_listening_button = b
	b.text = "Press a key (Esc to cancel)"


func _refresh_key(b: Button, action: String) -> void:
	if _listening != action:
		b.text = Settings.key_name(action)
