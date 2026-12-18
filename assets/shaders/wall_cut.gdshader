shader_type spatial;
render_mode cull_back;
// House walls (WallOcclusion, docs/arquitetura.md "Wall occlusion"): a plain colour, cut flat at a per-instance
// height. WallOcclusion lowers a wall segment by setting cut_h on its pieces and lays a solid cap on top;
// no mask, no see-through, no robot here. Caps and skirting leave cut_h at its default (never cut).

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.85;
instance uniform float cut_h = 100.0;  // world height (m) above which the piece is gone

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y > cut_h) {
		discard;
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
}
