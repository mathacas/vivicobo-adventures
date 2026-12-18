shader_type spatial;
// Autumn leaf (GardenLeaves, MultiMesh of subdivided quads). A cute stylized leaf cut out of the quad:
// a plump pointed oval (INSTANCE_CUSTOM.x < 0.5) or a three-lobed maple-ish leaf, with a short stem,
// a midrib and a few veins. Two-tone: the back face is paler. A little cupped (vertex bend) so it
// catches light like a real leaf. COLOR.rgb = the leaf colour, INSTANCE_CUSTOM.y = curl amount.
render_mode cull_disabled, depth_draw_opaque;

varying vec3 v_col;
varying float v_shape;

void vertex() {
	v_col = pow(COLOR.rgb, vec3(2.2));  // instance colours are sRGB: to linear for ALBEDO
	v_shape = INSTANCE_CUSTOM.x;
	// cup: the sides rise a little (quad is in XY, its normal +Z)
	VERTEX.z += VERTEX.x * VERTEX.x * INSTANCE_CUSTOM.y;
}

float oval(vec2 p) {
	// p: x -0.5..0.5, y 0 (stem end) .. 1 (tip). Half width along the leaf, pointed tip.
	float t = clamp((p.y - 0.1) / 0.88, 0.0, 1.0);
	float w = 0.4 * pow(sin(3.14159 * pow(t, 0.8)), 0.75);
	return w - abs(p.x);
}

float maple(vec2 p) {
	// three rounded lobes around (0, 0.42): a centre lobe up and two side lobes
	vec2 c = p - vec2(0.0, 0.42);
	float a = atan(c.x, c.y);  // 0 = up
	float r = length(c);
	float lobes = 0.32 + 0.14 * pow(abs(cos(a * 1.5)), 2.0);  // three bumps
	lobes *= mix(0.55, 1.0, smoothstep(2.2, 1.2, abs(a)));    // narrow toward the stem
	return lobes - r;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float s = v_shape < 0.5 ? oval(p) : maple(p);
	// stem
	float stem = 0.02 - abs(p.x) ;
	if (p.y < 0.14 && p.y > 0.0 && stem > 0.0) s = max(s, stem);
	if (s < 0.0) discard;
	vec3 c = v_col;
	// midrib and side veins (a touch lighter than the leaf)
	float rib = 1.0 - smoothstep(0.006, 0.016, abs(p.x));
	float vein = 1.0 - smoothstep(0.006, 0.014, abs(fract((p.y - abs(p.x) * 0.9) * 5.0) - 0.5) * 0.2);
	vein *= smoothstep(0.02, 0.06, abs(p.x)) * step(0.15, p.y);
	c = mix(c, c * 1.3 + 0.03, max(rib, vein * 0.6) * 0.55);
	// a soft darker rim and a sunny centre
	c *= mix(0.8, 1.08, smoothstep(0.0, 0.08, s));
	ALBEDO = FRONT_FACING ? c : mix(c, vec3(0.7, 0.55, 0.3), 0.3);  // two-tone: paler, duller back
	ROUGHNESS = 0.65;
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.12;
}
