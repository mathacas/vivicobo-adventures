shader_type spatial;
#include "res://assets/shaders/sonar_front.gdshaderinc"
// Sonar overlay (SonarFx): same laser-green light as the scan pulse, on the floor around the robot.
// 1) SONAR_ANT: a grid fades in under the robot and a ring pulls in a little,
// 2) burst: the ring opens outward (fast, easing out) and reveals the grid behind it,
// 3) the grid pulses softly and fades out. Walls and props stop it (per-angle clip distances and a
// depth compare with a tolerance, so it still shows over rugs and the dock pad, like scan_pulse).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

const int CLIP_N = 64;
uniform float clip_r[CLIP_N];      // m along each angle (full circle, starting at -PI), wall/prop hit
uniform float occlude_from = 0.03;
uniform float occlude_to = 0.09;

uniform vec3 color : source_color = vec3(0.45, 1.0, 0.2);
uniform float age = 0.0;           // s since the sonar fired
uniform float reach = 2.0;         // m (the ring's end; keep equal to floor_clean sonar_range)
uniform float energy = 4.5;
uniform float grid_m = 0.1;

varying vec2 v_local;

float clip_at(float ang) {
	float u = (ang / (2.0 * PI) + 0.5) * float(CLIP_N);
	int i = int(floor(u)) % CLIP_N;
	return min(clip_r[i], clip_r[(i + 1) % CLIP_N]);
}

void vertex() {
	v_local = VERTEX.xz;
}

float soft_line(float d, float w) {
	return (1.0 - smoothstep(0.0, w, d)) * clamp(0.004 / w, 0.25, 1.0);
}

void fragment() {
	vec2 p = v_local;
	float r = length(p);
	float t = clamp(r / reach, 0.0, 1.0);
	float ang = atan(p.x, p.y);
	// ring radius: pulls in (SONAR_ANT), then bursts out with an ease-out
	float u = clamp((age - SONAR_ANT) / SONAR_TRAVEL, 0.0, 1.0);
	float fr = age < SONAR_ANT ? mix(0.36, SONAR_R0, sin(age / SONAR_ANT * 1.5708)) : sonar_front_at(age, reach);
	float vis_in = smoothstep(0.0, 0.07, age);
	float w = mix(0.006, 0.03, t * t);
	// the ring: strong at the start, softer and thinner as it travels
	float ring_k = mix(1.0, 0.25, smoothstep(0.1 * reach, reach, fr)) * vis_in * (1.0 - smoothstep(0.95, 1.0, u));
	float ring = soft_line(abs(r - fr), w) * ring_k;
	float halo = exp(-pow((r - fr) / (0.05 + 0.05 * t), 2.0)) * 0.35 * ring_k;
	// the grid: world-aligned cells, appears under the robot, revealed behind the ring, fades at the edges
	vec2 g = abs(fract(p / grid_m + 0.5) - 0.5) * grid_m;
	float wg = 0.0035 + 0.006 * t;
	float lines = max(soft_line(g.x, wg), soft_line(g.y, wg));
	float under = (1.0 - smoothstep(0.2, 0.55, r)) * vis_in;
	float behind = age < SONAR_ANT ? 0.0 : 1.0 - smoothstep(fr - 0.3, fr, r);
	float reveal = max(under, behind);
	float edge = 1.0 - smoothstep(0.2 * reach, 0.98 * reach, r);
	float out_fade = 1.0 - smoothstep(0.55, 1.55, age);
	float beat = 0.8 + 0.2 * sin(age * 18.0);   // it pulses
	float grid = lines * reveal * edge * out_fade * beat * 0.75;
	// a soft flash under the robot when it bursts
	float flash = (1.0 - smoothstep(0.0, 0.5, r)) * exp(-pow((age - SONAR_ANT) / 0.12, 2.0)) * 0.35;
	float a = ring + halo + grid + flash;
	a *= 1.0 - smoothstep(0.9 * (reach + 0.2), reach + 0.2, r);
	a *= 1.0 - smoothstep(clip_at(ang) - 0.04, clip_at(ang), r);   // stops at walls and props
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float ahead = (-VERTEX.z) - (-scene.z / scene.w);
	a *= 1.0 - smoothstep(occlude_from, occlude_to, ahead);        // hidden behind walls and props
	vec3 under_col = texture(screen_tex, SCREEN_UV).rgb;
	ALBEDO = under_col * (1.0 + color * energy * 1.3 * a) + color * energy * 0.7 * a;
	ALPHA = clamp(a * 6.0, 0.0, 1.0);
}
