shader_type spatial;
// "Gotinha": a body made of water. The surface wobbles (vertex, the base stays put), slow ripples
// run over it (normal), the screen behind is refracted harder at the edges, body_color tints the
// water like a drop of syrup, and caustic-ish light lines dance on top.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float wobble = 0.0035;          // m of surface wobble
uniform float wobble_speed = 1.6;
uniform float ripple = 0.3;             // ripple normal strength
uniform float ripple_speed = 0.35;
uniform float refraction = 0.06;
uniform float tint : hint_range(0.0, 1.0) = 0.7;
uniform float caustics = 0.6;

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
	float t = TIME * wobble_speed;
	float w = sin(VERTEX.x * 31.0 + t * 1.3) * sin(VERTEX.z * 27.0 - t)
		+ 0.6 * sin((VERTEX.x + VERTEX.z) * 19.0 + t * 1.9 + VERTEX.y * 40.0);
	// only inward on the lid, so the top display and the gauge bar stay on top of the water
	float lid = smoothstep(0.35, 0.7, NORMAL.y);
	VERTEX += NORMAL * mix(w, -abs(w), lid) * wobble * smoothstep(0.012, 0.05, VERTEX.y);
}

float caustic(vec3 p, float t) {
	float a = f_noise(p + vec3(t, 0.0, t * 0.7));
	float b = f_noise(p * 1.3 + vec3(-t * 0.8, 3.1, t * 0.5));
	return pow(1.0 - clamp(abs(a - b) * 4.0, 0.0, 1.0), 10.0);
}

void fragment() {
	float t = TIME * ripple_speed;
	// ripples: a moving noise height, its gradient bends the normal (view space)
	vec3 q = v_obj * 40.0;
	float e = 0.35;
	float h0 = f_noise(q + vec3(0.0, t * 3.0, t));
	float hx = f_noise(q + vec3(e, t * 3.0, t));
	float hz = f_noise(q + vec3(0.0, t * 3.0, t + e));
	vec3 bump = (VIEW_MATRIX * MODEL_MATRIX * vec4(hx - h0, 0.0, hz - h0, 0.0)).xyz / e;
	vec3 n = normalize(NORMAL - bump * ripple * 0.6);
	float face = f_facing(n, VIEW);
	float thick = 1.0 - face;
	vec2 off = n.xy * refraction * (0.3 + thick * thick * 2.0);
	vec3 behind = textureLod(screen_tex, SCREEN_UV - off, 0.0).rgb;
	vec3 water = mix(vec3(0.85, 0.95, 1.0), body_color.rgb, mix(tint * 0.6, tint + 0.3, thick));
	float ao = texture(ao_map, UV).r;
	float fr = f_fresnel(face, 0.02);
	// caustic lines, brightest on the top (where light comes through)
	float up = smoothstep(-0.2, 0.9, normalize(v_onrm).y);
	float c = caustic(v_obj * 38.0, TIME * 0.6) * up;
	vec3 light = mix(vec3(1.0), body_color.rgb, 0.25);
	NORMAL = n;
	ALBEDO = vec3(0.0);
	EMISSION = behind * water * (1.0 - fr) * mix(0.8, 1.0, ao) + light * c * caustics * 0.5;
	ROUGHNESS = 0.03;
	SPECULAR = 0.7;
	CLEARCOAT = 0.6;
	CLEARCOAT_ROUGHNESS = 0.02;
	RIM = 0.3;
	RIM_TINT = 0.0;
	AO = ao;
}
