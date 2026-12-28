shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Рисованный фон: заполняет экран любой формы, чуть плывёт.
uniform float depth = 115.0;             // почти у дальней границы камеры
uniform sampler2D art : source_color, filter_linear_mipmap;
void vertex() {
	vec4 f = PROJECTION_MATRIX * vec4(0.0, 0.0, -depth, 1.0);
	POSITION = vec4(VERTEX.xy * f.w, f.z, f.w);
}

void fragment() {
	vec2 a = VIEWPORT_SIZE / max(VIEWPORT_SIZE.x, VIEWPORT_SIZE.y);
	vec2 uv = (SCREEN_UV - 0.5) * a * 0.97 + 0.5;
	uv += vec2(sin(TIME * 0.05), cos(TIME * 0.07)) * 0.008;
	ALBEDO = texture(art, uv).rgb;
}
