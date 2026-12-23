extends Node3D
## A rusty little robot. It wanders one roof and sometimes pries a tile loose.
## Three kinds you can tell apart from across the village, all with a glowing red eye:
##   Scuttler: small and quick on one wheel, goggle eyes, 1 bonk.
##   Pryer: an old TV for a head, spindly legs and a crowbar, 2 bonks.
##   Bruiser: big and slow, a lemon tree growing under a glass dome, 4 bonks.
## Tougher robots drop more scraps. They never hurt the player.

## Out of hit points, or fell off the roof. The game removes it and drops its scraps.
signal popped(robot)

const PixelArt = preload("res://src/world/pixel_art.gd")
const Tuning = preload("res://src/core/tuning.gd")
const GLASS_SHADER: Shader = preload("res://assets/shaders/glass.gdshader")
const SCUTTLER := 0
const PRYER := 1
const BRUISER := 2
const NAMES := ["Scuttler", "Pryer", "Bruiser"]
const BODY_COLORS := ["#f7a63e", "#7fd0bd", "#f2943a"]
const SCALES := [0.92, 1.05, 1.3]
const DARK := "#3b3550"
const TEAL := "#8fdac6"
const METAL := "#b3aec6"
const EYE := "#ff3b5c"
## The heading that looks straight at the camera.
const CAMERA_YAW := PI / 4.0

var building = null
var kind := PRYER
var hp := 2
## Scraps this robot drops when popped.
var scrap_value := 4
## "drop" (descending), "idle", "walk", "pry", "fall", "leave" (flying home) or "gone".
var state := "idle"

var _game
var _t: Tuning
var _speed := 1.1
var _timer := 1.0
var _target := Vector3.ZERO
var _knock := Vector3.ZERO
var _vy := 0.0
var _flash := 0.0
var _clock := 0.0
var _step := 0.0
var _pry_fx := 0.0
var _blink := 2.0
## Squash and stretch: 1 is at rest, below is squashed. It springs back on its own.
var _squash := 1.0
var _squash_speed := 0.0
var _body_mat: ShaderMaterial
var _rig: Node3D
var _head: Node3D
var _prop: Node3D
var _wheel: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _eyes: Array[Node3D] = []


## `game` must offer: particles, village, can_make_hole(b, x, z), robot_pried(b, at).
func setup(game, b, at: Vector3, drop: bool, tuning: Tuning, robot_kind: int) -> void:
	_game = game
	building = b
	_t = tuning
	kind = clampi(robot_kind, SCUTTLER, BRUISER)
	hp = tuning.robot_hp[kind]
	scrap_value = tuning.robot_scraps[kind]
	_speed = tuning.robot_speed[kind]
	_clock = randf() * TAU
	_build_model()
	scale = Vector3.ONE * SCALES[kind]
	state = "drop" if drop else "idle"
	_prop.visible = drop
	_timer = randf_range(0.5, 1.5)
	position = Vector3(at.x, b.top + (12.0 if drop else 0.0), at.z)
	rotation.y = CAMERA_YAW + randf_range(-1.0, 1.0)


func display_name() -> String:
	return NAMES[kind]


## Where to aim: the middle of the body.
func aim_point() -> Vector3:
	return position + Vector3(0, 0.55 * SCALES[kind], 0)


func is_targetable() -> bool:
	return state in ["idle", "walk", "pry"]


## The night is over: out comes the propeller and the robot flies home.
func leave(wait: float) -> void:
	if state == "gone" or state == "fall":
		return
	state = "leave"
	_timer = wait


## A bonk from someone standing at `from`: flash, get pushed away, maybe pop.
func hit(from: Vector3) -> void:
	if not is_targetable():
		return
	hp -= 1
	_flash = 0.14
	_squash = 0.55
	_squash_speed = 0.0
	var away := Vector3(position.x - from.x, 0.0, position.z - from.z)
	if away.length() < 0.001:
		away = Vector3(0, 0, 1)
	# Bigger robots get pushed less.
	_knock = away.normalized() * _t.knockback / SCALES[kind]
	if state == "pry":
		state = "idle"
		_timer = 1.0
	if hp <= 0:
		state = "gone"
		popped.emit(self)


