shader_type spatial;
// "Raios": a plasma globe (human). A dark glass shell with an electrode glowing in the middle and a few
// lightning filaments crawling from it to the glass, where each touches down in a bright spot. The inside
// is traced: a short march along the eye ray (model space) through the shell's volume adds each filament's
// glow; the filaments are jagged curves in polar space whose angles wander with TIME. Body colour = the
// plasma (cores go white-hot). EMISSION over a black albedo.
render_mode cull_back, diffuse_lambert;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform float shell_r = 0.158;
uniform float core_y = 0.07;          // m, the electrode's height (model space)
uniform float floor_y = 0.05;
uniform float top_y = 0.116;
uniform float bolt_width = 0.0022;
uniform float glow = 8.5;
uniform float fresnel_power : hint_range(0.5, 8.0) = 2.5;
uniform float glint_strength : hint_range(0.0, 4.0) = 2.2;
uniform float glint_power : hint_range(4.0, 512.0) = 220.0;
uniform vec4 sky_color : source_color = vec4(0.62, 0.66, 1.0, 1.0);

const int BOLTS = 8;
const int STEPS = 14;

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

float hash11(float n) { return fract(sin(n * 127.1) * 43758.5453); }

// smooth 1D noise (value), for the wandering angles and the jags
float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), f) * 2.0 - 1.0;
}

// glow of all filaments at model-space point p
float bolts_at(vec3 p, out float tips) {
	float r = length(p.xz);
	float a = atan(p.z, p.x);
	float acc = 0.0;
	tips = 0.0;
	float rn = clamp(r / shell_r, 0.0, 1.0);
	for (int i = 0; i < BOLTS; i++) {
		float fi = float(i);
		// the filament's angle drifts slowly, its body jitters fast (lightning crawl), more at the far end
		float base = fi * 6.2831853 / float(BOLTS) + n1(TIME * 0.35 + fi * 7.3) * 1.3;
		float jag = (n1(rn * 9.0 + TIME * 6.0 + fi * 13.0) * 0.6 + n1(rn * 23.0 - TIME * 9.0 + fi * 5.0) * 0.3) * rn;
		float ang = base + jag * 0.35;
		float da = mod(a - ang + 3.14159265, 6.2831853) - 3.14159265;
		float dist_side = abs(da) * max(r, 0.004);
		// height: rises a little from the electrode, then sags toward the wall
		float yb = core_y + (0.012 * sin(rn * 3.1416) + n1(rn * 7.0 + TIME * 4.0 + fi * 3.0) * 0.006) * rn;
		float d2 = dist_side * dist_side + (p.y - yb) * (p.y - yb);
		float w = bolt_width * mix(1.6, 0.8, rn);
		float flick = 0.75 + 0.25 * n1(TIME * 18.0 + fi * 11.0);
		acc += exp(-d2 / (w * w)) * flick;
		// touch-down glow where it reaches the glass
		tips += exp(-(da * da) / 0.05) * exp(-pow((p.y - yb) / 0.016, 2.0)) * flick * 0.6;
	}
	return acc;
}

void fragment() {
	float face = f_facing(NORMAL, VIEW);
	float thick = 1.0 - face;
	float ao = texture(ao_map, UV).r;
	// the bolts carry the colour (human): the body colour pushed to full saturation; the globe stays neutral
	vec3 plasma = body_color.rgb / max(max(body_color.r, max(body_color.g, body_color.b)), 0.05);
	vec3 cam_obj = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 rd = normalize(v_obj - cam_obj);
	// march through the volume (cylinder floor_y..top_y, radius shell_r) from this pixel
	float span = 0.32;
	float dt = span / float(STEPS);
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 light_in = vec3(0.0);
	vec3 p = v_obj + rd * dt * jitter;
	for (int s = 0; s < STEPS; s++) {
		if (length(p.xz) > shell_r + 0.004 || p.y < floor_y || p.y > top_y + 0.004) {
			if (s > 1) break;
		}
		float tp;
		float b = bolts_at(p, tp);
		float core = exp(-dot(p - vec3(0.0, core_y, 0.0), p - vec3(0.0, core_y, 0.0)) / (0.012 * 0.012));
		light_in += (plasma * b + mix(plasma, vec3(1.0), 0.6) * core * 1.5) * dt * 40.0;
		p += rd * dt;
	}
	// filaments touching THIS spot of the glass
	float tip;
	float near = bolts_at(v_obj * vec3(1.0, 1.0, 1.0), tip);
	float wall = smoothstep(0.85, 1.0, length(v_obj.xz) / shell_r);
	vec3 col = vec3(0.03, 0.028, 0.036) * mix(0.6, 1.0, ao);         // dark smoky NEUTRAL glass
	col += light_in * glow;
	col += plasma * tip * wall * 0.7;  // touch-downs: soft coloured glows, no white blotches (human)
	col = col + max(col - 1.0, vec3(0.0)) * 0.0;
	// white-hot where it is brightest
	float lum = dot(col, vec3(0.333));
	col = mix(col, vec3(lum) * 1.1, smoothstep(2.5, 6.0, lum) * 0.35);  // only the hottest cores whiten
	float fres = pow(thick, fresnel_power);
	ALBEDO = vec3(0.0);
	EMISSION = col + sky_color.rgb * fres * 0.25 + plasma * pow(thick, 3.0) * 0.15;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = 0.05;
	SPECULAR = 0.5;
	AO = ao;
}

void light() {
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	SPECULAR_LIGHT += pow(nh, glint_power) * glint_strength * ATTENUATION * LIGHT_COLOR;
}
