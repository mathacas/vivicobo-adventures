shader_type spatial;
// Grass clipping (GrassClippings, MultiMesh of small two-sided quads). A cut blade bit: tapered to a
// point at one end, two-tone (the front face a bit lighter than the back, and a light cut end toward
// the base), coloured per instance (COLOR.rgb = lawn tone, COLOR.a = fade). Lit like the lawn, alpha
// blended without depth writes (tiny, short-lived: no sorting artefacts worth paying for).
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	vec2 p = UV - 0.5;
	// taper: full width at the cut end (bottom), a point at the tip (top)
	float w = 0.5 * mix(1.0, 0.15, 1.0 - UV.y);
	float aa = max(fwidth(p.x), 0.01) * 1.5;
	float shape = 1.0 - smoothstep(w - aa, w, abs(p.x));
	if (shape * v_col.a < 0.02) discard;
	vec3 c = v_col.rgb;
	c = mix(c * 1.18, c, smoothstep(0.8, 0.5, UV.y));            // light, fresh-cut end at the base
	c *= mix(0.92, 1.08, smoothstep(-0.2, 0.2, p.x));             // a soft mid-rib shading
	ALBEDO = FRONT_FACING ? c : c * 0.72;                          // two-tone: the back face darker
	ROUGHNESS = 0.7;
	SPECULAR = 0.15;
	BACKLIGHT = c * 0.2;
	ALPHA = shape * v_col.a;
}
