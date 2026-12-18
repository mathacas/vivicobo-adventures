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
uniform vec3 accent3_col : source_color = vec3(0.12, 0.11, 0.1);  // the dark role (contract rugs)
// Rug.shape / kind / pile: 0 rect, 1 round, 2 oval, 3 band (s, serpentina, zigzag: a centerline in
// band_pts), 4 cloud, 5 star, 6 heart, 7 blob, 8 puzzle (same outlines as Rug._edge_dist);
// pattern 0 = classic stripes / rings, 1 persa .. 8 kilim (Rug.PATTERN_ID); pile_k 0 fino .. 1 fofo.
uniform int shape_id = 0;
uniform vec2 band_pts[128];
uniform int band_n = 0;
uniform float band_s[128];  // arc length at each centerline point (Rug)
uniform float rug_seed = 0.0;  // per rug (Rug.dirt_seed): seeded layouts (memphis, organico)
uniform float band_hw = 0.1;
uniform int band_sq = 1;  // band rugs: 1 square ends, 0 round caps (Rug.square_ends)
uniform vec2 blob_ph = vec2(0.0);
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
// --- rug composer (Rug.compose): tileable materials recoloured by luminance, frame, pin-lines, corners ---
uniform bool compose_on = false;
uniform sampler2D f_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D f_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D f_rgh : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 f_lum = vec2(0.0, 1.0);
uniform float f_tile = 0.5;
uniform float f_rot = 0.0;
uniform bool f_raw = false;
uniform vec3 f_a : source_color = vec3(0.5);
uniform vec3 f_b : source_color = vec3(0.9);
uniform sampler2D b_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D b_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D b_rgh : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 b_lum = vec2(0.0, 1.0);
uniform float b_tile = 0.5;
uniform vec3 b_col : source_color = vec3(0.6, 0.2, 0.2);
uniform float frame_w = 0.0;
uniform vec3 fil0_col : source_color = vec3(1.0);
uniform float fil0_w = 0.0;  // half width
uniform float fil0_in = 0.03;
uniform vec3 fil1_col : source_color = vec3(1.0);
uniform float fil1_w = 0.0;
uniform float fil1_in = 0.06;
uniform float corner_s = 0.0;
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
	if (shape_id == 3) {  // band around a centerline (Rug._build_band, Rug._band_dist)
		float reach = band_hw + 0.1;
		float best = reach + 0.01;
		for (int i = 0; i < band_n - 1; i++) {
			vec2 pa = band_pts[i];
			vec2 pb = band_pts[i + 1];
			if (min(pa.x, pb.x) > p.x + reach || max(pa.x, pb.x) < p.x - reach || min(pa.y, pb.y) > p.y + reach || max(pa.y, pb.y) < p.y - reach) {
				continue;
			}
			vec2 ab = pb - pa;
			float h = clamp(dot(p - pa, ab) / dot(ab, ab), 0.0, 1.0);
			best = min(best, length(p - pa - ab * h));
		}
		float e = band_hw - best;
		if (band_sq == 1 && band_n > 1) {  // square ends, cut across the centreline (Rug._end_cut)
			vec2 p0 = band_pts[0];
			vec2 p1 = band_pts[band_n - 1];
			if (length(p - p0) < band_hw * 1.5) {
				e = min(e, dot(p - p0, normalize(band_pts[1] - p0)));
			}
			if (length(p - p1) < band_hw * 1.5) {
				e = min(e, dot(p1 - p, normalize(p1 - band_pts[band_n - 2])));
			}
		}
		return e;
	}
	if (shape_id == 6) {  // heart (Rug._heart_dist)
		float s = min(size_m.x / 1.21, size_m.y / 1.1);
		vec2 u = vec2(abs(p.x) / s, 0.552 - p.y / s);
		float d;
		if (u.y + u.x > 1.0) {
			d = length(u - vec2(0.25, 0.75)) - sqrt(2.0) / 4.0;
		} else {
			vec2 e1 = u - vec2(0.0, 1.0);
			vec2 e2 = u - vec2(0.5) * max(u.x + u.y, 0.0);
			d = sqrt(min(dot(e1, e1), dot(e2, e2))) * sign(u.x - u.y);
		}
		return -d * s;
	}
	if (shape_id == 7) {  // blob (Rug._blob_dist)
		vec2 h = size_m * 0.5;
		float m = min(h.x, h.y);
		vec2 q = p / h * m;
		float ang = atan(q.y, q.x);
		float rr = m * (0.86 + 0.09 * sin(3.0 * ang + blob_ph.x) + 0.05 * sin(5.0 * ang + blob_ph.y));
		return (rr - length(q)) * 0.85;
	}
	if (shape_id == 8) {  // puzzle piece (Rug._puzzle_dist)
		float s = min(size_m.x, size_m.y) * 0.5 / 0.92;
		p += vec2(0.2, -0.2) * s;
		float cr = 0.14 * s;
		vec2 q = abs(p) - vec2(0.72 * s - cr);
		float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - cr;
		vec2 knobs[2] = vec2[2](vec2(0.9, 0.0), vec2(0.0, -0.9));
		for (int i = 0; i < 2; i++) {
			float dk = length(p - knobs[i] * s) - 0.22 * s;
			float hh = max(0.08 * s - abs(d - dk), 0.0) / (0.08 * s);
			d = min(d, dk) - hh * hh * 0.08 * s * 0.25;
		}
		vec2 socks[2] = vec2[2](vec2(-0.6, 0.0), vec2(0.0, 0.6));
		for (int i = 0; i < 2; i++) {
			float dk = -(length(p - socks[i] * s) - 0.2 * s);
			float hh = max(0.06 * s - abs(d - dk), 0.0) / (0.06 * s);
			d = max(d, dk) + hh * hh * 0.06 * s * 0.25;
		}
		return -d;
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

// --- contract rug designs (Rug.kind), all procedural, after planos/pesquisa_estampas_tapetes.md
// ("inspired by" the traditions; no prayer niches, calligraphy or sacred figures). p = rug-local (m,
// x = the long side; on band rugs (along, across) the centerline), ed = edge distance (m): borders follow
// any outline. pw = metres per pixel: every edge is anti-aliased to the pixel footprint.
// Palette roles (Rug.KIND_LOOK, 5 per colourway): P0 field / ground (mid-light, dirt must read on it),
// P1 main motif, P2 light lines, P3 accent, P4 dark (outlines, small details).
#define P0 base_col
#define P1 accent_col
#define P2 border_col
#define P3 accent2_col
#define P4 accent3_col

float band(float x, float a, float b) {  // legacy soft band (pattern 0 runners)
	return smoothstep(a - 0.004, a, x) * (1.0 - smoothstep(b, b + 0.004, x));
}
float fill(float d, float pw) {  // coverage of a filled SDF (d < 0 inside, metres)
	return clamp(0.5 - d / pw, 0.0, 1.0);
}
float stroke(float d, float w, float pw) {  // a line of half width w on the zero set
	return fill(abs(d) - w, pw);
}
float ring(float ed, float a, float b, float pw) {  // border band a..b in from the outline
	return fill(max(a - ed, ed - b), pw);
}
float detail(float period, float pw) {  // fade detail finer than ~3 px to its average
	return smoothstep(0.33, 0.15, pw / period);
}
float sd_box(vec2 q, vec2 b) {
	vec2 d = abs(q) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}
float sd_ell(vec2 q, vec2 r) {  // ellipse, approximate distance
	float k0 = length(q / r);
	float k1 = length(q / (r * r));
	return k0 * (k0 - 1.0) / max(k1, 1e-6);
}
float sd_tri(vec2 p, vec2 p0, vec2 p1, vec2 p2) {  // a triangle (Inigo Quilez)
	vec2 e0 = p1 - p0, e1 = p2 - p1, e2 = p0 - p2;
	vec2 v0 = p - p0, v1 = p - p1, v2 = p - p2;
	vec2 pq0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
	vec2 pq1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
	vec2 pq2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
	float sg = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 d = min(min(vec2(dot(pq0, pq0), sg * (v0.x * e0.y - v0.y * e0.x)), vec2(dot(pq1, pq1), sg * (v1.x * e1.y - v1.y * e1.x))), vec2(dot(pq2, pq2), sg * (v2.x * e2.y - v2.y * e2.x)));
	return -sqrt(d.x) * sign(d.y);
}
float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}
mat2 rot(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}
vec2 polar_fold(vec2 q, float n) {  // n-fold mirror rosette: fold into one half sector
	float sec = 6.2831853 / n;
	float a = mod(atan(q.y, q.x) + 0.5 * sec, sec) - 0.5 * sec;
	return length(q) * vec2(cos(a), sin(abs(a)));
}
float sq_wave(float x, float w) {  // box-filtered square wave (1 on [0, .5) of each period), x and w in periods
	w = max(w, 1e-4);
	float a = x - 0.5 * w;
	float b = x + 0.5 * w;
	return ((floor(b) * 0.5 + min(fract(b), 0.5)) - (floor(a) * 0.5 + min(fract(a), 0.5))) / w;
}
// along-coordinate of a border on a rect (mitred corners) or round rug; false on other outlines
bool border_u(vec2 p, vec2 ext, out float u) {
	vec2 h = ext * 0.5;
	if (shape_id == 1 || (shape_id == 0 && round_rug > 0.5)) {
		u = atan(p.y, p.x) * h.x;
		return true;
	}
	if (shape_id == 0) {
		u = (h.x - abs(p.x)) < (h.y - abs(p.y)) ? p.y : p.x;
		return true;
	}
	u = 0.0;
	return false;
}

