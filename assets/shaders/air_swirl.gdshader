shader_type spatial;
// A soft smoky air swirl lying on the floor around the robot (thinner-fume family: airy, streaky,
// additive-free soft alpha). Reusable: Aspirar (SuctionFX, swirl = +1, spirals INWARD) and the blower
// (swirl = -1, spirals OUTWARD). Put it on a flat QuadMesh/PlaneMesh of side 2 * r_out, centred on
// the robot, a hair above the floor. `fade` 0..1 drives it (spring it from the caller: anticipation,
// overshoot, fade out on release). `dust` 0..1 greys it when it is actually carrying dust.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, skip_vertex_transform;
#include "res://assets/shaders/floor_fx.gdshaderinc"

uniform float fade = 0.0;
uniform float swirl = 1.0;        // +1 inward (suction), -1 outward (blower)
uniform float inner = 0.32;       // 0..1 of the radius where it fades out (under the body)
uniform float arms = 3.0;
uniform float twist = 2.6;        // how tightly the arms wind
uniform float speed = 2.6;        // turns of the pattern per second
uniform float dust = 0.0;
uniform vec3 tint = vec3(0.94, 0.95, 0.97);
uniform vec3 dust_tint = vec3(0.86, 0.82, 0.77);
uniform float strength = 0.26;
uniform float depth_lift = 0.0;   // m: extra pull toward the camera IN DEPTH only (over tall grass: it stays on the ground, drawn over the blades)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// value noise that wraps every `period` cells along x (x = angle): no seam where atan jumps from PI to -PI
float vnoise_p(vec2 p, float period) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period), x1 = mod(i.x + 1.0, period);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), u.x),
		mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), u.x), u.y);
}

// fbm seamless around the circle: each octave doubles the cells per turn (offsets only along y)
float fbm_p(vec2 p, float period) {
	return vnoise_p(p, period) * 0.55 + vnoise_p(p * 2.0 + vec2(0.0, 3.7), period * 2.0) * 0.3
		+ vnoise_p(p * 4.0 + vec2(0.0, 9.1), period * 4.0) * 0.15;
}

void vertex() {
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lf = FLOOR_FX_LIFT + depth_lift;
	VERTEX = PROJECTION_MATRIX[3][3] > 0.5 ? vp + vec3(0.0, 0.0, lf) : vp * max(1.0 - lf / max(length(vp), 0.001), 0.0);
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float t = TIME * speed;
	// log-spiral coordinates: following an arm = moving in (swirl +1) or out (-1) while turning
	float lr = log(max(r, 0.02));
	float phase = a * arms + lr * twist * arms + t * 6.2832 * swirl;
	// the smoke drifts along the arms: Cartesian noise in a frame that turns with the spiral (no seam
	// at the atan wrap: the angle is only ever used through rotation and integer-arm sines)
	float rot = -(lr * twist + t * 6.2832 * swirl / arms);
	vec2 q = mat2(vec2(cos(rot), sin(rot)), vec2(-sin(rot), cos(rot))) * p;
	float smoke = fbm_p(q * 4.4 + vec2(0.0, t * 0.6), 100000.0);  // (no wrap needed in this frame)
	float arm = 0.5 + 0.5 * sin(phase + smoke * 2.4);
	arm = smoothstep(0.35, 1.0, arm);
	// fine streaks running along the flow (the thinner fume's streaks)
	float streak = 0.75 + 0.25 * sin(phase * 3.0 + smoke * 7.0);
	// a ring: nothing under the body, soft out at the rim
	// wide, gentle falloffs both ways (human: no defined rim), 0 well before the quad edge
	float ring = smoothstep(inner * 0.8, inner + 0.38, r) * (1.0 - smoothstep(0.3, 0.9, r));
	ring *= ring * (3.0 - 2.0 * ring);
	float a_out = arm * streak * (0.45 + 0.75 * smoke) * ring * fade * strength;
	ALBEDO = mix(tint, dust_tint, clamp(dust, 0.0, 1.0));
	ALPHA = clamp(a_out, 0.0, 1.0);
}
