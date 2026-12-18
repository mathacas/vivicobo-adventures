// Puffy soap suds shared by the rug foam (rug.gdshader) and the floor soap trail (floor_clean.gdshader).
// Cumulus look: cellular blob noise, each cell a squashed half-sphere puff of random size; a big layer of
// clumps with small puffs riding on them (cauliflower). More foam = more cells filled and taller puffs;
// thin foam = a few small low puffs (thinner at the edges). Analytic gradient: no extra samples.
//   vec4 suds(p_m, foam) -> (height m, dh/dx, dh/dz, crease 0..1: 1 deep in the cracks between puffs)

const float SUDS_SQUASH = 0.24;  // puff height / radius (flatter than a ball; the tallest clumps ~2.5 cm)

float suds_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// One blob layer, n cells per metre. Returns (height m, grad x, grad z, radius-normalised height 0..1).
vec4 suds_layer(vec2 p, float n, float seed, float fill) {
	vec2 g = p * n + seed;
	vec2 c = floor(g);
	vec4 best = vec4(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = c + vec2(float(x), float(y));
			if (suds_hash(cell + seed * 1.7) > fill) {
				continue;  // empty cell: gaps between clumps where the foam is thin
			}
			vec2 ctr = cell + 0.5 + (vec2(suds_hash(cell + 3.7), suds_hash(cell + 7.1)) - 0.5) * 0.7;
			float r = (0.42 + 0.42 * suds_hash(cell + 11.3)) * mix(0.6, 1.0, fill);
			vec2 d = g - ctr;
			float q = r * r - dot(d, d);
			if (q > 0.0) {
				float h = sqrt(q);
				float hm = h / n * SUDS_SQUASH;
				if (hm > best.x) {
					best = vec4(hm, clamp(-d / max(h, 0.05), -4.0, 4.0) * SUDS_SQUASH, h / r);
				}
			}
		}
	}
	return best;
}

vec4 suds(vec2 p, float foam) {
	float f = clamp(foam, 0.0, 1.0);
	if (f < 0.02) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	float fill = smoothstep(0.02, 0.55, f);
	vec4 big = suds_layer(p, 9.0, 0.0, fill * 0.95);
	vec4 small = suds_layer(p, 27.0, 5.3, min(fill * 1.25, 1.0));
	// small puffs sit on the clumps (cauliflower) and stand alone where the foam is thin
	float h = big.x + small.x * mix(1.0, 0.55, step(0.0001, big.x));
	vec2 grad = big.yz + small.yz * 0.8;
	float amp = 0.45 + 0.55 * f;  // thinner where there is less foam (edges of a trail)
	// creases: low where neither layer has height (between puffs), and at a puff's foot
	float crease = 1.0 - smoothstep(0.0, 0.55, max(big.w, small.w * 0.8));
	return vec4(h * amp, grad * amp, crease);
}
