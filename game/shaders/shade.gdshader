shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Контактная тень: плотная у основания, растворяется к краю.
void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	vec2 q = max(p - 0.52, 0.0);
	ALBEDO = vec3(0.05, 0.04, 0.14);
	ALPHA = 0.62 * pow(clamp(1.0 - length(q) / 0.48, 0.0, 1.0), 1.6);
}
