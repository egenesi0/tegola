// Stars: one flat colour each, slowly growing and shrinking. INSTANCE_CUSTOM.x is how
// fast a star does it and .y where it starts. still = 1 holds them (Reduce flashing).
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float still = 0.0;

void vertex() {
	VERTEX *= mix(0.75 + 0.35 * sin(TIME * INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y), 0.9, still);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
