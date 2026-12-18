// Rug top (scripts/floor/rug.gd). Mask: R dirt, G soap, B foam, A soak (rug-local, size_m metres).
// Fabric: a woven border band and a pattern (stripes on runners, rings on round rugs) with fibre grain.
// Wet (soap or water in it, human): darker, more saturated fibres like wet carpet, no gloss (fabric is
// matte); fades back as the Secador dries it. Soap = a few sitting soap bubbles (random sizes, each
// grows, wobbles and pops now and then). Foam = puffy cumulus suds (suds.gdshaderinc) that rise off the
// top (vertex displacement), shaded in the cracks, tinted by the dirt they carry. The sonar
// (Robot sonar globals) lights what is left to do on the rug. shine_t = CleanSparkles sweep when the rug is done.
shader_type spatial;
render_mode cull_back;

#include "res://assets/shaders/suds.gdshaderinc"

uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec2 size_m = vec2(1.4, 1.4);
uniform float round_rug = 0.0;
uniform float corner_r = 0.1;
uniform vec3 base_col : source_color = vec3(0.78, 0.42, 0.38);
uniform vec3 accent_col : source_color = vec3(0.96, 0.86, 0.7);
uniform vec3 border_col : source_color = vec3(0.42, 0.2, 0.24);
uniform vec3 accent2_col : source_color = vec3(0.25, 0.42, 0.55);
// Rug.shape / kind / pile: 0 rect, 1 round, 2 oval, 3 S, 4 cloud, 5 star (same outlines as Rug._edge_dist);
// pattern 0 = classic stripes / rings, 1 persa .. 8 kilim (Rug.PATTERN_ID); pile_k 0 fino .. 1 fofo.
uniform int shape_id = 0;
uniform int pattern = 0;
uniform float pile_k = 0.0;
// thinner bleach (Rug.ruin): permanent, R8 0..1
uniform sampler2D ruin_tex : hint_default_black, filter_linear, repeat_disable;
uniform float shine_t = -1.0;
uniform float foam_brown = 0.0;  // Rug._foam_tint (FOAM_TINT_BY_LEFT): 0 white, 1 light brown, 2 deep grimy brown
// Baked fabric (assets/textures/rugs/<name>/, Rug.fabric): neutral yarn albedo the pattern colour
// multiplies, normal, roughness, AO; tiled in rug space every fabric_tile metres (follows the rug's yaw).
uniform float fabric_on = 0.0;
uniform float fabric_tile = 0.32;
uniform sampler2D fab_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fab_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fab_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D fab_ao : hint_default_white, filter_linear_mipmap, repeat_enable;
#include "res://assets/shaders/sonar_front.gdshaderinc"
global uniform vec3 sonar_pos;   // same pulse as floor_clean.gdshader (Robot._try_sonar)
global uniform float sonar_age;
uniform float sonar_speed = 2.5;
uniform float sonar_range = 2.0;
uniform float sonar_hold = 4.0;

varying vec2 lp;
varying vec2 wxz;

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

// gradient (Perlin-style) noise, ~[0,1]: no cell creases, so a threshold gives organic outlines
vec2 grad2(vec2 i) {
	float a = hash(i) * 6.2831853;
	return vec2(cos(a), sin(a));
}

float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad2(i), f), b = dot(grad2(i + vec2(1, 0)), f - vec2(1, 0));
	float c = dot(grad2(i + vec2(0, 1)), f - vec2(0, 1)), d = dot(grad2(i + vec2(1, 1)), f - vec2(1, 1));
	return clamp(mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.95 + 0.5, 0.0, 1.0);
}

const mat2 ROT_A = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const mat2 ROT_B = mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28));

vec4 mask_at(vec2 p) {
	return textureLod(mask_tex, p / size_m + 0.5, 0.0);
}

float sd_star5(vec2 p, float r, float rf) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-0.809016994375, -0.587785252292);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

