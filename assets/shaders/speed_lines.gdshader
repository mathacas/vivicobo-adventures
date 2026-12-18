shader_type canvas_item;
// Speed feel overlay (SpeedLines, adapted from Vivicos Tennis fire_speed_lines, human ok to reuse):
// a handful of soft manga speed lines in the outer ring only (never over the robot), each a thin
// wedge from its inner tip out past the screen border, with a soft glow around it; under them a
// faint warm edge vignette that glows over a light radial smear of the scene (a hint of motion
// blur at the frame). Much subtler than tennis: cozy, not fire.
//   line_a[i] = (angle rad, inner tip 0..1 of the way from the robot to the border, unused, alpha)
//   line_b[i] = (half width at the border in half-diagonal units, 0, 0, 0)

uniform float aspect = 1.7778;
uniform vec2 center = vec2(0.5);    // robot on screen: the lines point at it
uniform int line_count = 0;
uniform vec4 line_a[12];
uniform vec4 line_b[12];
uniform vec4 line_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float glow = 0.45;          // soft halo around each line (x its alpha)
uniform float glow_width = 4.0;     // halo width in line widths
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform float vig_inner : hint_range(0.0, 1.2) = 0.72;
uniform float vig_outer : hint_range(0.0, 1.5) = 1.19;
uniform float vig_alpha : hint_range(0.0, 1.0) = 0.22;
uniform vec4 vig_color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float vig_smear : hint_range(0.0, 0.1) = 0.018;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

void fragment() {
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float rmax = length(vec2(aspect, 1.0) * 0.5);
	float r = length(p) / rmax;
	float ang = atan(p.y, p.x);
	float a = 0.0;
	float halo = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= line_count) {
			break;
		}
		vec4 la = line_a[i];
		if (la.w <= 0.001) {
			continue;
		}
		// border distance along the line angle (from the robot), so every line is anchored at the frame
		vec2 dir = vec2(cos(la.x), sin(la.x));
		vec2 lim = vec2(dir.x > 0.0 ? (1.0 - center.x) : center.x, dir.y > 0.0 ? (1.0 - center.y) : center.y);
		float e = min(lim.x * aspect / max(abs(dir.x), 1e-4), lim.y / max(abs(dir.y), 1e-4)) / rmax;
		float t = (r / e - la.y) / max(1.0 - la.y, 0.001);  // 0 inner tip .. 1 border
		if (t < -0.1) {
			continue;
		}
		float da = abs(mod(ang - la.x + 3.14159265, 6.2831853) - 3.14159265);
		float d = da * r;
		float tc = clamp(t, 0.0, 1.0);
		float w = line_b[i].x * pow(tc, 0.8);
		float aa = fwidth(d) + 1e-4;
		float tip = smoothstep(0.0, 0.2, t);
		a = max(a, (1.0 - smoothstep(w - aa, w + aa, d)) * tip * la.w);
		halo = max(halo, exp(-d / max(w * glow_width, 1e-4)) * tip * la.w);
	}
	// rounded-rect distance: 1 at the edge middles, 1.19 at the corners
	vec2 q = abs(UV - 0.5) * 2.0;
	q *= q;
	float rv = pow(dot(q, q), 0.25);
	float vt = smoothstep(vig_inner, vig_outer, rv);
	float va = vignette * vig_alpha * pow(vt, 1.3);
	if (a <= 0.0005 && halo <= 0.002 && va <= 0.0005) {
		discard;
	}
	// a light radial smear toward the robot at the frame (a hint of motion blur), then the glows on top
	vec2 toc = (center - SCREEN_UV) * vig_smear * vt * vignette;
	vec3 sc = vec3(0.0);
	for (int j = 0; j < 5; j++) {
		sc += textureLod(screen_tex, SCREEN_UV + toc * (float(j) / 4.0), 0.0).rgb;
	}
	sc /= 5.0;
	vec3 col = sc + vig_color.rgb * va + line_color.rgb * halo * glow * 0.35;
	COLOR = vec4(mix(col, line_color.rgb, a), 1.0);
}
