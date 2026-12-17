shader_type spatial;
// Clear glass cover (robot visor, water gauge, later windows/jars). Transparent, a near-mirror
// with Fresnel (more reflective at grazing angles) and a painted "toy glint": a soft streak that
// reads as glass even when there is nothing bright to reflect. Optional rounded-rect clip in UV
// space (size_m > 0), anti-aliased, like rounded_band.gdshader.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.92, 0.97, 1.0);
uniform float base_alpha = 0.06;
uniform float fresnel_alpha = 0.55;
uniform float glint = 0.9;              // painted highlight strength
uniform float glint_pos = 0.28;         // where along UV.x the streak sits
uniform vec2 size_m = vec2(0.0);        // 0 = no clip
uniform float radius_m = 0.005;

float rounded_sd(vec2 uv) {
	vec2 p = (uv - 0.5) * size_m;
	float r = min(radius_m, min(size_m.x, size_m.y) * 0.5);
	vec2 q = abs(p) - (size_m * 0.5 - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float mask = 1.0;
	if (size_m.x > 0.0) {
		float sd = rounded_sd(UV);
		float aa = max(fwidth(sd), 1e-5);
		mask = 1.0 - smoothstep(-aa, aa, sd);
	}
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	// two slanted streaks, one wide and soft, one thin: the classic glossy-toy glint
	// measured in meters (size_m) so a long gauge and a short visor get the same small, 45-degree glint
	vec2 sz = size_m.x > 0.0 ? size_m : vec2(0.1, 0.02);
	float s = (UV.x - glint_pos) * sz.x + (UV.y - 0.5) * sz.y;
	float streak = exp(-pow(s / 0.0035, 2.0)) + 0.7 * exp(-pow((s - 0.0075) / 0.0012, 2.0));
	streak *= smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.65, UV.y);
	float g = streak * glint;
	ALBEDO = tint;
	ROUGHNESS = 0.02;
	METALLIC = 0.0;
	SPECULAR = 1.0;
	EMISSION = vec3(g) * 0.9;
	ALPHA = clamp((base_alpha + fres * fresnel_alpha + g * 0.6) * mask, 0.0, 1.0);
}