float edge_dist(vec2 p) {
	if (shape_id == 1 || (shape_id == 0 && round_rug > 0.5)) {
		return size_m.x * 0.5 - length(p);
	}
	if (shape_id == 2) {  // oval (Rug._oval_dist)
		vec2 h = size_m * 0.5;
		float k = length(p / h);
		float g = length(p / (h * h));
		return g < 1e-5 ? min(h.x, h.y) : (1.0 - k) * k / g;
	}
	if (shape_id == 3) {  // S band (Rug._build_s: S_SEG 32, S_HW 0.3)
		float hw = size_m.y * 0.3;
		float a = size_m.y * 0.5 - hw;
		float xe = size_m.x * 0.5 - hw;
		float best = 1e9;
		vec2 pa = vec2(-xe, a * sin(-PI));
		for (int i = 1; i <= 32; i++) {
			float t = -1.0 + 2.0 * float(i) / 32.0;
			vec2 pb = vec2(t * xe, a * sin(PI * t));
			vec2 ab = pb - pa;
			float h = clamp(dot(p - pa, ab) / dot(ab, ab), 0.0, 1.0);
			best = min(best, length(p - pa - ab * h));
			pa = pb;
		}
		return hw - best;
	}
	if (shape_id == 4) {  // cloud (Rug.CLOUD, smooth union)
		float s = min(size_m.x / 1.45, size_m.y);
		vec2 u = p / s;
		vec3 c[5] = vec3[5](vec3(-0.42, 0.12, 0.28), vec3(0.42, 0.12, 0.28), vec3(-0.15, -0.08, 0.36), vec3(0.2, -0.12, 0.32), vec3(0.0, 0.15, 0.33));
		float d = 1e9;
		for (int i = 0; i < 5; i++) {
			float di = length(u - c[i].xy) - c[i].z;
			float h = max(0.1 - abs(d - di), 0.0) / 0.1;
			d = min(d, di) - h * h * 0.1 * 0.25;
		}
		return -d * s;
	}
	if (shape_id == 5) {  // star (Rug._star_dist)
		float r = min(size_m.x, size_m.y) * 0.5;
		float rr = r * 0.12;
		return -(sd_star5(p, r - rr, 0.55) - rr);
	}
	// a rectangle with rounded corners (Rug.CORNER_R; same outline as Rug._edge_dist)
	float cr = min(corner_r, min(size_m.x, size_m.y) * 0.5);
	vec2 q = abs(p) - (size_m * 0.5 - vec2(cr));
	return cr - (length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0));
}


// Sitting soap bubbles: one jittered layer, n cells per metre, a few cells used (more with more soap).
// Each lives a random cycle: grows in (ease out), sits wobbling, then pops (a quick ring) and is gone a
// while. Returns (film 0..1, rim 0..1, highlight 0..1).
vec3 soap_bubble(vec2 p, float n, float seed, float soap, float rmin, float rmax) {
	vec2 g = p * n + seed;
	vec2 cell = floor(g);
	float h = hash(cell + seed);
	if (h > soap * 0.22) {  // sparse
		return vec3(0.0);
	}
	float h2 = hash(cell + 4.1 + seed);
	float h3 = hash(cell + 8.3 + seed);
	float period = 3.0 + 4.0 * h2;
	float t = fract(TIME / period + h3);
	float grow = 1.0 - pow(1.0 - clamp(t / 0.12, 0.0, 1.0), 3.0);
	float wob = 1.0 + 0.07 * sin(TIME * 11.0 + h2 * 40.0) * smoothstep(0.1, 0.3, t);
	float r = mix(rmin, rmax, h2 * h2) * grow * wob;  // a few big, many small
	vec2 f = fract(g) - 0.5 - (vec2(h3, hash(cell + 2.9)) - 0.5) * (1.0 - 2.0 * rmax);
	float d = length(f);
	if (t > 0.86) {
		// pop: a thin ring flies out and fades
		float pt = (t - 0.86) / 0.04;
		if (pt > 1.0) {
			return vec3(0.0);
		}
		float ring = (1.0 - smoothstep(0.0, 0.025, abs(d - r * (1.0 + pt * 0.8)))) * (1.0 - pt);
		return vec3(0.0, ring, 0.0);
	}
	float inside = 1.0 - smoothstep(r - 0.02, r, d);
	float rim = smoothstep(r * 0.7, r * 0.97, d) * inside;
	float hl = 1.0 - smoothstep(0.0, r * 0.25, length(f + vec2(r * 0.35, r * 0.35)));
	return vec3(inside, rim, hl * inside);
}

