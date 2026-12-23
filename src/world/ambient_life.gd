extends Node3D
## The quiet night around the roofs: chimney smoke, drifting blossom, hopping
## bunnies, fireflies, falling snow, drifting clouds, a sleeping moon and a sky of
## twinkling stars. Purely decorative.

const PixelArt = preload("res://src/world/pixel_art.gd")

const Look = preload("res://src/world/look.gd")
const IsoCamera = preload("res://src/camera/iso_camera.gd")
const SNOW_SHADER: Shader = preload("res://assets/shaders/snowfall.gdshader")

const TWINKLE_SHADER: Shader = preload("res://assets/shaders/twinkle.gdshader")

const SMOKE := ["#b9b6da", "#cbc8e6", "#a29fc9"]
const FLAKES := 420
const STARS := 120
const FLIES := 22
const STAR_COLORS := ["#ffffff", "#fff3b0", "#d9ccff", "#bff0e4"]

var _village
var _particles
var _rng: RandomNumberGenerator
var _smoke_timers: Array[float] = []
var _leaf_timers: Array[float] = []
var _bunnies: Array[Dictionary] = []
var _flies: Array[Dictionary] = []
var _star_mat: ShaderMaterial
## All fireflies in one draw; hidden ones shrink to nothing.
var _fly_mesh: MultiMesh
var _clouds: Array[Dictionary] = []
var _time := 0.0


func setup(village, particles, rng: RandomNumberGenerator) -> void:
	_village = village
	_particles = particles
	_rng = rng
	for c in village.chimneys:
		_smoke_timers.append(rng.randf())
	for t in village.trees:
		_leaf_timers.append(rng.randf_range(0.0, 2.0))
	for k in 5:
		_spawn_bunny()
	_build_sky(rng)
	if Look.snowy():
		_build_snowfall(rng)
	_fly_mesh = MultiMesh.new()
	_fly_mesh.transform_format = MultiMesh.TRANSFORM_3D
	var fly := PixelArt.box(Vector3.ONE * 0.09, null, Vector3.ZERO, 0.0)
	_fly_mesh.mesh = fly.mesh
	fly.free()
	_fly_mesh.instance_count = FLIES
	var flies := _many(_fly_mesh, PixelArt.glow(Color("#c9ffe8")))
	flies.custom_aabb = AABB(Vector3(-30, -1, -30), Vector3(60, 12, 60))
	for k in FLIES:
		_flies.append({"a": rng.randf() * TAU, "r": rng.randf_range(4.0, village.island_radius), "y": rng.randf_range(1.0, 6.0), "speed": rng.randf_range(0.05, 0.15), "phase": rng.randf() * TAU})


## Adds a node that draws every copy in `mesh` at once.
func _many(mesh: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _spawn_bunny() -> void:
	var x := 0.0
	var z := 0.0
	for tries in 60:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3.0, _village.island_radius - 2.0)
		x = cos(a) * r
		z = sin(a) * r
		if _village.on_ground(x, z):
			break
	var fur := PixelArt.toon(Color("#f4ecf7"))
	var g := Node3D.new()
	var body := PixelArt.ball(0.22, fur, Vector3(0, 0.2, 0), 0.04, 8)
	body.scale = Vector3(1.0, 0.85, 1.25)
	g.add_child(body)
	g.add_child(PixelArt.ball(0.15, fur, Vector3(0, 0.4, 0.2), 0.04, 8))
	for e in [-0.06, 0.06]:
		g.add_child(PixelArt.box(Vector3(0.06, 0.25, 0.04), fur, Vector3(e, 0.62, 0.16), 0.03))
	g.add_child(PixelArt.box(Vector3(0.04, 0.04, 0.02), PixelArt.glow(Color("#2a2440")), Vector3(0.07, 0.44, 0.34), 0.0))
	add_child(g)
	PixelArt.bake_whole(g)
	g.position = Vector3(x, 0, z)
	_bunnies.append({"node": g, "wait": _rng.randf_range(0.0, 3.0), "hop": 0.0, "from": g.position, "to": g.position})


