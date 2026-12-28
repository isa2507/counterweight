shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;
// Разметка на земле. x вид: 0 дорожка, 1 место приземления, 2 круг игрока, 3 вспышка; y опасность, z номер клетки, w сила
varying flat vec4 cu;

void vertex() { cu = INSTANCE_CUSTOM; }

float line(float x, float w) { return smoothstep(w + 0.025, w - 0.015, abs(x)); }

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	float a = 0.0;
	float glow = 0.0;
	vec3 c = COLOR.rgb;
	if (cu.x < 0.5) {
		float t = fract((p.x + cu.z) * 1.5 - TIME * 1.7 + abs(p.y) * 1.5 + 8.0);
		float ch = smoothstep(0.0, 0.06, t) * smoothstep(0.46, 0.38, t) * smoothstep(0.34, 0.30, abs(p.y));
		float side = line(abs(p.y) - 0.42, 0.028);
		float inside = step(abs(p.y), 0.42);
		a = max(side * 0.95, inside * mix(0.26, 0.42, cu.y) + ch * mix(0.50, 0.62, cu.y));
		glow = side * 0.4;
	} else if (cu.x < 1.5) {
		float ang = atan(p.y, p.x) + TIME * 1.6;
		float ring = line(r - 0.37, 0.034) * smoothstep(-0.55, -0.25, cos(ang * 4.0));
		vec2 q = abs(vec2(p.x + p.y, p.x - p.y)) * 0.7071;
		float cross_ = max(line(q.x, 0.042) * step(q.y, 0.19), line(q.y, 0.042) * step(q.x, 0.19));
		float dot_ = smoothstep(0.13, 0.10, r);
		a = max(ring, mix(dot_, cross_, cu.y));
		a = max(a, smoothstep(0.42, 0.36, r) * 0.22);
	} else if (cu.x < 2.5) {
		float ang = atan(p.y, p.x) + TIME * 0.9;
		float ring = line(r - 0.40, mix(0.022, 0.034, cu.y));
		float dash = mix(1.0, smoothstep(-0.75, -0.55, cos(ang * 6.0)), cu.y);
		a = max(ring * dash, smoothstep(0.42, 0.30, r) * 0.20 + smoothstep(0.30, 0.42, r) * step(r, 0.42) * 0.12);
	} else if (cu.x > 3.5) {
		a = smoothstep(0.46, 0.36, r) * 0.55;
	} else {
		float b = smoothstep(0.5, 0.36, max(abs(p.x), abs(p.y)));
		a = b * 0.75;
		glow = b * 0.5;
	}
	a *= cu.w;
	ALBEDO = c * a;
	ALPHA = a * (1.0 - glow * 0.6);
}
