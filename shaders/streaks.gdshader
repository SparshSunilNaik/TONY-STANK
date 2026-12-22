shader_type canvas_item;
// Radial wind streaks around the edges of the screen at speed.
uniform float amount = 0.0;
uniform vec2 centre = vec2(0.5);
float h(float n) { return fract(sin(n * 91.17) * 43758.5453); }
void fragment() {
	vec2 p = UV - centre;
	p.x *= 1.7;
	float r = length(p);
	float a = atan(p.y, p.x) * 34.0;
	float id = floor(a);
	float f = abs(fract(a) - 0.5) * 2.0;
	float t = fract(r * 0.55 - TIME * (1.6 + h(id) * 1.6) + h(id + 7.0) * 5.0);
	float line = smoothstep(0.24, 0.0, f) * smoothstep(0.80, 0.97, t) * step(0.55, h(id + floor(TIME * 1.5) * 3.0));
	COLOR = vec4(1.0, 0.97, 0.92, line * smoothstep(0.42, 0.95, r) * amount * 0.5);
}
