shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/space.gdshaderinc"
varying flat float ph;
void vertex() {
	ph = INSTANCE_CUSTOM.x;
	float d = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
	float s = clamp(d * 0.011, 1.0, 26.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float blink = pow(max(sin(TIME * 1.7 + ph * 6.28), 0.0), 4.0);
	ALBEDO = vec3(1.0, 0.10, 0.06) * (exp(-r * r * 9.0) + exp(-r * r * 60.0) * 2.0) * blink * smoothstep(1.0, 0.7, r);
	ALBEDO = to_output(ALBEDO);
}
