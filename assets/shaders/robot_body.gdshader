shader_type spatial;
// The robot's body (Shell): one material for every look = colour x finish x pattern (RobotModel.set_body).
// The baked shell maps keep the soft AO, the seams and the speaker holes; the finish sets how the surface
// takes light (fosco / plástico / metal escovado); the pattern is procedural and tinted from the body colour.
// Patterns live in UV2 = the shell unrolled in its REST pose (Blender: direction x arc length along the profile
// from the lid centre, metres): one continuous map over lid and walls (no seam, no blend zone), and the rig's
// lean / squash never makes them swim. The galaxies are the exception: windows to space, stars on horizontal
// planes far below the floor hit by the view ray (world space, depend only on the camera ray: no popping),
// drawn in pixels through the plane->screen Jacobian (Gaussian cores, no aliasing).
render_mode cull_back;

uniform sampler2D ao_map : source_color, hint_default_white, filter_linear_mipmap;     // shell_albedo (grey AO)
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;                        // shell_normal (holes, seams)
uniform sampler2D rough_map : hint_default_white, filter_linear_mipmap;                  // shell_rough (G: 0.3 satin, rougher seams)
uniform vec4 body_color : source_color = vec4(0.55, 0.3, 0.93, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0);  // Cor 2 (human): the second colour of the patterns
uniform float custom_accent = 0.0;  // 0 = Cor 2 follows Cor 1 (an automatic contrasting tone), 1 = accent_color
// finish
uniform float roughness = 0.3;      // the satin base; the map's seams stay rougher
uniform float metallic = 0.0;
uniform float specular = 0.6;
uniform float clearcoat = 0.55;
uniform float clearcoat_roughness = 0.18;
uniform float brushed = 0.0;        // metal: fine concentric streaks
uniform float rim = 0.12;
// pattern: 0 lisa, 1 bolinhas, 2 listras, 3 xadrez, 4 camuflado, 5 salpicado, 6 galáxia estrelada, 7 galáxia nébula,
// 8 listras que andam, 9 fogo, 10 arco-íris, 11 lava (8.. animated)
uniform int pattern = 0;

varying vec2 v_flat;

// Lid + band layout over UV2 (rest-pose arc length from the lid centre, metres): the lid (flat-ish top,
// s < BAND_S0) keeps a plain top-down grid; from the shoulder down the shell wears a cylindrical BAND:
// u = angle around (integer cell count, seam at the back = UV2 (0,-1)), v = arc length down. The switch is
// hidden under a thin pinstripe at BAND_S0, so rows go round the walls upright instead of fanning out.
const float BAND_S0 = 0.132;     // where the shoulder fillet starts (lid radius ~0.128)
const float CELL = 0.045;        // pattern cell, metres
const float BAND_N = 20.0;       // cells around the band (even: the checker closes at the seam)
const float PIN_W = 0.0022;      // pinstripe half width, metres

void vertex() {
	v_flat = vec2(UV2.x, 1.0 - UV2.y);   // glTF stores V flipped: back to the Blender layout (lid centre at 0,0)
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
vec3 hash32(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yzz) * p3.zyx);
}
float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm2(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise2(p);
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return s;
}
// fbm that drops the octaves finer than the pixel (pw = pixel footprint in p units): no shimmer far away
float fbm3_aa(vec3 p, float pw) {
	float a = 0.5;
	float s = 0.0;
	float fr = 1.0;
	for (int i = 0; i < 5; i++) {
		float keep = 1.0 - smoothstep(0.25, 0.5, pw * fr);
		s += a * mix(0.5, vnoise3(p), keep);
		p = p * 2.03 + 17.1;
		fr *= 2.03;
		a *= 0.5;
	}
	return s;
}
// anti-aliased step on a smooth field
float aa_step(float edge, float x) {
	float w = max(fwidth(x), 1e-5);
	return smoothstep(edge - w, edge + w, x);
}

