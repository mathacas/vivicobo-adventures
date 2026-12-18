shader_type spatial;
// "Holo noturno": a dark holographic (human: "holográfico 3, mais escuro, pra contrastar as cores claras").
// A near-black glossy base (a deep shade of the body colour) where the rainbow lives only in the grazing
// light and in thin bright film bands, so the colours pop out of the dark like oil on asphalt. The stamp
// lights its shapes with the film.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform float film = 2.2;
uniform float bands = 0.9;
uniform float glow = 0.55;
uniform float drift = 0.05;

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

vec3 spectrum(float t) {
	return 0.5 + 0.5 * cos(6.2831853 * (t + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	float pm = f_pattern(v_flat);
	float face = f_facing(NORMAL, VIEW);
	float n = f_fbm(v_obj * 11.0 + vec3(0.0, TIME * drift, 0.0));
	float t = film * (1.0 - face) + n * bands + pm * 0.5;
	vec3 rainbow = spectrum(t);
	rainbow = rainbow * rainbow * 1.5;  // deep, saturated
	// where the film shows: the grazing rim, thin bands in the noise, and the stamp
	float bandline = pow(1.0 - abs(fract(n * 6.0 + TIME * drift) - 0.5) * 2.0, 8.0);
	float show = clamp(pow(1.0 - face, 1.6) + bandline * 0.6 + pm * 0.55, 0.0, 1.0);
	float ao = texture(ao_map, UV).r;
	vec3 dark = body_color.rgb * 0.07 + vec3(0.012, 0.01, 0.018);
	ALBEDO = mix(dark, rainbow * 0.35, show * 0.6) * ao;
	EMISSION = rainbow * glow * show * ao;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = 0.1 + f_seam(UV) * 0.3;
	METALLIC = 0.4;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
	AO = ao;
}
