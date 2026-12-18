shader_type spatial;
// The robot's visor: a low-res LED screen (pixel grid) showing two cartoon eyes. Idle look is a
// soft white screen with black pill eyes; Robot drives `look` (-1..1 sideways), `blink` (0 open,
// 1 shut) and `glow` (0 white screen, 1 lit green while the scanner is on). Cut to a rounded
// band like rounded_band.gdshader (UV length-proportional, size_m in meters).
render_mode cull_back;  // back faces showed through the glass skins (human: a purple gauge and eyes inside)

uniform vec3 color : source_color = vec3(0.4, 1.0, 0.25);  // lit (scanner) colour
uniform vec3 screen : source_color = vec3(0.93, 0.96, 1.0);
uniform vec3 eye_color : source_color = vec3(0.05, 0.04, 0.08);
uniform float emission = 2.6;        // lit
uniform float idle_emission = 0.35;  // white screen, below the bloom threshold
uniform vec2 size_m = vec2(0.1, 0.02);
uniform float radius_m = 0.005;
uniform float pixels_y = 9.0;        // LED rows across the band
uniform float look = 0.0;
uniform float blink = 0.0;
uniform float glow = 0.0;
uniform bool flip_y = false;
uniform float scan_speed = 5.0;     // rad/s of the scanning bars loop
uniform bool eye_round = true;      // false: plain rectangles
uniform float eye_down = -1.0;      // sign of "down" along the band (UV.y)

float rounded_sd(vec2 p, vec2 half_size, float r) {
	r = min(r, min(half_size.x, half_size.y));
	vec2 q = abs(p) - (half_size - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size_m;
	if (flip_y) p.y = -p.y;
	float sd = rounded_sd(p, size_m * 0.5, radius_m);
	float aa = max(fwidth(sd), 1e-5);
	ALPHA = 1.0 - smoothstep(-aa, aa, sd);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.4;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;

	// LED grid: evaluate the eyes at each cell centre, draw each cell as a little rounded square
	// the grid is centred on the band (a cell centre at 0,0) so both eyes land on it the same way
	float cell = size_m.y / pixels_y;
	vec2 id = floor(p / cell + 0.5);
	vec2 cc = id * cell;
	vec2 local = (p - cc) / cell;
	float led = 1.0 - smoothstep(0.4, 0.48, max(abs(local.x), abs(local.y)));
	// pixel-art eyes on integer cells: 4 wide x 7 tall (eye_round: the 4 corner pixels off).
	// Even width, so each eye is centred on a cell boundary at +-4.5 cells; both eyes use the same
	// pattern plus a whole-cell look offset, so they are always pixel-identical. Blinking squashes
	// the rows 7 -> 3 -> 1.
	float sx = round(look * 3.0);
	float rows = blink > 0.65 ? 0.0 : (blink > 0.3 ? 1.0 : 3.0);  // holds the shut line a bit longer
	float on_eye = 0.0;
	for (int k = -1; k <= 1; k += 2) {
		// closing eyes drop toward the bottom of the eye (shut line 2 px below the centre)
		float drop = rows == 0.0 ? 2.0 : (rows == 1.0 ? 1.0 : 0.0);
		vec2 d = id - vec2(float(k) * 4.5 + sx, drop * eye_down);
		float ax_ = abs(d.x);
		float ay = abs(d.y);
		bool corner = eye_round && ax_ > 1.0 && ay == rows && rows == 3.0;
		// cartoon squash: the shut eye is a wider line (6 px), half-shut a bit wider (4 -> 5 rounds to 6)
		float half_w = rows == 0.0 ? 3.0 : 2.0;
		bool in_eye = ax_ < half_w && ay <= rows && !corner;
		on_eye = max(on_eye, in_eye ? 1.0 : 0.0);
	}

	// scanning: the eyes become two full-height bars that sweep from the centre out to the ends and
	// back, in a loop (with a dim one-cell trail)
	if (glow > 0.5) {
		float half_cells = floor(size_m.x * 0.5 / cell) - 1.0;
		float ph = 0.5 - 0.5 * cos(TIME * scan_speed);
		float x = round(ph * half_cells);
		float xt = round((0.5 - 0.5 * cos(TIME * scan_speed - 0.35)) * half_cells);
		float bar = abs(abs(id.x) - x) < 0.5 ? 1.0 : (abs(abs(id.x) - xt) < 0.5 ? 0.45 : 0.0);
		on_eye = bar * step(abs(p.y), size_m.y * 0.5 - cell * 0.6);
	}
	vec3 base = mix(screen, color, glow);
	vec3 col = mix(base, mix(eye_color, color * 0.25, glow), on_eye);
	// unlit grid lines between LEDs, a touch darker
	col *= mix(0.9, 1.0, led);
	ALBEDO = col;
	float em = mix(idle_emission, emission, glow) * mix(0.55, 1.0, led) * (1.0 - on_eye * 0.9);
	EMISSION = col * em;
	// matte screen under the glass cover (the cover gives the reflections; eyes stay black)
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
}
