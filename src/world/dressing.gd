extends Node3D
## Dresses the village: one of five layouts (terraced borgo, piazza with a fountain,
## harbour and lighthouse, pitched tegole roofs, festa night), roads with stalls,
## carts and benches, the villagers, and the season or holiday (Seasons.today()).
## Ported from the redesign renders; built once, after the village and before the
## first robots and broken roofs, so a cottage that makes way leaves play.
##
## Villagers ask this node about the town: walk_target(), clear_line(), stalls,
## play_spots and people.

const PixelArt = preload("res://src/world/pixel_art.gd")
const Look = preload("res://src/world/look.gd")
const Villager = preload("res://src/actors/villager.gd")

const VARIANTS := ["terraces", "piazza", "harbour", "pitched", "festa"]
const VARIANT_NAMES := {"terraces": "Terraced borgo", "piazza": "Piazza with a fountain",
	"harbour": "Harbour and lighthouse", "pitched": "Pitched tegole roofs", "festa": "Festa night"}
## Cottages that get a pitched roof in the "pitched" village (index into buildings).
const PITCHED := [1, 3, 5, 7]
const TERRACOTTA := Color("#c8674a")
const BULB := Color("#ffd88a")
const CLOTH := ["#f2c3b0", "#ffffff", "#7fb0c9", "#f4dc96", "#c9a4d8"]
const PASTEL := ["#f7c4d8", "#bfe6d2", "#f4dc96", "#c9b8ff", "#a9d4f2"]
## How deep the snow lies on the roofs.
const SNOW_DEPTH := 0.1
const ADULTS := 20
const KIDS := 12

var main
var variant := "terraces"
var season := "summer"
var _rng := RandomNumberGenerator.new()
var _road_mat: ShaderMaterial

# The "town" the villagers ask about.
var people: Array = []
var stalls: Array = []
var play_spots: Array = []
var _roads: Array = []
var _obstacles: Array = []
var _placed: Array = []
# Bats and boats: {node, kind, at, phase}. They move, so they stay out of the bake.
var _movers: Array[Dictionary] = []
var _time := 0.0


## Tuning changes a layout needs; call before the village is built.
static func tune(tuning, which: String) -> void:
	match which:
		"terraces":
			tuning.house_height_min = 2.2
			tuning.house_height_variation = 5.5
		"piazza", "festa":
			tuning.grid_spacing = 9.6
			tuning.island_radius = 20.5


## Builds everything. `m` is Main (for world, village, ambient, tuning).
func build(m, which: String, when: String, rng_seed: int) -> void:
	main = m
	variant = which
	season = when
	_rng.seed = rng_seed
	_road_mat = PixelArt.toon(Look.c("road")).duplicate() as ShaderMaterial
	_road_mat.set_shader_parameter("tile_lines", 0.22)
	_build_roads()
	_build_variant()
	_place_little_things()
	_dress_season()
	_spawn_people(ADULTS, KIDS)
	# Nothing here moves any more: merge it, so the village draws fast.
	var moving := _movers.map(func(m): return m["node"])
	main.village.measure_sight([main.village, self], moving + people)
	var still := Node3D.new()
	still.name = "Scenery"
	main.world.add_child(still)
	PixelArt.bake([main.village, self], still, moving, PixelArt.BLOCK, main.sun.global_basis.z)


# ---------- the town, for the villagers ----------


func _in_building(x: float, z: float, margin: float) -> bool:
	for b in main.village.buildings:
		if b.has_meta("gone"):
			continue
		if absf(x - b.center.x) < b.size.x / 2.0 + margin and absf(z - b.center.z) < b.size.y / 2.0 + margin:
			return true
	return false


func walkable(x: float, z: float) -> bool:
	if Vector2(x, z).length() > main.village.island_radius - 1.9:
		return false
	if _in_building(x, z, 0.25):
		return false
	for o in _obstacles:
		if Vector2(x - o.x, z - o.z).length() < o.y:
			return false
	return true


func clear_line(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 0.35) + 1
	for k in range(1, n + 1):
		var p := a.lerp(b, float(k) / float(n))
		if not walkable(p.x, p.z):
			return false
	return true


func walk_target(r: RandomNumberGenerator) -> Vector3:
	for tries in 30:
		var p: Vector3
		if r.randf() < 0.7 and _roads.size() > 0:
			var s: Dictionary = _roads[r.randi() % _roads.size()]
			var along: float = r.randf_range(s["from"], s["to"])
			var off: float = r.randf_range(-s["w"] * 0.3, s["w"] * 0.3)
			p = Vector3(s["c"] + off, 0, along) if s["axis"] == "x" else Vector3(along, 0, s["c"] + off)
		else:
			var a := r.randf() * TAU
			var d := r.randf_range(2.0, main.village.island_radius - 2.0)
			p = Vector3(cos(a) * d, 0, sin(a) * d)
		if walkable(p.x, p.z):
			return p
	return Vector3.ZERO


# ---------- building blocks ----------

func _add(n: Node3D) -> Node3D:
	add_child(n)
	return n


func _plain(c: Color) -> ShaderMaterial:
	return PixelArt.toon(c)


func _bulbs(a: Vector3, b: Vector3, n: int, sag: float, colors: Array = [BULB]) -> void:
	var wire := _plain(Color("#2a2440"))
	var prev := a
	for k in n:
		var t := float(k) / float(n - 1)
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		if k > 0:
			var seg := PixelArt.box(Vector3(0.035, 0.035, prev.distance_to(p)), wire, Vector3.ZERO, 0.0)
			_add(seg)
			seg.look_at_from_position((prev + p) / 2.0, p, Vector3.UP)
		if k > 0 and k < n - 1:
			var bulb := PixelArt.ball(0.1, PixelArt.glow(colors[k % colors.size()]), p - Vector3(0, 0.1, 0), 0.0, 6)
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(bulb)
		prev = p


