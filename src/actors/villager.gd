extends Node3D
## A procedurally generated villager: low-poly body, random skin, hair, clothes and
## accessories, dressed for the season. Adults stroll, browse stalls and stop to
## chat; children run, hop, play tag and circle around the fountain or tree.
##
## The town object passed to setup() must offer:
##   walk_target(rng) -> Vector3, clear_line(a, b) -> bool,
##   stalls: Array of {pos, front, face}, play_spots: Array[Vector3], people: Array.

const PixelArt = preload("res://src/world/pixel_art.gd")

const SKIN := ["#f6dcc6", "#f0cdb0", "#e3b48e", "#c98e66", "#a46a48", "#7a4c33", "#5e3a28"]
const HAIR := ["#2b1d16", "#4a2e1e", "#6e4426", "#9a6a3a", "#c9a26a", "#e2cfa0", "#a8442c", "#1f1f2b"]
const ELDER_HAIR := ["#d9d6d0", "#b9b6b2", "#efece6"]
const TOPS := ["#c8674a", "#e0a84a", "#7fa37a", "#7fb0c9", "#9a7ab8", "#efe0c2", "#3d4f7a", "#d9849a", "#5f8f8a"]
const BOTTOMS := ["#3d4f7a", "#5a4a3e", "#6b6f7a", "#8a6a48", "#2f3a55", "#7a5a6a"]
const KID_TOPS := ["#f2c14e", "#e86a5a", "#6cc2b0", "#7fb0f0", "#f29ac0", "#9fd36a", "#c9a4ff"]
const HAIRSTYLES := ["short", "short", "bun", "pony", "long", "curly"]

## True for a child.
var child := false
## True for an older adult (slower, grey hair, sometimes a cane).
var elder := false
## A vendor stands behind a stall and never wanders.
var vendor := false
## Set to a state name to pose it in place (for the people sheet): walk, run, hop,
## wave, chat, browse, idle.
var demo := ""
var state := "idle"

var town
var rng: RandomNumberGenerator
var speed := 1.0
var partner = null
var _target := Vector3.ZERO
var _face := Vector3.ZERO
var _timer := 0.0
var _t := 0.0
var _cycle := 0.0
var _hop := 0.0
var _spot := Vector3.ZERO
var _angle := 0.0
var _body: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _head: Node3D