func _process(delta: float) -> void:
	if state == "gone":
		return
	_clock += delta
	_flash -= delta
	var f := 0.9 if _flash > 0.0 and not Settings.get_value("access/reduce_flashing") else 0.0
	_body_mat.set_shader_parameter("flash", Vector3(f, f, f))
	_animate(delta)
	var top: float = building.top

	if state == "drop":
		# Compare before storing: a position is rounded to 32 bits and may come back a
		# hair above `top`, which used to leave robots hanging there for good.
		var height := position.y - delta * 3.5
		position.y = maxf(top, height)
		rotation.y += delta
		_prop.rotation.y += delta * 22.0
		if height <= top:
			state = "idle"
			_timer = 0.6
			_squash = 0.6
			_prop.visible = false
			_game.robot_landed(self)
		return
	if state == "leave":
		_timer -= delta
		if _timer > 0.0:
			return
		if not _prop.visible:
			_prop.visible = true
			_squash = 0.6
		_prop.rotation.y += delta * 26.0
		_vy = minf(_vy + delta * 4.0, 6.0)
		position.y += _vy * delta
		if position.y > top + 24.0:
			state = "gone"
			queue_free()
		return
	if state == "fall":
		_vy -= 16.0 * delta
		position += Vector3(_knock.x, _vy, _knock.z) * delta
		rotation.x += delta * 6.0
		if position.y < top - 3.0:
			state = "gone"
			popped.emit(self)
		return

	position.x += _knock.x * delta
	position.z += _knock.z * delta
	_knock *= pow(0.02, delta)
	var c: Vector3 = building.center
	var half: Vector2 = building.size / 2.0
	if absf(position.x - c.x) > half.x + 0.3 or absf(position.z - c.z) > half.y + 0.3:
		state = "fall"
		_vy = 2.0
		return
	position.y = top

	match state:
		"walk":
			var to := Vector2(_target.x - position.x, _target.z - position.z)
			var dist := to.length()
			if dist < 0.2:
				if randf() < _t.pry_chance and _game.can_make_hole(building, position.x, position.z):
					state = "pry"
					_timer = _t.pry_seconds
				else:
					state = "idle"
					_timer = randf_range(0.6, 2.0)
			else:
				var dir := to / dist
				position.x += dir.x * _speed * delta
				position.z += dir.y * _speed * delta
				rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.y), minf(1.0, delta * 6.0))
		"pry":
			_timer -= delta
			rotation.y = lerp_angle(rotation.y, CAMERA_YAW - 0.5, minf(1.0, delta * 5.0))
			_pry_fx -= delta
			if _pry_fx < 0.0:
				_pry_fx = 0.35
				_game.particles.burst(Vector3(position.x, top + 0.1, position.z), 2, [Color("#cf6b4c"), Color("#e8957a")], 1.4, 2.4)
			if _timer <= 0.0:
				_squash = 1.3
				_game.robot_pried(building, Vector3(position.x, top, position.z))
				state = "idle"
				_timer = 1.2
		"idle":
			rotation.y = lerp_angle(rotation.y, CAMERA_YAW, minf(1.0, delta * 1.5))
			_timer -= delta
			if _timer <= 0.0:
				var spot = _game.village.rand_spot(building, 1.1, 0.5, true)
				if spot != null:
					_target = spot
					state = "walk"
				else:
					_timer = 1.0


