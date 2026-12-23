// Ink outline: the back faces of a slightly larger copy of each mesh (PixelArt._hull).
// The line swells and thins like a pen under a loose hand, and "boils": a few times
// a second it is redrawn a little differently, as in hand-drawn animation.
// UV.x carries the width of the line; NORMAL is the direction it was pushed out in.
shader_type spatial;
render_mode unshaded, cull_front;

uniform vec4 color : source_color = vec4(0.1, 0.08, 0.12, 1.0);
uniform float wobble = 0.7;
uniform float boil = 1.0;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float redraw = floor(TIME * 4.0) * 7.3 * boil;
	float n = noise(w * 1.9 + redraw);
	VERTEX += NORMAL * UV.x * (n * 1.5 - 0.6) * wobble;
}

void fragment() {
	ALBEDO = color.rgb;
}
