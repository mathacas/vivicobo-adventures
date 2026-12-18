shader_type spatial;
// "Espelhinhos": a disco ball (human). The body is tiled with small square mirrors laid on the flat UV2
// (the shell unrolled, metres, continuous over lid and walls like the patterns). Each tile is a tiny flat
// mirror: its own slightly tilted normal (random per tile), a thin dark grout between tiles, a body-colour
// tint, and a sparkle that flares when a tile catches the light. Real reflections (SSR + probe) through
// metallic + low roughness; the tilt makes neighbouring tiles catch different things.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform float tile = 0.011;                 // m, mirror tile size
uniform float grout = 0.08;                 // grout width, fraction of a tile
uniform float tilt : hint_range(0.0, 0.6) = 0.22;  // how much each tile's normal is turned
uniform float tint : hint_range(0.0, 1.0) = 0.5;
uniform float sparkle = 6.0;


void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void fragment() {
	vec2 q = v_flat / tile;
	vec2 cell = floor(q);
	vec2 f = fract(q);
	vec2 h = hash22(cell);
	// grout: thin dark lines, anti-aliased
	vec2 aa = fwidth(q) * 1.2;
	vec2 g = smoothstep(vec2(grout * 0.5) - aa, vec2(grout * 0.5) + aa, f) * smoothstep(vec2(grout * 0.5) - aa, vec2(grout * 0.5) + aa, 1.0 - f);
	float in_tile = g.x * g.y;
	// each tile's own tilted normal (view space): turn the surface normal by a small random offset
	vec3 t1 = normalize(cross(NORMAL, vec3(0.0, 1.0, 0.0)) + vec3(1e-4));
	vec3 t2 = normalize(cross(NORMAL, t1));
	vec3 n_tile = normalize(NORMAL + (t1 * (h.x - 0.5) + t2 * (h.y - 0.5)) * tilt * 2.0);
	NORMAL = normalize(mix(NORMAL, n_tile, in_tile));
	float ao = texture(ao_map, UV).r;
	vec3 mirror = mix(vec3(0.92), body_color.rgb, tint);
	ALBEDO = mix(body_color.rgb * 0.08, mirror, in_tile) * mix(0.7, 1.0, ao);
	METALLIC = in_tile;
	ROUGHNESS = mix(0.7, 0.04, in_tile);
	SPECULAR = 0.5;
	// static (human): the ball just reflects the room. The STAMP picks which tiles glow: Lisa none, dots
	// random tiles, stripes in bands, checker in a checker (f_pattern over the tile centres, so whole tiles)
	vec2 centre = (cell + 0.5) * tile;
	float lit = pattern == 1 ? step(0.72, h.x) : f_pattern(centre);
	float tw = lit * (0.55 + 0.45 * h.y);
	EMISSION = mix(vec3(1.0), body_color.rgb, 0.45) * tw * in_tile * 0.9;
	AO = ao;
}

void light() {
	// mirror tiles: a sharp highlight per tile (each tile's normal points its own way)
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ALBEDO * nl * ATTENUATION * LIGHT_COLOR * 0.15;
	SPECULAR_LIGHT += pow(nh, 400.0) * sparkle * ATTENUATION * LIGHT_COLOR;
}
