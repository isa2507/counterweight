shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Чёрный контур: раздутая оболочка модели. Толщина в долях клетки.
uniform vec3 ink : source_color = vec3(0.075, 0.05, 0.12);
uniform float width = 0.042;
uniform float flat_z = 1.0;
uniform float lift = 0.0;
uniform float boxy = 0.0;                // 1 - плита с плоскими гранями: раздуваем от центра

void vertex() {
	if (flat_z == 1.0 && floor(UV.x * 16.0) == 6.0) {
		VERTEX = vec3(0.0);              // накладные детали предметов: своего контура нет
	}
	// порядок по ногам: фигура почти плоская по глубине, как спрайт
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float o = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;
	vec3 n = mix(NORMAL, normalize(sign(VERTEX + vec3(0.0, 0.15, 0.0))), boxy);
	v.xy += normalize((MODELVIEW_NORMAL_MATRIX * n).xy + 1e-5) * width * smoothstep(0.02, 0.3, length(MODEL_MATRIX[1].xyz));
	v.z = o + (v.z - o) * flat_z + lift - (flat_z < 1.0 ? 0.012 : 0.0);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	ALBEDO = ink;
}
