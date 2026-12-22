shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/space.gdshaderinc"
uniform vec3 lit : source_color = vec3(1.0, 0.8, 0.62);
uniform vec3 dark : source_color = vec3(0.5, 0.42, 0.48);
uniform float opacity = 0.5;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
varying float dist;
varying float idn;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sc, INV_VIEW_MATRIX[1] * sc * 0.55, INV_VIEW_MATRIX[2] * sc, vec4(c, 1.0));
	dist = length(c - CAMERA_POSITION_WORLD);
	idn = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float n = n2(UV * 4.0 + idn * 37.0 + TIME * 0.02) * 0.6 + n2(UV * 10.0 + idn * 11.0) * 0.4;
	float a = smoothstep(1.0, 0.15, r) * smoothstep(0.22, 0.75, n + (1.0 - r) * 0.45);
	float dz = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	dz = dz * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	float soft = clamp((VERTEX.z - v.z / v.w) / 40.0, 0.0, 1.0);
	ALBEDO = mix(to_linear(dark), to_linear(lit), clamp(0.62 - p.y * 0.6 + (n - 0.5) * 0.7, 0.0, 1.0));
	ALPHA = a * opacity * soft * smoothstep(20.0, 110.0, dist) * (1.0 - smoothstep(3200.0, 5200.0, dist));
	ALBEDO = to_output(ALBEDO);
}
