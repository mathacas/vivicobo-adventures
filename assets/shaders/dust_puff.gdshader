// Ported from Vivicos Tennis (scripts/prototype/vfx/chibi_dust_puff.gdshader), with the human's ok.
shader_type spatial;
// One Chibi dust puff (docs/efeitos.md 36), drawn by chibi_dust.gd through ONE MultiMesh of
// camera-facing quads. Cozy toon cloud: a round blob with a lumpy rim, two-tone shading (warm lit
// top-left, soft shadow bottom-right, as if lit by the sun), a thin darker rim at the base and a
// cartoon "dissolve" at the end of life (the lumpy edge erodes inwards unevenly).
// Per instance: COLOR = tint + alpha; INSTANCE_CUSTOM = (half size m, roll rad, dissolve 0..1, seed).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 shadow_color : source_color = vec4(0.86, 0.76, 0.65, 1.0);
uniform vec4 light_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
uniform float lumps = 4.0;

varying float v_dissolve;
varying float v_seed;

void vertex() {
	float s = INSTANCE_CUSTOM.x;
	float r = INSTANCE_CUSTOM.y;
	v_dissolve = INSTANCE_CUSTOM.z;
	v_seed = INSTANCE_CUSTOM.w;
	vec2 v = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// pushed towards the camera by ~its size so the ground plane never slices the round puff
	VERTEX = vec3(v * s, s * 1.1);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;  // y up
	float ang = atan(p.y, p.x);
	float rim = 0.88 + 0.045 * sin(ang * lumps + v_seed * 6.28) + 0.02 * sin(ang * (lumps + 3.0) - v_seed * 4.0);
	// dissolve: the edge erodes inwards, unevenly (soft noise), into a few round crumbs
	float wob = vnoise(p * 1.6 + v_seed * 17.0) * 0.8 + vnoise(p * 3.2 - v_seed * 9.0) * 0.2;
	rim *= 1.0 - v_dissolve * (0.35 + 0.65 * wob);
	float d = length(p) / max(rim, 0.001);  // 1 at the lumpy edge
	float aa = fwidth(d) * 1.5;
	float body = 1.0 - smoothstep(1.0 - aa, 1.0, d);
	// sphere-ish normal, key from the upper left; 2-band toon + a soft terminator
	vec3 n = normalize(vec3(p / rim, sqrt(max(1.0 - d * d, 0.0)) + 0.15));
	float key = dot(n, normalize(vec3(-0.5, 0.7, 0.5)));
	float lit = smoothstep(-0.05, 0.2, key);
	vec3 col = mix(shadow_color.rgb, light_color.rgb, lit) * COLOR.rgb;
	col = mix(col, shadow_color.rgb * COLOR.rgb * 0.88, smoothstep(0.82, 1.0, d) * smoothstep(0.2, -0.6, p.y) * 0.6);
	ALBEDO = col;
	ALPHA = COLOR.a * body;
}
