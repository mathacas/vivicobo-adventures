shader_type spatial;
// "Geleia": a gummy-candy body. Dense, saturated body_color that glows where it is thin (the edges)
// and lets a little of the room through (refraction), light shining through it (backlight + SSS),
// a wet glossy coat and a soft idle jiggle (the base stays put).
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float see_through : hint_range(0.0, 1.0) = 0.35;
uniform float refraction = 0.05;
uniform float jiggle = 0.0018;          // m of idle jiggle
uniform float jiggle_speed = 2.4;
uniform float inner_glow = 0.55;

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
	float t = TIME * jiggle_speed;
	// a slow squishy wave on the side wall (higher up moves more). Never on the lid and only INWARD, so the
	// top display and the gauge bar (flush with the lid) are never covered by the jelly
	float k = smoothstep(0.015, 0.09, VERTEX.y) * (1.0 - smoothstep(0.25, 0.6, NORMAL.y));
	VERTEX -= NORMAL * (0.5 + 0.5 * sin(t + VERTEX.y * 35.0 + VERTEX.x * 12.0)) * jiggle * k;
}

void fragment() {
	float face = f_facing(NORMAL, VIEW);
	float thin = pow(1.0 - face, 1.6);
	vec3 c = body_color.rgb;
	vec3 sat = clamp(c * 1.35 - vec3(dot(c, vec3(0.33))) * 0.35, 0.0, 1.0);   // candy-saturated
	vec3 deep = sat * sat * 0.6;                                               // the dense middle
	vec2 off = NORMAL.xy * refraction * (0.5 + thin * 1.5);
	vec3 behind = textureLod(screen_tex, SCREEN_UV - off, 1.5).rgb;
	float ao = texture(ao_map, UV).r;
	// little sugar bubbles trapped inside (seen through, so they barely move with the light)
	float bub = smoothstep(0.82, 0.9, f_noise(v_obj * 160.0)) * face;
	ALBEDO = mix(deep, sat, thin) * ao;
	EMISSION = (behind * sat * see_through * (0.5 + thin)
		+ sat * thin * inner_glow * 0.5
		+ vec3(1.0) * bub * 0.08) * mix(0.7, 1.0, ao);
	BACKLIGHT = sat * 0.6;
	SSS_STRENGTH = 0.6;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.5;   // gummy: softer seams
	ROUGHNESS = 0.16;
	SPECULAR = 0.7;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	RIM = 0.4;
	RIM_TINT = 0.7;
	AO = ao;
}
