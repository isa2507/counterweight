shader_type spatial;
// Мир: роспись из вершин × рисованная текстура, мягкий свет, дымка в глубине.
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 0.42;
uniform float detail_amount = 0.0;
uniform float sway = 0.0;
uniform vec3 haze : source_color = vec3(0.45, 0.80, 0.95);
varying vec3 lpos;
varying vec3 lnorm;
varying float wy;
varying flat vec4 cu;

void vertex() {
	cu = INSTANCE_CUSTOM;                // x тревога, yz сдвиг текстуры
	lpos = VERTEX + vec3(cu.y, 0.0, cu.z) * 7.3;
	lnorm = NORMAL;
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.9 + o.x * 1.3 + o.z * 0.8) * sway * VERTEX.y;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 an = abs(lnorm);
	vec2 uv = an.y > 0.6 ? lpos.xz : (an.x > an.z ? lpos.zy : lpos.xy);
	c *= mix(vec3(1.0), texture(detail, uv * detail_scale).rgb * 2.0, detail_amount);
	int k = int(UV.x * 16.0);            // 0 матовое, 1 медь, 2 свечение, 3 облако
	float g = k == 0 ? 0.0 : 0.85;
	vec3 e = vec3(0.0);
	if (k == 1) {
		vec3 r = reflect(-VIEW, NORMAL);
		float sky = smoothstep(-0.1, 0.9, (INV_VIEW_MATRIX * vec4(r, 0.0)).y);
		e = c * mix(vec3(0.30, 0.16, 0.14), vec3(0.42), sky);
	} else if (k == 2) {
		e = c * 0.45;
	} else if (k == 3) {
		g = 0.0;
		e = c * 0.42;
	}
	// клетка вот-вот упадёт: жар поднимается из трещин
	if (cu.x > 0.0) {
		c = mix(c, vec3(1.0, 0.34, 0.08), cu.x * 0.75);
		e += vec3(1.0, 0.22, 0.03) * cu.x * 0.40;
	}
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	e += haze * fr * 0.10;
	float f = smoothstep(-0.6, -15.0, wy) * 0.80;
	ALBEDO = c * (1.0 - f);
	EMISSION = e * (1.0 - f) + haze * f;
	SPECULAR = g;
	ROUGHNESS = 1.0 - g * 0.6;
}

void light() {
	float w = smoothstep(-0.35, 0.75, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += w * mix(0.22, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
	float h = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	SPECULAR_LIGHT += (smoothstep(0.93, 0.985, h) * 0.6 + pow(h, 30.0) * 0.3) * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR / PI;
}