func _laundry(a: Vector3, b: Vector3, n: int) -> void:
	_bulbs(a, b, 2, 0.0)
	var dir := (b - a).normalized()
	for k in n:
		var t := (float(k) + 0.7) / float(n + 0.4)
		var p := a.lerp(b, t)
		var w := _rng.randf_range(0.4, 0.7)
		var h := _rng.randf_range(0.5, 0.9)
		var cloth := PixelArt.box(Vector3(w, h, 0.04), PixelArt.glow(Color(CLOTH[_rng.randi() % CLOTH.size()]).darkened(0.12)), Vector3.ZERO, 0.0)
		_add(cloth)
		cloth.position = p - Vector3(0, h / 2.0, 0)
		cloth.rotation.y = atan2(dir.x, dir.z) + PI / 2.0
		cloth.rotation.z = _rng.randf_range(-0.12, 0.12)


func _bunting(a: Vector3, b: Vector3, n: int, colors: Array) -> void:
	_bulbs(a, b, 2, 0.0)
	var dir := (b - a).normalized()
	for k in n:
		var t := (float(k) + 0.5) / float(n)
		var p := a.lerp(b, t)
		var mesh := PrismMesh.new()
		mesh.size = Vector3(0.36, 0.42, 0.03)
		var f := PixelArt._instance(mesh, PixelArt.glow(Color(colors[k % colors.size()]).darkened(0.1)), Vector3.ZERO, mesh.size, 0.0)
		_add(f)
		f.position = p - Vector3(0, 0.21, 0)
		f.rotation = Vector3(0, atan2(dir.x, dir.z) + PI / 2.0, PI)


func _lemon_pot(at: Vector3, s: float = 1.0) -> void:
	_add(PixelArt.cylinder(0.42 * s, 0.32 * s, 0.6 * s, 8, _plain(Color("#c06a45")), at + Vector3(0, 0.3 * s, 0), 0.03))
	_add(PixelArt.box(Vector3(0.1, 0.9, 0.1) * s, _plain(Color("#6b4a35")), at + Vector3(0, 0.95 * s, 0), 0.02))
	_add(PixelArt.ball(0.62 * s, _plain(Color(Look.current["foliage"][0])), at + Vector3(0, 1.6 * s, 0), 0.04, 8))
	if season == "winter" or season == "christmas":
		return
	var lemon := PixelArt.glow(Color("#f2d64a"))
	for k in 5:
		var a := _rng.randf() * TAU
		_add(PixelArt.ball(0.09 * s, lemon, at + Vector3(cos(a) * 0.5 * s, (1.45 + _rng.randf() * 0.4) * s, sin(a) * 0.5 * s), 0.0, 6))


func _ground_spot(r_min: float, r_max: float, want_angle: float) -> Vector3:
	for tries in 200:
		var a := want_angle + _rng.randf_range(-0.6, 0.6)
		var r := _rng.randf_range(r_min, r_max)
		var x := cos(a) * r
		var z := sin(a) * r
		if main.village.on_ground(x, z) and not _on_road(x, z, 0.6):
			return Vector3(x, 0, z)
	return Vector3(cos(want_angle) * r_max, 0, sin(want_angle) * r_max)


func _campanile(at: Vector3) -> void:
	var plaster := PixelArt.toon(Color.WHITE, "brick")
	var dark := _plain(Color("#2a2440"))
	_add(PixelArt.box(Vector3(2.6, 12.0, 2.6), plaster, at + Vector3(0, 6.0, 0), 0.05))
	_add(PixelArt.box(Vector3(3.0, 0.35, 3.0), _plain(Color("#efe0c2")), at + Vector3(0, 9.0, 0), 0.04))
	_add(PixelArt.box(Vector3(3.0, 0.35, 3.0), _plain(Color("#efe0c2")), at + Vector3(0, 12.0, 0), 0.04))
	for side in [Vector3(1.31, 0, 0), Vector3(0, 0, 1.31), Vector3(-1.31, 0, 0), Vector3(0, 0, -1.31)]:
		var sz := Vector3(0.05, 1.7, 1.0) if side.x != 0.0 else Vector3(1.0, 1.7, 0.05)
		_add(PixelArt.box(sz, dark, at + side + Vector3(0, 10.5, 0), 0.0))
	_add(PixelArt.ball(0.45, PixelArt.glow(Color("#f2b33d")), at + Vector3(0, 10.4, 0), 0.0, 8))
	var roof := PixelArt.cylinder(0.02, 2.1, 2.6, 4, PixelArt.toon(Color.WHITE, "", "slate"), at + Vector3(0, 13.5, 0), 0.05)
	roof.rotation.y = PI / 4.0
	_add(roof)
	_add(PixelArt.box(Vector3(0.08, 0.9, 0.08), dark, at + Vector3(0, 15.2, 0), 0.0))
	_add(PixelArt.box(Vector3(0.5, 0.08, 0.08), dark, at + Vector3(0, 15.35, 0), 0.0))
	_obstacles.append(Vector3(at.x, 1.9, at.z))
	var light := OmniLight3D.new()
	light.light_color = Color("#ffcf9e")
	light.light_energy = 1.4
	light.omni_range = 4.0
	light.position = at + Vector3(0, 10.4, 0)
	light.set_meta("keep", true)
	add_child(light)


# ---------- roads and the cleanup ----------

func _on_road(x: float, z: float, extra: float) -> bool:
	for s in _roads:
		var c: float = s["c"]
		var w: float = s["w"]
		var across := x if s["axis"] == "x" else z
		var along := z if s["axis"] == "x" else x
		if absf(across - c) < w / 2.0 + extra and along > s["from"] - extra and along < s["to"] + extra:
			return true
	return false


