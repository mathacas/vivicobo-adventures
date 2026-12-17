shader_type spatial;
// The robot's round top screen: a black low-res LED disc that lights an icon for what the robot is
// doing (1 water drop while mopping, 2 scan waves while scanning, 3 speed chevrons while running).
// Drawn in the cylinder's local space (local -Z = robot front = icon "up"). Robot drives `icon`,
// `lit` (0..1 fade) and `pop` (icon scale, overshoots when it turns on).

uniform int icon = 0;
uniform float lit = 0.0;
uniform float pop = 1.0;
uniform float spin = 0.0;             // mower blade angle (rad), icon 7
uniform float radius_m = 0.08;
uniform float cells = 15.0;           // LED cells across the diameter
uniform vec3 drop_color : source_color = vec3(0.3, 0.7, 1.0);
uniform vec3 scan_color : source_color = vec3(0.4, 1.0, 0.25);
uniform vec3 run_color : source_color = vec3(1.0, 0.75, 0.3);
uniform float emission = 2.4;

varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

bool drop(vec2 c) {
	if (length(c - vec2(0.0, -1.3)) < 3.6) return true;
	return c.y > -1.3 && c.y < 5.2 && abs(c.x) < (5.2 - c.y) * 0.55;
}

bool waves(vec2 c) {
	// a dot at the back, two arcs opening forward (like a radar cone)
	vec2 o = c - vec2(0.0, -4.0);
	float r = length(o);
	float ang = abs(atan(o.x, o.y));
	if (r < 1.3) return true;
	if (ang > 0.75) return false;
	return (r > 3.4 && r < 4.6) || (r > 6.4 && r < 7.6);
}

bool bubbles(vec2 c) {
	// detergent: three filled soap bubbles (human: filled, not rings)
	return length(c - vec2(-2.2, -1.6)) < 3.0 || length(c - vec2(3.0, 1.6)) < 2.1 || length(c - vec2(-0.4, 4.6)) < 1.4;
}

bool hollow_drop(vec2 c) {
	// thinner: a filled solvent can with a spout (human: a filled icon, not a drop outline)
	if (abs(c.x) < 4.0 && c.y > -5.5 && c.y < 2.6) return true;
	if (c.x > 0.6 && c.x < 3.4 && c.y >= 2.6 && c.y < 4.0) return true;   // neck
	return c.x > 1.4 && c.x < 2.6 && c.y >= 4.0 && c.y < 6.0;             // spout
}

bool sparkle(vec2 c) {
	// wax: a four-point shine star, plump in the middle with curved sides (human)
	vec2 a = abs(c) / 6.8;
	return pow(a.x, 0.62) + pow(a.y, 0.62) < 1.0;
}

bool blade(vec2 c) {
	// mower: a three-blade rotor around a hub, turned by `spin`; blades swept like a fan
	float s = sin(spin), k = cos(spin);
	vec2 q = vec2(k * c.x - s * c.y, s * c.x + k * c.y);
	float r = length(q);
	if (r < 1.6) return true;
	if (r > 7.0) return false;
	float a = atan(q.y, q.x) - r * 0.12;          // sweep: tips trail behind
	float m = mod(a, 2.0944) - 1.0472;            // distance to the nearest blade axis (rad)
	return abs(m) * r < mix(2.2, 1.1, r / 7.0);   // wide at the root, thinner at the tip
}

bool chevrons(vec2 c) {
	// two ^ pointing forward
	for (int i = 0; i < 2; i++) {
		float y0 = -3.0 + float(i) * 4.0;
		float d = c.y - (y0 + 2.5 - abs(c.x) * 0.9);
		if (abs(c.x) < 4.6 && d < 0.0 && d > -1.7) return true;
	}
	return false;
}

void fragment() {
	vec2 p = vec2(v_pos.x, -v_pos.z) / radius_m;  // -1..1, y = forward
	float cell = 2.0 / cells;
	vec2 id = floor(p / cell + 0.5);
	vec2 f = p / cell - id;
	vec2 c = id / max(pop, 0.2);
	bool on = false;
	vec3 col = drop_color;
	if (icon == 1) { on = drop(c); col = drop_color; }
	else if (icon == 2) { on = waves(c); col = scan_color; }
	else if (icon == 3) { on = chevrons(c); col = run_color; }
	else if (icon == 4) { on = bubbles(c); col = drop_color; }
	else if (icon == 5) { on = hollow_drop(c); col = drop_color; }
	else if (icon == 6) { on = sparkle(c); col = drop_color; }
	else if (icon == 7) { on = blade(c); col = drop_color; }
	float led = 1.0 - smoothstep(0.3, 0.45, max(abs(f.x), abs(f.y)));
	float e = (on ? 1.0 : 0.0) * lit * led;
	ALBEDO = vec3(0.015, 0.014, 0.02) + col * e * 0.3;
	EMISSION = col * e * emission;
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.05;
}
