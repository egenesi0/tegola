// Lantern glow: a quad that always faces the camera, painted as two loose washes of
// light with uneven edges, like diluted ink around a lamp.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float strength = 0.34;

varying float seed;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	seed = fract(at.x * 0.37 + at.z * 0.71) * 6.28;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x) + seed;
	float r = length(p) * (1.0 + 0.05 * sin(a * 5.0) + 0.03 * sin(a * 9.0 + 2.0));
	float inner = 1.0 - smoothstep(0.38, 0.50, r);
	float outer = 1.0 - smoothstep(0.62, 0.98, r);
	ALBEDO = color.rgb;
	ALPHA = (inner * 0.45 + outer * 0.55) * strength;
}
