shader_type spatial;
// The cloth of the antenna flags (antena_bandeira_*.glb, mesh FlagCloth: u = 0 at the pole .. 1 at the fly end,
// v = 0 at the top). Painted procedurally per `design`; it waves from the pole outwards (the free end moves
// most), faster and flatter with `wind` (0 still .. 1 driving fast, RobotFlag sets it), and droops a little
// when still. Both sides drawn.
render_mode cull_disabled;

uniform int design = 0;   // 0 brasil, 1 japao, 2 portugal, 3 italia, 4 franca, 5 alemanha, 6 argentina,
                          // 7 corrida, 8 vermelha, 9 azul, 10 amarela, 11 arco_iris
uniform float wind = 0.0;
uniform float length_m = 0.05;   // cloth size in mesh units (x along, y down)
uniform float height_m = 0.0325;
uniform bool simulated = false;  // RobotFlag moves the vertices itself (cloth physics): no wave here

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	float on = simulated ? 0.0 : 1.0;  // RobotFlag moves the vertices itself: no wave, no droop
	float u = UV.x;
	float w = clamp(wind, 0.0, 1.0);
	float k = mix(1.2, 2.2, w);                       // waves along the cloth
	float sp = mix(3.0, 11.0, w);                     // how fast they run
	float amp = mix(0.10, 0.07, w) * length_m;        // flatter when it streams
	float ph = u * k * TAU - TIME * sp + UV.y * 1.3;
	float z = amp * u * sin(ph);
	float dz = amp * (sin(ph) + u * cos(ph) * k * TAU) / length_m;   // d z / d x
	VERTEX.z += z * on;
	VERTEX.y -= on * (1.0 - w) * 0.25 * height_m * u * u;  // a little droop when still
	if (!simulated) {
		NORMAL = normalize(vec3(-dz, 0.0, 1.0));
	}
}

vec3 brasil(vec2 p) {
	// p in flag units (x 0..1.54, y 0..1), centre (0.77, 0.5)
	vec2 c = p - vec2(0.77, 0.5);
	vec3 col = vec3(0.0, 0.58, 0.22);
	if (abs(c.x) / 0.66 + abs(c.y) / 0.40 < 1.0) col = vec3(1.0, 0.85, 0.0);
	float r = length(c);
	if (r < 0.23) {
		col = vec3(0.0, 0.15, 0.48);
		// the white band: an arc through the globe
		float band = length(c - vec2(-0.12, 0.62)) - 0.68;
		if (abs(band) < 0.028) col = vec3(0.97);
		// a few small stars below the band
		vec2 g = (c + 0.5) * 14.0;
		vec2 f = fract(g) - 0.5;
		float h = fract(sin(dot(floor(g), vec2(12.9898, 78.233))) * 43758.5453);
		if (band > 0.03 && h > 0.72 && length(f) < 0.14) col = vec3(0.97);
	}
	return col;
}

void fragment() {
	vec2 uv = v_uv;
	vec2 p = vec2(uv.x * length_m / height_m, uv.y);
	vec3 col = vec3(0.9);
	if (design == 0) {
		col = brasil(p);
	} else if (design == 1) {
		col = length(p - vec2(0.77, 0.5)) < 0.3 ? vec3(0.74, 0.0, 0.18) : vec3(0.97);
	} else if (design == 2) {
		col = uv.x < 0.4 ? vec3(0.0, 0.4, 0.0) : vec3(0.85, 0.0, 0.0);
		if (abs(length(p - vec2(0.4 * 1.54, 0.5)) - 0.2) < 0.035) col = vec3(1.0, 0.85, 0.0);
	} else if (design == 3) {
		col = uv.x < 0.333 ? vec3(0.0, 0.57, 0.27) : (uv.x < 0.667 ? vec3(0.97) : vec3(0.81, 0.17, 0.22));
	} else if (design == 4) {
		col = uv.x < 0.333 ? vec3(0.0, 0.14, 0.58) : (uv.x < 0.667 ? vec3(0.97) : vec3(0.93, 0.16, 0.22));
	} else if (design == 5) {
		col = uv.y < 0.333 ? vec3(0.04) : (uv.y < 0.667 ? vec3(0.87, 0.0, 0.0) : vec3(1.0, 0.8, 0.0));
	} else if (design == 6) {
		col = (uv.y < 0.333 || uv.y > 0.667) ? vec3(0.45, 0.67, 0.86) : vec3(0.97);
		if (length(p - vec2(0.77, 0.5)) < 0.09) col = vec3(0.96, 0.7, 0.05);
	} else if (design == 7) {
		vec2 g = floor(vec2(uv.x * 8.0, uv.y * 5.0));
		col = mod(g.x + g.y, 2.0) < 0.5 ? vec3(0.04) : vec3(0.97);
	} else if (design == 8) {
		col = vec3(0.86, 0.14, 0.2);
	} else if (design == 9) {
		col = vec3(0.2, 0.45, 0.95);
	} else if (design == 10) {
		col = vec3(1.0, 0.84, 0.26);
	} else if (design == 11) {
		float s = floor(uv.y * 6.0);
		col = s < 1.0 ? vec3(0.9, 0.1, 0.15) : s < 2.0 ? vec3(1.0, 0.5, 0.05) : s < 3.0 ? vec3(1.0, 0.85, 0.1)
			: s < 4.0 ? vec3(0.1, 0.6, 0.25) : s < 5.0 ? vec3(0.15, 0.35, 0.9) : vec3(0.5, 0.2, 0.65);
	}
	ALBEDO = col;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	// fabric: a faint weave, and the back side a touch darker
	float weave = 0.97 + 0.03 * sin(uv.x * 900.0) * sin(uv.y * 600.0);
	ALBEDO *= weave * (FRONT_FACING ? 1.0 : 0.88);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = col * 0.35;   // light through the cloth
}