## Everything that moves without changing where the robot is.
func _animate(delta: float) -> void:
	# A loose spring brings the body back after a squash.
	_squash_speed += ((1.0 - _squash) * 260.0 - _squash_speed * 13.0) * delta
	_squash = clampf(_squash + _squash_speed * delta, 0.45, 1.5)
	var breath := 1.0 + sin(_clock * 3.0) * 0.02
	var tall := _squash * breath
	_rig.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))

	var walking := state == "walk"
	var prying := state == "pry"
	var flailing := state in ["fall", "drop", "leave"]
	if walking:
		_step += delta * _speed * (7.0 if kind == PRYER else 5.5)
	var stride := sin(_step) * (0.55 if walking else 0.0)
	for i in _legs.size():
		var way := 1.0 if i == 0 else -1.0
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, stride * way, minf(1.0, delta * 14.0))
	_rig.position.y = absf(sin(_step)) * 0.05 if walking and kind != SCUTTLER else 0.0
	if _wheel != null and walking:
		_wheel.rotation.x += delta * _speed * 4.0

	# Lean into the move; the Scuttler teeters on its one wheel, the Bruiser sways.
	var lean := 0.12 if walking else 0.0
	var sway := sin(_clock * 4.0) * (0.09 if kind == SCUTTLER else 0.02)
	if kind == BRUISER and walking:
		sway = sin(_step) * 0.09
	if prying:
		lean = 0.26 + sin(_clock * 9.0) * 0.1
	_rig.rotation.x = lerpf(_rig.rotation.x, lean, minf(1.0, delta * 10.0))
	_rig.rotation.z = lerpf(_rig.rotation.z, sway, minf(1.0, delta * 10.0))

	for i in _arms.size():
		var way := 1.0 if i == 0 else -1.0
		var swing := sin(_step) * 0.4 * way if walking else sin(_clock * 2.0 + i) * 0.06
		if prying:
			swing = -1.0 + sin(_clock * 9.0) * 0.5
		elif flailing:
			swing = sin(_clock * 22.0 + i * 2.0) * 1.3
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, swing, minf(1.0, delta * 16.0))

	# The head keeps an eye on the player: it turns most of the way to the camera.
	var to_camera := wrapf(CAMERA_YAW - rotation.y, -PI, PI)
	_head.rotation.y = lerp_angle(_head.rotation.y, clampf(to_camera * 0.75, -1.25, 1.25), minf(1.0, delta * 5.0))

	_blink -= delta
	if _blink < -0.12:
		_blink = randf_range(1.6, 4.0)
	var open := 0.12 if _blink < 0.0 else 1.0
	if prying and kind == PRYER:
		# The old screen flickers with the effort.
		open = 0.7 + 0.3 * sin(_clock * 31.0)
	for eye in _eyes:
		eye.scale.y = open


func _build_model() -> void:
	var body := PixelArt.toon(Color(BODY_COLORS[kind]))
	_rig = Node3D.new()
	add_child(_rig)
	_head = Node3D.new()
	_rig.add_child(_head)
	match kind:
		SCUTTLER:
			_build_scuttler(body)
		PRYER:
			_build_pryer(body)
		_:
			_build_bruiser(body)
	# A propeller for the way down; it folds away on landing.
	_prop = Node3D.new()
	_prop.position.y = [1.42, 1.75, 1.85][kind]
	_prop.add_child(PixelArt.cylinder(0.03, 0.03, 0.3, 6, PixelArt.toon(Color(DARK)), Vector3(0, -0.12, 0), 0.02))
	for a in [0.0, PI / 2.0]:
		var blade := PixelArt.box(Vector3(1.1, 0.04, 0.14), PixelArt.toon(Color(METAL)), Vector3.ZERO, 0.03)
		blade.rotation.y = a
		_prop.add_child(blade)
	_rig.add_child(_prop)
	_body_mat = PixelArt.fuse(_rig, "robot%d" % kind)


func _put(parent: Node3D, node: Node3D) -> Node3D:
	parent.add_child(node)
	return node


func _joint(parent: Node3D, at: Vector3, list: Array[Node3D]) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	list.append(n)
	return n


## A round plate facing forward (+Z), for eyes, hubs and knobs.
func _plate(radius: float, color: String, at: Vector3, outline: float = 0.03, lit: bool = false) -> MeshInstance3D:
	var mat: Material = PixelArt.glow(Color(color)) if lit else PixelArt.toon(Color(color))
	var p := PixelArt.cylinder(radius, radius, 0.05, 14, mat, at, outline)
	p.rotation.x = PI / 2.0
	return p


## A glowing red eye with a small highlight; it blinks by flattening.
func _red_eye(parent: Node3D, radius: float, at: Vector3) -> void:
	var eye := Node3D.new()
	eye.position = at
	parent.add_child(eye)
	eye.add_child(_plate(radius, EYE, Vector3.ZERO, 0.022, true))
	eye.add_child(_plate(radius * 0.3, "#ffd9de", Vector3(-radius * 0.35, radius * 0.35, 0.02), 0.0, true))
	_eyes.append(eye)


func _claw_arm(at: Vector3, length: float, size: float) -> Node3D:
	var arm := _joint(_rig, at, _arms)
	var dark := PixelArt.toon(Color(DARK))
	_put(arm, PixelArt.box(Vector3(0.07, length, 0.07) , dark, Vector3(0, -length / 2.0, 0), 0.02))
	for side in [-1.0, 1.0]:
		var finger := PixelArt.box(Vector3(0.06, 0.2, 0.12) * size, PixelArt.toon(Color(TEAL)), Vector3(side * 0.07 * size, -length - 0.07 * size, 0), 0.025)
		finger.rotation.z = side * 0.45
		_put(arm, finger)
	arm.rotation.z = signf(at.x) * 0.4
	return arm


