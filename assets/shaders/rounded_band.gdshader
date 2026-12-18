shader_type spatial;
// A band on the robot body (visor, trim, gauge track) cut to a rounded rectangle in its own UV
// space. UV must be length-proportional (Robot._bent_band / _lid_arc); size_m is the band's
// real size in meters so the corner radius stays round. Edge is anti-aliased (alpha to coverage
// with MSAA).
render_mode cull_back;  // back faces showed through the glass skins (human: a purple gauge and eyes inside)

uniform vec3 color : source_color = vec3(0.16);
uniform float emission = 0.0;        // 0 = plain plastic
uniform vec2 size_m = vec2(0.1, 0.02);
uniform float radius_m = 0.006;
uniform float roughness = 0.45;
uniform float clearcoat = 0.0;
uniform float specular = 0.5;
uniform float grain = 0.3;          // fine roughness grain (dark plastic); 0 for glass

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rounded_sd(vec2 uv) {
	vec2 p = (uv - 0.5) * size_m;
	float r = min(radius_m, min(size_m.x, size_m.y) * 0.5);
	vec2 q = abs(p) - (size_m * 0.5 - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float sd = rounded_sd(UV);
	float aa = max(fwidth(sd), 1e-5);
	ALPHA = 1.0 - smoothstep(-aa, aa, sd);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.4;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
	ALBEDO = color;
	EMISSION = color * emission;
	float g = hash(floor(UV * size_m / 0.0012));
	ROUGHNESS = clamp(roughness + (g - 0.5) * grain, 0.0, 1.0);
	SPECULAR = specular;
	CLEARCOAT = clearcoat;
	CLEARCOAT_ROUGHNESS = grain > 0.0 ? 0.3 : 0.0;
}
