// Tegola ink shader ("Ink & lantern"): flat colour with a watercolour wash, one soft
// light band, pen hatching in shadow, hand-drawn tegole on roofs, a pen line along
// the edges of boxes, and per-house colour variation.
shader_type spatial;
render_mode specular_disabled;

// Real pixels per 1080p pixel, so pen strokes keep their size on bigger screens.
global uniform float ink_px;
uniform sampler2D noise_map : repeat_enable, filter_linear;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 ink : source_color = vec4(0.1, 0.08, 0.12, 1.0);
uniform vec3 sun_dir = vec3(-0.5, 0.75, 0.3);
uniform float hatch = 0.5;
uniform float hatch_spacing = 7.0;
uniform float wash = 0.15;
// How dark the pen line between two faces of a box is (0 for none).
uniform float edge = 0.6;
uniform bool vary = false;
uniform vec4 alt1 : source_color = vec4(1.0);
uniform vec4 alt2 : source_color = vec4(1.0);
uniform float tile_lines = 0.0;
uniform bool use_top = false;
uniform vec4 top_tint : source_color = vec4(1.0);
uniform vec3 flash = vec3(0.0);
// Characters glow a little of their own colour, so they never sink into the shade.
uniform float lift = 0.0;
// Fused characters (PixelArt.fuse) keep their colours in the vertices; alpha 0 marks
// parts that shine on their own, like a robot's eye.
uniform bool vertex_colors = false;

varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Soft noise, looked up from a picture that repeats every 64 cells (tools/art/make_noise.py).
float noise(vec2 p) { return textureLod(noise_map, p / 64.0, 0.0).r; }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = vertex_colors ? COLOR.rgb : tint.rgb;
	bool up = wn.y > 0.7;
	if (use_top && up) {
		c = top_tint.rgb;
	} else if (vary) {
		float k = hash(floor(wp.xz / 8.6 + 0.5));
		c = k < 0.33 ? c : (k < 0.66 ? alt1.rgb : alt2.rgb);
	}
	float w = noise(wp.xz * 0.45 + wp.y * 0.3) * 0.6 + noise(wp.xz * 1.7 - wp.y) * 0.4;
	c *= 1.0 + (w - 0.5) * wash;

	// Roof tiles: rows of rounded tegole, each a slightly different clay, drawn with a
	// line that comes and goes.
	if (tile_lines > 0.0 && up) {
		vec2 g = wp.xz * vec2(1.75, 1.45) + (vec2(noise(wp.xz * 1.3), noise(wp.zx * 1.3 + 9.0)) - 0.5) * 0.28;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float arc = 0.62 + 0.3 * sqrt(max(0.0, 1.0 - pow(abs(f.x * 2.0 - 1.0), 2.4)));
		vec2 owner = f.y > arc ? cell + vec2(0.0, 1.0) : cell;
		c *= 0.9 + 0.2 * hash(owner + 3.0);
		float px = fwidth(g.y) + 0.0001;
		float curve = 1.0 - smoothstep(0.035, 0.035 + px * 1.5, abs(f.y - arc));
		float side = (1.0 - smoothstep(0.022, 0.022 + px * 1.5, min(f.x, 1.0 - f.x))) * step(f.y, 0.62);
		float pen = 0.55 + 0.45 * noise(wp.xz * 2.7);
		c = mix(c, ink.rgb, max(curve, side) * pen * tile_lines);
	}

	// Pen line along the edges of a box. UV is the distance along the face, UV2 its size.
	if (UV2.x > 0.0 && edge > 0.0) {
		vec2 d2 = min(UV, UV2 - UV);
		float d = min(d2.x, d2.y);
		float px = max(fwidth(UV.x), fwidth(UV.y));
		float width = 0.012 + 0.014 * noise(wp.xz * 1.6 + wp.y * 1.9);
		float small = smoothstep(0.12, 0.3, min(UV2.x, UV2.y));
		c = mix(c, ink.rgb, (1.0 - smoothstep(width, width + px * 1.2, d)) * edge * small);
	}

	// Hatching where the moon doesn't reach: slightly bent strokes that break off.
	float nl = dot(normalize(wn), normalize(sun_dir));
	float shade = 1.0 - smoothstep(0.05, 0.25, nl);
	if (shade > 0.0) {
		vec2 h = FRAGCOORD.xy / ink_px;
		float bend = (noise(h * 0.012) - 0.5) * 14.0;
		float s = (h.x - h.y + bend) / hatch_spacing;
		float stroke = abs(fract(s) - 0.5) * hatch_spacing;
		float along = noise(vec2(floor(s) * 3.1, (h.x + h.y) * 0.02));
		float line = (1.0 - smoothstep(0.4, 0.5 + 0.9 / ink_px, stroke)) * smoothstep(0.28, 0.42, along);
		c = mix(c, ink.rgb, shade * hatch * line * 0.6);
	}
	float lit = vertex_colors ? 1.0 - COLOR.a : 0.0;
	ALBEDO = c * (1.0 - lit);
	ROUGHNESS = 1.0;
	EMISSION = flash + mix(c * lift, COLOR.rgb, lit);
}

void light() {
	float d = dot(NORMAL, LIGHT) * ATTENUATION;
	float band = LIGHT_IS_DIRECTIONAL ? smoothstep(0.10, 0.30, d) : smoothstep(0.03, 0.10, d) * 0.6 + smoothstep(0.14, 0.24, d) * 0.4;
	DIFFUSE_LIGHT += LIGHT_COLOR * band * 0.55;
}
