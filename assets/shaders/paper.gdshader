// Paper overlay, multiplied over the 3D view (below the HUD and menus): grain, a faint
// linen weave and a vignette.
shader_type canvas_item;
render_mode blend_mul;

global uniform float ink_px;
uniform sampler2D noise_map : repeat_enable, filter_linear;

uniform vec4 paper : source_color = vec4(1.0);
uniform float grain = 0.08;
uniform float weave = 0.0;
uniform float vignette = 0.25;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Soft noise, looked up from a picture that repeats every 64 cells (tools/art/make_noise.py).
float noise(vec2 p) { return textureLod(noise_map, p / 64.0, 0.0).r; }

void fragment() {
	vec2 p = FRAGCOORD.xy / ink_px;
	float g = hash(floor(p / 1.5));
	float n = noise(p * 0.015) * 0.6 + noise(p * 0.06) * 0.4;
	float wv = (sin(p.x * 1.1) * 0.5 + 0.5) * (sin(p.y * 1.1) * 0.5 + 0.5);
	vec3 c = paper.rgb * (1.0 - grain + grain * g) * (0.94 + 0.08 * n) * (1.0 - weave + weave * wv);
	float v = 1.0 - vignette * pow(length(UV - 0.5) * 1.3, 2.0);
	COLOR = vec4(c * v, 1.0);
}