func _build_roads() -> void:
	var sp: float = main.tuning.grid_spacing
	var rr: float = main.village.island_radius - 2.2
	var lines := [[-sp / 2.0, 1.0], [sp / 2.0, 1.0], [-(sp + 4.9), 1.4], [sp + 4.9, 1.4]]
	for axis in ["x", "z"]:
		for l in lines:
			var c: float = l[0]
			var w: float = l[1]
			if absf(c) >= rr:
				continue
			var half := sqrt(rr * rr - c * c)
			_roads.append({"axis": axis, "c": c, "w": w, "from": -half, "to": half})
	for s in _roads:
		var length: float = s["to"] - s["from"]
		var mid: float = (s["to"] + s["from"]) / 2.0
		var size := Vector3(s["w"], 0.05, length) if s["axis"] == "x" else Vector3(length, 0.05, s["w"])
		var pos := Vector3(s["c"], 0.03, mid) if s["axis"] == "x" else Vector3(mid, 0.03, s["c"])
		var road := PixelArt.box(size, _road_mat, pos, 0.0)
		road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(road)
	# Clear the old clutter: the well, and anything on the ground that sits on a road.
	for ch in main.village.get_children():
		if not ch is Node3D:
			continue
		var p: Vector3 = ch.position
		if Vector2(p.x + 3.6, p.z - 12.6).length() < 1.3:
			ch.visible = false
		elif p.y < 4.0 and p.y > -0.3 and Vector2(p.x, p.z).length() < main.village.island_radius - 1.9 and _on_road(p.x, p.z, 0.9) and not _in_building(p.x, p.z, 0.15):
			ch.visible = false
	for ch in main.ambient.get_children():
		if ch is Node3D and ch.position.y < 0.6 and _on_road(ch.position.x, ch.position.z, 0.2):
			ch.visible = false


## Free spots beside the roads, facing them: [{pos, face}].
func _roadside(off: float, step: float) -> Array:
	var out := []
	for s in _roads:
		var along: float = s["from"] + step / 2.0
		while along < s["to"] - 1.0:
			for side in [-1.0, 1.0]:
				var across: float = s["c"] + side * (s["w"] / 2.0 + off)
				var p := Vector3(across, 0, along) if s["axis"] == "x" else Vector3(along, 0, across)
				var face := Vector3(-side, 0, 0) if s["axis"] == "x" else Vector3(0, 0, -side)
				if Vector2(p.x, p.z).length() < main.village.island_radius - 2.6 and not _in_building(p.x, p.z, off * 0.7) and not _on_road(p.x, p.z, 0.25):
					out.append({"pos": p, "face": face})
			along += step
	return out


func _free(p: Vector3, r: float) -> bool:
	for q in _placed:
		if Vector2(p.x - q.x, p.z - q.z).length() < r + q.y:
			return false
	return true


func _take(p: Vector3, r: float) -> void:
	_placed.append(Vector3(p.x, r, p.z))
	_obstacles.append(Vector3(p.x, r * 0.8, p.z))
	# Trees and flowers make room.
	for ch in main.village.get_children():
		if ch is Node3D and ch.position.y < 4.0 and Vector2(ch.position.x, ch.position.z).length() < main.village.island_radius - 1.9 and Vector2(ch.position.x - p.x, ch.position.z - p.z).length() < r + 0.4 and not _in_building(ch.position.x, ch.position.z, 0.15):
			ch.visible = false


func _holder(at: Vector3, face: Vector3) -> Node3D:
	var n := Node3D.new()
	_add(n)
	n.position = at
	n.rotation.y = atan2(face.x, face.z)
	return n


# ---------- little things ----------

func _stall_colors() -> Array:
	match season:
		"christmas":
			return ["#d9483b", "#f4f2f8"]
		"halloween":
			return ["#e8873f", "#5a3a8a"]
		"easter", "spring":
			return ["#f7c4d8", "#f4f2f8"]
		"autumn":
			return ["#c8674a", "#e0a84a"]
	return ["#f3ead8", "#c8674a"]


func _goods() -> Array:
	match season:
		"christmas":
			return ["gift", "#d9483b", "#4f7d45", "#e0a84a"]
		"halloween":
			return ["pumpkin", "#e8873f", "#5a3a8a"]
		"easter":
			return ["egg"] + PASTEL
		"autumn":
			return ["fruit", "#e8873f", "#b8442c", "#8a5a3c", "#e0a84a"]
		"winter":
			return ["fruit", "#8a5a3c", "#6b4a35", "#e0a84a"]
	return ["fruit", "#f2d64a", "#e8873f", "#d9483b", "#7fa37a"]


func _stall(at: Vector3, face: Vector3) -> void:
	var n := _holder(at, face)
	var wood := PixelArt.toon(Color.WHITE, "wood")
	n.add_child(PixelArt.box(Vector3(1.8, 0.1, 0.8), wood, Vector3(0, 0.8, 0), 0.03))
	n.add_child(PixelArt.box(Vector3(1.8, 0.72, 0.05), wood, Vector3(0, 0.42, 0.38), 0.03))
	for x in [-0.85, 0.85]:
		for z in [-0.36, 0.36]:
			n.add_child(PixelArt.box(Vector3(0.06, 2.1 if z < 0 else 1.8, 0.06), wood, Vector3(x, 1.05 if z < 0 else 0.9, z), 0.02))
	var cols := _stall_colors()
	for k in 5:
		var stripe := PixelArt.box(Vector3(0.38, 0.04, 1.15), _plain(Color(cols[k % 2])), Vector3(-0.76 + k * 0.38, 1.95, 0.05), 0.02)
		stripe.rotation.x = 0.3
		n.add_child(stripe)
	var goods := _goods()
	var kind: String = goods[0]
	for k in 12:
		var c := Color(goods[1 + _rng.randi() % (goods.size() - 1)])
		var p := Vector3(_rng.randf_range(-0.75, 0.75), 0.9, _rng.randf_range(-0.25, 0.3))
		match kind:
			"gift":
				n.add_child(PixelArt.box(Vector3.ONE * 0.16, _plain(c), p + Vector3(0, 0.03, 0), 0.015))
			"pumpkin":
				var pk := PixelArt.ball(0.13, _plain(c), p + Vector3(0, 0.05, 0), 0.02, 8)
				pk.scale = Vector3(1, 0.75, 1)
				n.add_child(pk)
			"egg":
				var e := PixelArt.ball(0.07, _plain(c), p + Vector3(0, 0.03, 0), 0.015, 8)
				e.scale = Vector3(1, 1.35, 1)
				n.add_child(e)
			_:
				n.add_child(PixelArt.ball(0.08, _plain(c), p, 0.015, 6))
	n.add_child(PixelArt.box(Vector3(0.4, 0.3, 0.4), wood, Vector3(1.15, 0.15, 0.1), 0.02))
	var front := n.to_global(Vector3(0, 0, 1.3))
	stalls.append({"pos": n.to_global(Vector3(0, 0, 0)), "front": front})
	var v = Villager.new()
	_add(v)
	v.position = n.to_global(Vector3(0, 0, -0.75))
	v.setup(_rng, false, self, season, true)
	v._face = front
	v.rotation.y = n.rotation.y
	people.append(v)


