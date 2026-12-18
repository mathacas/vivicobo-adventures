shader_type spatial;
// Grass blades over a grass FloorPatch (scripts/floor/grass_field.gd). Adapted from Vivicos Golf's
// grass carpet: MultiMesh of tufts (3 crossed cards), real blade geometry (no alpha cutout).
// - Height = the patch mask's A channel at the tuft root (the robot mows it), so a cut lawn
//   slopes up into tall grass with no CPU work.
// - Normals = world up on every face (the "flat plane above the grass" trick): lit like the
//   ground, never dark cards.
// INSTANCE_CUSTOM: g = atlas variant (0/1), b = random. COLOR unused.
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(2.0);

uniform vec4 root_color : source_color = vec4(0.42, 0.68, 0.24, 1.0); // = floor grass_ground: roots melt into the lawn
uniform vec4 tip_color : source_color = vec4(0.26, 0.5, 0.12, 1.0);
/// Freshly cut tips are paler / yellower.
uniform vec4 cut_color : source_color = vec4(0.46, 0.68, 0.24, 1.0);
/// Tall (not yet mown) blades get deeper, darker tips (human: "mais escurinha nas pontas de cima"),
/// so a mown strip reads lighter and shorter next to them.
uniform vec4 tall_tip_color : source_color = vec4(0.09, 0.25, 0.05, 1.0);
uniform float tall_tip_amount : hint_range(0.0, 1.0) = 0.85;
/// = FloorPatch.GRASS_CUT: mask A at or below it is mown.
uniform float cut_height = 0.08;
/// Extra height of fully tall blades (share); set by grass_field.gd (TALL_BOOST, also in its AABB).
uniform float tall_boost = 0.4;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.7;
uniform float sss = 0.25;

// Robot: blades under it squash DOWN (whole tuft shrinks, no sideways push: long strands stuck out
// from under the shell, human), then spring back with a small overshoot once it has left.
// trail = recent robot spots (x, z, time) from grass_field.gd; trail_now = the same clock.
const int TRAIL_LEN = 24;
uniform vec3 trail[24];
uniform float trail_now = 0.0;
uniform float squash_radius = 0.2;   // full squash out to here (Robot.RADIUS 0.17 + blade lean)
uniform float squash_fade = 0.08;    // then fades over this much
uniform float squash_min = 0.1;      // tuft scale right under the robot
uniform float spring_decay = 4.0;    // spring back: exp(-decay t) cos(freq t) -> ~12% overshoot
uniform float spring_freq = 6.0;
uniform float wind_strength = 0.012;  // barely a breeze (human: "bem mais de boa")
uniform float wind_speed = 0.35;
// From Vivicos Tennis grass_carpet (human: "usa a grama do tênis"): scrolling noise wind waves,
// soft field variation, big warm/cool green patches, tops leaning a bit toward the camera.
uniform sampler2D wind_noise : filter_linear_mipmap, repeat_enable;
uniform vec2 wind_direction = vec2(1.0, 0.3);
uniform float wind_scale = 0.35;          // wave noise tiles per metre (diorama scale)
uniform float variation_scale = 0.6;
uniform float variation_amount : hint_range(0.0, 1.0) = 0.25;
uniform float patch_scale = 0.15;
uniform float patch_strength : hint_range(0.0, 1.0) = 0.1;
uniform float camera_lean : hint_range(0.0, 1.0) = 0.15;
uniform float root_blend : hint_range(0.0, 1.0) = 0.3;  // share of the blade that eases out of the ground colour

// Robot sonar (same globals and ring as floor_clean.gdshader): blades still to mow glow warm yellow.
#include "res://assets/shaders/sonar_front.gdshaderinc"
global uniform vec3 sonar_pos;
global uniform float sonar_age;
uniform float sonar_speed = 2.5;
uniform float sonar_range = 2.0;
uniform float sonar_hold = 4.0;

varying float v_tip;
varying float v_rand;
varying float v_tall;
varying float v_var;
varying vec2 v_xz;

