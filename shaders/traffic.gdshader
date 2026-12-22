shader_type spatial;
#include "res://shaders/space.gdshaderinc"
// Cars drive in the vertex shader. Each green phase moves every car exactly one
// block with an ease in and out, so they queue mid-block and never cross a red.
global uniform float city_night;
global uniform float traffic_clock;
varying flat vec3 paint;
void vertex() {
	float pitch_len = INSTANCE_CUSTOM.x;
	float road_len = INSTANCE_CUSTOM.y;
	float phase = INSTANCE_CUSTOM.z;      // 0 avenues, 0.5 streets
	float start = INSTANCE_CUSTOM.w;
	float t = traffic_clock / 20.0 + phase;
	float k = smoothstep(0.02, 0.47, fract(t));
	float s = mod(start + (floor(t) + k) * pitch_len, road_len);
	VERTEX.z -= s;
	paint = COLOR.rgb;
}
void fragment() {
	// UV.x: 0 body, 1 glass, 2 headlight, 3 tail light, 4 tyre
	float id = floor(UV.x + 0.5);
	ALBEDO = id < 0.5 ? paint : (id < 1.5 ? vec3(0.02) : vec3(0.03));
	METALLIC = id < 0.5 ? 0.45 : 0.0;
	ROUGHNESS = id < 1.5 ? 0.22 : 0.8;
	if (id > 1.5 && id < 2.5) { EMISSION = vec3(1.0, 0.93, 0.78) * mix(0.8, 5.0, city_night); }
	else if (id > 2.5 && id < 3.5) { EMISSION = vec3(1.0, 0.06, 0.03) * mix(0.6, 3.2, city_night); }
	ALBEDO = to_output(ALBEDO);
	EMISSION = to_output(EMISSION);
}
