shader_type spatial;
// A muddy paw print (PetMess, MultiMesh of flat quads on the floor, FACE_Y; the toes point along -Z
// of the instance = the walk direction). A main pad and four toe beans, ragged mud edges, a darker
// rim where the mud dried thicker. COLOR.rgb = mud (sRGB), INSTANCE_CUSTOM.x = amount left (fades
// as the mop wipes it), .y = seed, .z = 1 for a dog (claw dots ahead of the toes).
render_mode blend_mix, depth_draw_never, cull_disabled;

varying vec3 v_col;
varying vec3 v_c;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float ell(vec2 p, vec2 c, vec2 r) {
	return 1.0 - length((p - c) / r);
}

void vertex() {
	v_col = pow(COLOR.rgb, vec3(2.2));
	v_c = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	// UV.y = 0 at the toes (-Z)
	vec2 p = UV - 0.5;
	float s = ell(p, vec2(0.0, 0.14), vec2(0.24, 0.2));                 // main pad
	s = max(s, ell(p, vec2(0.0, 0.26), vec2(0.17, 0.1)) * 0.8);       // its rounded lobes
	s = max(s, ell(p, vec2(-0.25, -0.1), vec2(0.085, 0.11)));
	s = max(s, ell(p, vec2(-0.09, -0.22), vec2(0.085, 0.11)));
	s = max(s, ell(p, vec2(0.09, -0.22), vec2(0.085, 0.11)));
	s = max(s, ell(p, vec2(0.25, -0.1), vec2(0.085, 0.11)));
	if (v_c.z > 0.5) {
		s = max(s, ell(p, vec2(-0.1, -0.38), vec2(0.03, 0.04)));
		s = max(s, ell(p, vec2(0.1, -0.38), vec2(0.03, 0.04)));
	}
	float n = vnoise(UV * 18.0 + v_c.y * 50.0) * 0.6 + vnoise(UV * 45.0 + v_c.y * 13.0) * 0.4;
	s += (n - 0.5) * 0.35;
	// wiped prints lose the thin parts first: the threshold rises as the amount falls
	float a = v_c.x;
	float edge = mix(0.35, 0.0, a);
	float m = smoothstep(edge, edge + 0.08, s);
	if (m <= 0.001) discard;
	float rim = 1.0 - smoothstep(0.0, 0.25, s - edge);
	vec3 c = v_col * mix(1.0, 0.7, rim * 0.7) * (0.9 + 0.2 * n);
	ALBEDO = c;
	ROUGHNESS = 0.92;
	ALPHA = m * mix(0.6, 0.97, a);
}
