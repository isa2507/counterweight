shader_type canvas_item;
// Карта света арены ложится на пол и станки: экранная точка пересчитана в клетку поля.
uniform sampler2D lit : hint_default_white, filter_linear, repeat_disable;
uniform vec2 org;
uniform vec2 span = vec2(1.0);
void fragment() {
	COLOR.rgb *= textureLod(lit, clamp((SCREEN_UV - org) / span, vec2(0.0), vec2(1.0)), 0.0).rgb;
}
