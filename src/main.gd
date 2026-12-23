extends Node
## Tegola: a chill isometric game set on a sleepy village at night, drawn in ink.
## You are the wrench: bonk robots and smash crates for scraps, then hold the
## button on a flashing broken roof to fix it with those scraps.
## The 3D village renders at full resolution inside GameView, with a paper overlay
## multiplied over it; the menus and HUD render on top.

const Tuning = preload("res://src/core/tuning.gd")
const PixelArt = preload("res://src/world/pixel_art.gd")
const Look = preload("res://src/world/look.gd")
const PAPER_SHADER: Shader = preload("res://assets/shaders/paper.gdshader")
const Seasons = preload("res://src/world/seasons.gd")
const Dressing = preload("res://src/world/dressing.gd")
const RoofHole = preload("res://src/gameplay/roof_hole.gd")
const Robot = preload("res://src/actors/robot.gd")
const Scrap = preload("res://src/gameplay/scrap.gd")
const RoofPatch = preload("res://src/gameplay/roof_patch.gd")
const Crate = preload("res://src/gameplay/crate.gd")
const StartScreen = preload("res://src/ui/start_screen.gd")
const PauseMenu = preload("res://src/ui/pause_menu.gd")
const SettingsScreen = preload("res://src/ui/settings_screen.gd")
const NightCard = preload("res://src/ui/night_card.gd")
const PadAim = preload("res://src/gameplay/pad_aim.gd")
const FirstNight = preload("res://src/gameplay/first_night.gd")
const UiKit = preload("res://src/ui/ui_kit.gd")
const FrameGuard = preload("res://src/core/frame_guard.gd")
const TUNING_PATH := "res://assets/data/tuning.tres"
const FIX_LINES := ["Good as new.", "Snug and dry.", "Nice slate!", "Tidy.", "Lovely."]
const BONK_LINES := ["Bonk!", "Off you go.", "Recycled.", "Shoo!"]
const SCRAP_COLORS := [Color("#c58cff"), Color("#f0dcff"), Color("#9a6bff")]
## Ground directions that read as screen-right and screen-up from the camera.
const SCREEN_RIGHT := Vector3(0.70710678, 0.0, -0.70710678)
const SCREEN_UP := Vector3(-0.70710678, 0.0, -0.70710678)
## Bonks push robots away from the viewer, into the scene.
const PUSH_DIR := Vector3(-0.70710678, 0.0, -0.70710678)
const STAR_COLORS := [Color("#ffe066"), Color("#a6f0d8"), Color("#ffd1e3"), Color("#f4ecf7")]
## On the title the village sits right of the menu: how far the view moves over.
const TITLE_SHIFT := -9.0
## Seconds between the last repair and the postcard.
const SENDOFF_SECONDS := 4.2
## Two scraps picked up within this many seconds belong to one rising run of notes.
const COMBO_SECONDS := 0.9

## ENDING is the village falling asleep; CARD is the postcard after it.
enum State { TITLE, PLAYING, PAUSED, ENDING, CARD }

@onready var game_view: SubViewportContainer = $GameView
@onready var world: SubViewport = $GameView/World
@onready var village = $GameView/World/Village
@onready var iso_camera = $GameView/World/IsoCamera
@onready var particles = $GameView/World/Particles
@onready var ambient = $GameView/World/AmbientLife
@onready var sun: DirectionalLight3D = $GameView/World/Sun
@onready var chiptune = $Chiptune
@onready var hud = $Hud
@onready var hammer = $HammerCursor
@onready var menus: CanvasLayer = $Menus

var tuning: Tuning
var rng := RandomNumberGenerator.new()
var holes: Array = []
var robots: Array = []
var fixed_count := 0
var bonked_count := 0
## Scraps in the pocket. Repairs use them up; they reset every game.
var scraps := 0
## Every scrap swept up this night, spent or not.
var swept := 0
var scrap_bits: Array = []
var state := State.TITLE