func _cart(at: Vector3, face: Vector3) -> void:
	var n := _holder(at, face)
	n.rotation.y += PI / 2.0
	var wood := PixelArt.toon(Color.WHITE, "wood")
	var dark := _plain(Color("#5a4038"))
	n.add_child(PixelArt.box(Vector3(1.4, 0.22, 0.85), wood, Vector3(0, 0.6, 0), 0.03))
	for z in [-0.42, 0.42]:
		n.add_child(PixelArt.box(Vector3(1.4, 0.25, 0.05), wood, Vector3(0, 0.82, z), 0.02))
		var wheel := PixelArt.cylinder(0.36, 0.36, 0.08, 10, dark, Vector3(0, 0.36, z + signf(z) * 0.08), 0.03)
		wheel.rotation.x = PI / 2.0
		n.add_child(wheel)
	for z in [-0.3, 0.3]:
		var h := PixelArt.box(Vector3(1.1, 0.05, 0.05), wood, Vector3(-1.15, 0.45, z), 0.015)
		h.rotation.z = 0.3
		n.add_child(h)
	var load_kind := _rng.randi() % 3
	for k in 6:
		var p := Vector3(_rng.randf_range(-0.5, 0.5), 0.85, _rng.randf_range(-0.25, 0.25))
		if season == "christmas" and k < 3:
			n.add_child(PixelArt.cylinder(0.0, 0.22, 0.6, 8, _plain(Color("#3f6f45")), p + Vector3(0, 0.3, 0), 0.02))
		elif season == "halloween" or (season == "autumn" and load_kind == 0):
			var pk := PixelArt.ball(0.17, _plain(Color("#e8873f")), p + Vector3(0, 0.1, 0), 0.02, 8)
			pk.scale = Vector3(1, 0.75, 1)
			n.add_child(pk)
		elif load_kind == 1:
			n.add_child(PixelArt.cylinder(0.12, 0.1, 0.3, 8, _plain(Color("#c06a45")), p + Vector3(0, 0.15, 0), 0.015))
			n.add_child(PixelArt.ball(0.14, PixelArt.glow(Color(PASTEL[k % PASTEL.size()])), p + Vector3(0, 0.36, 0), 0.0, 6))
		else:
			n.add_child(PixelArt.box(Vector3(0.32, 0.26, 0.32), wood, p + Vector3(0, 0.13, 0), 0.02))


func _bench(at: Vector3, face: Vector3) -> void:
	var n := _holder(at, face)
	var wood := PixelArt.toon(Color.WHITE, "wood")
	n.add_child(PixelArt.box(Vector3(1.2, 0.07, 0.36), wood, Vector3(0, 0.42, 0), 0.02))
	n.add_child(PixelArt.box(Vector3(1.2, 0.3, 0.05), wood, Vector3(0, 0.68, -0.17), 0.02))
	for x in [-0.5, 0.5]:
		n.add_child(PixelArt.box(Vector3(0.06, 0.42, 0.3), _plain(Color("#3b3550")), Vector3(x, 0.21, 0), 0.015))
	if season == "winter" or season == "christmas":
		n.add_child(PixelArt.box(Vector3(1.15, 0.06, 0.34), _plain(Color("#f4f6fa")), Vector3(0, 0.48, 0), 0.0))


func _barrels(at: Vector3, face: Vector3) -> void:
	var n := _holder(at, face)
	var wood := PixelArt.toon(Color.WHITE, "wood")
	for k in 2:
		var p := Vector3(-0.28 + k * 0.56, 0, _rng.randf_range(-0.1, 0.1))
		n.add_child(PixelArt.cylinder(0.24, 0.22, 0.62, 10, wood, p + Vector3(0, 0.31, 0), 0.025))
		for y in [0.12, 0.5]:
			n.add_child(PixelArt.cylinder(0.25, 0.25, 0.04, 10, _plain(Color("#3b3550")), p + Vector3(0, y, 0), 0.0))
	n.add_child(PixelArt.box(Vector3(0.4, 0.34, 0.4), wood, Vector3(0.1, 0.17, 0.5), 0.02))


func _planter(at: Vector3, face: Vector3) -> void:
	var n := _holder(at, face)
	n.add_child(PixelArt.box(Vector3(1.0, 0.36, 0.4), _plain(Color("#c06a45")), Vector3(0, 0.18, 0), 0.025))
	if season == "winter" or season == "christmas":
		n.add_child(PixelArt.box(Vector3(0.96, 0.12, 0.36), _plain(Color("#f4f6fa")), Vector3(0, 0.4, 0), 0.0))
		return
	n.add_child(PixelArt.box(Vector3(0.9, 0.2, 0.3), _plain(Color(Look.current["foliage"][1])), Vector3(0, 0.44, 0), 0.02))
	var cols := PASTEL if season == "spring" or season == "easter" else ["#ff9fb8", "#ffe38a", "#f4f2f8", "#e86a5a"]
	for k in 7:
		n.add_child(PixelArt.ball(0.06, PixelArt.glow(Color(cols[k % cols.size()])), Vector3(-0.4 + k * 0.13, 0.57, _rng.randf_range(-0.08, 0.08)), 0.0, 6))


