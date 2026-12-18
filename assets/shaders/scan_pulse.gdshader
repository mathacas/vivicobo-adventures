shader_type spatial;
// Scanner pulse (RobotScanner): a cone of laser-green light on the floor in front of the robot.
// A front sweeps out to `reach`; behind it a grid. Everything is crisp and intense at the robot
// and goes softer (blurrier lines) and dimmer with distance, and the grid blends into the cone's
// side lines. Plane mesh in the robot's frame (-Z = forward), additive and unshaded.
// No hardware depth test (it would hide the light under rugs and the dock pad, which are a few cm
// tall): walls and props occlude it by comparing against the depth buffer with a tolerance instead.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

// "Light" blend: the floor under the slice is read back and lit by the laser colour (so its
// texture shows through, like real light), plus a little pure glow on the lines.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

const int CLIP_N = 33;
uniform float clip_r[CLIP_N];      // m: how far the light gets along each angle across the cone (wall/prop hit)
uniform float occlude_from = 0.03; // m: scene this much in front of the slice hides it...
uniform float occlude_to = 0.09;   // ...fully hidden from here (rugs are lower than this)

uniform vec3 color : source_color = vec3(0.45, 1.0, 0.2);
uniform float progress = 0.0;      // 0..1 over the pulse
uniform float hold = 0.0;   // 1 while the scan button is held (no fade, the cone stays open)
uniform float reach = 1.2;         // m
uniform float half_angle = 0.534;  // rad (the visor's half arc)
uniform float inner = 0.24;        // m: the donut hole (robot + a gap the light can't reach)
uniform float grid_m = 0.08;
uniform float energy = 4.5;   // HDR: above the glow threshold, so the laser blooms
uniform float grid_amount = 0.65; // grid opacity (0 = plain light slice, 1 = full)
uniform float grid_width = 0.5;   // grid line width multiplier (try 0.6 for finer lines)
uniform float grid_polar = 1.0;   // 1 = curved grid that follows the slice (rings + spokes from the robot)
uniform float spokes = 8.0;       // cells across the visor angle (curved grid)

varying vec2 v_local;

float clip_at(float ang) {
	float u = clamp(ang / half_angle * 0.5 + 0.5, 0.0, 1.0) * float(CLIP_N - 1);
	int i = int(floor(u));
	return min(clip_r[i], clip_r[min(i + 1, CLIP_N - 1)]);
}

void vertex() {
	v_local = VERTEX.xz;
}

// A line of half-width w (m) at distance d; total light kept ~constant as it widens (blur).
float soft_line(float d, float w) {
	return (1.0 - smoothstep(0.0, w, d)) * clamp(0.004 / w, 0.25, 1.0);
}

void fragment() {
	vec2 p = v_local;
	float r = length(p);
	float t = clamp(r / reach, 0.0, 1.0);              // 0 at the robot, 1 at the far end
	float ang = atan(p.x, -p.y);
	float w = mix(0.0035, 0.022, t * t);               // line half-width: sharp near, blurred far
	float side = (half_angle - abs(ang)) * r;          // m inside the cone edge (<0 = outside)
	float cone = smoothstep(-w, w * 0.5, side);
	float in_side = r - inner;                         // m past the donut hole
	cone *= smoothstep(-w, w * 0.5, in_side);
	float front = progress * reach;
	float swept = 1.0 - smoothstep(front - 0.3, front, r);   // soft leading edge
	float fade = mix(1.0 - smoothstep(0.55, 1.0, progress), 1.0, hold);  // hold: stays lit
	float near = 1.0 - smoothstep(inner, reach, r);
	vec2 g = abs(fract(p / grid_m + 0.5) - 0.5) * grid_m;
	if (grid_polar > 0.5) {
		// log-polar: spokes split the visor angle, rings spaced in proportion to the distance, so
		// every cell is close to square (they grow with distance). Distances in meters.
		float da = 2.0 * half_angle / spokes;
		float ring = log(max(r, 1e-3) / inner) / da;
		g = vec2(abs(fract(ring + 0.5) - 0.5) * da * r,
			abs(fract(ang / da + 0.5) - 0.5) * da * r);
	}
	// side lines: thicker than the grid; the grid is thinner and stops where the side line begins
	float wr = w * 1.8;
	// one outline for the whole donut slice: distance to its nearest edge, so the side lines and
	// the inner arc meet in a clean corner instead of crossing
	float inside = min(side, in_side);
	float rim = soft_line(abs(inside - wr), wr);
	float wg = (w * 1.0 + 0.0015) * grid_width;                        // grid: softer, blurrier than the side lines
	float grid = max(soft_line(g.x, wg), soft_line(g.y, wg)) * smoothstep(wr * 1.2, wr * 2.2, inside) * grid_amount;
	// the slice itself: a light gradient, intense at the robot, fading out forward
	float slice = 0.22 * pow(near, 1.6);
	// laser glow: soft halo around the side lines and the sweeping front
	float gw = mix(0.02, 0.05, t);
	float halo = 1.0 - min(abs(inside - wr), gw) / gw;
	halo = halo * halo * 0.4;
	float band = soft_line(abs(r - front), mix(0.006, 0.03, t));
	float glow_cone = smoothstep(-gw, 0.0, min(side, in_side));
	float a = swept * fade * (cone * (slice + grid * (0.45 + 0.7 * near) + rim * (0.7 + 1.0 * near) + band * 0.6 * near) + glow_cone * halo * (0.4 + 0.8 * near));
	a *= 1.0 - smoothstep(reach * 0.35, reach, r);        // long soft fade to the far end
	a *= 1.0 - smoothstep(clip_at(ang) - 0.04, clip_at(ang), r);   // the light stops at walls and props
	// in front of the slice (wall, box, robot): hidden. Rugs and the dock pad sit within the tolerance.
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float ahead = (-VERTEX.z) - (-scene.z / scene.w);
	a *= 1.0 - smoothstep(occlude_from, occlude_to, ahead);
	vec3 under = texture(screen_tex, SCREEN_UV).rgb;
	ALBEDO = under * (1.0 + color * energy * 1.3 * a) + color * energy * 0.7 * a;
	ALPHA = clamp(a * 6.0, 0.0, 1.0);
}