var _start_screen
var _pause_menu
var _settings_screen
var _night_card
var _settings_return := State.TITLE
var _focus := Vector3.ZERO
var _zoom := 0
## The zoom level on screen, on its way to the chosen one.
var _zoom_shown := 13.0
## Screen pixels per old game-view pixel. Zoom levels and pick radii are tuned in
## game-view pixels, so they are scaled by this ("Village size" setting).
var _view_scale := 4.0
## Village pixels per interface pixel: above 1 on a window larger than 1080p.
var _render_scale := 1.0
var _frame_guard := FrameGuard.new()
## Where the wrench is, in interface pixels, whether a mouse or a stick moves it.
var _pointer := Vector2(960, 540)
var _pad_aim := PadAim.new()
## True until the button that closed a menu is let go, so it doesn't also swing.
var _swing_locked := false
## This village has been put to sleep; the player is just staying a while.
var _night_done := false
var _first_night: FirstNight = null
var _combo := 0
var _combo_left := 0.0
## The village or season was changed in Settings and the title should show it.
var _world_changed := false
## Which of the five villages this run is, and the season it is dressed for.
var village_name := "terraces"
var season_name := "summer"
var dressing
var _dragging := false
var _mouse_inside := true
var _cooldown := 0.0
var _spawn_timer := 0.0
var _time := 0.0
var _ring: MeshInstance3D
var _sin_elevation := 0.5
## The broken roof the wrench is being held on, or null.
var _holding = null
var _tick := 0.0


func _ready() -> void:
	rng.randomize()
	var numbers := load(TUNING_PATH) as Tuning
	if numbers == null:
		push_warning("Tegola: %s missing, using default tuning." % TUNING_PATH)
		numbers = Tuning.new()
	# A copy: each village changes a few numbers, and the next one starts afresh.
	tuning = numbers.duplicate() as Tuning
	# The "sun" is the moon: a cool, low light from the upper left.
	sun.look_at_from_position(Vector3(-14, 20, 8), Vector3.ZERO, Vector3.UP)
	# Pick the village and the time of year first: colours and layout depend on them.
	village_name = _pick_village()
	season_name = _pick_season()
	PixelArt.reset()
	Look.set_season(season_name)
	Dressing.tune(tuning, village_name)
	Look.apply_environment($GameView/World/WorldEnvironment.environment, sun)
	# Paper goes right after the 3D view, so the HUD and menus stay crisp above it.
	var paper := Look.paper_overlay(PAPER_SHADER)
	add_child(paper)
	move_child(paper, game_view.get_index() + 1)
	# Ground distances along screen-up are foreshortened by the camera's elevation.
	_sin_elevation = Vector3(1.0, 0.75, 1.0).normalized().y

	village.build(rng, tuning)
	ambient.setup(village, particles, rng)
	dressing = Dressing.new()
	dressing.name = "Dressing"
	world.add_child(dressing)
	dressing.build(self, village_name, season_name, rng.randi())
	iso_camera.sharpness = tuning.follow_sharpness
	_focus = _title_focus()
	_ring = _make_ring()
	world.add_child(_ring)

	menus.process_mode = Node.PROCESS_MODE_ALWAYS
	menus.layer = 20
	_start_screen = StartScreen.new()
	_pause_menu = PauseMenu.new()
	_settings_screen = SettingsScreen.new()
	_night_card = NightCard.new()
	for screen in [_start_screen, _pause_menu, _settings_screen, _night_card]:
		screen.visible = false
		menus.add_child(screen)
	_start_screen.set_place(_place())
	_start_screen.play_pressed.connect(_start_game)
	_start_screen.settings_pressed.connect(_open_settings)
	_start_screen.quit_pressed.connect(_quit)
	_pause_menu.resume_pressed.connect(_resume)
	_pause_menu.settings_pressed.connect(_open_settings)
	_pause_menu.title_pressed.connect(_back_to_title)
	_pause_menu.quit_pressed.connect(_quit)
	_settings_screen.back_pressed.connect(_close_settings)
	_pause_menu.next_pressed.connect(_next_village)
	_night_card.next_pressed.connect(_next_village)
	_night_card.stay_pressed.connect(_stay_a_while)
	_night_card.title_pressed.connect(_back_to_title)
	hud.pause_pressed.connect(_pause)
	UiKit.play_sound = chiptune.play

	Settings.changed.connect(_on_setting_changed)
	InputDevice.changed.connect(_on_device_changed)
	InputDevice.pad_lost.connect(_pause)
	get_window().size_changed.connect(_layout_view)
	_on_setting_changed("*")
	_zoom_shown = tuning.zoom_levels[_zoom]
	_apply_zoom()
	iso_camera.snap_to(_focus)
	scraps = tuning.start_scraps
	_seed_world()
	_refresh_hud()
	chiptune.active = true
	if Progress.go_straight_in:
		Progress.go_straight_in = false
		_start_game()
	else:
		_start_screen.open()


