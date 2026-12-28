shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Небо под островом: градиент и мягкие далёкие облака.
uniform vec3 top : source_color = vec3(0.55, 0.87, 0.97);
uniform vec3 mid : source_color = vec3(0.33, 0.72, 0.93);
uniform vec3 low : source_color = vec3(0.20, 0.52, 0.86);
void vertex() {
	vec4 f = PROJECTION_MATRIX * vec4(0.0, 0.0, -115.0, 1.0);   // почти у дальней границы камеры (120)
	POSITION = vec4(VERTEX.xy * f.w, f.z, f.w);
}

void fragment() {
	vec2 p = SCREEN_UV;
	float y = 1.0 - p.y;
	vec3 c = mix(mix(low, mid, smoothstep(0.0, 0.55, y)), top, smoothstep(0.45, 1.0, y));
	float t = TIME * 0.02;
	float n = sin(p.x * 5.0 + t + sin(y * 9.0 + t)) * sin(y * 13.0 - p.x * 3.0 + t * 1.7);
	c = mix(c, vec3(0.80, 0.94, 1.0), smoothstep(0.25, 1.0, n) * 0.22);
	ALBEDO = c;
}
