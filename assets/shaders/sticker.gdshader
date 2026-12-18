shader_type spatial;
// A cute star sticker stuck on the floor (StuckSpot &"adesivo"): yellow star, thick white die-cut
// border, a soft gloss. Cut-out (alpha scissor), so it sorts and casts like an opaque decal.
render_mode cull_disabled;

uniform vec3 star_color : source_color = vec3(1.0, 0.82, 0.2);
uniform vec3 face_color : source_color = vec3(0.35, 0.22, 0.12);

float star(vec2 p, float r, float rf) {
	// 5-point star SDF (iq)
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-k1.x, k1.y);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	float d = star(p, 0.78, 0.5) - 0.08;  // rounded points
	float border = d - 0.13;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA = border < 0.0 ? 1.0 : 0.0;
	vec3 c = d < 0.0 ? star_color : vec3(0.97);
	// a tiny smiley: two eyes and a smile
	vec2 e = vec2(abs(p.x) - 0.14, p.y - 0.08);
	float eyes = length(e * vec2(1.0, 0.75)) - 0.045;
	float smile = abs(length(p - vec2(0.0, 0.02)) - 0.17) - 0.022;
	smile = max(smile, p.y + 0.02);
	if (d < 0.0 && min(eyes, smile) < 0.0) {
		c = face_color;
	}
	ALBEDO = c;
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
}
