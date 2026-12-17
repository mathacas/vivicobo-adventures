shader_type spatial;
// Little 4-point star sparkles (CleanSparkles): camera-facing quads, additive, warm white.
// INSTANCE_CUSTOM.r = spin angle; COLOR.a = brightness.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.95, 0.8);
uniform float energy = 3.0;

void vertex() {
	// billboard: keep the instance position and scale, face the camera, spin in screen plane
	float a = INSTANCE_CUSTOM.r;
	if (!(abs(a) < 1e4)) { a = 0.0; }  // NaN / garbage guard (the white-screen flash)
	vec2 v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	// stars are ~0.07 m at most: anything bigger is bad instance data, never a giant additive quad
	float s = length(MODEL_MATRIX[0].xyz);
	if (!(s < 0.2)) { s = 0.0; }  // also catches NaN / inf
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(v * s, 0.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// thin cross + soft core = a star
	float arms = max(1.0 - abs(p.x) * 9.0 - abs(p.y) * 1.1, 0.0) + max(1.0 - abs(p.y) * 9.0 - abs(p.x) * 1.1, 0.0);
	float core = exp(-dot(p, p) * 18.0);
	float a = clamp(arms * 0.8 + core, 0.0, 1.0) * COLOR.a;
	a = clamp(a, 0.0, 1.0);
	ALBEDO = color * energy * a;
	ALPHA = a;
}
