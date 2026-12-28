shader_type spatial;
// Герой и предметы: цвет из палитры, ручная роспись из вершин, мягкий мультяшный свет.
uniform vec4 pal[16] : source_color;
uniform vec4 par[16];                 // x блеск, y свечение, z металл, w мягкость
uniform sampler2D face : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 face_cell = vec2(0.0);
uniform vec4 flash : source_color = vec4(1.0, 0.95, 0.5, 0.0);
uniform vec3 rim_col : source_color = vec3(0.72, 0.90, 1.0);
uniform float flat_z = 1.0;            // сплющивание по глубине
uniform float lift = 0.0;
varying vec3 wn;
varying flat float skin;

void vertex() {
	skin = floor(UV.x * 16.0) == 6.0 ? 1.0 : 0.0;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// порядок по ногам: фигура почти плоская по глубине, как спрайт
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float o = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;
	v.z = o + (v.z - o) * flat_z + lift;
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	int i = int(UV.x * 16.0);
	vec3 c = pal[i].rgb;
	vec4 k = par[i];
	float ao = COLOR.r;
	vec3 dark = i == 6 ? vec3(0.72, 0.36, 0.34) : vec3(0.42, 0.32, 0.54);
	c *= mix(dark, vec3(1.0), smoothstep(0.12, 0.55, ao));
	float e = (COLOR.g * 2.0 - 1.0) * (1.0 - skin * 0.8);
	c *= 1.0 + 0.30 * smoothstep(0.10, 0.35, abs(e)) * sign(e);
	c = mix(c, vec3(1.0), max(e, 0.0) * 0.06);
	float g = k.x;
	if (i == 6) {
		vec4 f = texture(face, (clamp(UV2, 0.004, 0.996) + face_cell) * vec2(0.25, 0.5));
		c = mix(c, f.rgb * mix(0.75, 1.0, ao), f.a * COLOR.b);
	}
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(c, flash.rgb, flash.a);
	EMISSION = c * k.y + rim_col * fr * (0.0 + 0.10 * clamp(wn.y, 0.0, 1.0)) * ao + flash.rgb * flash.a * 0.6;
	// отражение неба на металле и глянце
	vec3 r = reflect(-VIEW, NORMAL);
	float sky = smoothstep(-0.1, 0.9, (INV_VIEW_MATRIX * vec4(r, 0.0)).y);
	EMISSION += mix(vec3(0.0), pal[i].rgb * mix(vec3(0.55, 0.30, 0.25), vec3(1.0, 1.0, 1.05), sky) * 0.30, k.z) * ao;
	ROUGHNESS = 1.0 - g * 0.7;
	SPECULAR = g;
}

void light() {
	// заливка в два тона с чёткой границей
	float d = dot(NORMAL, normalize(LIGHT + vec3(0.0, 0.0, 1.0) * 0.55));
	float w = mix(smoothstep(0.20, 0.27, d), 0.55 + 0.45 * smoothstep(-0.1, 0.0, d), skin);
	DIFFUSE_LIGHT += mix(0.20, 0.80, w) * LIGHT_COLOR / PI;
	float h = max(dot(NORMAL, normalize(LIGHT + vec3(0.0, 0.0, 1.0))), 0.0);
	SPECULAR_LIGHT += (1.0 - skin) * smoothstep(0.965, 0.975, h) * 0.60 * (1.0 - ROUGHNESS) * SPECULAR_AMOUNT * LIGHT_COLOR / PI;
}
