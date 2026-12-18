// Shared by the special body finishes (assets/shaders/robot_finishes/*.gdshader): the same inputs as
// robot_body.gdshader (the baked shell maps + body_color), so RobotModel can swap body_mat.shader and keep
// its parameters. Plus small noise helpers. Model-space varyings for seamless procedural detail.

uniform sampler2D ao_map : source_color, hint_default_white, filter_linear_mipmap;     // shell_albedo (grey AO)
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;                        // shell_normal (holes, seams)
uniform sampler2D rough_map : hint_default_white, filter_linear_mipmap;                  // shell_rough (G: 0.3 satin, rougher seams)
uniform vec4 body_color : source_color = vec4(0.55, 0.3, 0.93, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0);  // Cor 2 (RobotModel), when custom_accent is 1
uniform float custom_accent = 0.0;
// the second colour for a finish's stamp: Cor 2 when chosen, else a tone of the body colour
vec3 f_accent(vec3 auto_tone) {
	return mix(auto_tone, accent_color.rgb, custom_accent);
}

varying vec3 v_obj;
varying vec3 v_onrm;

float f_hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float f_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(f_hash13(i), f_hash13(i + vec3(1, 0, 0)), f.x), mix(f_hash13(i + vec3(0, 1, 0)), f_hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(f_hash13(i + vec3(0, 0, 1)), f_hash13(i + vec3(1, 0, 1)), f.x), mix(f_hash13(i + vec3(0, 1, 1)), f_hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float f_fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * f_noise(p);
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return s;
}
// 0 at the silhouette .. 1 facing the camera
float f_facing(vec3 n_view, vec3 view) {
	return clamp(dot(normalize(n_view), normalize(view)), 0.0, 1.0);
}
// Schlick fresnel from the facing term
float f_fresnel(float facing, float f0) {
	return f0 + (1.0 - f0) * pow(1.0 - facing, 5.0);
}
// the shell's seams and holes (rough map rises above the 0.3 satin there): 0..1
float f_seam(vec2 uv) {
	return smoothstep(0.34, 0.5, texture(rough_map, uv).g);
}

// ---- Patterns over a finish (human: the stamp shapes how the finish behaves). RobotModel sends the body
// pattern id (PATTERNS, same ids as robot_body.gdshader); each finish reads f_pattern() as a 0..1 mask and
// uses it its own way (holo shifts the rainbow, glass frosts, toy goes matte...). 0 everywhere for Lisa.
// v_flat = the shell unrolled (UV2, metres, continuous over lid and walls) - every finish's vertex() sets it.
uniform int pattern = 0;
varying vec2 v_flat;

float f_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float f_pattern(vec2 q) {
	if (pattern == 0) {
		return 0.0;
	}
	vec2 w;
	if (pattern == 1 || pattern == 5) {             // dots (salpicado: small, random)
		float cell = pattern == 1 ? 0.034 : 0.016;
		vec2 g = q / cell;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 f = fract(g) - 0.5;
		float r = pattern == 1 ? 0.27 : 0.18 * step(0.45, f_hash12(floor(g)));
		float aa = length(fwidth(g)) * 0.5;
		return 1.0 - smoothstep(r - aa, r + aa, length(f));
	}
	if (pattern == 2 || pattern == 8) {             // diagonal stripes (8: they run)
		float sl = (q.x + q.y) * 0.7071 / 0.05 + (pattern == 8 ? TIME * 0.6 : 0.0);
		float s = abs(fract(sl) - 0.5) * 2.0;
		float aa = fwidth(sl) * 2.0;
		return smoothstep(0.55 - aa, 0.55 + aa, s);
	}
	if (pattern == 3) {                              // checker (box-filtered)
		vec2 g = q / 0.045;
		w = max(fwidth(g) * 0.5, vec2(1e-5));
		vec2 i = 2.0 * (abs(fract((g - 0.5 * w) * 0.5) - 0.5) - abs(fract((g + 0.5 * w) * 0.5) - 0.5)) / w;
		return 0.5 - 0.5 * i.x * i.y;
	}
	// camo, galaxies, fire, rainbow, lava: soft organic blotches
	float n = f_fbm(vec3(q * 28.0, pattern == 4 ? 0.0 : TIME * 0.15));
	return smoothstep(0.47, 0.53, n);
}
