shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Молния: непрерывная по мировым координатам, поэтому клетки сшиваются без швов.
varying float along;
varying flat vec4 cu;                    // x ось, y зерно, z остаток жизни 1..0

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(fract(sin(i * 127.1) * 43758.5), fract(sin((i + 1.0) * 127.1) * 43758.5), f) - 0.5;
}

void vertex() {
	cu = INSTANCE_CUSTOM;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along = cu.x < 0.5 ? w.x : w.z / 1.269;
}

void fragment() {
	float y = (UV.y - 0.5) * 1.3;
	float s = cu.y * 17.0 + floor(TIME * 26.0) * 3.7;
	float a = n1(along * 2.3 + s) * 0.42 + n1(along * 7.0 - s) * 0.18;
	float b = n1(along * 3.1 - s * 1.7) * 0.75 + n1(along * 9.0 + s) * 0.16;
	float d = abs(y - a);
	float d2 = abs(y - b);
	float life = cu.z;
	float core = smoothstep(0.075 * life + 0.01, 0.025 * life, d) + 0.7 * smoothstep(0.030 * life + 0.004, 0.008, d2);
	float halo = exp(-d * 10.0) * 0.85 + exp(-d2 * 18.0) * 0.35;
	float edge = smoothstep(0.65, 0.40, abs(y));
	vec3 c = COLOR.rgb * halo * edge + vec3(1.0, 1.0, 0.92) * min(core, 1.0);
	float k = min(1.0, life * 2.2);
	ALBEDO = c * k;
	ALPHA = clamp(core + halo * 0.35 * edge, 0.0, 1.0) * k;
}
