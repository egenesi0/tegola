extends SceneTree
## Plays Tegola by itself with a pretend controller: from the title through a whole night
## to the postcard and on to the next village, in every village. Then it checks menus,
## key bindings and the switch between controller and mouse. Fails loudly when stuck.
##
##   godot --headless --fixed-fps 30 --path . -s res://tests/playthrough.gd
##
## Settings and progress go to scratch files, so the player's own are left alone.
## Pass a number after "--" to play only that many nights, and a second one to vary them.

const NIGHT_SECONDS := 400.0
const STEP := 1.0 / 30.0
const SCRATCH := ["user://test_settings.cfg", "user://test_progress.cfg"]

var _failures := 0
var _held := {}
## Robots left hanging after their landing, and broken roofs the camera can't see.
var _hanging := {}
var _out_of_sight := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("Settings")
	var progress := root.get_node("Progress")
	settings.path = SCRATCH[0]
	progress.path = SCRATCH[1]
	settings._values = settings.DEFAULTS.duplicate()
	settings._values["world/village"] = 1
	settings._values["display/window_mode"] = 0
	progress.knows_how = false
	progress.totals = {"nights": 0, "roofs": 0, "robots": 0, "scraps": 0}
	progress.villages = {}
	seed(11)
	change_scene_to_file("res://src/main.tscn")
	await _frames(40)

	var args := OS.get_cmdline_user_args()
	var nights := int(args[0]) if args.size() > 0 else 5
	if args.size() > 1:
		seed(int(args[1]))
	await _menus()
	await _tap(JOY_BUTTON_A)
	await _until(func() -> bool: return _main().state == 1, 5.0, "Play starts the night")
	var seen := {}
	for n in nights:
		var place: String = _main().village_name
		seen[place] = true
		await _night(n)
		if n < nights - 1:
			await _tap(JOY_BUTTON_A)
			await _until(func() -> bool: return _main() != null and _main().state == 1 and _main().village_name != place, 10.0, "the next village loads after " + place)
	_check(seen.size() == mini(nights, 5), "each night was in another village: %s" % [seen.keys()])
	_check(progress.totals["nights"] == nights, "every night was counted")
	_check(_hanging.values().all(func(frames: int) -> bool: return frames <= 2), "every robot that came down landed")
	_check(_out_of_sight.is_empty(), "every broken roof was in plain view")
	_check(progress.knows_how, "the first night's guide was finished")
	await _after_the_night()
	_bindings(settings)

	for file in SCRATCH:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS" if _failures == 0 else "FAILED: %d" % _failures)
	quit(mini(_failures, 1))


## One whole night, played the way a person would: aim at the most useful thing, press.
func _night(n: int) -> void:
	var main := _main()
	var time := 0.0
	var last_hop := 0.0
	var goal = null
	while main.state == 1 and time < NIGHT_SECONDS:
		await process_frame
		time += STEP
		_watch(main)
		goal = _goal(main)
		if goal == null:
			_stick(Vector2.ZERO)
			_hold(JOY_BUTTON_A, false)
			continue
		var node = goal[0]
		var at: Vector2 = main._on_screen(goal[1])
		var way: Vector2 = at - main._pointer
		var near := 10.0 if node in main.scrap_bits else 34.0
		if way.length() > near:
			_stick(way.normalized() * clampf(way.length() / 200.0, 0.35, 1.0))
			_hold(JOY_BUTTON_A, false)
			if time - last_hop > 4.0:
				# Now and then use the D-pad, as someone would for a far-off roof.
				last_hop = time
				_stick(Vector2.ZERO)
				await _tap(JOY_BUTTON_DPAD_RIGHT if way.x > 0.0 else JOY_BUTTON_DPAD_LEFT)
				await _frames(20)
		else:
			_stick(Vector2.ZERO)
			if node in main.holes:
				_hold(JOY_BUTTON_A, true)
			elif not node in main.scrap_bits:
				await _tap(JOY_BUTTON_A)
				await _frames(5)
	_stick(Vector2.ZERO)
	_hold(JOY_BUTTON_A, false)
	_check(main.state >= 3, "night %d in %s ends (%.0f s, %d roofs, %d robots, %d scraps)" % [n + 1, main.village_name, time, main.fixed_count, main.bonked_count, main.swept])
	await _until(func() -> bool: return main.state == 4, 12.0, "the postcard comes up")
	await _frames(20)
	_check(root.gui_get_focus_owner() != null, "a button on the postcard has focus")


## Notes robots that reached their roof without landing, and broken roofs out of sight.
func _watch(main) -> void:
	for r in main.robots:
		if r.state == "drop" and r.position.y < r.building.top + 0.01:
			_hanging[r.get_instance_id()] = int(_hanging.get(r.get_instance_id(), 0)) + 1
	for h in main.holes:
		if not main.village.in_sight(h.building, h.position.x, h.position.z, 0.5):
			_out_of_sight[h.get_instance_id()] = true


