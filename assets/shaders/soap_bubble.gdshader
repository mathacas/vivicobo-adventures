shader_type spatial;
// Soap bubble sprite (SoapBubbles, MultiMesh of camera-facing quads). A see-through soap dome: a soft
// rainbow ring with anti-aliased edges (fwidth: no shimmer at any size), a faint film inside and two
// small window highlights. Additive and depth-free: no sorting flicker, nothing for SSR / DOF to smear.
// INSTANCE_CUSTOM.r = pop 0..1 (fades), .g = seed, .b = fade-in 0..1.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "res://assets/shaders/floor_fx.gdshaderinc"

varying float v_pop;
varying float v_seed;
varying float v_in;

void vertex() {
	v_pop = INSTANCE_CUSTOM.r;
	v_seed = INSTANCE_CUSTOM.g;
	v_in = INSTANCE_CUSTOM.b;
	// billboard: keep the instance position and scale, face the camera
	float s = length(MODEL_MATRIX[0].xyz);
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// the floor-FX rule: lifted in depth so a rug edge never covers it
	VERTEX = floor_fx_lift((mv * vec4(VERTEX.xy * s, 0.0, 1.0)).xyz, PROJECTION_MATRIX);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float aa = max(fwidth(d), 0.02) * 1.5;
	// ring: brightest just inside the edge, fading inward (a thin film seen edge-on)
	float edge = 1.0 - smoothstep(1.0 - aa, 1.0, d);
	float ring = edge * smoothstep(0.55, 0.95, d);
	float film = edge * 0.12;
	// rainbow sliding around the ring
	float h = atan(p.y, p.x) / 6.28318 + d * 0.6 + TIME * 0.2 + v_seed;
	vec3 rb = 0.6 + 0.4 * cos(6.28318 * (h + vec3(0.0, 0.33, 0.67)));
	vec3 col = mix(vec3(1.0), rb, 0.55);
	// two soft highlights (window light), upper left big, lower right small
	float h1 = 1.0 - smoothstep(0.0, 0.22 + aa, length(p - vec2(-0.38, 0.4)));
	float h2 = 1.0 - smoothstep(0.0, 0.12 + aa, length(p - vec2(0.42, -0.36)));
	float a = (ring * 0.75 + film + h1 * 0.7 + h2 * 0.4) * (1.0 - v_pop) * v_in;
	ALBEDO = col * a;
}
