// Hot-spot flash: broken roofs pulse yellow until they are fixed.
// The pulse snaps on and eases off, like a blinking lantern.
// speed 0 gives a steady glow (the Reduce flashing setting).
shader_type spatial;
render_mode unshaded;

uniform vec4 base_color : source_color = vec4(0.16, 0.14, 0.25, 1.0);
uniform vec4 flash_color : source_color = vec4(1.0, 0.88, 0.4, 1.0);
uniform float speed = 5.0;
uniform float steady = 0.55;

void fragment() {
	float wave = 0.5 + 0.5 * sin(TIME * speed);
	float pulse = speed > 0.0 ? step(0.5, wave) * 0.6 + wave * 0.4 : steady;
	ALBEDO = mix(base_color.rgb, flash_color.rgb, pulse);
}
