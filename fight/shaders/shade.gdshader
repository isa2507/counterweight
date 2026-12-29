shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Запечённые тени. INSTANCE_CUSTOM: x вид, y сила, z размытость. Над пропастью тени нет.
uniform sampler2D shade_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 cells = vec2(11.0, 9.0);
varying flat vec4 cu;
varying vec2 at;

void vertex() {
	cu = INSTANCE_CUSTOM;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = vec2(w.x, w.z / 1.269) / cells + 0.5;
}

void fragment() {
	vec2 uv = (clamp(UV, 0.01, 0.99) + vec2(mod(cu.x, 3.0), floor(cu.x / 3.0))) * vec2(1.0 / 3.0, 0.5);
	float a = textureLod(shade_tex, uv, cu.z).r * cu.y;
	a *= step(0.5, texture(field, at).r) * step(0.0, min(at.x, at.y)) * step(max(at.x, at.y), 1.0);
	ALBEDO = vec3(0.010, 0.012, 0.045);
	ALPHA = a;
}