func _build_scuttler(body: Material) -> void:
	var dark := PixelArt.toon(Color(DARK))
	_wheel = Node3D.new()
	_wheel.position.y = 0.26
	_rig.add_child(_wheel)
	var tyre := PixelArt.cylinder(0.26, 0.26, 0.17, 16, dark, Vector3.ZERO, 0.035)
	tyre.rotation.z = PI / 2.0
	_wheel.add_child(tyre)
	for side in [-1.0, 1.0]:
		var hub := PixelArt.cylinder(0.12, 0.12, 0.03, 12, PixelArt.toon(Color(METAL)), Vector3(side * 0.1, 0, 0), 0.02)
		hub.rotation.z = PI / 2.0
		_wheel.add_child(hub)
		_put(_wheel, PixelArt.box(Vector3(0.04, 0.05, 0.2), dark, Vector3(side * 0.115, 0, 0), 0.0))
		_put(_rig, PixelArt.box(Vector3(0.05, 0.36, 0.08), PixelArt.toon(Color(METAL)), Vector3(side * 0.15, 0.4, 0), 0.02))
	_head.position.y = 0.82
	_put(_head, PixelArt.box(Vector3(0.74, 0.56, 0.52), body, Vector3.ZERO, 0.05))
	_put(_head, PixelArt.cylinder(0.2, 0.34, 0.12, 12, body, Vector3(0, 0.33, 0), 0.04))
	_put(_head, PixelArt.box(Vector3(0.5, 0.05, 0.03), dark, Vector3(0, -0.18, 0.26), 0.0))
	for side in [-1.0, 1.0]:
		_put(_head, _plate(0.19, TEAL, Vector3(side * 0.185, 0.05, 0.28), 0.035))
	_put(_head, _plate(0.05, DARK, Vector3(-0.17, 0.05, 0.32), 0.0))
	_red_eye(_head, 0.1, Vector3(0.185, 0.05, 0.32))
	var aerial := PixelArt.box(Vector3(0.035, 0.34, 0.035), dark, Vector3(0.1, 0.54, 0), 0.012)
	aerial.rotation.z = -0.3
	_put(_head, aerial)
	_put(_head, PixelArt.ball(0.07, PixelArt.glow(Color(EYE)), Vector3(0.155, 0.73, 0), 0.025))
	_claw_arm(Vector3(-0.4, 0.78, 0.05), 0.2, 0.8)
	_claw_arm(Vector3(0.4, 0.78, 0.05), 0.2, 0.8)


func _build_pryer(body: Material) -> void:
	var dark := PixelArt.toon(Color(DARK))
	for side in [-1.0, 1.0]:
		var leg := _joint(_rig, Vector3(side * 0.14, 0.46, 0), _legs)
		_put(leg, PixelArt.box(Vector3(0.07, 0.42, 0.07), dark, Vector3(0, -0.2, 0), 0.02))
		_put(leg, PixelArt.ball(0.07, PixelArt.toon(Color(TEAL)), Vector3(0, -0.18, 0), 0.022))
		_put(leg, PixelArt.box(Vector3(0.18, 0.09, 0.27), dark, Vector3(side * 0.02, -0.41, 0.05), 0.022))
	_put(_rig, PixelArt.box(Vector3(0.46, 0.34, 0.34), PixelArt.toon(Color("#5fa898")), Vector3(0, 0.62, 0), 0.045))
	_put(_rig, PixelArt.box(Vector3(0.14, 0.12, 0.14), dark, Vector3(0, 0.83, 0), 0.02))
	_head.position.y = 1.16
	_put(_head, PixelArt.box(Vector3(0.92, 0.62, 0.56), body, Vector3.ZERO, 0.055))
	_put(_head, PixelArt.box(Vector3(0.66, 0.47, 0.03), PixelArt.glow(Color("#2a2440")), Vector3(-0.08, 0.0, 0.29), 0.03))
	_red_eye(_head, 0.155, Vector3(-0.08, 0.0, 0.325))
	for y in [0.12, -0.03]:
		_put(_head, _plate(0.045, "#f2943a", Vector3(0.36, y, 0.295), 0.02))
	for side in [-1.0, 1.0]:
		var ear := PixelArt.box(Vector3(0.03, 0.42, 0.03), dark, Vector3(side * 0.14, 0.48, 0), 0.012)
		ear.rotation.z = side * -0.45
		_put(_head, ear)
	_claw_arm(Vector3(-0.27, 0.74, 0.04), 0.26, 0.7)
	# The crowbar, carried like a walking stick until it finds a tile.
	var arm := _claw_arm(Vector3(0.27, 0.74, 0.04), 0.26, 0.7)
	var steel := PixelArt.toon(Color("#c8553d"))
	var bar := PixelArt.box(Vector3(0.06, 0.72, 0.06), steel, Vector3(0, -0.3, 0.16), 0.022)
	bar.rotation.x = -0.9
	_put(arm, bar)
	var hook := PixelArt.box(Vector3(0.06, 0.18, 0.06), steel, Vector3(0, -0.52, 0.47), 0.022)
	hook.rotation.x = 0.5
	_put(arm, hook)