// Band rugs (s, serpentina, zigzag, serpente): (along the centerline, signed across it, total length),
// band_s = arc length at each centerline point (Rug), so stripes and motifs follow the curve.
vec3 band_uv(vec2 p) {
	float best = 1e9;
	float along = 0.0;
	float across = 0.0;
	for (int i = 0; i < band_n - 1; i++) {
		vec2 pa = band_pts[i];
		vec2 ab = band_pts[i + 1] - pa;
		float l = length(ab);
		float h0 = dot(p - pa, ab) / max(l * l, 1e-9);
		float h = clamp(h0, 0.0, 1.0);
		float dl = length(p - pa - ab * h);
		if (dl < best) {
			best = dl;
			// on the round end caps keep going straight (the design runs on past the ends)
			float hu = clamp(h0, i == 0 ? -10.0 : 0.0, i == band_n - 2 ? 10.0 : 1.0);
			vec2 d = p - pa - ab * hu;
			along = band_s[i] + hu * l;
			across = (ab.x * d.y - ab.y * d.x) / max(l, 1e-6);
		}
	}
	return vec3(along, across, band_s[max(band_n - 1, 0)]);
}

// --- the designs, one function each ---

// 1 Persa Medalhão (Persian city rugs): field with a tone-on-tone lattice and rosettes, a lobed
// medallion with pendants, corner quarter-medallions, a main border with a vine and rosettes, guards.
vec3 d_persa(vec2 p, float ed, vec2 ext, float pw) {
	float s = min(ext.x, ext.y) * 0.5;
	vec2 hx = ext * 0.5;
	float bw = 0.2 * s;
	float g0 = 0.035;
	float fe = g0 + bw + 0.03;  // the field starts here
	// field lattice (cmm, herati-like), tone on tone
	float F = 0.15;
	vec2 w = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p / F;
	vec2 fq = fract(w) - 0.5;
	vec2 cq = abs(fq);
	float k = detail(F * 0.5, pw);
	vec3 col = P0;
	col = mix(col, mix(P0, P2, 0.18), stroke((0.5 - max(cq.x, cq.y)) * F, 0.0035, pw) * k);
	vec2 rq = polar_fold(fq * F, 6.0);
	col = mix(col, P3, fill(sd_ell(rq - vec2(0.02, 0.0), vec2(0.016, 0.008)), pw) * k);
	col = mix(col, P4, fill(length(fq * F) - 0.0065, pw) * k);
	vec2 lf = rot(0.785) * ((cq - vec2(0.25)) * F);
	col = mix(col, mix(P0, P1, 0.45), fill(sd_ell(lf, vec2(0.026, 0.009)), pw) * k);
	// medallion: lobed, elongated on long rugs, double light outline, an 8-point star, a rosette
	vec2 mq = p * vec2(mix(1.0, 0.62, clamp(ext.x / ext.y - 1.0, 0.0, 1.0)), 1.0);
	float R = 0.62 * (hx.y - fe);
	float a = atan(mq.y, mq.x);
	float r = length(mq);
	float re = R * (1.0 + 0.1 * cos(8.0 * a) + 0.03 * cos(16.0 * a));
	float dre = R * (0.8 * sin(8.0 * a) + 0.48 * sin(16.0 * a));
	float md = (r - re) / sqrt(1.0 + pow(dre / max(r, 1e-3), 2.0));
	// pendants on the long axis
	vec2 pq = vec2(abs(mq.x) - R * 1.32, mq.y);
	float pend = (abs(pq.x) * 0.8 + abs(pq.y) * 1.25) - R * 0.2;
	float stem = sd_box(vec2(abs(mq.x) - R * 1.08, mq.y), vec2(R * 0.14, R * 0.035));
	float med = min(md, min(pend, stem));
	col = mix(col, P1, fill(med, pw));
	col = mix(col, P2, stroke(med, 0.0045, pw));
	col = mix(col, P2, stroke(md + 0.022, 0.003, pw) * step(md, 0.0));
	float b = 0.4 * R;
	float star = min(sd_box(mq, vec2(b)), sd_box(rot(0.785) * mq, vec2(b)));
	col = mix(col, P0, fill(star, pw));
	col = mix(col, P2, stroke(star, 0.003, pw));
	vec2 sq = polar_fold(mq, 8.0);
	col = mix(col, P3, fill(sd_ell(sq - vec2(0.17 * R, 0.0), vec2(0.13 * R, 0.05 * R)), pw));
	col = mix(col, P4, fill(length(mq) - 0.07 * R, pw));
	// corner quarter-medallions (rect rugs only)
	if (shape_id == 0 && round_rug < 0.5) {
		vec2 qc = abs(p) - (hx - vec2(fe));
		float rc = length(qc);
		float ac = atan(qc.y, qc.x);
		float dc = rc - R * 0.62 * (1.0 + 0.1 * cos(8.0 * ac));
		col = mix(col, P1, fill(dc, pw));
		col = mix(col, P2, stroke(dc, 0.004, pw));
		col = mix(col, P3, fill(rc - R * 0.18, pw));
	}
	// borders, outside in: dark binding, light and accent guards, main border with vine, inner guards
	vec3 bc = P1;
	float u;
	if (border_u(p, ext, u)) {
		float L = 2.2 * bw;
		float t = (ed - (g0 + bw * 0.5)) / (bw * 0.5);
		float vine = (t - 0.45 * sin(6.2831853 * u / L)) * bw * 0.5 / sqrt(1.0 + pow(0.45 * 3.1416 * bw / L * cos(6.2831853 * u / L), 2.0));
		bc = mix(bc, P2, stroke(vine, 0.0035, pw));
		float uc = (floor(u / (L * 0.5)) + 0.5) * L * 0.5;
		vec2 dq = vec2(u - uc, (t - 0.45 * sin(6.2831853 * uc / L)) * bw * 0.5);
		vec2 pf = polar_fold(dq, 6.0);
		bc = mix(bc, P3, fill(sd_ell(pf - vec2(0.13 * bw, 0.0), vec2(0.11 * bw, 0.045 * bw)), pw));
		bc = mix(bc, P4, fill(length(dq) - 0.06 * bw, pw));
	} else {
		bc = mix(bc, P3, ring(ed, g0 + bw * 0.42, g0 + bw * 0.58, pw));
	}
	col = mix(col, bc, ring(ed, g0, g0 + bw, pw));
	col = mix(col, P4, ring(ed, -1.0, 0.012, pw));
	col = mix(col, P2, ring(ed, 0.012, 0.022, pw));
	col = mix(col, P3, ring(ed, 0.025, g0, pw));
	col = mix(col, P2, ring(ed, g0 + bw + 0.006, g0 + bw + 0.014, pw));
	col = mix(col, P3, ring(ed, g0 + bw + 0.018, g0 + bw + 0.024, pw));
	return col;
}

