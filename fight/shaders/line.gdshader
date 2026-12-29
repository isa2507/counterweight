shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Тонкая тёмная кромка в цвет материала: отделяет героя от фона, но не рисует его как наклейку.
uniform vec4 pal[16];
uniform float width = 0.013;
void vertex() {
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz += vec3(normalize(n.xy + 1e-5), 0.0) * width - vec3(0.0, 0.0, 0.02);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() { ALBEDO = mix(vec3(0.012, 0.010, 0.03), pal[int(UV.x * 16.0)].rgb, 0.12); }
