shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Тучи далеко внизу. Изредка внутри вспыхивает молния.
uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 strike = vec3(0.0);        // место на экране и сила
varying vec2 p;
void vertex() { p = VERTEX.xy; }
void fragment() {
	vec3 a = texture(sky, p * 0.050 + vec2(TIME * 0.0050, TIME * 0.0016)).rgb;
	vec3 b = texture(sky, p * 0.085 + vec2(-TIME * 0.0030, 0.4)).rgb;
	vec3 c = mix(a, b, 0.35); c = c * c * vec3(1.25, 1.05, 1.0) + vec3(0.004, 0.004, 0.012);
	float d = length(p * vec2(0.075, 0.105));
	c *= mix(1.0, 0.55, smoothstep(0.35, 1.25, d));
	float f = exp(-dot(p - strike.xy, p - strike.xy) * 0.06) * strike.z;
	c += (a * a * 3.0 + 0.10) * vec3(0.7, 0.85, 1.3) * f;
	ALBEDO = c;
}