// band coordinates in cells (x around, y down); dw = fwidth with the angle's cut removed (twin with the cut
// at the front)
vec2 band_uv(vec2 q, float n, float cell, out vec2 dw) {
	float a = atan(-q.x, q.y);                 // cut at the back (q = 0,-1)
	float a2 = atan(q.x, -q.y);                // the same angle with its cut at the front
	float u = a / TAU * n;
	float v = (length(q) - BAND_S0) / cell;
	dw = vec2(min(fwidth(u), fwidth(a2 / TAU * n)), fwidth(v));
	return vec2(u, v);
}
float in_band(vec2 q) { return step(BAND_S0, length(q)); }
float pinstripe(vec2 q) {
	float d = abs(length(q) - BAND_S0);
	float w = max(fwidth(length(q)), 1e-6);
	return 1.0 - smoothstep(PIN_W - w, PIN_W + w, d);
}
// box-filtered checker (analytic: no shimmer at any distance); w = half footprint in cells
float box_checker(vec2 g, vec2 w) {
	w = max(w, vec2(1e-5));
	vec2 i = 2.0 * (abs(fract((g - 0.5 * w) * 0.5) - 0.5) - abs(fract((g + 0.5 * w) * 0.5) - 0.5)) / w;
	return 0.5 - 0.5 * i.x * i.y;
}
float dot_cells(vec2 g, vec2 w, float stagger) {
	g.x += stagger * 0.5 * mod(floor(g.y), 2.0);
	vec2 f = fract(g) - 0.5;
	float ww = length(w) * 0.5;
	return 1.0 - smoothstep(0.27 - ww, 0.27 + ww, length(f));
}

