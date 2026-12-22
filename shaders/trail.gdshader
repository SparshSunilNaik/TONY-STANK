shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/space.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float strength = 1.0;
void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = mix(to_linear(tint.rgb), vec3(1.0), pow(edge, 4.0) * 0.35 * UV.y) * pow(edge, 1.5) * UV.y * UV.y * strength * COLOR.a;
	ALBEDO = to_output(ALBEDO);
}
