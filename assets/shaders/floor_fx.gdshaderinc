// The floor-FX rule (docs/arquitetura.md): every effect lying flat on the floor (Aspirar / blower swirl,
// dryer halo, sonar, soap bubbles...) is placed at Rug.surface_y_at() AND drawn with this depth lift, so
// rugs (RUG_H thick, plus foam puffs) never cover it where it spans a rug edge. The lift slides each
// vertex toward the camera along its own view ray: the same pixels, only nearer in depth.
// Use: render_mode ... skip_vertex_transform; then in vertex(): FLOOR_FX_VERTEX
//   (or, for a billboard that sets MODELVIEW_MATRIX itself: VERTEX = floor_fx_lift(view-space pos, PROJECTION_MATRIX))

const float FLOOR_FX_LIFT = 0.045;  // m: RUG_H (0.022) + the tallest foam puffs

vec3 floor_fx_lift(vec3 view_pos, mat4 proj) {
	if (proj[3][3] > 0.5) {
		return view_pos + vec3(0.0, 0.0, FLOOR_FX_LIFT);  // orthographic: the view ray is -Z
	}
	float d = length(view_pos);
	return view_pos * max(1.0 - FLOOR_FX_LIFT / max(d, 0.001), 0.0);
}

#define FLOOR_FX_VERTEX VERTEX = floor_fx_lift((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, PROJECTION_MATRIX); NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