// 2 Dhurrie (Indian cotton flatweave): a mirrored stripe sett across the length with a chevron band
vec3 d_dhurrie(vec2 p, float ed, vec2 ext, float pw) {
	float x = mod(abs(p.x) + 0.11, 0.6);
	vec3 col = P0;
	col = mix(col, P4, fill(max(0.22 - x, x - 0.245), pw));
	col = mix(col, P1, fill(max(0.255 - x, x - 0.375), pw));
	float zig = abs(fract(p.y / 0.1) - 0.5) * 0.1;
	float chev = (x - 0.288) - zig * 0.9;
	col = mix(col, P2, stroke(chev, 0.006, pw) * fill(max(0.258 - x, x - 0.372), pw));
	col = mix(col, P4, fill(max(0.385 - x, x - 0.41), pw));
	col = mix(col, P3, fill(max(0.47 - x, x - 0.53), pw));
	col = mix(col, P2, stroke(x - 0.5, 0.004, pw));
	col = mix(col, P4, ring(ed, -1.0, 0.03, pw));
	col = mix(col, P3, ring(ed, 0.038, 0.046, pw));
	return col;
}

// 3 Tartan (Scottish): a real sett K/4 R28 K6 G20 K6 Y/4 mirrored, 2/2 twill seen as the warp/weft
// average plus a faint diagonal ripple. P0 = R (the ground), P1 = G, P3 = Y, P4 = K.
vec3 sett_col(float x) {
	float T = 68.0;
	float t = mod(x, 2.0 * T);
	if (t >= T) {
		t = 2.0 * T - 1.0 - t;
	}
	if (t < 4.0) return P4;
	if (t < 32.0) return P0;
	if (t < 38.0) return P4;
	if (t < 58.0) return P1;
	if (t < 64.0) return P4;
	return P3;
}
vec3 d_tartan(vec2 p, float ed, vec2 ext, float pw) {
	float tpm = 136.0 / 0.45;  // threads per metre: one repeat = 0.45 m
	float o = pw * tpm * 0.35;
	vec3 wx = 0.5 * (sett_col(p.x * tpm - o) + sett_col(p.x * tpm + o));
	vec3 wy = 0.5 * (sett_col(p.y * tpm - o) + sett_col(p.y * tpm + o));
	vec3 col = 0.5 * (wx + wy);
	col *= 1.0 + 0.05 * sin(6.2831853 * (p.x + p.y) * tpm / 4.0) * detail(4.0 / tpm, pw);
	col = mix(col, P4, ring(ed, -1.0, 0.03, pw));
	return col;
}


