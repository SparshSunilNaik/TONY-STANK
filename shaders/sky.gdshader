shader_type sky;
#include "res://shaders/space.gdshaderinc"
uniform vec3 zenith : source_color = vec3(0.16, 0.26, 0.48);
uniform vec3 horizon : source_color = vec3(0.95, 0.60, 0.34);
uniform vec3 haze : source_color = vec3(0.80, 0.48, 0.36);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.72, 0.5);
uniform vec3 cloud_dark : source_color = vec3(0.36, 0.30, 0.38);
uniform float cloud_cover = 0.48;
uniform float stars = 0.0;
uniform float sun_glow = 1.0;
uniform float flash = 0.0;
uniform vec3 ground : source_color = vec3(0.8, 0.55, 0.42);
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 5; i++) { s += a * n2(p); p = p * 2.03 + vec2(17.1, 9.2); a *= 0.5; } return s; }
void sky() {
	float y = EYEDIR.y;
	float up = max(y, 0.0);
	vec3 c = mix(to_linear(horizon), to_linear(zenith), 1.0 - exp(-up * 4.2));
	vec3 sd = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float s = max(dot(EYEDIR, sd), 0.0);
	vec2 flat_sun = normalize(sd.xz + 1e-4); vec2 flat_eye = normalize(EYEDIR.xz + 1e-4);
	float toward = pow(max(dot(flat_sun, flat_eye), 0.0), 3.0);
	c = mix(c, to_linear(haze), exp(-up * 9.0) * 0.55);
	c += to_linear(sun_tint) * toward * exp(-up * 6.0) * 0.42 * sun_glow;
	c += to_linear(sun_tint) * (pow(s, 9.0) * 0.20 + pow(s, 90.0) * 0.55) * sun_glow;
	if (stars > 0.0 && y > 0.0) {
		vec2 q = EYEDIR.xz / (y + 0.35) * 160.0;
		float r = h(floor(q));
		c += vec3(0.8, 0.88, 1.0) * step(0.9965, r) * smoothstep(0.45, 0.0, length(fract(q) - 0.5)) * stars * smoothstep(0.02, 0.4, y);
	}
	if (y > 0.01) {
		vec2 p = EYEDIR.xz / (y + 0.10);
		float d = fbm(p * 1.05 + 3.7);
		float streak = fbm(p * vec2(0.35, 1.5) + 11.0);
		float a = smoothstep(1.0 - cloud_cover, 1.32 - cloud_cover * 0.9, d * 0.8 + streak * 0.42);
		float lit = clamp((d - fbm(p * 1.05 + 3.7 + normalize(sd.xz + 1e-4) * 0.16)) * 3.2 + 0.5, 0.0, 1.0);
		vec3 cc = mix(to_linear(cloud_dark), to_linear(cloud_lit), lit) + to_linear(sun_tint) * pow(s, 7.0) * 0.45 * (1.0 - a * 0.6) * sun_glow;
		c = mix(c, cc + flash * vec3(0.7, 0.8, 1.0), a * smoothstep(0.01, 0.16, y) * 0.92);
	}
	c = mix(to_linear(ground), c, smoothstep(-0.004, 0.075, y));
	float disc = smoothstep(0.99985, 0.99994, dot(EYEDIR, sd));
	if (!AT_CUBEMAP_PASS) { c += to_linear(sun_tint) * disc * 16.0 * sun_glow; }
	COLOR = c + flash * vec3(0.10, 0.12, 0.18);
	COLOR = to_output(COLOR);
}
