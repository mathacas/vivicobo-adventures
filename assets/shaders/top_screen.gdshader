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

// Icon loops: same curves as scripts/ui/hud/icon_anim.gd (IconAnim), keep them in step.
float back_out(float x) {
	x = clamp(x, 0.0, 1.0) - 1.0;
	return 1.0 + 2.70158 * x * x * x + 1.70158 * x * x;
}

vec2 water_anim(float u) {  // x lift (fraction of icon height), y stretch
	if (u < 0.25) { float e = smoothstep(0.0, 1.0, u / 0.25); return vec2(0.06 * e, 0.1 * e); }
	if (u < 0.42) { float x = (u - 0.25) / 0.17; return vec2(mix(0.06, -0.05, x * x), 0.1); }
	float d = u - 0.42;
	return vec2(-0.05 * (1.0 - smoothstep(0.0, 1.0, min(d / 0.3, 1.0))), -0.22 * exp(-d * 12.0) * cos(d * 38.0));
}

float bubble_anim(float u) {
	if (u < 0.14) return back_out(u / 0.14);
	if (u < 0.7) return 1.0 + 0.05 * sin((u - 0.14) * 6.2832 * 2.0);
	if (u < 0.8) return 1.0 + 0.18 * smoothstep(0.0, 1.0, (u - 0.7) / 0.1);
	return 0.0;
}

float twinkle_anim(float u) {
	if (u < 0.25) return back_out(u / 0.25);
	if (u < 0.45) return 1.0;
	if (u < 0.6) return 1.0 - smoothstep(0.0, 1.0, (u - 0.45) / 0.15);
	return 0.0;
}

float squeeze_anim(float u) {  // thinner bottle width scale
	if (u < 0.15) return 1.0 + 0.05 * smoothstep(0.0, 1.0, u / 0.15);
	if (u < 0.25) { float x = (u - 0.15) / 0.1; return mix(1.05, 0.78, 1.0 - (1.0 - x) * (1.0 - x)); }
	if (u < 0.4) return 0.78;
	if (u < 0.7) return mix(0.78, 1.0, back_out((u - 0.4) / 0.3));
	return 1.0;
}

bool drop(vec2 c) {
	// the drop hops: rises and stretches, falls, squashes on landing, wobbles back (scaled about its bottom)
	vec2 w = water_anim(fract(TIME / 1.8));
	c.y -= w.x * 10.5;
	c = vec2(0.0, -4.9) + (c - vec2(0.0, -4.9)) / vec2(1.0 - w.y * 0.7, 1.0 + w.y);
	if (length(c - vec2(0.0, -1.3)) < 3.6) return true;
	return c.y > -1.3 && c.y < 5.2 && abs(c.x) < (5.2 - c.y) * 0.55;
}

bool led_bubble(vec2 c, vec2 o, float r, float ph) {
	float u = fract(TIME / 2.4 + ph);
	vec2 q = c - o - vec2(0.0, u * 0.6);
	if (length(q) < r * bubble_anim(u)) return true;
	if (u >= 0.8 && u < 0.92) {  // the burst: a thin ring opening out
		float k = (u - 0.8) / 0.12;
		return abs(length(q) - r * (1.0 + k * 0.6)) < 0.5 && k < 0.6;
	}
	return false;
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
	// each one pops in, wobbles, swells and pops (offset by a third of the loop)
	return led_bubble(c, vec2(-2.2, -1.6), 3.0, 0.0) || led_bubble(c, vec2(3.0, 1.6), 2.1, 0.37) || led_bubble(c, vec2(-0.4, 4.6), 1.4, 0.74);
}

bool hollow_drop(vec2 c) {
	// thinner: a filled squeeze bottle with a spout (human: a filled icon, not a drop outline); it is
	// squeezed in, a drop spurts out of the spout in an arc, it springs back
	float u = fract(TIME / 2.6);
	if (u >= 0.22 && u <= 0.6) {
		float x = (u - 0.22) / 0.38;
		float sz = smoothstep(0.0, 0.12, x) * (1.0 - smoothstep(0.75, 1.0, x));
		vec2 dp = vec2(2.5 + 3.5 * x, 6.8 + 1.0 * x - 5.8 * x * x);
		if (sz > 0.2 && length(c - dp) < 0.95 * sz) return true;
	}
	float sx = squeeze_anim(u);
	c = vec2(0.0, -5.5) + (c - vec2(0.0, -5.5)) / vec2(sx, 1.0 + (1.0 - sx) * 0.6);  // squashed about its bottom
	if (abs(c.x) < 4.0 && c.y > -5.5 && c.y < 2.6) return true;
	if (c.x > 0.6 && c.x < 3.4 && c.y >= 2.6 && c.y < 4.0) return true;   // neck
	return c.x > 1.4 && c.x < 2.6 && c.y >= 4.0 && c.y < 6.0;             // spout
}

bool sparkle(vec2 c) {
	// wax: a four-point shine star, plump in the middle with curved sides (human)
	// it breathes, and two little plus-stars twinkle by it (offset by half a loop)
	float u = fract(TIME / 2.0);
	vec2 a = abs(c) / (6.8 * (1.0 - 0.12 * (0.5 - 0.5 * cos(u * 6.2832))));
	if (pow(a.x, 0.62) + pow(a.y, 0.62) < 1.0) return true;
	for (int i = 0; i < 2; i++) {
		float tw = twinkle_anim(fract(TIME / 2.0 + 0.15 + float(i) * 0.5));
		if (tw < 0.2) continue;
		vec2 d = abs(c - (i == 0 ? vec2(4.0, 4.0) : vec2(-4.0, -4.0)));
		float arm = floor(tw * 1.3 + 0.2);
		if ((d.x < 0.5 && d.y <= arm) || (d.y < 0.5 && d.x <= arm)) return true;
	}
	return false;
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

bool hair_dryer(vec2 c) {
	// dryer: a hair dryer seen from the side, nozzle forward (+y), handle down-left, and two wavy
	// air lines whose wave flows out along them (a travelling sine; the lines stay put: human)
	vec2 q = vec2(c.y, -c.x);                    // drawn with x = forward
	if (length(q - vec2(-3.0, 1.2)) < 2.9) return true;                     // round back
	if (q.x > -3.0 && q.x < 1.6 && q.y > -0.6 && q.y < 3.6) return true;     // barrel
	if (q.x > -4.2 && q.x < -1.8 && q.y < -0.4 && q.y > -5.6 + (q.x + 4.2) * 0.4) return true; // handle
	if (q.x > 2.6 && q.x < 7.0) {
		float w1 = 2.6 + sin(q.x * 1.3 - TIME * 7.0) * 0.8;
		float w2 = 0.0 + sin(q.x * 1.3 - TIME * 7.0 + 1.7) * 0.8;
		return abs(q.y - w1) < 0.55 || abs(q.y - w2) < 0.55;
	}
	return false;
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
	else if (icon == 8) { on = hair_dryer(c); col = drop_color; }
	float led = 1.0 - smoothstep(0.3, 0.45, max(abs(f.x), abs(f.y)));
	float e = (on ? 1.0 : 0.0) * lit * led;
	ALBEDO = vec3(0.015, 0.014, 0.02) + col * e * 0.3;
	EMISSION = col * e * emission;
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.05;
}