// Dots and checker read the shell's flat UV everywhere: the lid, the shoulder and the walls are ONE continuous
// map (arc length from the lid centre x direction), so rows run unbroken from the top down over the edge
// (no lid / band switch, no trim line). The walls stretch it a little round (<= 1.3x), like a printed decal.
float dots(vec2 q) {
	const float DCELL = 0.034;
	vec2 g = q / DCELL;
	return dot_cells(g, fwidth(g), 1.0);
}
float checker(vec2 q) {
	vec2 g = q / CELL;
	return box_checker(g, fwidth(g) * 0.5);
}
// ---- Galaxies: a window to space. The sky is a stack of horizontal planes far BELOW the floor, hit by the
// view ray through the pixel (world space): a pixel's sample depends only on the camera ray, never on where
// the shell is, so stars cannot pop as the body moves through them (the old 3D cells did). Stars are drawn in
// PIXELS (the plane->screen Jacobian): Gaussian cores >= 0.7 px wide are band-limited, so no aliasing at any zoom.
vec2 sky_plane(vec3 wp, vec3 dir, float y) {
	float dy = min(dir.y, -0.12);               // the camera always looks down; clamp the grazing rays
	return wp.xz + dir.xz * ((wp.y - y) / -dy);
}
vec3 star_tint(float t) {
	// blue-white -> white -> warm yellow -> reddish
	vec3 a = mix(vec3(0.62, 0.74, 1.0), vec3(1.0, 0.98, 0.94), smoothstep(0.0, 0.45, t));
	a = mix(a, vec3(1.0, 0.86, 0.6), smoothstep(0.55, 0.8, t));
	return mix(a, vec3(1.0, 0.55, 0.42), smoothstep(0.88, 1.0, t));
}
// One layer of stars. pc = plane point in cell units. density = chance of a star per cell; big = how many
// get a soft glow + 4-point cross; tw = twinkle amount (slow, per star: no flicker).
vec3 star_layer(vec2 pc, float density, float bright, float big, float tw, float t) {
	mat2 J = mat2(dFdx(pc), dFdy(pc));          // cells per pixel
	float det = abs(determinant(J));
	float cellpx = inversesqrt(max(det, 1e-12)); // cell size in pixels
	float fade = smoothstep(3.0, 8.0, cellpx);   // too dense to resolve: fade the layer, don't alias it
	vec2 c = floor(pc);
	vec3 acc = vec3(0.0);
	if (fade > 0.0) {
		mat2 Ji = inverse(J);
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 cc = c + vec2(float(x), float(y));
			if (hash12(cc + 7.7) > density) continue;
			vec3 h = hash32(cc);
			vec3 h2 = hash32(cc + 19.3);
			vec2 dpx = Ji * (cc + 0.15 + h.xy * 0.7 - pc);   // offset to the star, in pixels
			float d2 = dot(dpx, dpx);
			float mag = h.z * h.z * h.z * h.z;               // most stars faint, a few bright
			float sig = mix(0.7, 1.5, mag);
			float glow = smoothstep(1.0 - big, 1.0 - big * 0.4, h.z);
			float core = exp(-d2 / (2.0 * sig * sig));
			float halo = exp(-sqrt(d2) / 2.6) * 0.3 * glow;
			float cross = glow * 0.55 * (exp(-abs(dpx.x) / 4.5) * exp(-dpx.y * dpx.y / 0.5)
				+ exp(-abs(dpx.y) / 4.5) * exp(-dpx.x * dpx.x / 0.5));
			float twinkle = 1.0 + tw * sin(t * (0.7 + 1.8 * h2.x) + h2.y * 40.0) * (0.4 + 0.6 * glow);
			acc += star_tint(h2.z) * mix(0.22, 1.7, mag) * twinkle * (core + halo + cross);
		}
	}
	return acc * fade * bright;
}
// fbm that drops the octaves finer than the pixel (pw = footprint in p units)
float fbm2_aa(vec2 p, float pw) {
	float a = 0.5;
	float s = 0.0;
	float fr = 1.0;
	for (int i = 0; i < 5; i++) {
		float keep = 1.0 - smoothstep(0.25, 0.5, pw * fr);
		s += a * mix(0.5, vnoise2(p), keep);
		p = p * 2.03 + 17.1;
		fr *= 2.03;
		a *= 0.5;
	}
	return s;
}
// the hue wheel turned half way round the grey axis: a complement of any body colour
vec3 complement(vec3 c) {
	return clamp(vec3((c.r + c.g + c.b) * 0.6667) - c, 0.0, 1.0);
}
vec3 vivid(vec3 c) {
	return c / max(max(c.r, max(c.g, c.b)), 0.05);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
// the body colour's hue at full, deep saturation (a pastel or greyish body still gives jewel-toned space);
// `dh` turns the hue wheel (0.5 = complement)
vec3 jewel(vec3 c, float dh, float sat) {
	vec3 h = rgb2hsv(c);
	return hsv2rgb(vec3(fract(h.x + dh), sat, 1.0));
}

// ---- Super patterns (animated). Racing stripes: diagonals in the shell's flat UV everywhere (lid, shoulder
// and walls are one continuous map), so every stripe runs unbroken from the top down the walls; `t` cycles along.
float stripes(vec2 q, float t) {
	float sl = (q.x + q.y) * 0.7071 / 0.05 + t;
	return aa_step(0.55, abs(fract(sl) - 0.5) * 2.0);
}
// Fire: flames rise from the bottom of the walls and lick over the shoulder (noise on the direction
// around x the arc length, so it closes round without a seam). Returns heat 0..1.
float fire_heat(vec2 q, float t) {
	float s = length(q);
	vec2 d = q / max(s, 1e-4);
	float hgt = clamp((0.215 - s) / 0.13, 0.0, 1.0);          // 0 at the bottom edge .. 1 well onto the lid
	vec3 fp = vec3(d * 2.6, s * 26.0 + t * 1.3);
	float n = fbm3_aa(fp, length(fwidth(fp)));
	vec3 fp2 = vec3(d * 6.0 + 3.1, s * 55.0 + t * 2.4);
	n += 0.35 * (fbm3_aa(fp2, length(fwidth(fp2))) - 0.5);    // fast licks
	return smoothstep(0.0, 0.5, n * 1.3 - hgt * 1.05);
}
vec3 fire_color(float h) {
	vec3 c = mix(vec3(0.08, 0.01, 0.0), vec3(0.9, 0.12, 0.02), smoothstep(0.0, 0.35, h));
	c = mix(c, vec3(1.0, 0.5, 0.06), smoothstep(0.35, 0.7, h));
	return mix(c, vec3(1.0, 0.92, 0.55), smoothstep(0.75, 1.0, h));
}
// Lava: a dark crust in slow drifting plates, glowing cracks between them (Voronoi F2 - F1).
vec2 lava_cracks(vec2 q, float t) {
	vec2 g = q * 18.0 + vec2(t * 0.05, t * 0.03);
	g += (vec2(vnoise2(q * 40.0), vnoise2(q * 40.0 + 7.3)) - 0.5) * 0.55;  // warped: wobbly, uneven cracks, not a honeycomb
	vec2 c = floor(g);
	float f1 = 8.0;
	float f2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 cc = c + vec2(float(x), float(y));
		vec3 h = hash32(cc);
		vec2 pt = cc + 0.2 + 0.6 * h.xy + 0.12 * sin(t * 0.4 + h.z * TAU + vec2(0.0, 1.6));
		float d = length(pt - g);
		if (d < f1) { f2 = f1; f1 = d; id = h.z; } else if (d < f2) { f2 = d; }
	}
	float e = f2 - f1;
	return vec2(e, id);  // raw crack distance (F2 - F1, cells) and the plate id
}

