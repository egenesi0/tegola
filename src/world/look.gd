extends RefCounted
## The art direction in one place: "Ink & lantern". Palette, ink, light and paper,
## plus the seasonal changes (Seasons picks which one applies today).
## Call set_season() before the village is built: materials read `current` once.

## Soft noise for the washes, hatching and paper (made by tools/art/make_noise.py).
const NOISE: Texture2D = preload("res://assets/shaders/noise.png")

const BASE := {
	# night and light
	"bg": "#2a3d6b", "ambient": "#8592c2", "ambient_e": 0.68,
	"sun": "#b4c0ff", "sun_e": 1.0,
	"lamp": "#ffcf9e", "lamp_e": 1.3, "lamp_range": 3.6,
	# paper overlay
	"paper": "#fbf3e4", "grain": 0.05, "weave": 0.03, "vignette": 0.34,
	# ink
	"ink": "#1a1630", "wobble": 0.7,
	"hatch": 0.6, "spacing": 9.0, "wash": 0.22,
	# surfaces, by the old pixel-texture kind
	"slate": "#c8674a", "slate_top": "#cf6b4c", "tiles": 0.6,
	# snow lying on roofs, benches and planters (winter and Christmas)
	"snow": "#f1f4fa",
	"brick": "#efe0c2", "alt1": "#f2c3b0", "alt2": "#f4dc96",
	"wood": "#8a5a3c", "grass": "#6e9867", "dirt": "#b49372", "door": "#4f7f86",
	"road": "#d3c29e",
	# plain-colour props the world code asks for by their old pixel-art colour
	"foliage": ["#5f8f4f", "#76a35a", "#4f7d45", "#8cb866"],
	"trunk": "#6b4a35", "pot": "#c06a45", "leaf": "#5f8f4f",
}
## The old pixel-art colours, in the order of BASE["foliage"].
const OLD_FOLIAGE := ["#f5a9c8", "#f7c4d8", "#e58fb5", "#ffd1e3"]

const WINTER := {"bg": "#24346a", "grass": "#dfe7f2", "road": "#dfe4ea",
	"foliage": ["#e9eef4", "#dfe6ee", "#cfd9e3", "#f3f6f9"], "ambient": "#8a96c8", "ambient_e": 0.72, "sun": "#c9d6ff", "leaf": "#dfe6ee"}
const SEASONS := {
	"summer": {},
	"spring": {"bg": "#2e4377", "grass": "#7fb069", "foliage": ["#f4b6c8", "#f7d0dc", "#a8d47f", "#f9e2ea"], "ambient": "#8f94c6"},
	"autumn": {"bg": "#2c3860", "grass": "#8f9a5a", "foliage": ["#d9762f", "#e8a33a", "#b8442c", "#cf8a3a"], "ambient": "#9085b0", "sun": "#c9b6ff", "leaf": "#cf8a3a"},
	"winter": WINTER,
	"christmas": WINTER,
	"halloween": {"bg": "#302452", "grass": "#5e7a55", "foliage": ["#b8442c", "#8a4a2c", "#d9762f", "#6b3a2a"], "ambient": "#8070ae", "sun": "#c9a6ff", "leaf": "#8a4a2c"},
	"easter": {"bg": "#32457a", "grass": "#86b874", "foliage": ["#f4b6c8", "#bfe6a0", "#f9e2ea", "#c9e8a8"], "ambient": "#959cce"},
}

static var current: Dictionary = _merge("summer")
static var season := "summer"


static func set_season(name: String) -> void:
	season = name if SEASONS.has(name) else "summer"
	current = _merge(season)


static func _merge(name: String) -> Dictionary:
	var d := BASE.duplicate(true)
	var over: Dictionary = SEASONS.get(name, {})
	for k in over:
		d[k] = over[k]
	var recolor := {
		"#6e5266": d["trunk"], "#a87a9e": d["pot"], "#6aa99d": d["leaf"],
	}
	for i in OLD_FOLIAGE.size():
		recolor[OLD_FOLIAGE[i]] = d["foliage"][i]
	d["recolor"] = recolor
	return d


static func c(key: String) -> Color:
	return Color(current[key])


## True when snow lies on the village.
static func snowy() -> bool:
	return season == "winter" or season == "christmas"


## Fills an ink material for a surface: `color` is what the world code asked for,
## `side_kind` / `top_kind` the old texture kinds ("slate", "brick", ...).
static func dress(m: ShaderMaterial, color: Color, side_kind: String, top_kind: String) -> void:
	var col := color
	if side_kind != "":
		col = c(side_kind)
	else:
		var html := "#" + color.to_html(false)
		if current["recolor"].has(html):
			col = Color(current["recolor"][html])
	m.set_shader_parameter("noise_map", NOISE)
	m.set_shader_parameter("tint", col)
	if top_kind != "":
		m.set_shader_parameter("use_top", true)
		m.set_shader_parameter("top_tint", c("slate_top") if top_kind == "slate" else c(top_kind))
	m.set_shader_parameter("ink", c("ink"))
	m.set_shader_parameter("hatch", current["hatch"])
	m.set_shader_parameter("hatch_spacing", current["spacing"])
	m.set_shader_parameter("wash", current["wash"])
	if side_kind == "slate" or top_kind == "slate":
		m.set_shader_parameter("tile_lines", current["tiles"])
	if side_kind == "brick":
		m.set_shader_parameter("vary", true)
		m.set_shader_parameter("alt1", c("alt1"))
		m.set_shader_parameter("alt2", c("alt2"))


static func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	env.background_color = c("bg")
	env.ambient_light_color = c("ambient")
	env.ambient_light_energy = current["ambient_e"]
	sun.light_color = c("sun")
	sun.light_energy = current["sun_e"]


## A full-screen paper sheet, multiplied over whatever is drawn before it.
static func paper_overlay(shader: Shader) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "Paper"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = shader
	pm.set_shader_parameter("noise_map", NOISE)
	pm.set_shader_parameter("paper", c("paper"))
	pm.set_shader_parameter("grain", current["grain"])
	pm.set_shader_parameter("weave", current["weave"])
	pm.set_shader_parameter("vignette", current["vignette"])
	rect.material = pm
	return rect
