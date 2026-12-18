shader_type spatial;
// "Neon": a near-black glossy body with light tubes in body_color: a glowing outline (fresnel rim)
// and the shell's seams lit up like neon tubes, breathing slowly; a pulse runs up the walls now and then.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform float intensity = 3.2;
uniform float outline = 0.55;           // rim width (fresnel power)
uniform float breathe = 0.18;           // slow glow breathing amount
uniform float pulse_speed = 0.45;       // pulse rings per second (0 = off)

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

void fragment() {
	float face = f_facing(NORMAL, VIEW);
	float ao = texture(ao_map, UV).r;
	float seam = f_seam(UV);
	// the tube colour: saturated and a little brighter than the body (white core on bright spots)
	vec3 c = body_color.rgb / max(max(body_color.r, max(body_color.g, body_color.b)), 0.05);
	float b = 1.0 + breathe * sin(TIME * 2.1);
	float rim = pow(1.0 - face, 1.0 / max(outline, 0.05));
	float edge = smoothstep(0.25, 0.8, rim);
	// a ring of light climbing the walls
	float ph = fract(v_obj.y * 9.0 - TIME * pulse_speed);
	float pulse = smoothstep(0.0, 0.04, ph) * (1.0 - smoothstep(0.04, 0.2, ph)) * step(0.001, pulse_speed);
	float pm = f_pattern(v_flat);
	float pe = clamp(length(vec2(dFdx(pm), dFdy(pm))) * 3.0, 0.0, 1.0);  // the stamp's outline lights up like a neon tube
	vec3 glow = c * (edge * 1.0 + seam * 1.4 + pulse * 0.5 + pe * 1.6 + pm * 0.12) * intensity * b;
	glow = mix(glow, vec3(1.0), clamp(seam * 0.25 + edge * 0.15, 0.0, 1.0) * 0.4);  // hot white core
	ALBEDO = vec3(0.025, 0.022, 0.035) * ao;
	EMISSION = glow * mix(0.6, 1.0, ao);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	CLEARCOAT = 0.9;
	CLEARCOAT_ROUGHNESS = 0.06;
	AO = ao;
}
