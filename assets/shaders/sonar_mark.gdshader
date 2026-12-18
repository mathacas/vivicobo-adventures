shader_type spatial;
// Sonar mark over something stuck to the floor (SonarFx): a laser-green ring that pops in with an
// overshoot when the sonar ring reaches it, breathes, then fades. Flat on the floor, additive.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.45, 1.0, 0.2);
uniform float t = 0.0;        // s since the sonar ring reached it
uniform float hold = 3.2;     // s before it fades
uniform float energy = 3.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;           // -1..1 over the quad
	float r = length(p);
	float pop = clamp(t / 0.32, 0.0, 1.0);
	// ease-out-back: overshoots a little, then settles
	float c1 = 1.70158;
	float e = 1.0 + (c1 + 1.0) * pow(pop - 1.0, 3.0) + c1 * pow(pop - 1.0, 2.0);
	float breathe = 1.0 + 0.06 * sin(t * 6.0) * smoothstep(0.3, 0.8, t);
	float rad = 0.62 * e * breathe;
	float ring = exp(-pow((r - rad) / 0.07, 2.0));
	float halo = exp(-pow((r - rad) / 0.2, 2.0)) * 0.35;
	float disc = (1.0 - smoothstep(0.0, rad, r)) * 0.18 * smoothstep(0.0, 0.2, t);
	float fade = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(hold, hold + 0.6, t));
	float a = (ring + halo + disc) * fade * (1.0 - smoothstep(0.92, 1.0, r));
	ALBEDO = color * energy * a;
}