## What to do next: [node, point in the village].
func _goal(main) -> Variant:
	var best = null
	var best_d := INF
	var options := []
	if main.scraps >= main.tuning.fix_cost:
		for h in main.holes:
			options.append([h, h.position])
	elif not main.scrap_bits.is_empty():
		for s in main.scrap_bits:
			options.append([s, s.position])
	else:
		for r in main.robots:
			if r.is_targetable():
				options.append([r, r.aim_point()])
		for c in main.village.crates:
			if c.alive:
				options.append([c, c.position + Vector3(0, 0.35, 0)])
	for o in options:
		var d: float = main._on_screen(o[1]).distance_to(main._pointer)
		if d < best_d:
			best_d = d
			best = o
	return best


func _menus() -> void:
	var main := _main()
	_check(main.state == 0 and main._start_screen.visible, "the title comes first")
	_check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().text == "Play", "Play has focus")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner().text == "Settings", "the D-pad moves to Settings")
	await _tap(JOY_BUTTON_A)
	_check(main._settings_screen.visible, "A opens Settings")
	for k in 5:
		await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	var field := root.gui_get_focus_owner()
	var before: String = field.text
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(field.text != before, "right changes a value (%s to %s)" % [before, field.text])
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_check(field.text == before, "left changes it back")
	await _tap(JOY_BUTTON_B)
	_check(main._start_screen.visible, "B goes back to the title")


## Staying in a finished village, pausing, and picking up the mouse.
func _after_the_night() -> void:
	var main := _main()
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	_check(main.state == 1 and not main._night_card.visible, "Stay a while goes on in the same village")
	await _tap(JOY_BUTTON_START)
	_check(main.state == 2 and paused, "Start pauses")
	_check(main._pause_menu._next.visible, "the pause menu offers the next village")
	await _tap(JOY_BUTTON_B)
	_check(main.state == 1 and not paused, "B resumes")
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(30, 0)
	move.position = Vector2(500, 400)
	Input.parse_input_event(move)
	await _frames(3)
	_check(not root.get_node("InputDevice").using_pad, "moving the mouse switches to the mouse")
	_check(main.hud._pause.visible, "the Pause button is back for the mouse")
	await _mouse_smash(main)
	await _tap(JOY_BUTTON_START)
	_check(root.get_node("InputDevice").using_pad and main.state == 2, "a controller button switches back")
	root.get_node("InputDevice")._on_connection(0, false)
	_check(main.state == 2, "unplugging the controller leaves the game paused")
	await _tap(JOY_BUTTON_B)


## Smashes a crate with mouse clicks alone.
func _mouse_smash(main) -> void:
	var crate = null
	var middle := root.get_visible_rect().get_center()
	for c in main.village.crates:
		if c.alive and (crate == null or main._on_screen(c.position).distance_to(middle) < main._on_screen(crate.position).distance_to(middle)):
			crate = c
	for k in 12:
		if not crate.alive:
			break
		# Events are in window pixels, the game in interface pixels.
		var at: Vector2 = root.get_final_transform() * main._on_screen(crate.position + Vector3(0, 0.35, 0))
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		Input.parse_input_event(move)
		await _frames(2)
		for on in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = at
			click.global_position = at
			click.pressed = on
			Input.parse_input_event(click)
			await _frames(4)
	_check(not crate.alive, "mouse clicks smash a crate")


func _bindings(settings: Node) -> void:
	settings.rebind("pan_up", KEY_I)
	_check(settings.key_for("pan_up") == KEY_I and _keys("pan_up") == [KEY_I, KEY_UP], "rebinding keeps the arrow key")
	settings.reset_all()
	_check(_keys("pan_up") == [KEY_W, KEY_UP], "Reset brings both keys back")
	settings.set_value("audio/master", 0)
	settings._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	settings._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(AudioServer.is_bus_mute(0), "a silent master volume stays silent after switching windows")


func _keys(action: String) -> Array:
	var keys := []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			keys.append(int(ev.physical_keycode))
	return keys


# ---------- helpers ----------

func _main() -> Node:
	return current_scene


func _check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok:
		_failures += 1


func _until(done: Callable, seconds: float, what: String) -> void:
	var left := seconds
	while left > 0.0 and not done.call():
		await process_frame
		left -= STEP
	_check(done.call(), what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _hold(button: JoyButton, on: bool) -> void:
	if _held.get(button, false) == on:
		return
	_held[button] = on
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = on
	ev.pressure = 1.0 if on else 0.0
	Input.parse_input_event(ev)


func _tap(button: JoyButton) -> void:
	_hold(button, false)
	await _frames(2)
	_hold(button, true)
	await _frames(2)
	_hold(button, false)
	await _frames(3)


func _stick(to: Vector2) -> void:
	for axis in 2:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_X if axis == 0 else JOY_AXIS_LEFT_Y
		ev.axis_value = to[axis]
		Input.parse_input_event(ev)
