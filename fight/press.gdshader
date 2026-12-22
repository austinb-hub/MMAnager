shader_type canvas_item;
// The press: inks a hair out of line. Sits under the HUD.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec2 o = SCREEN_PIXEL_SIZE / SCREEN_PIXEL_SIZE.y / 900.0;
	COLOR = vec4(texture(screen, SCREEN_UV + o * vec2(-1.1, 0.6)).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV + o * vec2(1.0, -0.5)).b, 1.0);
}
