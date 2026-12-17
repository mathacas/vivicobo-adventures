shader_type canvas_item;
// UIFloatShadow: whatever is drawn becomes a flat, hard silhouette in `shadow_color` (no blur,
// no partial alpha). ONE shared material (UIFloatShadow.material_for), color from the theme.
// Also the dialogue portrait's shadow (DialogueManager.portrait_shadow_*), with keep_fade: the
// coverage comes from the texture alone and the node's modulate alpha (the portrait fading in and
// out) still multiplies, so the cut stays hard while the whole shadow fades with the portrait.

uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.11372549, 1.0);
/** Coverage from the texture only; the modulate alpha fades the flat shadow as a whole. */
uniform bool keep_fade = false;

varying float fade;

void vertex() {
	fade = COLOR.a;
}

void fragment() {
	if (keep_fade) {
		COLOR = vec4(shadow_color.rgb, step(0.5, texture(TEXTURE, UV).a) * shadow_color.a * fade);
	} else {
		// In 4.x the fragment's COLOR already holds texture * vertex color: its coverage without the
		// modulate alpha (fade), cut hard, and the fade applied to the flat shadow as a whole (a HUD at
		// half opacity has a half shadow; no cut at 0.5).
		COLOR = vec4(shadow_color.rgb, step(0.5, COLOR.a / max(fade, 0.0001)) * shadow_color.a * fade);
	}
}
