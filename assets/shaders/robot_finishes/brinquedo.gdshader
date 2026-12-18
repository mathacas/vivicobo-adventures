shader_type spatial;
// "Brinquedo": glossy toy look (adapted from Vivicos Tennis character_styles/toon_gloss, human ok to
// reuse). Soft 2-band toon with a gently graded lit side, a hard glossy highlight blob and a bright
// sky-blue rim, over body_color x the baked AO.
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform vec4 shadow_color : source_color = vec4(0.5, 0.54, 0.86, 1.0);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.6;
uniform float band_edge : hint_range(-1.0, 1.0) = 0.0;
uniform float band_softness : hint_range(0.001, 0.3) = 0.06;
uniform float lit_gradient : hint_range(0.0, 1.0) = 0.2;
uniform float lit_level : hint_range(0.3, 1.5) = 0.9;
uniform float gloss_size : hint_range(0.0, 1.0) = 0.35;
uniform float gloss_strength : hint_range(0.0, 2.0) = 0.7;
uniform vec4 rim_color : source_color = vec4(0.75, 0.9, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.5;

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

void fragment() {
	float ao = texture(ao_map, UV).r;
	float pm = f_pattern(v_flat);  // the stamp: a lighter tint on the toy plastic (a printed sticker)
	ALBEDO = mix(body_color.rgb, f_accent(mix(body_color.rgb, vec3(1.0), 0.45)), pm) * mix(0.6, 1.0, ao);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = 1.0;
}

void light() {
	float local_k = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(band_edge - band_softness, band_edge + band_softness, ndl) * smoothstep(0.3, 0.7, ATTENUATION);
	float grad = mix(1.0 - lit_gradient, 1.0, clamp(ndl, 0.0, 1.0));
	vec3 shade = mix(shadow_color.rgb * shadow_strength, vec3(grad * lit_level), lit);
	DIFFUSE_LIGHT += shade * LIGHT_COLOR / PI * local_k;
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	float g = smoothstep(1.0 - gloss_size * 0.1, 1.0 - gloss_size * 0.1 + 0.01, nh) * lit;
	SPECULAR_LIGHT += g * gloss_strength * LIGHT_COLOR / PI * local_k;
	float rim = smoothstep(0.3, 0.45, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0));
	SPECULAR_LIGHT += rim * rim_strength * rim_color.rgb * LIGHT_COLOR / PI * local_k;
}
