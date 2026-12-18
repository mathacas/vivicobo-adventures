shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// The delivery zone next to the dock (LostDrop, human 18/12): a square pad with a rim in the robot's colour
// and a black rubber inset like the dock's, a light-grey grid on it, and one dashed rounded-square slot per
// item (2 x 2). A filled slot glows; a pulse runs over the rim while the robot carries something.

uniform vec4 body_color : source_color = vec4(0.55, 0.36, 0.86, 1.0);
uniform vec2 size = vec2(0.44, 0.44);      // m, the pad
uniform int slots = 2;
uniform float filled[4];                    // 0..1 per slot (eased by the script)
uniform float calling = 0.0;               // 0..1 while the robot carries an item
uniform float pop = 0.0;                   // 0..1 flash when an item lands

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;            // m, centred
	float aa = 0.0015;
	float outer = sd_round_box(p, size * 0.5, 0.05);
	float a = 1.0 - smoothstep(-aa, aa, outer);
	if (a < 0.01) discard;
	// rim: the robot's colour, with a light bevel line on the outer edge
	vec3 col = body_color.rgb;
	float rim_hi = 1.0 - smoothstep(0.0, 0.008, -outer);
	col = mix(col, col + vec3(0.22), rim_hi * 0.6);
	// black rubber inset with a light-grey grid (5 cm cells)
	float inset = sd_round_box(p, size * 0.5 - 0.03, 0.035);
	float in_k = 1.0 - smoothstep(-0.002, 0.002, inset);
	vec2 g = abs(fract(p / 0.05 + 0.5) - 0.5) * 0.05;           // m to the nearest grid line
	float grid = 1.0 - smoothstep(0.0008, 0.0018, min(g.x, g.y));
	vec3 rubber = mix(vec3(0.05, 0.05, 0.06), vec3(0.62, 0.63, 0.66), grid * 0.7);
	col = mix(col, rubber, in_k);
	// the calling pulse runs around the rim
	float ang = atan(p.y, p.x);
	float wave = 0.5 + 0.5 * sin(ang * 3.0 - TIME * 5.0);
	col += vec3(0.55, 0.95, 1.0) * (1.0 - in_k) * calling * wave * 0.7;
	// slots: 2 x 2 (1-2 slots sit on the middle row), dashed rounded squares
	int n = clamp(slots, 1, 4);
	float cell = (size.x - 0.08) * 0.5;
	int cols = n == 1 ? 1 : 2;
	int rows = n <= 2 ? 1 : 2;
	float sb = cell * 0.5 - 0.012;
	for (int i = 0; i < n; i++) {
		vec2 c = vec2((float(i % 2) - float(cols - 1) * 0.5) * cell, (float(i / 2) - float(rows - 1) * 0.5) * cell);
		vec2 q = p - c;
		float d = sd_round_box(q, vec2(sb), 0.02);
		float line = 1.0 - smoothstep(0.0015, 0.0035, abs(d));
		float dash = step(0.0, sin(atan(q.y, q.x) * 16.0 + TIME * 1.5 * (1.0 - filled[i])));
		float f = filled[i];
		vec3 lit = vec3(1.0, 0.92, 0.55);
		col = mix(col, mix(vec3(0.92), lit, f), line * mix(dash * 0.85, 1.0, f));
		col += lit * f * 0.3 * (1.0 - smoothstep(-0.02, 0.0, d)) * (0.6 + 0.4 * pop);
	}
	col += vec3(1.0) * pop * 0.2;
	ALBEDO = col;
	ALPHA = a;
}
