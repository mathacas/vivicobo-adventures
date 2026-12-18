shader_type spatial;
// "Vidro": tinted glass. The screen behind is refracted (bent more toward the silhouette, where the
// glass is thicker), FROSTED (a blurred mip, so the floor trail behind the robot never reads sharp) and
// only partly seen: the rest is the shell's inner wall, a deep body_color volume that is lighter up top and
// closes toward the bottom (the sides see through least). A fresnel rim with a fake sky reflection and a
// sharp sun glint (both from Vivicos Tennis character_styles/glass, human ok to reuse). The look is
// EMISSION over a black albedo.
render_mode cull_back, diffuse_lambert;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float tint : hint_range(0.0, 1.0) = 0.55;      // how coloured the clear part is
uniform float edge_tint : hint_range(0.0, 1.0) = 0.85; // how coloured the thick edges are
uniform float refraction = 0.08;
uniform float frost : hint_range(0.0, 6.0) = 3.6;       // blur (screen mip) of what is seen through
uniform float see_through : hint_range(0.0, 1.0) = 0.62;  // on the top; the rest is the inner wall
uniform float side_see : hint_range(0.0, 1.0) = 0.3;     // on the side walls (the floor trail is right there)
uniform float inner_dark : hint_range(0.0, 1.0) = 0.42;    // inner wall brightness (x body_color)
uniform float rim_glow = 0.35;
uniform float reflect_strength : hint_range(0.0, 1.0) = 0.55;  // fake sky at grazing angles
uniform float fresnel_power : hint_range(0.5, 8.0) = 2.5;
uniform float glint_strength : hint_range(0.0, 4.0) = 2.2;
uniform float glint_power : hint_range(4.0, 512.0) = 220.0;
uniform vec4 sky_color : source_color = vec4(0.62, 0.66, 1.0, 1.0);     // lavender sky (the stage)
uniform vec4 horizon_color : source_color = vec4(1.0, 0.95, 0.9, 1.0);
uniform vec4 ground_color : source_color = vec4(0.55, 0.45, 0.5, 1.0);

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

// fake environment seen along the world reflection vector (tennis glass)
vec3 env(vec3 r) {
	float y = r.y;
	vec3 up = mix(horizon_color.rgb, sky_color.rgb, smoothstep(0.02, 0.55, y));
	vec3 down = mix(horizon_color.rgb * 0.9, ground_color.rgb, smoothstep(0.0, 0.2, -y));
	return (y >= 0.0 ? up : down) + horizon_color.rgb * exp(-pow(y * 14.0, 2.0)) * 0.6;
}

void fragment() {
	float face = f_facing(NORMAL, VIEW);
	float pm = f_pattern(v_flat);  // the stamp is frosted (sandblasted) glass: blurrier, less see-through
	float fr = frost + pm * 2.2;
	float thick = 1.0 - face;
	vec2 off = NORMAL.xy * refraction * (0.25 + thick * thick * 1.6);
	vec3 behind = textureLod(screen_tex, SCREEN_UV - off, fr).rgb;
	// a touch of chromatic split right at the rim
	behind.r = textureLod(screen_tex, SCREEN_UV - off * 1.08, fr).r;
	behind.b = textureLod(screen_tex, SCREEN_UV - off * 0.92, fr).b;
	vec3 glass = mix(vec3(1.0), body_color.rgb, mix(tint, edge_tint, smoothstep(0.2, 0.95, thick)));
	float ao = texture(ao_map, UV).r;
	// how much of the outside is seen: most on the top, little on the side walls, none at the very rim
	float up = smoothstep(0.25, 0.85, normalize(v_onrm).y);
	float see = mix(side_see, see_through, up) * (1.0 - smoothstep(0.55, 1.0, thick) * 0.6) * (1.0 - pm * 0.55);
	// the inner wall: deep body colour, a soft light from above, darker in the creases (ao)
	vec3 inner = body_color.rgb * inner_dark * mix(0.55, 1.15, up) * mix(0.6, 1.0, ao)
		+ body_color.rgb * f_fbm(v_obj * 40.0) * 0.06;
	vec3 n_w = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float fres = pow(thick, fresnel_power);
	ALBEDO = vec3(0.0);
	EMISSION = mix(inner, behind * glass * mix(0.75, 1.0, ao), see) * (1.0 - fres * reflect_strength)
		+ env(reflect(-v_w, n_w)) * fres * reflect_strength
		+ body_color.rgb * pow(thick, 3.0) * rim_glow * 0.4;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = 0.05;
	SPECULAR = 0.5;
	AO = ao;
}

void light() {
	// the glint only (the glass is see-through, no diffuse)
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	SPECULAR_LIGHT += pow(nh, glint_power) * glint_strength * ATTENUATION * LIGHT_COLOR;
}
