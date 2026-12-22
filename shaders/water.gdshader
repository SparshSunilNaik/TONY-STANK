shader_type spatial;
#include "res://shaders/space.gdshaderinc"
global uniform float city_night;
global uniform float city_wet;
varying vec3 world;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*f*(f*(f*6.0-15.0)+10.0);
	return mix(mix(h1(i), h1(i+vec2(1,0)), f.x), mix(h1(i+vec2(0,1)), h1(i+vec2(1,1)), f.x), f.y); }
float waves(vec2 p) {
	return vn(p * 0.035 + TIME * 0.05) * 1.6 + vn(p * vec2(0.11, 0.08) - TIME * 0.11) * 0.9
		+ vn(p * 0.31 + vec2(TIME * 0.35, -TIME * 0.2)) * 0.32 + vn(p * 0.9 - TIME * 0.5) * 0.10;
}
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float dist = length(world - CAMERA_POSITION_WORLD);
	float e = 0.6 + dist * 0.004;
	float h = waves(world.xz);
	vec3 n = normalize(vec3(h - waves(world.xz + vec2(e, 0.0)), e * 1.9, h - waves(world.xz + vec2(0.0, e))));
	n = normalize(mix(n, vec3(0, 1, 0), smoothstep(300.0, 3000.0, dist) * 0.72));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.012, 0.045, 0.055), vec3(0.05, 0.10, 0.11), smoothstep(1.4, 2.5, h)) * mix(1.0, 0.4, city_night);
	METALLIC = 0.0;
	SPECULAR = 0.65;
	ROUGHNESS = mix(0.10, 0.24, smoothstep(100.0, 2500.0, dist)) + city_wet * 0.12;
	EMISSION = vec3(0.0);
	RIM = 0.0;
	ALBEDO += fres * 0.02;
	ALBEDO = to_output(ALBEDO);
}