// 5 Seigaiha (Japanese wave fans), pastel bath rug: overlapping fans, each with concentric arcs
vec3 d_seigaiha(vec2 p, float ed, vec2 ext, float pw) {
	float R = 0.15;
	vec2 u = vec2(p.x, -p.y) / R;
	float j0 = floor(u.y * 2.0);
	float best = 2.0;
	vec2 bc = vec2(0.0);
	for (int jj = 2; jj >= -1; jj--) {  // back rows first, the front ones cover them
		float j = j0 + float(jj);
		float off = 0.5 * mod(j, 2.0);
		float i0 = floor(u.x - off);
		for (int ii = -1; ii < 3; ii++) {
			vec2 c = vec2(i0 + float(ii) + off, j * 0.5);
			float d = length(u - c);
			if (d < 1.0) {
				best = d;
				bc = c;
			}
		}
	}
	// two-tone fans (by row), light concentric arcs, a bold rim
	vec3 fan = mod(bc.y * 2.0, 2.0) < 0.5 ? P0 : mix(P0, P1, 0.35);
	vec3 col = fan;
	float arcs = abs(fract(best * 3.0 + 0.5) - 0.5) * R / 3.0;
	col = mix(col, P2, stroke(arcs, 0.006, pw) * detail(R / 3.0, pw) * step(best, 0.85));
	col = mix(col, P1, fill(best * R - R * 0.22, pw));
	col = mix(col, P4, stroke((1.0 - best) * R, 0.006, pw));
	col = mix(col, P1, ring(ed, -1.0, 0.045, pw));
	col = mix(col, P2, ring(ed, 0.052, 0.062, pw));
	return col;
}

// 6 Beni Ourain (Moroccan Berber shag): hand-drawn lozenge lattice, uneven lines, a few inner marks
vec3 d_beni(vec2 p, float ed, vec2 ext, float pw) {
	vec2 w = p + 0.025 * vec2(gnoise(p * 3.0 + rug_seed), gnoise(p * 3.0 + rug_seed + 7.0)) - 0.0125;
	float C = 0.42;
	vec2 u = vec2(w.x + w.y / 0.62, w.x - w.y / 0.62) / C;
	vec2 c = floor(u);
	vec2 f = fract(u);
	float dl = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * C * 0.55;
	float lw = 0.008 + 0.006 * gnoise(p * 5.0 + rug_seed);
	vec3 col = mix(P0, P2, 0.35 * gnoise(p * 9.0));
	col = mix(col, P4, fill(dl - lw, pw));
	float h = hash(c + rug_seed);
	vec2 g = f - 0.5;
	vec3 mc = mix(P1, P3, step(0.5, hash(c + 3.3)));
	if (h < 0.22) {
		col = mix(col, mc, stroke((abs(g.x) + abs(g.y) - 0.22) * C * 0.55, 0.006, pw));
	} else if (h < 0.36) {
		col = mix(col, mc, max(stroke(g.x * C * 0.4, 0.006, pw), stroke(g.y * C * 0.4, 0.006, pw)) * step(abs(g.x) + abs(g.y), 0.3));
	} else if (h < 0.46) {
		float dd = min(length(g * C * 0.55), min(length((g - vec2(0.12, 0.12)) * C * 0.55), length((g + vec2(0.12, 0.12)) * C * 0.55)));
		col = mix(col, mc, fill(dd - 0.009, pw));
	}
	return col;
}

// 7 Pano (chindi rag dhurrie): rag stripes across the length, scrap colours from the palette
vec3 d_pano(vec2 p, float ed, vec2 ext, float pw) {
	float uu = p.x * 6.0 + (vnoise(vec2(p.y * 3.0, p.x * 6.0)) - 0.5) * 0.5;
	float id = floor(uu);
	float h = hash(vec2(id, 3.7 + rug_seed));
	vec3 c4 = h < 0.3 ? P0 : (h < 0.55 ? P1 : (h < 0.8 ? P3 : P2));
	float streak = vnoise(vec2(p.y * 70.0, p.x * 12.0 + id * 7.0));
	vec3 col = c4 * (0.84 + streak * 0.3);
	col = mix(col, P2, smoothstep(0.93, 0.97, fract(uu)) * 0.7);
	col = mix(col, P4, ring(ed, -1.0, 0.025, pw));
	return col;
}

// 8 Kilim (Anatolian flatweave): on a woven 2 cm grid, bands along the length: nested stepped
// diamonds with hooks and an eye, a narrow zigzag band, a stripe band; mirrored so both ends match
vec3 d_kilim(vec2 p, float ed, vec2 ext, float pw) {
	float ST = 0.02;
	vec2 g = (floor(p / ST) + 0.5) * ST;
	float bl = 0.36;
	float k = floor(g.x / bl + 0.5);
	float x = g.x - k * bl;
	int bt = int(mod(abs(k), 3.0));
	vec3 col = P0;
	if (bt == 0) {
		vec2 q = abs(vec2(x, g.y - 0.36 * floor(g.y / 0.36 + 0.5)));
		float L1 = q.x + q.y;
		if (L1 < 0.16) {
			float ri = floor(L1 / 0.04);
			col = ri < 1.0 ? P3 : (ri < 2.0 ? P2 : (ri < 3.0 ? P4 : P1));
			if (L1 < 0.03) col = P4;
			if (L1 < 0.012) col = P2;
		}
		float hook = min(sd_box(q - vec2(0.17, 0.03), vec2(0.012, 0.026)), sd_box(q - vec2(0.03, 0.17), vec2(0.026, 0.012)));
		col = mix(col, P1, step(hook, 0.0));
	} else if (bt == 1) {
		col = P2;
		float zig = 0.06 * abs(fract(g.y / 0.12) * 2.0 - 1.0) - 0.03;
		col = mix(col, P1, step(abs(x - zig), ST * 0.9));
		col = mix(col, P4, step(0.15, abs(x)));
	} else {
		col = mix(col, P3, step(abs(abs(x) - 0.08), 0.021));
		col = mix(col, P4, step(abs(x), 0.011));
	}
	col = mix(col, P4, ring(ed, -1.0, 0.03, pw));
	col = mix(col, P2, ring(ed, 0.03, 0.045, pw));
	col *= 1.0 + 0.06 * (vnoise(vec2(p.x * 1.2 + rug_seed, 0.5)) - 0.5);  // abrash
	return col;
}