func _street_lamp(at: Vector3) -> void:
	var dark := _plain(Color("#2a2440"))
	_add(PixelArt.box(Vector3(0.08, 2.1, 0.08), dark, at + Vector3(0, 1.05, 0), 0.015))
	_add(PixelArt.box(Vector3(0.26, 0.32, 0.26), PixelArt.glow(Color("#ffd9a0")), at + Vector3(0, 2.25, 0), 0.025))
	_add(PixelArt.halo(1.1, Color("#ffb765"), at + Vector3(0, 2.25, 0)))
	_add(PixelArt.box(Vector3(0.34, 0.06, 0.34), dark, at + Vector3(0, 2.44, 0), 0.0))
	if season == "christmas":
		_add(PixelArt.ball(0.15, _plain(Color("#3f6f45")), at + Vector3(0, 1.8, 0.0), 0.02, 8))
		_add(PixelArt.ball(0.06, PixelArt.glow(Color("#d9483b")), at + Vector3(0, 1.66, 0.14), 0.0, 6))


func _place_little_things() -> void:
	var spots := _roadside(0.95, 2.6)
	# Shuffle (seeded), then place by size: stalls first.
	for i in range(spots.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var tmp = spots[i]
		spots[i] = spots[j]
		spots[j] = tmp
	var plan := ["stall", "stall", "stall", "stall", "cart", "cart", "cart", "bench", "bench", "bench", "bench",
		"barrels", "barrels", "barrels", "planter", "planter", "planter", "planter", "planter"]
	for what in plan:
		var r := 1.7 if what == "stall" else (1.2 if what == "cart" else 0.8)
		var off := 0.6 if what == "stall" else 0.0
		for s in spots:
			var p: Vector3 = s["pos"] + s["face"] * -off
			if _free(p, r) and not _in_building(p.x, p.z, r * 0.6):
				_take(p, r)
				match what:
					"stall":
						_stall(p, s["face"])
					"cart":
						_cart(p, s["face"])
					"bench":
						_bench(p, s["face"])
					"barrels":
						_barrels(p, s["face"])
					"planter":
						_planter(p, s["face"])
				break
	# Street lamps along the outer road.
	var lamps := _roadside(0.35, 5.0)
	var count := 0
	for s in lamps:
		if count >= 10:
			break
		var p: Vector3 = s["pos"]
		if _free(p, 0.3) and absf(p.x) + absf(p.z) > 10.0:
			_take(p, 0.3)
			_street_lamp(p)
			count += 1


# ---------- seasons ----------

func _scatter_ground(n: int, make: Callable) -> void:
	for k in n:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(1.5, main.village.island_radius - 1.8)
		var x := cos(a) * d
		var z := sin(a) * d
		if not _in_building(x, z, 0.2) and not _on_road(x, z, 0.1):
			make.call(Vector3(x, 0, z))


func _egg(at: Vector3) -> void:
	var e := PixelArt.ball(0.11, _plain(Color(PASTEL[_rng.randi() % PASTEL.size()])), at + Vector3(0, 0.12, 0), 0.015, 8)
	e.scale = Vector3(1, 1.35, 1)
	_add(e)


func _flower(at: Vector3) -> void:
	var cols := PASTEL + ["#ffffff"]
	_add(PixelArt.box(Vector3.ONE * 0.12, PixelArt.glow(Color(cols[_rng.randi() % cols.size()])), at + Vector3(0, 0.08, 0), 0.0))


func _leaves(at: Vector3) -> void:
	for k in 7:
		var b := PixelArt.box(Vector3(0.22, 0.03, 0.16), _plain(Color(Look.current["foliage"][_rng.randi() % 4])), at + Vector3(_rng.randf_range(-0.4, 0.4), 0.03 + k * 0.01, _rng.randf_range(-0.4, 0.4)), 0.0)
		b.rotation.y = _rng.randf() * TAU
		_add(b)


func _pumpkin(at: Vector3, s: float = 1.0, lit: bool = true) -> void:
	var pk := PixelArt.ball(0.3 * s, _plain(Color("#e8873f")), at + Vector3(0, 0.22 * s, 0), 0.03, 10)
	pk.scale = Vector3(1, 0.75, 1)
	_add(pk)
	_add(PixelArt.box(Vector3(0.05, 0.12, 0.05) * s, _plain(Color("#4f7d45")), at + Vector3(0, 0.48 * s, 0), 0.015))
	if lit:
		var glow := PixelArt.glow(Color("#ffd36b"))
		for side in [-1.0, 1.0]:
			_add(PixelArt.box(Vector3(0.07, 0.07, 0.03) * s, glow, at + Vector3(side * 0.1 * s, 0.27 * s, 0.29 * s), 0.0))
		_add(PixelArt.box(Vector3(0.18, 0.04, 0.03) * s, glow, at + Vector3(0, 0.14 * s, 0.29 * s), 0.0))


func _bat() -> void:
	var ink := PixelArt.glow(Color("#1a1630"))
	var bat := Node3D.new()
	_add(bat)
	for side in [-1.0, 1.0]:
		var wing := Node3D.new()
		bat.add_child(wing)
		wing.add_child(PixelArt.box(Vector3(0.36, 0.03, 0.2), ink, Vector3(side * 0.2, 0, 0), 0.0))
		wing.set_meta("side", side)
	bat.add_child(PixelArt.ball(0.1, ink, Vector3.ZERO, 0.0, 8))
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(5.0, 20.0)
	_movers.append({"node": bat, "kind": "bat", "at": Vector3(d, _rng.randf_range(8.0, 14.0), a), "phase": _rng.randf() * TAU})


func _process(delta: float) -> void:
	if Settings.get_value("access/reduce_motion"):
		return
	_time += delta
	for m in _movers:
		var node: Node3D = m["node"]
		var at: Vector3 = m["at"]
		var phase: float = m["phase"]
		if m["kind"] == "bat":
			var a := at.z + _time * 0.35
			node.position = Vector3(cos(a) * at.x, at.y + sin(_time * 1.3 + phase) * 0.8, sin(a) * at.x)
			node.rotation.y = -a
			for wing in node.get_children():
				if wing.has_meta("side"):
					wing.rotation.z = float(wing.get_meta("side")) * sin(_time * 14.0 + phase) * 0.7
		else:
			node.position.y = at.y + sin(_time * 1.1 + phase) * 0.07
			node.rotation.z = sin(_time * 0.9 + phase) * 0.05


func _snowman(at: Vector3) -> void:
	var snow := _plain(Color("#f4f6fa"))
	_add(PixelArt.ball(0.42, snow, at + Vector3(0, 0.38, 0), 0.03, 10))
	_add(PixelArt.ball(0.3, snow, at + Vector3(0, 0.95, 0), 0.03, 10))
	_add(PixelArt.ball(0.2, snow, at + Vector3(0, 1.38, 0), 0.03, 10))
	var nose := PixelArt.cylinder(0.0, 0.04, 0.18, 6, _plain(Color("#e8873f")), at + Vector3(0, 1.38, 0.26), 0.0)
	nose.rotation.x = PI / 2.0
	_add(nose)
	_add(PixelArt.cylinder(0.14, 0.14, 0.22, 8, _plain(Color("#2a2440")), at + Vector3(0, 1.62, 0), 0.02))
	_add(PixelArt.cylinder(0.2, 0.2, 0.03, 8, _plain(Color("#2a2440")), at + Vector3(0, 1.51, 0), 0.0))
	_add(PixelArt.cylinder(0.2, 0.22, 0.07, 10, _plain(Color("#d9483b")), at + Vector3(0, 1.2, 0), 0.0))


func _xmas_tree(at: Vector3) -> void:
	var green := _plain(Color("#3f6f45"))
	_add(PixelArt.box(Vector3(0.3, 0.6, 0.3), _plain(Color("#6b4a35")), at + Vector3(0, 0.3, 0), 0.02))
	var tiers := [[1.5, 1.4, 1.2], [1.15, 1.2, 2.1], [0.8, 1.0, 2.85]]
	for t in tiers:
		_add(PixelArt.cylinder(0.0, t[0], t[1], 10, green, at + Vector3(0, t[2], 0), 0.04))
	_add(PixelArt.ball(0.2, PixelArt.glow(Color("#ffe066")), at + Vector3(0, 3.5, 0), 0.0, 6))
	var cols := ["#d9483b", "#ffd88a", "#7fb0f0", "#f4f2f8"]
	for k in 26:
		var y := _rng.randf_range(0.7, 3.2)
		var r: float = (3.4 - y) * 0.42
		var a := _rng.randf() * TAU
		_add(PixelArt.ball(0.07, PixelArt.glow(Color(cols[k % cols.size()])), at + Vector3(cos(a) * r, y, sin(a) * r), 0.0, 6))
	for k in 5:
		var a := _rng.randf() * TAU
		_add(PixelArt.box(Vector3(0.3, 0.24, 0.3), _plain(Color(cols[k % 3])), at + Vector3(cos(a) * 1.0, 0.12, sin(a) * 1.0), 0.02))
	_obstacles.append(Vector3(at.x, 1.6, at.z))
	play_spots.append(at)


func _alley_lines(colors: Array, every: int, kind: String) -> void:
	var k := 0
	for s in _roads:
		if s["w"] > 1.2:
			continue
		var along: float = s["from"] + 2.0
		while along < s["to"] - 2.0:
			k += 1
			if k % every == 0:
				var c: float = s["c"]
				var a := Vector3(c - 1.4, 3.1, along) if s["axis"] == "x" else Vector3(along, 3.1, c - 1.4)
				var b := Vector3(c + 1.4, 3.1, along) if s["axis"] == "x" else Vector3(along, 3.1, c + 1.4)
				if kind == "bunting":
					_bunting(a, b, 6, colors)
				else:
					_bulbs(a, b, 7, 0.35, colors)
			along += 2.2


func _dress_season() -> void:
	match season:
		"spring":
			_scatter_ground(160, _flower)
			_alley_lines(PASTEL, 4, "bunting")
		"summer":
			_alley_lines([BULB], 4, "bulbs")
		"autumn":
			_scatter_ground(18, _leaves)
			_scatter_ground(6, func(p): _pumpkin(p, 0.9, false))
			_alley_lines([Color("#e0a84a"), Color("#c8674a")], 5, "bulbs")
		"winter", "christmas":
			var snow := _plain(Look.c("snow"))
			for b in main.village.playable():
				# A loose blanket with the tiles peeking out around it. Everything on the
				# roof from here on (robots, broken slates) stands on top of the snow.
				var shape := PixelArt.loose_rect(b.size - Vector2(1.5, 1.5), _rng, 0.16, 1.1)
				_add(PixelArt.slab(shape, SNOW_DEPTH, snow, Vector3(b.center.x, b.top, b.center.z), 0.035))
				b.top += SNOW_DEPTH
			var placed := 0
			for tries in 40:
				if placed >= 2:
					break
				var p := _ground_spot(4.0, main.village.island_radius - 3.0, _rng.randf() * TAU)
				if _free(p, 0.8):
					_take(p, 0.8)
					_snowman(p)
					placed += 1
			if season == "christmas":
				_alley_lines([Color("#d9483b"), Color("#ffd88a"), Color("#4f9d5a")], 2, "bulbs")
				var spot := _ground_spot(5.0, 9.0, 0.785)
				if variant == "piazza":
					spot = play_spots[0] + Vector3(-2.6, 0, 1.6)
				_take(spot, 1.6)
				_xmas_tree(spot)
		"halloween":
			_alley_lines([Color("#e8873f"), Color("#9a6bd6")], 2, "bulbs")
			_scatter_ground(10, func(p): _pumpkin(p))
			for b in main.village.buildings:
				if b.has_meta("gone"):
					continue
				var spot = main.village.rand_spot(b, 1.2, 0.6, true)
				if spot != null:
					_pumpkin(Vector3(spot.x, b.top, spot.z), 0.8)
			for k in 16:
				_bat()
		"easter":
			_scatter_ground(70, _egg)
			_scatter_ground(80, _flower)
			_alley_lines(PASTEL, 3, "bunting")
			var big := _ground_spot(5.0, 10.0, 0.785)
			if variant == "piazza":
				big = play_spots[0] + Vector3(-2.6, 0, 1.6)
			_take(big, 1.0)
			var egg := PixelArt.ball(0.55, _plain(Color("#f7c4d8")), big + Vector3(0, 0.7, 0), 0.04, 12)
			egg.scale = Vector3(1, 1.35, 1)
			_add(egg)
			for y in [0.45, 0.75, 1.05]:
				_add(PixelArt.cylinder(0.5 - absf(y - 0.75) * 0.3, 0.52 - absf(y - 0.75) * 0.3, 0.08, 12, _plain(Color(PASTEL[int(y * 10) % PASTEL.size()])), big + Vector3(0, y, 0), 0.0))
			play_spots.append(big)


# ---------- the five villages ----------

func _hide_building(gone) -> void:
	gone.set_meta("gone", true)
	main.village.retire_building(gone)
	for ch in main.village.get_children():
		if ch is Node3D and ch.position.y > 0.05 and absf(ch.position.x - gone.center.x) < gone.size.x / 2.0 + 0.3 and absf(ch.position.z - gone.center.z) < gone.size.y / 2.0 + 0.3:
			ch.visible = false
	for h in main.holes:
		if h.building == gone:
			h.visible = false
	for r in main.robots:
		if r.building == gone:
			r.visible = false


func _build_variant() -> Dictionary:
	var v: Array = main.village.buildings
	match variant:
		"terraces":
			_campanile(_ground_spot(12.0, 15.5, -2.4))
			if season == "summer" or season == "festa":
				for k in [0, 2, 6, 8]:
					var b = v[k]
					_bulbs(Vector3(b.center.x - b.size.x / 2.0, b.top + 1.4, b.center.z - b.size.y / 2.0), Vector3(b.center.x + b.size.x / 2.0, b.top + 1.4, b.center.z - b.size.y / 2.0), 9, 0.4)
			return {"zoom": 1, "focus": Vector3(-3, 6, -3)}
		"piazza":
			var gone = v[8]
			var c := Vector3(gone.center.x, 0, gone.center.z)
			_hide_building(gone)
			for ch in main.village.get_children():
				if ch is Node3D and Vector2(ch.position.x - c.x, ch.position.z - c.z).length() < 5.0:
					ch.visible = false
			for ch in main.ambient.get_children():
				if ch is Node3D and Vector2(ch.position.x - c.x, ch.position.z - c.z).length() < 5.0:
					ch.visible = false
			_add(PixelArt.cylinder(4.0, 4.0, 0.12, 16, _road_mat, c + Vector3(0, 0.06, 0), 0.03))
			_add(PixelArt.cylinder(1.8, 1.9, 0.7, 12, PixelArt.toon(Color("#e8dcc4")), c + Vector3(0, 0.35, 0), 0.05))
			_add(PixelArt.cylinder(1.55, 1.55, 0.06, 12, PixelArt.glow(Color("#dfe8f2") if season == "winter" or season == "christmas" else Color("#5f8fc9")), c + Vector3(0, 0.66, 0), 0.0))
			_add(PixelArt.cylinder(0.22, 0.3, 1.8, 8, PixelArt.toon(Color("#e8dcc4")), c + Vector3(0, 1.4, 0), 0.04))
			_add(PixelArt.cylinder(0.8, 0.3, 0.35, 10, PixelArt.toon(Color("#e8dcc4")), c + Vector3(0, 2.3, 0), 0.04))
			_add(PixelArt.ball(0.28, PixelArt.glow(Color("#a9cdf2")), c + Vector3(0, 2.6, 0), 0.0, 8))
			_obstacles.append(Vector3(c.x, 2.1, c.z))
			_placed.append(Vector3(c.x, 4.2, c.z))
			play_spots.append(c)
			for a in [0.4, 1.9, 3.5, 5.0]:
				var lp := c + Vector3(cos(a) * 3.4, 0, sin(a) * 3.4)
				_lemon_pot(lp, 0.8)
				_obstacles.append(Vector3(lp.x, 0.5, lp.z))
			for k in [5, 7, 4]:
				var nb = v[k]
				var edge := Vector3(nb.center.x, nb.top + 0.3, nb.center.z).lerp(c, 0.45)
				edge.y = nb.top + 0.3
				_bulbs(edge, c + Vector3(0, 3.6, 0), 9, 0.5, [Color("#d9483b"), BULB] if season == "christmas" else [BULB])
			return {"zoom": 3, "focus": c + Vector3(-2.0, 2.5, -2.0)}
		"harbour":
			var water := Color("#4b6480") if season == "winter" or season == "christmas" else Color("#3a5468")
			_add(PixelArt.cylinder(70.0, 70.0, 0.2, 32, PixelArt.toon(water), Vector3(0, -0.5, 0), 0.0))
			var wave := PixelArt.glow(Color("#7d93b8"))
			for k in 160:
				var a := _rng.randf() * TAU
				var r: float = _rng.randf_range(main.village.island_radius + 1.5, 45.0)
				var wv := PixelArt.box(Vector3(_rng.randf_range(0.6, 1.6), 0.02, 0.07), wave, Vector3(cos(a) * r, -0.38, sin(a) * r), 0.0)
				wv.rotation.y = 0.785
				_add(wv)
			var lh := _ground_spot(15.0, 17.5, 0.6)
			_add(PixelArt.cylinder(1.0, 1.4, 9.0, 12, PixelArt.toon(Color("#f3ead8")), lh + Vector3(0, 4.5, 0), 0.05))
			for y in [2.2, 5.0]:
				_add(PixelArt.cylinder(1.25 - y * 0.03, 1.3 - y * 0.03, 1.1, 12, _plain(TERRACOTTA), lh + Vector3(0, y, 0), 0.04))
			_add(PixelArt.cylinder(1.5, 1.5, 0.25, 12, _plain(Color("#3b3550")), lh + Vector3(0, 9.1, 0), 0.04))
			_add(PixelArt.cylinder(0.8, 0.8, 1.2, 8, PixelArt.glow(Color("#ffe7a0")), lh + Vector3(0, 9.8, 0), 0.04))
			_add(PixelArt.cylinder(0.02, 1.1, 1.2, 8, _plain(TERRACOTTA), lh + Vector3(0, 11.0, 0), 0.04))
			_obstacles.append(Vector3(lh.x, 1.8, lh.z))
			_placed.append(Vector3(lh.x, 1.8, lh.z))
			var beam := OmniLight3D.new()
			beam.light_color = Color("#ffe7a0")
			beam.light_energy = 2.0
			beam.omni_range = 9.0
			beam.position = lh + Vector3(0, 9.8, 0)
			beam.set_meta("keep", true)
			add_child(beam)
			for k in 5:
				var a := 0.2 + k * 0.45
				var r: float = main.village.island_radius + _rng.randf_range(3.0, 8.0)
				var boat := Node3D.new()
				_add(boat)
				boat.position = Vector3(cos(a) * r, -0.35, sin(a) * r)
				boat.rotation.y = _rng.randf() * TAU
				_movers.append({"node": boat, "kind": "boat", "at": boat.position, "phase": _rng.randf() * TAU})
				boat.add_child(PixelArt.box(Vector3(2.4, 0.5, 0.95), PixelArt.toon(Color.WHITE, "wood"), Vector3(0, 0.2, 0), 0.04))
				boat.add_child(PixelArt.box(Vector3(2.5, 0.12, 1.05), _plain(Color(["#7fb0c9", "#f2c3b0", "#f4dc96"][k % 3])), Vector3(0, 0.5, 0), 0.03))
				boat.add_child(PixelArt.box(Vector3(0.08, 2.2, 0.08), _plain(Color("#6b4a35")), Vector3(0.2, 1.6, 0), 0.02))
				var sail := PrismMesh.new()
				sail.left_to_right = 0.0
				sail.size = Vector3(1.0, 1.8, 0.03)
				boat.add_child(PixelArt._instance(sail, _plain(Color("#f3ead8")), Vector3(0.75, 1.7, 0), sail.size, 0.02))
				boat.add_child(PixelArt.ball(0.1, PixelArt.glow(BULB), Vector3(0.2, 2.75, 0), 0.0, 6))
			return {"zoom": 1, "focus": Vector3(6, 1, 5)}
		"pitched":
			# Pitched tegole on the four edge cottages; the corners and the middle keep
			# their flat roofs, which is where the robots and the broken slates are.
			for i in PITCHED:
				var b = v[i]
				main.village.retire_building(b, 2.6)
				for ch in main.village.get_children():
					# A corner tower stands beside the roof: it keeps its hat.
					if ch is Node3D and not ch.has_meta("tower") and ch.position.y > b.top - 0.05 and absf(ch.position.x - b.center.x) < b.size.x / 2.0 + 0.3 and absf(ch.position.z - b.center.z) < b.size.y / 2.0 + 0.3:
						ch.visible = false
				var mesh := PrismMesh.new()
				var along_x: bool = b.size.x >= b.size.y
				mesh.size = Vector3(b.size.x + 0.5, 2.0, b.size.y + 0.5) if along_x else Vector3(b.size.y + 0.5, 2.0, b.size.x + 0.5)
				var roof := PixelArt._instance(mesh, PixelArt.toon(Color.WHITE, "brick", "slate"), Vector3.ZERO, mesh.size, 0.06)
				_add(roof)
				roof.position = Vector3(b.center.x, b.top + 1.0, b.center.z)
				roof.rotation.y = 0.0 if along_x else PI / 2.0
				roof.rotation.y += PI / 2.0
				if Look.snowy():
					# Snow lies along the ridge and leaves the lowest tiles bare.
					var white := PrismMesh.new()
					white.size = Vector3(mesh.size.x * 0.8, mesh.size.y * 0.8, mesh.size.z - 0.3)
					var cover := PixelArt._instance(white, PixelArt.toon(Look.c("snow")), Vector3.ZERO, white.size, 0.05)
					_add(cover)
					cover.position = Vector3(b.center.x, b.top + 2.12 - white.size.y / 2.0, b.center.z)
					cover.rotation = roof.rotation
				_add(PixelArt.box(Vector3(0.9, 1.6, 0.9), PixelArt.toon(Color.WHITE, "brick"), Vector3(b.center.x + 1.2, b.top + 1.6, b.center.z - 0.8), 0.04))
				_add(PixelArt.box(Vector3(1.1, 0.2, 1.1), _plain(TERRACOTTA), Vector3(b.center.x + 1.2, b.top + 2.5, b.center.z - 0.8), 0.03))
			return {"zoom": 2, "focus": Vector3(0, 3, 0)}
		"festa":
			for i in v.size():
				var b = v[i]
				if i % 3 != 2 and i + 1 < v.size():
					var n = v[i + 1]
					var a := Vector3(b.center.x, b.top + 1.3, b.center.z + b.size.y / 2.0 - 0.3)
					var e := Vector3(n.center.x, n.top + 1.3, n.center.z - n.size.y / 2.0 + 0.3)
					if i % 2 == 0 and season != "winter" and season != "christmas":
						_laundry(a, e, 6)
					else:
						_bunting(a, e, 9, [TERRACOTTA, Color("#f4dc96"), Color("#7fb0c9"), Color("#ffffff")])
				if i + 3 < v.size():
					var n2 = v[i + 3]
					_bulbs(Vector3(b.center.x + b.size.x / 2.0 - 0.3, b.top + 1.2, b.center.z), Vector3(n2.center.x - n2.size.x / 2.0 + 0.3, n2.top + 1.2, n2.center.z), 11, 0.6)
			for b in v:
				_lemon_pot(Vector3(b.center.x - b.size.x / 2.0 + 0.9, b.top, b.center.z + b.size.y / 2.0 - 0.9), 0.7)
			return {"zoom": 3, "focus": Vector3(v[4].center.x + 4.8, 2.0, v[4].center.z + 4.8)}
	return {"zoom": 2, "focus": Vector3.ZERO}


func _spawn_people(adults: int, kids: int) -> void:
	for k in adults + kids:
		var v = Villager.new()
		_add(v)
		v.position = walk_target(_rng)
		v.setup(_rng, k >= adults, self, season)
		people.append(v)
