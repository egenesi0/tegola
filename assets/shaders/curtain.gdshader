// Scene change: ink floods the page and leaves a wobbly round hole that closes and
// opens, like the end of an old cartoon. With `plain` it is a simple fade.
shader_type canvas_item;

uniform vec4 ink : source_color = vec4(0.1, 0.086, 0.188, 1.0);
uniform float open = 1.0;
uniform vec2 center = vec2(0.5);
uniform float aspect = 1.7778;
uniform bool plain = false;

void fragment() {
	if (plain) {
		COLOR = vec4(ink.rgb, 1.0 - open);
	} else {
		vec2 p = (UV - center) * vec2(aspect, 1.0);
		float a = atan(p.y, p.x);
		float r = length(p) + (sin(a * 7.0 + 1.0) * 0.010 + sin(a * 13.0) * 0.006) * smoothstep(0.0, 0.2, open);
		float edge = open * 1.25;
		COLOR = vec4(ink.rgb, smoothstep(edge - 0.002, edge + 0.002, r));
	}
}
