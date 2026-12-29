shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Разлёт ящика целиком на видеокарте. INSTANCE_CUSTOM: время, направление удара x и z, зерно. UV2.x - номер куска.
uniform sampler2D color_tex : source_color, filter_linear_mipmap;
uniform vec3 mid[12];
varying float fade;
float rnd(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void vertex() {
	int i = int(UV2.x + 0.5);
	float t = INSTANCE_CUSTOM.x, s = INSTANCE_CUSTOM.w * 17.0 + float(i) * 3.7;
	vec3 m = mid[i];
	vec3 v = vec3(m.x * 3.2, 0.0, m.z * 2.4) + vec3(INSTANCE_CUSTOM.y, 0.0, INSTANCE_CUSTOM.z * 1.269) * (1.6 + 2.6 * rnd(s)) + vec3(rnd(s + 1.0) - 0.5, 0.0, rnd(s + 2.0) - 0.5) * 2.2;
	float up = 2.4 + 3.4 * rnd(s + 3.0), g = 17.0;
	float fly = (up + sqrt(up * up + 2.0 * g * max(m.y - 0.06, 0.0))) / g;           // до первого касания пола
	float y = t < fly ? m.y + up * t - 0.5 * g * t * t : 0.06 + max(0.0, up * 0.30 * (t - fly) - 0.5 * g * (t - fly) * (t - fly));
	float run = min(t, fly) + max(0.0, t - fly) * 0.25;
	vec3 ax = normalize(vec3(rnd(s + 4.0) - 0.5, 0.35 * (rnd(s + 5.0) - 0.5), rnd(s + 6.0) - 0.5));
	float a = (rnd(s + 7.0) * 7.0 + 5.0) * min(t, fly * 1.15);
	vec3 p = VERTEX - m;
	p = p * cos(a) + cross(ax, p) * sin(a) + ax * dot(ax, p) * (1.0 - cos(a));
	p *= 1.0 - smoothstep(0.55, 0.85, t);
	VERTEX = m + p + v * run; VERTEX.y += y - m.y;
	fade = 1.0 - 0.35 * smoothstep(0.0, 1.0, abs(sin(a)));
}

void fragment() { ALBEDO = texture(color_tex, UV).rgb * fade; }