vec3 green_patches(vec3 col, vec2 xz) {
	float pm = texture(wind_noise, xz * patch_scale + vec2(0.61, 0.13)).r - 0.5;
	col *= 1.0 + pm * patch_strength * 2.0;
	vec3 tone = pm > 0.0 ? vec3(1.06, 1.03, 0.82) : vec3(0.9, 1.0, 1.08);
	return mix(col, col * tone, clamp(abs(pm) * patch_strength * 6.0, 0.0, 1.0));
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	mat3 b = mat3(MODEL_MATRIX);
	float s2 = max(dot(b[1], b[1]), 1e-8);
	float tall = textureLod(mask_tex, (root.xz - mask_origin) / mask_size, 0.0).a;
	float tip = clamp(1.0 - UV.y, 0.0, 1.0);
	// uncut grass stands taller than the mask alone (human): cut stays as it is
	VERTEX.y *= tall * (1.0 + tall_boost * smoothstep(cut_height + 0.04, 0.75, tall));
	// robot: the latest time it covered this tuft decides the squash; after that it springs back
	float best = 0.0;
	float best_age = 100.0;
	for (int i = 0; i < TRAIL_LEN; i++) {
		float age = max(trail_now - trail[i].z, 0.0);
		float w = 1.0 - smoothstep(squash_radius, squash_radius + squash_fade, length(root.xz - trail[i].xy));
		if (w * exp(-age * 3.0) > best * exp(-best_age * 3.0)) {
			best = w;
			best_age = age;
		}
	}
	float t = max(best_age - 0.03, 0.0);  // the newest slot is "now": hold flat while under the robot
	float press = best * exp(-spring_decay * t) * cos(spring_freq * t);
	VERTEX *= 1.0 - (1.0 - squash_min) * press;
	// wind: soft waves, stronger on tall blades
	vec2 dir = length(wind_direction) > 0.001 ? normalize(wind_direction) : vec2(1.0, 0.0);
	float n = texture(wind_noise, root.xz * wind_scale - dir * TIME * wind_speed * wind_scale).r;
	vec3 off = vec3(dir.x, 0.0, dir.y) * (n * 1.6 - 0.5) * wind_strength * 2.0 * tall * tip * tip;
	// tops lean a little toward the camera when it looks down (fuller lawn from above)
	vec3 to_cam = CAMERA_POSITION_WORLD - root;
	float tl = length(to_cam);
	float look_down = tl > 1e-4 ? clamp(to_cam.y / tl, 0.0, 1.0) : 0.0;
	vec2 fc = to_cam.xz;
	vec2 lean_dir = length(fc) > 1e-4 ? normalize(fc) : vec2(0.0);
	off += vec3(lean_dir.x, 0.0, lean_dir.y) * camera_lean * look_down * tall * tip * tip;
	off *= 1.0 - (1.0 - squash_min) * clamp(press, 0.0, 1.0);  // squashed tufts do not lean out either
	VERTEX += transpose(b) * off / s2;
	v_tip = tip;
	v_rand = INSTANCE_CUSTOM.b;
	v_tall = tall;
	v_xz = root.xz;
	v_var = texture(wind_noise, root.xz * variation_scale + vec2(0.37, 0.71)).r - 0.5;
}

void fragment() {
	float tip = clamp(v_tip, 0.0, 1.0);
	vec3 top = mix(cut_color.rgb, tip_color.rgb, smoothstep(0.1, 0.5, v_tall));
	vec3 col = mix(root_color.rgb, top, smoothstep(root_blend, 1.0, tip)) * mix(1.0, 0.92 + 0.16 * v_rand, tip);
	col *= 1.0 + v_var * variation_amount;
	col = mix(col, col * vec3(1.1, 1.04, 0.75), clamp(v_var * variation_amount * 2.0, 0.0, 1.0));
	col = green_patches(col, v_xz);
	// uncut: the top of the blade darkens toward a deep green, more the taller it still is
	float grown = smoothstep(cut_height + 0.04, 0.75, v_tall);
	vec3 deep = tall_tip_color.rgb * (0.92 + 0.16 * v_rand) * (1.0 + v_var * variation_amount);
	col = mix(col, deep, grown * smoothstep(0.25, 1.0, tip) * tall_tip_amount);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	// Sonar: the ring lights every blade still to mow (cut ones stay green), fading like dirt
	if (sonar_age < sonar_hold + sonar_range / sonar_speed) {
		float dd = length(v_xz - sonar_pos.xz);
		float since = sonar_age - sonar_arrive(dd, sonar_range);
		if (dd < sonar_range && since > 0.0) {
			float lit = (1.0 - smoothstep(sonar_hold * 0.6, sonar_hold, since)) * smoothstep(0.0, 0.08, since);
			lit *= 1.0 - smoothstep(sonar_range * 0.25, sonar_range, dd);
			float left = smoothstep(cut_height + 0.02, cut_height + 0.15, v_tall) * lit * mix(0.35, 1.0, tip);
			ALBEDO = mix(ALBEDO, vec3(0.45, 1.0, 0.2), left * 0.8);
			EMISSION = vec3(0.45, 1.0, 0.2) * left * 0.6;
		}
	}
	ROUGHNESS = roughness_value;
	SPECULAR = 0.3;
	BACKLIGHT = col * sss;
	// every card face gets the world up normal: lit like the ground
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
}
