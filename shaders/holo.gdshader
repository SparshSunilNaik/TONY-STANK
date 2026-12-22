shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/space.gdshaderinc"
// Hologram panels for the hangar. kind: 0 graph, 1 dial, 2 schematic grid.
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform int kind = 0;
float h(float n) { return fract(sin(n * 91.17) * 43758.5); }
void fragment() {
	vec2 p = UV; float v = 0.0;
	vec2 b = min(p, 1.0 - p);
	v += smoothstep(0.012, 0.0, min(b.x, b.y)) * 0.7;
	if (kind == 0) {
		float x = p.x * 26.0; float i = floor(x);
		float bar = h(i) * 0.5 + 0.22 * sin(TIME * (0.6 + h(i + 3.0)) + i);
		v += step(1.0 - p.y, clamp(bar, 0.05, 0.9)) * step(0.25, fract(x)) * step(0.06, b.x) * 0.55;
	} else if (kind == 1) {
		vec2 q = (p - 0.5) * 2.0; float r = length(q); float a = atan(q.y, q.x);
		v += smoothstep(0.02, 0.0, abs(r - 0.8)) + smoothstep(0.05, 0.0, abs(r - 0.62)) * step(0.0, sin(a * 3.0 + TIME * 0.7)) * 0.8;
		v += smoothstep(0.03, 0.0, abs(r - 0.42)) * step(0.2, sin(a * 24.0)) * 0.7 + smoothstep(0.2, 0.0, r) * (0.6 + 0.3 * sin(TIME * 2.0));
	} else {
		vec2 g = abs(fract(p * vec2(12.0, 8.0)) - 0.5);
		v += smoothstep(0.48, 0.5, max(g.x, g.y)) * 0.22;
		v += smoothstep(0.01, 0.0, abs(p.y - 0.5 - 0.22 * sin(p.x * 9.0 + TIME) * sin(p.x * 3.1))) * 0.9;
	}
	float scan = 0.82 + 0.18 * sin(p.y * 260.0 + TIME * 4.0);
	ALBEDO = to_linear(tint.rgb) * v * scan * 0.9;
	ALBEDO = to_output(ALBEDO);
}
