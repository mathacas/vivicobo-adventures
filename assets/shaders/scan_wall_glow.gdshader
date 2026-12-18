shader_type spatial;
// Light of the scanner spilling onto walls and props (RobotScanner builds the strip each frame from
// its rays): a soft laser-green band on the lower part of the surface, brightest at the floor and
// fading upward. COLOR.r = strength along the strip, COLOR.g = hit distance / reach (the glow
// appears when the sweeping front gets there). Additive, depth tested, no shadows.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.45, 1.0, 0.2);
uniform float progress = 0.0;
uniform float hold = 0.0;
uniform float energy = 3.0;

varying vec2 v_strip;

void vertex() {
	v_strip = COLOR.rg;
}

void fragment() {
	float up = UV.y;  // 0 at the floor, 1 at the top of the band
	float vertical = pow(1.0 - up, 2.2);
	float swept = 1.0 - smoothstep(progress - 0.3, progress, v_strip.y);
	float fade = mix(1.0 - smoothstep(0.55, 1.0, progress), 1.0, hold);
	float a = v_strip.x * vertical * swept * fade;
	ALBEDO = color * energy * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
