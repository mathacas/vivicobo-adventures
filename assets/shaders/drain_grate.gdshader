shader_type spatial;
// Garden drain grate (GardenLeaves): a round metal grate seen from above. Brushed rim, radial slots
// over a dark hole, a small hub in the middle. Drawn on the top of a flat cylinder (local xz).
uniform float radius_m = 0.1;
uniform vec3 metal : source_color = vec3(0.42, 0.44, 0.47);
uniform vec3 hole : source_color = vec3(0.025, 0.03, 0.03);

varying vec3 v_pos;
varying vec3 v_nrm;

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
}

void fragment() {
	vec2 p = v_pos.xz / radius_m;  // -1..1
	float r = length(p);
	float a = atan(p.y, p.x);
	float aa = max(fwidth(r), 0.01);
	float rim = smoothstep(0.8 - aa, 0.8 + aa, r);
	float hub = 1.0 - smoothstep(0.22 - aa, 0.22 + aa, r);
	// 12 radial bars between hub and rim, plus one ring
	float d_bar = abs(fract(a / 6.2831853 * 12.0) - 0.5) * (6.2831853 / 12.0) * r;
	float bars = 1.0 - smoothstep(0.035, 0.06, d_bar);
	float ring = 1.0 - smoothstep(0.035, 0.06, abs(r - 0.52));
	float m = max(max(rim, hub), max(bars, ring));
	if (v_nrm.y < 0.5) m = 1.0;  // the side of the disc is metal
	vec3 c = mix(hole, metal * (0.85 + 0.15 * sin(a * 3.0 + r * 9.0)), m);
	ALBEDO = c;
	METALLIC = m * 0.7;
	ROUGHNESS = mix(0.9, 0.38, m);
}
