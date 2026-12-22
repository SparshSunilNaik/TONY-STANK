shader_type spatial;
#include "res://shaders/space.gdshaderinc"
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.3 + wp.x * 0.2 + wp.z * 0.13) * 0.05 * max(VERTEX.y - 1.0, 0.0) * 0.4;
	VERTEX.x += sway;
}
void fragment() {
	float v = fract(sin(dot(wp.xz, vec2(12.9, 78.2))) * 43758.5);
	ALBEDO = COLOR.rgb * mix(vec3(0.75, 0.85, 0.7), vec3(1.3, 1.08, 0.75), v);
	ROUGHNESS = 0.95;
	BACKLIGHT = vec3(0.10, 0.12, 0.03);
	ALBEDO = to_output(ALBEDO);
}
