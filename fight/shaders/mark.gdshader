shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;
// Разметка на полу. x вид: 0 опасная клетка со стрелками, 1 куда улечу, 2 круг игрока, 3 след разряда, 4 гребень волны, 5 точка пути. y, z - доводка, w сила
uniform sampler2D scorch : filter_linear_mipmap, repeat_disable;
varying flat vec4 cu;
void vertex() { cu = INSTANCE_CUSTOM; }
float line(float x, float w) { return smoothstep(w + 0.018, w - 0.012, abs(x)); }

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p), a = 0.0, glow = 0.0;
	vec3 c = COLOR.rgb;
	if (cu.x < 0.5) {                      // стрелок столько, насколько силён бросок с этой клетки
		float n = cu.y, edge = max(abs(p.x), abs(p.y));
		float fill = smoothstep(0.485, 0.46, edge) * (0.20 + 0.16 * smoothstep(0.15, 0.48, edge));
		float gap = 0.205, ch = 0.0;
		for (float i = 0.0; i < n; i++) {
			float x = p.x - (i - (n - 1.0) * 0.5) * gap + abs(p.y) * 0.62 - 0.075;
			float on = 0.55 + 0.45 * smoothstep(0.35, 0.0, abs(fract(TIME * cu.z) * (n + 1.0) - 0.5 - i));
			ch = max(ch, line(x, 0.040) * smoothstep(0.250, 0.225, abs(p.y)) * on);
		}
		a = max(fill, ch * 0.95);
		c = mix(c, vec3(1.0, 0.86, 0.52), ch * 0.6);
		glow = 0.55;
	} else if (cu.x < 1.5) {
		float ang = atan(p.y, p.x) + TIME * 1.8;
		float ring = line(r - 0.38, 0.036) * smoothstep(-0.6, -0.3, cos(ang * 4.0));
		vec2 q = abs(vec2(p.x + p.y, p.x - p.y)) * 0.7071;
		float cross_ = max(line(q.x, 0.048) * step(q.y, 0.22), line(q.y, 0.048) * step(q.x, 0.22));
		a = max(ring, mix(smoothstep(0.12, 0.09, r), cross_, cu.y));
		a = max(a, smoothstep(0.42, 0.36, r) * 0.22);
		glow = 0.25;
	} else if (cu.x < 2.5) {
		float ring = line(r - 0.40, mix(0.020, 0.034, cu.y));
		a = max(ring, smoothstep(0.41, 0.30, r) * 0.10 + smoothstep(0.24, 0.41, r) * step(r, 0.41) * 0.20);
		float tip = line(p.y, 0.09 * smoothstep(0.52, 0.42, p.x)) * step(0.405, p.x) * step(p.x, 0.5);   // куда смотрит
		a = max(a, tip * cu.z);
	} else if (cu.x < 3.5) {
		float s = texture(scorch, UV)[int(cu.y)];
		float soot = smoothstep(0.42, 0.05, r) * 0.42;
		a = max(soot, s * 0.8) * min(1.0, cu.w * 2.0);
		float hot = s * smoothstep(0.55, 1.0, cu.w);
		c = mix(vec3(0.012, 0.010, 0.025), vec3(1.0, 0.45, 0.12), hot);
		ALBEDO = c * a + vec3(1.0, 0.5, 0.15) * hot * 0.8; ALPHA = a;
	} else if (cu.x < 4.5) {               // гребень: дуга, выгнутая вперёд, с рваным хвостом
		vec2 q = vec2(p.x + 0.16, p.y);
		float d = length(q * vec2(1.0, 0.82)) - 0.42;
		float front = smoothstep(0.035, 0.0, d) * smoothstep(-0.20, 0.0, d) * smoothstep(-0.12, 0.10, q.x);
		float tail = smoothstep(0.05, -0.05, d) * smoothstep(-0.42, 0.2, q.x) * (0.35 + 0.65 * step(0.45, fract(sin(floor(p.y * 26.0) * 12.99) * 43758.5 + TIME * 7.0)));
		a = max(front, tail * 0.35 * smoothstep(0.36, 0.2, abs(p.y)));
		c = mix(c, vec3(1.0), front * 0.8);
		glow = 0.8;
	} else {
		a = smoothstep(0.30, 0.22, r); glow = 0.3;
	}
	if (cu.x < 2.5 || cu.x > 3.5) {
		a *= cu.w;
		ALBEDO = c * a; ALPHA = a * (1.0 - glow * 0.7);
	}
}
