extends Node
## Player settings (autoload "Settings"): display, sound, controls and accessibility.
## Values are saved to user://settings.cfg as soon as they change, and applied live.

signal changed(key: String)

const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const FPS_CAPS: Array[int] = [30, 60, 120, 144, 240, 0]
## How close the camera sits ("Village size"): screen pixels per old game-view pixel.
const PIXEL_SIZES: Array[int] = [3, 4, 6]
## Picture quality: share of the window's pixels the village is drawn with, and the
## edge smoothing (Viewport.MSAA_*).
const QUALITY_SCALES: Array[float] = [0.7, 1.0, 1.0]
const QUALITY_MSAA: Array[int] = [Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
## Most village pixels per 1080p pixel: a 4K window is drawn at 1440p and scaled up,
## which ink lines survive well, unless the player asks for "Sharpest".
const QUALITY_MOST: Array[float] = [1.0, 1.34, 3.0]
## How softly the moonlight's shadows are blurred, and pixels across their shadow map.
const QUALITY_SHADOWS: Array[int] = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW]
const QUALITY_SHADOW_SIZES: Array[int] = [2048, 4096, 4096]
const CURSOR_SCALES: Array[float] = [3.0, 4.0, 6.0]
const DEFAULTS := {
	"display/window_mode": 0,
	"display/resolution": 2,
	"display/pixel_size": 1,
	"display/quality": 1,
	"display/vsync": true,
	"display/max_fps": 1,
	"display/shadows": true,
	"display/show_fps": false,
	"audio/master": 80,
	"audio/music": 60,
	"audio/effects": 80,
	"audio/mute_unfocused": true,
	"controls/pan_speed": 50,
	"controls/pad_speed": 50,
	"controls/pad_assist": true,
	"controls/vibration": true,
	"controls/edge_scroll": true,
	"controls/confine_cursor": false,
	"controls/pause_unfocused": true,
	"access/cursor_size": 1,
	"access/reduce_motion": false,
	"access/reduce_flashing": false,
	"access/tap_to_fix": false,
	"access/comic_words": true,
	"access/show_tips": true,
	"world/village": 0,
	"world/season": 0,
}
## Keyboard actions the player may rebind, with their names in the settings screen.
const REBINDABLE := {
	"pan_up": "Move camera up",
	"pan_down": "Move camera down",
	"pan_left": "Move camera left",
	"pan_right": "Move camera right",
	"pause": "Pause",
}

## Where it is saved; the tests point it somewhere else.
var path := "user://settings.cfg"
var _values: Dictionary = {}
## Every keyboard event each rebindable action starts with (letters and arrows).
var _default_keys: Dictionary = {}
var _in_background := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("Effects")
	for action in REBINDABLE:
		_default_keys[action] = InputMap.action_get_events(action).filter(func(ev: InputEvent) -> bool: return ev is InputEventKey)
	_values = DEFAULTS.duplicate()
	_load()
	for key in _values:
		_apply(key)


func get_value(key: String) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


## Changes one setting, applies it right away and saves.
func set_value(key: String, value: Variant) -> void:
	_values[key] = value
	_apply(key)
	_save()
	changed.emit(key)


## Puts every setting and key binding back to its default.
func reset_all() -> void:
	_values = DEFAULTS.duplicate()
	for action in REBINDABLE:
		_clear_keys(action)
		for ev in _default_keys[action]:
			InputMap.action_add_event(action, ev)
	for key in _values:
		_apply(key)
	_save()
	changed.emit("*")


## Physical keycode of the first keyboard binding of `action` (0 if none).
func key_for(action: String) -> int:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return ev.physical_keycode
	return 0


## Readable name of the key bound to `action`, using the player's keyboard layout.
func key_name(action: String) -> String:
	var code := key_for(action)
	if code == 0:
		return "Not set"
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(code)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(code))


func rebind(action: String, physical_keycode: int) -> void:
	_set_key(action, physical_keycode)
	_values["keys/" + action] = physical_keycode
	_save()
	changed.emit("keys/" + action)


## Replaces the first key of an action; the arrow keys, its second binding, stay.
func _set_key(action: String, physical_keycode: int) -> void:
	if not REBINDABLE.has(action):
		return
	_clear_keys(action)
	var key := InputEventKey.new()
	key.physical_keycode = physical_keycode as Key
	InputMap.action_add_event(action, key)
	for ev in _default_keys[action].slice(1):
		if ev.physical_keycode != physical_keycode:
			InputMap.action_add_event(action, ev)


func _clear_keys(action: String) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_in_background = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_in_background = false
	else:
		return
	# Coming back must not unmute a master volume the player set to zero.
	_set_volume("Master", int(get_value("audio/master")))


func _apply(key: String) -> void:
	if key.begins_with("keys/"):
		_set_key(key.trim_prefix("keys/"), int(_values[key]))
		return
	match key:
		"display/window_mode", "display/resolution":
			_apply_window()
		"display/vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if get_value(key) else DisplayServer.VSYNC_DISABLED)
		"display/max_fps":
			Engine.max_fps = FPS_CAPS[int(get_value(key))]
		"audio/master":
			_set_volume("Master", int(get_value(key)))
		"audio/music":
			_set_volume("Music", int(get_value(key)))
		"audio/effects":
			_set_volume("Effects", int(get_value(key)))


## True when the game runs inside the Godot editor's embedded game window,
## which can't be moved, resized or made fullscreen (BUG-0001).
func is_window_locked() -> bool:
	return Engine.is_embedded_in_editor()


func _apply_window() -> void:
	if is_window_locked():
		return
	match int(get_value("display/window_mode")):
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var window := get_window()
			var screen := DisplayServer.screen_get_usable_rect(window.current_screen).size
			var wanted: Vector2i = RESOLUTIONS[int(get_value("display/resolution"))]
			window.size = Vector2i(mini(wanted.x, screen.x), mini(wanted.y, screen.y))
			window.move_to_center()


func _set_volume(bus: String, percent: int) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(percent / 100.0, 0.0001)))
	var away: bool = bus == "Master" and _in_background and bool(get_value("audio/mute_unfocused"))
	AudioServer.set_bus_mute(idx, percent <= 0 or away)


func _ensure_bus(bus: String) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus)
	AudioServer.set_bus_send(idx, "Master")


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for section in cfg.get_sections():
		for k in cfg.get_section_keys(section):
			var key := "%s/%s" % [section, k]
			if DEFAULTS.has(key) or section == "keys":
				_values[key] = cfg.get_value(section, k)


func _save() -> void:
	var cfg := ConfigFile.new()
	for key in _values:
		var parts: PackedStringArray = String(key).split("/", true, 1)
		cfg.set_value(parts[0], parts[1], _values[key])
	cfg.save(path)
