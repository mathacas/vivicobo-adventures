shader_type spatial;
// A tuft of pet hair (PetMess "bolinha de pelo"): a loose tangle of crossing cards (PetMess._tangle_mesh),
// each drawing curly hair arcs, denser toward the centre and fraying out at the rim, so it reads as a
// clump of the same hairs lying on the floor. COLOR.rgb = coat (sRGB), UV2.x = per-card seed,
// INSTANCE_CUSTOM.x = per-tuft seed.
render_mode cull_disabled, depth_draw_opaque;

varying vec3 v_col;
varying float v_seed;

void vertex() {
	v_col = pow(COLOR.rgb, vec3(2.2));
	v_seed = fract(UV2.x + INSTANCE_CUSTOM.x * 7.31);
}

float h11(float x) { return fract(sin(x * 91.7) * 43758.5453); }

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	if (r > 0.5) discard;
	float h = 0.0;
	for (int i = 0; i < 7; i++) {
		float fi = float(i) + v_seed * 13.0;
		vec2 c = vec2(h11(fi) - 0.5, h11(fi + 3.1) - 0.5) * 0.5;
		float rr = 0.12 + h11(fi + 7.7) * 0.25;
		float d = abs(length(p - c) - rr);
		// only an arc of each ring: curls, not circles
		float a = atan(p.y - c.y, p.x - c.x);
		float arc = step(0.0, sin(a * (1.0 + h11(fi + 1.3) * 1.5) + fi));
		h = max(h, arc * (1.0 - smoothstep(0.008, 0.016, d)));
	}
	// frays out toward the rim
	h *= step(r * 1.6, 0.5 + 0.35 * h11(floor(atan(p.y, p.x) * 6.0) + v_seed * 9.0));
	if (h < 0.5) discard;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = v_col * (0.85 + 0.3 * h11(v_seed * 17.0));
	ALBEDO = mix(c * 0.8, c * 1.15, rim);
	ROUGHNESS = 0.5;
	SPECULAR = 0.55;
	BACKLIGHT = c * 0.25;
}
