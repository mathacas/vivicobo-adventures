shader_type spatial;
// The liquid inside the "Líquido" finish (human: a real-looking liquid that waves, not a stiff plane). A
// subdivided disc (the surface, COLOR.r = 1) plus a skirt down to the floor of the shell (COLOR.r = 0 at
// its bottom), built by RobotModel._make_liquid. The surface height is a sum of sloshing modes that
// RobotModel simulates (shallow water on a 24 x 24 grid, height_tex) from the robot's motion, plus tiny
// travelling ripples; normals come from the
// same height function. Opaque (the glass shell refracts it from the screen texture): the look of a
// translucent liquid is faked - deep colour with depth, light scattering through the crests, a fresnel
// sky reflection and a sharp sun glint.
render_mode cull_disabled;

uniform vec4 liquid_color : source_color = vec4(0.2, 0.75, 0.95, 1.0);
uniform float level = 0.074;        // model-space y of the surface at rest
uniform float floor_y = 0.048;
uniform sampler2D height_tex : filter_linear, repeat_disable;  // RobotModel shallow-water sim heights (m), the disc mapped to 0..1
uniform float stir = 0.0;           // 0..1 ripples
uniform float radius = 0.152;
uniform vec4 sky_color : source_color = vec4(0.62, 0.66, 1.0, 1.0);
uniform vec4 horizon_color : source_color = vec4(1.0, 0.95, 0.9, 1.0);

varying float v_depth;     // 0 at the surface .. 1 at the floor
varying vec3 v_pos;

float h_at(vec2 xz) {
	vec2 uv = xz / (2.0 * radius) + 0.5;
	float h = texture(height_tex, uv).r;
	h += (sin(dot(xz, vec2(58.0, 21.0)) + TIME * 4.6) + sin(dot(xz, vec2(-25.0, 61.0)) - TIME * 5.3)) * (0.0002 + stir * 0.0006);
	return level + h;
}

void vertex() {
	vec2 xz = VERTEX.xz;
	float top = h_at(xz);
	if (COLOR.r > 0.5) {
		VERTEX.y = top;
		float e = 0.003;
		vec3 n = normalize(vec3(h_at(xz - vec2(e, 0.0)) - h_at(xz + vec2(e, 0.0)), 2.0 * e, h_at(xz - vec2(0.0, e)) - h_at(xz + vec2(0.0, e))));
		NORMAL = n;
		v_depth = 0.0;
	} else {
		// the skirt: its upper ring rides the surface's edge, its lower ring stays on the floor
		VERTEX.y = mix(floor_y, top, UV.y);
		v_depth = 1.0 - UV.y;
	}
	v_pos = VERTEX;
}

void fragment() {
	// Clear water (human: translucent, see into it, reflect the lights). It is drawn opaque (the glass shell
	// refracts it from the screen texture), so the see-through is shaded here: the ray refracts at the wavy
	// surface, travels down to the tank floor (lit by caustics: where the waves focus the light) and is
	// absorbed on the way (Beer-Lambert, tinted by the liquid colour). On top, the real lights and the room
	// reflect off a mirror-smooth surface with water's fresnel.
	vec3 c = liquid_color.rgb;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - face, 5.0);
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 col;
	if (v_depth < 0.01) {
		// the surface: refract the view ray down to the floor
		vec3 rd = refract(-VIEW, NORMAL, 0.75);
		float down = max(dot(-rd, up_v), 0.25);
		float depth = max(v_pos.y - floor_y, 0.0);
		float path = depth / down;
		// where it lands, in model xz (view-space ray projected on the model's horizontal: close enough)
		vec3 rd_w = (INV_VIEW_MATRIX * vec4(rd, 0.0)).xyz;
		vec3 rd_m = (inverse(mat3(MODEL_MATRIX)) * rd_w);
		vec2 hit = v_pos.xz + rd_m.xz / max(-rd_m.y, 0.25) * depth;
		vec2 uv = hit / (2.0 * radius) + 0.5;
		float e = 1.0 / 24.0;
		float lap = texture(height_tex, uv + vec2(e, 0)).r + texture(height_tex, uv - vec2(e, 0)).r
			+ texture(height_tex, uv + vec2(0, e)).r + texture(height_tex, uv - vec2(0, e)).r - 4.0 * texture(height_tex, uv).r;
		float ripple = sin(dot(hit, vec2(140.0, 47.0)) + TIME * 4.6) * sin(dot(hit, vec2(-55.0, 131.0)) - TIME * 5.3);
		float caustic = clamp(1.0 - lap * 900.0 + ripple * (0.08 + stir * 0.2), 0.6, 2.2);
		float rim = smoothstep(0.75, 1.0, length(hit) / radius);
		vec3 floor_col = mix(vec3(0.85, 0.88, 0.95), c, 0.35) * caustic * (1.0 - rim * 0.6);
		vec3 trans = exp(-path * 38.0 * (vec3(1.0) - c * 0.92));  // thin water: clear; deep: the liquid colour
		col = floor_col * trans + c * (1.0 - trans) * 0.35;
	} else {
		// the skirt (seen through the glass wall): a deeper column
		vec3 trans = exp(-0.15 * 38.0 * (vec3(1.0) - c * 0.92));
		col = mix(c * 0.8, c * c * 0.4, v_depth) * (0.6 + trans * 0.4);
	}
	ALBEDO = vec3(0.0);
	EMISSION = col * (1.0 - fres) * 0.9;
	ROUGHNESS = 0.02;
	METALLIC = 0.0;
	SPECULAR = 0.5;  // water ~ IOR 1.33: the engine adds the room's reflections (probe, SSR) with fresnel
}

void light() {
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	SPECULAR_LIGHT += pow(nh, 600.0) * 6.0 * ATTENUATION * LIGHT_COLOR;  // sharp sun glints on every wave
	// light from behind glows through the liquid
	float back = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += liquid_color.rgb * back * 0.2 * ATTENUATION * LIGHT_COLOR;
}
