shader_type spatial;
// "Desenho": cartoon cel shade (adapted from Vivicos Tennis character_styles/cel, human ok to reuse).
// 2-3 hard light bands, a lilac-blue shadow (never black), a fresnel rim on the lit side and a small
// hard highlight. body_color x the baked AO; seams drawn darker like ink lines.
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform vec4 shadow_color : source_color = vec4(0.45, 0.42, 0.78, 1.0);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.55;
uniform float band_edge : hint_range(-1.0, 1.0) = 0.05;
uniform float mid_edge : hint_range(-1.0, 1.0) = 0.45;
uniform float mid_level : hint_range(0.0, 1.0) = 0.72;
uniform float lit_level : hint_range(0.3, 1.5) = 0.85;
uniform float band_softness : hint_range(0.001, 0.2) = 0.02;
uniform vec4 rim_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.55;
uniform float spec_size : hint_range(0.0, 1.0) = 0.12;
uniform float spec_strength : hint_range(0.0, 1.0) = 0.3;
uniform float ink : hint_range(0.0, 1.0) = 0.75;   // seams as ink lines

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

void fragment() {
	float ao = texture(ao_map, UV).r;
	float pm = f_pattern(v_flat);  // the stamp drawn as a darker, flat-shaded fill (marker on paper)
	vec3 fill = mix(body_color.rgb, f_accent(body_color.rgb * 0.62), pm);
	ALBEDO = fill * mix(1.0, step(0.55, ao) * 0.3 + 0.7, 0.6) * (1.0 - f_seam(UV) * ink);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.4;
	ROUGHNESS = 1.0;
}

void light() {
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	float ndl = dot(NORMAL, LIGHT);
	float lit = min(smoothstep(band_edge - band_softness, band_edge + band_softness, ndl), step(0.5, ATTENUATION));
	float full = smoothstep(mid_edge - band_softness, mid_edge + band_softness, ndl) * lit;
	float level = mix(0.0, mix(mid_level, 1.0, full), lit);
	vec3 shade = mix(shadow_color.rgb * shadow_strength, vec3(lit_level), level);
	DIFFUSE_LIGHT += shade * LIGHT_COLOR / PI * local_k;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	rim = smoothstep(0.45, 0.55, rim) * smoothstep(-0.2, 0.3, ndl);
	SPECULAR_LIGHT += rim * rim_strength * rim_color.rgb * LIGHT_COLOR / PI * local_k;
	float nh = dot(NORMAL, normalize(LIGHT + VIEW));
	SPECULAR_LIGHT += step(1.0 - spec_size * 0.2, nh) * lit * spec_strength * LIGHT_COLOR / PI * local_k;
}
