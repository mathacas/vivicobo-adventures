shader_type spatial;
// DockPad's LED ring: square pixels in polar cells (like the visor's LED grid), on a flat quad.
// mode 0 idle: two pill "eyes" on the ring that look toward the robot (look_angle) and blink, dim dots elsewhere.
// mode 1 charging: the ring fills clockwise to `charge` (0..1), a bright head sweeping ahead of the fill.
// mode 2 full: a flash that fades, and the eyes become happy arcs "^ ^" (pop 0..1 = time since full).
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform float r_in = 0.4;
uniform float r_out = 0.5;
uniform float cells = 56.0;
uniform float rows = 2.0;
uniform float mode = 0.0;
uniform float charge = 0.0;
uniform float look_angle = 0.0;
uniform float near = 0.0;
uniform float pop = 0.0;
uniform vec3 lit : source_color = vec3(0.55, 0.95, 1.0);
uniform vec3 dim : source_color = vec3(0.10, 0.13, 0.18);
uniform vec3 full_col : source_color = vec3(0.55, 1.0, 0.55);


float ang_dist(float a, float b) {
	float d = mod(a - b + 0.5 * TAU, TAU) - 0.5 * TAU;
	return abs(d);
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	if (r < r_in || r > r_out) discard;
	float a = atan(p.x, -p.y);  // 0 = "up" on the quad, clockwise
	if (a < 0.0) a += TAU;
	// polar cell grid -> each pixel a rounded square with a dark gap
	float cu = a / TAU * cells;
	float rv = (r - r_in) / (r_out - r_in) * rows;
	vec2 cell = vec2(fract(cu), fract(rv)) - 0.5;
	float sq = max(abs(cell.x), abs(cell.y));
	if (sq > 0.38) discard;
	float ca = (floor(cu) + 0.5) / cells * TAU;  // this pixel's angle
	float row = floor(rv);
	float t = TIME;
	float on = 0.12;   // dim idle dots
	vec3 col = lit;
	if (mode < 0.5) {
		// two eyes 30 degrees apart, centred toward the robot when it is near, else wandering
		float centre = look_angle;  // still eyes: no wandering (human); they only follow the robot, eased in DockPad
		float blink = step(0.96, fract(t * 0.23 + 0.1));  // a short blink every ~4 s
		for (int k = 0; k < 2; k++) {
			float ea = centre + (float(k) - 0.5) * 0.55;
			float d = ang_dist(ca, ea) * cells / TAU;
			on = max(on, (1.0 - blink * step(0.5, row)) * step(d, 1.0) * 0.95);
		}
		on += 0.05 * sin(t * 1.5 + ca * 2.0);  // a slow breath along the ring
	} else if (mode < 1.5) {
		float fill = charge * TAU;
		on = ca <= fill ? 0.75 : 0.1;
		float head = mod(t * 3.5, TAU);  // a bright sweep runs ahead of the fill
		on += 0.6 * exp(-pow(ang_dist(ca, head) * cells / TAU, 2.0) * 0.3);
	} else {
		// the celebration (human: "falta uma animaçãozinha com as luzes"), pop 0..1 over DockPad.FULL_T:
		// A 0-0.45 two bright comets race around the ring (2 laps, easing out), colours cycling green -> cyan
		// B 0.45-0.7 the whole ring blinks twice
		// C 0.7-1 happy eyes "^ ^" glowing, fading back toward idle
		col = full_col;
		if (pop < 0.45) {
			float u = pop / 0.45;
			float head = (1.0 - pow(1.0 - u, 2.2)) * TAU * 2.0 + look_angle;
			on = 0.08;
			for (int k = 0; k < 2; k++) {
				float h = head + float(k) * TAU * 0.5;
				float behind = mod(h - ca, TAU);  // how far this pixel trails the comet head
				on = max(on, exp(-behind * 2.2) * 1.4);
			}
			col = mix(full_col, lit, 0.5 + 0.5 * sin(u * 12.0 + ca));
		} else if (pop < 0.7) {
			float u = (pop - 0.45) / 0.25;
			on = step(0.5, fract(u * 2.0)) < 0.5 ? 1.3 : 0.1;
		} else {
			float u = (pop - 0.7) / 0.3;
			on = 0.25 * (1.0 - u) + 0.1;
			for (int k = 0; k < 2; k++) {
				float ea = look_angle + (float(k) - 0.5) * 0.6;
				float d = ang_dist(ca, ea) * cells / TAU;
				float arc = row > 0.5 ? step(d, 0.6) : step(0.6, d) * step(d, 1.6);
				on = max(on, arc * 1.2);
			}
		}
	}
	ALBEDO = mix(dim, col * (0.4 + on * 2.6), smoothstep(0.08, 0.2, on));
}
