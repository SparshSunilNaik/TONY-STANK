shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/space.gdshaderinc"
// Vapour ring. UV.y runs across the band.
uniform float age = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	float band = sin(UV.y * PI);
	float ripple = 0.7 + 0.3 * sin(UV.x * 60.0 + age * 9.0);
	ALBEDO = to_linear(tint.rgb) * pow(band, 2.0) * ripple * (1.0 - age) * (1.0 - age) * 0.8;
	ALBEDO = to_output(ALBEDO);
}
