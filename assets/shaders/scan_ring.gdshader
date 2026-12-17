shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, cull_disabled, shadows_disabled;
// Radial "analysing" ring over a dirt the scanner has never read (RobotScanner): a track ring
// fills clockwise from the top; at 1 it flashes. Billboard quad, UV 0..1.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float flash = 0.0;          // 0..1 burst when it completes
uniform vec4 fill_color : source_color = vec4(0.12, 0.92, 0.08, 1.0);  // saturated: AgX washes pale greens out (human)
uniform vec4 track_color : source_color = vec4(0.08, 0.05, 0.16, 0.8);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r) * 1.2;
	float ring = smoothstep(0.62 - aa, 0.62 + aa, r) * (1.0 - smoothstep(0.92 - aa, 0.92 + aa, r));
	// dark rim around the whole ring so it reads on any floor
	float rim = smoothstep(0.54 - aa, 0.54 + aa, r) * (1.0 - smoothstep(1.0 - aa, 1.0, r)) * (1.0 - ring);
	// angle 0 at the top, growing clockwise
	float a = fract(atan(p.x, p.y) / 6.28318);
	float filled = step(a, progress);
	vec4 col = mix(track_color, fill_color, filled);
	col.rgb += vec3(flash);
	// soft glow disc inside when it flashes
	float disc = (1.0 - smoothstep(0.0, 0.62, r)) * flash * 0.6;
	ALBEDO = mix(vec3(0.05, 0.03, 0.1), col.rgb, ring);
	ALPHA = max(max(ring * col.a, rim * 0.85), disc);
}