func _process(delta: float) -> void:
	if _frame_guard.watch():
		_layout_view()
	_time += delta
	_cooldown -= delta
	_combo_left -= delta
	var reduce_motion: bool = Settings.get_value("access/reduce_motion")
	if state == State.TITLE:
		_focus = _title_focus()
		if not reduce_motion:
			_focus += Vector3(cos(_time * 0.05), 0.0, sin(_time * 0.05)) * 1.6
	elif state == State.PLAYING:
		_pan_with_keys_and_edges(delta)
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = rng.randf_range(tuning.spawn_interval_min, tuning.spawn_interval_max)
			if robots.size() < tuning.max_robots:
				_spawn_robot_anywhere(true)
	var level: float = tuning.zoom_levels[_zoom]
	_zoom_shown = level if reduce_motion else lerpf(_zoom_shown, level, 1.0 - exp(-tuning.zoom_ease * delta))
	_apply_zoom()
	if reduce_motion:
		iso_camera.snap_to(_focus)
	else:
		iso_camera.follow(_focus, delta)

	if state == State.PLAYING:
		_move_pointer(delta)
	var target = _pick() if state == State.PLAYING and not _dragging else null
	if state == State.PLAYING:
		if not Input.is_action_pressed("swing"):
			_swing_locked = false
		elif InputDevice.using_pad and Input.is_action_just_pressed("swing"):
			_swing()
		_update_hold(target, delta)
		_sweep_scraps()
		if _first_night != null:
			_first_night.update(delta)
		hud.point_to(holes.map(func(h) -> Vector2: return _on_screen(h.position)))
	_update_tag(target)
	hammer.set_hovering(target != null)
	_ring.visible = target != null
	if target != null:
		var p: Vector3 = target.position
		_ring.position = Vector3(p.x, target.building.top + 0.04, p.z)
		_ring.rotation.y += delta


func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAYING:
		return
	if event.is_action_pressed("pause"):
		_pause()
	elif event is InputEventMouseButton and event.is_action_pressed("swing"):
		# A controller's button and trigger are read in _process instead.
		_swing()
	elif event.is_action_pressed("pan_drag"):
		_dragging = true
	elif event.is_action_released("pan_drag"):
		_dragging = false
	elif event.is_action_pressed("zoom_in"):
		_set_zoom(_zoom + 1)
	elif event.is_action_pressed("zoom_out"):
		_set_zoom(_zoom - 1)
	elif event.is_action_pressed("hop_left"):
		_hop(Vector2.LEFT)
	elif event.is_action_pressed("hop_right"):
		_hop(Vector2.RIGHT)
	elif event.is_action_pressed("hop_up"):
		_hop(Vector2.UP)
	elif event.is_action_pressed("hop_down"):
		_hop(Vector2.DOWN)
	elif event.is_action_pressed("look_home"):
		_focus = Vector3(0, village.home().top, 0)
	elif event is InputEventMouseMotion and _dragging:
		_focus -= _ground_step((event as InputEventMouseMotion).relative)
		_clamp_focus()
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_MOUSE_ENTER:
			_mouse_inside = true
		NOTIFICATION_WM_MOUSE_EXIT:
			_mouse_inside = false
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if Settings.get_value("controls/pause_unfocused"):
				_pause()


# ---------- camera ----------

func _pan_with_keys_and_edges(delta: float) -> void:
	var input := Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	if Settings.get_value("controls/edge_scroll") and _mouse_inside and not _dragging and not InputDevice.using_pad:
		var mouse := get_viewport().get_mouse_position()
		var view_size := get_viewport().get_visible_rect().size
		var m := tuning.edge_scroll_margin
		if mouse.x <= m:
			input.x -= 1.0
		elif mouse.x >= view_size.x - m:
			input.x += 1.0
		if mouse.y <= m:
			input.y -= 1.0
		elif mouse.y >= view_size.y - m:
			input.y += 1.0
	input = input.limit_length(1.0)
	if input == Vector2.ZERO:
		return
	var speed := lerpf(tuning.pan_speed_min, tuning.pan_speed_max, float(Settings.get_value("controls/pan_speed")) / 100.0)
	var zoom_factor: float = 1.0 / _zoom_factor()
	_focus += (SCREEN_RIGHT * input.x - SCREEN_UP * input.y / _sin_elevation) * speed * zoom_factor * delta
	_clamp_focus()