// 9 Quadriculado: gingham (two translucent stripe sets, box-filtered)
vec3 d_gingham(vec2 p, float ed, vec2 ext, float pw) {
	float P = 0.09;
	float sx = sq_wave(p.x / P, pw / P);
	float sy = sq_wave(p.y / P, pw / P);
	vec3 col = mix(P0, P1, 0.5 * (sx + sy));
	col = mix(col, P4, ring(ed, -1.0, 0.035, pw));
	col = mix(col, P2, ring(ed, 0.041, 0.048, pw));
	return col;
}

// 10 Xadrez: checkerboard, a whole number of squares across, box-filtered
vec3 d_checker(vec2 p, float ed, vec2 ext, float pw) {
	float s = min(ext.x, ext.y) * 0.5;
	float n = max(round(2.0 * s / 0.2), 2.0);
	float P = 2.0 * s / n;
	vec2 c = (p + vec2(s)) / P;
	float fx = 2.0 * sq_wave(c.x * 0.5, pw / P * 0.5) - 1.0;
	float fy = 2.0 * sq_wave(c.y * 0.5, pw / P * 0.5) - 1.0;
	vec3 col = mix(P0, P1, 0.5 - 0.5 * fx * fy);
	col = mix(col, P4, ring(ed, -1.0, 0.04, pw));
	col = mix(col, P3, ring(ed, 0.046, 0.054, pw));
	return col;
}

// 11 Bauhaus: a grid of square cells, each one figure (quarter circle, half circle, circle, diagonal,
// stripes, quarter rings) in two palette colours, ivory grout
vec3 bh_pal(float i) {
	return i < 1.0 ? P0 : (i < 2.0 ? P1 : (i < 3.0 ? P2 : (i < 4.0 ? P3 : P4)));
}
vec3 d_bauhaus(vec2 p, float ed, vec2 ext, float pw) {
	float s = min(ext.x, ext.y) * 0.5;
	float N = clamp(round(2.0 * s / 0.35), 3.0, 6.0);
	float C = 2.0 * s / N;
	vec2 c = floor(p / C);
	vec2 q = fract(p / C) - 0.5;
	float h = hash(c + rug_seed);
	q = rot(1.5708 * floor(h * 4.0)) * q;
	int ty = int(hash(c + rug_seed + 1.7) * 6.0);
	float ib = floor(hash(c + 5.1 + rug_seed) * 4.0);
	vec3 bg = bh_pal(ib);
	vec3 fg = bh_pal(mod(ib + 1.0 + floor(hash(c + 9.3) * 3.0), 5.0));
	float d;
	if (ty == 0) d = length(q + 0.5) - 1.0;
	else if (ty == 1) d = length(q - vec2(0.0, -0.5)) - 0.5;
	else if (ty == 2) d = length(q) - 0.34;
	else if (ty == 3) d = (q.x + q.y) * 0.7071;
	else if (ty == 4) d = (abs(fract(q.y * 3.0) - 0.5) - 0.25) / 3.0;
	else d = (abs(fract(length(q + 0.5) * 3.0) - 0.5) - 0.25) / 3.0;
	vec3 col = mix(bg, fg, fill(d * C, pw));
	col = mix(col, P2, stroke((0.5 - max(abs(q.x), abs(q.y))) * C, 0.005, pw));
	col = mix(col, P4, ring(ed, -1.0, 0.035, pw));
	col = mix(col, P2, ring(ed, 0.035, 0.045, pw));
	return col;
}

// 12 Suminagashi (Japanese marbling): ink drops pushed into rings, then two tine strokes, inverted
// per pixel (Jaffer's closed forms); seeded per rug
vec3 sumi_at(vec2 p, vec2 ext) {
	vec2 P = p;
	vec2 hx = ext * 0.5;
	for (int t = 1; t >= 0; t--) {  // undo the tine strokes (the last operations)
		float by = (float(t) - 0.5) * hx.y * 0.9;
		float z = 0.12 * (t == 0 ? 1.0 : -1.0);
		P.x -= z * pow(0.5, abs(P.y - by) / 0.07);
	}
	for (int k = 27; k >= 0; k--) {  // undo the drops, the last dropped first
		float cl = mod(float(k), 4.0);
		vec2 cc = (vec2(mod(cl, 2.0), floor(cl / 2.0)) - 0.5) * ext * 0.5 + (vec2(hash(vec2(cl * 7.1 + rug_seed, 3.7)), hash(vec2(cl * 3.3 - rug_seed, 9.1))) - 0.5) * ext * 0.22;
		cc += (vec2(hash(vec2(float(k), 1.1)), hash(vec2(float(k), 2.2))) - 0.5) * 0.03;
		float r = 0.06 + 0.035 * hash(vec2(float(k), 3.3));
		vec2 v = P - cc;
		float L2 = dot(v, v);
		if (L2 < r * r) {
			float ci = mod(floor(float(k) / 4.0) + cl, 4.0);  // each new drop at a centre: the next colour -> rings
			return ci < 1.0 ? P1 : (ci < 2.0 ? P2 : (ci < 3.0 ? P3 : P4));
		}
		P = cc + v * sqrt(1.0 - r * r / L2);
	}
	return P0;
}
vec3 d_sumi(vec2 p, float ed, vec2 ext, float pw) {
	vec3 col = 0.5 * (sumi_at(p + vec2(0.35, 0.2) * pw, ext) + sumi_at(p - vec2(0.2, 0.35) * pw, ext));
	col = mix(col, P1, ring(ed, -1.0, 0.025, pw));
	return col;
}

