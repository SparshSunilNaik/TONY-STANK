shader_type spatial;
#include "res://shaders/space.gdshaderinc"
#ifndef CPU_RENDER
render_mode cull_disabled;
#endif
// Vertex-coloured armor. UV2 = metallic/roughness, UV.x = emission.
uniform float glow = 1.0;
uniform float wet = 0.0;
uniform float fade = 0.0;
varying vec3 local_pos;

float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { local_pos = VERTEX; }
void fragment() {
	if (fade > 0.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) < fade) { discard; }
#ifdef CPU_RENDER
	float n = 0.5;
#else
	float n = noise(local_pos * 38.0);
#endif
	ALBEDO = COLOR.rgb * mix(0.94, 1.04, n);
	METALLIC = UV2.x;
	ROUGHNESS = clamp(UV2.y + (n - 0.5) * 0.10 - wet * 0.18, 0.06, 1.0);
	CLEARCOAT = 0.55 * step(0.3, UV2.x);
	CLEARCOAT_ROUGHNESS = 0.12;
	RIM = 0.55;
	RIM_TINT = 0.35;
	EMISSION = COLOR.rgb * UV.x * glow;
	ALBEDO = to_output(ALBEDO);
	EMISSION = to_output(EMISSION);
}
