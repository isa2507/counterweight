shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Разряд вдоль всей линии одним прямоугольником. INSTANCE_CUSTOM: длина, зерно, жизнь 1..0, сила
varying flat vec4 cu;
varying vec3 tint;
float n1(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(fract(sin(i * 127.1) * 43758.5), fract(sin((i + 1.0) * 127.1) * 43758.5), f) - 0.5; }
void vertex() { cu = INSTANCE_CUSTOM; tint = COLOR.rgb; }

void fragment() {
	float x = UV.x * cu.x, y = (UV.y - 0.5) * 1.5, life = cu.z;
	float s = cu.y * 31.0 + floor(TIME * 24.0) * 5.3;
	float env = smoothstep(0.0, 0.5, x);                     // у катушки все нити сходятся
	float a = (n1(x * 1.9 + s) * 0.34 + n1(x * 6.1 - s) * 0.16) * env;
	float b = (n1(x * 2.7 - s * 1.7) * 0.72 + n1(x * 8.3 + s) * 0.18) * env;
	float d = abs(y - a), d2 = abs(y - b);
	float w = mix(0.045, 0.085, cu.w) * life;
	float core = smoothstep(w + 0.02, w * 0.4, d) + 0.75 * smoothstep(w * 0.45 + 0.008, w * 0.1, d2) * step(0.25, n1(x * 1.3 + s) + 0.6);
	float halo = exp(-d * 8.5) + 0.4 * exp(-d2 * 16.0);
	float edge = smoothstep(0.75, 0.40, abs(y)) * smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.96, UV.x);
	float k = min(1.0, life * 1.8);
	core = min(core, 1.0) * edge;
	ALBEDO = (tint * halo * edge * 1.1 + vec3(1.0, 1.0, 1.0) * core) * k;
	ALPHA = clamp(core * 0.9 + halo * 0.25 * edge, 0.0, 1.0) * k;
}
