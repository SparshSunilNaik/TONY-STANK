shader_type spatial;
#include "res://shaders/space.gdshaderinc"
// Street furniture. UV.x: 0 pole, 1 lamp head, 2 red, 3 amber, 4 green.
global uniform float city_night;
global uniform float traffic_clock;
varying flat float axis;
void vertex() { axis = INSTANCE_CUSTOM.x; }
void fragment() {
	float id = floor(UV.x + 0.5);
	ALBEDO = vec3(0.07, 0.075, 0.08);
	ROUGHNESS = 0.6; METALLIC = 0.4;
	float t = fract(traffic_clock / 20.0 + axis);
	float green = step(t, 0.42); float amber = step(0.42, t) * step(t, 0.48); float red = step(0.48, t);
	if (id > 0.5 && id < 1.5) { EMISSION = vec3(1.0, 0.70, 0.40) * mix(0.1, 7.0, smoothstep(0.25, 0.8, city_night)); }
	else if (id > 1.5 && id < 2.5) { EMISSION = vec3(1.0, 0.05, 0.03) * red * 5.0; }
	else if (id > 2.5 && id < 3.5) { EMISSION = vec3(1.0, 0.55, 0.05) * amber * 5.0; }
	else if (id > 3.5) { EMISSION = vec3(0.05, 1.0, 0.35) * green * 4.0; }
	ALBEDO = to_output(ALBEDO);
	EMISSION = to_output(EMISSION);
}
