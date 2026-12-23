extends RefCounted
## The shared look of the diorama: ink materials (colours from Look), wobbly ink
## outlines and outlined primitive meshes. Everything is static and cached, so call freely.
## (The file keeps its name from the pixel-art days; the surface kinds do too.)

const Look = preload("res://src/world/look.gd")
const IsoCamera = preload("res://src/camera/iso_camera.gd")
const INK_SHADER: Shader = preload("res://assets/shaders/ink.gdshader")
const INK_LINE_SHADER: Shader = preload("res://assets/shaders/ink_line.gdshader")
const HOTSPOT_SHADER: Shader = preload("res://assets/shaders/hotspot.gdshader")
const HALO_SHADER: Shader = preload("res://assets/shaders/halo.gdshader")

## Side of the square blocks that scenery is merged in.
const BLOCK := 8.6

static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}
static var _outline: ShaderMaterial = null
static var _hotspot: ShaderMaterial = null
static var _hotspot_dim: ShaderMaterial = null
static var _halo: QuadMesh = null


## Ink material. `side_kind` names the surface ("slate", "brick", "wood", "grass",
## "dirt", "door") and picks its colour from Look; `top_kind` does the same for upward
## faces only. Plain colours pass through, or get Look's recolour. Cached by its arguments.
static func toon(color: Color, side_kind: String = "", top_kind: String = "") -> ShaderMaterial:
	var key := "%s|%s|%s" % [color.to_html(), side_kind, top_kind]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = INK_SHADER
	Look.dress(m, color, side_kind, top_kind)
	_materials[key] = m
	return m


## A fresh (uncached) flat toon material, for things that tween or flash on their own.
static func toon_unique(color: Color) -> ShaderMaterial:
	return toon(color).duplicate() as ShaderMaterial


## Unshaded flat colour: glowing windows, markers, particles, eyes.
static func glow(color: Color) -> StandardMaterial3D:
	var key := "glow|" + color.to_html()
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	_materials[key] = m
	return m


## The flashing yellow material shared by every broken roof (bright = the marker).
static func hotspot_material(bright: bool = false) -> ShaderMaterial:
	if _hotspot == null:
		_hotspot = ShaderMaterial.new()
		_hotspot.shader = HOTSPOT_SHADER
		_hotspot.set_shader_parameter("base_color", Color("#cf9526"))
		_hotspot.set_shader_parameter("flash_color", Color("#ffe066"))
		_hotspot_dim = ShaderMaterial.new()
		_hotspot_dim.shader = HOTSPOT_SHADER
		_hotspot_dim.set_shader_parameter("base_color", Color("#e2b93c"))
		_hotspot_dim.set_shader_parameter("flash_color", Color("#fff3b0"))
	return _hotspot_dim if bright else _hotspot


## Turns the hot-spot pulse on, or into a steady glow (Reduce flashing).
static func set_hotspot_flashing(on: bool) -> void:
	hotspot_material()
	for m in [_hotspot, _hotspot_dim]:
		m.set_shader_parameter("speed", 5.0 if on else 0.0)


static func outline_material() -> ShaderMaterial:
	if _outline == null:
		_outline = ShaderMaterial.new()
		_outline.shader = INK_LINE_SHADER
		_outline.set_shader_parameter("color", Look.c("ink"))
		_outline.set_shader_parameter("wobble", Look.current["wobble"])
	return _outline


## Forgets every cached material and mesh, so the next village can be built in the
## colours of another season. Call it before anything asks for a material.
static func reset() -> void:
	_materials.clear()
	_meshes.clear()
	_outline = null
	_halo = null


## Turns the slow "line boil" (outlines redrawn a few times a second, like cel
## animation) on or off (Reduce motion).
static func set_line_boil(on: bool) -> void:
	outline_material().set_shader_parameter("boil", 1.0 if on else 0.0)


## A box mesh with an optional outline `outline` units thick (0 for none).
static func box(size: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, outline: float = 0.055) -> MeshInstance3D:
	var key := "box|%s" % size
	if not _meshes.has(key):
		_meshes[key] = _box_mesh(size)
	return _instance(_meshes[key], mat, pos, size, outline)


