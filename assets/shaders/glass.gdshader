// Drawn glass (the Bruiser's dome): nearly clear in the middle, an ink rim at the edge
// and one white swoosh, the way glass is sketched.
shader_type spatial;
render_mode unshaded, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.91, 0.96, 0.94, 1.0);
uniform vec4 ink : source_color = vec4(0.1, 0.08, 0.19, 1.0);

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = 1.0 - smoothstep(0.30, 0.42, facing);
	vec3 n = normalize(NORMAL);
	float swoosh = smoothstep(0.035, 0.0, abs(length(n.xy - vec2(0.0)) - 0.66)) * step(n.x, -0.18) * step(0.25, n.y);
	ALBEDO = mix(mix(tint.rgb, vec3(1.0), swoosh), ink.rgb, rim);
	ALPHA = max(max(rim, swoosh * 0.95), 0.2);
}