// 13 Memphis (geometric-organic): sparse squiggles, then a jittered grid of shapes (circle, ring,
// triangle, squiggle, half moon, dots, hatched block) with flat black drop shadows, drawn in one global
// order (by cell index mod 3) so overlaps never seam
vec3 m_pal(float h) {
	return h < 0.3 ? P1 : (h < 0.6 ? P2 : (h < 0.85 ? P3 : P4));
}
float m_shape(vec2 l, float sz, int ty) {
	if (ty == 0) return length(l) - sz;
	if (ty == 1) return abs(length(l) - sz * 0.8) - sz * 0.2;
	if (ty == 2) return abs(max(abs(l.x) * 0.866 + l.y * 0.5, -l.y) - sz * 0.5) - sz * 0.12;
	if (ty == 3) return max(abs(l.y - sz * 0.25 * sin(l.x / sz * 7.0)) - sz * 0.12, abs(l.x) - sz * 1.3);
	if (ty == 4) return max(length(l) - sz, -(length(l - vec2(sz * 0.45, 0.0)) - sz * 0.8));
	if (ty == 5) return min(length(l - vec2(-sz * 0.6, 0.0)), min(length(l), length(l - vec2(sz * 0.6, 0.0)))) - sz * 0.22;
	return max(sd_box(l, vec2(sz * 0.8)), (abs(fract(l.x / (sz * 0.4)) - 0.5) - 0.22) * sz * 0.4);
}
vec3 d_memphis(vec2 p, float ed, vec2 ext, float pw) {
	vec3 col = P0;
	float n = gnoise(p * 4.0 + rug_seed);
	float sq = stroke((n - 0.5) / max(fwidth(n), 1e-5) * pw, 0.004, pw) * step(0.58, gnoise(p * 1.3 - rug_seed));
	col = mix(col, P4, sq);
	float G = 0.24;
	vec2 base = floor(p / G);
	for (int k = 0; k < 9; k++) {
		vec2 want = vec2(float(k % 3), float(k / 3));
		vec2 nc = base + mod(want - base + 1.0, 3.0) - 1.0;
		float h = hash(nc + rug_seed);
		if (h < 0.3) {
			continue;
		}
		vec2 ctr = (nc + 0.5 + (vec2(hash(nc + 1.3), hash(nc + 7.7)) - 0.5) * 0.6) * G;
		float sz = G * (0.22 + 0.22 * hash(nc + 2.9));
		vec2 l = rot(hash(nc + 4.4) * 6.2832) * (p - ctr);
		int ty = int(hash(nc + 5.5) * 7.0);
		vec3 ci = m_pal(hash(nc + 6.6));
		vec2 so = rot(hash(nc + 4.4) * 6.2832) * vec2(0.012, -0.012);
		col = mix(col, P4, fill(m_shape(l - so, sz, ty), pw) * step(0.35, distance(ci, P4)));
		col = mix(col, ci, fill(m_shape(l, sz, ty), pw));
	}
	col = mix(col, P4, ring(ed, -1.0, 0.008, pw));
	col = mix(col, mix(P0, P3, 0.6), ring(ed, 0.008, 0.035, pw));
	col = mix(col, P4, ring(ed, 0.035, 0.041, pw));
	return col;
}

// 14 Corredor Sinuoso: two ribbons braided along the runner (over/under at the crossings), dots in the
// lenses, tone-on-tone wave stripes, guarded border; on a band rug it all follows the curve
vec3 d_braid(vec2 p, float ed, vec2 ext, float pw) {
	float hw = ext.y * 0.5;
	float Lr = ext.x;
	float tn = p.y / hw;
	float lam = Lr / max(round(Lr / (3.2 * hw)), 1.0);
	float th = 6.2831853 * (p.x + Lr * 0.5) / lam;
	vec3 col = P0;
	col = mix(col, mix(P0, P2, 0.3), stroke((fract(tn * 2.5 + 0.35 * sin(th)) - 0.5) * hw * 0.4, 0.004, pw) * detail(hw * 0.4, pw));
	float slope = 0.5 * hw * cos(th) * 6.2831853 / lam;
	float nrm = 1.0 / sqrt(1.0 + slope * slope);
	float rw = 0.17 * hw;
	float d1 = abs((tn - 0.5 * sin(th)) * hw * nrm) - rw;
	float d2 = abs((tn + 0.5 * sin(th)) * hw * nrm) - rw;
	bool one_top = cos(th) > 0.0;
	float db = one_top ? d2 : d1;
	float dt = one_top ? d1 : d2;
	vec3 cb = one_top ? P3 : P1;
	vec3 ct = one_top ? P1 : P3;
	col = mix(col, cb, fill(db, pw));
	col = mix(col, P4, stroke(db, 0.0018, pw) * 0.8);
	col = mix(col, ct, fill(dt, pw));
	col = mix(col, P4, stroke(dt, 0.0022, pw));
	float sk = lam * (0.25 + 0.5 * round(((p.x + Lr * 0.5) / lam - 0.25) * 2.0));
	col = mix(col, P4, fill(length(vec2(p.x + Lr * 0.5 - sk, p.y)) - 0.06 * hw, pw));
	col = mix(col, P1, ring(ed, -1.0, 0.12 * hw, pw));
	col = mix(col, P2, ring(ed, 0.14 * hw, 0.17 * hw, pw));
	col = mix(col, P2, ring(ed, 0.04 * hw, 0.065 * hw, pw));
	return col;
}

// 15 Estrela e cruz (khatam, p4m): 8-point stars (two squares) on a square grid, crosses between,
// a light strapwork band with dark edges, a dot in each star
vec3 d_star(vec2 p, float ed, vec2 ext, float pw) {
	float L = 0.3;
	vec2 q = (fract(p / L + 0.5) - 0.5) * L;
	float a = 0.27 * L;
	float st = min(sd_box(q, vec2(a)), sd_box(rot(0.785398) * q, vec2(a)));
	vec3 col = mix(P0, P1, fill(st, pw));
	col = mix(col, P2, stroke(st, 0.009, pw));
	col = mix(col, P4, stroke(abs(st) - 0.009, 0.0016, pw));
	col = mix(col, P3, fill(length(q) - 0.022, pw));
	vec2 qc = abs((fract(p / L) - 0.5) * L);
	col = mix(col, P3, fill(length(qc) - 0.012, pw) * step(0.0, st));
	col = mix(col, P4, ring(ed, -1.0, 0.03, pw));
	col = mix(col, P2, ring(ed, 0.03, 0.04, pw));
	col = mix(col, P1, ring(ed, 0.04, 0.07, pw));
	col = mix(col, P2, ring(ed, 0.07, 0.078, pw));
	return col;
}