func _clamp_focus() -> void:
	var flat := Vector2(_focus.x, _focus.z).limit_length(tuning.camera_bounds)
	_focus.x = flat.x
	_focus.z = flat.y


## The village the player is moving on to, else the one from Settings, else a random one
## ("Surprise me").
func _pick_village() -> String:
	var next: String = Progress.next_village
	Progress.next_village = ""
	if Dressing.VARIANTS.has(next):
		return next
	var i := int(Settings.get_value("world/village"))
	if i <= 0 or i > Dressing.VARIANTS.size():
		return Dressing.VARIANTS[rng.randi() % Dressing.VARIANTS.size()]
	return Dressing.VARIANTS[i - 1]


## The season from Settings, or today's from the calendar ("Follow the calendar").
func _pick_season() -> String:
	var i := int(Settings.get_value("world/season"))
	if i <= 0 or i > Seasons.ALL.size():
		return Seasons.today()
	return Seasons.ALL[i - 1]


func _set_zoom(index: int) -> void:
	_zoom = clampi(index, 0, tuning.zoom_levels.size() - 1)
	_apply_zoom()


func _apply_zoom() -> void:
	iso_camera.pixels_per_unit = _zoom_shown * _view_scale * _render_scale


## How much closer than the default zoom the village is now; pick radii grow with it.
func _zoom_factor() -> float:
	return _zoom_shown * _view_scale / (tuning.zoom_levels[tuning.default_zoom] * 4.0)


