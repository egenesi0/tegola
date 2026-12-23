// Falling snow: each flake drifts down and starts again at the top, on the GPU.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 color : source_color = vec4(0.96, 0.97, 1.0, 1.0);
uniform float top = 17.0;
uniform float fall = 0.9;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float phase = fract(at.x * 0.731 + at.z * 0.417);
	float y = mod(at.y - TIME * fall * (0.7 + phase * 0.6), top);
	VERTEX *= smoothstep(0.0, 0.8, y) * smoothstep(0.0, 1.0, top - y);
	VERTEX += vec3(sin(TIME * 0.7 + phase * 40.0) * 0.5, y - at.y, cos(TIME * 0.5 + phase * 31.0) * 0.4);
}

void fragment() {
	ALBEDO = color.rgb;
}
