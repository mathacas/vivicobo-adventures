shader_type canvas_item;
// Flat silhouette of an icon: keeps its alpha, replaces every colour with `tint`.

uniform vec4 tint : source_color = vec4(0.21, 0.2, 0.27, 1.0);

void fragment() {
	COLOR.rgb = tint.rgb;
}