## Draws the village with as many pixels as the window really has (or a share of them,
## see "Picture quality"), so ink lines stay fine on a big screen.
func _layout_view() -> void:
	var quality := int(Settings.get_value("display/quality"))
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(get_window().size)
	_render_scale = clampf(window.y / maxf(view.y, 1.0) * Settings.QUALITY_SCALES[quality], 0.35, Settings.QUALITY_MOST[quality]) * _frame_guard.scale()
	game_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	game_view.position = Vector2.ZERO
	game_view.scale = Vector2.ONE / _render_scale
	game_view.size = view * _render_scale
	world.msaa_3d = mini(Settings.QUALITY_MSAA[quality], _frame_guard.most_msaa()) as Viewport.MSAA
	RenderingServer.directional_shadow_atlas_set_size(Settings.QUALITY_SHADOW_SIZES[quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(Settings.QUALITY_SHADOWS[quality])
	RenderingServer.global_shader_parameter_set(&"ink_px", _render_scale)


## Where a point of the village is on screen, in interface pixels.
func _on_screen(at: Vector3) -> Vector2:
	return iso_camera.unproject_position(at) / _render_scale


## The ground distance that matches a distance on screen.
func _ground_step(on_screen: Vector2) -> Vector3:
	var units: float = iso_camera.size / get_viewport().get_visible_rect().size.y
	return (SCREEN_RIGHT * on_screen.x - SCREEN_UP * on_screen.y / _sin_elevation) * units


func _title_focus() -> Vector3:
	return Vector3(0, village.home().top, 0) + SCREEN_RIGHT * TITLE_SHIFT


# ---------- the wrench ----------

## Everything the wrench can be used on right now: {node, at, radius}, in interface px.
func _targets() -> Array:
	var near := _zoom_factor() * 4.0
	var list := []
	for robot in robots:
		if robot.is_targetable():
			list.append({"node": robot, "at": _on_screen(robot.aim_point()), "radius": (tuning.robot_pick_radius + 3.0) * near})
	for crate in village.crates:
		if crate.alive:
			list.append({"node": crate, "at": _on_screen(crate.position + Vector3(0, 0.35, 0)), "radius": tuning.crate_pick_radius * near})
	for hole in holes:
		list.append({"node": hole, "at": _on_screen(hole.position), "radius": tuning.hole_pick_radius * near, "marker": _on_screen(hole.position + Vector3(0, 1.5, 0))})
	return list


## The robot, crate or broken roof under the wrench, or null. Picks on screen, so it
## matches exactly what the player sees.
func _pick():
	var best = null
	var best_d := INF
	for t in _targets():
		var d: float = _pointer.distance_to(t["at"])
		if t.has("marker"):
			d = minf(d, _pointer.distance_to(t["marker"]))
		if d < float(t["radius"]) and d < best_d:
			best_d = d
			best = t["node"]
	return best


## Follows the mouse, or moves the wrench with the left stick and lets it push the view.
func _move_pointer(delta: float) -> void:
	if InputDevice.using_pad:
		var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		var looking := Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down") != Vector2.ZERO
		var speed := lerpf(tuning.pad_speed_min, tuning.pad_speed_max, float(Settings.get_value("controls/pad_speed")) / 100.0)
		var assist: bool = Settings.get_value("controls/pad_assist") and not looking
		var push := _pad_aim.update(delta, stick, speed, _targets(), get_viewport().get_visible_rect().size, assist)
		_pointer = _pad_aim.position
		if push != Vector2.ZERO:
			var before := _focus
			_focus += _ground_step(push)
			_clamp_focus()
			iso_camera.nudge(_focus - before)
	else:
		_pointer = get_viewport().get_mouse_position()
	hammer.place(_pointer)


func _hop(direction: Vector2) -> void:
	if _pad_aim.hop(direction, _targets()):
		chiptune.play("hover")


func _swing() -> void:
	if _cooldown > 0.0 or _swing_locked:
		return
	_cooldown = tuning.swing_cooldown
	hammer.swing()
	var target = _pick()
	if target == null:
		chiptune.play("whoosh")
	elif target is RoofHole:
		# Broken roofs are fixed by holding, not tapping (see _update_hold).
		if scraps >= tuning.fix_cost:
			_holding = target
			_tick = 0.0
		else:
			chiptune.play("whoosh")
			hud.toast("A repair takes %d scraps. Bonk a robot or smash a crate." % tuning.fix_cost)
	elif target is Crate:
		chiptune.play("tok")
		particles.burst(target.position + Vector3(0, 0.4, 0), 5, [Color("#a88aa0"), Color("#6e5266")], 1.5, 2.5)
		InputDevice.rumble(0.2, 0.1, 0.06)
		if target.hit():
			chiptune.play("crack")
			InputDevice.rumble(0.4, 0.4, 0.12)
			hud.shout(_on_screen(target.position + Vector3(0, 1.0, 0)), "CRACK!", Color("#ffcf4d"))
			particles.burst(target.position + Vector3(0, 0.4, 0), 14, [Color("#a88aa0"), Color("#d8c0de"), Color("#6e5266")], 2.5, 3.5)
			_drop_scraps(target.building, target.position, tuning.crate_scraps)
	else:
		chiptune.play("bonk")
		InputDevice.rumble(0.3, 0.3, 0.09)
		particles.burst(target.position + Vector3(0, 0.6, 0), 5, [Color("#ffe066"), Color.WHITE], 2.0, 3.0, "star")
		if target.hp > 1:
			hud.shout(_on_screen(target.position + Vector3(0, 1.6, 0)), "BONK!", Color("#fffaf0"))
		target.hit(target.position - PUSH_DIR)


## Holding the button on a broken roof fills its repair; letting go or moving
## off it starts over ("Tap to fix" goes on without holding). A full repair uses up scraps and patches the roof.
func _update_hold(target, delta: float) -> void:
	if _holding == null:
		# Sliding onto a broken roof with the button already down starts the repair too.
		if not (target is RoofHole and Input.is_action_pressed("swing") and not _swing_locked and scraps >= tuning.fix_cost):
			return
		_holding = target
		_tick = 0.0
	var pressing: bool = Input.is_action_pressed("swing") or Settings.get_value("access/tap_to_fix")
	if not is_instance_valid(_holding) or target != _holding or not pressing or scraps < tuning.fix_cost:
		if is_instance_valid(_holding):
			_holding.progress = 0.0
		_holding = null
		return
	_holding.progress = minf(1.0, _holding.progress + delta / tuning.fix_hold_seconds)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.22
		# Each tap sounds a little higher, up to the chime.
		chiptune.play("tok", 1.0 + _holding.progress * 0.5)
		InputDevice.rumble(0.15, 0.0, 0.05)
		hammer.swing()
		particles.burst(_holding.position + Vector3(0, 0.2, 0), 3, [Color("#ffe066"), Color("#a6f0d8")], 1.2, 2.0)
	if _holding.progress >= 1.0:
		scraps -= tuning.fix_cost
		var done = _holding
		_holding = null
		_fix_hole(done)


## Scraps are picked up by sweeping the wrench over them.
func _sweep_scraps() -> void:
	if scrap_bits.is_empty():
		return
	var reach := tuning.scrap_pickup_radius * _zoom_factor() * 4.0
	if InputDevice.using_pad:
		reach *= tuning.pad_sweep
	var picked := false
	for bit in scrap_bits.duplicate():
		if not bit.is_ready():
			continue
		if _on_screen(bit.position).distance_to(_pointer) < reach:
			scrap_bits.erase(bit)
			bit.collect()
			scraps += 1
			swept += 1
			picked = true
	if picked:
		_combo = _combo + 1 if _combo_left > 0.0 else 0
		_combo_left = COMBO_SECONDS
		chiptune.play("scrap", chiptune.step_up(_combo))
		_refresh_hud()


## Throws `count` scraps out from `at`, landing on roof `b`.
func _drop_scraps(b, at: Vector3, count: int) -> void:
	var c: Vector3 = b.center
	var half: Vector2 = b.size / 2.0 - Vector2(0.5, 0.5)
	for k in count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.5, 1.6)
		var land := Vector3(
			clampf(at.x + cos(a) * r, c.x - half.x, c.x + half.x),
			b.top,
			clampf(at.z + sin(a) * r, c.z - half.y, c.z + half.y))
		var bit = Scrap.new()
		world.add_child(bit)
		bit.launch(Vector3(clampf(at.x, c.x - half.x, c.x + half.x), b.top + 0.6, clampf(at.z, c.z - half.y, c.z + half.y)), land)
		scrap_bits.append(bit)


## The little label beside the wrench: what a click or hold will do.
func _update_tag(target) -> void:
	if state != State.PLAYING or target == null or not Settings.get_value("access/show_tips"):
		hud.hide_tag()
		return
	if target is RoofHole:
		if scraps < tuning.fix_cost:
			hud.show_tag(_pointer, "%d more for a repair" % (tuning.fix_cost - scraps), -1.0, true)
		else:
			hud.show_tag(_pointer, "Tap to fix" if Settings.get_value("access/tap_to_fix") else "Hold to fix", target.progress)
	elif target is Crate:
		hud.show_tag(_pointer, "Crate · %d scraps" % tuning.crate_scraps)
	else:
		hud.show_tag(_pointer, "%s · %d scraps" % [target.display_name(), target.scrap_value])


# ---------- holes and robots (also called by robots) ----------

## True when a robot may pry a new hole at (x, z) on roof `b`.
func can_make_hole(b, x: float, z: float) -> bool:
	return holes.size() < tuning.max_holes and village.spot_ok(b, x, z, 0.8) and village.in_sight(b, x, z, village.SIGHT_REACH)


## A robot finished prying at `at`.
func robot_pried(b, at: Vector3) -> void:
	if can_make_hole(b, at.x, at.z):
		_make_hole(b, at)
		chiptune.play("crack")


## A new robot touched down on its roof.
func robot_landed(robot) -> void:
	particles.burst(robot.position + Vector3(0, 0.1, 0), 5, [Color("#d9d4ea"), Color("#b9b6da")], 2.0, 0.6, "puff")


func _make_hole(b, at: Vector3) -> void:
	var hole = RoofHole.new()
	world.add_child(hole)
	hole.setup(b, at)
	holes.append(hole)
	_refresh_hud()


func _spawn_robot(b, at: Vector3, drop: bool) -> void:
	var robot = Robot.new()
	world.add_child(robot)
	robot.setup(self, b, at, drop, tuning, _pick_kind())
	robot.popped.connect(_on_robot_popped)
	robots.append(robot)


## Picks a robot kind using the weights in tuning.
func _pick_kind() -> int:
	var total := 0.0
	for w in tuning.robot_weights:
		total += w
	var roll := rng.randf() * total
	for k in tuning.robot_weights.size():
		roll -= tuning.robot_weights[k]
		if roll <= 0.0:
			return k
	return 0


func _spawn_robot_anywhere(drop: bool) -> void:
	var in_play: Array = village.playable()
	var b = in_play[rng.randi() % in_play.size()]
	var spot = village.rand_spot(b, 1.2, 0.7, true)
	if spot != null:
		_spawn_robot(b, spot, drop)


func _seed_world() -> void:
	for k in mini(tuning.start_holes + Progress.streak * tuning.holes_per_night, tuning.most_start_holes):
		# A roof may be full or mostly out of sight: then try another one.
		for attempt in 8:
			var in_play: Array = village.playable()
			var b = in_play[rng.randi() % in_play.size()]
			var spot = village.rand_spot(b, 1.1, 0.9)
			if spot != null:
				_make_hole(b, spot)
				break
	for k in tuning.start_robots:
		_spawn_robot_anywhere(false)


func _fix_hole(hole) -> void:
	holes.erase(hole)
	var at: Vector3 = hole.position
	var b = hole.building
	var spot: Dictionary = hole.occupancy
	hole.queue_free()
	# The patch keeps the spot until it has blended in.
	var patch := RoofPatch.new()
	world.add_child(patch)
	patch.setup(Vector3(at.x, b.top, at.z), tuning.patch_fade_seconds)
	patch.settled.connect(_retire_patch.bind(b, spot, patch))

	fixed_count += 1
	particles.burst(at + Vector3(0, 0.3, 0), 12, STAR_COLORS, 2.5, 4.5, "star")
	InputDevice.rumble(0.5, 0.1, 0.25)
	_refresh_hud()
	if not holes.is_empty():
		chiptune.play("chime")
		hud.toast(FIX_LINES[rng.randi() % FIX_LINES.size()])
	elif _night_done:
		chiptune.play("fanfare")
		hud.toast("Every roof is fixed again.")
	else:
		_end_night()


## A patch has fully faded: free its roof spot so robots can pry there again.
func _retire_patch(b, spot: Dictionary, patch: Node3D) -> void:
	b.occupied.erase(spot)
	patch.queue_free()


func _on_robot_popped(robot) -> void:
	robots.erase(robot)
	bonked_count += 1
	chiptune.play("pop")
	InputDevice.rumble(0.6, 0.6, 0.16)
	if not Settings.get_value("access/reduce_motion"):
		iso_camera.shake(0.14)
	hud.shout(_on_screen(robot.position + Vector3(0, 1.4, 0)), "POP!", Color("#ffcf4d"))
	particles.burst(robot.position + Vector3(0, 0.6, 0), 4, [Color("#cbc8e6"), Color("#f4ecf7")], 2.0, 2.0, "puff")
	particles.burst(robot.position + Vector3(0, 0.5, 0), 16, [Color(Robot.BODY_COLORS[robot.kind]), Color("#f4ecf7"), Color("#ff3b5c"), Color("#4a4466")], 3.0, 4.5)
	# Robots that fell off still leave their scraps on the edge of the roof.
	_drop_scraps(robot.building, robot.position, robot.scrap_value)
	hud.toast(BONK_LINES[rng.randi() % BONK_LINES.size()])
	robot.queue_free()
	_refresh_hud()


# ---------- flow between title, game, pause and settings ----------

func _start_game() -> void:
	_spawn_timer = tuning.first_spawn_delay
	_focus = Vector3(0, village.home().top, 0)
	_zoom = clampi(tuning.default_zoom, 0, tuning.zoom_levels.size() - 1)
	_start_screen.visible = false
	_enter_play()
	if not Progress.knows_how and Settings.get_value("access/show_tips"):
		_first_night = FirstNight.new(self, hud)
	else:
		hud.show_controls()
	hud.toast(_place())


## Hands the screen to the wrench, from the title, the pause menu or the postcard.
func _enter_play() -> void:
	state = State.PLAYING
	_swing_locked = Input.is_action_pressed("swing")
	_pad_aim.position = get_viewport().get_visible_rect().size / 2.0 if InputDevice.using_pad else get_viewport().get_mouse_position()
	hud.visible = true
	hammer.set_game_mode(true)
	chiptune.muffle(false)
	_refresh_hud()


func _pause() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	_dragging = false
	get_tree().paused = true
	hammer.set_game_mode(false)
	chiptune.muffle(true)
	# Menus own the screen while open; the HUD comes back only on resume.
	hud.visible = false
	hud.hide_tag()
	_pause_menu.open(_night_done)


func _resume() -> void:
	var aim := _pad_aim.position
	get_tree().paused = false
	_pause_menu.visible = false
	_settings_screen.visible = false
	_enter_play()
	if InputDevice.using_pad:
		_pad_aim.position = aim


func _open_settings() -> void:
	_settings_return = state
	_start_screen.visible = false
	_pause_menu.visible = false
	hud.visible = false
	_settings_screen.open()


func _close_settings() -> void:
	if _settings_return != State.TITLE:
		_settings_screen.visible = false
		_pause_menu.open(_night_done)
	elif _world_changed:
		# Another village or season was chosen: show it right away.
		_reload()
	else:
		_settings_screen.visible = false
		_start_screen.open()


func _back_to_title() -> void:
	_reload()


## Builds everything afresh behind the closed iris.
func _reload() -> void:
	Curtain.change(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene())


func _quit() -> void:
	get_tree().quit()


# ---------- the end of the night ----------

## The last roof is fixed: the robots fly home, the view pulls back over the sleeping
## village, and a postcard of it closes the night.
func _end_night() -> void:
	state = State.ENDING
	_night_done = true
	_dragging = false
	if _first_night != null:
		_first_night.finish()
		_first_night = null
	Progress.finish_night(village_name, fixed_count, bonked_count, swept)
	chiptune.play("fanfare")
	hud.visible = false
	hud.hide_tag()
	hammer.set_game_mode(false)
	_ring.visible = false
	for k in robots.size():
		robots[k].leave(0.3 + k * 0.35)
	robots.clear()
	_zoom = 0
	_focus = Vector3(0, village.home().top, 0)
	var roofs: Array = village.playable()
	roofs.shuffle()
	var show := create_tween()
	for b in roofs:
		show.tween_callback(func() -> void: particles.burst(Vector3(b.center.x, b.top + 0.6, b.center.z), 7, STAR_COLORS, 2.6, 6.0, "star"))
		show.tween_interval(0.28)
	await get_tree().create_timer(SENDOFF_SECONDS).timeout
	if state != State.ENDING:
		return
	state = State.CARD
	_night_card.open(_postcard(), _place(), fixed_count, bonked_count, swept)


## A picture of the village as it is on screen now, cut to the postcard's shape.
func _postcard() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var img: Image = world.get_texture().get_image()
	if img == null or img.is_empty():
		return null
	var high := int(img.get_height() * 0.94)
	var wide := mini(int(high * NightCard.PHOTO_SHAPE), img.get_width())
	img = img.get_region(Rect2i((img.get_width() - wide) / 2, (img.get_height() - high) / 2, wide, high))
	return ImageTexture.create_from_image(img)


## Closes the postcard and plays on in the same village, for as long as you like.
func _stay_a_while() -> void:
	_night_card.visible = false
	_spawn_timer = tuning.first_spawn_delay
	_zoom = clampi(tuning.default_zoom, 0, tuning.zoom_levels.size() - 1)
	_enter_play()
	hud.toast("The next village is in the pause menu.")


func _next_village() -> void:
	Progress.next_village = Progress.village_after(village_name, Dressing.VARIANTS)
	Progress.go_straight_in = true
	_reload()


## "Piazza with a fountain · Winter".
func _place() -> String:
	return "%s · %s" % [Dressing.VARIANT_NAMES[village_name], Seasons.NAMES[season_name]]


# ---------- settings and display ----------

func _on_device_changed() -> void:
	if state != State.PLAYING:
		return
	_pad_aim.position = _pointer
	if _first_night == null:
		hud.show_controls()


func _on_setting_changed(key: String) -> void:
	if key == "display/pixel_size" or key == "*":
		_view_scale = float(Settings.PIXEL_SIZES[int(Settings.get_value("display/pixel_size"))])
	if key == "display/quality" or key == "display/pixel_size" or key == "*":
		if key != "*":
			_frame_guard.start_over()
		_layout_view()
	if key == "world/village" or key == "world/season":
		_world_changed = true
	if key == "access/reduce_motion" or key == "*":
		PixelArt.set_line_boil(not Settings.get_value("access/reduce_motion"))
	if key == "display/shadows" or key == "*":
		sun.shadow_enabled = bool(Settings.get_value("display/shadows"))
	if key == "access/reduce_flashing" or key == "*":
		PixelArt.set_hotspot_flashing(not Settings.get_value("access/reduce_flashing"))


func _refresh_hud() -> void:
	hud.set_stats(scraps, tuning.fix_cost, fixed_count, holes.size(), bonked_count)


func _make_ring() -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.66
	torus.rings = 12
	torus.ring_segments = 4
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.scale = Vector3(1.0, 0.15, 1.0)
	ring.material_override = PixelArt.glow(Color("#f4ecf7"))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	return ring
