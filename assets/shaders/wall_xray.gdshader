shader_type spatial;
// Low walls (house partitions, the cut-away outer wall): a plain colour, plus a dithered see-through
// hole around the robot while it hides behind one seen from the camera (Robot._update_covered sets
// robot_behind_wall; human: "quando eu colo nas paredinhas eu quero ver o meu personagem e um pouco
// do chão, pra ver onde está sujo").

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.85;
uniform float see_radius = 0.5;  // m around the robot: the robot and a ring of floor (human)
global uniform vec3 robot_pos;
global uniform float robot_behind_wall;  // 0..1, eased

void fragment() {
	if (robot_behind_wall > 0.01) {
		vec3 rv = (VIEW_MATRIX * vec4(robot_pos, 1.0)).xyz;
		if (VERTEX.z > rv.z + 0.04) {  // only what is in front of the robot
			vec4 cr = PROJECTION_MATRIX * vec4(rv, 1.0);
			vec4 cf = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
			vec2 diff = cf.xy / cf.w - cr.xy / cr.w;
			vec2 off = vec2(diff.x / PROJECTION_MATRIX[0][0], diff.y / PROJECTION_MATRIX[1][1]) * cr.w;
			float rr = see_radius * robot_behind_wall;
			float keep = smoothstep(rr * 0.6, rr, length(off));
			ivec2 q = ivec2(FRAGCOORD.xy) % 4;
			const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
			if (keep < (bayer[q.y * 4 + q.x] + 0.5) / 16.0) {
				discard;
			}
		}
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
}
