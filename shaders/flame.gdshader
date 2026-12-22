shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/space.gdshaderinc"
// Thruster plume on an open cone. UV.y runs from nozzle (0) to tip (1).
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float power = 1.0;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float n = n2(vec2(UV.x * 9.0, UV.y * 5.0 - TIME * 14.0 + seed * 7.0));
	float body = pow(facing, 1.6) * pow(1.0 - UV.y, 1.9) * smoothstep(0.0, 0.04, UV.y + 0.02);
	float diamonds = 0.75 + 0.25 * sin(UV.y * 34.0 - TIME * 6.0);
	float a = body * mix(0.65, 1.25, n) * diamonds;
	vec3 core = mix(to_linear(tint.rgb) * to_linear(tint.rgb), vec3(1.0, 0.94, 0.86), clamp(pow(facing, 6.0) * (1.0 - UV.y * 2.6), 0.0, 1.0) * 0.8);
	ALBEDO = core * a * power * 1.7;
	ALBEDO = to_output(ALBEDO);
}
