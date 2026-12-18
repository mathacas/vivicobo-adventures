shader_type spatial;
// "Gelinho": frosted glass. The screen behind is blurred (screen mip) and softly bent; a milky
// body_color haze, a sugary sparkle in the frost and a clear, polished rim.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float frost : hint_range(0.0, 6.0) = 3.4;    // blur (screen mip level)
uniform float haze : hint_range(0.0, 1.0) = 0.38;    // milky white-body mix
uniform float refraction = 0.03;
uniform float sparkle = 1.2;

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

void fragment() {
	float face = f_facing(NORMAL, VIEW);
	float thick = 1.0 - face;
	// the frost grain: a crunchy micro normal from model-space noise
	vec3 g = v_obj * 380.0;
	vec2 grain = vec2(f_noise(g) - 0.5, f_noise(g + 13.7) - 0.5);
	vec2 off = (NORMAL.xy * (0.3 + thick * 1.4) + grain * 0.6) * refraction;
	vec3 behind = textureLod(screen_tex, SCREEN_UV - off, frost * (0.6 + 0.4 * face)).rgb;
	vec3 milk = mix(vec3(0.96, 0.97, 1.0), body_color.rgb, 0.7);
	float ao = texture(ao_map, UV).r;
	float fr = f_fresnel(face, 0.04);
	vec3 seen = mix(behind * mix(vec3(1.0), body_color.rgb, 0.65), milk * 0.65, haze);
	// glints: rare bright grains that catch the light
	float glint = smoothstep(0.86, 0.95, f_noise(v_obj * 900.0 + vec3(0.0, TIME * 0.05, 0.0)));
	ALBEDO = milk * 0.12 * ao;
	EMISSION = seen * (1.0 - fr) * mix(0.7, 1.0, ao) + vec3(glint) * sparkle * 0.25 * face;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	// frost in the middle, polished at the rim
	ROUGHNESS = mix(0.48, 0.1, smoothstep(0.35, 0.9, thick)) + f_seam(UV) * 0.2;
	SPECULAR = 0.6;
	CLEARCOAT = 0.4 * smoothstep(0.4, 0.9, thick);
	CLEARCOAT_ROUGHNESS = 0.08;
	RIM = 0.25;
	RIM_TINT = 0.2;
	AO = ao;
}
