shader_type spatial;
// A thinner fume wisp (ThinnerFX): a camera-facing soft curl of vapour that sways as it rises.
// ADDITIVE and depth-free, same lesson as soap_bubble: no sort flicker between overlapping wisps and
// nothing in the depth buffer for SSR / DOF to smear. `fade` 0..1 = how visible it is now.
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform float fade = 0.0;
uniform float seed = 0.0;
uniform float curl = 0.0;  // radians: the wisp slowly turns as it rises
uniform vec3 tint = vec3(1.0, 0.9, 0.8);

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float c = cos(curl), s = sin(curl);
	VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx, INV_VIEW_MATRIX[1] * sy,
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;  // +y up
	// an S-curl: the column bends more the higher it gets
	float bend = sin(p.y * 2.6 + TIME * 1.7 + seed * 6.28) * 0.32 * (p.y + 1.0) * 0.5;
	p.x -= bend;
	vec2 q = p * vec2(2.0, 1.1);
	float body = exp(-dot(q, q) * 2.2);
	// soft streaks running along it, drifting up
	float streak = 0.78 + 0.22 * sin(p.x * 7.0 + p.y * 3.0 - TIME * 2.4 + seed * 11.0);
	float a = body * streak * smoothstep(-1.0, -0.55, p.y);
	ALBEDO = tint * a * fade * 0.32;
}
