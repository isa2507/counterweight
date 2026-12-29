shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Частицы из атласа 4x2 одним вызовом. INSTANCE_CUSTOM: вид, прозрачность, поворот, добавочный свет
uniform sampler2D atlas : source_color, filter_linear_mipmap;
varying flat vec4 cu;

void vertex() {
	cu = INSTANCE_CUSTOM;
	float kind = floor(cu.x + 0.5);
	if (kind != 7.0) {
		vec2 s = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
		vec2 q = mat2(vec2(cos(cu.z), sin(cu.z)), vec2(-sin(cu.z), cos(cu.z))) * (VERTEX.xy * s);
		vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		v.xyz += vec3(q, 0.35);
		POSITION = PROJECTION_MATRIX * v;
	} else {
		VERTEX = vec3(VERTEX.x, 0.0, -VERTEX.y * 1.269);
	}
	UV = (clamp(UV, 0.01, 0.99) + vec2(mod(kind, 4.0), floor(kind / 4.0))) * vec2(0.25, 0.5);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	float a = t.a * cu.y;
	ALBEDO = t.rgb * COLOR.rgb * a;
	ALPHA = a * (1.0 - cu.w);
}