func setup(r: RandomNumberGenerator, is_child: bool, t, season: String = "summer", is_vendor: bool = false) -> void:
	rng = r
	child = is_child
	town = t
	vendor = is_vendor
	elder = not child and not vendor and rng.randf() < 0.22
	_build(season)
	PixelArt.fuse(_body)
	# Body and head cast the shadow; thin limbs would only add work for the graphics card.
	for limb in _legs + _arms:
		for part in limb.find_children("*", "MeshInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if child:
		speed = rng.randf_range(2.0, 2.7)
		scale = Vector3.ONE * rng.randf_range(0.58, 0.7)
	else:
		speed = rng.randf_range(0.85, 1.2) * (0.65 if elder else 1.0)
		scale = Vector3.ONE * rng.randf_range(0.93, 1.07)
	_t = rng.randf() * 10.0
	if vendor:
		state = "vendor"
	elif demo == "":
		_next()


# ---------- looks ----------

func _pick(list: Array) -> Color:
	return Color(list[rng.randi() % list.size()])


func _mat(c: Color) -> Material:
	return PixelArt.toon(c)


func _limb(parent: Node3D, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	return pivot


func _hemi(radius: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	mesh.radial_segments = 10
	mesh.rings = 4
	return PixelArt._instance(mesh, mat, pos, Vector3(radius * 2.0, radius, radius * 2.0), 0.02)


func _build(season: String) -> void:
	var cold := season == "winter" or season == "christmas"
	var skin := _mat(_pick(SKIN))
	var hair_col := _pick(ELDER_HAIR) if elder else _pick(HAIR)
	var hair := _mat(hair_col)
	var top_col := _pick(KID_TOPS) if child else _pick(TOPS)
	if cold and not child:
		top_col = top_col.darkened(0.25)
	var top := _mat(top_col)
	var bottom := _mat(_pick(BOTTOMS))
	var shoe := _mat(Color("#2a2440"))
	var skirt := rng.randf() < (0.35 if child else 0.4)
	var hr := 0.2 if child else 0.16

	_body = Node3D.new()
	add_child(_body)
	if elder:
		_body.rotation.x = 0.12

	for side in [-1.0, 1.0]:
		var leg := _limb(_body, Vector3(side * 0.07, 0.52, 0))
		leg.add_child(PixelArt.box(Vector3(0.11, 0.48, 0.13), skin if skirt and not cold else bottom, Vector3(0, -0.24, 0), 0.02))
		leg.add_child(PixelArt.box(Vector3(0.12, 0.08, 0.19), shoe, Vector3(0, -0.5, 0.03), 0.02))
		_legs.append(leg)
	_body.add_child(PixelArt.cylinder(0.15, 0.19, 0.5, 8, top, Vector3(0, 0.78, 0), 0.025))
	if skirt:
		_body.add_child(PixelArt.cylinder(0.17, 0.3, 0.34, 8, bottom if not child else _mat(_pick(KID_TOPS)), Vector3(0, 0.46, 0), 0.025))
	for side in [-1.0, 1.0]:
		var arm := _limb(_body, Vector3(side * 0.21, 1.0, 0))
		arm.add_child(PixelArt.box(Vector3(0.09, 0.4, 0.09), top, Vector3(0, -0.2, 0), 0.02))
		arm.add_child(PixelArt.ball(0.05, skin, Vector3(0, -0.43, 0), 0.015, 6))
		_arms.append(arm)

	_head = Node3D.new()
	_head.position = Vector3(0, 1.08 + hr, 0)
	_body.add_child(_head)
	var costume := ""
	if child and season == "halloween":
		costume = ["ghost", "witch", "pumpkin", ""][rng.randi() % 4]
	var face_mat := _mat(Color("#f08a2a")) if costume == "pumpkin" else skin
	_head.add_child(PixelArt.ball(hr, face_mat, Vector3.ZERO, 0.025, 10))
	var ink := PixelArt.glow(Color("#1a1630"))
	for side in [-1.0, 1.0]:
		_head.add_child(PixelArt.box(Vector3(0.03, 0.04, 0.02), ink, Vector3(side * hr * 0.38, 0.01, hr * 0.95), 0.0))
	if costume != "pumpkin":
		var blush := PixelArt.glow(Color("#f2a0a0"))
		for side in [-1.0, 1.0]:
			_head.add_child(PixelArt.box(Vector3(0.04, 0.02, 0.02), blush, Vector3(side * hr * 0.6, -hr * 0.3, hr * 0.85), 0.0))

	if costume == "ghost":
		var sheet := _mat(Color("#f4f2f8"))
		_body.add_child(PixelArt.cylinder(0.16, 0.34, 1.0, 10, sheet, Vector3(0, 0.62, 0), 0.03))
		_head.add_child(PixelArt.ball(hr * 1.12, sheet, Vector3(0, 0.02, 0), 0.03, 10))
		for side in [-1.0, 1.0]:
			_head.add_child(PixelArt.box(Vector3(0.05, 0.07, 0.02), ink, Vector3(side * hr * 0.4, 0.02, hr * 1.1), 0.0))
		return
	if costume == "pumpkin":
		_head.add_child(PixelArt.box(Vector3(0.05, 0.1, 0.05), _mat(Color("#4f7d45")), Vector3(0, hr + 0.04, 0), 0.015))
	elif not (elder and rng.randf() < 0.4):
		var style: String = HAIRSTYLES[rng.randi() % HAIRSTYLES.size()]
		var cap := _hemi(hr * 1.07, hair, Vector3(0, 0.015, -0.02))
		cap.rotation.x = -0.35
		_head.add_child(cap)
		match style:
			"bun":
				_head.add_child(PixelArt.ball(hr * 0.42, hair, Vector3(0, hr * 0.9, -hr * 0.55), 0.02, 8))
			"pony":
				_head.add_child(PixelArt.box(Vector3(0.07, 0.3, 0.07), hair, Vector3(0, -0.06, -hr - 0.04), 0.02))
			"long":
				_head.add_child(PixelArt.box(Vector3(hr * 1.8, 0.38, 0.08), hair, Vector3(0, -0.14, -hr * 0.75), 0.02))
			"curly":
				for k in 5:
					var a := k * TAU / 5.0
					_head.add_child(PixelArt.ball(0.06, hair, Vector3(cos(a) * hr * 0.8, hr * 0.55, sin(a) * hr * 0.7 - 0.03), 0.015, 6))

	# Hats and seasonal extras.
	var roll := rng.randf()
	if costume == "witch":
		_head.add_child(PixelArt.cylinder(hr * 1.5, hr * 1.5, 0.03, 10, _mat(Color("#5a3a8a")), Vector3(0, hr * 0.7, 0), 0.02))
		_head.add_child(PixelArt.cylinder(0.0, hr * 0.85, 0.42, 8, _mat(Color("#5a3a8a")), Vector3(0, hr * 0.7 + 0.22, 0), 0.02))
	elif season == "christmas" and roll < 0.4:
		_head.add_child(PixelArt.cylinder(hr * 1.05, hr * 1.05, 0.06, 10, _mat(Color("#f4f2f8")), Vector3(0, hr * 0.6, 0), 0.02))
		var cone := PixelArt.cylinder(0.0, hr * 0.95, 0.34, 8, _mat(Color("#d9483b")), Vector3(0, hr * 0.6 + 0.19, -0.04), 0.02)
		cone.rotation.x = -0.5
		_head.add_child(cone)
		_head.add_child(PixelArt.ball(0.05, _mat(Color("#f4f2f8")), Vector3(0, hr * 0.6 + 0.3, -0.2), 0.015, 6))
	elif cold and roll < 0.7:
		var beanie := _hemi(hr * 1.12, _mat(_pick(TOPS)), Vector3(0, 0.03, 0))
		_head.add_child(beanie)
		_head.add_child(PixelArt.ball(0.06, _mat(Color("#f4f2f8")), Vector3(0, hr * 1.12, 0), 0.015, 6))
	elif season == "summer" and not child and roll < 0.35:
		var straw := _mat(Color("#e6c77a"))
		_head.add_child(PixelArt.cylinder(hr * 2.0, hr * 2.0, 0.03, 12, straw, Vector3(0, hr * 0.6, 0), 0.02))
		_head.add_child(PixelArt.cylinder(hr * 0.95, hr * 1.0, 0.12, 10, straw, Vector3(0, hr * 0.6 + 0.07, 0), 0.02))
	elif season == "easter" and child and roll < 0.6:
		for side in [-1.0, 1.0]:
			var ear := PixelArt.box(Vector3(0.05, 0.22, 0.03), _mat(Color("#f4f2f8")), Vector3(side * 0.07, hr + 0.1, 0), 0.015)
			ear.rotation.z = side * -0.2
			_head.add_child(ear)
	elif not child and roll < 0.15:
		_head.add_child(PixelArt.ball(hr * 1.1, _mat(_pick(TOPS)), Vector3(0, hr * 0.55, -0.02), 0.02, 10))
		_head.get_child(_head.get_child_count() - 1).scale = Vector3(1.0, 0.35, 1.0)
	if cold:
		_body.add_child(PixelArt.cylinder(0.13, 0.15, 0.08, 10, _mat(_pick(["#d9483b", "#4f7d45", "#e0a84a", "#7fb0c9"])), Vector3(0, 1.05, 0), 0.02))

	# Things to hold.
	var hand: Node3D = _arms[1]
	if vendor and rng.randf() < 0.8:
		_body.add_child(PixelArt.box(Vector3(0.3, 0.42, 0.02), _mat(Color("#f4f2f8")), Vector3(0, 0.62, 0.2), 0.015))
	elif elder and rng.randf() < 0.5:
		hand.add_child(PixelArt.box(Vector3(0.03, 0.62, 0.03), _mat(Color("#6b4a35")), Vector3(0, -0.66, 0.05), 0.01))
	elif not child and rng.randf() < 0.3:
		hand.add_child(PixelArt.cylinder(0.1, 0.08, 0.12, 8, _mat(Color("#c9a26a")), Vector3(0, -0.5, 0), 0.015))
		if season == "easter":
			for k in 3:
				hand.add_child(PixelArt.ball(0.035, _mat(_pick(["#f7c4d8", "#bfe6d2", "#f4dc96", "#c9b8ff"])), Vector3((k - 1) * 0.04, -0.43, 0), 0.0, 6))
		else:
			hand.add_child(PixelArt.ball(0.04, _mat(Color("#f2d64a")), Vector3(0, -0.43, 0), 0.0, 6))
	elif child and rng.randf() < 0.25:
		var col := _pick(KID_TOPS)
		_body.add_child(PixelArt.box(Vector3(0.01, 0.75, 0.01), _mat(Color("#1a1630")), Vector3(0.24, 1.3, 0), 0.0))
		_body.add_child(PixelArt.ball(0.15, _mat(col), Vector3(0.24, 1.75, 0), 0.02, 8))


# ---------- behaviour ----------

func _next() -> void:
	if child:
		var roll := rng.randf()
		var friend = _find(true, 6.0)
		if roll < 0.35 and friend != null and friend.state != "chase":
			state = "chase"
			partner = friend
			_timer = rng.randf_range(4.0, 7.0)
		elif roll < 0.55 and town.play_spots.size() > 0:
			state = "circle"
			_spot = town.play_spots[rng.randi() % town.play_spots.size()]
			_angle = rng.randf() * TAU
			_timer = rng.randf_range(4.0, 8.0)
		elif roll < 0.65:
			state = "wave"
			_timer = rng.randf_range(1.0, 2.0)
		else:
			state = "run"
			_target = _walk_target()
	else:
		var roll := rng.randf()
		if roll < 0.35 and town.stalls.size() > 0:
			var s: Dictionary = town.stalls[rng.randi() % town.stalls.size()]
			var spot: Vector3 = s["front"] + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			if town.clear_line(position, spot):
				state = "walk"
				_target = spot
				_face = s["pos"]
				return
		state = "walk"
		_target = _walk_target()
		_face = Vector3.ZERO


func _walk_target() -> Vector3:
	for tries in 12:
		var p: Vector3 = town.walk_target(rng)
		if town.clear_line(position, p):
			return p
	return position


func _find(want_child: bool, radius: float):
	var best = null
	var best_d := radius
	for p in town.people:
		if p == self or p.child != want_child or p.vendor:
			continue
		var d := position.distance_to(p.position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _arrive() -> void:
	if child:
		_next()
		return
	if _face != Vector3.ZERO:
		state = "browse"
		_timer = rng.randf_range(4.0, 8.0)
		return
	var other = _find(false, 2.4)
	if other != null and rng.randf() < 0.6 and (other.state == "walk" or other.state == "idle"):
		state = "chat"
		partner = other
		_timer = rng.randf_range(5.0, 9.0)
		other.state = "chat"
		other.partner = self
		other._timer = _timer
		return
	state = "idle"
	_timer = rng.randf_range(1.0, 3.5)


func _process(delta: float) -> void:
	_t += delta
	var s := state if demo == "" else demo
	var moving := false
	var pace := speed
	match s:
		"walk", "run":
			if demo == "":
				moving = _move_to(_target, delta)
				if not moving:
					_arrive()
			else:
				moving = true
			if s == "run" and child:
				_hop -= delta
				if _hop < -rng.randf_range(1.5, 3.0):
					_hop = 0.45
		"hop":
			moving = true
			_hop -= delta
			if _hop < -0.3:
				_hop = 0.45
		"chase":
			if partner == null or not is_instance_valid(partner):
				_next()
			else:
				var to: Vector3 = partner.position
				moving = _move_to(to, delta, 0.5)
				_timer -= delta
				if not moving:
					# Tag! The other one is it now.
					partner.state = "chase"
					partner.partner = self
					partner._timer = rng.randf_range(3.0, 6.0)
					state = "run"
					_target = _walk_target()
					_hop = 0.45
				elif _timer <= 0.0:
					_next()
		"circle":
			_angle += delta * speed / 2.6
			var p := _spot + Vector3(cos(_angle), 0, sin(_angle)) * 2.6
			moving = true
			_face_dir(p - position)
			position = position.lerp(p, minf(1.0, delta * 6.0))
			_timer -= delta
			if _timer <= 0.0 and demo == "":
				_next()
		"browse", "vendor":
			if _face != Vector3.ZERO:
				_face_dir(_face - position)
			_head.rotation.x = 0.15 + sin(_t * 1.3) * 0.08
			_head.rotation.y = sin(_t * 0.7) * 0.35
			if s == "browse":
				_arms[1].rotation.x = -0.9 + sin(_t * 2.0) * 0.15
			_timer -= delta
			if s == "browse" and _timer <= 0.0 and demo == "":
				_head.rotation = Vector3.ZERO
				_arms[1].rotation.x = 0.0
				_face = Vector3.ZERO
				_next()
		"chat":
			if partner != null and is_instance_valid(partner):
				_face_dir(partner.position - position)
			_head.rotation.x = sin(_t * 3.0) * 0.1
			_arms[0].rotation.x = -0.6 + sin(_t * 2.3) * 0.4
			_arms[0].rotation.z = -0.2
			_timer -= delta
			if _timer <= 0.0 and demo == "":
				_arms[0].rotation = Vector3.ZERO
				_head.rotation = Vector3.ZERO
				partner = null
				_next()
		"wave":
			_arms[1].rotation.z = 2.6 + sin(_t * 9.0) * 0.35
			_timer -= delta
			if _timer <= 0.0 and demo == "":
				_arms[1].rotation.z = 0.0
				_next()
		_:
			_timer -= delta
			_head.rotation.y = sin(_t * 0.8) * 0.4
			if _timer <= 0.0 and demo == "":
				_head.rotation.y = 0.0
				_next()

	# Walk cycle: children run with a quicker, bigger stride.
	var freq := (11.0 if child else 6.5) * (0.75 if elder else 1.0)
	var amp := 0.75 if child else 0.45
	if moving:
		_cycle += delta * freq * (pace / speed)
		var sw := sin(_cycle) * amp
		_legs[0].rotation.x = sw
		_legs[1].rotation.x = -sw
		if s != "browse" and s != "wave" and s != "chat":
			_arms[0].rotation.x = -sw * 0.8
			_arms[1].rotation.x = sw * 0.8
		_body.position.y = absf(sin(_cycle)) * (0.06 if child else 0.03)
	else:
		_legs[0].rotation.x = lerpf(_legs[0].rotation.x, 0.0, delta * 8.0)
		_legs[1].rotation.x = lerpf(_legs[1].rotation.x, 0.0, delta * 8.0)
		_body.position.y = sin(_t * 2.0) * 0.008
	if _hop > 0.0:
		_hop -= delta
		_body.position.y += sin((0.45 - _hop) / 0.45 * PI) * 0.35


func _face_dir(d: Vector3) -> void:
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 0.25)


func _move_to(p: Vector3, delta: float, stop: float = 0.15) -> bool:
	var d := Vector3(p.x - position.x, 0, p.z - position.z)
	if d.length() < stop:
		return false
	_face_dir(d)
	position += d.normalized() * minf(d.length(), speed * delta)
	return true
