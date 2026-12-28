shader_type spatial;
// Мир: роспись из вершин × рисованная текстура, мягкий свет, дымка в глубине.
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 0.42;
uniform float detail_amount = 0.0;
uniform float cell = -1.0;               // номер плиты в атласе 2x2, -1 - обычная текстура
uniform float sway = 0.0;
uniform float backdrop = 0.0;           // 1 - далёкий фон: мягче и бледнее
uniform vec3 haze : source_color = vec3(0.22, 0.50, 0.80);
varying vec3 lpos;
varying vec3 lnorm;
varying float wy;
varying flat vec4 cu;
varying flat float cloud;

void vertex() {
	cloud = floor(UV.x * 16.0) == 3.0 ? 1.0 : backdrop;
	cu = INSTANCE_CUSTOM;                // x тревога, yz сдвиг текстуры
	lpos = VERTEX + (cell < 0.0 ? vec3(cu.y, 0.0, cu.z) * 7.3 : vec3(0.0));
	lnorm = NORMAL;
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.9 + o.x * 1.3 + o.z * 0.8) * sway * VERTEX.y;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 an = abs(lnorm);
	vec2 uv = an.y > 0.6 ? lpos.xz : (an.x > an.z ? lpos.zy : lpos.xy);
	int k = int(UV.x * 16.0);            // 0 матовое, 1 медь, 2 свечение, 3 облако, 4 дерево, 5 глазурь
	float g = (k == 0 || k == 4) ? 0.0 : 0.85;
	if (k == 0 || k == 4) {
		uv = cell < 0.0 ? uv * detail_scale : (clamp(uv + 0.5, 0.01, 0.99) + vec2(mod(cell, 2.0), floor(cell * 0.5))) * 0.5;
		c *= mix(vec3(1.0), texture(detail, uv).rgb * 2.0, cell >= 0.0 && an.y < 0.6 ? 0.0 : detail_amount);
	}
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
	float f = smoothstep(-0.8, -7.0, wy) * 0.62;
	f = max(f, backdrop * 0.5);
	ALBEDO = c * (1.0 - f);
	EMISSION = e * (1.0 - f) + haze * f;
	SPECULAR = g;
	ROUGHNESS = 1.0 - g * 0.6;
}

void light() {
	// верх предмета светлый, передняя грань темнее: граница чёткая
	float d = dot(NORMAL, LIGHT);
	float w = mix(smoothstep(0.30, 0.42, d), smoothstep(-0.4, 0.9, d) * 0.8, cloud);
	DIFFUSE_LIGHT += mix(0.30, 0.80, w * smoothstep(0.35, 0.65, ATTENUATION)) * LIGHT_COLOR / PI;
	float h = max(dot(NORMAL, normalize(LIGHT + vec3(0.0, 0.0, 1.0))), 0.0);   // камера ортографическая: взгляд везде одинаков
	SPECULAR_LIGHT += smoothstep(0.955, 0.970, h) * 0.45 * (1.0 - ROUGHNESS) * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR / PI;
}
