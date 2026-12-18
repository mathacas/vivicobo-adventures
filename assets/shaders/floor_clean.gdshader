shader_type spatial;
#include "res://assets/shaders/suds.gdshaderinc"
// Dynamic cleanable floor (FloorPatch). Any PBR floor set + a runtime mask in WORLD space:
//   R = dust (vacuum removes it), G = stain (only the mop removes it),
//   B = time (s, FloorPatch clock) when that spot was last wetted; < -100 = never,
//   A = grass height 0..1 (grass patches only; the blades read it too).
// Wetness is computed here from `now` - B, so drying costs no CPU and no texture upload.
// Wet is a change of the MATERIAL, not a layer on top (real wet surfaces):
//   - damp: porous surfaces darken and saturate (water fills the pores), lasts the longest;
//   - film: a thin water film is near-mirror smooth and flattens the small relief; it sits in the
//     crevices (low AO) longest and leaves the high spots first while drying.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D grime_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;

uniform float tile_m = 1.5;          // the floor texture repeats every tile_m meters
uniform float uv_rot = 0.0;           // radians: the floor pattern rotated about the world origin (45 deg = diamond)
uniform float grime_tile_m = 0.8;
uniform vec2 mask_origin = vec2(0.0); // world XZ of the mask's (0,0) corner
uniform vec2 mask_size = vec2(2.0);   // world size of the mask
uniform float now = 0.0;
uniform float dry_seconds = 12.0;
/// Completion shine: a soft bright band sweeps diagonally across the patch once (FloorPatch._complete).
uniform float shine_t = -1.0;  // sweep progress 0..1, driven by CleanSparkles (game time)
#include "res://assets/shaders/sonar_front.gdshaderinc"
global uniform vec3 sonar_pos;   // Robot sonar: where the last pulse started
global uniform float sonar_age;  // seconds since it (big = off)
uniform float sonar_speed = 2.5;      // m/s the ring travels
uniform float sonar_range = 2.0;      // m (human: 3.5 was too big)
uniform float sonar_hold = 4.0;       // s the dirt stays lit after the ring passes

uniform vec3 dust_color : source_color = vec3(0.62, 0.57, 0.50);
uniform float dust_strength = 0.8;
uniform vec3 stain_tint : source_color = vec3(0.42, 0.30, 0.16);
uniform float stain_strength = 0.85;
uniform vec4 paint_color : source_color = vec4(0.16, 0.55, 0.95, 1.0);  // fresh paint (mask A off lawns)
/// 1 = the stains are motor oil: near black, glossy, with a faint rainbow sheen (needs degreaser).
uniform float oil = 0.0;
/// 1 = the stains are dried paint (paint_color, matte, cracked): only thinner lifts them.
uniform float dry_paint = 0.0;
/// Fresh paint colour per spot (FloorPatch paint colour map: stains and wheel tracks mix there).
uniform sampler2D paint_tex : source_color, hint_default_white, filter_linear, repeat_disable;
uniform sampler2D ruin_tex : hint_default_black, filter_linear, repeat_disable;  // FloorPatch.ruin (carpet + thinner)
/// Wax on finished wood floors (FloorPatch.wax, R 0..1): warm deep gloss.
uniform sampler2D wax_tex : hint_default_black, filter_linear, repeat_disable;
/// 1 while this clean wood floor asks for wax: the sonar lights the spots still without it.
uniform float wax_wanted = 0.0;
/// 0..1: how close to a mirror this floor gets once waxed (the herringbone: the robot shows in it; human).
uniform float wax_mirror = 0.0;
/// 0..1 (eased) while the last unwaxed spots fill in after wax completion (FloorPatch._wax_finish); 0 = off.
uniform float wax_fill_t = 0.0;
/// Soap suds (FloorPatch.add_foam, R 0..1, own small mask) drawn as puffy suds; has_foam = 0 skips it.
uniform sampler2D foam_tex : hint_default_black, filter_linear, repeat_disable;
uniform float has_foam = 0.0;
/// FloorMirror: the robot seen from a camera mirrored under the floor (screen space, y flipped).
uniform sampler2D mirror_tex : source_color, filter_linear, hint_default_transparent;
uniform sampler2D mirror_props_tex : source_color, filter_linear, hint_default_transparent;
/// 0 = sealed (glazed tile: wet barely darkens, all film), 1 = very porous (carpet, raw concrete).
uniform float porosity : hint_range(0.0, 1.0) = 0.5;
/// Overall albedo multiplier and saturation (cozy grade per material, 1 = as scanned).
uniform float albedo_gain = 1.0;
uniform float saturation = 1.0;
uniform vec3 tint = vec3(1.0);       // FloorPatch.tint (re-coloured texture sets)
/// Checkerboard over a tile texture (FloorPatch.checker_n = tiles per texture repeat, 0 = off):
/// every other tile becomes checker_dark, keeping the tile detail (black and white kitchen, human).
uniform float checker_n = 0.0;
/// How much of a mirror the wet film becomes (1 = full). Very white tiles read grey and "dirtier"
/// mirroring the darker room, so they keep a softer sheen (FloorPatch.film_max, human).
uniform float film_max = 1.0;
uniform vec3 checker_dark : source_color = vec3(0.05, 0.05, 0.06);
uniform float rough_mult = 1.0;      // FloorPatch.rough_mult (< 1 = glossier, e.g. burnt cement)
uniform float normal_depth = 1.0;
/// Grass patches: the ground under the blades turns green and darker (shade of the blades).
uniform float grass_shade = 0.0;
uniform vec3 grass_ground : source_color = vec3(0.42, 0.68, 0.24);  // = the blades' lower colour, so lawn reads as one
// Same noise and patches as the blades (grass_blades.gdshader green_patches), so the lawn reads as one.
uniform sampler2D grass_noise : filter_linear_mipmap, repeat_enable;
uniform float grass_patch_scale = 0.15;
uniform float grass_patch_strength = 0.1;
uniform float grass_variation_scale = 0.6;
uniform float grass_variation_amount = 0.25;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Cubic B-spline read of a mask (4 bilinear taps): the iso-lines of a plain bilinear read follow the texels
// (stair steps / a serrated edge up close, human); the B-spline is smooth across texels.
vec4 tex_bspline(sampler2D t, vec2 uv) {
	vec2 ts = vec2(textureSize(t, 0));
	vec2 p = uv * ts - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (-f3 + 3.0 * f2 - 3.0 * f + 1.0) / 6.0;
	vec2 w1 = (3.0 * f3 - 6.0 * f2 + 4.0) / 6.0;
	vec2 w2 = (-3.0 * f3 + 3.0 * f2 + 3.0 * f + 1.0) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 h0 = (i - 1.0 + w1 / g0 + 0.5) / ts;
	vec2 h1 = (i + 1.0 + w3 / g1 + 0.5) / ts;
	return g0.y * (g0.x * texture(t, vec2(h0.x, h0.y)) + g1.x * texture(t, vec2(h1.x, h0.y)))
		+ g1.y * (g0.x * texture(t, vec2(h0.x, h1.y)) + g1.x * texture(t, vec2(h1.x, h1.y)));
}

