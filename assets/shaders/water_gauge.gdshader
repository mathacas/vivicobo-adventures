shader_type spatial;
// Water gauge on top of the robot, along the back curve (Robot._lid_arc, UV.x 0..1 along the
// arc, length-proportional UV): lit from the center out to `fill`, draining from both ends toward
// the center; tick marks at 50%. Water blue, blinks coral when almost empty. Rounded, anti-aliased ends.
render_mode cull_back;  // back faces showed through the glass skins (human: a purple gauge and eyes inside)

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec3 water : source_color = vec3(0.3, 0.7, 1.0);
uniform vec3 empty : source_color = vec3(1.0, 0.42, 0.4);
uniform vec2 size_m = vec2(0.3, 0.02);
uniform float radius_m = 0.008;

float rounded_sd(vec2 p, vec2 half_size, float r) {
	r = min(r, min(half_size.x, half_size.y));
	vec2 q = abs(p) - (half_size - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size_m;
	float sd = rounded_sd(p, size_m * 0.5, radius_m);
	float aa = max(fwidth(sd), 1e-5);
	ALPHA = 1.0 - smoothstep(-aa, aa, sd);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.4;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
	// the lit part: the rounded bar cut STRAIGHT at the water level (no rounded ends while draining)
	float ax = max(fwidth(p.x), 1e-5);
	float on = ALPHA * (1.0 - smoothstep(-ax, ax, abs(p.x) - size_m.x * 0.5 * fill));
	bool low = fill < 0.15;
	float blink = low ? 0.5 + 0.5 * sin(TIME * 8.0) : 1.0;
	vec3 c = low ? empty : water;
	ALBEDO = mix(vec3(0.1, 0.1, 0.12), c * 0.7, on);
	EMISSION = c * on * 0.9 * blink;
	// 50% marks: the bar drains from both ends, so half full = the edge at a quarter of the length
	// from each end. Short ticks from the outer and inner edges (not across the whole bar).
	float tw = 0.0012;
	float tick = 1.0 - smoothstep(tw - ax, tw + ax, abs(abs(p.x) - size_m.x * 0.25));
	tick *= step(size_m.y * 0.12, abs(p.y)) * ALPHA;
	ALBEDO = mix(ALBEDO, vec3(0.08, 0.06, 0.14), tick);
	EMISSION *= 1.0 - tick;
	ROUGHNESS = 0.03;  // glass cover
	SPECULAR = 1.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.0;
}
