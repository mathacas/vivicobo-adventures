shader_type spatial;
// A wisp of pet hair (PetMess strands, MultiMesh of flat quads on the floor, FACE_Y). Three thin
// curved hairs cut out of the quad, crossing a little, tapered at the ends. COLOR.rgb = coat (sRGB),
// INSTANCE_CUSTOM.x = bend (-1..1), .y = seed.
render_mode cull_disabled, depth_draw_opaque;

varying vec3 v_col;
varying float v_bend;
varying float v_seed;

void vertex() {
	v_col = pow(COLOR.rgb, vec3(2.2));
	v_bend = INSTANCE_CUSTOM.x;
	v_seed = INSTANCE_CUSTOM.y;
}

float hair(vec2 p, float bend, float off, float len, float w) {
	// p.x along the wisp (-0.5..0.5), p.y across; a parabola bent by `bend`, shifted by `off`
	float x = p.x / len;
	if (abs(x) > 0.5) return 0.0;
	float y = off + bend * 0.22 * (x * x * 4.0 - 1.0) + 0.04 * sin(x * 9.0 + off * 20.0);
	float taper = 1.0 - pow(abs(x) * 2.0, 3.0);
	return 1.0 - smoothstep(w * taper * 0.5, w * taper, abs(p.y - y));
}

void fragment() {
	vec2 p = UV - 0.5;
	float h = 0.0;
	h = max(h, hair(p, v_bend, 0.0, 1.0, 0.028));
	h = max(h, hair(p, -v_bend * 0.6 + 0.3, 0.05 * sign(v_seed - 0.5), 0.85, 0.022));
	h = max(h, hair(p, v_bend * 1.3, -0.07 + v_seed * 0.05, 0.7, 0.02));
	if (h < 0.5) discard;
	ALBEDO = v_col;
	ROUGHNESS = 0.45;   // a little sheen: hair reads against matte floors
	SPECULAR = 0.6;
}