// 16 Greca (inspired by Mapuche and Andean geometric weaving): on a woven grid, columns along the
// length alternating light / dark ground with chains of nested stepped rhombi, and a step-fret border
const int FRET[8] = {255, 129, 189, 165, 165, 189, 129, 255};  // a square fret (rows of 8 bits)
vec3 d_greca(vec2 p, float ed, vec2 ext, float pw) {
	float ST = 0.02;
	vec2 G = floor(p / ST);
	vec2 g = (G + 0.5) * ST;
	float hy = ext.y * 0.5;
	float nc = ext.y > 0.9 ? 5.0 : 3.0;
	float cw = 2.0 * (hy - 0.09) / nc;
	float ci = floor((g.y + hy - 0.09) / cw);
	float cy = -hy + 0.09 + (ci + 0.5) * cw;
	bool dark = mod(ci, 2.0) > 0.5;
	vec3 col = dark ? P4 : P0;
	float row = floor(g.x / cw + 0.5);
	vec2 q = abs(vec2(g.x - row * cw, g.y - cy));
	float L1 = (q.x + q.y) / (cw * 0.5);
	bool full = mod(row, 2.0) < 0.5;
	if (L1 < 0.95) {
		float rr = floor(L1 * 4.0);
		vec3 a = dark ? P0 : P1;
		vec3 b = dark ? P1 : P4;
		col = mod(rr, 2.0) < 0.5 ? a : (full ? b : col);
		if (L1 < 0.2) col = P3;
	}
	// border: the fret band, 8 steps tall, read along the border
	float u;
	float bw = 8.0 * ST;
	if (border_u(p, ext, u) && ed < bw + 0.03 && ed > 0.03) {
		int by = int(clamp(floor((ed - 0.03) / ST), 0.0, 7.0));
		int bx = int(mod(floor(u / ST), 8.0));
		if (mod(floor(u / (8.0 * ST)), 2.0) > 0.5) bx = 7 - bx;
		col = ((FRET[by] >> bx) & 1) == 1 ? P1 : P0;
	} else if (ed < bw + 0.03) {
		col = mix(P0, P1, step(abs(ed - 0.03 - bw * 0.5), bw * 0.25));
	}
	col = mix(col, P4, ring(ed, -1.0, 0.03, pw));
	col = mix(col, P4, ring(ed, bw + 0.03, bw + 0.04, pw));
	return col;
}

// ext: the design's extent in p (the rug's box, or a band's length x width).
vec3 kind_col(vec2 p, float ed, vec2 ext, float pw) {
	if (pattern == 1) return d_persa(p, ed, ext, pw);
	if (pattern == 2) return d_dhurrie(p, ed, ext, pw);
	if (pattern == 3) return d_tartan(p, ed, ext, pw);
	if (pattern == 5) return d_seigaiha(p, ed, ext, pw);
	if (pattern == 6) return d_beni(p, ed, ext, pw);
	if (pattern == 7) return d_pano(p, ed, ext, pw);
	if (pattern == 8) return d_kilim(p, ed, ext, pw);
	if (pattern == 9) return d_gingham(p, ed, ext, pw);
	if (pattern == 10) return d_checker(p, ed, ext, pw);
	if (pattern == 11) return d_bauhaus(p, ed, ext, pw);
	if (pattern == 12) return d_sumi(p, ed, ext, pw);
	if (pattern == 13) return d_memphis(p, ed, ext, pw);
	if (pattern == 14) return d_braid(p, ed, ext, pw);
	if (pattern == 15) return d_star(p, ed, ext, pw);
	if (pattern == 16) return d_greca(p, ed, ext, pw);
	return base_col;
}

// --- classic family (Rug kinds aneis .. florzinha, pattern 20+): the look of the house rugs (pattern 0:
// the menu's white-and-blue rings, the hallway runner's diamonds): a two-colour motif in the accent over
// the field, the same border band and inner line. Returns the accent amount.
float classic_pat(vec2 p, float ed, vec2 ext) {
	vec2 lo = ext.x >= ext.y ? p : p.yx;  // x along the long side
	float s = min(ext.x, ext.y) * 0.5;
	if (pattern == 20) {  // aneis: rings, concentric to the outline
		bool rnd = shape_id == 1 || (shape_id == 0 && round_rug > 0.5);
		float r = rnd ? length(p) : (shape_id == 2 ? length(p / (ext * 0.5)) * s : s - ed);  // ovals: even ellipses
		return smoothstep(0.42, 0.5, abs(fract(r * 6.0) - 0.5) * 2.0);
	}
	if (pattern == 21) {  // losangos: diamond outlines down the runner, more rows on a wide rug
		float along = lo.x;
		float across = lo.y;
		if (s > 0.36) {
			float k = round(across / 0.5);
			across -= k * 0.5;
			along += k * 0.1667;
		}
		float dmd = abs(fract(along * 3.0) - 0.5) + abs(across) * 3.0;
		return smoothstep(0.42, 0.36, dmd) - smoothstep(0.3, 0.24, dmd);
	}
	if (pattern == 22) {  // bolinhas: polka dots, offset rows
		vec2 g = lo / 0.2;
		g.x += 0.5 * mod(floor(g.y + 0.5), 2.0);
		float d = length((g - round(g)) * 0.2);
		return smoothstep(0.042, 0.034, d);
	}
	if (pattern == 23) {  // listras: pairs of stripes across the length
		float x = abs(fract(lo.x / 0.45) - 0.5) * 0.45;
		return smoothstep(0.012, 0.007, abs(x - 0.06)) + smoothstep(0.028, 0.022, abs(x - 0.13));
	}
	if (pattern == 24) {  // ondinha: wavy lines along the length
		float y = lo.y + 0.035 * sin(lo.x * 12.0);
		float d = abs(fract(y / 0.2 + 0.5) - 0.5) * 0.2;
		return smoothstep(0.016, 0.009, d);
	}
	if (pattern == 25) {  // trelica: a diamond lattice with a dot in each diamond
		vec2 u = vec2(lo.x + lo.y, lo.x - lo.y) / 0.22;
		vec2 f = abs(fract(u) - 0.5);
		float line = (0.5 - max(f.x, f.y)) * 0.155;  // metres to the nearest lattice line
		float dot_c = length(f) * 0.155;  // metres to the diamond's centre
		return smoothstep(0.009, 0.004, line) + smoothstep(0.022, 0.016, dot_c);
	}
	if (pattern == 26) {  // florzinha: little four-petal flowers, offset rows
		vec2 g = lo / 0.24;
		g.x += 0.5 * mod(floor(g.y + 0.5), 2.0);
		vec2 c = (g - round(g)) * 0.24;
		float a = atan(c.y, c.x);
		float rr = 0.05 * (0.45 + 0.55 * abs(cos(2.0 * a)));
		return smoothstep(rr + 0.004, rr - 0.002, length(c)) * (1.0 - smoothstep(0.012, 0.008, length(c)) * 0.6);
	}
	return 0.0;
}

