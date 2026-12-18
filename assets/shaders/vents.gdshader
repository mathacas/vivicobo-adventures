// Rear exhaust vent of the robot (RobotModel, Blender band `Vents` on the back fillet): rows of short
// rounded slots drawn on a length-proportional UV band (size_m metres; same layout as the Blender
// preview in robot.blend text `vivi_vents`). Outside the slots the band is discarded (the shell shows).
// At rest the slots are black recesses (a faint inner lip). heat 0..1 (RobotModel.set_vent_heat): they
// glow incandescent from inside: a yellow-white hot core along each slot falling off to deep orange-red
// at the rim, with a slow shimmer, like heat light coming out of the depth.
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_opaque;

uniform vec2 size_m = vec2(0.092, 0.027);
uniform int cols = 4;
uniform int rows = 3;
uniform float gap_y = 0.0009;  // half the vertical gap between slot rows
uniform float ao_halo : hint_range(0.0, 1.0) = 0.55;  // darkness of the soft shade round each slot
uniform float heat = 0.0;
uniform float glow = 4.0;

void fragment() {
	vec2 p = UV * size_m;
	vec2 pad = vec2(0.003, 0.002);
	vec2 pitch = (size_m - pad * 2.0) / vec2(float(cols), float(rows));
	vec2 cell = clamp(floor((p - pad) / pitch), vec2(0.0), vec2(float(cols - 1), float(rows - 1)));
	vec2 c = pad + (cell + 0.5) * pitch;
	float hh = pitch.y * 0.5 - gap_y;
	float hw = pitch.x * 0.5 - 0.002;
	float dx = max(abs(p.x - c.x) - (hw - hh), 0.0);
	float d = length(vec2(dx, p.y - c.y)) - hh;
	if (d > 0.0) {
		// ambient occlusion round each slot (the baked shell AO only knows the old, narrow vent): a soft dark
		// halo on the shell just outside the lip, heavier above the slot (the overhang shades it)
		float reach = mix(0.0016, 0.0028, step(c.y, p.y));
		float halo = (1.0 - smoothstep(0.0, reach, d)) * ao_halo;
		if (halo < 0.01) {
			discard;
		}
		ALBEDO = vec3(0.0);
		ALPHA = halo;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else {
	float depth = clamp(-d / hh, 0.0, 1.0);  // 0 at the lip, 1 deep along the middle
	float lip = 1.0 - smoothstep(0.0, 0.18, depth);
	float flick = 0.9 + 0.1 * sin(TIME * 6.0 + cell.x * 1.7 + cell.y * 2.9) * sin(TIME * 2.7 + cell.x);
	// incandescent ramp: rim deep orange-red -> orange -> yellow-white core; hotter = more core
	float core = pow(depth, mix(2.2, 1.1, heat));
	vec3 rim_col = vec3(1.0, 0.2, 0.03);
	vec3 mid_col = vec3(1.0, 0.48, 0.08);
	vec3 core_col = vec3(1.0, 0.86, 0.5);
	vec3 hot = core < 0.5 ? mix(rim_col, mid_col, core * 2.0) : mix(mid_col, core_col, (core - 0.5) * 2.0);
	float e = heat * heat * (0.15 + 0.85 * core) * flick;
	ALBEDO = vec3(0.012, 0.01, 0.016) + vec3(0.05, 0.045, 0.06) * lip;  // black recess, faint lip
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	EMISSION = hot * e * glow;
	}
}