func _build_bruiser(body: Material) -> void:
	var dark := PixelArt.toon(Color(DARK))
	var metal := PixelArt.toon(Color(METAL))
	for side in [-1.0, 1.0]:
		var leg := _joint(_rig, Vector3(side * 0.24, 0.34, 0), _legs)
		_put(leg, PixelArt.box(Vector3(0.2, 0.3, 0.2), metal, Vector3(0, -0.14, 0), 0.035))
		_put(leg, PixelArt.box(Vector3(0.32, 0.12, 0.42), dark, Vector3(0, -0.28, 0.06), 0.035))
	_put(_rig, PixelArt.box(Vector3(1.04, 0.66, 0.74), body, Vector3(0, 0.66, 0), 0.055))
	_put(_rig, PixelArt.box(Vector3(1.06, 0.05, 0.76), dark, Vector3(0, 0.72, 0), 0.0))
	_put(_rig, PixelArt.cylinder(0.46, 0.46, 0.1, 18, metal, Vector3(0, 1.03, 0), 0.04))
	for side in [-1.0, 1.0]:
		for y in [0.42, 0.92]:
			_put(_rig, _plate(0.035, DARK, Vector3(side * 0.45, y, 0.385), 0.0))
	# The face is on the body, so the "head" that follows the player is just the eyes.
	_head.position = Vector3(0, 0.84, 0)
	_put(_rig, PixelArt.box(Vector3(0.34, 0.16, 0.04), dark, Vector3(0, 0.5, 0.38), 0.0))
	for x in [-0.09, 0.0, 0.09]:
		_put(_rig, PixelArt.box(Vector3(0.03, 0.16, 0.02), metal, Vector3(x, 0.5, 0.405), 0.0))
	for side in [-1.0, 1.0]:
		_red_eye(_rig, 0.1, Vector3(side * 0.18, 0.84, 0.4))
	# Its lemon tree, safe under glass.
	_put(_rig, PixelArt.box(Vector3(0.09, 0.3, 0.09), PixelArt.toon(Color("#6b4a35")), Vector3(0, 1.2, 0), 0.02))
	for leaf in [[Vector3(0, 1.5, 0), 0.2, "#6e9867"], [Vector3(-0.15, 1.38, 0.04), 0.14, "#76a35a"], [Vector3(0.15, 1.38, 0), 0.14, "#5f8f4f"]]:
		_put(_rig, PixelArt.ball(leaf[1], PixelArt.toon(Color(leaf[2])), leaf[0], 0.025))
	for at in [Vector3(-0.08, 1.54, 0.18), Vector3(0.11, 1.44, 0.17), Vector3(0.2, 1.36, 0.1), Vector3(-0.16, 1.33, 0.17)]:
		_put(_rig, PixelArt.ball(0.045, PixelArt.glow(Color("#f7dc4a")), at, 0.014))
	var glass := ShaderMaterial.new()
	glass.shader = GLASS_SHADER
	var dome := SphereMesh.new()
	dome.radius = 0.42
	dome.height = 0.84
	dome.radial_segments = 24
	dome.rings = 12
	var bubble := MeshInstance3D.new()
	bubble.mesh = dome
	bubble.material_override = glass
	bubble.position.y = 1.36
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(_rig, bubble)
	_claw_arm(Vector3(-0.58, 0.82, 0.05), 0.34, 1.35)
	_claw_arm(Vector3(0.58, 0.82, 0.05), 0.34, 1.35)