func _process(delta: float) -> void:
	_time += delta
	for i in _smoke_timers.size():
		_smoke_timers[i] -= delta
		if _smoke_timers[i] < 0.0:
			_smoke_timers[i] = _rng.randf_range(0.7, 1.2)
			var vel := Vector3(_rng.randf_range(0.1, 0.4), _rng.randf_range(0.6, 1.0), _rng.randf_range(-0.3, 0.0))
			_particles.add(_village.chimneys[i], Color(SMOKE[_rng.randi() % SMOKE.size()]), vel, _rng.randf_range(2.0, 3.0), {"shape": "puff", "gravity": 0.0, "grow": 0.35, "size": 0.75})
	for i in _leaf_timers.size():
		_leaf_timers[i] -= delta
		if _leaf_timers[i] < 0.0:
			_leaf_timers[i] = _rng.randf_range(1.0, 2.5)
			var tree: Dictionary = _village.trees[i]
			var p: Vector3 = tree["pos"]
			var s: float = tree["scale"]
			var at := p + Vector3(_rng.randf_range(-1.2, 1.2), s * _rng.randf_range(2.5, 3.5), _rng.randf_range(-1.2, 1.2))
			var vel := Vector3(_rng.randf_range(-0.3, 0.3), -0.5, _rng.randf_range(-0.3, 0.3))
			_particles.add(at, Color(Look.current["foliage"][_rng.randi() % 4]), vel, 6.0, {"shape": "petal", "gravity": 0.0, "sway": _rng.randf() * TAU, "ground": true})
	for b in _bunnies:
		_update_bunny(b, delta)
	if not Settings.get_value("access/reduce_motion"):
		for c in _clouds:
			var cloud: Node3D = c["node"]
			cloud.position += Vector3(0.7071, 0, -0.7071) * float(c["speed"]) * delta
			# Off the right of the sky, back in on the left.
			var across := cloud.position.dot(Vector3(0.7071, 0, -0.7071))
			if across > 48.0:
				cloud.position -= Vector3(0.7071, 0, -0.7071) * 96.0
	_star_mat.set_shader_parameter("still", 1.0 if Settings.get_value("access/reduce_flashing") else 0.0)
	for i in _flies.size():
		var f: Dictionary = _flies[i]
		f["a"] = float(f["a"]) + float(f["speed"]) * delta
		var a: float = f["a"]
		var r: float = f["r"]
		var at := Vector3(cos(a) * r, float(f["y"]) + sin(_time * 0.8 + float(f["phase"])) * 0.6, sin(a) * r)
		var lit := sin(_time * 2.0 + float(f["phase"])) > -0.3
		_fly_mesh.set_instance_transform(i, Transform3D(Basis() if lit else Basis.from_scale(Vector3.ONE * 0.001), at))


func _update_bunny(b: Dictionary, delta: float) -> void:
	var node: Node3D = b["node"]
	var hop: float = b["hop"]
	if hop > 0.0:
		hop = maxf(0.0, hop - delta * 2.5)
		b["hop"] = hop
		var q := 1.0 - hop
		var from: Vector3 = b["from"]
		var to: Vector3 = b["to"]
		node.position = from.lerp(to, q) + Vector3(0, sin(q * PI) * 0.4, 0)
		return
	b["wait"] = float(b["wait"]) - delta
	if float(b["wait"]) > 0.0:
		return
	var a := _rng.randf() * TAU
	var next := node.position + Vector3(cos(a) * 1.2, 0, sin(a) * 1.2)
	next.y = 0.0
	if _village.on_ground(next.x, next.z):
		b["from"] = node.position
		b["to"] = next
		b["hop"] = 1.0
		node.rotation.y = atan2(next.x - node.position.x, next.z - node.position.z)
	b["wait"] = _rng.randf_range(0.2, 0.5) if _rng.randf() < 0.3 else _rng.randf_range(1.5, 4.0)


## Stars all around and below the island, a sleeping moon and a few clouds. The camera
## is orthographic, so they sit far below and behind the island where it looks.
func _build_sky(rng: RandomNumberGenerator) -> void:
	var facing := Basis.looking_at(-IsoCamera.VIEW, Vector3.UP)
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.use_colors = true
	stars.use_custom_data = true
	stars.mesh = _four_point_star()
	stars.instance_count = STARS
	for k in STARS:
		var a := rng.randf() * TAU
		var r := rng.randf_range(_village.island_radius + 6.0, 70.0)
		var size := rng.randf_range(0.10, 0.18) if rng.randf() < 0.8 else rng.randf_range(0.3, 0.42)
		stars.set_instance_transform(k, Transform3D(facing.scaled(Vector3.ONE * size), Vector3(cos(a) * r, rng.randf_range(-40.0, -6.0), sin(a) * r)))
		stars.set_instance_color(k, Color(STAR_COLORS[rng.randi() % STAR_COLORS.size()]).srgb_to_linear())
		stars.set_instance_custom_data(k, Color(rng.randf_range(0.6, 2.2), rng.randf() * TAU, 0.0))
	_star_mat = ShaderMaterial.new()
	_star_mat.shader = TWINKLE_SHADER
	_many(stars, _star_mat)
	_build_moon(facing)
	for k in 9:
		_build_cloud(rng, k)