const float FOAM_TALL = 2.2;  // rug suds ~5.5 cm at their fullest (the floor suds stay low)

void vertex() {
	lp = VERTEX.xz;
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec4 m = mask_at(lp);
	VERTEX.y += suds(lp, m.b).x * FOAM_TALL * smoothstep(0.0, 0.03, edge_dist(lp));  // piles to ~half the robot (human)
}

// --- contract rug patterns (Rug.kind), all procedural. p = rug-local (m, x = the long side), ed = edge
// distance (m): the borders follow any outline. Palette: base, accent, border, accent2 (Rug.KIND_LOOK).
float band(float x, float a, float b) {  // 1 inside [a, b], soft 4 mm edges
	return smoothstep(a - 0.004, a, x) * (1.0 - smoothstep(b, b + 0.004, x));
}

vec3 kind_col(vec2 p, float ed) {
	vec3 col = base_col;
	float s = min(size_m.x, size_m.y) * 0.5;  // the short half: motifs scale with the rug
	if (pattern == 1) {  // persa: deep red field, a lobed central medallion, small motifs, layered borders
		vec2 q = p / s;
		float r = length(q);
		float a = atan(q.y, q.x);
		float lobe = 0.42 + 0.07 * cos(a * 8.0) + 0.03 * cos(a * 16.0);
		float med = 1.0 - smoothstep(lobe - 0.01, lobe + 0.01, r);
		col = mix(col, accent2_col, med);
		col = mix(col, accent_col, band(r, lobe - 0.07, lobe - 0.045) * med);
		float core = 1.0 - smoothstep(0.13, 0.15, r + 0.02 * cos(a * 6.0));
		col = mix(col, border_col, core);
		// field: little diamonds on a lattice
		vec2 g = fract(p * 7.0) - 0.5;
		float dmd = 1.0 - smoothstep(0.1, 0.13, abs(g.x) + abs(g.y));
		col = mix(col, accent_col, dmd * (1.0 - med) * 0.7);
		// borders: wide dark band with a flower chain, two thin light lines
		float bd = band(ed, 0.03, 0.13);
		float chain = 1.0 - smoothstep(0.02, 0.025, length(vec2(ed - 0.08, (fract((p.x + p.y) * 9.0) - 0.5) * 0.11)));
		col = mix(col, border_col, bd);
		col = mix(col, accent2_col, chain * bd);
		col = mix(col, accent_col, band(ed, 0.142, 0.152) + band(ed, 0.016, 0.024));
	} else if (pattern == 2) {  // indiano: a mandala of petal rings, dots, a saffron field
		vec2 q = p / s;
		float r = length(q);
		float a = atan(q.y, q.x);
		float pet = 0.5 + 0.5 * cos(a * 12.0);
		col = mix(col, accent_col, band(r, 0.55, 0.62 + 0.12 * pet) * step(r, 0.74));
		col = mix(col, accent2_col, band(r, 0.3, 0.36 + 0.1 * (0.5 + 0.5 * cos(a * 8.0))));
		float dots = 1.0 - smoothstep(0.018, 0.024, length(vec2(r - 0.82, (fract(a / 6.2832 * 32.0) - 0.5) * 0.16)));
		col = mix(col, border_col, dots);
		col = mix(col, border_col, 1.0 - smoothstep(0.12, 0.14, r));
		col = mix(col, accent_col, 1.0 - smoothstep(0.05, 0.065, r));
		col = mix(col, border_col, band(ed, 0.0, 0.07));
		col = mix(col, accent2_col, band(ed, 0.08, 0.095));
	} else if (pattern == 3) {  // ingles: tartan
		float sx = band(fract(p.x * 3.0), 0.1, 0.32) * 0.5 + band(fract(p.x * 3.0), 0.6, 0.66) * 0.35;
		float sy = band(fract(p.y * 3.0), 0.1, 0.32) * 0.5 + band(fract(p.y * 3.0), 0.6, 0.66) * 0.35;
		col = mix(col, accent_col, max(sx, sy));
		col = mix(col, border_col, sx * sy * 1.4);
		float thin = max(band(fract(p.x * 3.0), 0.46, 0.48), band(fract(p.y * 3.0), 0.46, 0.48));
		col = mix(col, accent2_col, thin * 0.9);
		col = mix(col, border_col, band(ed, 0.0, 0.05));
	} else if (pattern == 4) {  // patinho: rows of little yellow ducks on baby blue
		const float CELL = 0.3;
		vec2 g = p / CELL;
		float row = floor(g.y);
		g.x += mod(row, 2.0) * 0.5;
		vec2 c = (fract(g) - 0.5) * CELL;
		float body = length(c / vec2(0.075, 0.048) - vec2(0.0, 0.4)) - 1.0;
		float head = length(c - vec2(0.05, -0.035)) - 0.03;
		float beak = length((c - vec2(0.085, -0.03)) / vec2(0.02, 0.01)) - 1.0;
		float eye = length(c - vec2(0.055, -0.042)) - 0.006;
		col = mix(col, accent_col, 1.0 - smoothstep(-0.05, 0.05, min(body, head / 0.03)));
		col = mix(col, accent2_col, 1.0 - smoothstep(-0.1, 0.1, beak));
		col = mix(col, vec3(0.05), 1.0 - smoothstep(-0.001, 0.001, eye));
		col = mix(col, border_col, band(ed, 0.0, 0.05));
	} else if (pattern == 5) {  // banheiro: soft pastel with big bobble dots and a white wave
		vec2 g = fract(p * 4.0 + vec2(0.0, floor(p.x * 4.0) * 0.5)) - 0.5;
		col = mix(col, accent2_col, (1.0 - smoothstep(0.17, 0.2, length(g))) * 0.8);
		float wave = abs(p.y - 0.06 * sin(p.x * 9.0));
		col = mix(col, accent_col, 1.0 - smoothstep(0.03, 0.04, wave));
		col = mix(col, border_col, band(ed, 0.0, 0.06));
	} else if (pattern == 6) {  // felpudo: plain shag, a melange of two tones
		float mel = vnoise(p * 38.0) * 0.6 + vnoise(p * 90.0) * 0.4;
		col = mix(base_col, accent_col, smoothstep(0.35, 0.75, mel));
		col = mix(col, accent2_col, smoothstep(0.85, 0.95, vnoise(p * 55.0 + 3.0)) * 0.5);
	} else if (pattern == 7) {  // pano: rag stripes across the length, each strip a mixed scrap colour
		float u = p.x * 6.0 + (vnoise(vec2(p.y * 3.0, p.x * 6.0)) - 0.5) * 0.5;
		float id = floor(u);
		float h = hash(vec2(id, 3.7));
		vec3 c4 = h < 0.25 ? base_col : (h < 0.5 ? accent_col : (h < 0.75 ? border_col : accent2_col));
		float streak = vnoise(vec2(p.y * 70.0, p.x * 12.0 + id * 7.0));
		col = c4 * (0.8 + streak * 0.35);
		col = mix(col, vec3(0.95, 0.93, 0.88), smoothstep(0.93, 0.97, fract(u)) * 0.7);  // the warp thread
	} else if (pattern == 8) {  // kilim: stepped diamonds in bands, flat-woven
		vec2 q = vec2(p.x * 3.0, p.y * 3.0);
		vec2 f = abs(fract(q) - 0.5);
		float d = floor((f.x + f.y) * 9.0) / 9.0;  // stepped (woven) diamonds
		float k = mod(floor((f.x + f.y) * 9.0), 4.0);
		col = k < 1.0 ? base_col : (k < 2.0 ? accent_col : (k < 3.0 ? border_col : accent2_col));
		col = mix(col, base_col, step(0.8, d));
		col = mix(col, border_col, band(ed, 0.0, 0.06));
		col = mix(col, accent_col, band(ed, 0.07, 0.085));
	}
	return col;
}