## A cylinder (or cone, with one radius at 0).
static func cylinder(top: float, bottom: float, height: float, segments: int, mat: Material, pos: Vector3 = Vector3.ZERO, outline: float = 0.055) -> MeshInstance3D:
	var r := maxf(top, bottom)
	# Four-sided shapes are meant to be square; anything rounder is drawn round.
	var sides := segments if segments <= 5 else maxi(segments, clampi(int(r * 14.0), 10, 48))
	var key := "cyl|%f|%f|%f|%d" % [top, bottom, height, sides]
	if not _meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = bottom
		mesh.height = height
		mesh.radial_segments = sides
		mesh.rings = 1
		_meshes[key] = mesh
	return _instance(_meshes[key], mat, pos, Vector3(r * 2.0, height, r * 2.0), outline)


## A ball, round enough to read as a loose pen circle.
static func ball(radius: float, mat: Material, pos: Vector3 = Vector3.ZERO, outline: float = 0.055, segments: int = 8) -> MeshInstance3D:
	var sides := maxi(segments, 8 if radius < 0.12 else (14 if radius < 0.6 else 20))
	var key := "ball|%f|%d" % [radius, sides]
	if not _meshes.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = sides
		mesh.rings = maxi(4, int(sides / 2.0))
		_meshes[key] = mesh
	return _instance(_meshes[key], mat, pos, Vector3.ONE * radius * 2.0, outline)


## A cut gem: two four-sided points back to back (scraps and "fix me" markers).
static func gem(radius: float, height: float, mat: Material, pos: Vector3 = Vector3.ZERO, outline: float = 0.05) -> MeshInstance3D:
	var key := "gem|%f|%f" % [radius, height]
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tip in [1.0, -1.0]:
			for k in 4:
				var a := Vector3(cos(k * PI / 2.0), 0, sin(k * PI / 2.0)) * radius
				var b := Vector3(cos((k + 1) * PI / 2.0), 0, sin((k + 1) * PI / 2.0)) * radius
				var t := Vector3(0, tip * height / 2.0, 0)
				_triangle(st, t, b, a)
		_meshes[key] = st.commit()
	return _instance(_meshes[key], mat, pos, Vector3(radius * 2.0, height, radius * 2.0), outline)


## A flat-topped slab with the outline `points` (x, z), `height` thick, sitting on y = 0:
## snow on a roof, the ragged edge of a hole, a splash of anything.
static func slab(points: PackedVector2Array, height: float, mat: Material, pos: Vector3 = Vector3.ZERO, outline: float = 0.04) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector2.ZERO
	for p in points:
		c += p / points.size()
	for k in points.size():
		var p := points[k]
		var q := points[(k + 1) % points.size()]
		_triangle(st, Vector3(c.x, height, c.y), Vector3(p.x, height, p.y), Vector3(q.x, height, q.y))
		if height > 0.001:
			_triangle(st, Vector3(p.x, height, p.y), Vector3(p.x, 0, p.y), Vector3(q.x, height, q.y))
			_triangle(st, Vector3(q.x, height, q.y), Vector3(p.x, 0, p.y), Vector3(q.x, 0, q.y))
	return _instance(st.commit(), mat, pos, Vector3.ONE, outline)


## A loose, hand-cut rounded rectangle around the origin, for slab().
static func loose_rect(size: Vector2, rng: RandomNumberGenerator, wobble: float = 0.12, corner: float = 0.8) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var half := size / 2.0
	var r := minf(corner, minf(half.x, half.y))
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in 4:
		var s: Vector2 = corners[i]
		var mid := Vector2(s.x * (half.x - r), s.y * (half.y - r))
		for k in 4:
			var a := i * PI / 2.0 + k * PI / 6.0
			pts.append(mid + Vector2(cos(a), sin(a)) * (r + rng.randf_range(-wobble, wobble)))
		# A few points along the straight side to the next corner.
		var n: Vector2 = corners[(i + 1) % 4]
		var last := pts[pts.size() - 1]
		var na := (i + 1) * PI / 2.0
		var to := Vector2(n.x * (half.x - r), n.y * (half.y - r)) + Vector2(cos(na), sin(na)) * r
		var steps := int(last.distance_to(to) / 0.8)
		for k in range(1, steps):
			pts.append(last.lerp(to, float(k) / steps) + Vector2(cos(na), sin(na)) * rng.randf_range(-wobble, wobble))
	return pts


