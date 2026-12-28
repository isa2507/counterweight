shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Все частицы одним вызовом: спрайты из атласа, лицом к камере.
uniform sampler2D atlas : source_color, filter_linear_mipmap;
varying flat vec4 cu;                    // x вид, y прозрачность, z поворот, w добавочный свет

void vertex() {
	cu = INSTANCE_CUSTOM;
	float kind = floor(cu.x + 0.5);
	if (kind != 3.0) {                    // кольцо лежит на земле, остальное смотрит в камеру
		float s = length(MODEL_MATRIX[0].xyz);
		float a = cu.z;
		vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
		vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		v.xyz += vec3(q, 0.25);
		POSITION = PROJECTION_MATRIX * v;
	} else {
		VERTEX = vec3(VERTEX.x, 0.0, VERTEX.y);
	}
	UV = (UV + vec2(mod(kind, 4.0), floor(kind / 4.0))) * vec2(0.25, 0.5);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	float a = t.a * cu.y;
	ALBEDO = t.rgb * COLOR.rgb * a;
	ALPHA = a * (1.0 - cu.w);
}