void fragment() {
	float ed = edge_dist(lp);
	if (ed < 0.0) {
		discard;
	}
	vec4 m = mask_at(lp);
	float dirt = m.r;
	float soap = m.g;
	float foam = m.b;
	float soak = m.a;

	// --- fabric ---
	float fibre = vnoise(lp * vec2(260.0, 90.0)) * 0.6 + vnoise(lp * 520.0) * 0.4;
	vec3 col = base_col;
	float pat;
	if (pattern > 0) {
		col = kind_col(lp, ed);
	} else if (round_rug > 0.5) {
		float r = length(lp);
		pat = smoothstep(0.42, 0.5, abs(fract(r * 6.0) - 0.5) * 2.0);
	} else {
		float along = size_m.x > size_m.y ? lp.x : lp.y;
		float across = size_m.x > size_m.y ? lp.y : lp.x;
		// diamonds down the middle of a runner, stripes at the ends
		float dmd = abs(fract(along * 3.0) - 0.5) + abs(across) * 3.0;
		pat = smoothstep(0.42, 0.36, dmd) - smoothstep(0.3, 0.24, dmd);
	}
	if (pattern == 0) {
		col = mix(col, accent_col, clamp(pat, 0.0, 1.0) * 0.85);
		float border = smoothstep(0.075, 0.065, ed) - smoothstep(0.035, 0.025, ed) * 0.0;
		col = mix(col, border_col, border);
		float inner_line = smoothstep(0.012, 0.0, abs(ed - 0.095));
		col = mix(col, accent_col, inner_line * 0.8);
	}
	vec2 fuv = lp / (fabric_tile * (1.0 + pile_k * 0.4));  // a fluffier pile: bigger tufts
	bool fab = fabric_on > 0.5;
	if (fab) {
		// the fabric gives weave relief in brightness only: the rug keeps its own palette (white reads white)
		float fl = dot(texture(fab_albedo, fuv).rgb, vec3(0.333));
		col *= 0.86 + 0.3 * fl;
	} else {
		col *= 0.82 + fibre * 0.3;
	}

	// --- dirt (human: clearly grimy, a strong brown-grey dinge, plus earth/mud stain blotches) ---
	float blot = 0.75 + gnoise(ROT_A * lp * 14.0) * 0.5;
	float grime = clamp(dirt * 1.5 * blot, 0.0, 1.0);  // the remaining fraction: each wash pass visibly steps it down
	vec3 dinge = vec3(0.42, 0.37, 0.31) * (0.85 + fibre * 0.3);
	vec3 grime_col = mix(col * vec3(0.55, 0.5, 0.44), dinge, 0.55);  // brown-grey, the pattern still reads
	col = mix(col, grime_col, grime * 0.9);
	// very deep grime (a rug that needs several wash passes): so dark the pattern is hidden
	col = mix(col, vec3(0.1, 0.08, 0.06) * (0.8 + fibre * 0.4), smoothstep(0.72, 1.0, dirt) * 0.88);
	// mud blotches: organic, varied sizes, darker cores, soft edges (world space); they go with the dirt
	// gradient noise, each octave rotated: value noise thresholded here left straight grid-aligned cuts
	// (human: "straight lines, artifacts" on the rug dirt)
	vec2 mw = wxz + (vec2(gnoise(ROT_B * wxz * 5.0), gnoise(ROT_A * wxz * 5.0 + 7.3)) - 0.5) * 0.24;  // warped outlines
	float mb = gnoise(ROT_A * mw * 2.6) * 0.6 + gnoise(ROT_B * mw * 6.5 + 3.1) * 0.3 + gnoise(mw * 17.0) * 0.1;
	// mud blotches SHRINK as the grime goes (human): the noise cutoff rises with less dirt, so each
	// blotch contracts pass by pass (the small ones vanish first, the cores last) instead of only fading
	float mcut = mix(0.8, 0.5, smoothstep(0.02, 0.75, dirt));
	float stain = smoothstep(mcut, mcut + 0.1, mb) * smoothstep(0.0, 0.04, dirt);
	float core = smoothstep(mcut + 0.1, mcut + 0.22, mb) * stain;
	col = mix(col, vec3(0.3, 0.22, 0.14) * (0.85 + fibre * 0.3), stain * 0.85);
	col = mix(col, vec3(0.17, 0.12, 0.08), core * 0.6);
	// thinner bleach (Rug.ruin, permanent): the dye stripped to a pale, chalky, yellowed patch with a
	// ragged tide-mark rim; nothing washes it out
	float rn = texture(ruin_tex, lp / size_m + 0.5).r;
	rn = smoothstep(0.25, 0.55, rn + (gnoise(ROT_B * lp * 22.0) - 0.5) * 0.25);
	if (rn > 0.0) {
		float rl = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 bleached = mix(vec3(rl), col, 0.2) * 0.35 + vec3(0.56, 0.52, 0.42) * (0.9 + fibre * 0.15);
		col = mix(col, bleached, rn);
		col = mix(col, vec3(0.62, 0.52, 0.32), rn * (1.0 - rn) * 2.2);  // the tide mark
	}

	// --- wet: water or soap in the fibres (human): obvious on EVERY rug (any palette, any grime), with a
	// crisp wet/dry edge, and the grime still shows under it. Darker + more saturated fibres (multiplied:
	// the dirt and blotches keep their contrast), a glossy film, and tiny water glints on the fibre tips
	// (they read even on a near-black 3-pass rug, where darkening alone is invisible) ---
	// three clear tiers (human): dry = normal; wet with water = clearly, very dark (soaked; a sharp
	// wet/dry edge, readable even under the dryer's glow); soaped (on dry or on water-wet) = darker
	// still, with the soft pink of the soap (DirtKinds Sabão), so the soap edge reads on a wet rug too.
	float water = smoothstep(0.03, 0.08, soak);
	float soapy = max(smoothstep(0.015, 0.05, soap), smoothstep(0.02, 0.15, foam));
	float wet = max(water, soapy);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 rich = max(mix(vec3(lum), col, 1.45), vec3(0.0));  // saturated, same hue
	col = mix(col, rich * vec3(0.32, 0.35, 0.43), water);  // soaked: very dark, a cool water tone
	col = mix(col, rich * vec3(0.32, 0.13, 0.22), soapy);  // soaped: darker still, clearly pink
	// water beads on the fibre tips: sparse bright glints, twinkling a little
	float gl_h = hash(floor(lp * 180.0));
	float glint = smoothstep(0.93, 0.985, gl_h) * (0.6 + 0.4 * sin(TIME * 2.0 + gl_h * 40.0));
	col = mix(col, vec3(0.92, 0.95, 1.0), glint * wet * 0.45);
	float rough0 = fab ? texture(fab_rough, fuv).r : 0.95;
	float rough = mix(rough0, 0.45, wet);  // a wet sheen (not a mirror: the warm room in it read as dirt)
	float spec = mix(0.2, 0.42, wet);

	// --- sitting soap bubbles (soap in the rug; they go when it is rinsed) ---
	float sb_k = smoothstep(0.03, 0.3, soap) * (1.0 - smoothstep(0.2, 0.5, foam));
	if (sb_k > 0.0) {
		vec3 sb = soap_bubble(lp, 9.0, 1.3, sb_k, 0.07, 0.3);
		vec3 sb2 = soap_bubble(lp, 23.0, 7.7, sb_k, 0.12, 0.3);
		sb = max(sb, sb2);
		vec3 film = mix(vec3(0.85, 0.92, 1.0), vec3(1.0, 0.88, 0.96), vnoise(lp * 60.0 + TIME * 0.3));
		col = mix(col, col * 0.85 + film * 0.25, sb.x * 0.5);
		col = mix(col, film, sb.y * 0.75);
		col = mix(col, vec3(1.0), sb.z * 0.9);
		rough = mix(rough, 0.12, max(sb.y, sb.z));
		spec = mix(spec, 0.6, max(sb.y, sb.z));
	}

	// --- foam: puffy cumulus suds carrying the dirt ---
	vec4 sd = suds(lp, foam);
	// a white base layer under the puffs where it is well scrubbed (human: no rug showing through the foam)
	float base = smoothstep(0.3, 0.55, foam);
	float cover = max(smoothstep(0.0002, 0.0015, sd.x), base);
	float fine = hash(floor(lp * 140.0));  // tiny bubble grain on the puffs
	vec3 foam_col = mix(vec3(0.97, 0.98, 1.0), vec3(1.0), fine * 0.3);
	foam_col *= mix(vec3(1.0), vec3(0.9, 0.78, 0.9), sd.w);  // a faint pink (the soap) in the cracks between puffs
	// the foam carries the grime it lifts (human, wash passes): brown while a pass still has much to lift,
	// whiter as it goes; foam_brown = 1 on early passes, low on the last (Rug sets it)
	// (the grime under it is not lowered by scrubbing, only by the rinse: dirt is the start of this pass)
	// foam_brown (Rug.FOAM_TINT_BY_LEFT): 0 white, 1 light yellowish brown (2 passes left), 2 deep grimy brown
	float brown_k = min(foam_brown, 1.0) * (0.7 + 0.25 * smoothstep(0.03, 0.45, dirt));  // a bit by grime
	float deep = clamp(foam_brown - 1.0, 0.0, 1.0);  // 3 passes left: really grimy (human)
	vec3 mud = mix(vec3(0.42, 0.28, 0.15), vec3(0.2, 0.11, 0.05), deep) * (0.9 + fine * 0.2);  // the grime the foam carries
	brown_k = mix(brown_k, 1.0, deep * 0.8);
	foam_col = mix(foam_col, mud, brown_k);  // dirty suds: clearly brown and filthy (human), still fluffy
	// translucent by height (human): the foot of the foam stays fairly opaque, the higher it piles the more
	// the rug under it shows through (a see-through top). No alpha pass: the fabric colour is mixed in.
	float hn = clamp(sd.x * FOAM_TALL / 0.03, 0.0, 1.0);  // most puffs top out ~2-3 cm
	float see = smoothstep(0.1, 0.8, hn) * 0.8;
	// the tops only hint the rug colour (never darker than the body: human, "darker on top" read wrong)
	vec3 body = mix(foam_col, mix(foam_col * 0.78 + col * 0.3, mud * 0.9, brown_k), see * 0.6);
	col = mix(col, body, cover);
	rough = mix(rough, 0.45, cover);
	spec = mix(spec, 0.5, cover);
	vec3 n_foam = normalize(vec3(-sd.y * FOAM_TALL, 1.0, -sd.z * FOAM_TALL));
	vec3 n_fabric = normalize(vec3((fibre - 0.5) * 0.25, 1.0, (vnoise(lp * 300.0) - 0.5) * 0.25));
	float fab_occ = 1.0;
	if (fab) {
		vec2 t = texture(fab_normal, fuv).xy * 2.0 - 1.0;  // OpenGL tangent normal, z rebuilt (RGTC-safe)
		t *= 1.0 + pile_k * 0.8;  // a taller pile: deeper tufts
		n_fabric = normalize(vec3(t.x, sqrt(max(1.0 - dot(t, t), 0.0)), -t.y));
		fab_occ = mix(1.0, texture(fab_ao, fuv).r, 1.0 + pile_k * 0.5);
	}
	vec3 nl = normalize(mix(n_fabric, n_foam, cover));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nl, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = mix(fab_occ, mix(1.0, 0.8, sd.w), cover);  // light cracks: soft fluffy foam, never dark (human)
	// translucent (human: lighter, a bit see-through): strong backlight + a wrapped subsurface glow, a
	// white-to-light-blue fresnel rim on the bubbles, and tiny iridescent glints. Dirty foam keeps the same
	// light scheme, only tinted by the grime it carries.
	vec3 tint = mix(vec3(1.0), foam_col * 1.3, brown_k);
	BACKLIGHT = vec3(0.85, 0.9, 0.95) * tint * cover * (1.0 - see * 0.6);  // the see-through tops let the rug colour win
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.2);
	// the fresnel rim only TINTS, never lightens (human): the body is the base colour; toward the edges it
	// goes a touch light blue on clean foam, a deeper, more saturated reddish brown on dirty foam
	vec3 rim_tint = mix(vec3(0.86, 0.94, 1.0), vec3(0.78, 0.5, 0.34), brown_k);
	vec3 rim_mul = mix(vec3(1.0), rim_tint, smoothstep(0.05, 0.7, rim) * cover);
	ALBEDO *= rim_mul;
	vec3 sss = mix(vec3(1.0, 0.98, 0.95), vec3(0.78, 0.88, 1.0), sd.w);
	sss = mix(sss, mud * 1.5, brown_k);  // brown light through dirty bubbles
	EMISSION = (body * 0.1 + sss * 0.12 * tint * (1.0 - see * 0.5)) * rim_mul * cover;
	SSS_STRENGTH = 0.7 * cover;  // real subsurface scattering: light glows through the bubbles (human)
	vec2 gl_g = lp * 55.0;
	float gl_cell = hash(floor(gl_g));
	float gl_dot = 1.0 - smoothstep(0.05, 0.16, length(fract(gl_g) - 0.5));  // a tiny round glint, not a square
	if (gl_cell > 0.985 && sd.w < 0.3) {
		vec3 irid = 0.5 + 0.5 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + gl_cell * 40.0 + TIME * 0.25 + rim));
		float tw = 0.5 + 0.5 * sin(TIME * 3.0 + gl_cell * 90.0);
		EMISSION += irid * 0.5 * tw * gl_dot * cover;
	}
	// Sonar (same laser green as the floor): what is left to do on the rug glows where the ring has
	// passed - grime to scrub, soap and foam to rinse, wet fibres to dry. The ring and grid themselves
	// are SonarFx (drawn over the rug).
	if (sonar_age < sonar_hold + sonar_range / sonar_speed) {
		float dd = length(wxz - sonar_pos.xz);
		float since = sonar_age - sonar_arrive(dd, sonar_range);
		if (dd < sonar_range && since > 0.0) {
			float lit = (1.0 - smoothstep(sonar_hold * 0.6, sonar_hold, since)) * smoothstep(0.0, 0.08, since);
			lit *= 1.0 - smoothstep(sonar_range * 0.25, sonar_range, dd);
			float left = max(max(smoothstep(0.04, 0.25, dirt), smoothstep(0.05, 0.3, m.g)), max(smoothstep(0.05, 0.3, foam), smoothstep(0.08, 0.4, soak))) * lit;
			ALBEDO = mix(ALBEDO, vec3(0.45, 1.0, 0.2), left * 0.7);
			EMISSION += vec3(0.45, 1.0, 0.2) * left * 0.6;
		}
	}
	// done: a shine sweeps across
	if (shine_t >= 0.0) {
		float diag = (lp.x / size_m.x + lp.y / size_m.y) * 0.5 + 0.5;
		float band = smoothstep(0.12, 0.0, abs(diag - shine_t * 1.3 + 0.15));
		EMISSION += vec3(1.0, 0.95, 0.8) * band * 0.6;
	}
}
