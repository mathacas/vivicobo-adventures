shader_type spatial;
// PBR detail over a low-poly prop's colour atlas (Tiny Treats / KayKit gradient atlas): the prop
// keeps its own colours, and a tiling PBR set (wood grain, fabric weave...) adds surface detail by
// triplanar mapping in object space: luminance variation, normal and roughness. With no detail set
// it is a clean glossy material (ceramic, plastic).

uniform sampler2D atlas : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);  // plain blocks: no atlas, just a colour
uniform sampler2D detail_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_detail = true;
uniform float detail_scale = 1.5;       // tiles per metre (object space * node scale)
uniform float detail_strength = 0.55;   // how much the detail's light/dark shows on the colour
uniform float normal_strength = 0.8;
uniform float roughness = 0.6;          // without detail
uniform float rough_bias = 0.0;
uniform float clearcoat = 0.0;
uniform float specular = 0.5;
uniform float see_radius = 0.42;     // m: hole around the robot when this prop is in front of it
global uniform vec3 robot_pos;
global uniform float robot_covered;  // 0..1, eased: something is right above the robot (Robot._update_covered)

varying vec3 v_pos;
varying vec3 v_nrm;

void vertex() {
	v_pos = VERTEX;
	v_nrm = abs(NORMAL);
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void fragment() {
	// see-through (x-ray): only while the robot is UNDER something (a table, a chair: raycast up),
	// and only on surfaces higher than the robot, between the camera and it. A dithered hole that
	// grows in and out with robot_covered. Low things (rug, ducky) and props merely in front never cut.
	vec3 rv = (VIEW_MATRIX * vec4(robot_pos, 1.0)).xyz;
	float wy = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
	if (robot_covered > 0.01 && wy > robot_pos.y + 0.06 && VERTEX.z > rv.z + 0.06) {
		vec4 cr = PROJECTION_MATRIX * vec4(rv, 1.0);
		vec4 cf = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
		vec2 diff = cf.xy / cf.w - cr.xy / cr.w;
		vec2 off = vec2(diff.x / PROJECTION_MATRIX[0][0], diff.y / PROJECTION_MATRIX[1][1]) * cr.w;
		float rr = see_radius * robot_covered;
		float keep = smoothstep(rr * 0.7, rr, length(off));
		ivec2 q = ivec2(FRAGCOORD.xy) % 4;
		const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if (keep < (bayer[q.y * 4 + q.x] + 0.5) / 16.0) {
			discard;
		}
	}
	vec3 base = texture(atlas, UV).rgb * tint.rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	CLEARCOAT = clearcoat;
	CLEARCOAT_ROUGHNESS = 0.1;
	if (use_detail) {
		vec3 w = pow(v_nrm, vec3(4.0));
		w /= (w.x + w.y + w.z);
		vec3 p = v_pos * detail_scale;
		vec3 d = tri(detail_albedo, p, w).rgb;
		float lum = dot(d, vec3(0.299, 0.587, 0.114));
		// keep the atlas colour, borrow only the detail's light and dark (centred on its mean)
		base *= clamp(1.0 + (lum - 0.45) * 2.0 * detail_strength, 0.5, 1.5);
		vec3 n = tri(detail_normal, p, w).rgb;
		NORMAL_MAP = n;
		NORMAL_MAP_DEPTH = normal_strength;
		ROUGHNESS = clamp(tri(detail_rough, p, w).r + rough_bias, 0.04, 1.0);
	}
	ALBEDO = base;
}