void fragment() {
	float pw = max(length(fwidth(lp)) * 0.7071, 1e-5);  // metres per pixel (before any branch)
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
	if (pattern >= 20) {
		if (shape_id == 3 && band_n > 1) {
			vec3 bu = band_uv(lp);
			pat = classic_pat(vec2(bu.x - bu.z * 0.5, bu.y), ed, vec2(bu.z, band_hw * 2.0));
		} else {
			pat = classic_pat(lp, ed, size_m);
		}
	} else if (pattern > 0) {
		if (shape_id == 3 && band_n > 1) {
			vec3 bu = band_uv(lp);
			col = kind_col(vec2(bu.x - bu.z * 0.5, bu.y), ed, vec2(bu.z, band_hw * 2.0), pw);
		} else {
			col = kind_col(lp, ed, size_m, pw);
		}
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
	if (pattern == 0 || pattern >= 20) {  // the house rugs and the classic family: accent motif, border band, inner line
		col = mix(col, accent_col, clamp(pat, 0.0, 1.0) * 0.85);
		float border = smoothstep(0.075, 0.065, ed) - smoothstep(0.035, 0.025, ed) * 0.0;
		col = mix(col, border_col, border);
		float inner_line = smoothstep(0.012, 0.0, abs(ed - 0.095));
		col = mix(col, accent_col, inner_line * 0.8);
	}
	// rug composer: replaces the procedural colour, gives its own pile normal / roughness
	vec2 c_nrm = vec2(0.0);
	float c_rgh = 0.9;
	if (compose_on) {
		vec2 q = lp;
		if (shape_id == 3 && band_n > 1) {
			q = band_uv(lp).xy;  // follow the run
		}
		vec2 fq = rot(f_rot) * q / f_tile;
		vec3 fa = texture(f_alb, fq).rgb;
		// the pattern from a blurred mip (pile noise out), the fibre as fine detail on top
		float lfine = dot(fa, vec3(0.299, 0.587, 0.114));
		float lblur = dot(textureLod(f_alb, fq, 3.0).rgb, vec3(0.299, 0.587, 0.114));
		float lf = smoothstep(0.0, 1.0, clamp((lblur - f_lum.x) / (f_lum.y - f_lum.x), 0.0, 1.0));
		vec3 fc = f_raw ? fa : mix(f_a, f_b, lf) * clamp(0.8 + 0.4 * lfine / max(lblur, 0.05), 0.7, 1.25);
		c_nrm = texture(f_nrm, fq).xy * 2.0 - 1.0;
		c_rgh = texture(f_rgh, fq).r;
		// signed distance into the field (> 0): inside the frame, outside the corner blocks
		float dfield = ed - frame_w;
		if (corner_s > 0.0) {
			vec2 dd = size_m * 0.5 - abs(lp);
			dfield = min(dfield, max(dd.x, dd.y) - corner_s);
		}
		float k = (frame_w > 0.0 || corner_s > 0.0) ? smoothstep(pw, -pw, dfield) : 0.0;
		if (k > 0.0) {
			vec2 bq = q / b_tile;
			vec3 ba = texture(b_alb, bq).rgb;
			float lb = clamp((dot(ba, vec3(0.299, 0.587, 0.114)) - b_lum.x) / (b_lum.y - b_lum.x), 0.0, 1.0);
			vec3 bc = b_col * (0.78 + 0.4 * lb);
			fc = mix(fc, bc, k);
			c_nrm = mix(c_nrm, texture(b_nrm, bq).xy * 2.0 - 1.0, k);
			c_rgh = mix(c_rgh, texture(b_rgh, bq).r, k);
		}
		// pin-lines inside the frame (or the edge without one)
		if (fil0_w > 0.0) {
			fc = mix(fc, fil0_col * (0.9 + 0.2 * lf), smoothstep(fil0_w + pw, fil0_w - pw, abs(dfield - fil0_in)));
		}
		if (fil1_w > 0.0) {
			fc = mix(fc, fil1_col * (0.9 + 0.2 * lf), smoothstep(fil1_w + pw, fil1_w - pw, abs(dfield - fil1_in)));
		}
		col = fc;
	}
	vec2 fuv = lp / (fabric_tile * (1.0 + pile_k * 0.4));  // a fluffier pile: bigger tufts
	bool fab = fabric_on > 0.5;
	if (fab) {
		// the fabric gives weave relief in brightness only: the rug keeps its own palette (white reads white)
		float fl = dot(texture(fab_albedo, fuv).rgb, vec3(0.333));
		float fa = 1.0;
		col *= 1.0 - 0.14 * fa + 0.3 * fa * fl;
	} else if (!compose_on) {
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
	float rough0 = fab ? texture(fab_rough, fuv).r : (compose_on ? c_rgh : 0.95);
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
		t *= (1.0 + pile_k * 0.8);  // a taller pile: deeper tufts
		n_fabric = normalize(vec3(t.x, sqrt(max(1.0 - dot(t, t), 0.0)), -t.y));
		fab_occ = mix(1.0, texture(fab_ao, fuv).r, 1.0 + pile_k * 0.5);
	} else if (compose_on) {
		vec2 t = c_nrm * (1.0 + pile_k * 0.8);
		n_fabric = normalize(vec3(t.x, sqrt(max(1.0 - dot(t, t), 0.0)), -t.y));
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