## A soft lantern glow that always faces the camera: two loose rings of light.
static func halo(radius: float, color: Color, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if _halo == null:
		_halo = QuadMesh.new()
		_halo.size = Vector2.ONE * 2.0
	var key := "halo|" + color.to_html()
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = HALO_SHADER
		m.set_shader_parameter("color", color)
		_materials[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _halo
	mi.material_override = _materials[key]
	mi.position = pos
	mi.scale = Vector3.ONE * radius
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _instance(mesh: Mesh, mat: Material, pos: Vector3, _size: Vector3, outline: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if outline > 0.0:
		var o := MeshInstance3D.new()
		o.mesh = _hull(mesh, outline)
		o.material_override = outline_material()
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(o)
	return mi


## The ink line around a mesh: the same shape pushed out by `width` on every side.
## Corners share one direction (a miter), so lines meet instead of splitting apart.
static func _hull(mesh: Mesh, width: float) -> Mesh:
	var key := "hull|%d|%f" % [mesh.get_instance_id(), width]
	if _meshes.has(key):
		return _meshes[key]
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var faces: Dictionary = {}
	for i in verts.size():
		var at := verts[i].snappedf(0.001)
		if not faces.has(at):
			faces[at] = []
		var known := false
		for n in faces[at]:
			if n.dot(normals[i]) > 0.98:
				known = true
				break
		if not known:
			faces[at].append(normals[i])
	var push: Dictionary = {}
	for at in faces:
		var sum := Vector3.ZERO
		for n in faces[at]:
			sum += n
		var dir := sum.normalized()
		var tightest := 1.0
		for n in faces[at]:
			tightest = minf(tightest, dir.dot(n))
		push[at] = dir / maxf(tightest, 0.5)
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	out_v.resize(verts.size())
	out_n.resize(verts.size())
	for i in verts.size():
		var dir: Vector3 = push[verts[i].snappedf(0.001)]
		out_v[i] = verts[i] + dir * width
		out_n[i] = dir.normalized()
	var hull_arrays := []
	hull_arrays.resize(Mesh.ARRAY_MAX)
	hull_arrays[Mesh.ARRAY_VERTEX] = out_v
	hull_arrays[Mesh.ARRAY_NORMAL] = out_n
	# The shader wobbles each point along its normal by a share of the line width.
	var uv := PackedVector2Array()
	uv.resize(verts.size())
	uv.fill(Vector2(width, 0.0))
	var uv2 := PackedVector2Array()
	uv2.resize(verts.size())
	hull_arrays[Mesh.ARRAY_TEX_UV] = uv
	hull_arrays[Mesh.ARRAY_TEX_UV2] = uv2
	if arrays[Mesh.ARRAY_INDEX] != null:
		hull_arrays[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var hull := ArrayMesh.new()
	hull.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, hull_arrays)
	_meshes[key] = hull
	return hull


## A box whose UVs are distances along each face and whose UV2 is the face's size,
## so the ink shader can draw a pen line along the edges between faces.
static func _box_mesh(size: Vector3) -> ArrayMesh:
	var h := size / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [normal, right, up] per face.
	var sides := [
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
	]
	for f in sides:
		var n: Vector3 = f[0]
		var r: Vector3 = f[1]
		var u: Vector3 = f[2]
		var w := absf(r.dot(size))
		var t := absf(u.dot(size))
		# Long faces get extra points, so their outlines can waver along the way.
		var nx := clampi(int(w / 1.4), 1, 8)
		var ny := clampi(int(t / 1.4), 1, 8)
		var corner := func(x: float, y: float) -> void:
			st.set_normal(n)
			st.set_uv(Vector2(x * w, y * t))
			st.set_uv2(Vector2(w, t))
			st.add_vertex(n * h + r * h * (x * 2.0 - 1.0) + u * h * (y * 2.0 - 1.0))
		for i in nx:
			for j in ny:
				var x0 := float(i) / nx
				var x1 := float(i + 1) / nx
				var y0 := float(j) / ny
				var y1 := float(j + 1) / ny
				for c in [[x0, y0], [x0, y1], [x1, y1], [x0, y0], [x1, y1], [x1, y0]]:
					corner.call(c[0], c[1])
	return st.commit()


## One flat-shaded triangle, wound so it faces away from the origin or up.
static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	var out := (a + b + c) / 3.0
	var facing := out.dot(n) if absf(n.y) < 0.9 else n.y
	if facing < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


## Merges the still scenery under `roots` into one mesh per material: thousands of
## small parts become a few dozen draw calls. Hidden parts are dropped. Anything with
## a script (crates, villagers) and anything named in `keep` stays as it is. Parts further
## apart than `block` stay separate, so each is lit by the lanterns near it.
## With a `sun` (the direction to it), faces that neither the camera nor the sun can ever
## see are left out; only for scenery that never turns.
static func bake(roots: Array, into: Node3D, keep: Array = [], block: float = BLOCK, sun: Vector3 = Vector3.ZERO) -> void:
	var tools: Dictionary = {"halos": []}
	for root in roots:
		for child in root.get_children():
			if child in keep or child.get_script() != null or not child is Node3D or child is Light3D:
				continue
			if child.visible:
				var at: Vector3 = child.global_position
				_collect(child, tools, "%d,%d" % [roundi(at.x / block), roundi(at.z / block)])
			child.queue_free()
	var by_mat: Dictionary = {}
	for h in tools["halos"]:
		if not by_mat.has(h[0]):
			by_mat[h[0]] = []
		by_mat[h[0]].append(h[1])
	for mat in by_mat:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _halo
		mm.instance_count = by_mat[mat].size()
		for i in by_mat[mat].size():
			mm.set_instance_transform(i, by_mat[mat][i])
		var glows := MultiMeshInstance3D.new()
		glows.multimesh = mm
		glows.material_override = mat
		glows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(glows)
	tools.erase("halos")
	for key in tools:
		var entry: Dictionary = tools[key]
		var mi := MeshInstance3D.new()
		mi.mesh = entry["tool"].commit() if sun == Vector3.ZERO else _trimmed(entry["tool"], entry["mat"], sun)
		if mi.mesh == null:
			mi.free()
			continue
		mi.material_override = entry["mat"]
		mi.cast_shadow = entry["shadow"]
		into.add_child(mi)


## The merged mesh without the faces nobody can see. Ink lines are back faces, so for
## them it is the faces turned to the camera that go.
static func _trimmed(tool: SurfaceTool, mat: Material, sun: Vector3) -> Mesh:
	var arrays := tool.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var view := IsoCamera.VIEW.normalized()
	var line := mat == outline_material()
	var kept := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var a := verts[index[i]]
		var n := (verts[index[i + 2]] - a).cross(verts[index[i + 1]] - a).normalized()
		# A little slack: ink lines waver, so a face seen edge-on may turn into view.
		if (n.dot(view) < 0.1) if line else (n.dot(view) > -0.02 or n.dot(sun) > -0.02):
			kept.append(index[i])
			kept.append(index[i + 1])
			kept.append(index[i + 2])
	if kept.is_empty():
		return null
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _collect(node: Node3D, tools: Dictionary, block: String) -> void:
	if not node.visible:
		return
	if node is MeshInstance3D and node.mesh == _halo:
		# Glows turn to the camera around their own middle, so they can't be merged.
		tools["halos"].append([node.material_override, node.global_transform])
	elif node is MeshInstance3D and node.mesh != null:
		var key := "%d|%d|%s" % [node.material_override.get_instance_id(), node.cast_shadow, block]
		if not tools.has(key):
			var st := SurfaceTool.new()
			tools[key] = {"tool": st, "mat": node.material_override, "shadow": node.cast_shadow}
		tools[key]["tool"].append_from(_plain_arrays(node.mesh), 0, node.global_transform)
	for child in node.get_children():
		if child is Node3D:
			_collect(child, tools, block)


## Merges a small thing that moves as one piece (a bunny, a cloud, the moon) into one mesh
## per material. `node` must be in the tree and still at the origin, unturned.
static func bake_whole(node: Node3D) -> void:
	bake([node], node, [], 1000.0)


## Merges the parts of a moving character: everything rigid under one joint becomes a
## single mesh, plus one for its ink line. Joints are the plain Node3Ds; they stay.
## Returns the material, whose "flash" the character may drive. Characters that look
## alike can share a `cache` name, so building the next one is free.
static func fuse(root: Node3D, cache: String = "") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = INK_SHADER
	Look.dress(mat, Color.WHITE, "", "")
	mat.set_shader_parameter("vertex_colors", true)
	mat.set_shader_parameter("lift", 0.6)
	mat.set_shader_parameter("hatch", 0.25)
	_fuse_joint(root, mat, cache)
	return mat


static func _fuse_joint(joint: Node3D, mat: ShaderMaterial, cache: String) -> void:
	var fill := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var line := fill.duplicate(true)
	var cached := cache != "" and _meshes.has("fused|" + cache)
	var index := 0
	for child in joint.get_children():
		if child is MeshInstance3D:
			var own: Material = child.material_override
			if own is ShaderMaterial and own.shader != INK_SHADER:
				continue
			if not cached:
				_fuse_mesh(child, child.transform, fill, line)
			child.queue_free()
		elif child is Node3D:
			_fuse_joint(child, mat, "" if cache == "" else "%s/%d" % [cache, index])
			index += 1
	if not cached:
		var made := [_from_channels(fill), _from_channels(line)]
		if cache == "":
			_add_fused(joint, made, mat)
			return
		_meshes["fused|" + cache] = made
	_add_fused(joint, _meshes["fused|" + cache], mat)


static func _add_fused(joint: Node3D, made: Array, mat: ShaderMaterial) -> void:
	if made[0] != null:
		var body := MeshInstance3D.new()
		body.mesh = made[0]
		body.material_override = mat
		joint.add_child(body)
	if made[1] != null:
		var ink := MeshInstance3D.new()
		ink.mesh = made[1]
		ink.material_override = outline_material()
		ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		joint.add_child(ink)


static func _fuse_mesh(node: MeshInstance3D, xf: Transform3D, fill: Dictionary, line: Dictionary) -> void:
	var arrays := _plain_arrays(node.mesh).surface_get_arrays(0)
	var own: Material = node.material_override
	var color := Color.WHITE
	if own is StandardMaterial3D:
		color = Color(own.albedo_color, 0.0)
	elif own.shader == INK_SHADER:
		color = own.get_shader_parameter("tint")
		color.a = 1.0
	var out := line if own == outline_material() else fill
	var start: int = out["v"].size()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	out["v"].append_array(xf * verts)
	var turn := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
	out["n"].append_array(turn * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	out["uv"].append_array(arrays[Mesh.ARRAY_TEX_UV])
	out["uv2"].append_array(arrays[Mesh.ARRAY_TEX_UV2])
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(color)
	out["c"].append_array(colors)
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in idx:
		out["i"].append(start + i)
	for child in node.get_children():
		if child is MeshInstance3D:
			_fuse_mesh(child, xf * child.transform, fill, line)


static func _from_channels(from: Dictionary) -> ArrayMesh:
	if from["v"].is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = from["v"]
	arrays[Mesh.ARRAY_NORMAL] = from["n"]
	arrays[Mesh.ARRAY_TEX_UV] = from["uv"]
	arrays[Mesh.ARRAY_TEX_UV2] = from["uv2"]
	arrays[Mesh.ARRAY_COLOR] = from["c"]
	arrays[Mesh.ARRAY_INDEX] = from["i"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Every merged mesh must carry the same channels, so shapes without edge data get zeros.
static func _plain_arrays(mesh: Mesh) -> Mesh:
	var key := "plain|%d" % mesh.get_instance_id()
	if _meshes.has(key):
		return _meshes[key]
	var src := mesh.surface_get_arrays(0)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = src[Mesh.ARRAY_VERTEX]
	out[Mesh.ARRAY_NORMAL] = src[Mesh.ARRAY_NORMAL]
	var n: int = src[Mesh.ARRAY_VERTEX].size()
	var has_edges: bool = src[Mesh.ARRAY_TEX_UV2] != null
	for channel in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var uv := PackedVector2Array()
		if has_edges:
			uv = src[channel]
		else:
			uv.resize(n)
		out[channel] = uv
	if src[Mesh.ARRAY_INDEX] != null:
		out[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
	else:
		var idx := PackedInt32Array()
		idx.resize(n)
		for i in n:
			idx[i] = i
		out[Mesh.ARRAY_INDEX] = idx
	var plain := ArrayMesh.new()
	plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	_meshes[key] = plain
	# Keep the source alive: the cache key is its id.
	_meshes["source|%d" % mesh.get_instance_id()] = mesh
	return plain