void fragment() {
	float rc = cos(uv_rot);
	float rs = sin(uv_rot);
	vec2 uv = vec2(rc * wpos.x + rs * wpos.z, -rs * wpos.x + rc * wpos.z) / tile_m;
	vec3 base = texture(albedo_tex, uv).rgb * albedo_gain;
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	base = max(mix(vec3(lum), base, saturation), vec3(0.0));
	base *= tint;
	if (checker_n > 0.0) {
		vec2 cell = floor(uv * checker_n);
		float odd = mod(cell.x + cell.y, 2.0);
		base = mix(base, checker_dark * (0.75 + lum * 0.5), odd);
	}
	float rough = texture(rough_tex, uv).r * rough_mult;
	float ao = texture(ao_tex, uv).r;

	vec4 m = texture(mask_tex, (wpos.xz - mask_origin) / mask_size);
	float gone_k = 0.0;
	if (shine_t > 0.0) {
		// patch done: the last crumbs fade out as the shine band passes (no pop, no CPU hitch)
		vec2 sdir0 = normalize(INV_VIEW_MATRIX[0].xz - INV_VIEW_MATRIX[2].xz);
		float sd0 = dot(wpos.xz - (mask_origin + mask_size * 0.5), sdir0) / length(mask_size) + 0.5;
		float e0 = shine_t * shine_t * (3.0 - 2.0 * shine_t);
		float gone = smoothstep(sd0 - 0.06, sd0 + 0.06, mix(-0.25, 1.25, e0));
		gone_k = gone;
		m.r *= 1.0 - gone;
		m.g *= 1.0 - gone;
		if (grass_shade <= 0.0) { m.a *= 1.0 - gone; }
	}
	float grime = dot(texture(grime_tex, wpos.xz / grime_tile_m).rgb, vec3(0.3333));
	float grime2 = dot(texture(grime_tex, wpos.xz / (grime_tile_m * 3.7) + 0.37).rgb, vec3(0.3333));

	// Dust: a matte grey film that reads on EVERY floor (human: "deixa tudo mais cinza"). It flattens
	// the floor's own detail toward its average colour (bricks, grain and weave lose contrast) and
	// shifts the value the opposite way of the floor: lighter on dark floors (wood, asphalt), darker
	// on light ones (pale concrete, light carpet), so it never vanishes. Speckled by the grime grain.
	float dust = clamp(m.r, 0.0, 1.0);
	float dust_vis = clamp(dust * (0.55 + grime * 0.9), 0.0, 1.0) * dust_strength;
	float cover = smoothstep(0.03, 0.5, dust) * dust_strength;
	vec3 avg = textureLod(albedo_tex, uv, 9.0).rgb * albedo_gain;
	float avg_l = dot(avg, vec3(0.299, 0.587, 0.114));
	vec3 flat_col = mix(vec3(avg_l), avg, 0.35);
	float tone_l = mix(avg_l + 0.26, avg_l - 0.2, smoothstep(0.22, 0.42, avg_l));
	vec3 tone = dust_color / max(dot(dust_color, vec3(0.299, 0.587, 0.114)), 0.01) * clamp(tone_l, 0.12, 0.9);
	vec3 col = mix(base, flat_col, cover * 0.75);
	col = mix(col, tone * (0.85 + grime * 0.3), clamp(cover * 0.45 + dust_vis * 0.4, 0.0, 1.0));

	// Stains: blotchy, dark and sticky (multiply tint).
	float stain = smoothstep(0.08, 0.7, clamp(m.g, 0.0, 1.0) * (0.55 + grime2 * 0.9));
	// any leftover the mop has not finished stays clearly visible (human: tiny invisible bits only the
	// scanner could find); below CLEAN_SNAP (0.08) the patch snaps the texel to 0
	stain = max(stain, smoothstep(0.03, 0.1, m.g) * 0.5);
	// the stain evens out the floor texture under it (blotchy floors hid it) and goes darker the
	// darker the floor is, so it always reads (human)
	vec3 st_base = mix(col, flat_col, 0.6);
	float darkf = smoothstep(0.55, 0.25, avg_l);  // 1 on dark floors (old carpet, dark wood)
	vec3 st_col = mix(st_base * stain_tint * 1.4, stain_tint * 0.08, darkf);
	float st_k = clamp(stain * stain_strength * (1.0 + darkf * 0.35), 0.0, 1.0);  // fuller, near-black on dark floors (human)
	// tyre marks (paint map alpha 0, FloorPatch._stamp_car): rubber, never oil
	float tyre = 1.0 - texture(paint_tex, (wpos.xz - mask_origin) / mask_size).a;
	float oil_k = oil * (1.0 - smoothstep(0.2, 0.6, tyre));
	col = mix(col, st_col, st_k * (1.0 - oil_k) * (1.0 - dry_paint));
	rough = mix(rough, 1.0, max(dust_vis * 0.85, stain * 0.35 * (1.0 - oil_k) * (1.0 - dry_paint)));
	// the same black rubber on every floor kind (the dried-paint layer skips tyre texels)
	float tyre_k = smoothstep(0.2, 0.6, tyre);
	col = mix(col, vec3(0.07, 0.065, 0.06), tyre_k * smoothstep(0.06, 0.45, m.g) * 0.92);
	// wet paint very glossy, dried paint very matte (human); applied again after every other layer
	float paint_dry_k = 0.0;
	float paint_wet_k = 0.0;
	if (dry_paint > 0.0) {
		// dried paint: flat, a bit darker and dull, with fine cracks (grime) and a raised darker rim
		float dp = smoothstep(0.05, 0.3, m.g * (0.7 + grime2 * 0.6));
		float crack = smoothstep(0.62, 0.7, grime) * 0.35;
		float drim = dp * (1.0 - smoothstep(0.3, 0.6, m.g)) * 0.4;
		if (m.b > -100.0) {
			// Thinner corrodes it (human: "ir corroendo a tinta"). Once wetted the paint does not fade,
			// it erodes: every texel has a toughness (grime noise at three scales) and paint stays only
			// where the stain amount is above it. As m.g drops (FloorPatch snaps it to 0 below 0.2)
			// holes open at the weak spots and grow, cracks widen into gaps, the edge breaks into
			// islands and the toughest bits go last as specks. The eroding edge is darker and wet.
			// Toughness noise centred on 0.5 whatever the grime texture's brightness: differences of
			// independent samples of it (mean 0). Not a blurry mip as the mean: it has no mipmaps.
			float grime3 = dot(texture(grime_tex, wpos.xz / (grime_tile_m * 1.13) + 0.61).rgb, vec3(0.3333));
			float grime4 = dot(texture(grime_tex, wpos.xz / (grime_tile_m * 0.53) + 0.19).rgb, vec3(0.3333));
			float weak = clamp((grime2 - grime3) * 2.2 + (grime4 - grime) * 0.6 + 0.5, 0.0, 1.0);
			float n1 = grime - grime3;
			float th = 0.2 + 0.68 * weak * weak;  // few early holes, most of it goes late
			float e = 1.0 - smoothstep(0.25, 1.0, m.g);  // 0 untouched .. 1 nearly gone
			float keep = smoothstep(th - 0.02, th + 0.02, m.g);
			// the brightest grime ridges are the cracks: they open into gaps, wider as it erodes
			keep *= 1.0 - smoothstep(0.17 - e * 0.08, 0.19 - e * 0.08, n1) * smoothstep(0.05, 0.3, e);
			drim = keep * (1.0 - smoothstep(th, th + 0.12, m.g)) * smoothstep(0.02, 0.12, e) * 0.5;
			dp = keep;
		}
		// the colour comes from the paint map: the patch paint colour, tyre rubber on tyre marks
		vec3 dcol = texture(paint_tex, (wpos.xz - mask_origin) / mask_size).rgb;
		dp *= 1.0 - tyre_k;  // tyre marks are rubber, not paint
		col = mix(col, dcol * (0.82 - crack - drim), dp);
		rough = mix(rough, 1.0, dp);
		paint_dry_k = dp;
	}
	// Fresh paint (A channel off lawns): flat bright colour, glossy, a thin darker edge
	if (grass_shade <= 0.0) {
		float pa = clamp(m.a, 0.0, 1.0);
		// any paint left is clearly visible (human: never step in paint you cannot see)
		float pt = smoothstep(0.015, 0.1, pa);
		float edge = pt * (1.0 - smoothstep(0.1, 0.4, pa));
		vec3 pcol = texture(paint_tex, (wpos.xz - mask_origin) / mask_size).rgb;
		col = mix(col, pcol * (1.0 - edge * 0.35), pt);
		rough = mix(rough, 0.03, pt);
		paint_wet_k = pt;
	}
	float oil_pool = 0.0;
	if (oil_k > 0.0) {
		// Motor oil: a dark glossy pool with a thin-film rainbow. Film thickness grows toward the
		// stain centre and wobbles with the grime noise; the colours shift with the view angle, so
		// the bands swim as the camera or robot moves. Rainbow is brightest on the thin outer ring.
		vec3 view = normalize(VIEW);
		float ndv = clamp(dot(NORMAL, view), 0.0, 1.0);
		float raw = clamp(m.g, 0.0, 1.0);
		oil_pool = smoothstep(0.05, 0.45, raw * (0.6 + grime2 * 0.8)) * oil_k;
		// Film thickness: grows into the pool, wobbles with the grime noise, shifts with the view.
		// blurred stain (12 taps up to ~12 cm): a soft inward gradient so the rim can be thick
		float blur = 0.0;
		for (int k = 0; k < 6; k++) {
			vec2 o = vec2(cos(float(k) * 1.0472), sin(float(k) * 1.0472));
			blur += texture(mask_tex, (wpos.xz + o * 0.05 - mask_origin) / mask_size).g;
			blur += texture(mask_tex, (wpos.xz + o.yx * 0.09 - mask_origin) / mask_size).g;
		}
		blur = clamp(min(blur / 12.0, raw), 0.0, 1.0);
		float thick = blur * 2.6 + grime2 * 1.3 + grime * 0.4 + (1.0 - ndv) * 0.9;
		vec3 rainbow = 0.5 + 0.5 * cos(6.2832 * (thick + vec3(0.0, 0.33, 0.67)));
		// thick rainbow rim that reaches well into the pool; the very middle stays a dark mirror
		float ring = smoothstep(0.04, 0.2, raw) * (1.0 - smoothstep(0.4, 0.8, blur));
		vec3 oil_col = vec3(0.03, 0.025, 0.035) + rainbow * (0.06 + 0.42 * ring);
		col = mix(col, oil_col, oil_pool);
		rough = mix(rough, 0.2, oil_pool);  // glossy but blurred: a mirror shows hard window/shadow lines that read as seams
	}
	// thinner on carpet (FloorPatch.ruin, permanent): the dye stripped to a pale chalky patch, a ragged
	// tide mark at its rim (same look as a ruined rug, rug.gdshader)
	float rn = texture(ruin_tex, (wpos.xz - mask_origin) / mask_size).r;
	rn = smoothstep(0.25, 0.55, rn + (grime - 0.5) * 0.25);
	if (rn > 0.0) {
		float rl = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 bleached = mix(vec3(rl), col, 0.2) * 0.35 + vec3(0.56, 0.52, 0.42);
		col = mix(col, bleached, rn);
		col = mix(col, vec3(0.62, 0.52, 0.32), rn * (1.0 - rn) * 2.2);
	}

	// Wetness, filtered by hand: blending the raw wet TIMES (a "never" texel is -1000) would give
	// stair-stepped edges, so turn each of the 4 nearest texels into 0..1 first, then blend.
	vec2 msize = vec2(textureSize(mask_tex, 0));
	vec2 mpx = (wpos.xz - mask_origin) / mask_size * msize - 0.5;
	vec2 fr = fract(mpx);
	vec4 t4 = textureGather(mask_tex, (floor(mpx) + 1.0) / msize, 2); // (0,1) (1,1) (1,0) (0,0)
	vec4 w4 = clamp(1.0 - (now - t4) / dry_seconds, 0.0, 1.0);
	float wet = mix(mix(w4.w, w4.z, fr.x), mix(w4.x, w4.y, fr.x), fr.y);
	// Caked dust (B below -1500, FloorPatch.caked_dust): heavy muddy layer, any wet pass lifts it
	vec4 k4 = clamp((-t4 - 1500.0) / 1000.0, 0.0, 1.0);
	float caked = mix(mix(k4.w, k4.z, fr.x), mix(k4.x, k4.y, fr.x), fr.y);
	caked = smoothstep(0.03, 0.5, caked * (0.8 + grime * 0.4)) * (1.0 - gone_k);
	col = mix(col, dust_color * 0.5 * (0.8 + grime2 * 0.4), caked * 0.85);
	rough = mix(rough, 1.0, caked * 0.9);
	// Standing water (B in [-1400, -1100), FloorPatch.puddle_spots): always wet until the vacuum drinks it
	vec4 p4 = clamp((-t4 - 1100.0) / 300.0, 0.0, 1.0) * step(-1401.0, t4);
	float puddle = mix(mix(p4.w, p4.z, fr.x), mix(p4.x, p4.y, fr.x), fr.y);
	puddle = smoothstep(0.02, 0.22, puddle + (grime - 0.5) * 0.06);
	wet = clamp(wet + (grime - 0.5) * 0.15 * (1.0 - wet), 0.0, 1.0); // ragged drying edge
	wet = max(wet, puddle);

	float damp = smoothstep(0.0, 0.75, wet);
	// the film leaves the high spots first: crevices (low AO) keep it longer
	float film = smoothstep(0.45, 0.95, wet + (1.0 - ao) * 0.3 - grime * 0.1);
	// darken + saturate by porosity (wet pores: less diffuse scattering)
	vec3 dry_col = col;
	vec3 wet_col = pow(max(col, vec3(0.0)), vec3(1.0 + 1.4 * porosity)) * (1.0 - 0.2 * porosity);
	col = mix(col, wet_col, damp);
	// Minimum readable wet signal on every floor, porosity aside (human: on pale tiles the mopped
	// trail barely shows): at least ~10% darker, a slight cool tint and a thin darker rim where the
	// water pools at the edge of a stroke. `need` fades it out where porosity already darkens a lot,
	// so porous floors (wood, concrete, carpet) look exactly as before.
	const vec3 LUMA = vec3(0.299, 0.587, 0.114);
	float dry_l = max(dot(dry_col, LUMA), 1e-4);
	float got_dark = 1.0 - dot(wet_col, LUMA) / dry_l;
	float need = 1.0 - smoothstep(0.12, 0.3, got_dark);
	col *= 1.0 - max(0.10 - got_dark, 0.0) * damp;
	col = mix(col, col * vec3(0.89, 0.94, 1.0), damp * need);
	// pooled rim: this spot is wetter than a neighbour ~1.2 cm away (a stroke edge, not uniform drying)
	float wet_raw = mix(mix(w4.w, w4.z, fr.x), mix(w4.x, w4.y, fr.x), fr.y);
	float edge = 0.0;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		vec2 q = (wpos.xz + vec2(cos(a), sin(a)) * 0.012 - mask_origin) / mask_size;
		float tn = texture(mask_tex, q).b;
		edge = max(edge, wet_raw - clamp(1.0 - (now - tn) / dry_seconds, 0.0, 1.0));
	}
	float wet_rim = smoothstep(0.2, 0.65, edge) * need * (1.0 - puddle);
	col = mix(col, col * vec3(0.78, 0.83, 0.9), wet_rim * 0.8);
	// sealed floors (glazed tile) barely darken, so the wet reads by a faint cool tint on every floor
	// (human: "no banheiro passo água e não fica molhado"); reflections alone vanished with the sky off
	col = mix(col, col * vec3(0.8, 0.85, 0.93), damp * (1.0 - porosity));  // "não fica escurinho" (human)
	// damp porous surfaces get a bit glossier, the film is a near mirror
	rough = mix(rough, rough * (1.0 - 0.35 * (1.0 - porosity)), damp);
	rough = mix(rough, 0.02, film * film_max);
	// a puddle reads deeper than a mopped film (human: "mais molhado... azulzinho"): darker, a cool
	// blue tint, a flat mirror over the texture, and a bright meniscus line at its edge
	float rim = puddle * (1.0 - puddle) * 4.0;
	col = mix(col, col * vec3(0.5, 0.66, 0.92) + vec3(0.0, 0.03, 0.08), puddle);
	col += vec3(0.1, 0.14, 0.18) * rim;
	rough = mix(rough, 0.0, puddle);

	if (grass_shade > 0.0) {
		float gl = dot(col, vec3(0.299, 0.587, 0.114));
		// stylized lawn: a flat colour equal to the blade roots (only a hint of the photo texture)
		col = grass_ground * (0.93 + gl * 0.14) * (1.0 - grass_shade);
		float gv = texture(grass_noise, wpos.xz * grass_variation_scale + vec2(0.37, 0.71)).r - 0.5;
		col *= 1.0 + gv * grass_variation_amount;
		float pm = texture(grass_noise, wpos.xz * grass_patch_scale + vec2(0.61, 0.13)).r - 0.5;
		col *= 1.0 + pm * grass_patch_strength * 2.0;
		vec3 tone = pm > 0.0 ? vec3(1.06, 1.03, 0.82) : vec3(0.9, 1.0, 1.08);
		col = mix(col, col * tone, clamp(abs(pm) * grass_patch_strength * 6.0, 0.0, 1.0));
		rough = 0.7;
	}
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	float st = shine_t;
	if (st > 0.0 && st < 1.0) {
		// screen bottom-left -> top-right (human), whatever the camera yaw
		vec2 sdir = normalize(INV_VIEW_MATRIX[0].xz - INV_VIEW_MATRIX[2].xz);
		vec2 rel = wpos.xz - (mask_origin + mask_size * 0.5);
		float sd = dot(rel, sdir) / length(mask_size) + 0.5;
		// ease-in-out sweep, band slightly ahead of a softer glow tail
		float e = st * st * (3.0 - 2.0 * st);
		float c = mix(-0.25, 1.25, e);
		float band = exp(-pow((sd - c) / 0.03, 2.0)) + 0.18 * exp(-pow((sd - c + 0.07) / 0.08, 2.0));
		band *= sin(st * 3.14159);
		EMISSION = vec3(1.0, 0.96, 0.86) * band * 0.45;
		rough = mix(rough, 0.05, clamp(band, 0.0, 1.0));
	}
	// Sonar: an expanding ring; every bit of dirt it passes glows laser green, then fades (human)
	if (sonar_age < sonar_hold + sonar_range / sonar_speed) {
		float dd = length(wpos.xz - sonar_pos.xz);
		float since = sonar_age - sonar_arrive(dd, sonar_range);  // the ring (SonarFx) is the leading edge
		if (dd < sonar_range && since > 0.0) {
			float lit = (1.0 - smoothstep(sonar_hold * 0.6, sonar_hold, since)) * smoothstep(0.0, 0.08, since);
			lit *= 1.0 - smoothstep(sonar_range * 0.25, sonar_range, dd);  // weakens with distance (human)
			// stains and paint light up fully; dust (everywhere on a fresh floor) only as a faint wash,
			// so what is left after a pass stands out
			// grass: the height left above FloorPatch.GRASS_CUT (0.08) glows; the blades glow too
			float spot = max(m.g, grass_shade > 0.0 ? m.a - 0.08 : m.a);
			float d_lit = max(smoothstep(0.04, 0.25, spot), 0.55 * smoothstep(0.04, 0.25, m.r)) * lit;  // dust: clearly yellowish too (human)
			ALBEDO = mix(ALBEDO, vec3(0.45, 1.0, 0.2), d_lit * 0.75);
			EMISSION += vec3(0.45, 1.0, 0.2) * d_lit * 0.6;
			// clean wood waiting for wax: the sonar shows what is still unwaxed (human)
			if (wax_wanted > 0.0) {
				// the SAME cut as FloorPatch.texel_needs_polish (R wax, G polish, both at 0.5; softened a hair so
				// the edge does not sparkle): wax left to lay, or wax laid but not polished. Waxed-and-polished
				// texels (what the HUD counts as done) and the faint wax tail (r < 0.5) never read as "unpolished".
				vec2 wxy = texture(wax_tex, (wpos.xz - mask_origin) / mask_size).rg;
				// visuals feather like the floor look (the smudged wax edge), only the HUD count keeps the hard 0.5 cut
				float sn_waxed = smoothstep(0.47, 0.53, wxy.r);
				float sn_tail = (1.0 - sn_waxed) * smoothstep(0.03, 0.5, wxy.r);   // the faint wax the polisher smudges past the edge
				float sn_pol = smoothstep(0.2, 0.8, wxy.g);                        // soft polish front
				float bare = (1.0 - sn_waxed) * (1.0 - smoothstep(0.03, 0.5, wxy.r));  // fades out toward the wax edge
				float unw = max(bare, sn_waxed * (1.0 - sn_pol)) * lit;
				ALBEDO = mix(ALBEDO, vec3(0.3, 0.6, 1.0), unw * 0.5);
				EMISSION += vec3(0.2, 0.5, 1.0) * unw * 0.45;
			}
			// stray specks on a mostly clean floor get a yellow halo so a little leftover dust is easy to
			// spot (human); a fully dusty floor does not glow all over
			// The glow sits on the speck itself. A ring of samples around each pixel drew one speck as a dot
			// with copies all around it (human: "um pontinho no meio e vários em volta"); the wide samples
			// below only decide WHETHER to glow (sparse dust, no stain near), never where.
			float mean = 0.0;
			float near_st = m.g;
			for (int k = 0; k < 8; k++) {
				float a = float(k) * 0.785398;
				vec4 tm = texture(mask_tex, (wpos.xz + vec2(cos(a), sin(a)) * 0.12 - mask_origin) / mask_size);
				near_st = max(near_st, max(tm.g, tm.a));
				mean += tm.r * 0.125;
			}
			float sparse = smoothstep(0.02, 0.12, m.r) * (1.0 - smoothstep(0.1, 0.3, mean)) * (1.0 - smoothstep(0.03, 0.1, near_st));
			ALBEDO = mix(ALBEDO, vec3(0.45, 1.0, 0.2), sparse * lit * 0.8);
			EMISSION += vec3(0.45, 1.0, 0.2) * sparse * lit * 1.4;
		}
	}
	// wax (finished wood): smoother, a touch warmer and deeper, with a clear coat over it
	vec2 wuv = (wpos.xz - mask_origin) / mask_size;
	vec4 wax_t = texture(wax_tex, wuv);  // R applied (milky), G polished (the shine), B when polished
	vec2 wax_rg = tex_bspline(wax_tex, wuv).rg;  // smooth edges (the logic keeps its own texel read)
	// THREE states, cut exactly where FloorPatch.texel_polished / texel_needs_polish cut (WAX_ON = POL_ON
	// = 0.5; the scanner and the room % use those): bare wood (R < 0.5), white paste (waxed, G < 0.5),
	// deep glossy wood (both >= 0.5). The tail the polisher smudges past the edge (R always < 0.5) is a
	// faint soft edge only: a little paste and a little gloss, never the full polished look.
	// visual edge a little wider than the logic's 0.5 cut: the bilinear mask's iso-line read as tiny steps (human)
	float is_waxed = smoothstep(0.38, 0.62, wax_rg.r);
	float wax = is_waxed * smoothstep(0.38, 0.62, wax_rg.g);  // the polished look
	float tail = (1.0 - is_waxed) * smoothstep(0.03, 0.5, wax_rg.r);
	// the smudged edge past the wax reads in the POLISHED style (human): deep gloss fading to the plain
	// floor, never a white paste halo (it is a tail of polished wax; unpolished wax smudges to nothing)
	wax = max(wax, tail * smoothstep(0.05, 0.5, wax_rg.g) * 0.5);  // weaker: it follows the texels (the blur below does the feather)
	// a soft, ROUNDED feather outward from polished wax (human: polished corners/edges looked hard and
	// stair-stepped where stamps meet): a dilation of the polished look with a smooth falloff over ~4 cm,
	// so corners round off and no texel steps show. Only outside the wax (inside stays crisp), visual only
	// (the logic never counts it). A 4-tap probe first: the 16 taps run only near polished wax.
	if (is_waxed < 0.99) {
		// probe two rings (3.5 / 7 cm) first: the blur below runs only near polished wax
		float probe = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 dir = vec2(cos(float(i) * 1.5708 + 0.785), sin(float(i) * 1.5708 + 0.785)) / mask_size;
			vec2 t = texture(wax_tex, wuv + dir * 0.035).rg;
			vec2 u = texture(wax_tex, wuv + dir * 0.07).rg;
			probe = max(probe, max(min(t.r, t.g), min(u.r, u.g)));
		}
		if (probe > 0.3 || min(wax_rg.r, wax_rg.g) > 0.05) {
			// a REAL smoky edge (human: the old max-of-shifted-copies read as overlapping, stepped edges): the
			// AVERAGE of the soft polished mask over a 7 cm disc (20 Vogel-spiral taps, the spiral turned per
			// pixel so no ring or grid pattern shows) = a smooth gradient out of the wax into bare wood
			float ang0 = fract(52.9829189 * fract(dot(wpos.xz * 731.0, vec2(0.06711056, 0.00583715)))) * 6.2831853;
			float acc = 0.0;
			for (int i = 0; i < 20; i++) {
				float fi = float(i) + 0.5;
				float rr = sqrt(fi / 20.0) * 0.07;
				float th = fi * 2.3999632 + ang0;
				vec2 t = texture(wax_tex, wuv + vec2(cos(th), sin(th)) * rr / mask_size).rg;
				acc += smoothstep(0.25, 0.75, t.r) * smoothstep(0.25, 0.75, t.g);
			}
			float b = acc / 20.0;                     // ~0.5 right at the edge, 0 at 7 cm out
			float fe = smoothstep(0.0, 0.55, b);
			wax = max(wax, fe * 0.85 * (1.0 - is_waxed));
		}
	}
	if (wax_fill_t > 0.0 && wax < 0.5) {
		// wax completion: the leftover spots close in from their edges (texels near wax go first,
		// soft noisy islands last) instead of popping (human: "pum, somem")
		float near_w = 0.0;
		for (int i = 0; i < 8; i++) {
			vec2 dir = vec2(cos(float(i) * 0.785398), sin(float(i) * 0.785398)) / mask_size;
			near_w += texture(wax_tex, wuv + dir * 0.045).g + texture(wax_tex, wuv + dir * 0.11).g * 0.6;
		}
		near_w /= 12.8;
		// low-frequency noise (soft islands, not grain)
		float gl = dot(texture(grime_tex, wpos.xz / (grime_tile_m * 1.9) + 0.21).rgb, vec3(0.3333));
		float wn = clamp((gl - grime2) * 3.0 + 0.5, 0.0, 1.0);
		float field = near_w * 0.6 + wn * 0.3 + wax * 0.1;
		float th = mix(1.0, -0.15, wax_fill_t);
		wax = max(wax, smoothstep(th - 0.06, th + 0.06, field));
	}
	// the mirror-like part of the polish (low roughness, metal, clear coat, the mirrored robot) eases in on a
	// curve: the feathered edge is deep amber but only softly glossy, so no sharp reflection traces the
	// mask's texel steps along the edge (human: a bright checkered rim)
	float wax_ref = wax * wax;
	// waxed, not polished: a translucent MILKY film (human: the first wax look, the wood shows through a
	// creamy film), laid as overlapping robot-sized arc strokes (half-circle sweeps of the pad, about the
	// footprint) that each vary: milkier / clearer, matte / glossier, whiter / less white. A subtle
	// relief (soft lumps + the pad streaks in each sweep). Polishing turns it into a clear deep gloss.
	float paste = is_waxed * (1.0 - wax) * (1.0 - smoothstep(0.08, 0.3, wax_rg.g));  // never a light rim along polished wax (human)
	float st_milk = 0.55;
	float st_rough = 0.55;
	float st_white = 0.8;
	float streak = 0.0;
	float lump = 0.0;
	if (paste > 0.01) {
		vec2 sw = wpos.xz * 3.2;  // ~31 cm cells: one sweep each, overlapping the neighbours
		vec2 sc0 = floor(sw);
		for (int yy = -1; yy <= 1; yy++) {
			for (int xx = -1; xx <= 1; xx++) {
				vec2 cl = sc0 + vec2(float(xx), float(yy));
				float h1 = fract(sin(dot(cl, vec2(41.3, 289.1))) * 43758.5453);
				float h2 = fract(h1 * 91.7);
				float h3 = fract(h1 * 57.3 + h2 * 13.1);
				vec2 ctr = cl + 0.5 + (vec2(h1, h2) - 0.5) * 0.9;
				vec2 dv = sw - ctr;
				float dd = length(dv);
				float rad = 0.5 + 0.12 * h3;  // ~ the footprint radius (0.17 m)
				float band = 1.0 - smoothstep(0.1, 0.24, abs(dd - rad));  // a wide sweep band
				float fa = fract(atan(dv.y, dv.x) / TAU + h3);
				float half_c = smoothstep(0.0, 0.08, fa) * (1.0 - smoothstep(0.42, 0.55, fa));  // half a circle, soft ends
				float s = band * half_c;
				// layered: a later stroke lies over the earlier ones
				st_milk = mix(st_milk, 0.1 + 0.9 * h1, s);
				st_rough = mix(st_rough, 0.22 + 0.6 * h2, s);
				st_white = mix(st_white, 0.55 + 0.55 * h3, s);
				streak = max(streak, s * (0.5 + 0.5 * cos(dd * 70.0 + h1 * 6.0)));  // the pad's fine lines
			}
		}
		lump = textureLod(grime_tex, wpos.xz * 0.9 + 0.37, 2.0).b * 0.65 + textureLod(grime_tex, wpos.xz * 2.1 + 0.11, 2.0).g * 0.35;
	}
	float paste_h = (lump * 0.4 + streak * 0.35) * paste;  // relief, subtle
	// a bump from the paste height (screen-space derivatives: free, no extra samples); polish removes it
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	float dhx = dFdx(paste_h);
	float dhy = dFdy(paste_h);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	if (abs(det) > 1e-9) {
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad * 0.0035);
	}
	float milky = paste * clamp(0.34 + st_milk * 0.6 + lump * 0.1, 0.0, 0.92);  // milkier film (human: the wax read too transparent; whiter, never solid white)
	rough = mix(rough, st_rough, paste);
	// polished: a mirror-like gloss (the robot and the room show in it, SSR + the room probe; human)
	rough = mix(rough, mix(0.035, 0.0, wax_mirror), wax_ref);
	// polished wood ends DEEPER and richer than before (human: the payoff against the milky film):
	// darker, saturated, warm honey
	vec3 deep_w = pow(ALBEDO, vec3(1.25)) * vec3(1.1, 0.94, 0.74);
	float dl = dot(deep_w, vec3(0.299, 0.587, 0.114));
	deep_w = max(mix(vec3(dl), deep_w, 1.12), vec3(0.0));
	ALBEDO = mix(ALBEDO, deep_w, wax);
	// the milky film (the first wax look): the wood a little lighter under a creamy, translucent layer
	vec3 cream = vec3(0.9, 0.87, 0.8) * st_white;
	ALBEDO = mix(ALBEDO, ALBEDO * 0.6 + cream * 0.48, milky);
	// just polished: little stars pop where the polisher passed, twinkle ~1.3 s and go (human: not
	// forever); the age comes from the polish time in the mask (B), free in the shader
	float p_age = now - wax_t.b;
	if (p_age >= 0.0 && p_age < 1.4 && wax > 0.4) {
		vec2 sg = wpos.xz * 7.0;
		vec2 sc = floor(sg);
		float sh = fract(sin(dot(sc, vec2(12.9898, 78.233))) * 43758.5453);
		if (sh > 0.78) {
			float a = clamp((p_age - fract(sh * 7.3) * 0.25) / 1.1, 0.0, 1.0);
			float x = clamp(a / 0.18, 0.0, 1.0) - 1.0;
			float pop = 1.0 + 2.7 * x * x * x + 1.7 * x * x;  // ease out back: pop past full, settle
			float env = pop * (1.0 - smoothstep(0.35, 1.0, a)) * step(0.0001, a);
			vec2 sf = (fract(sg) - 0.5 - (vec2(fract(sh * 13.1), fract(sh * 71.7)) - 0.5) * 0.5) / max(env, 0.05);
			float star = smoothstep(0.02, 0.0, abs(sf.x)) * smoothstep(0.22, 0.0, abs(sf.y)) + smoothstep(0.02, 0.0, abs(sf.y)) * smoothstep(0.22, 0.0, abs(sf.x));
			star += smoothstep(0.07, 0.0, length(sf));
			EMISSION += vec3(1.0, 0.95, 0.82) * star * env * wax * 2.5;
		}
	}
	// the lavender sky in the reflection turned the wax blue (human): a touch of metal tints the
	// reflection with the wood colour, so the shine reads warm amber; a lighter clear coat on top
	// a wet film over metallic wax mirrored nothing and went black (the dark trail, human): water
	// on the polish turns the metal off
	METALLIC = mix(0.45, 0.3, wax_mirror) * wax_ref * (1.0 - damp);
	CLEARCOAT = max(mix(0.3, 0.6, wax_mirror) * wax_ref, paint_wet_k);  // fresh paint: a lacquer coat
	// the robot reflected in the polish (FloorMirror)
	// camera passes only (perspective): SDFGI voxelizes the floor with orthographic views, where
	// SCREEN_UV is meaningless; the mirror sampled there would bake random emission into the GI
	// that lights the walls (human: walls flickering over the waxed floor)
	if (wax_mirror > 0.0 && wax > 0.01 && PROJECTION_MATRIX[3][3] < 0.5) {
		vec2 muv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
		// props: their pass fades to black with height (FloorMirror fog): weigh by brightness so the
		// tall parts fade out instead of darkening the floor
		vec4 mp = texture(mirror_props_tex, muv);
		float pl = clamp(max(mp.r, max(mp.g, mp.b)) * 4.0, 0.0, 1.0);
		float pk = wax_ref * wax_mirror * mp.a * 0.5 * pl;  // softer reflections overall (human)
		ALBEDO *= 1.0 - pk;
		// seen through amber wax: a bit desaturated and tinted by the wood (it read more vivid than the room, human)
		vec3 mpc = mix(vec3(dot(mp.rgb, vec3(0.299, 0.587, 0.114))), mp.rgb, 0.7) * mix(vec3(1.0), ALBEDO * 2.0, 0.35);
		EMISSION += mpc * pk * 0.55;
		// the robot: whole, dark bumper included (a dark reflection darkens the polish)
		vec4 mr = texture(mirror_tex, muv);
		float mk = wax_ref * wax_mirror * mr.a * 0.5;
		ALBEDO *= 1.0 - mk;
		vec3 mrc = mix(vec3(dot(mr.rgb, vec3(0.299, 0.587, 0.114))), mr.rgb, 0.7) * mix(vec3(1.0), ALBEDO * 2.0, 0.35);
		EMISSION += mrc * mk * 0.55;
	}
	CLEARCOAT_ROUGHNESS = 0.08;
	ROUGHNESS = mix(rough, 1.0, paint_dry_k * (1.0 - damp));  // dried paint stays chalky (unless wetted)
	SPECULAR = mix(mix(0.5, 0.68, wax_ref * wax_mirror), 0.1, paint_dry_k * (1.0 - damp));
	SPECULAR = mix(SPECULAR, 0.9, paint_wet_k);
	vec3 nmap = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	nmap.xy = vec2(rc * nmap.x + rs * nmap.y, -rs * nmap.x + rc * nmap.y);  // tangent normals follow the rotated pattern
	NORMAL_MAP = nmap * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = normal_depth * mix(1.0, 0.1, film) * (1.0 - wax * mix(0.6, 0.97, wax_mirror)) * (1.0 - milky * 0.75) * (1.0 - puddle * 0.95) * (1.0 - oil_pool * 0.85) * (1.0 - dust_vis * 0.4);
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	// soap suds from the soapy scrub (human: the scrub must show on any floor): puffy cumulus clumps,
	// soft shade in the cracks, thinner at the trail edges; rinsed off by the Água mop
	if (has_foam > 0.5) {
		float fa = texture(foam_tex, (wpos.xz - mask_origin) / mask_size).r;
		if (fa > 0.02) {
			// the soapy liquid under the suds: a light translucent pink wash (the soap colour, DirtKinds
			// Sabão; plain water is not pink), the floor still shows through, a wet gloss
			float film = smoothstep(0.02, 0.12, fa);
			ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.0, 0.72, 0.84) + vec3(0.16, 0.05, 0.1), film * 0.65);
			ROUGHNESS = mix(ROUGHNESS, min(ROUGHNESS, 0.25), film);
			vec4 sd = suds(wpos.xz, fa);
			float fc = smoothstep(0.0002, 0.0015, sd.x);
			vec3 foam_col = vec3(0.97, 0.98, 1.0) * mix(vec3(1.0), vec3(0.86, 0.72, 0.82), sd.w);  // faint pink in the cracks
			ALBEDO = mix(ALBEDO, foam_col, fc);
			ROUGHNESS = mix(ROUGHNESS, 0.45, fc);
			SPECULAR = mix(SPECULAR, 0.5, fc);
			METALLIC = mix(METALLIC, 0.0, fc);
			CLEARCOAT = mix(CLEARCOAT, 0.0, fc);
			vec3 nf = normalize(vec3(-sd.y, 1.0, -sd.z));
			NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(nf, 0.0)).xyz), fc));
			NORMAL_MAP_DEPTH *= 1.0 - fc;
			AO = mix(AO, mix(1.0, 0.55, sd.w), fc);
			BACKLIGHT = vec3(0.35) * fc;
			EMISSION = mix(EMISSION, foam_col * 0.07, fc);
		}
	}
}