void fragment() {
	vec3 base = body_color.rgb;
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	// a second tone that reads on any colour: lighter on dark colours, deeper on light ones
	vec3 accent = lum < 0.6 ? mix(base, vec3(1.0, 0.97, 0.92), 0.7) : base * vec3(0.55, 0.5, 0.6);
	accent = mix(accent, accent_color.rgb, custom_accent);
	vec2 q = v_flat;
	vec3 col = base;
	vec3 emit = vec3(0.0);
	float rough_add = 0.0;
	float galaxy = 0.0;  // 1 on the galaxies: a thinner coat so the room does not wash the space out
	if (pattern == 1) {
		col = mix(base, accent, dots(q));
	} else if (pattern == 2) {
		// racing stripes: one continuous diagonal field over the lid and walls (no lid / band switch)
		col = mix(base, accent, stripes(q, 0.0));
	} else if (pattern == 3) {
		col = mix(base, accent, checker(q));
	} else if (pattern == 4) {
		float c1 = fbm2(q * 24.0);
		float c2 = fbm2(q * 24.0 + 41.0);
		vec3 dark = base * 0.55;
		vec3 light = mix(base, vec3(0.95, 0.92, 0.82), 0.35);
		col = mix(base, dark, aa_step(0.5, c1));
		col = mix(col, light, aa_step(0.56, c2) * (1.0 - aa_step(0.5, c1) * 0.6));
	} else if (pattern == 5) {
		// sprinkles: little flecks of cream, ink and the accent on the body colour
		vec2 g = q * 90.0;
		float qw = length(fwidth(g)) * 0.5;  // AA from the position, not from d (d jumps across cells)
		vec2 c = floor(g);
		float fleck = 0.0;
		vec3 fc = vec3(0.0);
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 cc = c + vec2(float(x), float(y));
			vec3 h = hash32(cc);
			float d = length(cc + 0.2 + h.xy * 0.6 - g);
			float on = step(hash12(cc + 3.3), 0.45);
			float rad = 0.2 + 0.1 * h.z;
			float k = (1.0 - smoothstep(rad - qw, rad + qw, d)) * on;
			if (k > fleck) {
				fleck = k;
				fc = h.z < 0.4 ? vec3(0.97, 0.94, 0.88) : (h.z < 0.7 ? vec3(0.08, 0.07, 0.1) : accent);
			}
		}
		col = mix(base, fc, fleck);
	} else if (pattern == 6 || pattern == 7) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 dir = normalize(wp - INV_VIEW_MATRIX[3].xyz);
		// jewel tones from the body hue (never washed: full saturation, hues kept APART, not summed to grey)
		vec3 hue = jewel(base, 0.0, 0.85);
		vec3 space;
		vec3 stars;
		if (pattern == 6) {
			// Galáxia estrelada: a deep indigo night, a milky band tinted by the body hue with a pink-violet
			// dust beside it, and 3 parallax depths of (tinted) stars
			vec2 pm = sky_plane(wp, dir, -3.0) * 0.6;
			float pmw = length(fwidth(pm));
			float milk = fbm2_aa(pm, pmw);
			float dust = fbm2_aa(pm * 1.6 + 7.1, pmw * 1.6);
			vec3 night = mix(vec3(0.004, 0.006, 0.03), vec3(0.02, 0.01, 0.07), smoothstep(0.3, 0.7, fbm2_aa(pm * 0.5 + 2.0, pmw * 0.5)));
			space = night;
			space += hue * smoothstep(0.5, 0.85, milk) * 0.24;
			space += jewel(base, 0.18, 0.75) * smoothstep(0.55, 0.85, dust) * smoothstep(0.4, 0.7, milk) * 0.16;
			stars = star_layer(sky_plane(wp, dir, -0.35) * 14.0, 0.55, 1.2, 0.12, 0.25, TIME)
				+ star_layer(sky_plane(wp, dir, -1.2) * 16.0, 0.6, 0.9, 0.06, 0.2, TIME)
				+ star_layer(sky_plane(wp, dir, -3.0) * 14.0, 0.7, 0.6, 0.0, 0.12, TIME);
		} else {
			// Galáxia nébula: two jewel clouds (body hue + a hue a third round the wheel, not the grey-prone
			// complement) that take turns instead of piling up, hot cores, wisps, a dark dust lane, slow drift
			vec3 hue2 = jewel(base, 0.33, 0.9);
			vec3 hue3 = jewel(base, -0.12, 0.95);
			vec2 pn = sky_plane(wp, dir, -2.0) * 0.9 + TIME * vec2(0.012, 0.005);
			float pw = length(fwidth(pn));
			float n1 = fbm2_aa(pn, pw);
			float n2 = fbm2_aa(pn * 1.7 + 5.3, pw * 1.7);
			float ridge = 1.0 - abs(2.0 * fbm2_aa(pn * 2.6 + 11.0, pw * 2.6) - 1.0);
			float wisps = ridge * ridge * ridge * ridge;
			float lx = dot(pn, vec2(0.8, 0.6)) + 0.7 * (fbm2_aa(pn * 0.7 + 3.0, pw * 0.7) - 0.5);
			float lane = smoothstep(0.05, 0.4, abs(fract(lx / 3.0) - 0.5) * 3.0);   // a dark river every 3 units
			float d1 = smoothstep(0.42, 0.8, n1);
			float d2 = smoothstep(0.48, 0.82, n2);
			float dens = max(d1, d2);
			vec3 cloud = mix(hue, hue2, d2 / max(d1 + d2, 1e-3));          // where both: a blend of two pure hues
			space = vec3(0.006, 0.004, 0.025) + cloud * dens * 0.42;
			space += hue3 * wisps * smoothstep(0.35, 0.7, n1) * 0.3;       // bright filaments in a third hue
			space += cloud * pow(dens, 4.0) * 0.3;                           // hot cores
			space *= mix(0.12, 1.0, lane);
			stars = star_layer(sky_plane(wp, dir, -0.6) * 12.0, 0.3, 1.0, 0.15, 0.2, TIME)
				+ star_layer(sky_plane(wp, dir, -2.5) * 14.0, 0.35, 0.55, 0.0, 0.1, TIME);
		}
		col = space * 0.2;
		emit = space * 0.75 + stars * 1.8;   // moderate: bright emission gets desaturated by the tonemapper
		rough_add = 0.12;   // less sheen: the room's reflection was washing the colours out
		galaxy = 1.0;
	} else if (pattern == 8) {
		// Listras que andam: racing stripes that crawl over the lid and spiral round the walls
		float k = stripes(q, -TIME * 0.9);
		col = mix(base, accent, k);
		emit = accent * k * 0.12;
	} else if (pattern == 9) {
		// Fogo (human): Cor 1 is the colour of the fire, Cor 2 the body under it (no Cor 2: scorched Cor 1).
		// The flame ramp keeps fire's shape (dark root -> full colour -> bright -> near-white core) in Cor 1's
		// hue: orange gives classic fire, blue a gas flame, green a witch fire.
		float h = fire_heat(q, TIME * 2.2);   // lively: the human asked for faster flames
		vec3 hue = base / max(max(base.r, max(base.g, base.b)), 0.001);  // Cor 1 at full brightness
		vec3 fc = mix(hue * 0.08, hue * 0.95, smoothstep(0.0, 0.35, h));
		fc = mix(fc, mix(hue, vec3(1.0), 0.15), smoothstep(0.35, 0.7, h));
		fc = mix(fc, mix(hue, vec3(1.0), 0.5), smoothstep(0.75, 1.0, h));  // the core stays coloured, not blown white
		vec3 under = mix(base * 0.3, accent_color.rgb, custom_accent);
		col = mix(under, fc, smoothstep(0.02, 0.3, h));
		emit = fc * h * 2.2;
		rough_add = 0.15 * (1.0 - h);
	} else if (pattern == 10) {
		// Arco-íris: bands sweeping round (one whole cycle per turn: no seam) and outwards
		float s = length(q);
		float a = atan(-q.x, q.y) / TAU;
		float hue = fract(a + s * 5.0 - TIME * 0.12);
		vec3 rb = hsv2rgb(vec3(hue, 0.72, 1.0));
		col = mix(rb, base, 0.15);
		emit = rb * 0.22;
		rough_add = -0.05;
	} else if (pattern == 11) {
		// Lava, incandescent (human: more real): black-body heat from the cracks. Each crack has a white-
		// yellow core, orange then deep red toward its lips; the heat bleeds a dull red glow into the crust
		// edges and fades out into rough, cooled basalt with faint embers. It breathes slowly, in places.
		vec2 lc = lava_cracks(q, TIME);
		float e = lc.x;
		float aa = fwidth(e);
		float breathe = 0.75 + 0.25 * sin(TIME * 1.3 + lc.y * 9.0) * sin(TIME * 0.7 + q.x * 30.0);
		float wid = mix(0.02, 0.085, vnoise2(q * 22.0 + lc.y * 3.0));  // some cracks wide open, some barely
		float heat = exp(-max(e - 0.01, 0.0) / (wid + aa)) * breathe;            // the crack itself
		float bleed = exp(-e / 0.22) * 0.35 * breathe;                             // warm crust edges
		float rock_n = vnoise2(q * 260.0) * 0.6 + vnoise2(q * 70.0 + lc.y * 10.0) * 0.4;
		vec3 crust = mix(vec3(0.035, 0.03, 0.03), vec3(0.11, 0.085, 0.08), rock_n) * mix(1.0, 0.6, lc.y);
		float ember = smoothstep(0.82, 0.95, vnoise2(q * 140.0 + vec2(TIME * 0.05, 0.0))) * 0.25;
		float h = clamp(heat, 0.0, 1.0);
		col = mix(crust, fire_color(0.25 + h * 0.75) * 0.25, smoothstep(0.05, 0.4, h));
		emit = fire_color(h) * h * 3.2 + vec3(0.9, 0.12, 0.02) * (bleed + ember) * (1.0 - h);
		emit = mix(emit, emit * mix(vec3(1.0), vivid(base), 0.15), 0.5);  // a hint of the body hue in the glow
		rough_add = mix(0.45, -0.1, h);
	}
	if (false) {  // the old lid / band trim line (unused: one continuous map now)
		col = mix(col, accent, pinstripe(q));   // a trim line that hides the lid / band switch
	}
	float ao = texture(ao_map, UV).r;
	ALBEDO = col * ao;
	EMISSION = emit * ao;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	float rmap = texture(rough_map, UV).g - 0.3;   // the seams and holes stay rougher than the satin
	float r = roughness + rmap + rough_add;
	if (brushed > 0.0) {
		// fine concentric streaks (lathe brushing): roughness varies with the unrolled radius only
		float rr = length(q) * 900.0;
		float streak = vnoise2(vec2(rr, atan(q.y, q.x) * 2.0));
		r += (streak - 0.5) * 0.18 * brushed;
	}
	ROUGHNESS = clamp(r, 0.04, 1.0);
	METALLIC = metallic;
	SPECULAR = specular * mix(1.0, 0.35, galaxy);
	CLEARCOAT = clearcoat * mix(1.0, 0.3, galaxy);
	CLEARCOAT_ROUGHNESS = clearcoat_roughness;
	RIM = rim;
	RIM_TINT = 0.6;
}
