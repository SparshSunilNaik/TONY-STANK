shader_type spatial;
#include "res://shaders/space.gdshaderinc"
// Streets drawn from world position: asphalt, lane paint, crossings, lamp pools.
global uniform float city_night;
global uniform float city_wet;
uniform vec2 pitch = vec2(124.0, 156.0);
uniform vec2 road = vec2(14.0, 10.0);   // half widths: avenue (x), street (z)
uniform vec2 origin = vec2(0.0);
varying vec3 world;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h1(i), h1(i+vec2(1,0)), f.x), mix(h1(i+vec2(0,1)), h1(i+vec2(1,1)), f.x), f.y); }
float line(float d, float half_w, float aa) { return 1.0 - smoothstep(half_w - aa, half_w + aa, abs(d)); }
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world.xz - origin;
	vec2 d = (fract(p / pitch + 0.5) - 0.5) * pitch;     // signed distance to nearest road centre
	float aa = max(fwidth(world.x), fwidth(world.z)) * 0.7;
	float fade = 1.0 - smoothstep(0.5, 2.6, aa);
	float n = vn(world.xz * 0.6) * 0.5 + vn(world.xz * 4.0) * 0.3 + vn(world.xz * 0.07) * 0.4;
	vec3 c = vec3(0.052, 0.054, 0.060) * mix(0.75, 1.3, n);
	bool on_ave = abs(d.x) < road.x;
	bool on_st = abs(d.y) < road.y;
	float paint = 0.0; float yellow = 0.0;
	if (on_ave && !on_st) {
		float dash = step(0.5, fract(p.y / 9.0));
		paint += (line(abs(d.x) - 4.6, 0.09, aa) + line(abs(d.x) - 9.2, 0.09, aa)) * dash;
		yellow += line(abs(d.x) - 0.22, 0.08, aa);
		float cw = abs(d.y) - road.y;
		if (cw > 1.0 && cw < 4.0) { paint += step(0.5, fract(p.x / 1.3)); }
		paint += line(cw - 5.4, 0.22, aa);
	} else if (on_st && !on_ave) {
		float dash = step(0.5, fract(p.x / 9.0));
		paint += line(abs(d.y) - 4.6, 0.09, aa) * dash;
		yellow += line(abs(d.y) - 0.22, 0.08, aa);
		float cw = abs(d.x) - road.x;
		if (cw > 1.0 && cw < 4.0) { paint += step(0.5, fract(p.y / 1.3)); }
		paint += line(cw - 5.4, 0.22, aa);
	}
	float wear = mix(0.5, 0.85, vn(world.xz * 1.7));
	c = mix(c, vec3(0.62), clamp(paint, 0.0, 1.0) * wear * fade);
	c = mix(c, vec3(0.60, 0.40, 0.06), clamp(yellow, 0.0, 1.0) * wear * fade);
	ALBEDO = c;
	float puddle = smoothstep(0.45, 0.75, vn(world.xz * 0.12)) * city_wet;
	ROUGHNESS = mix(0.86, mix(0.30, 0.05, puddle), city_wet);
	SPECULAR = 0.5;
	AO = 0.5; AO_LIGHT_AFFECT = 0.1;
	// Street lamps every 31/39 m on both kerbs.
	vec2 lq = vec2(abs(abs(d.x) - road.x), (fract(p.y / 39.0) - 0.5) * 39.0);
	vec2 lq2 = vec2(abs(abs(d.y) - road.y), (fract(p.x / 31.0) - 0.5) * 31.0);
	float pool = exp(-dot(lq, lq) * 0.011) + exp(-dot(lq2, lq2) * 0.014);
	EMISSION = vec3(1.0, 0.66, 0.34) * pool * smoothstep(0.3, 1.0, city_night) * 0.30 * (0.35 + c * 6.0);
	ALBEDO = to_output(ALBEDO);
	EMISSION = to_output(EMISSION);
}
