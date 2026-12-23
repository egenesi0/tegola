extends Node3D
## Small drawn bits that fly about: chips of tile and metal, round puffs of smoke,
## stars and petals. Every bit is a flat colour with an ink line around it.
## All bits of one shape are drawn together, so a big burst costs hardly more than a small one.

const PixelArt = preload("res://src/world/pixel_art.gd")
const IsoCamera = preload("res://src/camera/iso_camera.gd")

## The most bits of one shape at once; more than that are not drawn.
const MOST := 256

var _parts: Array[Dictionary] = []
var _time := 0.0
## Per shape, the MultiMeshes that draw it: the coloured fill (first) and its ink line.
var _layers: Dictionary = {}
## Turns a flat shape to face the (fixed) camera direction.
var _to_camera := Basis.looking_at(-IsoCamera.VIEW, Vector3.UP)


func _ready() -> void:
	var fill := StandardMaterial3D.new()
	fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.vertex_color_use_as_albedo = true
	fill.vertex_color_is_srgb = true
	var star_ink := PixelArt.glow(Color("#1a1630"))
	_layers = {
		"puff": _layers_of(PixelArt.ball(0.19, fill, Vector3.ZERO, 0.035, 10)),
		"chip": _layers_of(PixelArt.box(Vector3(0.14, 0.08, 0.12), fill, Vector3.ZERO, 0.025)),
		"petal": _layers_of(PixelArt.box(Vector3(0.15, 0.03, 0.1), fill, Vector3.ZERO, 0.0)),
		"star": [_layer(_star_mesh(0.17, 0.075, 0.0), fill, true), _layer(_star_mesh(0.245, 0.125, -0.01), star_ink, false)],
	}


## Turns an outlined shape from PixelArt into its fill and ink layers.
func _layers_of(shape: MeshInstance3D) -> Array:
	var made := [_layer(shape.mesh, shape.material_override, true)]
	for line in shape.get_children():
		made.append(_layer(line.mesh, line.material_override, false))
	shape.free()
	return made


func _layer(mesh: Mesh, mat: Material, tinted: bool) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = tinted
	many.mesh = mesh
	many.instance_count = MOST
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bits fly anywhere over the island; one fixed box saves measuring them every frame.
	node.custom_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 80, 120))
	add_child(node)
	return many


## Adds one bit. Options: shape ("chip", "puff", "star" or "petal"), size, gravity
## (default 14), grow (scale per second), sway (phase; drifts sideways), ground
## (settles on the grass instead of spinning).
func add(pos: Vector3, color: Color, velocity: Vector3, life: float, options: Dictionary = {}) -> void:
	_parts.append({
		"at": pos,
		"turn": Basis(),
		"color": color,
		"shape": String(options.get("shape", "chip")),
		"vel": velocity,
		"life": life,
		"full": life,
		"size": float(options.get("size", randf_range(0.7, 1.4))),
		"spin": randf_range(-7.0, 7.0),
		"angle": randf() * TAU,
		"gravity": float(options.get("gravity", 14.0)),
		"grow": float(options.get("grow", 0.0)),
		"sway": float(options.get("sway", -1.0)),
		"ground": bool(options.get("ground", false)),
	})


## A little explosion of `count` bits in random colours from `colors`.
func burst(pos: Vector3, count: int, colors: Array, spread: float = 3.0, up: float = 3.0, shape: String = "chip") -> void:
	for i in count:
		var vel := Vector3(randf_range(-spread, spread), randf_range(up * 0.5, up * 1.3), randf_range(-spread, spread))
		var options := {"shape": shape}
		if shape == "puff":
			options["gravity"] = 0.0
			options["size"] = randf_range(0.6, 1.1)
			vel *= 0.45
		elif shape == "star":
			options["gravity"] = 9.0
		add(pos, colors[randi() % colors.size()], vel, randf_range(0.5, 0.9), options)


## A flat five-pointed star in the XY plane, facing the camera.
func _star_mesh(outer: float, inner: float, depth: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for k in 10:
		var a := k * TAU / 10.0 + PI / 2.0
		var b := (k + 1) * TAU / 10.0 + PI / 2.0
		var ra := outer if k % 2 == 0 else inner
		var rb := inner if k % 2 == 0 else outer
		st.add_vertex(Vector3(0, 0, depth))
		st.add_vertex(Vector3(cos(b) * rb, sin(b) * rb, depth))
		st.add_vertex(Vector3(cos(a) * ra, sin(a) * ra, depth))
	return st.commit()


func _process(delta: float) -> void:
	_time += delta
	var drawn := {}
	for shape in _layers:
		drawn[shape] = 0
	for i in range(_parts.size() - 1, -1, -1):
		var p: Dictionary = _parts[i]
		var shape: String = p["shape"]
		var at: Vector3 = p["at"]
		var vel: Vector3 = p["vel"]
		vel.y -= float(p["gravity"]) * delta
		at += vel * delta
		var sway: float = p["sway"]
		if sway >= 0.0:
			at.x += sin(_time * 2.0 + sway) * delta * 0.6
		p["size"] = float(p["size"]) * (1.0 + float(p["grow"]) * delta)
		var life: float = float(p["life"]) - delta
		p["life"] = life
		# Bits shrink away at the end instead of blinking out.
		var fade := clampf(life / minf(0.3, float(p["full"]) * 0.5), 0.05, 1.0)
		var angle: float = float(p["angle"]) + float(p["spin"]) * delta
		p["angle"] = angle
		if shape == "star":
			p["turn"] = _to_camera * Basis(Vector3.BACK, angle)
		elif p["ground"] and at.y < 0.06:
			at.y = 0.06
			vel = Vector3.ZERO
		elif shape != "puff":
			p["turn"] = Basis.from_euler(Vector3(angle, angle * 0.7, 0.0))
		p["vel"] = vel
		p["at"] = at
		if life <= 0.0:
			_parts.remove_at(i)
			continue
		var slot: int = drawn[shape]
		if slot == MOST:
			continue
		drawn[shape] = slot + 1
		var turn: Basis = p["turn"]
		var place := Transform3D(turn * Basis.from_scale(Vector3.ONE * float(p["size"]) * fade), at)
		for layer in _layers[shape]:
			layer.set_instance_transform(slot, place)
		_layers[shape][0].set_instance_color(slot, p["color"])
	for shape in _layers:
		for layer in _layers[shape]:
			layer.visible_instance_count = drawn[shape]
