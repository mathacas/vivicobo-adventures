shader_type spatial;
// Running trail ribbon behind the robot (RobotTrail): a soft light streak, brightest at the robot
// and in the middle of the ribbon, fading with age (UV.x 0 = newest) and toward both edges.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 edge_color : source_color = vec3(0.78, 0.74, 1.0);  // saturated so it reads on pale floors
uniform vec3 core_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float energy = 1.6;

void fragment() {
	float age = UV.x;
	// hard edges (human: "mais duro"): solid ribbon with a thin anti-aliased rim
	float e = abs(UV.y * 2.0 - 1.0);
	float across = 1.0 - smoothstep(0.82, 0.95, e);
	float a = (1.0 - age) * across * COLOR.a;
	ALBEDO = mix(edge_color, core_color, 1.0 - smoothstep(0.35, 0.8, e)) * energy;
	ALPHA = clamp(a * 0.95, 0.0, 1.0);
}
