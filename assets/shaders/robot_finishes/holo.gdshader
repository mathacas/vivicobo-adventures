shader_type spatial;
// "Holo": holographic / iridescent. A thin-film rainbow that slides with the view angle (fresnel-driven
// film thickness + a little model-space noise for the oil-slick bands), over a glossy body_color base.
// A soft glow in the film so it still shimmers in the shade.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform float film = 1.6;                           // film thickness (rainbow cycles across the body)
uniform float bands = 0.6;                          // oil-slick bands from noise
uniform float sheen : hint_range(0.0, 1.0) = 0.85;  // how much of the base is rainbow
uniform float glow = 0.22;
uniform float drift = 0.04;                         // the bands slowly crawl

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

// thin-film-ish spectrum: offset cosines per channel (a pastel-to-saturated rainbow)
vec3 spectrum(float t) {
	return 0.5 + 0.5 * cos(6.2831853 * (t + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	float face = f_facing(NORMAL, VIEW);
	float n = f_fbm(v_obj * 9.0 + vec3(0.0, TIME * drift, 0.0));
	// path length through the film grows toward grazing angles
	float pm = f_pattern(v_flat);  // the stamp shifts the film: its shapes shine in other colours
	float t = film * (1.0 - face) + n * bands + dot(body_color.rgb, vec3(0.3)) + pm * 0.45;
	vec3 rainbow = spectrum(t);
	rainbow = mix(rainbow, rainbow * rainbow * 1.4, 0.35);  // richer, less washed
	float ao = texture(ao_map, UV).r;
	vec3 base = mix(body_color.rgb, rainbow, sheen * mix(0.55, 1.0, 1.0 - face));
	ALBEDO = base * ao;
	EMISSION = rainbow * glow * pow(1.0 - face, 1.5) * ao;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = 0.12 + f_seam(UV) * 0.3;
	METALLIC = 0.7;
	SPECULAR = 0.7;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.05;
	AO = ao;
}
