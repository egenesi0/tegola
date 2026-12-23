extends Node
## What the player is holding right now (autoload "InputDevice"): mouse and keyboard, or
## a controller. The game switches the moment the other one is touched, and every button
## prompt follows. Also the one place that makes the controller rumble.

## The player switched between mouse and controller, or to another kind of controller.
signal changed
## The controller in use was unplugged or ran out of battery.
signal pad_lost

const XBOX := "xbox"
const PLAYSTATION := "playstation"
const NINTENDO := "nintendo"
## Stick travel that counts as "the player picked up the controller".
const WAKE := 0.45
## Mouse travel (px) that counts as "back to the mouse"; less is just a bumped desk.
const NUDGE := 4.0

var using_pad := false
## Whose button names to show: XBOX, PLAYSTATION or NINTENDO.
var style := XBOX
var _pad := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_connection)
	# Godot's own menu actions know the D-pad and stick, but no button to choose or go back.
	_give_button("ui_accept", JOY_BUTTON_A)
	_give_button("ui_cancel", JOY_BUTTON_B)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_use_pad(event.device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > WAKE:
		_use_pad(event.device)
	elif using_pad:
		var moved := event as InputEventMouseMotion
		var typed := event as InputEventKey
		if (moved != null and moved.relative.length() > NUDGE) or event is InputEventMouseButton or (typed != null and typed.pressed):
			using_pad = false
			changed.emit()


## A short buzz: `weak` and `strong` are 0 to 1. Does nothing without a controller, or
## with vibration turned off.
func rumble(weak: float, strong: float, seconds: float) -> void:
	if using_pad and Settings.get_value("controls/vibration"):
		Input.start_joy_vibration(_pad, weak, strong, seconds)


func _use_pad(device: int) -> void:
	var its_style := style_for(Input.get_joy_name(device))
	if using_pad and device == _pad and its_style == style:
		return
	_pad = device
	style = its_style
	using_pad = true
	changed.emit()


## The button names that go with a controller, from the name it reports.
static func style_for(pad_name: String) -> String:
	var n := pad_name.to_lower()
	for word in ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony"]:
		if word in n:
			return PLAYSTATION
	for word in ["nintendo", "switch", "joy-con", "joycon"]:
		if word in n:
			return NINTENDO
	return XBOX


func _give_button(action: String, button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.device = -1
	press.button_index = button
	if not InputMap.action_has_event(action, press):
		InputMap.action_add_event(action, press)


func _on_connection(device: int, connected: bool) -> void:
	if not connected and using_pad and device == _pad:
		using_pad = false
		pad_lost.emit()
		changed.emit()