## Where a point sits when it is `right` and `up` from the island's middle on screen,
## and `back` behind it.
func _on_sky(right: float, up: float, back: float) -> Vector3:
	var view := IsoCamera.VIEW.normalized()
	var side := Vector3.UP.cross(view).normalized()
	return side * right + view.cross(side) * up - view * back


## A big pale moon asleep above the village.
func _build_moon(facing: Basis) -> void:
	var moon := Node3D.new()
	add_child(moon)
	var parts := []
	parts.append(PixelArt.ball(2.5, PixelArt.glow(Color("#fdf0cf")), Vector3.ZERO, 0.07, 32))
	parts[0].scale.z = 0.2
	var ink := PixelArt.glow(Color("#4a3f63"))
	# Closed eyes and a small smile, each drawn as a few short strokes along an arc.
	for arc in [[Vector2(-0.95, 0.25), 0.42, 0.0], [Vector2(0.95, 0.25), 0.42, 0.0], [Vector2(0, -0.45), 0.4, 0.0]]:
		for k in 7:
			var t := PI + (k + 0.5) / 7.0 * PI
			var c: Vector2 = arc[0]
			var r: float = arc[1]
			var dash := PixelArt.box(Vector3(r * 0.5, 0.1, 0.02), ink, Vector3(c.x + cos(t) * r, c.y + sin(t) * r * 0.75, 0.7), 0.0)
			dash.rotation.z = t + PI / 2.0
			parts.append(dash)
	var blush := PixelArt.glow(Color("#f6c9a8"))
	for x in [-1.5, 1.5]:
		var cheek := PixelArt.ball(0.34, blush, Vector3(x, -0.4, 0.55), 0.0, 14)
		cheek.scale = Vector3(1.2, 0.7, 0.1)
		parts.append(cheek)
	for p in parts:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		moon.add_child(p)
	moon.add_child(PixelArt.halo(5.2, Color("#8f8fd0")))
	PixelArt.bake_whole(moon)
	moon.position = _on_sky(17.5, 14.5, 45.0)
	moon.basis = facing


func _build_cloud(rng: RandomNumberGenerator, index: int) -> void:
	var cloud := Node3D.new()
	var up := rng.randf_range(-22.0, -9.0) if index < 6 else rng.randf_range(10.0, 18.0)
	var right := -44.0 + index * 10.5 + rng.randf_range(-3.0, 3.0)
	add_child(cloud)
	var mat := PixelArt.glow(Look.c("bg").lerp(Color("#aab4e6"), 0.24))
	var side := Vector3(0.7071, 0, -0.7071)
	var size := rng.randf_range(0.8, 1.5)
	for q in 5:
		var r := (1.5 - absf(q - 2.0) * 0.38) * size * rng.randf_range(0.85, 1.1)
		var puff := PixelArt.ball(r, mat, side * (q - 2.0) * 1.35 * size + Vector3(0, r * 0.35, 0), 0.06, 20)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.add_child(puff)
	PixelArt.bake_whole(cloud)
	cloud.position = _on_sky(right, up, 60.0)
	_clouds.append({"node": cloud, "speed": rng.randf_range(0.12, 0.35)})


## A flat four-pointed star of size 1, facing +Z.
func _four_point_star() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for k in 8:
		var a := k * TAU / 8.0
		var b := (k + 1) * TAU / 8.0
		var ra := 1.0 if k % 2 == 0 else 0.3
		var rb := 0.3 if k % 2 == 0 else 1.0
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(b) * rb, sin(b) * rb, 0))
		st.add_vertex(Vector3(cos(a) * ra, sin(a) * ra, 0))
	return st.commit()


## Flakes for the whole sky; the shader makes them fall (they hang still with
## Reduce motion).
func _build_snowfall(rng: RandomNumberGenerator) -> void:
	var flake := SphereMesh.new()
	flake.radius = 0.055
	flake.height = 0.11
	flake.radial_segments = 6
	flake.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = flake
	mm.instance_count = FLAKES
	for k in FLAKES:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 30.0
		var at := Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.3)), Vector3(cos(a) * d, rng.randf_range(0.0, 17.0), sin(a) * d))
		mm.set_instance_transform(k, at)
	var snow := MultiMeshInstance3D.new()
	snow.multimesh = mm
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Flakes move in the shader, so tell the engine how far they may roam.
	snow.custom_aabb = AABB(Vector3(-32, -1, -32), Vector3(64, 20, 64))
	var mat := ShaderMaterial.new()
	mat.shader = SNOW_SHADER
	mat.set_shader_parameter("fall", 0.0 if Settings.get_value("access/reduce_motion") else 0.9)
	snow.material_override = mat
	add_child(snow)
