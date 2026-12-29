shader_type spatial;
render_mode unshaded, shadows_disabled;
// Герой: свет берётся с шара того же материала, снятого под тем же светом, что и арена.
uniform vec4 pal[16];                  // уже в линейном виде
uniform float kind[16];                 // номер материала в атласе 4x2
uniform sampler2D matcap : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D matspec : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 face_cell = vec2(0.0);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 spark = vec4(0.0);         // свет ближайшей вспышки: направление на экране, w сила
uniform vec2 brim = vec2(0.42, 0.78);
uniform float power[2];                 // заряды на спине

void fragment() {
	int i = int(UV.x * 16.0);
	vec3 n = normalize(NORMAL);
	vec2 cell = vec2(mod(kind[i], 4.0), floor(kind[i] / 4.0));
	vec2 uv = (cell + vec2(n.x, -n.y) * 0.485 + 0.5) * vec2(0.25, 0.5);
	vec3 d = texture(matcap, uv).rgb * 2.0 * 0.92 + vec3(0.17, 0.16, 0.19);   // чуть подсветить лица и плащи спереди
	float s = texture(matspec, uv).r * 2.0;
	vec3 c = pal[i].rgb;
	float ao = COLOR.r;
	float e = COLOR.g * 2.0 - 1.0;                          // выступы и впадины
	if (i == 6) {
		vec4 f = texture(face, (clamp(UV2, 0.004, 0.996) + face_cell) * vec2(0.25, 0.5));
		c = mix(c, f.rgb, f.a * COLOR.b);
	}
	float sh = smoothstep(0.05, 0.85, ao);
	vec3 deep = i == 6 ? vec3(0.50, 0.20, 0.20) : vec3(0.22, 0.16, 0.34);
	if (i == 6) { c *= mix(vec3(1.62, 1.62, 1.70), vec3(0.74, 0.60, 0.64), smoothstep(brim.x, brim.y, UV2.y)); }   // тень от полей шляпы
	vec3 lit = c * d * mix(deep, vec3(1.0), sh);
	lit *= 1.0 + 0.32 * smoothstep(0.08, 0.4, abs(e)) * sign(e);
	lit += s * mix(vec3(1.0), c * 1.6, kind[i] == 4.0 ? 0.8 : 0.0) * sh * (i == 6 ? 0.25 : 0.62);
	if (i == 8 || i == 9) { lit += pal[i].rgb * power[i - 8]; }
	float k = clamp(dot(n, normalize(spark.xyz + vec3(0.0, 0.0, 0.25))), 0.0, 1.0);
	lit += (c * 1.6 + 0.25) * vec3(0.65, 0.9, 1.25) * k * spark.w * mix(0.4, 1.0, sh);
	ALBEDO = mix(lit, flash.rgb, flash.a);
}
