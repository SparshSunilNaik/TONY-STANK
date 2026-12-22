// These shaders compute in linear light. Forward+ and Mobile take that as is;
// the Compatibility renderer passes colours in and out of shaders as sRGB.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 to_linear(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec3 to_output(vec3 c) { return max(vec3(1.055) * pow(max(c, vec3(0.0)), vec3(0.416666667)) - vec3(0.055), vec3(0.0)); }
#else
vec3 to_linear(vec3 c) { return c; }
vec3 to_output(vec3 c) { return c; }
#endif
