shader_type spatial;
// "Holo prisma": a prismatic holographic foil (human: "holográfico 2, mais prismático"). Instead of Holo's soft
// oil-slick film, the light splits into crisp rainbow bands that sweep across faceted micro-panels: the body
// is cut into small diamond facets (flat UV2), each with its own tilt, and the spectrum is read from the
// facet's angle to the view and the light, so turning the robot makes the colours flip facet by facet, like a
// laser-sticker. Saturated, bright; the pattern (stamp) rotates the facets' grating.
render_mode cull_back;
#include "res://assets/shaders/robot_finishes/finish_common.gdshaderinc"

uniform float facet = 0.008;                       // m, facet size
uniform float spread = 1.5;                        // how many rainbows across a turn
uniform float glow = 0.35;

void vertex() {
	v_obj = VERTEX;
	v_onrm = NORMAL;
	v_flat = vec2(UV2.x, 1.0 - UV2.y);  // pattern space (finish_common)
}

vec3 prism(float t) {
	// a saturated spectrum with sharp-ish steps between hues (prismatic, not pastel)
	vec3 c = clamp(abs(fract(t + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return c * c * (3.0 - 2.0 * c);
}

void fragment() {
	float pm = f_pattern(v_flat);
	// diamond facets: rotate the flat UV 45 degrees, cell it
	vec2 r = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * v_flat / facet;
	vec2 cell = floor(r);
	float h = f_hash12(cell + pm * 31.0);
	float face = f_facing(NORMAL, VIEW);
	vec3 n_w = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// the grating direction per facet (and turned on the stamp)
	float ang = 0.6 + (h - 0.5) * 0.22 + pm * 1.5708;  // mostly one grating: coherent rainbow bands, facets sparkle a little off
	vec3 g_dir = normalize(vec3(cos(ang), 0.35, sin(ang)));
	float t = dot(v_w, g_dir) * spread + dot(n_w, g_dir) * 1.4 + (h - 0.5) * 0.05 + TIME * 0.02;
	vec3 rainbow = prism(t);
	float ao = texture(ao_map, UV).r;
	// facet edges: thin bright seams
	vec2 fe = abs(fract(r) - 0.5);
	float edge = smoothstep(0.47, 0.5, max(fe.x, fe.y));
	vec3 base = mix(rainbow, mix(body_color.rgb, rainbow, 0.5), 0.25 * face);
	ALBEDO = base * mix(0.6, 1.0, ao);
	EMISSION = (rainbow * glow * (0.5 + 0.5 * pow(1.0 - face, 1.2)) + vec3(edge) * 0.15) * ao;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = 0.08;
	METALLIC = 0.85;
	SPECULAR = 0.8;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	AO = ao;
}
