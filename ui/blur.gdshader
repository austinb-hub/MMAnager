shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount : hint_range(0, 5) = 3.4;
uniform vec4 tint : source_color = vec4(0.05, 0.035, 0.03, 0.62);
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * exp2(amount) * 0.6;
	vec3 c = vec3(0.0);
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++)
		c += textureLod(screen, SCREEN_UV + vec2(float(x), float(y)) * px, amount).rgb;
	COLOR = vec4(mix(c / 9.0, tint.rgb, tint.a), 1.0);
}
