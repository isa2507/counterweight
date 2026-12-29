shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Предмет с запечённым светом. INSTANCE_CUSTOM: вспышка слева, справа, спереди, накал. COLOR: цвет накала, a - белая вспышка.
uniform sampler2D color_tex : source_color, filter_linear_mipmap;
uniform sampler2D light_tex : source_color, filter_linear_mipmap;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap;
varying flat vec4 cu;
varying flat vec4 tint;

void vertex() { cu = INSTANCE_CUSTOM; tint = COLOR; }

void fragment() {
	vec3 c = texture(color_tex, UV).rgb;
	float f = dot(texture(light_tex, UV).rgb, cu.xyz);
	c += f * mix(vec3(0.62, 0.86, 1.25), c * 2.4, 0.45);
	c += texture(glow_tex, UV).r * cu.w * tint.rgb;
	ALBEDO = mix(c, vec3(1.0), tint.a);
}
