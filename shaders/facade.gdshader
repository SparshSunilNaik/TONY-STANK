shader_type spatial;
#include "res://shaders/space.gdshaderinc"
// One material for the whole city. COLOR.rgb is the wall tint, COLOR.a * 16 the
// facade style, UV counts window cells and floors, UV2.x is a per-building seed.
global uniform float city_night;
global uniform float city_wet;
varying vec3 world;
varying flat float style;

float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h1(i), h1(i+vec2(1,0)), f.x), mix(h1(i+vec2(0,1)), h1(i+vec2(1,1)), f.x), f.y); }

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	style = floor(COLOR.a * 16.0 + 0.5);
}

float boxmask(vec2 f, vec2 lo, vec2 hi, vec2 w) {
	vec2 a = smoothstep(lo - w, lo + w, f) * (1.0 - smoothstep(hi - w, hi + w, f));
	return a.x * a.y;
}

void fragment() {
	vec3 wall = COLOR.rgb;
	float seed = UV2.x;
	float street = smoothstep(-4.0, 55.0, world.y);
	float grime = vn(world.xz * 0.35 + world.y * 0.21) * 0.5 + vn(vec2(world.x + world.z, world.y) * 0.06) * 0.5;
	AO = mix(0.42, 1.0, street);
	AO_LIGHT_AFFECT = 0.15;
	if (style < 0.5) {                      // plain masonry, roofs, props
		ALBEDO = wall * mix(0.78, 1.08, grime);
		ROUGHNESS = mix(0.92, 0.35, city_wet * step(0.5, NORMAL.y + 0.5));
	} else if (style > 13.5) {              // metal
		ALBEDO = wall; METALLIC = 0.85; ROUGHNESS = 0.42;
	} else if (style > 12.5) {              // light source / sign
		ALBEDO = wall * 0.4;
		EMISSION = wall * mix(0.7, 3.2, city_night);
	} else {
		vec2 cell = floor(UV);
		vec2 f = fract(UV);
		vec2 w = fwidth(UV);
		float far = smoothstep(0.30, 0.95, max(w.x, w.y));
		w = max(w * 0.7, vec2(0.001));
		vec2 lo = vec2(0.22, 0.20); vec2 hi = vec2(0.78, 0.80);
		float cover = 0.34; float glass_metal = 0.25; vec3 glass_tint = vec3(0.10, 0.13, 0.16);
		float band = 0.0;
		if (style < 1.5) { }
		else if (style < 2.5) {             // curtain wall
			lo = vec2(0.035, 0.03); hi = vec2(0.965, 0.80); cover = 0.72; glass_metal = 0.78;
			glass_tint = mix(vec3(0.24, 0.33, 0.40), wall, 0.55);
			band = step(0.80, f.y);
		} else if (style < 3.5) {           // ribbon windows
			lo = vec2(-0.1, 0.34); hi = vec2(1.1, 0.82); cover = 0.48; glass_metal = 0.55; glass_tint = vec3(0.14, 0.18, 0.22);
		} else if (style < 4.5) {           // vertical piers
			lo = vec2(0.30, 0.07); hi = vec2(0.86, 0.90); cover = 0.46; glass_metal = 0.35;
		} else if (style < 5.5) {           // brick residential
			lo = vec2(0.28, 0.24); hi = vec2(0.72, 0.78); cover = 0.24;
		} else {                            // street-level shopfront
			lo = vec2(0.06, 0.06); hi = vec2(0.94, 0.74); cover = 0.6; glass_metal = 0.3;
		}
		float win = boxmask(f, lo, hi, w);
		float m = mix(win, cover, far);
		float r = h1(cell + seed * 17.3);
		float r2 = h1(cell.yx + seed * 5.1 + 3.0);
		float floor_on = step(0.80, h1(vec2(cell.y, seed * 9.0)));  // whole lit office floors
		float chance = mix(0.05, 0.25, city_night) * mix(0.35, 1.45, fract(seed * 7.7)) + floor_on * 0.30 * city_night;
		float lit = step(1.0 - chance, r);
		if (style > 5.5) { lit = step(0.35, r); chance = 0.65; }
		// Masonry relief: shaded reveals and sills, faded with distance.
		float detail = 1.0 - far;
		float reveal = boxmask(f, lo - vec2(0.05, 0.07), hi + vec2(0.05, 0.04), w) - win;
		vec3 wallc = wall * mix(0.80, 1.06, grime);
		if (style > 4.5 && style < 5.5) {
			vec2 bk = vec2(UV.x * 11.0 + step(0.5, fract(UV.y * 19.0)) * 0.5, UV.y * 38.0);
			float mortar = step(0.10, fract(bk.x)) * step(0.16, fract(bk.y));
			float near = 1.0 - smoothstep(0.2, 0.6, fwidth(UV.y * 38.0));
			wallc *= mix(1.0, mix(0.72, 1.06, mortar), near);
		}
		wallc *= 1.0 - max(reveal, 0.0) * 0.34 * detail;
		wallc = mix(wallc, wallc * 0.55, band * detail * 0.7);
		// Rooms behind the glass: blinds and depth.
		vec2 g = (f - lo) / (hi - lo);
		float blind = step(1.0 - r2 * 0.65, g.y) * step(0.45, h1(cell + 9.1 + seed));
		vec3 glassc = mix(glass_tint, vec3(0.42, 0.40, 0.36), blind * 0.5 * detail);
		vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(0.86, 0.92, 1.0), step(0.72, r2));
		float room = mix(0.55, 1.0, g.y) * mix(1.0, 0.55, blind);
		float on = mix(lit * win * room, chance * cover * 0.75, far);
		ALBEDO = mix(wallc, glassc, m);
		METALLIC = m * glass_metal;
		ROUGHNESS = mix(mix(0.88, 0.5, city_wet), mix(0.07, 0.20, far), m);
		SPECULAR = 0.5;
		EMISSION = warm * on * mix(0.45, 1.0, r2) * mix(0.35, 1.25, city_night) * (style > 5.5 ? 1.2 : 1.0);
		// Panes are never perfectly coplanar, which breaks up reflections.
		vec2 tilt = (vec2(r, r2) - 0.5) * 0.035 * m * detail * step(0.3, glass_metal);
		NORMAL = normalize(NORMAL + vec3(tilt, 0.0));
	}
	ALBEDO = to_output(ALBEDO);
	EMISSION = to_output(EMISSION);
}
