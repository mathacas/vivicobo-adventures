shader_type spatial;
// Dryer (Secador) warm air cone (DryerFX): heat shimmer. Refracts what is behind it with rippling
// noise that flows away from the robot, plus faint warm streaks so it reads even on a still frame.
// Transparent, unshaded, depth-free (nothing for SSR / DOF to smear). UV.y runs along the cone
// (0 at the wide far end, 1 at the nozzle on a CylinderMesh). `fade` 0..1 = how strong it blows.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fade = 0.0;
uniform float strength = 0.035;
uniform vec3 warm = vec3(1.0, 0.62, 0.35);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i), b = hash(i + vec2(1, 0)), c = hash(i + vec2(0, 1)), d = hash(i + vec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float along = 1.0 - UV.y;            // 0 at the nozzle, 1 far away
	float around = UV.x;
	// strongest a little out of the nozzle, fading softly at both ends and toward the silhouette
	float body = smoothstep(0.0, 0.25, along) * (1.0 - smoothstep(0.5, 0.95, along));
	float rim = smoothstep(0.15, 0.8, abs(dot(NORMAL, VIEW)));
	float k = body * rim * fade;
	// heat shimmer: the floor behind wobbles a little
	vec2 q = vec2(around * 9.0, along * 5.0 - TIME * 3.2);
	vec2 wob = vec2(vnoise(q), vnoise(q * 2.3 + vec2(4.1, -TIME * 1.7))) - 0.5;
	vec3 bg = textureLod(screen_tex, SCREEN_UV + wob * strength * k, 0.0).rgb;
	// cartoon wind lines: 6 wavy lines around the cone, broken into dashes that rush outward
	float lines = 6.0;
	float id = floor(around * lines);
	float u = fract(around * lines + sin(along * 7.0 - TIME * 5.0 + id * 2.1) * 0.12) - 0.5;
	float line = smoothstep(0.09, 0.02, abs(u));
	float dash = smoothstep(0.25, 0.45, fract(along * 1.6 - TIME * 2.4 + hash(vec2(id, 1.0)))) *
		smoothstep(0.95, 0.75, fract(along * 1.6 - TIME * 2.4 + hash(vec2(id, 1.0))));
	float w = line * dash * body * fade;
	vec3 airy = mix(vec3(1.0, 0.97, 0.92), warm, 0.45);
	ALBEDO = mix(bg + warm * 0.06 * k, airy, w * 0.8);
	ALPHA = clamp(k * k * 0.5 + w * 0.75, 0.0, 0.9);  // the shimmer itself stays faint (a hard slab read as a glitch)
}
