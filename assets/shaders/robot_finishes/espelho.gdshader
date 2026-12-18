shader_type spatial;
// "Espelho": a chrome mirror lightly tinted with body_color (the room and the reflection probe show
// in it). The shell's seams stay a darker, softer metal so the shape still reads.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform float tint : hint_range(0.0, 1.0) = 0.3;
uniform float polish : hint_range(0.0, 0.3) = 0.03;   // roughness of the mirror

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

void fragment() {
	float ao = texture(ao_map, UV).r;
	float seam = f_seam(UV);
	vec3 chrome = mix(vec3(0.97, 0.97, 0.99), body_color.rgb, tint);
	// a faint polishing swirl, only in the roughness (the mirror wobbles a hair)
	float swirl = f_noise(v_obj * vec3(60.0, 20.0, 60.0));
	ALBEDO = chrome * mix(0.55, 1.0, ao) * (1.0 - seam * 0.5);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	float pm = f_pattern(v_flat);  // the stamp is satin (etched) on the mirror
	ROUGHNESS = polish + swirl * 0.03 + seam * 0.35 + pm * 0.28;
	METALLIC = 1.0;
	SPECULAR = 0.5;
	AO = ao;
}
