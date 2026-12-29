shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Плита. INSTANCE_CUSTOM: накал жилы вдоль X, вдоль Z, разряд (бело-голубой), тревога обвала.
uniform sampler2D color_tex : source_color, filter_linear_mipmap;
uniform sampler2D light_tex : source_color, filter_linear_mipmap;
varying flat vec4 cu;

void vertex() { cu = INSTANCE_CUSTOM; }

// медь: тёмно-красная, оранжевая, почти белая
vec3 heat(float h) { return vec3(1.0, 0.16, 0.02) * h + vec3(1.0, 0.42, 0.06) * h * h + vec3(0.7, 0.8, 0.6) * h * h * h * h; }

void fragment() {
	vec3 c = texture(color_tex, UV).rgb * vec3(0.80, 0.77, 0.73);      // пол тихий и тёмный, предметы на нём главные
	vec2 g = texture(light_tex, UV).rg;
	c += heat(cu.x) * g.x + heat(cu.y) * g.y;
	c += (g.x + g.y) * cu.z * vec3(0.20, 0.46, 0.92) + cu.z * 0.05 * vec3(0.5, 0.8, 1.3);
	c = mix(c, c * 0.45 + vec3(0.42, 0.03, 0.05), cu.w);
	ALBEDO = c;
}
