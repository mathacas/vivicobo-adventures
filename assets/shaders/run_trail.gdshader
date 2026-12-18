shader_type spatial;
// Running trail ribbon behind the robot (RobotTrail): a translucent streak in the skin's body colour.
// UV.x = age (0 newest), UV.y across. Soft edges across the width, and an eased fade to 0 over the
// last ~40% of the length so the tail never shows a cut.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.48, 0.33, 0.93);  // set from the skin (RobotTrail.set_tint)
uniform float head_alpha = 0.3;  // 60% of the old 0.5 (human: "tá muito opaco")
uniform float light_mul = 1.0;  // < 1 in the dark (RobotLights): an unshaded streak must not glow in a dark room

void fragment() {
	float age = UV.x;
	float e = abs(UV.y * 2.0 - 1.0);
	float across = 1.0 - smoothstep(0.8, 0.97, e);       // a defined ribbon with a crisp (anti-aliased) edge
	float tail = 1.0 - smoothstep(0.7, 1.0, age);        // fades only at the tail end
	float body = 1.0;
	ALBEDO = tint * light_mul;
	ALPHA = clamp(head_alpha * across * tail * body * COLOR.a * mix(0.4, 1.0, light_mul), 0.0, 1.0);
}
